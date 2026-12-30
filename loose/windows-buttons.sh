#!/usr/bin/env bash
# Windows-style minimize/maximize/close buttons for browsers and Thunderbird on
# KDE Plasma, sized to match the Willow window decorations.
#
# Styles whichever of these are installed:
#   Firefox, Brave                             native or Flatpak
#   Floorp, Thunderbird, Ungoogled Chromium    Flatpak
#
# postinstall.sh runs this as step 23. It also works on its own:
#
#   bash windows-buttons.sh                    set up
#   bash windows-buttons.sh --brave-width 63   set up, with wider or narrower
#                                              Brave and Chromium buttons
#   bash windows-buttons.sh --undo             remove everything this added
#
# Apps that are open are skipped, and make it exit with status 1.
set -euo pipefail

THEME="Breeze-Windows"
BRAVE_WIDTH=44   # same width as Firefox's buttons and the Willow theme
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/windows-buttons"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
MOZ_IMPORT='@import url("windows-buttons.css");'
GTK_IMPORT="@import 'windows-buttons.css';"

# Mozilla apps:  label | process names | Flatpak id | profile roots
# Roots are relative to ~/.var/app/<id>. Newer versions may use the config one.
MOZ_APPS=(
    "Firefox|firefox firefox-bin firefox-esr|org.mozilla.firefox|.mozilla/firefox config/mozilla/firefox"
    "Floorp|floorp floorp-bin|one.ablaze.floorp|.floorp config/floorp"
    "Thunderbird|thunderbird thunderbird-bin|org.mozilla.thunderbird|.thunderbird config/thunderbird"
)
MOZ_NATIVE_ROOTS=("$HOME/.mozilla/firefox" "$CONFIG/mozilla/firefox")

# Chromium apps:  label | command pattern | Flatpak id | user data folder
# The folder is relative to ~/.var/app/<id>/config.
CHROMIUM_APPS=(
    "Brave|/brave( .*)?$|com.brave.Browser|BraveSoftware/Brave-Browser"
    "Ungoogled Chromium|^/app/chromium/|io.github.ungoogled_software.ungoogled_chromium|chromium"
)

SKIPPED=0

