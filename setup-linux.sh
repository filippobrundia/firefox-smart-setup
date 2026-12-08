#!/usr/bin/env bash
# Firefox Smart Tuned - Linux Installer (WinOpt v4.7 + Linux VA-API / RAM)
# Utilizzo:
#   curl -fsSL <URL>/setup-linux.sh | bash
#   ./setup-linux.sh           (applica con backup automatico)
#   ./setup-linux.sh --revert  (ripristina ultimo backup)
set -euo pipefail

MODE="apply"
if [[ "${1:-}" == "--revert" ]]; then
  MODE="revert"
fi

STATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/firefox-smart-tuned"
LAST_BACKUP_FILE="$STATE_DIR/last_backup.txt"
LAST_PROFILE_FILE="$STATE_DIR/last_profile.txt"

detect_firefox_profile() {
  local ff_dir="$HOME/.mozilla/firefox"
  if [[ ! -d "$ff_dir" ]]; then
    return 1
  fi
  if [[ -f "$ff_dir/installs.ini" ]]; then
    local rel
    rel=$(grep -m1 '^Default=' "$ff_dir/installs.ini" | cut -d= -f2- | tr -d '\r')
    if [[ -n "$rel" && -d "$ff_dir/$rel" ]]; then
      echo "$ff_dir/$rel"
      return 0
    fi
  fi
  local dr
  dr=$(find "$ff_dir" -maxdepth 1 -mindepth 1 -type d -name '*.default-release' | head -n 1)
  if [[ -n "$dr" ]]; then
    echo "$dr"
    return 0
  fi
  local newest
  newest=$(find "$ff_dir" -maxdepth 2 -name 'prefs.js' -printf '%T@ %h\n' 2>/dev/null | sort -rn | head -n 1 | cut -d' ' -f2-)
  if [[ -n "$newest" ]]; then
    echo "$newest"
    return 0
  fi
  return 1
}

close_firefox() {
  echo "==> Chiusura pulita di Firefox..."
  pkill -TERM -x firefox 2>/dev/null || true
  pkill -TERM -x firefox-bin 2>/dev/null || true
  for _ in $(seq 1 15); do
    pgrep -x firefox >/dev/null || pgrep -x firefox-bin >/dev/null || break
    sleep 0.5
  done
}

run_root() {
  if [[ "$EUID" -eq 0 ]]; then
    "$@"
  elif [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] && command -v pkexec >/dev/null 2>&1; then
    pkexec "$@"
  else
    sudo "$@"
  fi
}

if [[ "$MODE" == "revert" ]]; then
  if [[ ! -f "$LAST_BACKUP_FILE" ]]; then
    echo "ERRORE: Nessun backup trovato in $STATE_DIR." >&2
    exit 1
  fi
  BACKUP_DIR=$(cat "$LAST_BACKUP_FILE")
  PROF=$(cat "$LAST_PROFILE_FILE")
  close_firefox
  if [[ -f "$BACKUP_DIR/policies.json" ]]; then
    run_root install -D -m 644 "$BACKUP_DIR/policies.json" /etc/firefox/policies/policies.json
  else
    run_root rm -f /etc/firefox/policies/policies.json
  fi
  for f in prefs.js user.js; do
    if [[ -f "$BACKUP_DIR/$f" ]]; then
      cp -a "$BACKUP_DIR/$f" "$PROF/$f"
    else
      rm -f "$PROF/$f"
    fi
  done
  if [[ -f "$BACKUP_DIR/userChrome.css" ]]; then
    mkdir -p "$PROF/chrome"
    cp -a "$BACKUP_DIR/userChrome.css" "$PROF/chrome/userChrome.css"
  else
    rm -f "$PROF/chrome/userChrome.css"
  fi
  echo "Ripristino completato da: $BACKUP_DIR"
  exit 0
fi

PROF=$(detect_firefox_profile || true)
if [[ -z "$PROF" ]]; then
  echo "ERRORE: Nessun profilo Firefox trovato. Avvia Firefox almeno una volta e riprova." >&2
  exit 1
fi
echo "==> Profilo rilevato: $PROF"

close_firefox

BACKUP_DIR="$STATE_DIR/backups/$(date +%Y%m%d_%H%M%S)"
mkdir -p "$BACKUP_DIR"
echo "==> Backup in $BACKUP_DIR"
[[ -f /etc/firefox/policies/policies.json ]] && cp -a /etc/firefox/policies/policies.json "$BACKUP_DIR/policies.json"
[[ -f "$PROF/prefs.js" ]] && cp -a "$PROF/prefs.js" "$BACKUP_DIR/prefs.js"
[[ -f "$PROF/user.js" ]] && cp -a "$PROF/user.js" "$BACKUP_DIR/user.js"
[[ -f "$PROF/chrome/userChrome.css" ]] && cp -a "$PROF/chrome/userChrome.css" "$BACKUP_DIR/userChrome.css"
printf '%s\n' "$BACKUP_DIR" > "$LAST_BACKUP_FILE"
printf '%s\n' "$PROF" > "$LAST_PROFILE_FILE"

