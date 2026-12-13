;;; site.el --- Build the site: the page shell, every view, the blog and the products  -*- lexical-binding: t; -*-

;; `make build' runs this from the repo root:
;;
;;   emacs -Q --batch -l site.el -f site-build
;;
;; Built exactly as adamschaefers.com is (this file began as its site.el), for
;; Heartland Metal Industries.  The site is one page.  index.html is content/index.org
;; exported without its sections tagged :view:.  Those sections, the products (below)
;; and the blog go into a JSON blob in the page head instead, and src/app.ts renders
;; the menu and one view at a time from it.  Everything arrives with the first load, so
;; switching views never loads a page.  Each view still has an address of its own
;; (/products/garage/, /blog/<slug>/), where the build writes the same page with that
;; view's title, link preview and the view itself drawn (see "Pages" below).
;;
;; The blog is a collection: a folder of dated entries with an index file, listed and
;; paginated (content/blog/, content/blog.org).  Entries are DIR/YYYY-MM-DD-slug.org.
;; The date comes from the file name, the title from #+TITLE (or the slug), and the
;; listing excerpt from #+DESCRIPTION (or the first paragraph).  A post's #+FEATURED
;; picture stands beside its opening text, its #+DESCRIPTION under it, and its listing
;; shows it small.  The index file holds the collection's title, intro text and
;; #+POSTS_PER_PAGE.
;;
;; The collection's drafts/ folder (content/blog/drafts/) holds its drafts, named like
;; any entry: publishing one is moving it up a folder.  A draft is at the address it
;; will have when live (/blog/<slug>/), so links to it keep working after the move.
;; Only a local build has them (`site--drafts-p'): they are listed above the entries,
;; marked as drafts, and kept out of the feed and the sitemap.  A build in CI, or with
;; DRAFTS=0, reads nothing in drafts/, and scripts/dist.sh publishes none of its files.
;;
;; The products are Org too: content/products.org (the index and the three lanes) and
;; content/products/<lane>/<slug>.org, one file a design or idea.  They are drawn here,
;; as HTML (so they show without the script), not by src/app.ts.
;;
;; The build also writes rss.xml, one feed of the blog's entries in full, sitemap.xml,
;; and cards.json, the link-preview cards scripts/cards.ts then draws.  Everything it
;; writes goes to build/ (`site-out'), beside the script and styles scripts/build.ts
;; compiled there, and scripts/dist.sh assembles public/, what the site serves, from
;; that and static/.

(require 'cl-lib)
(require 'json)
(require 'ox-html)
(require 'subr-x)
(require 'ucs-normalize)
(require 'xml)

(defconst site-name "Heartland Metal Industries")
(defconst site-url "https://heartlandmetalindustries.com/")
(defconst site-content "content/"
  "The Org sources: index.org, the products, and each collection's index file and folder.")
(defconst site-out "build/"
  "Where everything built goes (git ignores it): the pages, the feed, the sitemap,
`site-asset-list', `site-share-list' and `site-card-list', beside the script and styles
scripts/build.ts compiled there.  scripts/dist.sh assembles public/ from it.")
(defconst site-collections
  '((blog :dir "content/blog/" :index "content/blog.org" :name "Blog"))
  "Each collection: its route (the symbol), entry folder, index file and name.
Entries are served at /<route>/<slug>/, and the folder's other files (a post's
pictures) at /<route>/<file>.")
(defconst site-feed "rss.xml"
  "The one feed: every collection's entries, newest first.")
(defconst site-entry-re
  "\\`\\([0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\)-\\(.+\\)\\.org\\'")
(defconst site-drafts "drafts/"
  "Each collection's folder of drafts, in its entry folder (content/blog/drafts/).")
(defconst site-draft-re "\\`[^.#].*\\.org\\'"
  "A draft's file: dated as an entry is, or with no date (`site--draft-files').")
(defconst site-draft-list "drafts.txt"
  "The drafts this build has, their Org files a line in `site-out' (none in CI):
scripts/dist.sh publishes the drafts/ folders' other files only beside them.")
(defconst site-default-per-page 10)
(defconst site-asset-list "assets.txt"
  "The styles, scripts, fonts and pictures given hashed names this build, one \"FILE HASHED\"
a line in `site-out', for scripts/dist.sh to publish under those names.")
(defconst site-script "build/js/app.js"
  "The page's script: src/app.ts and everything it imports, lit-html included, bundled
by scripts/build.ts (make build runs it first).  Published as js/app.<hash>.js.")
(defconst site-hls-script "build/js/hls.js"
  "hls.js's light build (src/hls.ts), bundled apart by scripts/build.ts, published as
js/hls.<hash>.js; a page's <meta name=\"hls-script\"> names it for src/herovideo.ts.")
(defconst site-style "build/site.css"
  "The page's styles: src/site.css and the Tailwind utilities the templates use (src/
and this file), compiled by scripts/build.ts.  Published as site.<hash>.css, from
`site-style-out'.")
(defconst site-style-out "build/site.hashed.css"
  "`site-style' with its fonts at their hashed names (`site--style').")
(defconst site-fonts
  '(("assets/fonts/Bevan-400.woff2" . "fonts/Bevan-400.woff2")
    ("assets/fonts/LibreFranklin-400.woff2" . "fonts/LibreFranklin-400.woff2"))
  "The fonts (FILE . NAME), both OFL, self-hosted: site.css names each /NAME, and
`site--style' publishes it under a hashed name instead.")
(defconst site-font-preload "fonts/Bevan-400.woff2"
  "The font every page needs (its NAME in `site-fonts'), fetched along with the page.")
(defconst site-img-dir "assets/img/"
  "The pictures: <id>-<width>.webp in each width, and <id>-card.jpg for link previews.
Each is published under a hashed name (`site--pic').")
(defconst site-card-dir "cards/")
(defconst site-card-list "cards.json"
  "The link-preview cards this build needs, for scripts/cards.ts to draw.")
(defconst site-card-version "1"
  "Bumped when scripts/cards.ts changes a card's look, so cards get new names.")
(defconst site-theme-color "#0d1f21")
(defconst site-accents
  '(("garden" . "#7cc4a4") ("grill" . "#e8835f") ("garage" . "#e9b65a"))
  "Each lane's accent colour, which its link-preview cards use (src/site.css has the same).")
(defconst site-default-accent "#e9b65a")
(defconst site-owner "Adam Schaefers"
  "Who writes the blog, for its posts' structured data.")
(defconst site-year-fallback "2026"
  "The footer's year until src/app.ts sets the current one.")

(defconst site-inline-media-rules
  (let ((media "\\.\\(jpe?g\\|png\\|gif\\|webp\\|avif\\|mp4\\|webm\\|m4v\\)\\'"))
    `(("file" . ,media) ("http" . ,media) ("https" . ,media)))
  "Links Org shows in place rather than as links: a link with no description to a
picture ([[file:blog/photo.jpg]]), or to a video, which plays there (`site--format-media').")

(defun site--format-media (format source attributes info)
  "Org's picture in place (FORMAT, `org-html--format-image', with SOURCE, ATTRIBUTES
and INFO), lazily loaded; or for a video, a player.  A picture's or video's
#+ATTR_HTML :class reaches it (wide: `site--alternate-figures')."
  (if (site--video-p source)
      (let ((class (plist-get attributes :class)))
        (format "<video controls playsinline preload=\"metadata\" src=\"%s\"%s></video>"
                (site--attr source)
                (if class (format " class=\"%s\"" (site--attr class)) "")))
    ;; Sized (a picture without its size shifts the page when it arrives) and decoded off the main thread.
    (let* ((name (and (not (string-match-p "\\`https?:" source))
                      (replace-regexp-in-string "\\`file:\\(//\\)?" "" source)))
           ;; Beside the entry, or under content/ (an entry's pictures are named blog/x.jpg there).
           (file (and name (seq-find #'file-exists-p
                                     (list (expand-file-name name)
                                           (expand-file-name name (file-name-directory (directory-file-name default-directory)))))))
           (size (and file (site--image-size file))))
      (let ((out (funcall format source
                          (org-combine-plists `(:loading "lazy" :decoding "async"
                                                ,@(and size (list :width (number-to-string (car size)) :height (number-to-string (cdr size)))))
                                              attributes)
                          info))
            (pic (and name (site--post-pic name ""))))
        ;; Where a WebP set of the picture exists, the page gets it (responsive, hashed, far lighter).
        (if (not pic) out
          (setq out (replace-regexp-in-string " src=\"[^\"]*\"" (format " src=\"%s\" srcset=\"%s\" sizes=\"(min-width: 56rem) 44rem, 100vw\""
                                                                     (alist-get 'src pic) (alist-get 'srcset pic)) out t t))
          (setq out (replace-regexp-in-string " width=\"[0-9]+\"" (format " width=\"%d\"" (alist-get 'width pic)) out t t))
          (replace-regexp-in-string " height=\"[0-9]+\"" (format " height=\"%d\"" (alist-get 'height pic)) out t t))))))
(advice-add 'org-html--format-image :around #'site--format-media)

;;; Pictures

(defconst site--root (file-name-directory (or load-file-name buffer-file-name default-directory))
  "The repository root, where site.el lives.")

(defun site--image-size (file)
  "FILE's (WIDTH . HEIGHT) from its header when it is a JPEG or a PNG, else nil."
  (when (file-exists-p file)
    (with-temp-buffer
      (set-buffer-multibyte nil)
      (insert-file-contents-literally file)
      (let* ((s (buffer-string)) (n (length s)))
        (cond
         ((and (> n 24) (string-prefix-p "\x89PNG" s))
          (cons (+ (ash (aref s 16) 24) (ash (aref s 17) 16) (ash (aref s 18) 8) (aref s 19))
                (+ (ash (aref s 20) 24) (ash (aref s 21) 16) (ash (aref s 22) 8) (aref s 23))))
         ((and (> n 4) (= (aref s 0) #xFF) (= (aref s 1) #xD8))
          (let ((i 2) found)
            (while (and (not found) (< (+ i 9) n))
              (if (/= (aref s i) #xFF) (setq i (1+ i))
                (let ((m (aref s (1+ i))))
                  (cond ((= m #xFF) (setq i (1+ i)))
                        ((or (<= #xD0 m #xD9) (= m 1)) (setq i (+ i 2)))
                        ((and (<= #xC0 m #xCF) (not (memq m '(#xC4 #xC8 #xCC))))
                         (setq found (cons (+ (ash (aref s (+ i 7)) 8) (aref s (+ i 8)))
                                           (+ (ash (aref s (+ i 5)) 8) (aref s (+ i 6))))))
                        (t (setq i (+ i 2 (ash (aref s (+ i 2)) 8) (aref s (+ i 3)))))))))
            found)))))))

(defun site--root ()
  "The repository's root (`site--root', the constant, is the same, for a function call)."
  site--root)

(defun site--post-pic (file alt)
  "The picture set beside a post's picture FILE (blog/NAME.jpg): assets/img/post-NAME-<width>.webp,
as `site--pic' makes it (hashed, responsive), or nil when there is none (the JPEG then stays as it is)."
  (let* ((default-directory (site--root))
         (id (concat "post-" (file-name-base file))))
    (and (file-exists-p (format "%s%s-800.webp" site-img-dir id)) (site--pic id alt))))

(defvar site--assets nil
  "The files given hashed names this build: (FILE . HASHED).")

(defun site--asset (file &optional name)
  "FILE's public NAME (default FILE) with a hash of FILE's contents in it:
build/js/app.js named js/app.js -> js/app.1a2b3c4d5e.js.  scripts/dist.sh publishes the
file under that name (`site-asset-list'), so browsers keep it for good and a
change is a new name."
  (let* ((name (or name file))
         (hash (substring (with-temp-buffer
                            (set-buffer-multibyte nil)
                            (insert-file-contents-literally file)
                            (secure-hash 'sha1 (current-buffer)))
                          0 10))
         (hashed (format "%s.%s.%s" (file-name-sans-extension name) hash (file-name-extension name))))
    (cl-pushnew (cons file hashed) site--assets :test #'equal)
    hashed))

(defun site--webp-size (file)
  "FILE's (WIDTH . HEIGHT), read from its WebP header (lossy, lossless or extended)."
  (with-temp-buffer
    (set-buffer-multibyte nil)
    (insert-file-contents-literally file nil 0 40)
    (let ((s (buffer-string)))
      (pcase (substring s 12 16)
        ("VP8 " (cons (logand (+ (aref s 26) (ash (aref s 27) 8)) #x3fff)
                      (logand (+ (aref s 28) (ash (aref s 29) 8)) #x3fff)))
        ("VP8L" (let ((b (+ (aref s 21) (ash (aref s 22) 8) (ash (aref s 23) 16) (ash (aref s 24) 24))))
                  (cons (1+ (logand b #x3fff)) (1+ (logand (ash b -14) #x3fff)))))
        ("VP8X" (cons (1+ (+ (aref s 24) (ash (aref s 25) 8) (ash (aref s 26) 16)))
                      (1+ (+ (aref s 27) (ash (aref s 28) 8) (ash (aref s 29) 16)))))
        (_ (error "site: %s is not a WebP" file))))))

(defun site--pic (id &optional alt)
  "Picture ID (assets/img/ID-<width>.webp, each width a file) as an alist: src (the
largest up to 1600 wide), srcset, width and height (of src) and ALT.  Every width is
published under a hashed name."
  (let* ((re (format "\\`%s-\\([0-9]+\\)\\.webp\\'" (regexp-quote id)))
         (widths (sort (mapcar (lambda (f) (string-to-number (progn (string-match re f) (match-string 1 f))))
                               (directory-files site-img-dir nil re))
                       #'<)))
    (unless widths (error "site: no picture %s in %s (need %s-<width>.webp)" id site-img-dir id))
    (let* ((url (lambda (w) (concat "/" (site--asset (format "%s%s-%d.webp" site-img-dir id w)
                                                    (format "img/%s-%d.webp" id w)))))
           (main (or (car (last (seq-filter (lambda (w) (<= w 1600)) widths))) (car widths)))
           (size (site--webp-size (format "%s%s-%d.webp" site-img-dir id main))))
      `((id . ,id) (alt . ,(or alt ""))
        (src . ,(funcall url main))
        (srcset . ,(mapconcat (lambda (w) (format "%s %dw" (funcall url w) w)) widths ", "))
        (width . ,(car size)) (height . ,(cdr size))))))

(defun site--img (pic &optional class sizes eager)
  "PIC (`site--pic') as an <img>: lazy unless EAGER (the first thing on a page, which
is also told to load first)."
  (format "<img%s src=\"%s\" srcset=\"%s\" sizes=\"%s\" width=\"%d\" height=\"%d\" alt=\"%s\" %s>"
          (if class (format " class=\"%s\"" class) "")
          (alist-get 'src pic) (alist-get 'srcset pic) (or sizes "100vw")
          (alist-get 'width pic) (alist-get 'height pic) (site--attr (alist-get 'alt pic))
          (if eager "fetchpriority=\"high\" decoding=\"async\"" "loading=\"lazy\" decoding=\"async\"")))

(defun site--wash (id)
  "The tiny blurred-wash picture for ID (assets/img/ID-wash.webp, or its smallest width
as a fallback), hashed and published, as an <img> for a carousel slide's backdrop."
  (let* ((wash (format "%s%s-wash.webp" site-img-dir id))
         (file (if (file-exists-p wash) wash
                 (let* ((re (format "\\`%s-\\([0-9]+\\)\\.webp\\'" (regexp-quote id)))
                        (w (car (sort (mapcar (lambda (f) (string-to-number (progn (string-match re f) (match-string 1 f))))
                                              (directory-files site-img-dir nil re))
                                      #'<))))
                   (unless w (error "site: no wash or picture %s in %s" id site-img-dir))
                   (format "%s%s-%d.webp" site-img-dir id w))))
         (name (concat "img/" (file-name-nondirectory file)))
         (url (concat "/" (site--asset file name)))
         (size (site--webp-size file)))
    (format "<img src=\"%s\" alt=\"\" loading=\"lazy\" decoding=\"async\" width=\"%d\" height=\"%d\">"
            url (car size) (cdr size))))

(defun site--expand-pics (html)
  "HTML with each <!--pic:ID[:eager][~SIZES]|ALT--> (written in an Org export block, where Org
can't make a picture itself) made the picture it names (`site--img'), each
<!--include:PATH--> the contents of the file at PATH (under the repository's root), and each
<!--featured:LANE/SLUG ...--> the featured designs carousel (`site--featured-html')."
  (setq html (replace-regexp-in-string
              "<!--include:\\([a-z0-9./-]+\\)-->"
              (lambda (m)
                (save-match-data
                  (string-match "<!--include:\\([a-z0-9./-]+\\)-->" m)
                  (with-temp-buffer
                    (insert-file-contents (expand-file-name (match-string 1 m) (site--root)))
                    (buffer-string))))
              html t t))
  (setq html (replace-regexp-in-string
              "<!--featured:\\([^>]+\\)-->"
              (lambda (m)
                (save-match-data
                  (string-match "<!--featured:\\([^>]+\\)-->" m)
                  (site--featured-html (split-string (match-string 1 m) "[ \t\n,]+" t))))
              html t t))
  (replace-regexp-in-string
   "<!--pic:\\([a-z0-9-]+\\)\\(:eager\\)?\\(~[^|>]*\\)?|\\([^>]*?\\)-->"
   (lambda (m)
     (save-match-data
       (string-match "<!--pic:\\([a-z0-9-]+\\)\\(:eager\\)?\\(~[^|>]*\\)?|\\([^>]*?\\)-->" m)
       ;; Read every group first: `site--pic' and `site--decode' run their own string-match and would
       ;; overwrite the match data (the eager and sizes markers were silently lost).
       (let ((id (match-string 1 m)) (eager (and (match-string 2 m) t))
             (sizes (and (match-string 3 m) (substring (match-string 3 m) 1)))
             (alt (match-string 4 m)))
         (site--img (site--pic id (site--decode alt)) nil sizes eager))))
   html t t))

(defun site--alternate-figures (html right-first)
  "HTML with each picture or video Org set apart (a div.figure) floated to a side
by turns (right first when RIGHT-FIRST, else left: a post's featured one is on
the right), so the text runs beside them; site.css stacks them on narrow screens.
One whose picture has the class wide (#+ATTR_HTML: :class wide) spans the column
and takes no turn.  Each starts below everything before it (a div.figure-clear
ahead of it, or ahead of its heading when it opens a section), so the text that
follows it starts beside it, not beside the one before."
  (let ((turn (if right-first 0 1))
        (start 0)
        parts)
    (while (string-match "<div\\(?: id=\"[^\"]*\"\\)? class=\"figure\">" html start)
      (let* ((open (match-string 0 html))
             (from (match-beginning 0))
             (to (match-end 0))
             (body (substring html to (or (string-search "</div>" html to) (length html))))
             (side (if (string-match-p "class=\"\\(?:[^\"]* \\)?wide[\" ]" body)
                       "wide"
                     (prog1 (if (cl-evenp turn) "right" "left") (cl-incf turn)))))
        (let ((clear (if (equal side "wide") from (site--section-start html start from))))
          (push (substring html start clear) parts)
          (unless (equal side "wide") (push "<div class=\"figure-clear\"></div>" parts))
          (push (substring html clear from) parts))
        (push (string-replace "class=\"figure\"" (format "class=\"figure %s\"" side) open) parts)
        (setq start to)))
    (push (substring html start) parts)
    (apply #'concat (nreverse parts))))

(defun site--section-start (html start from)
  "Where the heading starts that HTML's figure at FROM opens the section of (only
tags between them), if it is after START; else FROM."
  (let ((before (substring html start from))
        heading)
    (if (not (string-match "</h[3-6]>\\(?:\\s-\\|<[^>]*>\\)*\\'" before))
        from
      (let ((close (match-beginning 0)) (i 0))
        (while (and (string-match "<h[3-6][ >]" before i) (< (match-beginning 0) close))
          (setq heading (match-beginning 0) i (match-end 0)))
        (if heading (+ start heading) from)))))

(defun site--section-footnotes (html)
  "HTML with each footnote taken from Org's list at the end and put at the end of
the section or subsection that first refers to it (a div.footnotes), before
any subsection of its own, so a section's notes follow its text; notes the text
before the first heading refers to follow that text.  HTML without footnotes or
headings comes back as it is."
  (let* ((at (string-search "<div id=\"footnotes\">" html))
         (open "<div id=\"outline-container-[^\"]*\" class=\"outline-[0-9]\">"))
    (if (not (and at (string-match-p open html)))
        html
      (let* ((notes (replace-regexp-in-string "\\(?:\\s-*</div>\\)\\{2\\}\\s-*\\'" "" (substring html at)))
             (body (substring html 0 at))
             defs starts parts)
        ;; Each note, by its number: from its div.footdef to the next one.
        (let ((i 0) found)
          (while (string-match "<div class=\"footdef\"><sup><a id=\"fn\\.\\([^\"]+\\)\"" notes i)
            (push (cons (match-string 1 notes) (match-beginning 0)) found)
            (setq i (match-end 0)))
          (setq found (nreverse found))
          (while found
            (push (cons (caar found)
                        (string-trim (substring notes (cdar found) (and (cadr found) (cdadr found)))))
                  defs)
            (setq found (cdr found))))
        (setq defs (nreverse defs))
        ;; The text before the first heading, then each section's own text.
        (let ((i 0))
          (while (string-match open body i)
            (push (match-beginning 0) starts)
            (setq i (match-end 0))))
        (setq starts (nreverse starts))
        (let ((from 0))
          (dolist (to (append starts (list (length body))))
            (let* ((part (substring body from to))
                   (mine (let ((i 0) ids)
                           (while (string-match "id=\"fnr\\.\\([^\".]+\\)" part i)
                             (let ((def (assoc (match-string 1 part) defs)))
                               (when def (push (cdr def) ids) (setq defs (delq def defs))))
                             (setq i (match-end 0)))
                           (nreverse ids)))
                   (block (and mine (concat "<div class=\"footnotes\">\n"
                                            (mapconcat #'identity mine "\n")
                                            "\n</div>\n"))))
              (push (cond ((not block) part)
                          ;; A section's text: its notes go before the tag that closes it.
                          ((and (> from 0) (string-match "</div>\\s-*\\'" part))
                           (concat (substring part 0 (match-beginning 0)) block (substring part (match-beginning 0))))
                          (t (concat part block)))
                    parts)
              (setq from to))))
        ;; Any note nothing refers to stays at the end.
        (when defs
          (push (concat "<div class=\"footnotes\">\n" (mapconcat #'cdr defs "\n") "\n</div>\n") parts))
        (apply #'concat (nreverse parts))))))

(defmacro site--with-export-settings (&rest body)
  `(let ((user-full-name "Heartland Metal Industries")
         (org-export-with-toc nil)
         (org-export-with-section-numbers nil)
         (org-export-with-tags nil)
         (org-export-time-stamp-file nil)
         (org-export-use-babel nil)
         (org-html-htmlize-output-type nil)
         (org-html-inline-image-rules site-inline-media-rules))
     ,@body))

(defun site--keyword (key)
  "Value of #+KEY in the current Org buffer, or nil if unset or empty."
  (let ((value (cadr (assoc key (org-collect-keywords (list key))))))
    (and value (not (string-empty-p value)) value)))

(defun site--body-html (seed &optional subtreep)
  "The current buffer (or subtree) as body-only HTML.
Org's heading ids are random; SEED keeps them the same from build to build."
  (random seed)
  (string-trim (org-export-as 'html subtreep nil t)))

(defun site--slug-title (slug)
  "\"my-first-post\" -> \"My first post\"."
  (let ((s (replace-regexp-in-string "-" " " slug)))
    (concat (upcase (substring s 0 1)) (substring s 1))))

(defun site--heading-slug (title)
  "\"Don't forget [[#code][how]] to code\" -> \"dont-forget-how-to-code\"."
  (let* ((s (replace-regexp-in-string "\\[\\[\\(?:[^]]*\\]\\[\\)?\\([^]]*\\)\\]\\]" "\\1" title))
         ;; é -> e (decomposed, its accent then dropped with the rest).
         (s (ucs-normalize-NFD-string (downcase s)))
         (s (replace-regexp-in-string "['’]" "" s))
         (s (replace-regexp-in-string "[^a-z0-9]+" "-" s))
         (s (replace-regexp-in-string "\\`-+\\|-+\\'" "" s)))
    (if (string-empty-p s) "section" s)))

(defun site--heading-ids ()
  "Give each heading in the current buffer without a CUSTOM_ID one made from
its title, so its address (which app.ts offers to copy) reads well and stays the
same from build to build, as Org's own random ones don't.  A taken one, or one
the page itself uses, gets a number."
  (let ((taken (list "app" "content" "year" "site-data" "site-nav"
                     "preamble" "postamble" "footnotes"))
        bare)
    (org-map-entries
     (lambda ()
       (let ((id (org-entry-get nil "CUSTOM_ID")))
         (if id (push id taken)
           (push (cons (point-marker) (site--heading-slug (org-get-heading t t t t)))
                 bare)))))
    (dolist (heading (nreverse bare))
      (let* ((base (cdr heading)) (id base) (n 1))
        (while (member id taken)
          (setq n (1+ n) id (format "%s-%d" base n)))
        (push id taken)
        (org-entry-put (car heading) "CUSTOM_ID" id)))))

(defun site--first-paragraph ()
  "Org source of the current buffer's first paragraph, or nil."
  (when-let* ((p (org-element-map (org-element-parse-buffer) 'paragraph
                   #'identity nil t))
              (beg (org-element-property :contents-begin p)))
    (string-trim (buffer-substring-no-properties
                  beg (org-element-property :contents-end p)))))

(defun site--date-label (date)
  "\"2026-10-03\" -> \"October 3, 2026\"."
  (let ((system-time-locale "C"))
    (format-time-string "%B %-d, %Y" (date-to-time (concat date "T12:00:00")))))

(defun site--new-tab (link _backend _info)
  "Open LINK in a new tab if it leaves the site."
  (replace-regexp-in-string "\\`<a href=\"\\(https?:\\)"
                            "<a target=\"_blank\" rel=\"noopener\" href=\"\\1" link t))

(defun site--video-p (address)
  "Whether ADDRESS names a video (by its extension)."
  (string-match-p "\\.\\(mp4\\|webm\\|m4v\\|mov\\)\\'" address))

(defun site--drafts-p ()
  "Whether this build has the drafts: a local one (make run, make build), not CI's
(CI set, as GitHub Actions sets it), nor one with DRAFTS set to anything but 1
(DRAFTS=0 make build: what the site serves)."
  (and (member (getenv "CI") '(nil ""))
       (member (getenv "DRAFTS") '(nil "" "1"))))

(defun site--draft-files (dir)
  "The drafts in DIR's `site-drafts' folder: those without a date first, then the
dated ones newest first, as entries are listed.  None unless `site--drafts-p'."
  (let* ((drafts (expand-file-name site-drafts dir))
         (files (and (site--drafts-p) (file-directory-p drafts)
                     (directory-files drafts nil site-draft-re))))
    (append (seq-remove (lambda (f) (string-match-p site-entry-re f)) files)
            (reverse (seq-filter (lambda (f) (string-match-p site-entry-re f)) files)))))

;;; index.org's views

(defun site--prop (name)
  "The current heading's property NAME, or nil when unset or empty."
  (let ((v (org-entry-get nil name)))
    (and v (not (string-empty-p v)) v)))

(defun site--views ()
  "The :view: sections of the current buffer, in order, each an alist: id, title, html
(with its <!--pic:...--> placeholders made pictures), and the page's preview words
(DESCRIPTION, IMAGE (a picture id), IMAGE_ALT, KICKER, THEME properties).  Those also
tagged :noexport: are switched off; removing the tag switches one back on."
  (let (views)
    (org-map-entries
     (lambda ()
       (let ((id (org-entry-get nil "CUSTOM_ID")))
         (push `((id . ,id)
                 (title . ,(org-get-heading t t t t))
                 (html . ,(site--expand-pics (site--body-html (concat "view:" id) t)))
                 (description . ,(or (site--prop "DESCRIPTION") ""))
                 (image . ,(or (site--prop "IMAGE") "hero"))
                 (alt . ,(or (site--prop "IMAGE_ALT") ""))
                 (kicker . ,(or (site--prop "KICKER") ""))
                 (theme . ,(or (site--prop "THEME") ""))
                 (heading . ,(not (site--prop "HIDE_TITLE"))))
               views)))
     "view-noexport")
    (nreverse views)))

;;; Products: content/products.org (the index and its lanes) and content/products/<lane>/<slug>.org

(defconst site-products-index "content/products.org")
(defconst site-products-dir "content/products/")

(defun site--lane-path (lane) (format "products/%s" (alist-get 'slug lane)))
(defun site--item-path (item) (format "products/%s/%s" (alist-get 'lane item) (alist-get 'slug item)))
(defun site--href (path) (if (string-empty-p path) "/" (concat "/" path "/")))

(defun site--products-index ()
  "The products index file: its words, and its lanes (the level-1 headings), each an alist."
  (with-temp-buffer
    (insert-file-contents site-products-index)
    (setq default-directory (expand-file-name "."))
    (org-mode)
    (let (lanes)
      (org-map-entries
       (lambda ()
         (push `((slug . ,(site--prop "SLUG"))
                 (name . ,(org-get-heading t t t t))
                 (tagline . ,(site--prop "TAGLINE"))
                 (intro . ,(site--prop "INTRO"))
                 (description . ,(or (site--prop "DESCRIPTION") (site--prop "TAGLINE")))
                 (pic . ,(site--prop "PIC"))
                 (alt . ,(or (site--prop "PIC_ALT") "")))
               lanes))
       "LEVEL=1")
      `((title . ,(or (site--keyword "TITLE") "Products"))
        (description . ,(or (site--keyword "DESCRIPTION") ""))
        (image . ,(or (site--keyword "IMAGE") "hero"))
        (alt . ,(or (site--keyword "IMAGE_ALT") ""))
        (intro . ,(or (site--keyword "INTRO") ""))
        (lanes . ,(nreverse lanes))))))

(defun site--item (lane-slug file)
  "The design or idea in FILE (content/products/LANE-SLUG/): its keywords and its text."
  (let ((slug (file-name-sans-extension (file-name-nondirectory file)))
        (org-export-filter-link-functions '(site--new-tab)))
    (with-temp-buffer
      (insert-file-contents file)
      (setq default-directory (expand-file-name (file-name-directory file)))
      (org-mode)
      (site--heading-ids)
      (let ((k #'site--keyword))
        `((slug . ,slug) (lane . ,lane-slug)
          (title . ,(or (funcall k "TITLE") (site--slug-title slug)))
          (stage . ,(or (funcall k "STAGE") "Idea"))
          (summary . ,(or (funcall k "SUMMARY") ""))
          (description . ,(or (funcall k "DESCRIPTION") (funcall k "SUMMARY") ""))
          (order . ,(string-to-number (or (funcall k "ORDER") "99")))
          (pic . ,(funcall k "PIC")) (alt . ,(or (funcall k "PIC_ALT") ""))
          (render . ,(funcall k "RENDER")) (render-alt . ,(or (funcall k "RENDER_ALT") ""))
          (render-note . ,(or (funcall k "RENDER_NOTE") ""))
          ;; Any number of "#+MORE: id|alt text" lines: more renders and scenes, shown under the render.
          (more . ,(org-element-map (org-element-parse-buffer) 'keyword
                     (lambda (kw) (and (equal (org-element-property :key kw) "MORE")
                                       (org-element-property :value kw)))))
          (status . ,(or (funcall k "STATUS") ""))
          (story . ,(funcall k "STORY"))
          (page . ,(not (member (funcall k "PAGE") '("no" "nil"))))
          ;; The page's title is its h1, so the body's own headings start at h2 (no skipped level).
          (html . ,(let ((org-html-toplevel-hlevel 2))
                     (site--expand-pics (site--body-html (format "item:%s/%s" lane-slug slug))))))))))

(defun site--items (lane-slug)
  "LANE-SLUG's items, designs before ideas, each in its ORDER (then by name)."
  (let* ((dir (concat site-products-dir lane-slug "/"))
         (items (and (file-directory-p dir)
                     (mapcar (lambda (f) (site--item lane-slug f))
                             (directory-files dir t "\\`[^.#].*\\.org\\'")))))
    (sort items (lambda (a b)
                  (let ((ia (equal (alist-get 'stage a) "Idea")) (ib (equal (alist-get 'stage b) "Idea")))
                    (cond ((not (eq ia ib)) ib)
                          ((/= (alist-get 'order a) (alist-get 'order b)) (< (alist-get 'order a) (alist-get 'order b)))
                          (t (string< (alist-get 'slug a) (alist-get 'slug b)))))))))

(defun site--chip (stage)
  (format "<p class=\"chip chip-%s\">%s</p>" (downcase (replace-regexp-in-string " " "-" stage)) (site--attr stage)))

(defun site--crumbs (&rest trail)
  "A breadcrumb trail from TRAIL, (NAME . PATH) each; the last is the page itself."
  (format "<nav class=\"crumbs\" aria-label=\"Breadcrumb\">%s</nav>"
          (mapconcat (lambda (c) (format "<a href=\"%s\">%s</a>" (site--href (cdr c)) (site--attr (car c))))
                     trail "<span aria-hidden=\"true\">/</span>")))

(defun site--back-label (long short)
  "One back button's text: LONG on wide screens, SHORT on phones (src/site.css), after its arrow."
  (format "<span aria-hidden=\"true\">←</span> <span class=\"long\">%s</span><span class=\"short\">%s</span>" long short))

(defun site--back-button (&optional lane)
  "The way back, at the top of a lane or product page (owner, 2026-12-12): to the categories on
the front page, and on a product page, with LANE, also to its lane's page (as the press site
does).  Standard buttons in one row; on a phone the labels shorten so both fit side by side."
  (concat "<p class=\"back\"><a class=\"button\" href=\"/#categories\">"
          (site--back-label "Back to categories" "Categories") "</a>"
          (if lane
              (format " <a class=\"button\" href=\"%s\">%s</a>"
                      (site--href (site--lane-path lane))
                      (site--back-label
                       (concat "Back to " (replace-regexp-in-string "\\`The " "the " (alist-get 'name lane) t))
                       (capitalize (alist-get 'slug lane))))
            "")
          "</p>"))

(defvar site--eager-cards 0
  "How many of the next cards drawn get an eager, high-priority picture: the first thing a page
shows (the Products page's first card), which must not wait its turn behind the lazy ones.")

(defun site--item-card (item lane)
  "ITEM's card: its picture, stage, name and summary; a link to its page when it has one."
  (let* ((page (alist-get 'page item))
         (href (site--href (site--item-path item)))
         (pic (site--pic (alist-get 'pic item) (alist-get 'alt item)))
         (eager (when (> site--eager-cards 0) (setq site--eager-cards (1- site--eager-cards)) t))
         (img (site--img pic nil "(min-width: 56rem) 33vw, 100vw" eager)))
    (format "<article class=\"card%s\" data-lane=\"%s\">%s<div class=\"card-body\">%s<h3>%s</h3><p>%s</p></div></article>"
            (if page "" " card-idea") (alist-get 'slug lane)
            (if page (format "<a class=\"card-media\" href=\"%s\" tabindex=\"-1\" aria-hidden=\"true\">%s</a>" href img)
              (format "<div class=\"card-media\">%s</div>" img))
            (site--chip (alist-get 'stage item))
            (if page (format "<a href=\"%s\">%s</a>" href (site--attr (alist-get 'title item)))
              (site--attr (alist-get 'title item)))
            (site--attr (alist-get 'summary item)))))

(defun site--card-grid (items lane)
  (format "<div class=\"cards\">%s</div>" (mapconcat (lambda (i) (site--item-card i lane)) items "")))

(defun site--working-and-ideas (items lane)
  "The lane's items as two groups: the designs (I'm working on it) and the ideas (On the list)."
  (let ((designs (seq-remove (lambda (i) (equal (alist-get 'stage i) "Idea")) items))
        (ideas (seq-filter (lambda (i) (equal (alist-get 'stage i) "Idea")) items)))
    (concat (if designs (format "<h2 class=\"group\">I'm working on it</h2>%s" (site--card-grid designs lane)) "")
            (if ideas (format "<h2 class=\"group\">On the list</h2>%s" (site--card-grid ideas lane)) ""))))

(defun site--lane-view (lane items index)
  "The page of LANE: its picture and intro, and its designs and ideas."
  (let ((slug (alist-get 'slug lane)) (name (alist-get 'name lane)))
    `((id . ,(site--lane-path lane))
      (title . ,name) (heading . t) (theme . ,slug) (kind . lane)
      (description . ,(alist-get 'description lane))
      (image . ,(alist-get 'pic lane)) (alt . ,(alist-get 'alt lane))
      (kicker . "Products")
      (crumbs . ((,(alist-get 'title index) . "products") (,name . ,(site--lane-path lane))))
      (html . ,(concat (site--crumbs (cons (alist-get 'title index) "products"))
                       (site--back-button)
                       (format "<p class=\"lede\">%s</p>" (site--attr (alist-get 'tagline lane)))
                       (format "<figure class=\"banner\">%s</figure>"
                               (site--img (site--pic (alist-get 'pic lane) (alist-get 'alt lane)) nil "(min-width: 72rem) 72rem, 100vw" t))
                       (format "<p>%s</p>" (site--attr (alist-get 'intro lane)))
                       (site--working-and-ideas items lane))))))

(defun site--item-view (item lane index)
  "The page of ITEM (a design with facts, in LANE)."
  (let* ((slug (alist-get 'lane item)) (render (alist-get 'render item))
         (story (alist-get 'story item)))
    `((id . ,(site--item-path item))
      (title . ,(alist-get 'title item)) (heading . t) (theme . ,slug) (kind . product)
      (description . ,(alist-get 'description item))
      (image . ,(alist-get 'pic item)) (alt . ,(alist-get 'alt item))
      (kicker . ,(format "%s · %s" (alist-get 'name lane) (alist-get 'stage item)))
      (crumbs . ((,(alist-get 'title index) . "products") (,(alist-get 'name lane) . ,(site--lane-path lane))
                 (,(alist-get 'title item) . ,(site--item-path item))))
      (html . ,(concat (site--crumbs (cons (alist-get 'title index) "products")
                                     (cons (alist-get 'name lane) (site--lane-path lane)))
                       (site--back-button lane)
                       (site--chip (alist-get 'stage item))
                       (format "<p class=\"lede\">%s</p>" (site--attr (alist-get 'summary item)))
                       (format "<figure class=\"banner\">%s</figure>"
                               (site--img (site--pic (alist-get 'pic item) (alist-get 'alt item)) nil "(min-width: 72rem) 72rem, 100vw" t))
                       (format "<div class=\"product-body\">%s</div>" (alist-get 'html item))
                       (if render
                           (format "<section class=\"render\"><h2 class=\"group\">Design render</h2><figure>%s<figcaption>%s</figcaption></figure></section>"
                                   (site--img (site--pic render (alist-get 'render-alt item)) nil "(min-width: 56rem) 40rem, 100vw")
                                   (site--attr (alist-get 'render-note item)))
                         "")
                       (let ((more (alist-get 'more item)))
                         (if (null more) ""
                           (format "<section class=\"render more\"><h2 class=\"group\">More pictures</h2><div class=\"more-grid\">%s</div></section>"
                                   (mapconcat (lambda (m)
                                                (let* ((bar (string-search "|" m))
                                                       (id (string-trim (substring m 0 bar)))
                                                       (alt (string-trim (substring m (1+ bar)))))
                                                  (format "<figure>%s</figure>"
                                                          (site--img (site--pic id alt) nil "(min-width: 56rem) 36rem, 100vw"))))
                                              more ""))))
                       (if (string-empty-p (alist-get 'status item)) ""
                         (format "<p class=\"product-status\">%s</p>" (site--attr (alist-get 'status item))))
                       (if story (format "<p class=\"story\"><a href=\"/blog/%s/\">Read the story</a></p>" story) "")
                       "<p class=\"cta\"><a href=\"/contact/\">Tell me what you think</a></p>")))))

(defun site--index-view (index lanes lane-items)
  "The Products page: each lane a section of its own (src/app.ts fades the page's accent
to the lane's as it crosses the window)."
  `((id . "products") (title . ,(alist-get 'title index)) (heading . t) (theme . "") (kind . index)
    (description . ,(alist-get 'description index))
    (image . ,(alist-get 'image index)) (alt . ,(alist-get 'alt index)) (kicker . "Products")
    (crumbs . ((,(alist-get 'title index) . "products")))
    (html . ,(concat (format "<p class=\"lede\">%s</p>" (site--attr (alist-get 'intro index)))
                     (mapconcat
                      (lambda (lane)
                        (let ((slug (alist-get 'slug lane)))
                          ;; The first lane's first card is above the fold, the rest below it.
                          (setq site--eager-cards (if (eq lane (car lanes)) 1 0))
                          (format "<section class=\"lane\" id=\"lane-%s\" data-theme=\"%s\"><h2><a href=\"%s\">%s</a></h2><p class=\"lede\">%s</p>%s</section>"
                                  slug slug (site--href (site--lane-path lane)) (site--attr (alist-get 'name lane))
                                  (site--attr (alist-get 'tagline lane))
                                  (site--working-and-ideas (cdr (assoc slug lane-items)) lane))))
                      lanes "")))))

(defun site--product-views ()
  "Every products view: the index, each lane and each design, as `site--views' makes them,
with the lanes under `site--lanes' and the items (alists) under `site--items-by-lane'."
  (let* ((index (site--products-index))
         (lanes (alist-get 'lanes index))
         (lane-items (mapcar (lambda (l) (cons (alist-get 'slug l) (site--items (alist-get 'slug l)))) lanes)))
    (setq site--lanes lanes
          site--items-by-lane lane-items)
    (cons (site--index-view index lanes lane-items)
          (mapcan (lambda (lane)
                    (let ((items (cdr (assoc (alist-get 'slug lane) lane-items))))
                      (cons (site--lane-view lane items index)
                            (mapcar (lambda (i) (site--item-view i lane index))
                                    (seq-filter (lambda (i) (alist-get 'page i)) items)))))
                  lanes))))

(defvar site--lanes nil
  "This build's lanes (alists from `site--products-index').")

(defvar site--items-by-lane nil
  "This build's items: (LANE-SLUG . ITEMS).")

(defun site--featured-item (spec)
  "Look up SPEC (\"LANE/SLUG\") in `site--lanes' and `site--items-by-lane', as (LANE . ITEM)."
  (let* ((parts (split-string spec "/" t))
         (lane-slug (car parts))
         (slug (cadr parts))
         (lane (seq-find (lambda (l) (equal (alist-get 'slug l) lane-slug)) site--lanes))
         (item (and lane (seq-find (lambda (i) (equal (alist-get 'slug i) slug))
                                   (cdr (assoc lane-slug site--items-by-lane))))))
    (unless (and lane item (alist-get 'page item))
      (error "site: featured design %s not found (or has no page)" spec))
    (cons lane item)))

(defun site--featured-html (specs)
  "The home page's featured designs carousel for SPECS (a list of \"LANE/SLUG\" strings),
built like press.merecatholicity.com's Featured reads: each design's picture on a blurred
wash of itself, its words beside it, scrolling and snapping natively; src/carousel.ts adds
the arrows, dots, drag, ring wrap and slow turn."
  (let* ((pairs (mapcar #'site--featured-item specs))
         (n (length pairs)))
    (if (= n 0) ""
      (concat
       "<section class=\"featured\" aria-roledescription=\"carousel\" aria-labelledby=\"featured-head\">"
       "<h2 class=\"rule-head\" id=\"featured-head\"><span>Featured designs</span></h2>"
       "<div class=\"featured-track\" tabindex=\"0\" aria-live=\"off\">"
       (let ((i 0))
         (mapconcat
          (lambda (pair)
            (setq i (1+ i))
            (let* ((lane (car pair))
                   (item (cdr pair))
                   (slug (alist-get 'slug lane))
                   (lane-name (alist-get 'name lane))
                   (lane-href (site--href (site--lane-path lane)))
                   (href (site--href (site--item-path item)))
                   (title (alist-get 'title item))
                   (pic-id (alist-get 'pic item))
                   (pic (site--pic pic-id (alist-get 'alt item)))
                   (img (site--img pic nil "(max-width: 45rem) calc(100vw - 4.5rem), min(30rem, 44vw)"))
                   (more-label (concat "More in " (replace-regexp-in-string "\\`The " "the " lane-name t))))
              (format "<article class=\"slide\" data-theme=\"%s\" aria-roledescription=\"slide\" aria-label=\"%d of %d: %s\"><div class=\"slide-wash\" aria-hidden=\"true\">%s</div><a class=\"slide-media\" href=\"%s\" tabindex=\"-1\" aria-hidden=\"true\">%s</a><div class=\"slide-text\"><p class=\"slide-kicker\">%s</p><h3 class=\"slide-title\"><a href=\"%s\">%s</a></h3><p class=\"slide-lead\">%s</p><p class=\"slide-actions\"><a class=\"button\" href=\"%s\">See the design</a><a class=\"slide-more\" href=\"%s\">%s</a></p></div></article>"
                      slug i n (site--attr title)
                      (site--wash pic-id)
                      href img
                      (site--attr lane-name)
                      href (site--attr title)
                      (site--attr (alist-get 'summary item))
                      href lane-href (site--attr more-label))))
          pairs ""))
       "</div>"
       "<div class=\"featured-nav\">"
       "<button type=\"button\" class=\"featured-step\" data-step=\"-1\" aria-label=\"Previous design\">‹</button>"
       "<span class=\"featured-dots\">"
       (let ((i -1))
         (mapconcat
          (lambda (pair)
            (setq i (1+ i))
            (let ((slug (alist-get 'slug (car pair)))
                  (title (alist-get 'title (cdr pair))))
              (format "<button type=\"button\" class=\"featured-dot\" data-theme=\"%s\" data-to=\"%d\" aria-label=\"Show %s\"%s></button>"
                      slug i (site--attr title) (if (= i 0) " aria-current=\"true\"" ""))))
          pairs ""))
       "</span>"
       "<button type=\"button\" class=\"featured-step\" data-step=\"1\" aria-label=\"Next design\">›</button>"
       "</div></section>"))))


;;; Collections

(defun site--entries (route dir &optional drafts)
  "Every entry in DIR, newest first; with DRAFTS, its drafts instead
(`site--draft-files'), each marked draft.  ROUTE seeds their heading ids."
  (let ((org-export-filter-link-functions '(site--new-tab))
        entries)
    (dolist (file (if drafts (site--draft-files dir)
                    (and (file-directory-p dir) (reverse (directory-files dir nil site-entry-re)))))
      (let* ((dated (string-match site-entry-re file))
             (date (and dated (match-string 1 file)))
             (name (if dated (match-string 2 file) (file-name-sans-extension file)))
             (slug (file-name-sans-extension file))
             (dir (if drafts (expand-file-name site-drafts dir) dir)))
        (with-temp-buffer
          (insert-file-contents (expand-file-name file dir))
          (setq default-directory (expand-file-name dir))
          (org-mode)
          (site--heading-ids)
          (let* ((description (site--keyword "DESCRIPTION"))
                 (excerpt (or description (site--first-paragraph)))
                 (featured (site--keyword "FEATURED"))
                 ;; Link previews want a JPEG or PNG.
                 (image (or (site--keyword "IMAGE")
                            (and featured (string-match-p "\\.\\(jpe?g\\|png\\)\\'" featured) featured))))
            (push `((slug . ,slug)
                    ,@(and date `((date . ,date) (dateLabel . ,(site--date-label date))))
                    (title . ,(or (site--keyword "TITLE") (site--slug-title name)))
                    (excerpt . ,(if excerpt
                                    (string-trim (org-export-string-as excerpt 'html t))
                                  ""))
                    ;; The entry title is the page's h1, so the entry's own
                    ;; top-level headings start at h2.
                    (html . ,(concat
                              (let ((org-html-toplevel-hlevel 2))
                                (site--alternate-figures
                                 (site--section-footnotes (site--body-html (format "%s:%s" route slug)))
                                 (not featured)))
                              (site--license-html (site--keyword "LICENSE") (site--keyword "LICENSE_URL"))))
                    ,@(and featured `((featured . ,featured)))
                    ,@(let* ((pic (and featured (site--post-pic featured "")))
                             (size (if pic (cons (alist-get 'width pic) (alist-get 'height pic))
                                     (and featured (site--image-size (expand-file-name (concat site-content featured) (site--root)))))))
                        (append (and size `((featuredWidth . ,(car size)) (featuredHeight . ,(cdr size))))
                                (and pic `((featuredSrc . ,(alist-get 'src pic)) (featuredSrcset . ,(alist-get 'srcset pic))))))
                    ;; Under the featured picture: the description, never the
                    ;; first paragraph, which is right beside it.
                    ,@(and featured description
                           `((caption . ,(string-trim (org-export-string-as description 'html t)))))
                    ,@(and image `((image . ,image)))
                    ,@(and drafts '((draft . t))))
                  entries)))))
    (nreverse entries)))

;; An entry's #+LICENSE (and #+LICENSE_URL, its deed) closes its text, where
;; readers look for terms; the PDF prints the same on its copyright page.
(defun site--license-html (license url)
  "LICENSE as the entry's closing notice, linked to URL, or \"\" without one."
  (if (not license) ""
    (let ((text (xml-escape-string license)))
      (format "\n<p class=\"post-license\">%s</p>\n"
              (if url (format "<a href=\"%s\">%s</a>" (xml-escape-string url) text) text)))))

(defun site--collection (route plist)
  "Collection ROUTE: its index file's title, intro and page size, and entries, and
its drafts when the build has them (`site--drafts-p')."
  (with-temp-buffer
    (insert-file-contents (plist-get plist :index))
    (org-mode)
    (let* ((per-page (string-to-number (or (site--keyword "POSTS_PER_PAGE") "")))
           (entries (site--entries route (plist-get plist :dir)))
           (drafts (site--entries route (plist-get plist :dir) t)))
      (dolist (d drafts)
        (when (seq-find (lambda (e) (equal (alist-get 'slug e) (alist-get 'slug d))) entries)
          (error "site: %s%s%s.org is live already, at the same address" (plist-get plist :dir) site-drafts (alist-get 'slug d))))
      `((title . ,(or (site--keyword "TITLE") (plist-get plist :name)))
        (description . ,(or (site--keyword "DESCRIPTION") ""))
        (image . ,(or (site--keyword "IMAGE") ""))
        (intro . ,(site--expand-pics (site--body-html (symbol-name route))))
        (perPage . ,(if (> per-page 0) per-page site-default-per-page))
        (entries . ,(vconcat entries))
        ,@(and drafts `((drafts . ,(vconcat drafts))))))))

;;; RSS

(defun site--absolute-urls (html)
  "HTML with its site-relative href, src and poster attributes made absolute."
  (replace-regexp-in-string
   "\\(\\(?:href\\|src\\|poster\\)=\"\\)/?\\([^\"#/][^\":]*\"\\)"
   (lambda (m) (concat (match-string 1 m) site-url (match-string 2 m)))
   html t t))

(defun site--rss-date (date)
  "\"2026-10-03\" -> \"Sat, 03 Oct 2026 12:00:00 +0000\"."
  (let ((system-time-locale "C"))
    (format-time-string "%a, %d %b %Y 12:00:00 +0000"
                        (date-to-time (concat date "T12:00:00Z")) t)))

(defun site--cdata (s)
  (concat "<![CDATA[" (string-replace "]]>" "]]]]><![CDATA[>" s) "]]>"))

(defun site--entry-full-html (entry)
  "ENTRY's full HTML: its featured picture, if it has one, above its text."
  (let ((featured (alist-get 'featured entry)))
    (concat (if featured (format "<p><img src=\"%s\" alt=\"\"></p>\n" featured) "")
            (alist-get 'html entry))))

(defun site--url (path)
  "PATH as an address: itself when it already is one, else under `site-url'."
  (if (string-match-p "\\`https?://" path) path (concat site-url path)))

(defun site--write-feed (collections)
  "Write `site-feed': every entry of COLLECTIONS, newest first, in full."
  (let ((items (sort (mapcan (lambda (c)
                               (mapcar (lambda (e) (list (car c) e))
                                       (alist-get 'entries (cdr c))))
                             collections)
                     ;; Stable, so same-day entries keep collection order.
                     (lambda (a b) (string> (alist-get 'date (cadr a))
                                            (alist-get 'date (cadr b)))))))
    (with-temp-file (site--out site-feed)
      (insert "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
              "<rss version=\"2.0\" xmlns:atom=\"http://www.w3.org/2005/Atom\" xmlns:content=\"http://purl.org/rss/1.0/modules/content/\">\n"
              "<channel>\n"
              "  <title>Heartland Metal Industries</title>\n"
              "  <link>" site-url "</link>\n"
              "  <description>Posts from Heartland Metal Industries: metal things for the garden, the grill and the garage.</description>\n"
              "  <language>en</language>\n"
              "  <atom:link href=\"" site-url site-feed "\" rel=\"self\" type=\"application/rss+xml\"/>\n")
      ;; The newest entry's date rather than the clock, so rebuilds are identical.
      (when items
        (insert "  <lastBuildDate>" (site--rss-date (alist-get 'date (cadr (car items)))) "</lastBuildDate>\n"))
      (pcase-dolist (`(,route ,entry) items)
        (let* ((url (format "%s%s/%s/" site-url route (alist-get 'slug entry)))
               (guid url))
          (insert "  <item>\n"
                  "    <title>" (xml-escape-string (alist-get 'title entry)) "</title>\n"
                  "    <link>" url "</link>\n"
                  "    <guid isPermaLink=\"true\">" guid "</guid>\n"
                  "    <pubDate>" (site--rss-date (alist-get 'date entry)) "</pubDate>\n"
                  "    <category>" (plist-get (alist-get route site-collections) :name) "</category>\n"
                  "    <description>" (site--cdata (site--absolute-urls (alist-get 'excerpt entry))) "</description>\n"
                  "    <content:encoded>" (site--cdata (site--absolute-urls (site--entry-full-html entry))) "</content:encoded>\n")
          (insert "  </item>\n")))
      (insert "</channel>\n</rss>\n"))))
;;; Pages and link previews

;; Link previews (social media, chat apps) and search crawlers read a page's HTML without
;; running its JavaScript, and drop everything after #.  So every view, product, entry and
;; page of a listing has an address of its own, and the build writes the page there
;; (build/products/garage/index.html, build/blog/<slug>/index.html, ...): index.html again,
;; with that view's title, description, picture and structured data, and the view itself
;; drawn into <main> when it is HTML the build writes (the views and the products).
;; src/app.ts shows the view an address names, and links between views switch in place, so
;; the address bar always holds an address that previews right.  The page has
;; <base href="/">, so its relative links reach the same files from every address.
;; 404.html, the same again, catches any other path.  The pages made are listed in
;; build/share-pages.txt, which scripts/dist.sh copies from.
;;
;; Every page has its own 1200x630 card (scripts/cards.ts draws them from build/cards.json,
;; which this build writes): the page's title and words beside its picture, named by a
;; hash of what is on it.  The picture is a view's IMAGE property (a picture id), a
;; product's picture, or a post's #+IMAGE / #+FEATURED picture.

(defconst site-tabs
  '(("home" "/" "Home")
    ("products" "/products/" "Products")
    ("blog" "/blog/" "Blog")
    ("about" "/about/" "About")
    ("contact" "/contact/" "Contact"))
  "The menu, in order: each tab's route (TABS in src/app.ts says what it shows), address
and label.  Home is a link in the menu too (src/app.ts marks it open on the front page, like the logo).  The labels reach src/app.ts in #site-data.")

(defvar site--sections nil
  "This build's views as src/app.ts draws them: (ID . HTML).")

(defun site--tabs ()
  "The tabs of `site-tabs' this build shows: a collection's, or a view's when published."
  (seq-filter (lambda (tab)
                (or (assq (intern (car tab)) site-collections)
                    (assoc (car tab) site--sections)))
              site-tabs))

(defconst site-share-list "share-pages.txt")
(defconst site-page-tags "<!-- site: preview tags -->"
  "Stands in the exported page for each page's preview tags.")
(defconst site-sitemap-description "Every page, product and post on heartlandmetalindustries.com.")

(defun site--decode (text)
  "TEXT with the few HTML entities Org writes turned back into characters."
  (let ((case-fold-search nil))
    (dolist (e '(("&lt;" . "<") ("&gt;" . ">") ("&quot;" . "\"") ("&#39;" . "'") ("&nbsp;" . " ") ("&amp;" . "&")) text)
      (setq text (string-replace (car e) (cdr e) text)))))

(defun site--summary (html &optional max)
  "HTML as one plain line of at most MAX (200) characters, cut at a word."
  (let* ((max (or max 200))
         (text (string-trim (replace-regexp-in-string "[ \t\n]+" " " (site--decode (replace-regexp-in-string "<[^>]*>" " " html))))))
    (if (<= (length text) max) text
      (concat (string-trim-right (replace-regexp-in-string "[ ,;:]+[^ ]*\\'" "" (substring text 0 max))) "…"))))

(defun site--plain-title (title)
  "TITLE without the emoji in front: \"🛒 Store\" -> \"Store\", \"✉️ Inquiries\" -> \"Inquiries\"."
  (let ((text (string-trim (site--decode title))))
    ;; Up to the first letter or digit (an emoji can be several characters: ✉ and its variation selector).
    (while (and (> (length text) 0)
                (not (memq (get-char-code-property (aref text 0) 'general-category) '(Lu Ll Lt Lm Lo Nd Nl No))))
      (setq text (substring text 1)))
    (string-trim text)))

(defun site--first-paragraph-html (html)
  "The first <p> of HTML, or \"\"."
  (if (string-match "<p>\\(\\(?:.\\|\n\\)*?\\)</p>" html) (match-string 1 html) ""))

(defun site--attr (text)
  "TEXT for a double-quoted attribute."
  (replace-regexp-in-string "[&\"<>]" (lambda (c) (pcase c ("&" "&amp;") ("\"" "&quot;") ("<" "&lt;") (_ "&gt;"))) text t t))

(defun site--cdn-path (path) (concat site-url path))

(defun site--json (data)
  "DATA as JSON that is safe inside a <script> element."
  (let ((json-encoding-pretty-print nil))
    (string-replace "</" "<\\/" (json-encode data))))

(defvar site--cards nil
  "This build's link-preview cards: NAME -> spec (an alist), written to `site-card-list'.")

(defun site--card-source (image)
  "The file a card's picture comes from: IMAGE is a picture id (its -card.jpg) or a path
under content/ (a post's picture, a JPEG or PNG)."
  (let ((file (if (string-match-p "[/.]" image)
                  (concat site-content image)
                (format "%s%s-card.jpg" site-img-dir image))))
    (unless (file-exists-p file) (error "site: the card picture %s is missing (%s)" image file))
    file))

(defun site--card (page)
  "PAGE's link-preview card: register it, and return its address under `site-url'."
  (let* ((image (alist-get 'image page))
         (file (site--card-source image))
         (kicker (or (alist-get 'kicker page) ""))
         (title (alist-get 'title page))
         (line (site--summary (alist-get 'description page) 120))
         (accent (or (cdr (assoc (alist-get 'theme page) site-accents)) site-default-accent))
         (hash (substring (secure-hash 'sha1
                                       (concat site-card-version "\0" kicker "\0" title "\0" line "\0" accent "\0"
                                               (with-temp-buffer
                                                 (set-buffer-multibyte nil)
                                                 (insert-file-contents-literally (expand-file-name "static/logo/mark.svg" site--root))
                                                 (buffer-string))
                                               (with-temp-buffer
                                                 (set-buffer-multibyte nil)
                                                 (insert-file-contents-literally file)
                                                 (buffer-string))))
                          0 10))
         (slug (let ((p (alist-get 'path page))) (if (string-empty-p p) "home" (string-replace "/" "-" p))))
         (name (format "%s%s.%s.jpg" site-card-dir slug hash)))
    (puthash name `((name . ,name) (image . ,file) (kicker . ,kicker) (title . ,title) (line . ,line) (accent . ,accent))
             site--cards)
    (concat site-url name)))

(defun site--ld-org ()
  `((\@type . "Organization") (\@id . ,(concat site-url "#org"))
    (name . ,site-name) (url . ,site-url)
    (logo . ((\@type . "ImageObject") (url . ,(concat site-url "icon-512.png"))))
    (description . ,"Heartland Metal Industries designs metal things for the garden, the grill and the garage.")
    (sameAs . ["https://adamschaefers.com"])))

(defun site--ld (page url image)
  "PAGE's structured data: the organization everywhere, the site on the home page, the
product on a product's page, the post on a post's, and a breadcrumb trail on every page
but the home page."
  (let* ((kind (alist-get 'kind page)) (title (alist-get 'title page))
         (description (alist-get 'description page))
         (crumbs (alist-get 'crumbs page))
         (graph (list (site--ld-org))))
    (when (eq kind 'home)
      (push `((\@type . "WebSite") (\@id . ,(concat site-url "#site")) (name . ,site-name) (url . ,site-url)
              (publisher . ((\@id . ,(concat site-url "#org")))))
            graph))
    (when (eq kind 'product)
      (push `((\@type . "Product") (\@id . ,(concat url "#product")) (name . ,title) (description . ,description)
              (image . [,image]) (url . ,url) (brand . ((\@id . ,(concat site-url "#org")))))
            graph))
    (when (eq kind 'entry)
      (push `((\@type . "BlogPosting") (\@id . ,(concat url "#post")) (headline . ,title) (description . ,description)
              (datePublished . ,(alist-get 'date page)) (dateModified . ,(alist-get 'date page))
              (image . [,image]) (mainEntityOfPage . ,url)
              (author . ((\@type . "Person") (name . ,site-owner) (url . "https://adamschaefers.com")))
              (publisher . ((\@id . ,(concat site-url "#org")))))
            graph))
    (when crumbs
      (push `((\@type . "BreadcrumbList") (\@id . ,(concat url "#crumbs"))
              (itemListElement
               . ,(vconcat (cl-loop for c in (cons (cons "Home" "") crumbs) for i from 1
                                    collect `((\@type . "ListItem") (position . ,i) (name . ,(car c))
                                              (item . ,(concat site-url (if (string-empty-p (cdr c)) "" (concat (cdr c) "/")))))))))
            graph))
    (format "<script type=\"application/ld+json\">%s</script>"
            (site--json `((\@context . "https://schema.org") (\@graph . ,(vconcat (nreverse graph))))))))

(defconst site-social-video '("video/hero-social-v3.mp4" 1280 720)
  "The home page's link preview plays this file where the platform can (Open Graph video: Discord,
Telegram and others; the rest show the card image, which stays in every page's tags): a small
progressive MP4 of the hero loop (the HLS ladder is for this site's own pages; crawlers want a file).")

(defun site--meta (page)
  "PAGE's tags: description, canonical, Open Graph, Twitter, and structured data."
  (let* ((path (alist-get 'path page))
         (title (alist-get 'full-title page))
         (description (alist-get 'description page))
         (url (concat site-url (if (string-empty-p path) "" (concat path "/"))))
         (image (site--card page))
         (alt (alist-get 'alt page))
         (video (and (string-empty-p path) site-social-video))
         (type (cond (video "video.other") ((eq (alist-get 'kind page) 'entry) "article") (t "website"))))
    (mapconcat
     #'identity
     (append
      (list (format "<meta name=\"description\" content=\"%s\">" (site--attr description))
            (format "<link rel=\"canonical\" href=\"%s\">" url)
            (format "<meta property=\"og:site_name\" content=\"%s\">" site-name)
            (format "<meta property=\"og:type\" content=\"%s\">" type)
            "<meta property=\"og:locale\" content=\"en_US\">"
            (format "<meta property=\"og:title\" content=\"%s\">" (site--attr title))
            (format "<meta property=\"og:description\" content=\"%s\">" (site--attr description))
            (format "<meta property=\"og:url\" content=\"%s\">" url)
            (format "<meta property=\"og:image\" content=\"%s\">" image)
            "<meta property=\"og:image:width\" content=\"1200\">"
            "<meta property=\"og:image:height\" content=\"630\">"
            (format "<meta property=\"og:image:alt\" content=\"%s\">" (site--attr alt)))
      (and video
           (list (format "<meta property=\"og:video\" content=\"%s%s\">" site-url (car video))
                 (format "<meta property=\"og:video:secure_url\" content=\"%s%s\">" site-url (car video))
                 "<meta property=\"og:video:type\" content=\"video/mp4\">"
                 (format "<meta property=\"og:video:width\" content=\"%d\">" (nth 1 video))
                 (format "<meta property=\"og:video:height\" content=\"%d\">" (nth 2 video))))
      (list "<meta name=\"twitter:card\" content=\"summary_large_image\">"
            (format "<meta name=\"twitter:title\" content=\"%s\">" (site--attr title))
            (format "<meta name=\"twitter:description\" content=\"%s\">" (site--attr description))
            (format "<meta name=\"twitter:image\" content=\"%s\">" image)
            (format "<meta name=\"twitter:image:alt\" content=\"%s\">" (site--attr alt)))
      (and (eq (alist-get 'kind page) 'entry)
           (list (format "<meta property=\"article:published_time\" content=\"%s\">" (alist-get 'date page))
                 (format "<meta property=\"article:author\" content=\"%s\">" site-owner)))
      (list (site--ld page url image)))
     "\n")))

(defun site--page-for-view (view fallback)
  "VIEW (`site--views', `site--product-views') as a page to make."
  (let* ((id (alist-get 'id view))
         (path (if (equal id "home") "" id))
         (title (site--plain-title (alist-get 'title view)))
         (summary (site--summary (site--first-paragraph-html (alist-get 'html view)))))
    `((path . ,path) (title . ,title)
      (full-title . ,(if (equal id "home") site-name (format "%s · %s" title site-name)))
      (description . ,(cond ((not (string-empty-p (alist-get 'description view))) (alist-get 'description view))
                            ((not (string-empty-p summary)) summary)
                            (t fallback)))
      (image . ,(alist-get 'image view))
      (alt . ,(if (string-empty-p (alist-get 'alt view)) title (alist-get 'alt view)))
      (kind . ,(or (alist-get 'kind view) (if (equal id "home") 'home 'view)))
      (kicker . ,(cond ((not (string-empty-p (or (alist-get 'kicker view) ""))) (alist-get 'kicker view))
                       ((equal id "home") "Garden, grill and garage") (t "")))
      (theme . ,(or (alist-get 'theme view) ""))
      (crumbs . ,(or (alist-get 'crumbs view)
                     (unless (equal id "home") `((,title . ,path))))))))

(defun site--entry-page (route entry fallback)
  "ENTRY's page in collection ROUTE."
  (let* ((excerpt (site--summary (alist-get 'excerpt entry)))
         (title (site--plain-title (alist-get 'title entry)))
         (collection (plist-get (alist-get (intern route) site-collections) :name))
         (path (concat route "/" (alist-get 'slug entry))))
    `((path . ,path) (title . ,title) (full-title . ,(format "%s · %s" title site-name))
      (description . ,(if (string-empty-p excerpt) fallback excerpt))
      (image . ,(or (alist-get 'image entry) "hero"))
      (alt . ,(format "%s, a post on the %s blog" title site-name))
      (kind . entry) (date . ,(alist-get 'date entry))
      (kicker . ,(format "%s%s" collection (if (alist-get 'dateLabel entry) (format " · %s" (alist-get 'dateLabel entry)) "")))
      (theme . "") (crumbs . ((,collection . ,route) (,title . ,path))))))

(defun site--share-pages (views collections fallback)
  "Every page to make, as alists (`site--meta' reads them): each view, the sitemap, each
collection's listing, the later pages of it, and its entries."
  (append
   (mapcar (lambda (v) (site--page-for-view v fallback)) views)
   `(((path . "sitemap") (title . "Sitemap") (full-title . ,(format "Sitemap · %s" site-name))
      (description . ,site-sitemap-description) (image . "hero") (alt . "Sitemap") (kind . view)
      (kicker . "Sitemap") (theme . "") (crumbs . (("Sitemap" . "sitemap")))))
   (mapcan
    (lambda (c)
      (let* ((route (symbol-name (car c))) (col (cdr c))
             (intro (site--summary (alist-get 'intro col)))
             (title (site--plain-title (alist-get 'title col)))
             (description (cond ((not (string-empty-p (alist-get 'description col))) (alist-get 'description col))
                                ((not (string-empty-p intro)) intro)
                                (t fallback)))
             (image (if (string-empty-p (alist-get 'image col)) "hero" (alist-get 'image col)))
             (pages (max 1 (ceiling (length (alist-get 'entries col)) (float (alist-get 'perPage col))))))
        (append
         (list `((path . ,route) (title . ,title) (full-title . ,(format "%s · %s" title site-name))
                 (description . ,description) (image . ,image) (alt . ,title) (kind . view)
                 (kicker . ,title) (theme . "") (crumbs . ((,title . ,route)))))
         (mapcar (lambda (n)
                   `((path . ,(format "%s/%d" route n)) (title . ,(format "%s, page %d" title n))
                     (full-title . ,(format "%s, page %d · %s" title n site-name))
                     (description . ,description) (image . ,image) (alt . ,title) (kind . view)
                     (kicker . ,title) (theme . "") (crumbs . ((,title . ,route) (,(format "Page %d" n) . ,(format "%s/%d" route n))))))
                 (number-sequence 2 pages))
         (mapcar (lambda (e) (site--entry-page route e fallback)) (append (alist-get 'entries col) nil)))))
    collections)))

(defun site--draft-pages (collections fallback)
  "The drafts' pages, as `site--share-pages' lists pages: not in the sitemap."
  (mapcan (lambda (c)
            (mapcar (lambda (d) (site--entry-page (symbol-name (car c)) d fallback))
                    (alist-get 'drafts (cdr c))))
          collections))

(defun site--page (template page-title tags path theme)
  "TEMPLATE (index.org's export) with PAGE-TITLE and TAGS, a page's preview tags, its
THEME (a lane's, or none) on <html>, framed for the page at PATH (`site--frame')."
  (unless (and (string-match "<title>[^<]*</title>" template)
               (string-search site-page-tags template))
    (error "site: no <title> or %s in the exported page" site-page-tags))
  (let ((html (string-replace site-page-tags tags
                              (replace-match (concat "<title>" (site--attr page-title) "</title>") t t template))))
    (when (and theme (not (string-empty-p theme)))
      (setq html (string-replace "<html lang=\"en\">" (format "<html lang=\"en\" data-theme=\"%s\">" theme) html)))
    (site--frame html path)))

;;; The frame: the menu, and the view drawn before the script runs

(defun site--svg-box (file)
  "The width and height in the viewBox of the SVG FILE (under static/), as (W . H)."
  (with-temp-buffer
    (insert-file-contents (expand-file-name (concat "static/" file) site--root))
    (if (re-search-forward "viewBox=\"[-0-9.]+ [-0-9.]+ \\([0-9.]+\\) \\([0-9.]+\\)\"" nil t)
        (cons (string-to-number (match-string 1)) (string-to-number (match-string 2)))
      (error "site: no viewBox in %s" file))))

(defun site--logo-img (file class height alt)
  "An <img> of the SVG FILE (under static/) at HEIGHT px, its width kept in proportion."
  (let* ((box (site--svg-box file)) (w (round (* height (/ (car box) (cdr box))))))
    (format "<img class=\"%s\" src=\"/%s\" width=\"%d\" height=\"%d\" alt=\"%s\" decoding=\"async\">"
            class file w height alt)))

(defun site--nav ()
  "The header: the name as a link home and the menu, static HTML on
every page (there before the script runs, and crawlers read it).  src/app.ts marks the
open tab (aria-current), and `site--frame' marks it first for a page that has one."
  (concat "<nav id=\"site-nav\" class=\"site-nav\" aria-label=\"Main\">"
          (format "<a class=\"brand\" href=\"/\" data-route=\"home\">%s</a>" (site--logo-img "logo/lockup-horizontal.svg" "brand-logo" 52 site-name))
          "<div class=\"site-tabs\">"
          (mapconcat (pcase-lambda (`(,route ,href ,label))
                       (format "<a href=\"%s\" data-route=\"%s\">%s</a>" href route label))
                     (site--tabs) "")
          "</div></nav>"))

(defun site--footer ()
  "The footer: the strip of dusk across the bottom, the links, and the name with the year
(src/app.ts keeps the year current; `site-year-fallback' until it runs)."
  (let ((strip (site--pic "strip" "")))
    (concat
     (format "<div class=\"strip\" aria-hidden=\"true\">%s</div>"
             (replace-regexp-in-string "alt=\"\"" "alt=\"\"" (site--img strip nil "100vw")))
     "<div class=\"foot\"><nav class=\"foot-links\" aria-label=\"Footer\">"
     "<a href=\"/\">Home</a><a href=\"/products/\">Products</a><a href=\"/blog/\">Blog</a><a href=\"/about/\">About</a>"
     "<a href=\"/contact/\">Contact</a></nav>"
     (format "<p class=\"copyright\">%s <span>© <span id=\"year\">%s</span> %s</span></p></div>" (site--logo-img "logo/mark.svg" "foot-mark" 32 "") site-year-fallback site-name))))

(defun site--section-html (view)
  "VIEW as src/app.ts's `section' draws it: wrapped the way Org exports a section, with
the title as the page's h1, so site.css's rules apply."
  (let* ((id (alist-get 'id view)) (cid (string-replace "/" "-" id)))
    (format "<div id=\"outline-container-%s\" class=\"outline-2\">%s<div class=\"outline-text-2\" id=\"text-%s\">%s</div></div>"
            cid
            (if (alist-get 'heading view) (format "<h1>%s</h1>" (site--attr (alist-get 'title view))) "")
            cid (alist-get 'html view))))


;;; Pre-rendered views: a collection's listing, its entries, the sitemap and the 404 page
;;
;; src/app.ts draws these too (listing, single, sitemap, notFound there), and takes over the
;; page's own copy on a first load without redrawing it. They are written here, with the same
;; markup and utility classes, so the first paint has the content (no empty page that fills in
;; and moves the footer, and text for crawlers and visitors without a script). Keep the two
;; in step.

(defconst site--title-link "text-sand no-underline hover:text-turq")
(defconst site--note-card "mt-6 rounded-xl bg-mesa px-7 py-6 text-dust inset-ring inset-ring-ridge")
(defconst site--pager-link "whitespace-nowrap rounded-full bg-mesa px-5 py-2 font-semibold text-sand no-underline inset-ring inset-ring-ridge hover:text-turq hover:inset-ring-turq")
(defconst site--post-link "block rounded-lg bg-mesa px-5 py-4 leading-[1.5] font-semibold text-sand no-underline inset-ring inset-ring-ridge hover:text-turq hover:inset-ring-turq")
(defconst site--post-link-label "mb-1 block text-[.875rem] font-normal text-dust")
(defconst site--media-classes "[&_img]:block [&_img]:h-auto [&_img]:w-full [&_img]:bg-mesa narrow:[&_img]:mx-auto narrow:[&_img]:max-h-[75vh] narrow:[&_img]:w-full narrow:[&_img]:max-w-full narrow:[&_img]:object-contain")

(defun site--route-address (route &optional rest)
  (cond ((equal route "home") "/")
        ((and rest (not (equal rest ""))) (format "/%s/%s/" route rest))
        (t (format "/%s/" route))))

(defun site--page-href (route n)
  (site--route-address route (and (> n 1) n)))

(defun site--dated (e cls)
  (if (alist-get 'draft e)
      (format "<span class=\"%s font-semibold text-chile\">Draft%s</span>" cls
              (if (alist-get 'dateLabel e)
                  (format " <span class=\"font-normal text-dust\">· %s</span>" (alist-get 'dateLabel e)) ""))
    (format "<time class=\"%s text-dust\" datetime=\"%s\">%s</time>" cls (alist-get 'date e) (alist-get 'dateLabel e))))

(defun site--sized-img (src width height &optional attrs)
  (format "<img %ssrc=\"%s\"%s%s%s alt=\"\">" (or attrs "") (site--attr src)
          (if width (format " width=\"%d\"" width) "") (if height (format " height=\"%d\"" height) "")
          ""))

(defun site--entry-li (route e)
  (let ((href (site--route-address route (alist-get 'slug e))) (thumb (alist-get 'featured e)))
    (concat
     "<li class=\"entry flow-root border-t border-t-ridge py-8 [&_p]:m-0 [&_p]:mb-3 [&_p]:text-bone\">"
     (if thumb
         (format "<a class=\"float-right mb-2 ml-6 w-44 narrow:w-32\" href=\"%s\" tabindex=\"-1\" aria-hidden=\"true\"><img class=\"block aspect-[3/2] h-auto w-full bg-mesa object-cover\" src=\"%s\"%s%s%s alt=\"\" loading=\"lazy\" decoding=\"async\"></a>"
                 href (site--attr (or (alist-get 'featuredSrc e) thumb))
                 (if (alist-get 'featuredSrcset e) (format " srcset=\"%s\" sizes=\"11rem\"" (alist-get 'featuredSrcset e)) "")
                 (if (alist-get 'featuredWidth e) (format " width=\"%d\"" (alist-get 'featuredWidth e)) "")
                 (if (alist-get 'featuredHeight e) (format " height=\"%d\"" (alist-get 'featuredHeight e)) "")) "")
     (site--dated e "text-[.875rem]")
     (format "<h2 class=\"mx-0 mt-1 mb-2 font-display text-[1.375rem] leading-[1.25] font-normal\"><a class=\"%s\" href=\"%s\">%s</a></h2>"
             site--title-link href (site--attr (alist-get 'title e)))
     (alist-get 'excerpt e)
     (format "<a class=\"font-semibold\" href=\"%s\">Read the post</a></li>" href))))

(defun site--entry-ol (route entries)
  (format "<ol class=\"entries m-0 mt-6 list-none p-0\">%s</ol>"
          (mapconcat (lambda (e) (site--entry-li route e)) entries "")))

(defun site--listing-html (route col page)
  (let* ((entries (append (alist-get 'entries col) nil))
         (drafts (append (alist-get 'drafts col) nil))
         (per (alist-get 'perPage col))
         (pages (max 1 (ceiling (length entries) (float per))))
         (shown (seq-take (seq-drop entries (* (1- page) per)) per)))
    (concat
     "<div class=\"outline-2 blog\">"
     (format "<h1>%s</h1>" (site--attr (alist-get 'title col)))
     (alist-get 'intro col)
     (format "<p class=\"m-0\"><a class=\"inline-flex items-center gap-2 text-[.875rem] font-semibold text-dust no-underline hover:text-turq [&>svg]:size-4\" href=\"/%s\"><svg viewBox=\"0 0 24 24\" width=\"24\" height=\"24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 11a8 8 0 0 1 8 8M5 5a14 14 0 0 1 14 14\"/><circle cx=\"6\" cy=\"18\" r=\"1.2\"/></svg>RSS feed</a></p>" site-feed)
     (if (and (= page 1) drafts)
         (format "<section class=\"drafts mt-8\" aria-label=\"Drafts\"><h2 class=\"m-0 text-base font-semibold text-chile\">Drafts</h2><p class=\"m-0 mt-1 text-[.875rem] text-dust\">Only a local build shows these. The site never has them.</p>%s</section>"
                 (site--entry-ol route drafts)) "")
     (if shown (site--entry-ol route shown)
       (format "<div class=\"%s\"><p class=\"m-0 text-base font-semibold text-sand\">Nothing here yet</p><p class=\"m-0\">Watch this space. The RSS feed will tell you when the first post lands.</p></div>" site--note-card))
     (if (> pages 1)
         (format "<nav class=\"pager mt-2 grid grid-cols-[1fr_auto_1fr] items-center gap-4 border-t border-t-ridge pt-6 [&>:last-child]:justify-self-end\" aria-label=\"Pages\">%s<span class=\"text-[.875rem] text-dust tabular-nums\">Page %d of %d</span>%s</nav>"
                 (if (> page 1) (format "<a class=\"%s\" href=\"%s\" rel=\"prev\">Newer</a>" site--pager-link (site--page-href route (1- page))) "<span></span>")
                 page pages
                 (if (< page pages) (format "<a class=\"%s\" href=\"%s\" rel=\"next\">Older</a>" site--pager-link (site--page-href route (1+ page))) "<span></span>"))
       "")
     "</div>")))

(defun site--single-html (route label col i &optional draft)
  (let* ((entries (append (alist-get 'entries col) nil))
         (e (if draft (nth i (append (alist-get 'drafts col) nil)) (nth i entries)))
         (newer (and (not draft) (> i 0) (nth (1- i) entries)))
         (older (and (not draft) (nth (1+ i) entries)))
         (featured (alist-get 'featured e))
         (caption (alist-get 'caption e)))
    (concat
     "<article class=\"outline-2 post flow-root\"><header class=\"mb-10\">"
     (format "<a class=\"mb-5 inline-block text-[.875rem] font-semibold text-dust no-underline hover:text-turq\" href=\"%s\">%s</a>"
             (site--page-href route (if draft 1 (1+ (/ i (alist-get 'perPage col))))) label)
     (format "<h1 class=\"post-title\">%s</h1>" (site--attr (alist-get 'title e)))
     (site--dated e "block") "</header>"
     (if featured
         (format "<figure class=\"float-right mb-5 ml-8 w-[min(18rem,45%%)] narrow:float-none narrow:mx-0 narrow:w-full %s\"><img src=\"%s\"%s%s%s alt=\"\" fetchpriority=\"high\" decoding=\"async\">%s</figure>"
                 site--media-classes (site--attr (or (alist-get 'featuredSrc e) featured))
                 (if (alist-get 'featuredSrcset e) (format " srcset=\"%s\" sizes=\"(min-width: 40rem) 18rem, 100vw\"" (alist-get 'featuredSrcset e)) "")
                 (if (alist-get 'featuredWidth e) (format " width=\"%d\"" (alist-get 'featuredWidth e)) "")
                 (if (alist-get 'featuredHeight e) (format " height=\"%d\"" (alist-get 'featuredHeight e)) "")
                 (if caption (format "<figcaption class=\"leading-[1.5] [&_p]:m-0\">%s</figcaption>" caption) ""))
       "")
     (alist-get 'html e)
     (if (or newer older)
         (format "<nav class=\"clear-both mt-12 grid grid-cols-[1fr_1fr] gap-4 border-t border-t-ridge pt-6 narrow:grid-cols-[1fr]\" aria-label=\"More\">%s%s</nav>"
                 (if newer (format "<a class=\"%s\" href=\"%s\" rel=\"prev\"><span class=\"%s\">Newer</span>%s</a>" site--post-link (site--route-address route (alist-get 'slug newer)) site--post-link-label (site--attr (alist-get 'title newer))) "")
                 (if older (format "<a class=\"%s col-start-2 text-right narrow:col-auto\" href=\"%s\" rel=\"next\"><span class=\"%s\">Older</span>%s</a>" site--post-link (site--route-address route (alist-get 'slug older)) site--post-link-label (site--attr (alist-get 'title older))) ""))
       "")
     "</article>")))

(defun site--sitemap-html (views collections)
  (let ((lanes (seq-filter (lambda (v) (string-match-p "\\`products/[^/]+\\'" (alist-get 'id v))) views)))
    (concat
     "<div class=\"outline-2 sitemap\"><h1>Sitemap</h1><ul class=\"m-0 mb-6 pl-5\"><li class=\"my-2\"><a href=\"/\">Home</a></li>"
     (mapconcat
      (lambda (tab)
        (let* ((route (car tab)) (col (cdr (assq (intern route) collections))))
          (concat
           (format "<li class=\"my-2\"><a href=\"%s\">%s</a>" (site--route-address route) (nth 2 tab))
           (if (equal route "products")
               (format "<ul class=\"mx-0 mt-2 mb-3 pl-5\">%s</ul>"
                       (mapconcat
                        (lambda (lane)
                          (let ((items (seq-filter (lambda (v) (string-prefix-p (concat (alist-get 'id lane) "/") (alist-get 'id v))) views)))
                            (concat (format "<li class=\"my-2\"><a href=\"%s\">%s</a>" (site--route-address (alist-get 'id lane)) (site--attr (alist-get 'title lane)))
                                    (if items
                                        (format "<ul class=\"mx-0 mt-2 mb-3 pl-5\">%s</ul>"
                                                (mapconcat (lambda (i) (format "<li class=\"my-2\"><a href=\"%s\">%s</a></li>" (site--route-address (alist-get 'id i)) (site--attr (alist-get 'title i)))) items ""))
                                      "")
                                    "</li>")))
                        lanes ""))
             "")
           (if (and col (> (length (alist-get 'entries col)) 0))
               (format "<ul class=\"mx-0 mt-2 mb-3 pl-5\">%s</ul>"
                       (mapconcat (lambda (e) (format "<li class=\"my-2\"><a href=\"%s\">%s</a> <time class=\"text-[.875rem] text-dust\" datetime=\"%s\">%s</time></li>"
                                                      (site--route-address route (alist-get 'slug e)) (site--attr (alist-get 'title e)) (alist-get 'date e) (alist-get 'dateLabel e)))
                                  (append (alist-get 'entries col) nil) ""))
             "")
           "</li>")))
      (seq-filter (lambda (tab) (or (assq (intern (car tab)) collections) (seq-find (lambda (v) (equal (alist-get 'id v) (car tab))) views))) site-tabs)
      "")
     (format "</ul><h2>Feeds</h2><ul class=\"m-0 mb-6 pl-5\"><li class=\"my-2\"><a href=\"/%s\">RSS feed</a> (the blog)</li><li class=\"my-2\"><a href=\"/sitemap.xml\">sitemap.xml</a></li></ul></div>" site-feed))))

(defun site--not-found-html ()
  "The 404 page's generic copy; src/app.ts redraws it with the address that was asked for."
  (format "<div class=\"outline-2 not-found\"><h1>Page not found</h1><div class=\"%s\"><p class=\"m-0 mb-2 text-base font-semibold text-sand\">Nothing lives at <code>this address</code></p><p class=\"m-0\">The link may be mistyped, or the page may have moved. Try the <a href=\"/\">home page</a> or the <a href=\"/sitemap/\">sitemap</a>.</p></div></div>" site--note-card))

(defun site--collection-sections (views collections)
  "The pre-rendered views, (ID . HTML), as `site--sections' holds the others: each
collection's listing (and its later pages), its entries and drafts, the sitemap, and 404."
  (append
   (mapcan
    (lambda (c)
      (let* ((route (symbol-name (car c))) (col (cdr c))
             (label (nth 2 (assoc route site-tabs)))
             (entries (append (alist-get 'entries col) nil))
             (drafts (append (alist-get 'drafts col) nil))
             (pages (max 1 (ceiling (length entries) (float (alist-get 'perPage col))))))
        (append
         (mapcar (lambda (n) (cons (if (= n 1) route (format "%s/%d" route n)) (site--listing-html route col n)))
                 (number-sequence 1 pages))
         (let ((i -1)) (mapcar (lambda (e) (setq i (1+ i)) (cons (format "%s/%s" route (alist-get 'slug e)) (site--single-html route label col i))) entries))
         (let ((i -1)) (mapcar (lambda (e) (setq i (1+ i)) (cons (format "%s/%s" route (alist-get 'slug e)) (site--single-html route label col i t))) drafts)))))
    collections)
   (list (cons "sitemap" (site--sitemap-html views collections))
         (cons "not-found" (site--not-found-html)))))

(defun site--frame (template path)
  "TEMPLATE framed for the page at PATH, its address under the site root (\"\" for the
home page): the tab it is under marked open, and the view it shows drawn into <main>, so
the first paint doesn't wait for the script (which draws the same again, then takes over).
A collection's listings and entries, the sitemap and the 404 page are drawn here too
(`site--collection-sections'), the script taking the page's own copy over."
  (let* ((first (and path (car (split-string path "/"))))
         (id (cond ((null path) "not-found") ((equal path "") "home") (t path)))
         (html (cdr (assoc id site--sections)))
         (empty "<main id=\"app\"></main>")
         (tab (format "data-route=\"%s\"" (if (equal path "") "home" first))))
    (unless (string-search empty template)
      (error "site: no %s in the exported page" empty))
    (setq template (string-replace empty (concat "<main id=\"app\">" (or html "") "</main>") template))
    (if (and path (string-search tab template))
        (string-replace tab (concat tab " aria-current=\"page\"") template)
      template)))

(defun site--write (file text)
  "Write TEXT to FILE as UTF-8."
  (let ((coding-system-for-write 'utf-8-unix))
    (with-temp-file file (insert text))))

(defun site--out (file)
  "FILE's place under `site-out'."
  (concat site-out file))

(defun site--write-share-pages (pages template)
  "Write PAGES as PATH/index.html (the home page as index.html), each TEMPLATE with its
own title and preview tags, drop the ones an earlier build made that are gone, and list
them in `site-share-list'."
  (let ((old (and (file-exists-p (site--out site-share-list))
                  (split-string (with-temp-buffer (insert-file-contents (site--out site-share-list)) (buffer-string)) "\n" t)))
        made)
    (dolist (page pages)
      (let* ((path (alist-get 'path page))
             (file (if (string-empty-p path) "index.html" (concat path "/index.html"))))
        (make-directory (file-name-directory (site--out file)) t)
        (site--write (site--out file)
                     (site--page template (alist-get 'full-title page) (site--meta page) path (alist-get 'theme page)))
        (push file made)))
    (setq made (sort made #'string<))
    (dolist (gone (seq-difference old made))
      (when (file-exists-p (site--out gone))
        (delete-file (site--out gone))
        (ignore-errors (delete-directory (file-name-directory (site--out gone))))))
    (with-temp-file (site--out site-share-list)
      (insert (mapconcat #'identity made "\n") "\n"))
    made))

(defun site--write-card-list ()
  "Write `site-card-list' from `site--cards': what scripts/cards.ts draws."
  (let ((cards nil))
    (maphash (lambda (_k v) (push v cards)) site--cards)
    (site--write (site--out site-card-list)
                 (site--json (vconcat (sort cards (lambda (a b) (string< (alist-get 'name a) (alist-get 'name b)))))))))

;;; Sitemap

(defun site--write-sitemap (pages)
  "Write sitemap.xml: every page (the home page first), no drafts."
  (with-temp-file (site--out "sitemap.xml")
    (insert "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
            "<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n")
    (dolist (page pages)
      (let ((path (alist-get 'path page)))
        (insert "  <url><loc>" site-url (if (string-empty-p path) "" (concat path "/")) "</loc></url>\n")))
    (insert "</urlset>\n")))

;;; The page

(defun site--write-asset-list ()
  "Write `site-asset-list' from `site--assets'."
  (site--write (site--out site-asset-list)
               (mapconcat (lambda (a) (format "%s %s\n" (car a) (cdr a)))
                          (sort (copy-sequence site--assets) (lambda (a b) (string< (car a) (car b))))
                          "")))

(defun site--style ()
  "The compiled styles (`site-style') with each font of `site-fonts' at the hashed
name it is published under, written as `site-style-out', and that file's own
hashed name.  So browsers keep the fonts for good, a new version of one is a new
name, and the styles' hash follows."
  (let ((css (with-temp-buffer (insert-file-contents site-style) (buffer-string))))
    (pcase-dolist (`(,file . ,name) site-fonts)
      (unless (string-search (concat "/" name) css)
        (error "site: %s names no font /%s" site-style name))
      (setq css (string-replace (concat "/" name) (concat "/" (site--asset file name)) css)))
    (site--write site-style-out css)
    (site--asset site-style-out "site.css")))

(defun site--view-data (view)
  "VIEW as src/app.ts needs it: no preview words, those are in the pages."
  `((id . ,(alist-get 'id view)) (title . ,(alist-get 'title view)) (html . ,(alist-get 'html view))
    (theme . ,(or (alist-get 'theme view) "")) (heading . ,(if (alist-get 'heading view) t :json-false))))

(defun site-build ()
  "Export content/index.org to build/index.html, carrying every view's content, and the
same page at every view's address under build/."
  (site--with-export-settings
   (let ((root default-directory)
         (collections (mapcar (lambda (c) (cons (car c) (site--collection (car c) (cdr c))))
                              site-collections)))
     (make-directory site-out t)
     (setq site--cards (make-hash-table :test #'equal))
     (with-current-buffer (find-file-noselect (concat site-content "index.org"))
       ;; The paths below are the repository's, not content/'s.
       (let* ((default-directory root)
              ;; Products first so index.org's <!--featured:...--> carousel can read them.
              (products (site--product-views))
              (org-views (site--views))
              (views (append org-views products))
              (site--sections (append (mapcar (lambda (v) (cons (let ((id (alist-get 'id v))) id) (site--section-html v))) views)
                                      (site--collection-sections views collections)))
              (data `((views . ,(vconcat (mapcar #'site--view-data views)))
                      (collections . ,collections)
                      (tabs . ,(mapcar (lambda (tab) (cons (intern (car tab)) (nth 2 tab))) (site--tabs)))
                      (feed . ,site-feed)))
              (style (site--style))
              (preload (cdr (assoc (car (rassoc site-font-preload site-fonts)) site--assets)))
              (fallback (site--summary (site--first-paragraph-html (alist-get 'html (seq-find (lambda (v) (equal (alist-get 'id v) "home")) views)))))
              (fallback (if (string-empty-p fallback) "Metal things for the garden, the grill and the garage." fallback))
              (pages (site--share-pages views collections fallback))
              ;; Its own page for each draft, but none in the sitemap.
              (drafts (site--draft-pages collections fallback))
              (home-page (seq-find (lambda (p) (equal (alist-get 'path p) "")) pages))
              (org-export-exclude-tags '("noexport" "view"))
              (org-html-head-extra
               (concat ;; Each page's link preview goes here (site--page).
                       site-page-tags "\n"
                       (format "<link rel=\"alternate\" type=\"application/rss+xml\" title=\"%s\" href=\"/%s\">\n" site-name site-feed)
                       ;; The headline typeface starts downloading with the page, not once the styles ask.
                       (mapconcat (lambda (f) (format "<link rel=\"preload\" href=\"/%s\" as=\"font\" type=\"font/woff2\" crossorigin>\n" (cdr (assoc (car f) site--assets))))
                                  site-fonts "")
                       (format "<link rel=\"stylesheet\" href=\"/%s\">\n" style)
                       "<script type=\"application/json\" id=\"site-data\">"
                       (site--json data)
                       "</script>\n"
                       (format "<script type=\"module\" src=\"/%s\"></script>\n" (site--asset site-script "js/app.js"))
                       ;; hls.js, apart: src/herovideo.ts imports it only when the home hero's loop plays.
                       (format "<meta name=\"hls-script\" content=\"/%s\">\n" (site--asset site-hls-script "js/hls.js"))))
              (org-html-preamble (lambda (_) (site--nav)))
              (org-html-postamble (lambda (_) (site--footer))))
         (random "index")
         (let* ((export (org-export-as 'html))
                ;; First in the head, before anything with a relative URL: from every page's
                ;; address, relative URLs start at the site root.
                (template (replace-regexp-in-string "<meta charset=\"utf-8\" />\n" "\\&<base href=\"/\">\n" export t)))
           (when (equal template export)
             (error "site: no <meta charset> in the exported page to put <base> after"))
           ;; Any other path (a mistyped address, an entry since removed): src/app.ts
           ;; shows Page not found.  Not a page for search engines to keep.
           (site--write (site--out "404.html")
                        (site--page template (format "Page not found · %s" site-name)
                                    (concat "<meta name=\"robots\" content=\"noindex\">\n" (site--meta home-page)) nil ""))
           (site--write-share-pages (append pages drafts) template))
         (site--write-feed collections)
         (site--write-sitemap pages)
         (site--write-card-list)
         (site--write-asset-list)
         (site--write (site--out site-draft-list)
                      (mapconcat (pcase-lambda (`(,_route . ,plist))
                                   (mapconcat (lambda (f) (concat (plist-get plist :dir) site-drafts f "\n"))
                                              (site--draft-files (plist-get plist :dir)) ""))
                                 site-collections ""))
         (message "site: %d views, %d pages, %s"
                  (length (alist-get 'views data)) (length pages)
                  (mapconcat (lambda (c)
                               (let ((drafts (length (alist-get 'drafts (cdr c)))))
                                 (format "%d %s%s" (length (alist-get 'entries (cdr c))) (car c)
                                         (if (> drafts 0) (format " (and %d draft%s)" drafts (if (= drafts 1) "" "s")) ""))))
                             collections ", ")))))))

(defun site-build-loop ()
  "make run's export (scripts/dev.ts): `site-build' for each line on stdin, in this
one Emacs, which keeps Org loaded (a new Emacs spends most of a build starting and
loading it).  Each build starts as a new Emacs's would, nothing kept from the last:
the names it noted (`site--assets'...) and the files it visited.  Each ends with
\"site: built\" or \"site: failed: ...\"."
  (while (progn (read-from-minibuffer "") t)
    (setq site--assets nil)
    (unwind-protect
        (condition-case err
            (progn (site-build) (message "site: built"))
          (error (message "site: failed: %s" (error-message-string err))))
      (dolist (buffer (buffer-list))
        (when (buffer-file-name buffer) (kill-buffer buffer))))))

;;; site.el ends here
