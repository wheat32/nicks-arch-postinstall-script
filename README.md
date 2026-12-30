# Nick's Arch Linux Postinstall Script

Post-install setup for a fresh Arch Linux + KDE Plasma machine.

## Status

**Last confirmed working: 2026-09-11** on Arch Linux, KDE Plasma 6.7.5

**Tested on:** vanilla Arch Linux and EndeavourOS only. Other Arch derivatives
(Manjaro, Garuda, CachyOS and the like) ship their own repositories, defaults
and display manager choices, so parts of this may not behave as described
there. Non-Arch distributions are not supported at all, since the script is
built around `pacman`.

## Running it

Run as your **normal user** (it calls `sudo` itself):

```bash
curl -fsSL https://raw.githubusercontent.com/wheat32/nicks-arch-postinstall-script/main/postinstall.sh | bash
```

or from a clone:

```bash
bash postinstall.sh
```

The script always downloads the `loose/` payload from GitHub, so it works
standalone, and never assumes a local copy of those files.

Set `REPO_BRANCH=somebranch` to pull the payload from a different branch.

Package and Flatpak installs are retried once before being reported as failed,
since a dropped connection mid-download is the most common way they fail.
`RETRY_ATTEMPTS=3` and `RETRY_DELAY=10` change how many tries and how long
between them.

### Running only part of it

Every step runs by default. To run a subset:

```bash
bash postinstall.sh --only theme      # just the light/dark mode step
bash postinstall.sh --only 13         # the same step, by number
bash postinstall.sh --only 13-15      # light/dark, cursor and decorations
bash postinstall.sh --skip games,wine # everything except those two
bash postinstall.sh --list            # show the step list and exit
bash postinstall.sh --help            # full usage
```

`--only` and `--skip` take comma-separated numbers, names or ranges, and cannot
be combined. Steps always run in script order no matter how you type them, and
an unknown step is an error rather than a silent no-op.

A partial run only asks for `sudo` if a selected step actually needs it, so
`--only panels` or `--only dolphin,imageviewer` runs without a password prompt.
It only downloads the `loose/` payload when step 9, 11 or 23 is selected, or
when step 15 finds the Willow themes missing.

Applying a global theme resets the cursor and window decoration to Breeze. When
step 13 runs without steps 14 and 15, it puts back whatever was set before,
swapping Willow Dark and Willow Light to match the mode you picked.

Steps are mostly independent, with one link worth knowing: step 15 (window
decorations) follows the light/dark choice from step 13. Run on its own, it
infers the variant from the look-and-feel already in use instead.

## What it does

| # | Step |
|---|------|
| 1 | Adds the Chaotic-AUR repository, if it isn't already configured |
| 2 | Runs a full `pacman -Syu` |
| 3 | Offers to install an AUR helper (yay or paru), unless one is already there |
| 4 | Installs `bluez`/`bluez-utils`, enables and starts `bluetooth.service` |
| 5 | If more than one kernel is installed, asks which one the bootloader should start by default |
| 6 | Installs the KDE/Plasma package set, `qt-calc` from the AUR, Discover, Flatpak and the XDG portals; adds Flathub; removes superseded packages; makes Plasma Login Manager the display manager |
| 7 | Asks which browsers you want (Floorp / Firefox / Ungoogled Chromium / Brave), installs them as Flatpaks, and grants Floorp read/write access to `$HOME` |
| 8 | Asks whether to install Thunderbird |
| 9 | Deploys the `loose/` files (both Willow themes, reference notes) |
| 10 | Asks whether to install the KDE games |
| 11 | Writes the Dolphin settings, shows the menubar, and applies the toolbar/menu layout |
| 12 | Makes the `koko` image viewer the system default |
| 13 | Asks for light or dark mode, then applies the global theme, color scheme and icons |
| 14 | Sets the Breeze Light cursor theme |
| 15 | Installs both Willow decorations and applies the one matching your light/dark choice |
| 16 | Installs the CUPS/foomatic/gutenprint stack and enables `cups.socket` + `cups.service` |
| 17 | Installs Hunspell and the en_US dictionary, and configures Sonnet for `en_US` |
| 18 | Rebuilds an identical panel + system tray on every monitor at least 1024px wide |
| 19 | Installs Wine (offering to enable `[multilib]` first) |
| 20 | Asks which office suites you want (LibreOffice / Collabora Office), same numbered selection as the browsers |
| 21 | Offers to hide developer/diagnostic entries from the application menu |
| 22 | Puts a Trash icon on the desktop of every user, and seeds `/etc/skel` for future ones |
| 23 | Gives browsers and Thunderbird Windows-style window buttons that match Willow, and deploys their `userChrome.css` |

It is safe to re-run: package installs use `--needed` and config writes are
idempotent.

## Notes