TMP_POLICY=$(mktemp)
trap 'rm -f "$TMP_POLICY"' EXIT

cat <<'EOF' > "$TMP_POLICY"
{
  "policies": {
    "DisableTelemetry": true,
    "DisableFirefoxStudies": true,
    "DisableDefaultBrowserAgent": true,
    "BackgroundAppUpdate": false,
    "UserMessaging": {
      "ExtensionRecommendations": false,
      "FeatureRecommendations": false,
      "UrlbarInterventions": false,
      "SkipOnboarding": true,
      "MoreFromMozilla": false,
      "FirefoxLabs": false,
      "Locked": false
    },
    "FirefoxHome": {
      "Search": true,
      "TopSites": false,
      "SponsoredTopSites": false,
      "Highlights": false,
      "Pocket": false,
      "Stories": false,
      "SponsoredPocket": false,
      "SponsoredStories": false,
      "Snippets": false,
      "Weather": false,
      "Locked": false
    },
    "FirefoxSuggest": {
      "WebSuggestions": true,
      "SponsoredSuggestions": false,
      "ImproveSuggest": false,
      "OnlineEnabled": true,
      "Locked": false
    },
    "EnableTrackingProtection": {
      "Value": true,
      "Cryptomining": true,
      "Fingerprinting": true,
      "EmailTracking": true,
      "SuspectedFingerprinting": true,
      "BaselineExceptions": true,
      "ConvenienceExceptions": true,
      "Locked": false
    },
    "HttpsOnlyMode": "allowed",
    "GenerativeAI": {
      "Enabled": true,
      "Chatbot": true,
      "LinkPreviews": true,
      "TabGroups": true,
      "SmartWindow": true,
      "Locked": false
    },
    "AIControls": {
      "Default": { "Value": "available", "Locked": false },
      "Translations": { "Value": "available", "Locked": false },
      "PDFAltText": { "Value": "available", "Locked": false },
      "SidebarChatbot": { "Value": "available", "Locked": false },
      "SmartTabGroups": { "Value": "available", "Locked": false },
      "LinkPreviewKeyPoints": { "Value": "available", "Locked": false },
      "SmartWindow": { "Value": "available", "Locked": false }
    },
    "Extensions": {
      "Install": [
        "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi",
        "https://addons.mozilla.org/firefox/downloads/latest/sponsorblock/latest.xpi",
        "https://addons.mozilla.org/firefox/downloads/latest/video-downloadhelper/latest.xpi",
        "https://addons.mozilla.org/firefox/downloads/latest/auto-tab-discard/latest.xpi"
      ]
    },
    "RequestedLocales": ["it"],
    "DontCheckDefaultBrowser": true,
    "Preferences": {
      "intl.locale.requested": { "Value": "it", "Status": "user", "Type": "string" },
      "browser.tabs.unloadOnLowMemory": { "Value": true, "Status": "user", "Type": "boolean" },
      "privacy.globalprivacycontrol.enabled": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.widgets.system.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.topSitesRows": { "Value": 1, "Status": "user", "Type": "number" },
      "browser.download.autohideButton": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.toolbars.bookmarks.visibility": { "Value": "newtab", "Status": "user", "Type": "string" },
      "browser.compactmode.show": { "Value": true, "Status": "user", "Type": "boolean" },
      "toolkit.legacyUserProfileCustomizations.stylesheets": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.startup.homepage_override.mstone": { "Value": "ignore", "Status": "user", "Type": "string" },
      "browser.topsites.contile.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.feeds.telemetry": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.telemetry": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.nova.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.widgets.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.showSearch": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.feeds.topsites": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.feeds.section.topstories": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.feeds.section.highlights": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.showSponsored": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.showSponsoredTopSites": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.showWeather": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.startup.homepage": { "Value": "about:home", "Status": "user", "Type": "string" },
      "browser.startup.page": { "Value": 3, "Status": "user", "Type": "number" },
      "sidebar.revamp": { "Value": true, "Status": "user", "Type": "boolean" },
      "sidebar.verticalTabs": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.ml.chat.enabled": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.ml.chat.page": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.ml.chat.sidebar": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.ml.chat.menu": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.ml.chat.shortcuts": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.ml.chat.shortcuts.custom": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.ml.chat.provider": { "Value": "https://gemini.google.com", "Status": "user", "Type": "string" },
      "sidebar.position_start": { "Value": false, "Status": "user", "Type": "boolean" },
      "sidebar.visibility": { "Value": "always-show", "Status": "user", "Type": "string" },
      "pdfjs.enableScripting": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.tabs.min_inactive_duration_before_unload": { "Value": 300000, "Status": "user", "Type": "number" },
      "browser.sessionstore.max_tabs_undo": { "Value": 3, "Status": "user", "Type": "number" },
      "toolkit.cosmeticAnimations.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.sessionstore.interval": { "Value": 120000, "Status": "user", "Type": "number" },
      "network.dns.disablePrefetch": { "Value": true, "Status": "user", "Type": "boolean" },
      "network.predictor.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "network.prefetch-next": { "Value": false, "Status": "user", "Type": "boolean" },
      "network.http.speculative-parallel-limit": { "Value": 0, "Status": "user", "Type": "number" },
      "browser.newtabpage.activity-stream.weather.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.discoverystream.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.discoverystream.spocs.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.discoverystream.personalization.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.discoverystream.spocPlacement.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "browser.newtabpage.activity-stream.default.sites": { "Value": "", "Status": "user", "Type": "string" },
      "browser.newtabpage.activity-stream.feeds.systemtick": { "Value": false, "Status": "user", "Type": "boolean" },
      "media.ffmpeg.vaapi.enabled": { "Value": true, "Status": "user", "Type": "boolean" },
      "media.hardware-video-decoding.force-enabled": { "Value": true, "Status": "user", "Type": "boolean" },
      "media.rdd-ffmpeg.enabled": { "Value": true, "Status": "user", "Type": "boolean" },
      "media.av1.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "gfx.webrender.all": { "Value": true, "Status": "user", "Type": "boolean" },
      "browser.sessionhistory.max_total_viewers": { "Value": 2, "Status": "user", "Type": "number" },
      "browser.cache.memory.capacity": { "Value": 262144, "Status": "user", "Type": "number" },
      "browser.cache.memory.max_entry_size": { "Value": 16384, "Status": "user", "Type": "number" },
      "browser.send_pings": { "Value": false, "Status": "user", "Type": "boolean" },
      "dom.battery.enabled": { "Value": false, "Status": "user", "Type": "boolean" },
      "network.http.http3.enable": { "Value": true, "Status": "user", "Type": "boolean" }
    },
    "PDFjs": {
      "Enabled": true,
      "EnablePermissions": true
    }
  }
}
EOF

