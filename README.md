# html-view

Read the manual:
[tuatara-editor.github.io/tuatara-html-view](https://tuatara-editor.github.io/tuatara-html-view/).

HTML files shown in Tuatara as they look, drawn by a browser installed on your
computer.

The browser runs in the background, shut in by Tuatara's sandbox: it has no
network and runs no script. Pictures and styles in files beside the page are
left out until you ask for them, and the line over the pages says how many were.
One of the Tuatara project's packages, not part of the editor.

`C-c v` in an HTML file shows it as it looks, and `C-c v` there comes back.

## What it needs

- Tuatara 0.90.76 or later, in a window or in a terminal that shows pictures.
- bubblewrap, which Tuatara's sandbox runs on.
- One of Firefox, Chromium and WeasyPrint, from the system's own packages, or a
  browser unpacked in a directory of yours and named in a setting. One
  installed as a Flatpak or a Snap is not found.

| System | Command |
|---|---|
| Fedora | `sudo dnf install firefox bubblewrap` |
| Debian | `sudo apt install firefox-esr bubblewrap` |
| Ubuntu | `sudo apt install weasyprint bubblewrap` |
| Arch, Omarchy | `sudo pacman -S firefox bubblewrap` |

Ubuntu's own firefox and chromium packages install Snaps, so WeasyPrint is
named for it.

## Installing it, step by step

1. **Install what it needs**, with the command for your system above.
2. **Open your init file**: in Tuatara press `C-x C-f`, type
   `~/.config/tuatara/init.lisp` and press `RET`.
3. **Add this line** to it:

   ```lisp
   (load-package "html-view" :source "https://github.com/Tuatara-Editor/tuatara-html-view")
   ```

4. **Save** with `C-x C-s`, **quit** with `C-x C-c`, and **start Tuatara
   again**. Answer `y` when it asks whether to load html-view; it asks once.
5. **Check it**: open an HTML file and press `C-c v`.

## On a machine without internet

Tuatara compiles the package itself, so only fetching it needs the internet.
On a machine with internet:

```sh
git clone https://github.com/Tuatara-Editor/tuatara-html-view
git -C tuatara-html-view verify-commit HEAD
```

The second command checks who signed the last commit.

Copy the directory to the other machine, for instance to
`~/tuatara-packages/tuatara-html-view`, and name it in the init file:

```lisp
(load-package "html-view" :source "~/tuatara-packages/tuatara-html-view")
```

## Licence

GPL-3.0-or-later; see `LICENSE` at the top of this repository.

## Working on it

```sh
tools/test.sh
```

runs its tests against a Tuatara source tree: `../tuatara` beside this
repository, or `../../tuatara` beside the directory it is in, unless
`TUATARA_SOURCE` names another. How a package is laid out and which of
Tuatara's names it may use are in Tuatara's
[HACKING.org](https://github.com/Tuatara-Editor/tuatara/blob/main/HACKING.org);
bug reports, ideas and how changes are made in
[CONTRIBUTING.md](CONTRIBUTING.md). The manual's source is in `doc/manual/`;
`tools/manual-html.sh` in a Tuatara tree, given this repository's directory,
makes its pages.