- **Step 5 asks which kernel to boot** when more than one is installed:
  latest, LTS, or anything else present (zen, hardened). It takes a number, a
  kernel name, `latest` or `lts`, and defaults to the newest on a bare Enter.
  With only one kernel installed the step is skipped entirely.
- **Step 5 touches GRUB as little as possible.** It first reads the existing
  menu and works out which kernel the current `GRUB_DEFAULT` actually boots.
  Numeric (`0`), nested numeric (`1>2`), menuentry-id and `saved` forms are all
  understood. If that is already the kernel you picked, it changes nothing
  at all and does not regenerate anything. Otherwise it rewrites only the
  `GRUB_DEFAULT` line and regenerates once with
  `grub-mkconfig -o /boot/grub/grub.cfg` (the Arch equivalent of
  `update-grub`), which is unavoidable because `GRUB_DEFAULT` is only read at
  generation time. Nothing else in `/etc/default/grub` is touched, so
  `GRUB_BACKGROUND`, `GRUB_THEME` and the rest are carried through. Both
  `/etc/default/grub` and `/boot/grub/grub.cfg` are backed up to
  `.bak.<timestamp>` first, and if the regenerated menu has lost its
  `background_image`/`set theme=` lines the backup is restored automatically.
- **Step 11 needs the payload too.** Dolphin's toolbar buttons and menu
  structure live in `~/.local/share/kxmlgui5/dolphin/dolphinui.rc` (KF6 still
  uses the `kxmlgui5` directory name), not in `dolphinrc`, so that file ships in
  `loose/` and is copied into place. Which panels are shown (Places yes;
  Folders, Information and Terminal no) is a third place again: the
  QMainWindow state blob, which KF6 keeps in
  `~/.local/state/dolphinstaterc`. Only the `State` entry is copied, not the
  window geometry keys stored beside it, since those are specific to the
  machine that produced them. Showing the menubar takes two settings,
  not one: `[MainWindow] MenuBar=Enabled`, plus `[General] Version=202`.
  Dolphin treats `version < 200` as a first run and force hides the menubar
  after reading the config, so without the version bump the `MenuBar` setting
  has no effect. On a fresh config the migrations that version gates are no-ops
  anyway. If a future Dolphin raises its own `version=` above the one in the
  shipped `dolphinui.rc`, KXMLGUI may discard the toolbar customization and
  fall back to defaults.
- **Step 23 styles window buttons** in Firefox, Floorp, Thunderbird, Brave and
  Ungoogled Chromium, whichever are installed. Close them first: an app that is
  open is skipped, and you can finish later with `--only buttons`. An app that
  has never been opened gets its profile created automatically. Brave and
  Chromium are also switched to the "Use GTK" theme, which the buttons need.
  The work is done by `loose/windows-buttons.sh`, which runs on its own too, and
  `bash windows-buttons.sh --undo` takes the buttons off again.
- **Step 18** needs a running Plasma session. It deletes the existing panels and
  recreates one per screen, so pinned launchers go back to the defaults. The
  layout is copied from the main monitor (the ASUS XG27ACDNG on DP-4):
  bottom, left-aligned, floating, adaptive opacity, `holidaysevents`
  calendar plugin only, and the weather widget hidden in the tray.
  Panel height is inherited from whatever panel is already there, so a rebuild
  never silently shrinks it. A newly created panel would otherwise be 30px,
  thinner than the one Plasma itself creates. 30px is used only when there is
  no existing panel to copy. Force a specific height with
  `PANEL_HEIGHT=44 bash postinstall.sh`.
  Screens narrower than 1024px are skipped so a small capture/TV output
  doesn't get an unusable taskbar. Override with
  `PANEL_MIN_SCREEN_WIDTH=0 bash postinstall.sh`.
- **Light/dark mode** sets the global theme (`org.kde.breeze.desktop` /
  `org.kde.breezedark.desktop`), the color scheme (`BreezeLight` / `BreezeDark`,
  keeping the `#926EE4` accent) and the icon theme (`breeze` / `breeze-dark`),
  and picks Willow Light or Willow Dark for the window decorations. The theme is
  applied without `--resetLayout`, so it does not disturb the panels.
  Both Willow variants are installed either way, so switching later is just a
  System Settings change.
- The **cursor is Breeze Light in both modes**, by design. It does not follow
  the light/dark choice.
- **Plasma Login Manager, not SDDM.** `plasma-login-manager` is installed as
  part of step 6 and enabled as the display manager; `sddm-kcm` is not
  installed. Only one unit can hold the `display-manager.service` alias, so any
  existing display manager is disabled first, and if enabling fails the
  previous one is put back so the machine is never left without a login screen.
  It is enabled but **not** started, since switching display managers
  mid-session would kill the running desktop: it takes effect on the next
  reboot. An SDDM that is already installed is left on disk, just disabled.
- The **login screen follows the light/dark choice too.** The greeter runs as
  its own system user and reads its own config, not yours, which is why it
  otherwise stays light. The script writes the color scheme, icon theme and
  global theme into `/var/lib/plasmalogin/.config/kdeglobals`, owned by the
  `plasmalogin` user.
