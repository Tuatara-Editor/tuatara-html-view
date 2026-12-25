;;;; test.lisp --- The html-view package: HTML files drawn by a browser shut in, and shown as pages.
;;;; Copyright (C) 2026 Michael A Jones.  GPL-3.0-or-later; see LICENSE.

(in-package #:tuatara.tests)

(define-test html-view
  :description "The html-view package: its program found, a picture cut into pages, pages drawn with no script run.")

(defun html-view-integer (number)
  "NUMBER as four octets, the largest first."
  (apply #'octets-given (loop for at from 24 downto 0 by 8 collect (ldb (byte 8 at) number))))

(defun html-view-png (width height channels &key (depth 8) (interlace 0) (cut 0))
  "A PNG WIDTH by HEIGHT whose pixel at column X of row Y is X, Y and 7, and with
four CHANNELS half transparent, CUT rows of it missing."
  (let ((rows (tuatara.text:make-octets (* (- height cut) (1+ (* width channels))))) (at 0))
    (flet ((put (octet) (setf (aref rows at) (logand octet 255)) (incf at))
           (chunk (type data)
             (concatenate 'tuatara.text:octets (html-view-integer (length data)) (tuatara.text:string-octets type) data
                          (octets-given 0 0 0 0))))
      (dotimes (y (- height cut))
        (put 0)
        (dotimes (x width)
          (put x) (put y) (put 7)
          (when (= channels 4) (put 128))))
      (concatenate 'tuatara.text:octets (octets-given 137 80 78 71 13 10 26 10)
                   (chunk "IHDR" (concatenate 'tuatara.text:octets (html-view-integer width) (html-view-integer height)
                                              (octets-given depth (if (= channels 4) 6 2) 0 0 interlace)))
                   (chunk "IDAT" (tuatara.io:zlib-deflate rows))
                   (chunk "IEND" (octets-given))))))

(define-test (html-view picture-read)
  ;; the pixels of each row, with and without transparency; a form no browser writes, or one cut short, refused
  (dolist (channels '(3 4))
    (let ((png (html-view-png 5 4 channels)) (html-view::*html-view-width* 5))
      (is equal (list 5 4 channels) (multiple-value-list (html-view::png-header png)))
      (is equalp #(0 2 7 1 2 7 2 2 7 3 2 7 4 2 7)
          (html-view::page-pixels (html-view::png-rows png 5 4 channels) 5 channels 2 3))))
  (let ((html-view::*html-view-width* 5))
    (fail (html-view::png-header (html-view-png 5 4 3 :depth 16)))
    (fail (html-view::png-header (html-view-png 5 4 3 :interlace 1)))
    (fail (html-view::png-header (tuatara.text:string-octets "GIF89a and no more")))
    (fail (html-view::picture-pdf (html-view-png 5 4 3 :cut 1)))
    (let ((html-view::*html-view-largest-drawing* 50))
      (fail (html-view::picture-pdf (html-view-png 5 4 3))))))

(define-test (html-view picture-of-another-size-refused)
  ;; a small file can hold a picture one pixel wide and millions tall, a page of the PDF to each row
  (let ((asked 0))
    (sb-int:encapsulate 'html-view::png-rows 'asked
                        (lambda (function &rest arguments) (incf asked) (apply function arguments)))
    (unwind-protect
         (progn
           (fail (html-view::picture-pdf (html-view-png 1 4000 3)))
           (let ((html-view::*html-view-width* 1)) (fail (html-view::picture-pdf (html-view-png 1 33001 3)))))
      (sb-int:unencapsulate 'html-view::png-rows 'asked))
    ;; refused by its header, nothing of it unpacked
    (is eql 0 asked)))

(define-test (html-view picture-cut-into-pages)
  ;; every row is on one page and one only, the last page as tall as what is left
  (let* ((pdf (let ((html-view::*html-view-width* 10)) (html-view::picture-pdf (html-view-png 10 33 4))))
         (text (tuatara.text:octets-latin-1 pdf))
         (heights (mapcar (lambda (match) (parse-integer match :start (length "/Height ")))
                          (cl-ppcre:all-matches-as-strings "/Height \\d+" text)))
         (start (parse-integer (cl-ppcre:regex-replace "(?s).*startxref\\n(\\d+)\\n%%EOF\\n\\z" text "\\1"))))
    (is equal '(14 14 5) heights)
    (true (search "/Count 3" text))
    (true (tuatara.text:octets-at-p pdf "%PDF"))
    (is eql start (search "xref" text))
    ;; each place in the table is where that object begins
    (loop for entry in (cl-ppcre:all-matches-as-strings "\\d{10} 00000 n" text) for number from 1
          for place = (parse-integer entry :end 10)
          do (true (tuatara.text:string-at-p (format nil "~d 0 obj" number) text place) "object ~d" number))))

(defmacro with-html-view-programs ((here) &body body)
  "Run BODY as where the sandbox finds the programs named in the list HERE, a
form evaluated each time one is looked for, and no others."
  `(progn
     (sb-int:encapsulate 'tuatara.io:sandbox-find-program 'here
                         (lambda (function name) (declare (ignore function)) (find name ,here :test #'string=)))
     (unwind-protect (progn ,@body)
       (sb-int:unencapsulate 'tuatara.io:sandbox-find-program 'here))))

(define-test (html-view program-found)
  ;; one of each family with a program here; the one the setting names alone, if html-view knows it
  (let ((here '("chromium" "weasyprint")))
    (with-html-view-programs (here)
      (flet ((found ()
               (loop for (drawer . program) in (html-view::find-drawers)
                     collect (list (html-view::drawer-name drawer) program))))
        (is equal '(("Chromium" "chromium") ("WeasyPrint" "weasyprint")) (found))
        (let ((html-view::*html-view-program* "weasyprint")) (is equal '(("WeasyPrint" "weasyprint")) (found)))
        (let ((html-view::*html-view-program* "firefox"))
          (is equal '() (found))
          (true (search "which is not found" (html-view::no-drawer-words))))
        ;; Ladybird is never taken unasked; a program elsewhere is named by its path
        (setf here '("ladybird"))
        (is equal '() (found))
        (let ((html-view::*html-view-program* "ladybird")) (is equal '(("Ladybird" "ladybird")) (found)))
        (with-test-directory (dir)
          (let ((path (format nil "~aladybird" (namestring dir))))
            (let ((html-view::*html-view-program* path))
              (is equal '() (found))
              (alexandria:write-string-into-file "" path)
              (is equal (list (list "Ladybird" path)) (found)))))
        (let ((html-view::*html-view-program* "lynx"))
          (is equal '() (found))
          (true (search "no program html-view knows" (html-view::no-drawer-words))))
        (setf here '())
        (is equal '() (found))
        (true (search "install firefox" (html-view::no-drawer-words)))))))

(define-test (html-view browser-not-held-passed-over)
  ;; a browser whose processes cannot be held to their memory together is not run: the next family draws,
  ;; and the line over the pages says so; with none left, the reason is given
  (with-test-directory (dir)
    (let* ((path (namestring (merge-pathnames "page.html" dir)))
           (here '("firefox" "chromium" "weasyprint")) (asked '())
           (buffer (tuatara.buffer:make-buffer "*html-view held*")))
      (alexandria:write-string-into-file "<p>kiwi</p>" path)
      (sb-int:encapsulate
       'tuatara.io:sandbox-run 'not-held
       (lambda (function program arguments &rest keys &key memory processes &allow-other-keys)
         (declare (ignore function program keys))
         (cond ((equal arguments '("--version")) (values (tuatara.text:string-octets "WeasyPrint 1.0") :done "" 0))
               (t (push (list (fifth arguments) memory processes) asked)
                  (if (eq memory :together)
                      (values nil :unavailable "no scope here" nil)
                      (values (tuatara.text:string-octets "%PDF-1.5") :done "" 0))))))
      (unwind-protect
           (with-html-view-programs (here)
             (flet ((job () (html-view::make-html-view-job buffer path nil nil)))
               (let ((job (job)))
                 (html-view::html-view-work job)
                 (is equal (list '("firefox" :together 512) '("chromium" :together 512)
                                 ;; no more processes than any program shut in, each held alone
                                 (list "weasyprint" html-view::*html-view-memory* nil))
                     (reverse asked))
                 (true (search "by WeasyPrint 1.0 (Firefox and Chromium cannot be shut in here), laid out for paper"
                               (html-view::html-view-job-words job))))
               (setf here '("firefox" "chromium"))
               (let ((job (job)))
                 (is equal "Firefox is not run here: no scope here"
                     (handler-case (progn (html-view::html-view-work job) nil)
                       (tuatara:refusal (refused) (princ-to-string refused))))
                 (is eql nil (html-view::html-view-job-pdf job)))))
        (sb-int:unencapsulate 'tuatara.io:sandbox-run 'not-held)
        (tuatara.buffer:kill-buffer buffer)))))

(define-test (html-view program-shown-its-own-directory)
  ;; an AppImage unpacked is shown whole; beside any other bin directory may be files of a person's
  (is string= "/a/ladybird" (html-view::program-directory "/a/ladybird/usr/bin/ladybird"))
  (is string= "/home/kea/.local/bin" (html-view::program-directory "/home/kea/.local/bin/firefox"))
  (is string= "/opt/firefox" (html-view::program-directory "/opt/firefox/firefox")))

(define-test (html-view version-said-with-its-name)
  (flet ((words (family printed) (html-view::version-words (html-view::drawer-named family) printed)))
    (is string= "Mozilla Firefox 162.0" (words "firefox" (format nil "Mozilla Firefox 162.0~%")))
    (is string= "Ladybird 2026.52.0" (words "ladybird" (format nil "Version 2026.52.0~%")))
    (is string= "Ladybird" (words "ladybird" ""))))

(define-test (html-view picture-cut-said)
  ;; a picture as tall as the program cuts at is said to be only the first of the page
  (let ((html-view::*html-view-width* 5) (drawer (html-view::drawer-named "ladybird")) (tall 16384))
    (sb-int:encapsulate 'html-view::run-drawer 'cut
                        (lambda (function &rest arguments)
                          (declare (ignore function arguments))
                          (html-view-png 5 tall 4)))
    (unwind-protect
         (flet ((cut () (nth-value 1 (html-view::draw-html drawer "ladybird" #() "/a.html" nil))))
           (is eql 16384 (cut))
           (setf tall 16383)
           (is eql nil (cut)))
      (sb-int:unencapsulate 'html-view::run-drawer 'cut))))

(define-test (html-view html-files-known)
  ;; a file opened safely has no mode of its own: its name tells
  (let ((plain (tuatara.buffer:make-buffer "*html-view plain*")) (html (tuatara.buffer:make-buffer "*html-view html*")))
    (unwind-protect
         (progn
           (tuatara.modes:set-major-mode html 'tuatara:html-mode)
           (true (html-view::html-file-p plain "/a/page.HTM"))
           (true (html-view::html-file-p html "/a/page"))
           (false (html-view::html-file-p plain "/a/page.txt")))
      (mapc #'tuatara.buffer:kill-buffer (list plain html)))))

(define-test (html-view what-was-left-out-said)
  (is string= "scripts off, nothing fetched" (html-view::left-out-words 0 0 nil))
  (is string= "scripts off, nothing fetched, 1 internet address seen in it, its directory there to be read"
      (html-view::left-out-words 1 2 t))
  (true (search "nothing fetched, 3 internet addresses seen in it, 2 files beside it left out"
                (html-view::left-out-words 3 2 nil)))
  (true (search "beside it left out" (html-view::left-out-words 0 1 nil t)))
  (true (search ", counted in its first 4 MB only" (html-view::left-out-words 0 1 nil t)))
  ;; a page in UTF-16 is counted as any other
  (is = 1 (tuatara.text:html-fetches
           (html-view::html-text (concatenate 'tuatara.text:octets '(255 254)
                                              (tuatara.text:utf-16-octets "<img src='https://example.org/a'>"))))))

(define-test (html-view failure-said)
  ;; what browsers complain of in any sandbox is not why one failed
  (flet ((words (outcome said) (html-view::drawer-failure-words (second html-view::*drawers*) outcome said))
         (log-lines (&optional (last ""))
           (format nil "[2:29:1223/174530.3:ERROR:net/base/a.cc:224] no socket~%[2] Sandbox: clone()~%~a~%" last)))
    (true (search "more memory" (words :failed (log-lines))))
    (true (search "no such page" (words :failed (log-lines "no such page"))))
    (is string= "Chromium failed: OSError: No space left"
        (words :failed (format nil "Traceback (most recent call last):~%  File \"a.py\"~%OSError: No space left~%")))
    (true (search "too little room to write in: 5 MB free" (words :full "5 MB free")))
    (true (search "Chromium is not run here: no scope" (words :unavailable "no scope")))))

(define-test (html-view back-to-a-closed-file)
  ;; the file is opened again, safely when it was open so
  (with-test-directory (dir)
    (let ((path (namestring (merge-pathnames "page.html" dir))) (shown '()))
      (alexandria:write-string-into-file "<p>kiwi</p>" path)
      (sb-int:encapsulate 'tuatara:show-buffer 'shown
                          (lambda (function buffer &rest rest)
                            (declare (ignore function rest))
                            (push buffer shown)
                            buffer))
      (unwind-protect
           (let ((closed (tuatara.buffer:make-buffer "*html-view closed*")))
             (tuatara.buffer:kill-buffer closed)
             (html-view::show-source closed path t)
             (true (tuatara.io:safe-visit-p (first shown))))
        (sb-int:unencapsulate 'tuatara:show-buffer 'shown)
        (mapc #'tuatara.buffer:kill-buffer shown)))))

(defun call-with-html-view-program (script function)
  "Call FUNCTION with the family WeasyPrint and the path of a program of that
name doing what the lines of shell SCRIPT say, shut in as the real one is."
  (with-test-directory (dir)
    (funcall function (html-view::drawer-named "weasyprint")
             (namestring (put-program (merge-pathnames "weasyprint" dir) (format nil "#!/bin/sh~%~a~%" script))))))

(define-test (html-view nothing-left-on-the-drive)
  ;; a browser taken over may write what it likes: it is in the sandbox's memory, and gone with it; a link in
  ;; place of what it draws leads nowhere here, and one that writes nothing gives nothing
  (if (not (eq :ready (tuatara.io:sandbox-status)))
      (skip "no sandbox here" (true nil))
      (let ((html (tuatara.text:string-octets "<p>kiwi</p>")) (before (tuatara::private-cache-directory "html-view/")))
        (flet ((drawn (script)
                 (call-with-html-view-program
                  script (lambda (drawer program) (html-view::run-drawer drawer program html "/a/page.html" nil))))
               (left () (directory (concatenate 'string before "**/*.*") :resolve-symlinks nil)))
          (is equalp (tuatara.text:string-octets "%PDF-made")
              (drawn "cd /tmp/out; for n in $(seq 300); do mkdir d; cd d; done; echo big > f
echo said; printf %s %PDF-made > /tmp/out/page.pdf"))
          (is equal '() (left))
          (is equal nil (drawn "ln -s /nowhere /tmp/out/page.pdf"))
          (is equal nil (drawn "echo only said"))
          (is equal "WeasyPrint failed: broken"
              (handler-case (progn (drawn "echo broken >&2; exit 3") nil)
                (tuatara:refusal (refused) (princ-to-string refused))))
          (is equal '() (left))))))

(define-test (html-view second-try-not-held)
  ;; a page Firefox gives no picture of is asked for once more, cut; when it cannot be shut in then, that is why
  (let ((heights '()))
    (sb-int:encapsulate 'html-view::run-drawer 'second
                        (lambda (function drawer program html path beside &optional height)
                          (declare (ignore function drawer program html path beside))
                          (push height heights)
                          (if height (values nil "gone") nil)))
    (unwind-protect
         (is equal '(nil nil "gone")
             (multiple-value-list
              (html-view::draw-html (html-view::drawer-named "firefox") "firefox" #() "/a.html" nil)))
      (sb-int:unencapsulate 'html-view::run-drawer 'second))
    (is equal (list html-view::*html-view-tallest* nil) heights)))

(define-test (html-view names-drawn-under)
  ;; a page is drawn as HTML with the files beside it or without, or refused in words
  (is string= "page.html" (html-view::page-name "/a/notes.txt" nil))
  (is string= "page.xhtml" (html-view::page-name "/a/b.XHT" nil))
  (is string= "a page.HTM" (html-view::page-name "/a/a page.HTM" t))
  (fail (html-view::page-name "/a/notes.txt" t) 'tuatara:refusal)
  ;; a name or a directory with an octet that is no UTF-8
  (fail (html-view::page-name (format nil "/a/b~a.html" (code-char #xDCFF)) t) 'tuatara:refusal)
  (fail (html-view::page-name (format nil "/a~a/b.html" (code-char #xDCFF)) t) 'tuatara:refusal)
  (is string= "page.html" (html-view::page-name (format nil "/a/b~a.html" (code-char #xDCFF)) nil)))

(defun html-view-drawn (drawer program directory beside)
  "The octets of the PDF PROGRAM, of the family DRAWER, draws of a page.html in
DIRECTORY, the files there shown to it with BESIDE."
  (let ((path (format nil "~aa page.html" (namestring directory))))
    (html-view::draw-html drawer program (html-view::html-file-octets path) path beside)))

(define-test (html-view drawn-by-the-programs-here)
  ;; each program here draws a page, one with a script that would draw it black, and one more picture shown when asked
  (if (not (and (eq :ready (tuatara.io:sandbox-status)) (html-view::find-drawers)))
      (skip "no sandbox, or no program that draws HTML, here")
      (with-test-directory (dir)
        (alexandria:write-string-into-file "body { background: #00ff00 }" (merge-pathnames "s.css" dir))
        (alexandria:write-string-into-file
         "<!DOCTYPE html><link rel=stylesheet href=\"s.css\"><p>kiwi</p>
<script>document.body.style.background = '#000000'; document.body.textContent = 'ran'</script>"
         (merge-pathnames "a page.html" dir))
        (dolist (drawer html-view::*drawers*)
          (let ((program (find-if #'tuatara.io:sandbox-find-program (html-view::drawer-programs drawer))))
            (when program
              (let ((alone (html-view-drawn drawer program dir nil))
                    (beside (html-view-drawn drawer program dir t)))
                (true (tuatara.text:octets-at-p alone "%PDF") "~a" program)
                (true (tuatara.text:octets-at-p beside "%PDF") "~a" program)
                (isnt equalp alone beside "~a draws the style beside the page" program))))))))
