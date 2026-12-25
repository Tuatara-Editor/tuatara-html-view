;;;; html-view.lisp --- The html-view package: an HTML file shown as it looks, drawn by a browser shut in.
;;;; Copyright (C) 2026 Michael A Jones.  GPL-3.0-or-later; see LICENSE.
;;;; Needs: Tuatara 0.90.76
;;;;
;;;; A package, not part of the editor: loaded by (load-package "html-view")
;;;; in the init file.
;;;;
;;;; The page is drawn by a browser installed here, run in the background shut
;;;; in by the sandbox: it has no network, sees none of your files but a copy
;;;; of the page, and runs no script. What it draws comes back as a picture or
;;;; a PDF and is shown in the editor's own view of a PDF's pages. Files beside
;;;; the page, its pictures and styles, are left out until asked for, and the
;;;; line over the pages says how many were.

(defpackage #:html-view
  (:use #:cl #:tuatara)
  (:documentation "An HTML file shown as it looks, drawn by a browser shut in: M-x html-view."))

(in-package #:html-view)

(define-package-setting *html-view-program* nil
  "The program \\[html-view] has HTML files drawn by.
A Flatpak cannot be used.
- nil: the first found of the Firefox family, then of the Chromium family,
  then WeasyPrint.
- a name: that program, of those three or \"ladybird\", in the system's own
  directories of programs.
- a path from / or ~ (your home directory): that program elsewhere, such as an
  AppImage unpacked, its name one of those. It is shown the directory it is
  in, or for one in usr/bin/ the directory usr is in."
  :values (or (member nil) string))

(define-package-setting *html-view-width* 900
  "How wide the window is, in pixels, that a browser of the Firefox family, or
Ladybird, lays a page out for.
The Chromium family and WeasyPrint lay it out for a sheet of paper instead.
- a whole number from 320 to 1920."
  :values (integer 320 1920))

(define-package-setting *html-view-seconds* 60
  "The seconds a program drawing an HTML file may run before it is ended.
- a whole number, 1 or more."
  :values (integer 1 *))

;;; The programs that draw

(defparameter *html-view-tallest* 30000
  "The most pixels down a page is drawn when a browser of the Firefox family
gives no picture of the whole of it, as for one taller than about 32,000.")

(defparameter *html-view-most-height* 33000
  "The most pixels down a picture taken from a program drawing a page has.")

(defparameter *html-view-memory* (* 2 1024 1024 1024)
  "The memory WeasyPrint may take. A browser starts many processes, and is held
to its memory with all of them together (*DRAWERS*).")

(defparameter *html-view-largest* (* 64 1024 1024)
  "The octets of the largest HTML file drawn.")

(defparameter *html-view-largest-drawing* (* 256 1024 1024)
  "The octets of the largest picture or PDF taken from a program drawing a
page, and of the largest picture once unpacked.")

(defparameter *html-view-counted* (* 4 1024 1024)
  "The octets of an HTML file, from its start, the addresses it names are
counted in.")

(defparameter *html-view-browser-processes* 512
  "The processes and threads a browser drawing a page may have at once: it
starts many.")

(defparameter *html-view-script*
  "mkdir /tmp/out && out=$1 && shift && \"$@\" >&2 || exit; [ ! -f \"$out\" ] || exec cat \"$out\""
  "What the shell in the sandbox does with a file to be drawn and a program with
its arguments: run the program, what it prints going to its error output, and
print the file. So nothing it writes is ever on a drive of yours.")

(defparameter *firefox-preferences*
  "user_pref(\"javascript.enabled\", false);
user_pref(\"browser.shell.checkDefaultBrowser\", false);
user_pref(\"datareporting.policy.dataSubmissionEnabled\", false);
user_pref(\"network.dns.disabled\", true);
user_pref(\"pdfjs.enableScripting\", false);
"
  "The preferences a browser of the Firefox family is run with: no script run.")

(defparameter *chromium-preferences*
  "{\"profile\":{\"default_content_setting_values\":{\"javascript\":2}}}"
  "The preferences a browser of the Chromium family is run with: no script run.")

(defun firefox-arguments (address width height)
  "The arguments of a browser of the Firefox family drawing the page at ADDRESS
in a window WIDTH pixels wide, as tall as the page, or HEIGHT when given."
  (list "--headless" "--no-remote" "--profile" "/tmp/profile" (format nil "--window-size=~d~@[,~d~]" width height)
        "--screenshot" "/tmp/out/page.png" address))

(defun chromium-arguments (address width height)
  "The arguments of a browser of the Chromium family printing the page at
ADDRESS; WIDTH and HEIGHT are the paper's, never given. Its own sandbox cannot
start inside the editor's, which is the one that holds it."
  (declare (ignore width height))
  (list "--headless" "--no-sandbox" "--disable-gpu" "--user-data-dir=/tmp/profile" "--no-pdf-header-footer"
        "--print-to-pdf=/tmp/out/page.pdf" address))

(defun weasyprint-arguments (address width height)
  "The arguments of WeasyPrint laying out the page at ADDRESS by its styles for
a screen; WIDTH and HEIGHT are the paper's, never given."
  (declare (ignore width height))
  (list "-q" "-m" "screen" address "/tmp/out/page.pdf"))

(defun ladybird-arguments (address width height)
  "The arguments of Ladybird drawing the page at ADDRESS in a window WIDTH
pixels wide, as tall as the page, or HEIGHT when given."
  (list* "--headless=screenshot" "--screenshot-path=/tmp/out/page.png" "--disable-scripting"
         (format nil "--window-width=~d" width)
         (append (and height (list (format nil "--window-height=~d" height))) (list address))))

(define-record (drawer (:constructor make-drawer (name programs arguments files kind &key memory cut asked))
                       (:copier nil))
  "A family of programs that draw HTML: NAME, its PROGRAMS, the first found
used, ARGUMENTS, a function giving a program's, FILES shown to it, the KIND of
what it draws, the MEMORY a process of it may take, the height a picture of it
is CUT at, and whether it is used only when ASKED for."
  (name "" :documentation "What the family is called.")
  (programs '() :documentation "The names its programs go by.")
  (arguments nil :documentation "A function of the page's address, a width and a height: a program's arguments.")
  (files '() :documentation "The files it is shown besides the page, as SANDBOX-RUN takes them.")
  (kind :pdf :documentation "What it writes: :PICTURE, one picture of the whole page, or :PDF.")
  (memory :together :documentation "The memory it may take, as SANDBOX-RUN takes it: that of each process, or
:TOGETHER for a browser, whose processes are held together or which is not run.")
  (cut nil :documentation "The pixels down at which it cuts a taller page, saying nothing; NIL for none.")
  (asked nil :documentation "True when it is used only when *HTML-VIEW-PROGRAM* names it."))

(defparameter *drawers*
  (list (make-drawer "Firefox" '("firefox" "firefox-esr" "librewolf") 'firefox-arguments
                     (list (cons "/tmp/profile/user.js" *firefox-preferences*)) :picture)
        (make-drawer "Chromium" '("chromium" "chromium-browser" "google-chrome-stable" "brave-browser"
                                  "microsoft-edge-stable")
                     'chromium-arguments (list (cons "/tmp/profile/Default/Preferences" *chromium-preferences*)) :pdf)
        (make-drawer "WeasyPrint" '("weasyprint") 'weasyprint-arguments '() :pdf :memory *html-view-memory*)
        ;; alpha software, whose makers promise nothing about security yet
        (make-drawer "Ladybird" '("ladybird") 'ladybird-arguments '() :picture :cut 16384 :asked t))
  "The families of programs that draw HTML, the one liked best first.")

(declare-package-needs
 '(("firefox" "firefox-esr" "librewolf" "chromium" "chromium-browser" "google-chrome-stable" "brave-browser"
    "microsoft-edge-stable" "weasyprint")
   "draws HTML files as they look" :install "install firefox, chromium or weasyprint"))

(defun drawer-named (program)
  "The family PROGRAM, a name or a path, is of, by its name; NIL for none."
  (let ((name (native-file-name program)))
    (find-if (lambda (drawer) (member name (drawer-programs drawer) :test #'equal)) *drawers*)))

(defun program-path (program)
  "The full native path PROGRAM, as *HTML-VIEW-PROGRAM* names it, stands for when
it is a path from / or ~; NIL for a name."
  (and (plusp (length program)) (find (char program 0) "/~") (native (expand-path program))))

(defun program-directory (path)
  "The directory shown to the program at PATH so that it finds what is its own:
the one it is in, or for one in usr/bin/, as in an AppImage unpacked, the one
usr is in. Never more: beside a bin directory can be files of yours."
  (let ((directory (parent-path path)) (end "/usr/bin/"))
    (string-right-trim "/" (if (string-at-p end directory (max 0 (- (length directory) (length end))))
                               (subseq directory 0 (- (length directory) (length end)))
                               directory))))

(defun find-drawers ()
  "The programs HTML files are drawn by, the one liked best first, each (DRAWER
. PROGRAM), a family and its program: the one *HTML-VIEW-PROGRAM* names, its
full path when it is one, alone; else the first of each of *DRAWERS* found
where the sandbox finds it. NIL when there is none."
  (if *html-view-program*
      (let ((drawer (drawer-named *html-view-program*)) (path (program-path *html-view-program*)))
        (and drawer
             (if path (eq :regular (path-kind path)) (sandbox-find-program *html-view-program*))
             (list (cons drawer (or path *html-view-program*)))))
      (loop for drawer in *drawers*
            for program = (and (not (drawer-asked drawer))
                               (find-if #'sandbox-find-program (drawer-programs drawer)))
            when program collect (cons drawer program))))

(defun no-drawer-words ()
  "Why no program draws HTML files here."
  (if *html-view-program*
      (format nil "*html-view-program* names ~a, which is ~:[no program html-view knows~;not found~]"
              *html-view-program* (drawer-named *html-view-program*))
      "HTML files are drawn by a browser, and none is found: install firefox, chromium or weasyprint"))

;;; A picture as pages

(defparameter *png-signature*
  '(137 80 78 71 13 10 26 10)
  "The octets a PNG (Portable Network Graphics) file begins with.")

(defun png-header (png)
  "The width, height and channels of the picture PNG holds, as three values;
an error for one of a form no browser writes: not 8 bits a channel in red,
green and blue, with or without transparency, or its rows not in order; and
for one not as wide as the page was laid out (*HTML-VIEW-WIDTH*), or too tall."
  (let ((header nil))
    (map-png-chunks (lambda (type start end)
                      (when (and (null header) (string= type "IHDR") (= 13 (- end start))) (setf header start)))
                    png)
    (unless (and (octets-at-p png *png-signature*) header) (refuse "what was drawn is no picture"))
    (let ((channels (case (aref png (+ header 9)) (2 3) (6 4)))
          (width (octets-integer png header 4 :big-endian t))
          (height (octets-integer png (+ header 4) 4 :big-endian t)))
      (unless (and channels (= 8 (aref png (+ header 8))) (zerop (aref png (+ header 12))) (plusp width) (plusp height))
        (refuse "what was drawn is a picture of a form not read here"))
      (unless (and (= width *html-view-width*) (<= height *html-view-most-height*))
        (refuse "what was drawn is not of the size asked for"))
      (values width height channels))))

(defun png-rows (png width height channels)
  "The rows of the picture PNG holds, one after another, CHANNELS octets a
pixel: its data unpacked as that of a picture in a PDF, whose rows are packed
the same way. An error when it is too large, or is not whole."
  (let ((size (* width height channels)) (parts '()))
    (when (> size *html-view-largest-drawing*) (refuse "what was drawn is too large"))
    (map-png-chunks (lambda (type start end) (when (string= type "IDAT") (push (subseq png start end) parts))) png)
    (let ((rows (pdf-stream-octets `(("/Filter" . "/FlateDecode")
                                     ("/DecodeParms" ("/Predictor" . 15) ("/Colors" . ,channels)
                                                     ("/BitsPerComponent" . 8) ("/Columns" . ,width)))
                                   (joined-octets (nreverse parts))
                                   ;; an octet more a row, which says how the row is packed
                                   :limit (+ size height))))
      (unless (and rows (= size (length rows))) (refuse "what was drawn is not whole"))
      rows)))

(defun joined-octets (parts)
  "PARTS, vectors of octets, as one."
  (let ((all (make-array (reduce #'+ parts :key #'length) :element-type '(unsigned-byte 8))) (at 0))
    (dolist (part parts all)
      (replace all part :start1 at)
      (incf at (length part)))))

(defun page-pixels (rows width channels from to)
  "The pixels of ROWS (PNG-ROWS), a picture WIDTH wide, from the row FROM below
TO: three octets each, its transparency left out, as a page is drawn on white."
  (declare (type (simple-array (unsigned-byte 8) (*)) rows) (type fixnum width channels from to))
  (if (= channels 3)
      (subseq rows (* 3 width from) (* 3 width to))
      (let ((pixels (make-array (* 3 width (- to from)) :element-type '(unsigned-byte 8)))
            (source (* 4 width from)))
        (declare (type fixnum source))
        (loop for at of-type fixnum from 0 below (length pixels) by 3
              do (setf (aref pixels at) (aref rows source)
                       (aref pixels (+ at 1)) (aref rows (+ source 1))
                       (aref pixels (+ at 2)) (aref rows (+ source 2)))
                 (incf source 4))
        pixels)))

(defun pdf-of-objects (objects)
  "The octets of a PDF of OBJECTS, the first its catalogue, each a list of
strings and vectors of octets written one after another."
  (let ((parts '()) (at 0) (places '()))
    (flet ((put (part)
             (let ((octets (if (stringp part) (string-octets part) part)))
               (push octets parts)
               (incf at (length octets)))))
      (put (format nil "%PDF-1.5~%"))
      (loop for object in objects for number from 1
            do (push at places)
               (put (format nil "~d 0 obj~%" number))
               (mapc #'put object)
               (put (format nil "~%endobj~%")))
      (let ((table at) (count (1+ (length objects))))
        (put (format nil "xref~%0 ~d~%0000000000 65535 f ~%~{~10,'0d 00000 n ~%~}" count (nreverse places)))
        (put (format nil "trailer~%<</Size ~d/Root 1 0 R>>~%startxref~%~d~%%%EOF~%" count table))))
    (joined-octets (nreverse parts))))

(defun picture-pdf (png)
  "The picture PNG holds, as wide as it is, cut into the pages of a PDF, each
as tall for its width as a sheet of A4. Complexity: O(n) in its pixels."
  (multiple-value-bind (width height channels) (png-header png)
    (let* ((rows (png-rows png width height channels))
           (tall (round (* width (sqrt 2.0))))
           (count (ceiling height tall)))
      (flet ((points (pixels) (/ (* 3 pixels) 4.0)))
        (pdf-of-objects
         (list* (list "<</Type/Catalog/Pages 2 0 R>>")
                (list (format nil "<</Type/Pages/Count ~d/Kids[~{~d 0 R~^ ~}]>>" count
                              (loop for page below count collect (+ 3 (* 3 page)))))
                (loop for page below count
                      for from = (* page tall)
                      for to = (min height (+ from tall))
                      for number = (+ 3 (* 3 page))
                      for size = (format nil "~,2f ~,2f" (points width) (points (- to from)))
                      for drawing = (format nil "q ~,2f 0 0 ~,2f 0 0 cm /P Do Q" (points width) (points (- to from)))
                      for pixels = (zlib-deflate (page-pixels rows width channels from to))
                      do (job-check-stop)
                      collect (list (format nil "<</Type/Page/Parent 2 0 R/MediaBox[0 0 ~a]/Resources<</XObject~
                                                 <</P ~d 0 R>>>>/Contents ~d 0 R>>"
                                            size (+ number 2) (+ number 1)))
                      collect (list (format nil "<</Length ~d>>stream~%~a~%endstream" (length drawing) drawing))
                      collect (list (format nil "<</Type/XObject/Subtype/Image/Width ~d/Height ~d/ColorSpace~
                                                 /DeviceRGB/BitsPerComponent 8/Filter/FlateDecode/Length ~d>>stream~%"
                                            width (- to from) (length pixels))
                                    pixels (format nil "~%endstream")))))))))

;;; Drawing

(defparameter *html-endings* '("html" "htm" "xhtml" "xht" "shtml")
  "The endings of a file's name by which it is HTML, and browsers read it so.")

(defun page-ending (path)
  "The ending of a copy of the HTML file PATH, by which a browser knows how to
read it: that of XHTML when it is PATH's, else html."
  (if (member (native-file-type path) '("xhtml" "xht") :test #'equalp) "xhtml" "html"))

(defparameter *browser-log-lines*
  (concatenate 'string "(?m)^(?:Fontconfig warning:|\\[[^\\]\\n]*:(?:ERROR|WARNING):|\\[\\d+\\] Sandbox:"
               "|[^\\n]*(?:dbus|headless mode))[^\\n]*\\n?")
  "The lines a browser writes to its log in any sandbox, saying nothing of why
it failed.")

(defun drawer-failure-words (drawer outcome said)
  "Why a program of the family DRAWER drew nothing, from its OUTCOME and what it
SAID, the lines left out that browsers write in any sandbox; of an error in a
program written in Python, as WeasyPrint is, its last line, which says what
went wrong."
  (let* ((own (string-trim '(#\Space #\Tab #\Return #\Newline)
                           (cl-ppcre:regex-replace-all *browser-log-lines* (or said "") "")))
         (own (if (search "Traceback (most recent call last)" own)
                  (subseq own (1+ (or (position #\Newline own :from-end t) -1)))
                  own)))
    (sandbox-outcome-words outcome
                           (if (string= own "") "it may have needed more memory than it may take" own)
                           :label (drawer-name drawer) :seconds-setting '*html-view-seconds*)))

(defun run-shut-in (drawer program arguments &rest keys &key directories &allow-other-keys)
  "Run PROGRAM, a name or a full path, of the family DRAWER, with ARGUMENTS shut
in, KEYS as SANDBOX-RUN takes them, shown DIRECTORIES and its own
\(PROGRAM-DIRECTORY). An argument of a file it is to draw, (:DRAWN PATH), first
of ARGUMENTS, has that file's octets returned as what it prints, none when it
writes no such file (*HTML-VIEW-SCRIPT*)."
  (let ((drawn (and (consp (first arguments)) (second (first arguments))))
        (together (eq (drawer-memory drawer) :together)))
    (apply #'sandbox-run (if drawn "/bin/sh" program)
           (if drawn (list* "-c" *html-view-script* "sh" drawn program (rest arguments)) arguments)
           :directories (if (program-path program) (cons (program-directory program) directories) directories)
           ;; Ladybird looks for a display even to say its version
           :environment '(("QT_QPA_PLATFORM" "offscreen")) :memory (drawer-memory drawer)
           :cancel (current-job-cancel)
           (append (and together (list :processes *html-view-browser-processes*)) keys))))

(defun page-name (path beside)
  "The name the HTML file at PATH has where it is drawn: page.html or page.xhtml,
or with BESIDE its own, as pages beside it may name it. An error for one of its
own by which it would not be drawn as HTML, or a PATH that is not UTF-8, which
the sandbox cannot be given."
  (cond ((not beside) (format nil "page.~a" (page-ending path)))
        ;; an octet that is no UTF-8 stands in a path as one of these characters
        ((find-if (lambda (c) (<= #xDC80 (char-code c) #xDCFF)) path)
         (refuse "~a is not UTF-8, and cannot be drawn with the files beside it" (escape-controls path)))
        ((member (native-file-type path) *html-endings* :test #'equalp) (native-file-name path))
        (t (refuse "~a has no ending of HTML, such as .html, by which it is drawn with the files beside it"
                   (escape-controls (native-file-name path))))))

(defun run-drawer (drawer program html path beside &optional height)
  "What PROGRAM, of the family DRAWER, shut in, draws of HTML, the octets of the
file at PATH: the octets of a picture or a PDF, or NIL when it writes none;
NIL and, as a second value, why, when it cannot be shut in here as it must be
and was not run.
With BESIDE, it is shown the directory the file really is in, any link to it
followed, read only. HEIGHT is as FIREFOX-ARGUMENTS takes it. An error saying
why when it fails."
  (let* ((path (if beside (or (real-path-or-parent path) path) path))
         (name (page-name path beside))
         (arguments (funcall (drawer-arguments drawer)
                             (format nil "file:///tmp/page/~a" (percent-encoded name :safe "-._~"))
                             *html-view-width* height)))
    (call-with-memory-file
     "tuatara-html" html
     (lambda (fd)
       (multiple-value-bind (drawn outcome said)
           (run-shut-in drawer program
                        (cons (list :drawn (ecase (drawer-kind drawer)
                                             (:picture "/tmp/out/page.png")
                                             (:pdf "/tmp/out/page.pdf")))
                              arguments)
                        :seconds *html-view-seconds*
                        :file-limit *html-view-largest-drawing* :output-limit *html-view-largest-drawing*
                        :files (cons (cons (format nil "/tmp/page/~a" name) fd) (drawer-files drawer))
                        :directories (and beside
                                          (list (cons (string-right-trim "/" (parent-path path)) "/tmp/page"))))
         (job-check-stop)
         (case outcome
           (:done (and (plusp (length drawn)) drawn))
           (:unavailable (values nil (drawer-failure-words drawer outcome said)))
           (t (refuse "~a" (drawer-failure-words drawer outcome said)))))))))

(defun draw-html (drawer program html path beside)
  "HTML, the octets of the file at PATH, as the octets of a PDF of its pages,
drawn as RUN-DRAWER says; as a second value, when only its first pixels down
are there, how many. NIL, NIL and why when PROGRAM is not run here. An error
saying why when nothing is drawn: an exit code of 0 alone says nothing of that."
  (let ((picture (eq (drawer-kind drawer) :picture)) (tall nil))
    (multiple-value-bind (drawn why) (run-drawer drawer program html path beside)
      (when (and picture (null drawn) (null why))
        (setf tall *html-view-tallest*
              (values drawn why) (run-drawer drawer program html path beside tall)))
      (cond (why (values nil nil why))
            ((null drawn) (refuse "~a drew nothing" (drawer-name drawer)))
            (picture (values (picture-pdf drawn)
                             (or tall
                                 (and (eql (drawer-cut drawer) (nth-value 1 (png-header drawn))) (drawer-cut drawer)))))
            ((octets-at-p drawn "%PDF") (values drawn nil))
            (t (refuse "~a drew no pages" (drawer-name drawer)))))))

(defun version-words (drawer printed)
  "The name and version in PRINTED, what a program of the family DRAWER says of
its version, on a line: the family's name before a version alone, and that name
by itself when it says none."
  (let ((said (cl-ppcre:scan-to-strings "[A-Za-z][A-Za-z ]* [0-9][0-9.]*" printed)))
    (cond ((null said) (drawer-name drawer))
          ((eql 0 (search "Version " said))
           (format nil "~a ~a" (drawer-name drawer) (shorten-string (subseq said (length "Version ")) 40)))
          (t (shorten-string said 60)))))

(defun drawer-version (drawer program)
  "The name and version PROGRAM, of the family DRAWER, says it has (VERSION-WORDS)."
  (version-words drawer (lenient-string (run-shut-in drawer program '("--version")))))

(defun html-text (html)
  "HTML, the octets of a file, as text: UTF-16 when a byte-order mark says so."
  (if (or (octets-at-p html '(255 254)) (octets-at-p html '(254 255))) (utf-16-text html) (lenient-string html)))

(defun left-out-words (internet beside shown &optional part)
  "What a page was drawn without, in words: INTERNET, how many addresses on the
internet were found in it, and BESIDE, how many of files beside it, whose
directory was there to be read when SHOWN is true. With PART, only the first
*HTML-VIEW-COUNTED* octets of it were looked at."
  (format nil "scripts off, nothing fetched~[~:;, ~:*~:d internet address~:*~[~;~:;es~] seen in it~]~a~@[, counted ~
               in its first ~d MB only~]"
          internet
          (cond (shown ", its directory there to be read")
                ((zerop beside) "")
                (t (format nil ", ~:d file~:p beside it left out (\\[universal-argument] \\[html-view] shows ~:*~
                                ~[~;it~:;them~])" beside)))
          (and part (round *html-view-counted* (* 1024 1024)))))

;;; The view

(define-record (html-view-job (:include job) (:copier nil)
                              (:constructor make-html-view-job (buffer path beside unsaved)))
  "The HTML file at PATH, shown in BUFFER, being drawn, a job."
  (path "" :documentation "The file's native name.")
  (beside nil :documentation "True when the files beside it are shown to the program drawing it.")
  (unsaved nil :documentation "True when its buffer held changes not saved, which are not drawn.")
  (html nil :documentation "The file's octets, as drawn.")
  (pdf nil :documentation "The octets of the PDF drawn of it.")
  (words "" :documentation "What the line over the pages says."))

(define-job-words html-view-job
  :doing "Drawing HTML"
  :description (format nil "Drawing ~a as it looks" (escape-controls (native-file-name (html-view-job-path job))))
  :verb (format nil "draw ~a" (escape-controls (native-file-name (html-view-job-path job))))
  :left-words "nothing drawn"
  :at-exit :quiet)

(defun html-file-octets (path)
  "The octets of the HTML file at PATH, its access time left alone where the
system allows; an error for one larger than *HTML-VIEW-LARGEST*."
  (call-with-file path
                  (lambda (fd path size)
                    (let ((octets (read-fd-octets fd :path path :size-hint size :most *html-view-largest*
                                                     :cancel (current-job-cancel))))
                      (when (> (length octets) *html-view-largest*)
                        (refuse "~a is larger than html-view draws" (escape-controls (native-file-name path))))
                      octets))
                  :operation "draw"))

(defun html-view-work (job)
  "Read JOB's file, have it drawn by the first program that can be shut in here
as it must be (FIND-DRAWERS), and say how it was."
  (let* ((path (html-view-job-path job)) (html (html-file-octets path)) (passed '()) (reason nil))
    (loop for (drawer . program) in (or (find-drawers) (refuse "~a" (no-drawer-words)))
          do (multiple-value-bind (pdf cut why) (draw-html drawer program html path (html-view-job-beside job))
               (when pdf
                 (setf (html-view-job-html job) html
                       (html-view-job-pdf job) pdf
                       (html-view-job-words job) (drawn-words job drawer program html cut (nreverse passed)))
                 (return))
               (push (drawer-name drawer) passed)
               (unless reason (setf reason why)))
          finally (refuse "~a" reason))))

(defun drawn-words (job drawer program html cut passed)
  "What the line over the pages of JOB says: that HTML, the octets of its file,
was drawn by PROGRAM, of the family DRAWER, only its first CUT pixels down
unless NIL, and by none of the families named PASSED, which are not run here."
  (multiple-value-bind (fetched files)
      (html-fetches (html-text (subseq html 0 (min (length html) *html-view-counted*))))
    (format nil "HTML drawn by ~a~@[ (~{~a~^ and ~} cannot be shut in here)~]~:[~;, laid out for paper~]~@[, only its ~
                 first ~:d pixels~]~:[~;, as last saved~]: ~a"
            (drawer-version drawer program) passed (eq (drawer-kind drawer) :pdf) cut
            (html-view-job-unsaved job) (left-out-words fetched files (html-view-job-beside job)
                                                         (> (length html) *html-view-counted*)))))

(defun drawn-pages (job)
  "What gives the view of JOB's pages its PDF, a function of the file open as a
file descriptor: the PDF drawn, while the file is the one it was drawn of. A
file changed since is refused, as the line over the pages would be untrue."
  (let ((html (html-view-job-html job)) (pdf (html-view-job-pdf job))
        (name (native-file-name (html-view-job-path job))))
    (lambda (fd)
      (unless (equalp html (read-fd-octets fd :offset 0 :size-hint (length html) :most (length html)))
        (refuse "~a has changed since it was drawn: go back to it and draw it again" (escape-controls name)))
      (memory-file "tuatara-html-pages" pdf :kept nil))))

(defmethod job-take-in ((job html-view-job))
  "Show the pages drawn, or say why there are none."
  (let* ((source (job-buffer job)) (path (html-view-job-path job))
         (safe (and (live-buffer-p source) (safe-visit-p source))))
    (cond ((not (live-buffer-p source)))
          ((not (eq (job-status job) :done)) (message "~a" (job-ending-words job)))
          (t (let ((old (buffer-local source 'html-view-pages))
                   (pages (pdf-view-make path :make (drawn-pages job)
                                              :reading (lambda (pages)
                                                         (declare (ignore pages))
                                                         (show-source source path safe))
                                              :words (substitute-command-keys (html-view-job-words job))
                                              :zoom :width)))
               (setf (buffer-name pages) (unique-buffer-name (format nil "~a (as it looks)" (buffer-name source)))
                     (buffer-local pages 'html-view-source) (list source path safe)
                     (buffer-local source 'html-view-pages) pages)
               (show-buffer pages)
               (when (live-buffer-p old) (kill-buffer old)))))))

(defun show-source (source path safe)
  "Show SOURCE, the buffer of the HTML file at PATH, or the file opened as text
when that is closed, safely with SAFE, as SOURCE was."
  (if (live-buffer-p source) (show-buffer source) (visit-path-as-text path safe #'show-buffer)))

(defun start-html-view (buffer path beside)
  "Have the HTML file at PATH, shown in BUFFER, drawn in the background, with
BESIDE the files beside it shown too."
  (cond ((not (eq :regular (path-kind path)))
         (message "~a is not a file on this machine: html-view draws files here" (escape-controls path)))
        ((some #'html-view-job-p (jobs-of buffer)) (message "It is being drawn already"))
        (t (start-job-thread (make-html-view-job buffer path (and beside t) (buffer-modified-p buffer))
                             #'html-view-work :name "tuatara html view"))))

(defun html-file-p (buffer path)
  "True when PATH, the file BUFFER shows, is HTML: by BUFFER's mode, or by its
name, as a file opened safely has no mode of its own."
  (or (buffer-mode-named-p buffer 'html-mode)
      (member (native-file-type path) *html-endings* :test #'equalp)))

(define-command html-view (:cursors :once)
  "Show the HTML file at hand as it looks, as pages, and there come back to
its text. It is drawn as last saved, in the background, by a browser found
here (*html-view-program*) shut in the sandbox: nothing is fetched from the
internet and no script is run. Pictures and styles in files beside it are
left out, and the line over the pages says how many. With a prefix argument
\(\\[universal-argument]), here or in the pages, it is drawn again with the
files of its directory there to be read. A file opened safely has no key for
it: run it by name. \\[jobs-manager] shows the drawing under way, and stops it."
  (let* ((buffer (current-buffer)) (beside (prefix-argument))
         (from (buffer-local buffer 'html-view-source)) (path (if from (second from) (shown-file buffer))))
    (cond ((and from (not beside)) (apply #'show-source from))
          ((and from (not (live-buffer-p (car from)))) (message "The HTML file is closed: open it again"))
          (from (start-html-view (car from) path t))
          ((null path) (message "This buffer has no file: save it first"))
          ((not (html-file-p buffer path)) (message "~a is no HTML file" (escape-controls (native-file-name path))))
          (t (start-html-view buffer path beside)))))

;;; In place

(defun html-view-self-check-words ()
  "What draws HTML files here, as \\[self-check] says it."
  (let ((program (cdr (first (find-drawers)))))
    (program-self-check-words "HTML files as they look"
                              (and program (or (program-path program) (sandbox-find-program program)))
                              "install firefox, chromium or weasyprint")))

(defun install-html-view ()
  "Bind the key of HTML files and of their pages, and tell self-check what
draws them."
  (dolist (mode '(html-mode pdf-view-mode))
    (define-keys (mode-keymap mode) '(("C-c v" html-view))))
  (pushnew 'html-view-self-check-words *self-check-decoder-functions*))

(install-html-view)