say()  { printf '%s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
die()  { printf 'Error: %s\n' "$*" >&2; exit 1; }

has_flatpak() { command -v flatpak >/dev/null && flatpak info "$1" >/dev/null 2>&1; }

native_cmd()
{
    local c
    for c in "$@"
    do
        [ -x "/usr/bin/$c" ] && { echo "/usr/bin/$c"; return 0; }
    done
    return 1
}

# These apps rewrite their settings when they close, which would undo changes
# made while they are open. Native and Flatpak copies look alike here, so either
# one being open skips both.
skip_if_running()   # label, pgrep arguments...
{
    local label=$1
    shift
    pgrep -u "$(id -u)" "$@" >/dev/null || return 1
    warn "$label is open, so it was skipped. Close it completely, then run this again."
    SKIPPED=1
}

# ---------- Firefox, Floorp and Thunderbird ----------

moz_profiles()   # prints every profile folder below the given roots
{
    local root
    for root in "$@"
    do
        [ -d "$root" ] || continue
        find "$root" -mindepth 2 -maxdepth 2 -name prefs.js -printf '%h\n'
    done
}

moz_css()
{
    cat <<'CSS'
/* Windows-style window buttons, sized to match the Willow theme (44x28) */
.titlebar-button {
  appearance: none !important;
  box-sizing: border-box !important;
  width: 44px !important; min-width: 44px !important; max-width: 44px !important;
  height: 28px !important; min-height: 28px !important; max-height: 28px !important;
  margin: 0 !important; padding: 0 !important;
  border: none !important; border-radius: 0 !important;
  background: transparent !important;
  align-self: flex-start !important;
}
/* Firefox and Floorp pad the top by a pixel when the window isn't maximized; let the buttons touch the edge */
:root[customtitlebar] :is(#toolbar-menubar, #TabsToolbar) { padding-top: 0 !important; }
.titlebar-buttonbox-container { margin-top: 0 !important; padding-top: 0 !important; }
.titlebar-buttonbox { appearance: none !important; align-items: flex-start !important; }
.titlebar-button > .toolbarbutton-icon {
  appearance: none !important;
  list-style-image: none !important;
  content: "" !important;
  width: 44px !important; height: 28px !important;
  margin: 0 !important; padding: 0 !important;
  border-radius: 0 !important; outline: none !important; box-shadow: none !important;
  opacity: 1 !important;
  /* Under Breeze, Firefox swaps the symbol's color on hover; keep the button's own */
  color: inherit !important;
  background: currentColor !important;
  mask: var(--wb-glyph) center / 10px 10px no-repeat !important;
}
.titlebar-min     { --wb-glyph: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='10' height='10'%3E%3Cpath d='M0 5h10v1H0z'/%3E%3C/svg%3E"); }
.titlebar-max     { --wb-glyph: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='10' height='10'%3E%3Cpath fill-rule='evenodd' d='M0 0h10v10H0zM1 1v8h8V1z'/%3E%3C/svg%3E"); }
.titlebar-restore { --wb-glyph: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='10' height='10'%3E%3Cpath fill-rule='evenodd' d='M0 2h8v8H0zM1 3v6h6V3zM2 0h8v8H9V1H2z'/%3E%3C/svg%3E"); }
.titlebar-close   { --wb-glyph: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='10' height='10'%3E%3Cpath d='M.5 0L5 4.5 9.5 0l.5.5L5.5 5 10 9.5l-.5.5L5 5.5.5 10 0 9.5 4.5 5 0 .5z'/%3E%3C/svg%3E"); }
.titlebar-button:hover { background: color-mix(in srgb, currentColor 10%, transparent) !important; }
.titlebar-close:hover  { background: #c42b1c !important; color: white !important; }
CSS
}

# Start the app without a window, just long enough for it to make a profile.
# Flatpaks need --die-with-parent for this: without it, stopping "flatpak run"
# leaves the app itself running and holding on to the profile.
moz_create_profile()   # launch command (as one string), profile roots...
{
    local launch=$1 pid i
    shift
    # shellcheck disable=SC2086
    timeout 30 $launch --headless </dev/null >/dev/null 2>&1 &
    pid=$!
    for (( i = 0; i < 50; i++ ))
    do
        sleep 0.5
        [ -z "$(moz_profiles "$@")" ] || break
        kill -0 "$pid" 2>/dev/null || break
    done
    # Let it finish writing before stopping it.
    sleep 2
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
}

moz_install()   # label, launch command (as one string), profile roots...
{
    local label=$1 launch=$2 p found=0
    shift 2
    if [ -z "$(moz_profiles "$@")" ]
    then
        say "$label: creating a profile..."
        moz_create_profile "$launch" "$@"
    fi
    while IFS= read -r p
    do
        [ -n "$p" ] || continue
        found=1
        mkdir -p "$p/chrome"
        moz_css > "$p/chrome/windows-buttons.css"
        if ! grep -qsF "$MOZ_IMPORT" "$p/chrome/userChrome.css"
        then
            # @import has to come first, so keep any existing rules below it
            { printf '%s\n' "$MOZ_IMPORT"; cat "$p/chrome/userChrome.css" 2>/dev/null || true; } > "$p/chrome/userChrome.css.new"
            mv "$p/chrome/userChrome.css.new" "$p/chrome/userChrome.css"
        fi
        touch "$p/user.js"
        sed -i '/\/\/ windows-buttons$/d' "$p/user.js"
        {
            printf '%s\n' 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true); // windows-buttons'
            printf '%s\n' 'user_pref("browser.tabs.inTitlebar", 1); // windows-buttons'
        } >> "$p/user.js"
        say "$label: styled $p"
    done < <(moz_profiles "$@")
    if [ "$found" = 0 ]
    then
        warn "$label has no profile yet. Open it once, close it, and run this again."
        SKIPPED=1
    fi
}

moz_undo()   # label, profile roots...
{
    local label=$1 p
    shift
    while IFS= read -r p
    do
        [ -f "$p/chrome/windows-buttons.css" ] || continue
        rm -f "$p/chrome/windows-buttons.css"
        if [ -f "$p/chrome/userChrome.css" ]
        then
            sed -i '/^@import url("windows-buttons.css");$/d' "$p/chrome/userChrome.css"
            [ -s "$p/chrome/userChrome.css" ] || rm -f "$p/chrome/userChrome.css"
        fi
        if [ -f "$p/user.js" ]
        then
            sed -i '/\/\/ windows-buttons$/d' "$p/user.js"
            [ -s "$p/user.js" ] || rm -f "$p/user.js"
        fi
        # user.js values are copied into prefs.js, so clear those too. Any other
        # userChrome.css rules still need the stylesheets setting, so keep it then.
        sed -i '/"browser.tabs.inTitlebar"/d' "$p/prefs.js"
        [ -f "$p/chrome/userChrome.css" ] \
            || sed -i '/"toolkit.legacyUserProfileCustomizations.stylesheets"/d' "$p/prefs.js"
        say "$label: restored $p"
    done < <(moz_profiles "$@")
}

# ---------- Brave and Chromium ----------

chromium_major()   # prints the Chromium version the browser is built on, e.g. 159
{
    timeout 20 "$@" --version 2>/dev/null | grep -oE '[0-9]+(\.[0-9]+)+' | head -1 | cut -d. -f1 || true
}

gtk_css()   # folder, Chromium version. Writes windows-buttons.css and its images
{
    local d=$1 major=${2:-} img css b s sym bsym fg bg hov
    img="$d/windows-buttons"; css="$d/windows-buttons.css"; mkdir -p "$img"
    # Each symbol is drawn twice: 44x28 for GTK apps, and 40 tall for browsers,
    # where the buttons fill the whole tab bar.
    svg()
    {
        printf "<svg xmlns='http://www.w3.org/2000/svg' width='44' height='28'><path fill-rule='evenodd' d='%s'/></svg>\n" "$2" > "$img/$1-symbolic.svg"
        printf "<svg xmlns='http://www.w3.org/2000/svg' width='%s' height='40'><path fill-rule='evenodd' transform='translate(%s 6)' d='%s'/></svg>\n" "$BRAVE_WIDTH" "$(( (BRAVE_WIDTH - 44) / 2 ))" "$2" > "$img/$1-tall-symbolic.svg"
    }
    svg min     'M17 14h10v1H17z'
    svg max     'M17 9h10v10H17zM18 10v8h8v-8z'
    svg restore 'M17 11h8v8h-8zM18 12v6h6v-6zM19 9h8v8h-1v-7h-7z'
    svg close   'M17.5 9L22 13.5L26.5 9L27 9.5L22.5 14L27 18.5L26.5 19L22 14.5L17.5 19L17 18.5L21.5 14L17 9.5Z'

    # The :not() parts only make these rules outrank the theme's own.
    # Only Chromium browsers have the "windowcontrols" part, so GTK apps skip those rules.
    local app='button.titlebutton:not(.x):not(.y)' web='windowcontrols button.titlebutton:not(.x):not(.y):not(.z)'
    cat > "$css" <<CSS
/* Windows-style window buttons */
window headerbar $app, window .titlebar $app {
  min-width: 44px; min-height: 28px; margin: 0; padding: 0;
  border: none; border-radius: 0; box-shadow: none; outline: none;
  -gtk-icon-transform: translate(500px, 500px);
}
/* Browsers: no gaps, so the buttons touch each other and the window edge.
   The -6px cancels the space Chromium always puts between buttons. */
window headerbar.header-bar.titlebar:not(.x):not(.y) { padding: 0; }
window headerbar $web { min-width: ${BRAVE_WIDTH}px; min-height: 40px; margin: 0 0 0 -6px; }
window headerbar $web.close { margin: 0; border-radius: 0 5px 0 0; }
window.maximized headerbar $web.close { border-radius: 0; }
CSS
    for b in minimize maximize close
    do
        case $b in
            minimize) sym=min   bsym=min ;;
            maximize) sym=max   bsym=restore ;;
            close)    sym=close bsym=close ;;
        esac
        for s in '' ':backdrop' ':hover' ':backdrop:hover' ':active'
        do
            fg='@theme_fg_color' bg='transparent' hov='transparent'
            case $s in
                *:hover|*:active)
                    bg='alpha(@theme_fg_color, 0.1)' hov='alpha(#888888, 0.25)'
                    if [ $b = close ]
                    then
                        fg='white' bg='#c42b1c' hov='#c42b1c'
                    fi ;;
            esac
            cat >> "$css" <<CSS
window headerbar $app.$b$s, window .titlebar $app.$b$s {
  color: $fg; background-color: $bg;
  background-image: -gtk-recolor(url("windows-buttons/$sym-symbolic.svg"));
  background-size: 44px 28px; background-position: center; background-repeat: no-repeat;
}
window.maximized headerbar $app.$b$s, window.maximized .titlebar $app.$b$s {
  background-image: -gtk-recolor(url("windows-buttons/$bsym-symbolic.svg"));
}
window headerbar $web.$b$s {
  background-image: -gtk-recolor(url("windows-buttons/$sym-tall-symbolic.svg")); background-size: ${BRAVE_WIDTH}px 40px;
}
window.maximized headerbar $web.$b$s {
  background-image: -gtk-recolor(url("windows-buttons/$bsym-tall-symbolic.svg")); background-color: $hov;
CSS
            # Before Chromium 160, maximized Private windows have a dark bar but still get these
            # buttons in KDE's text color. This gray is readable on both light and dark bars.
            if [ "$fg" != white ] && ! [ "$major" -ge 160 ] 2>/dev/null
            then
                fg='mix(@theme_fg_color, #888888, 0.9)'
            fi
            printf '  color: %s;\n}\n' "$fg" >> "$css"
        done
    done
}

breeze_dir()
{
    local d
    for d in "$DATA/themes/Breeze" /usr/share/themes/Breeze
    do
        [ -f "$d/gtk-3.0/gtk.css" ] && { echo "$d"; return 0; }
    done
    return 1
}

gtk_theme()   # get, or set <name>
{
    if [ "$1" = get ]
    then
        busctl --user call org.kde.GtkConfig /GtkConfig org.kde.GtkConfig gtkTheme 2>/dev/null | sed -n 's/^s "\(.*\)"$/\1/p'
    else
        busctl --user call org.kde.GtkConfig /GtkConfig org.kde.GtkConfig setGtkTheme s "$2" >/dev/null 2>&1
    fi
}

chromium_prefs()   # set|undo, label, user data folder. Turns on "Use GTK" and tabs in the title bar
{
    python3 - "$1" "$3" "$STATE" "$2" <<'PY'
import glob, json, os, sys
mode, root, state, label = sys.argv[1:]
os.makedirs(state, exist_ok=True)
saved_path = os.path.join(state, "brave-prefs.json")
saved = json.load(open(saved_path)) if os.path.exists(saved_path) else {}
paths = [p for p in glob.glob(os.path.join(root, "*", "Preferences"))
         if os.path.basename(os.path.dirname(p)) == "Default" or os.path.basename(os.path.dirname(p)).startswith("Profile ")]
if mode == "set" and not paths:
    os.makedirs(os.path.join(root, "Default"), mode=0o700, exist_ok=True)
    paths = [os.path.join(root, "Default", "Preferences")]
for p in paths:
    data = {}
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            data = json.load(f)
    theme = data.setdefault("extensions", {}).setdefault("theme", {})
    browser = data.setdefault("browser", {})
    if mode == "set":
        saved.setdefault(p, [theme.get("system_theme"), browser.get("custom_chrome_frame")])
        theme["system_theme"] = 1
        browser["custom_chrome_frame"] = True
    elif p in saved:
        for obj, key, old in ((theme, "system_theme", saved[p][0]), (browser, "custom_chrome_frame", saved[p][1])):
            if old is None:
                obj.pop(key, None)
            else:
                obj[key] = old
        del saved[p]
    else:
        continue
    tmp = p + ".windows-buttons"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    os.chmod(tmp, 0o600)
    os.replace(tmp, p)
    print(f"{label}: updated {os.path.dirname(p)}")
with open(saved_path, "w") as f:
    json.dump(saved, f)
PY
}

chromium_set()   # label, user data folder
{
    if ! command -v python3 >/dev/null || ! chromium_prefs set "$1" "$2"
    then
        warn "couldn't change the settings of $1. Open its Settings > Appearance, set the theme to \"Use GTK\", and turn off \"Use system title bar and borders\"."
        SKIPPED=1
    fi
}

brave_native_install()   # path to the command
{
    # KDE overrides window buttons only for a theme named exactly "Breeze",
    # so this makes a copy under another name that builds on Breeze.
    local t="$DATA/themes/$THEME" base old v
    mkdir -p "$t/gtk-3.0"
    gtk_css "$t/gtk-3.0" "$(chromium_major "$1")"
    if base=$(breeze_dir)
    then
        printf '@import url("file://%s/gtk-3.0/gtk.css");\n%s\n' "$base" "$GTK_IMPORT" > "$t/gtk-3.0/gtk.css"
        for v in gtk-2.0 gtk-4.0 assets
        do
            [ ! -d "$base/$v" ] || ln -sfn "$base/$v" "$t/$v"
        done
    else
        printf '@import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained.css");\n%s\n' "$GTK_IMPORT" > "$t/gtk-3.0/gtk.css"
        warn "KDE's Breeze theme for GTK isn't installed, so Brave's colors won't match KDE. To fix that, run: sudo pacman -S breeze-gtk    then run this again."
    fi
    old=$(gtk_theme get || true)
    mkdir -p "$STATE"
    if [ -n "$old" ] && [ "$old" != "$THEME" ]
    then
        printf '%s\n' "$old" > "$STATE/gtk-theme"
    fi
    if gtk_theme set "$THEME"
    then
        say "Brave (native): GTK theme set to $THEME"
    else
        warn "couldn't switch the GTK theme. In System Settings, search for GTK and choose $THEME."
    fi
    chromium_set "Brave (native)" "$CONFIG/BraveSoftware/Brave-Browser"
}

brave_native_undo()
{
    local old
    if [ -d "$DATA/themes/$THEME" ]
    then
        old=$(cat "$STATE/gtk-theme" 2>/dev/null || echo Breeze)
        gtk_theme set "$old" || warn "couldn't switch the GTK theme back. In System Settings, search for GTK and choose $old."
        rm -rf "${DATA:?}/themes/$THEME"
        say "GTK theme set back to $old"
    fi
    [ ! -f "$STATE/brave-prefs.json" ] || chromium_prefs undo "Brave (native)" "$CONFIG/BraveSoftware/Brave-Browser"
}

chromium_flatpak_install()   # label, Flatpak id, user data folder
{
    # Each Flatpak has its own private GTK settings folder
    local d="$HOME/.var/app/$2/config/gtk-3.0"
    mkdir -p "$d"
    gtk_css "$d" "$(chromium_major flatpak run "$2")"
    touch "$d/gtk.css"
    if ! grep -qF "$GTK_IMPORT" "$d/gtk.css"
    then
        { printf '%s\n' "$GTK_IMPORT"; cat "$d/gtk.css"; } > "$d/gtk.css.new"
        mv "$d/gtk.css.new" "$d/gtk.css"
    fi
    chromium_set "$1 (Flatpak)" "$HOME/.var/app/$2/config/$3"
}

chromium_flatpak_undo()   # label, Flatpak id, user data folder
{
    local d="$HOME/.var/app/$2/config/gtk-3.0"
    if [ -f "$d/windows-buttons.css" ]
    then
        rm -rf "$d/windows-buttons.css" "$d/windows-buttons"
        sed -i "/^@import 'windows-buttons.css';\$/d" "$d/gtk.css"
        [ -s "$d/gtk.css" ] || rm -f "$d/gtk.css"
    fi
    [ ! -f "$STATE/brave-prefs.json" ] || chromium_prefs undo "$1 (Flatpak)" "$HOME/.var/app/$2/config/$3"
}

# ---------- main ----------

[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not with sudo."

undo=0
case "${1:-}" in
    --undo) undo=1 ;;
    --brave-width)
        [[ "${2:-}" =~ ^[0-9]+$ ]] && [ "$2" -ge 30 ] && [ "$2" -le 100 ] || die "--brave-width needs a number from 30 to 100."
        BRAVE_WIDTH=$2 ;;
    '') ;;
    *) die "unknown option: $1 (use --undo, --brave-width, or nothing)" ;;
