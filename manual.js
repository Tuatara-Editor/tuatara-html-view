window.tuataraManualText = {"01-what-html-view-is":" what html-view is a package that shows an html file as it looks, drawn by a browser installed on your computer. tuatara opens an html file as text. this package has the same file drawn and shows the result as pages, in the view tuatara shows a pdf in. the browser runs in the background, shut in by tuatara's sandbox. it has no network and runs no script.","01-what-html-view-is#the-programs-that-draw":"1.1 the programs that draw three families of programs are looked for, and the first one found draws the page, in this order: family how the page is laid out text in the pages firefox as in a window, 900 pixels wide none: a picture chromium as when printed on paper can be searched and copied weasyprint by its styles for a screen, on paper can be searched and copied weasyprint is no browser. it draws newer styling wrongly or not at all, so take what it shows as a sketch of the page. a fourth, ladybird, is used only when the setting names it (chapter 3). it lays a page out as in a window and gives a picture. it is alpha software: its makers promise nothing about its security yet.","01-what-html-view-is#what-this-manual-covers":"1.2 what this manual covers chapter 2 shows a page, and the files beside it. chapter 3 says what the browser can reach, and lists the settings and limits. chapter 4 lists every command and setting.","02-showing-a-page":" showing a page one key goes from an html file to its pages and back. open the file and press c-c v , or run m-x html-view . the file is drawn as it was last saved. when it is drawn, its pages take the place of its text. press c-c v there to come back; t does the same. a drawing under way is listed by c-x j , where d marks it and x stops what is marked. a file opened safely, as one in a directory you do not trust is, has no key for it: run m-x html-view . it is drawn the same way. the pages are moved through as those of a pdf: l and h turn them, + and - change their size. tuatara's manual, chapter 16, has all the keys. a page drawn by firefox is one picture, cut into pages where it happens to fall, so a line of text can be cut in two.","02-showing-a-page#the-line-over-the-pages":"2.1 the line over the pages the line over the pages says which program drew the file, with its version, and what was left out: html drawn by mozilla firefox 162.0: scripts off, nothing fetched, 3 internet addresses seen in it, 2 files beside it left out (c-u c-c v shows them) the numbers count the addresses found in the file for pictures, styles and the like. take them as a hint, never as proof: a page can name an address in ways that are not found, a style sheet or a script can name more, and one in a comment is counted. that nothing is fetched holds whatever the numbers say.","02-showing-a-page#the-files-beside-a-page":"2.2 the files beside a page a page often takes its pictures and styles from files beside it. they are left out at first. press c-u c-c v , in the file or in its pages, to have it drawn again with them. the browser can then read everything in the directory the file is in, and in the directories within it, but can change no file there. for a link to a file, that is the directory the file itself is in. a page directly in your home directory or in /tmp is refused: move it to a directory of its own first.","02-showing-a-page#a-file-changed-since-it-was-drawn":"2.3 a file changed since it was drawn the pages are those of the file as it was when it was drawn. after changing and saving the file, go back to its text and press c-c v to draw it again.","03-safety-settings-and-limits":" safety, settings and limits what a page can and cannot reach while it is drawn, and what can be set.","03-safety-settings-and-limits#safety":"3.1 safety the browser runs in tuatara's sandbox. in there: there is no network, so nothing is fetched and nobody learns that you opened the file; your home directory is not there. the browser sees the system's programs and fonts, a copy of the page, and with c-u c-c v the directory the page is in, whose full path it can learn; scripts are turned off in the browser's own preferences, in ladybird by an argument. weasyprint runs none; the browser's profile, and everything else it writes, is kept in memory and gone afterwards. only the picture or pdf it draws is handed to tuatara. browsers of the chromium family have a sandbox of their own that cannot start inside another. it is turned off, so tuatara's sandbox is the only one. firefox keeps the parts of its own that work there. with c-u c-c v one thing more can be reached: a program of yours that listens on a socket kept as a file in the page's directory. files copied from elsewhere hold no such sockets. without the sandbox nothing is drawn. m-x self-check says whether it works here, and which program draws html files. what is shown is how one browser draws the file, without scripts. another browser, another width or a script can make the same file look different, and a page can hold text that is not shown at all. read the file's text as well when that matters.","03-safety-settings-and-limits#settings":"3.2 settings set them in the package's :config in your init file, after the package is loaded: (load-package \"html-view\" :source \"https://github.com/tuatara-editor/tuatara-html-view\" :config (setf *html-view-program* \"chromium\")) setting default values what it changes *html-view-program* nil nil, or text the program m-x html-view has html files drawn by. *html-view-width* 900 a whole number from 320 to 1920 how wide the window is, in pixels, that a browser of the firefox family, or ladybird, lays a page out for. *html-view-seconds* 60 a whole number, 1 or more the seconds a program drawing an html file may run before it is ended.","03-safety-settings-and-limits#a-program-that-is-not-installed":"3.2.1 a program that is not installed *html-view-program* can be the path of a program outside the system's own directories, such as a browser unpacked in your home directory. an appimage cannot run in the sandbox as it is, so unpack it first with ./name.appimage --appimage-extract , then name the program inside it: (setf *html-view-program* \"~/programs/ladybird/usr/bin/ladybird\") the program is shown its own directory, read only: the whole appimage, or for any other program the directory it is in. such a program is not updated with your system. an old browser has known holes, so fetch new versions yourself.","03-safety-settings-and-limits#limits":"3.3 limits all that a browser starts may take 2 gb of memory together ( *sandbox-total-memory* , a setting of tuatara's). that needs a system with systemd. without it no browser is run: weasyprint draws the page when it is installed, and the line over the pages names the browsers passed over. each of weasyprint's processes may then take 2 gb, with no limit on them together. a program that takes longer than a minute ( *html-view-seconds* ) is stopped. an html file larger than 64 mb is not drawn. the addresses in it are counted in its first 4 mb, which the line over the pages says of a larger file. with c-u c-c v the file's name must end as html does, in .html , .htm , .xhtml , .xht or .shtml , and its path must be utf-8. firefox gives no picture of a page taller than about 32,000 pixels. then its first 30,000 are drawn, and the line over the pages says so. a page laid out by the height of the window can look stretched when that happens. ladybird cuts a page at 16,384 pixels, and the line over the pages says so. a page that sends the browser on to another address at once can give nothing in chromium, which is said. fonts installed in your home directory are not used. files on another machine ( /ssh: ) are not drawn.","04-every-command-and-setting":" every command and setting each command and setting of html-view, to look one up by name. the tables are made from the program each time this manual is made, so they never list a command or setting that html-view does not have. the first table has four columns. the first two are keys: the modal keys, which work only with modal editing on, and the non-modal keys, which work with it off too. a command with no key says m-x and its name in the second column, because you can only run it by its name. the third column is the name of the command and the fourth says what it does. to run a command by its name, press m-x , type a few letters of the name and press ret . to find a command from within the editor, press c-h f . to find the command that a key runs, press c-h k and then the key. the editor's own settings and commands are in chapters 21 and 22 of its manual.","04-every-command-and-setting#every-command":"4.1 every command modal non-modal command what it does none c-c v html-view show the html file at hand as it looks, as pages, and there come back to its text.","04-every-command-and-setting#every-setting":"4.2 every setting setting default values what it changes *html-view-program* nil nil, or text the program m-x html-view has html files drawn by. *html-view-seconds* 60 a whole number, 1 or more the seconds a program drawing an html file may run before it is ended. *html-view-width* 900 a whole number from 320 to 1920 how wide the window is, in pixels, that a browser of the firefox family, or ladybird, lays a page out for."};
// The manual's pages: filter the contents column to the headings whose title or
// text holds what is typed in its box, and change between light and dark
// colours (the choice kept in this browser for the next page). The entry for
// the part being read is marked as the page scrolls. The text of
// every section comes before this script, in window.tuataraManualText, made
// when the manual is built. Links are left alone. No address is ever loaded.
(function () {
  var root = document.documentElement;
  var key = "tuatara-manual-theme";
  var saved = null;
  try { saved = window.localStorage.getItem(key); } catch (e) { saved = null; }
  if (saved === "light" || saved === "dark") { root.setAttribute("data-theme", saved); }

  function dark() {
    var chosen = root.getAttribute("data-theme");
    if (chosen) { return chosen === "dark"; }
    return Boolean(window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches);
  }

  var button = document.querySelector("button.theme");
  if (button) {
    var label = function () {
      button.textContent = dark() ? "Light" : "Dark";
      button.setAttribute("aria-label", dark() ? "Use light colours" : "Use dark colours");
    };
    button.hidden = false;
    label();
    button.addEventListener("click", function () {
      var next = dark() ? "light" : "dark";
      root.setAttribute("data-theme", next);
      try { window.localStorage.setItem(key, next); } catch (e) { /* kept for this page only */ }
      label();
    });
  }

  var nav = document.querySelector("nav.toc");
  var box = nav && nav.querySelector("input");
  if (!box) { return; }
  var texts = window.tuataraManualText || {};

  // The key of a section in the text: a chapter's page name without its
  // ending, then # and the heading's id. On the page of every chapter the
  // links are "10-directories.html#marks", on the whole manual "#10-directories--marks".
  function keyOf(href) {
    var parts = /^#?([0-9]+-[^#.]*?)(?:\.html)?(?:(?:#|--)(.*))?$/.exec(href || "");
    if (!parts) { return null; }
    return parts[2] ? parts[1] + "#" + parts[2] : parts[1];
  }

  // Show ITEM when its title or text holds WORDS, or any entry under it does.
  function show(item, words) {
    var link = item.querySelector(":scope > a");
    var title = link ? link.textContent.toLowerCase() : "";
    var text = (link && texts[keyOf(link.getAttribute("href"))]) || "";
    var hit = words === "" || title.indexOf(words) !== -1 || text.indexOf(words) !== -1;
    item.querySelectorAll(":scope > ol > li").forEach(function (inner) {
      if (show(inner, words)) { hit = true; }
    });
    item.classList.toggle("hidden", !hit);
    return hit;
  }

  box.addEventListener("input", function () {
    var words = box.value.trim().toLowerCase().replace(/\s+/g, " ");
    nav.classList.toggle("filtering", words !== "");
    nav.querySelectorAll("ol.chapters > li").forEach(function (item) { show(item, words); });
  });

  // The entry of the column for the part being read is marked, following as
  // the page is scrolled: the last heading that has reached the middle of
  // the window, and the entries it is under, so a section folded out of sight
  // leaves the section holding it marked. On the whole manual, where no chapter is marked as the one
  // shown, its chapter is unfolded too.
  var whole = !nav.querySelector("li.here");
  var here = location.pathname;
  var marks = [];
  nav.querySelectorAll("ol.chapters a").forEach(function (link) {
    var url = new URL(link.href, location.href);
    if (url.pathname !== here) { return; }
    var target = url.hash ? document.getElementById(decodeURIComponent(url.hash.slice(1)))
                          : document.querySelector("main h1");
    if (target) { marks.push({ link: link, target: target, top: 0 }); }
  });
  if (marks.length === 0) { return; }
  var marked = null;

  function measure() {
    marks.forEach(function (mark) { mark.top = mark.target.getBoundingClientRect().top + window.scrollY; });
    marks.sort(function (a, b) { return a.top - b.top; });
  }

  // Mark or unmark the entry of MARK and every entry it is under.
  function light(mark, on) {
    for (var item = mark.link.closest("li"); item && nav.contains(item); item = item.parentElement.closest("li")) {
      item.querySelector(":scope > a").classList.toggle("in-view", on);
    }
  }

  // Keep LINK in view in whichever part of the column scrolls.
  function reveal(link) {
    [nav, nav.querySelector("ol.chapters")].forEach(function (box) {
      if (!box || box.scrollHeight <= box.clientHeight) { return; }
      var outer = box.getBoundingClientRect();
      var inner = link.getBoundingClientRect();
      if (inner.top < outer.top) { box.scrollTop -= outer.top - inner.top + 24; }
      else if (inner.bottom > outer.bottom) { box.scrollTop += inner.bottom - outer.bottom + 24; }
    });
  }

  // Mark the entry of the last heading at or above the middle of the
  // window, the first when none is: a search in the measured places, the
  // page changed only when the entry is another.
  function follow() {
    var line = window.scrollY + window.innerHeight / 2;
    var low = 0, high = marks.length - 1, found = marks[0];
    while (low <= high) {
      var middle = (low + high) >> 1;
      if (marks[middle].top <= line) { found = marks[middle]; low = middle + 1; } else { high = middle - 1; }
    }
    if (found === marked) { return; }
    if (marked) { light(marked, false); }
    marked = found;
    light(marked, true);
    if (whole) {
      var chapter = marked.link.closest("ol.chapters > li");
      nav.querySelectorAll("ol.chapters > li.here").forEach(function (item) {
        if (item !== chapter) { item.classList.remove("here"); }
      });
      if (chapter) { chapter.classList.add("here"); }
    }
    reveal(marked.link);
  }

  // Measure again when pictures have loaded or the window changed size.
  function again() {
    measure();
    if (marked) { light(marked, false); }
    marked = null;
    follow();
  }

  measure();
  follow();
  window.addEventListener("scroll", follow, { passive: true });
  window.addEventListener("resize", again);
  window.addEventListener("load", again);
}());
