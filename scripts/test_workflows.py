#!/usr/bin/env python3
"""Holds the pipeline to what .claude/rules/cicd.md says it is (as in ../adamschaefers.com).

Plain text checks (no YAML library): every action pinned to a commit and the container
to a digest, every workflow with its own permissions, `check` never path-filtered and run
on every pull request, the Cloudflare token only where a pull request can never reach it
(deploy.yml's jobs, which run for pushes to main in the production environment), no deploy
before the token is set, and deploys that never overlap or cancel.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORKFLOWS = ROOT / ".github" / "workflows"


def text(name: str) -> str:
    return (WORKFLOWS / name).read_text()


class Pins(unittest.TestCase):
    def test_every_action_is_pinned_to_a_commit(self):
        for path in sorted(WORKFLOWS.glob("*.yml")):
            for ref in re.findall(r"(?m)^\s*(?:- )?uses:\s*(\S+)", path.read_text()):
                if ref.startswith("./.github/workflows/"):
                    continue
                self.assertRegex(ref, r"@[0-9a-f]{40}$", f"{path.name}: {ref} is not pinned to a commit")

    def test_every_workflow_sets_its_permissions(self):
        for path in sorted(WORKFLOWS.glob("*.yml")):
            self.assertRegex(path.read_text(), r"(?m)^permissions:\n", f"{path.name} sets no permissions")


class RequiredCheck(unittest.TestCase):
    def test_check_runs_on_every_pull_request(self):
        on = text("check.yml").split("\njobs:")[0]
        self.assertIn("pull_request:", on)
        self.assertNotIn("paths:", on)
        self.assertRegex(text("check.yml"), r"(?m)^  check:$")

    def test_check_holds_no_secret(self):
        self.assertNotIn("secrets.", text("check.yml"))
        self.assertNotIn("CLOUDFLARE", text("check.yml"))

    def test_check_builds_as_ci_does_without_drafts(self):
        self.assertRegex(text("check.yml"), r"CI: 'true'")


class Secrets(unittest.TestCase):
    def test_only_the_deploy_and_the_purge_button_name_a_secret(self):
        for path in sorted(WORKFLOWS.glob("*.yml")):
            if path.name in ("deploy.yml", "purge-cache.yml"):
                continue
            self.assertNotIn("secrets.", path.read_text(), f"{path.name} names a secret")

    def test_the_purge_button_is_manual_production_only_and_checks_out_nothing(self):
        purge = text("purge-cache.yml")
        self.assertRegex(purge, r"(?m)^  workflow_dispatch:")
        for trigger in ("push:", "pull_request"):
            self.assertNotIn(trigger, purge)
        self.assertIn("environment: production", purge)
        self.assertIn("github.ref == 'refs/heads/main'", purge)
        self.assertNotIn("actions/checkout", purge)
        for needle in ("set -x", "--verbose", " -v "):
            self.assertNotIn(needle, purge)

    def test_the_token_never_goes_in_a_curl_argument(self):
        for name in ("deploy.yml", "purge-cache.yml"):
            self.assertNotRegex(text(name), r"-H [\"']Authorization: Bearer \$", f"{name} puts the token in an argument")

    def test_deploy_runs_on_main_only_and_in_production(self):
        deploy = text("deploy.yml")
        self.assertRegex(deploy, r"(?m)^  push:\n    branches: \[main\]$")
        self.assertNotIn("pull_request", deploy)
        self.assertGreaterEqual(deploy.count("environment: production"), 2)

    def test_nothing_deploys_until_the_token_is_set(self):
        deploy = text("deploy.yml")
        self.assertIn('if [ -z "$CLOUDFLARE_API_TOKEN" ]', deploy)
        self.assertIn("go=no", deploy)
        self.assertRegex(deploy, r"if: needs\.pending\.outputs\.go == 'yes'")
        self.assertRegex(deploy, r"(?m)^  deploy:\n    needs: check$")

    def test_the_token_never_reaches_npm_ci(self):
        deploy = text("deploy.yml")
        step = re.search(r"- run: npm ci\n(.*?)\n      - ", deploy, re.S)
        self.assertIsNotNone(step)
        self.assertNotIn("CLOUDFLARE_API_TOKEN", step.group(0).split("- uses:")[0])

    def test_deploys_never_overlap_or_cancel(self):
        self.assertRegex(text("deploy.yml"), r"concurrency:\n\s+group: deploy\n\s+cancel-in-progress: false")

    def test_deploy_ships_exactly_the_artifact_check_built(self):
        self.assertIn("name: site", text("deploy.yml"))
        self.assertIn("name: site", text("check.yml"))


class Container(unittest.TestCase):
    def test_the_build_image_is_pinned_to_a_digest(self):
        for image in re.findall(r"image:\s*(\S+)", text("check.yml")):
            self.assertRegex(image, r"@sha256:[0-9a-f]{64}$")


if __name__ == "__main__":
    unittest.main()