esac

any=0
for app in "${MOZ_APPS[@]}"
do
    IFS='|' read -r label procs id rel <<< "$app"
    roots=() native="" flatpak=0
    for r in $rel
    do
        roots+=("$HOME/.var/app/$id/$r")
    done

    if [ "$undo" = 1 ]
    then
        [ "$label" != Firefox ] || roots+=("${MOZ_NATIVE_ROOTS[@]}")
        [ -n "$(moz_profiles "${roots[@]}")" ] || continue
        skip_if_running "$label" -x "${procs// /|}" || moz_undo "$label" "${roots[@]}"
        continue
    fi

    if [ "$label" = Firefox ]
    then
        native=$(native_cmd firefox firefox-esr) || native=""
    fi
    if has_flatpak "$id"
    then
        flatpak=1
    fi
    [ -n "$native" ] || [ "$flatpak" = 1 ] || continue
    any=1
    ! skip_if_running "$label" -x "${procs// /|}" || continue
    [ -z "$native" ] || moz_install "$label (native)" "$native" "${MOZ_NATIVE_ROOTS[@]}"
    [ "$flatpak" = 0 ] || moz_install "$label (Flatpak)" "flatpak run --die-with-parent $id" "${roots[@]}"
done

for app in "${CHROMIUM_APPS[@]}"
do
    IFS='|' read -r label pattern id dir <<< "$app"
    native="" flatpak=0

    if [ "$undo" = 1 ]
    then
        ! skip_if_running "$label" -f "$pattern" || continue
        [ "$label" != Brave ] || brave_native_undo
        chromium_flatpak_undo "$label" "$id" "$dir"
        continue
    fi

    if [ "$label" = Brave ]
    then
        native=$(native_cmd brave-browser brave-browser-stable brave) || native=""
    fi
    if has_flatpak "$id"
    then
        flatpak=1
    fi
    [ -n "$native" ] || [ "$flatpak" = 1 ] || continue
    any=1
    ! skip_if_running "$label" -f "$pattern" || continue
    [ -z "$native" ] || brave_native_install "$native"
    [ "$flatpak" = 0 ] || chromium_flatpak_install "$label" "$id" "$dir"
done

if [ "$undo" = 1 ]
then
    [ "$SKIPPED" = 1 ] || rm -rf "$STATE"
elif [ "$any" = 0 ]
then
    say "None of the supported apps are installed, so there was nothing to style."
    exit 0
fi

[ "$SKIPPED" = 0 ] || exit 1
say "Done. Open the apps to see the change."