echo "==> Installazione /etc/firefox/policies/policies.json (richiede password amministratore)..."
run_root install -D -m 644 "$TMP_POLICY" /etc/firefox/policies/policies.json

echo "==> Applicazione chrome/userChrome.css..."
mkdir -p "$PROF/chrome"
python3 - "$PROF/chrome/userChrome.css" <<'PY'
import sys, re, pathlib
target = pathlib.Path(sys.argv[1])
block = """/* ==== FIREFOX SMART TUNED BEGIN ==== */

/* Compattezza leggera, senza nascondere controlli o schede. */
#nav-bar {
  min-height: 34px !important;
}
#nav-bar .toolbarbutton-1 {
  padding-inline: 1px !important;
}
#urlbar-container {
  padding-block: 1px !important;
}

/* Il pulsante Download resta visibile quando è presente nella toolbar. */
#downloads-button {
  visibility: visible !important;
}

/* ==== FIREFOX SMART TUNED END ==== */"""
begin = "/* ==== FIREFOX SMART TUNED BEGIN ==== */"
end = "/* ==== FIREFOX SMART TUNED END ==== */"
existing = target.read_text(encoding="utf-8") if target.exists() else ""
pattern = re.compile(r"(?ms)^\s*" + re.escape(begin) + r".*?" + re.escape(end) + r"\s*(\r?\n)?")
existing = pattern.sub("", existing).rstrip()
target.write_text((existing + "\n\n" if existing else "") + block + "\n", encoding="utf-8")
PY

echo "==> Aggiornamento Smart Toolbar in prefs.js..."
python3 - "$PROF/prefs.js" <<'PY'
import sys, re, json, pathlib
prefs_path = pathlib.Path(sys.argv[1])
if not prefs_path.exists():
    sys.exit(0)
lines = prefs_path.read_text(encoding="utf-8").splitlines()
pref_name = "browser.uiCustomization.state"
pat = re.compile(r'^user_pref\("' + re.escape(pref_name) + r'",\s*"(.*)"\);$')
wanted = [
    "back-button", "forward-button", "stop-reload-button", "home-button",
    "urlbar-container", "screenshot-button", "downloads-button",
    "sidebar-button", "unified-extensions-button"
]
for i, line in enumerate(lines):
    m = pat.match(line)
    if m:
        raw_val = bytes(m.group(1), "utf-8").decode("unicode_escape")
        state = json.loads(raw_val)
        nav = state.get("placements", {}).get("nav-bar", [])
        keep = [x for x in nav if x.endswith("browser-action") or "action-button--" in x]
        new_nav = []
        for x in wanted + keep:
            if x and x not in new_nav:
                new_nav.append(x)
        state.setdefault("placements", {})["nav-bar"] = new_nav
        encoded = json.dumps(state, separators=(",", ":")).replace("\\", "\\\\").replace('"', '\\"')
        lines[i] = f'user_pref("{pref_name}", "{encoded}");'
        prefs_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        break
PY

echo ""
echo "✓ Firefox Smart Tuned applicato con successo!"
echo "  Riapri Firefox e verifica in about:policies e about:support."