- **Chaotic-AUR** is set up before anything is installed, so its packages are
  available to every later step. **No key is hardcoded.** The script downloads
  `chaotic-keyring.pkg.tar.zst`, reads the fingerprints the keyring itself
  declares as trusted (`chaotic-trusted`), prints them, and imports and locally
  signs exactly those, so a key rotation or an added key is picked up
  automatically. It then installs the keyring and mirrorlist from their URLs so
  pacman verifies each `.sig` against the keys just trusted, and the keyring's
  own install hook runs a full populate (which applies revocations). Finally it
  appends a `[chaotic-aur]` section to `/etc/pacman.conf` (backed up first).
  Skipped entirely if `[chaotic-aur]` is already present. This is a third-party
  repository. Adding it means trusting its maintainers to ship packages that
  run as root on your machine.
- **AUR packages** listed in `PKGS_AUR` (currently `qt-calc`) are installed in
  step 6 with `git` + `makepkg`, so they work even if you chose no AUR helper.
  Build dependencies are removed again afterwards, and a package that a
  configured repository carries is installed from there instead.
- **`koko` instead of Gwenview.** As of KDE Gear 26.08 it is
  [proposed as Gwenview's replacement][photos]. The script installs `koko` and
  removes `gwenview` if a previous install left it behind (`pacman -Rns`,
  skipped when it isn't installed, reported rather than forced if something
  still requires it). Add packages to `PKGS_REMOVE` to retire others the same
  way.

[photos]: https://pointieststick.com/2026/09/06/photos-a-proposed-replacement-for-gwenview/

- **An AUR helper is offered, not assumed.** If `yay` or `paru` is already
  installed the step is skipped. Otherwise you pick one or neither, never
  both. Both live in Chaotic-AUR, so this is a normal `pacman` install; if the
  repository isn't available the step falls back to building from the AUR with
  `git` + `makepkg`.
- **`koko` as the default image viewer.** The Default Applications KCM keys its
  *Multimedia > Image viewer* dropdown off `image/png` alone, so that entry is
  written to both `[Added Associations]` and `[Default Applications]` in
  `~/.config/mimeapps.list`, which is what makes System Settings show it. The
  other image types it handles are set as defaults too, so every image actually
  opens in it. Video types it also claims are left alone. The app's display
  name is read from its `.desktop` file at run time rather than hardcoded, since
  upstream has changed it before (Photos in 26.08, Koko again in 26.12).
- **Application menu cleanup (step 21)** is opt-in. It hides these entries:
  Icon Browser, Meld, Qt Assistant, Qt D-Bus Viewer, Qt Linguist, Qt Widgets
  Designer, Qt V4L2 test Utility, Qt V4L2 video capture utility, UXTerm, XTerm
  and YAD settings. Hiding copies the original `.desktop` file into
  `~/.local/share/applications` and sets `NoDisplay=true`, so the program stays
  installed and still works from a terminal, from "Open with" and for file
  associations. It just leaves the menu. Entries that aren't installed are
  counted and skipped. To bring one back, delete its file from
  `~/.local/share/applications`. Edit `MENU_HIDE` to change the list.
- **It finishes with a reboot reminder**, in the terminal and as a desktop
  notification. The notification goes through `notify-send` (from `libnotify`,
  which is in the package list for exactly this) and falls back to
  `kdialog --passivepopup` if that is missing. It reports the failure count when
  something went wrong, and is skipped silently when there is no graphical
  session (over SSH or from a bare TTY) rather than erroring.
- **Trash on the desktop (step 22)** writes a `Type=Link` entry pointing at
  `trash:/` into each user's Desktop folder, the same file Plasma creates when
  you drag Trash out yourself. It covers every account in `/etc/passwd` between
  `UID_MIN` and `UID_MAX` (from `/etc/login.defs`) that has a real shell and an
  existing home, honouring `XDG_DESKTOP_DIR` where one is set and creating the
  Desktop folder only when it is genuinely missing. Users that already have the
  icon are left alone, so re-running is safe. It also drops the same file into
  `/etc/skel/Desktop`, so accounts created later get it as well. Those stay
  root-owned, and `useradd` reassigns them when it copies the skeleton. Needs
  root, since it writes into other users' homes and `/etc/skel`.
- **Flatpak apps do not appear in the application menu until you reboot.**
  `/etc/profile.d/flatpak.sh` adds the Flatpak export directories to
  `XDG_DATA_DIRS`, but only when a session starts, and the session running the
  script began before Flatpak was installed. Running `flatpak` by hand before
  that reboot prints a warning about the same thing. Both are cosmetic and the
  reboot clears them. Avoid running `flatpak` manually while the script is
  working, though: it takes a lock on the system installation and the two can
  block each other.
- `cups-browsed` is installed but left disabled, matching the reference system.
