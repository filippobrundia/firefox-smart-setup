#Requires -Version 5.1
<#
  Firefox Smart Tuned - Windows Installer (WinOpt v4.7 + Extra RAM/Network)
  Utilizzo:
    irm <URL>/setup-windows.ps1 | iex
    .\setup-windows.ps1           (applica con backup automatico)
    .\setup-windows.ps1 -Revert   (ripristina ultimo backup)
#>
param(
    [switch]$Revert
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Auto-elevazione UAC se necessario
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if ($PSCommandPath) {
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
        if ($Revert) { $argList += '-Revert' }
        Start-Process powershell.exe -Verb RunAs -ArgumentList $argList
        exit 0
    } else {
        Write-Warning "Esegui PowerShell come Amministratore per installare policies.json in Program Files."
        exit 1
    }
}

$StateDir = Join-Path $env:LOCALAPPDATA 'FirefoxSmartTuned'
$LastBackupFile = Join-Path $StateDir 'last_backup.txt'
$LastProfileFile = Join-Path $StateDir 'last_profile.txt'

function Get-FirefoxInstallDir {
    foreach ($d in @("$env:ProgramFiles\Mozilla Firefox", "${env:ProgramFiles(x86)}\Mozilla Firefox")) {
        if ($d -and (Test-Path -LiteralPath (Join-Path $d 'firefox.exe'))) { return $d }
    }
    return $null
}

function Get-FirefoxProfileDir {
    $root = Join-Path $env:APPDATA 'Mozilla\Firefox'
    $installs = Join-Path $root 'installs.ini'
    if (Test-Path -LiteralPath $installs) {
        foreach ($line in Get-Content -LiteralPath $installs) {
            if ($line -match '^Default=(.+)$') {
                $full = Join-Path $root $Matches[1].Trim()
                if (Test-Path -LiteralPath $full) { return $full }
            }
        }
    }
    $profilesDir = Join-Path $root 'Profiles'
    if (Test-Path -LiteralPath $profilesDir) {
        $dr = Get-ChildItem -LiteralPath $profilesDir -Directory -Filter '*.default-release' | Select-Object -First 1
        if ($dr) { return $dr.FullName }
    }
    return $null
}

function Stop-FirefoxClean {
    Write-Host "==> Chiusura pulita di Firefox..."
    Get-Process -Name 'firefox' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 900
}

$ffDir = Get-FirefoxInstallDir
if (-not $ffDir) { throw "Firefox non trovato in Program Files." }

if ($Revert) {
    if (-not (Test-Path -LiteralPath $LastBackupFile)) { throw "Nessun backup trovato in $StateDir." }
    $backupDir = (Get-Content -LiteralPath $LastBackupFile -Raw).Trim()
    $profDir = (Get-Content -LiteralPath $LastProfileFile -Raw).Trim()
    Stop-FirefoxClean
    $policyDst = Join-Path $ffDir 'distribution\policies.json'
    if (Test-Path -LiteralPath (Join-Path $backupDir 'policies.json')) {
        Copy-Item -LiteralPath (Join-Path $backupDir 'policies.json') -Destination $policyDst -Force
    } else {
        Remove-Item -LiteralPath $policyDst -Force -ErrorAction SilentlyContinue
    }
    foreach ($pair in @(
        @{ Src = 'prefs.js'; Dst = (Join-Path $profDir 'prefs.js') },
        @{ Src = 'user.js'; Dst = (Join-Path $profDir 'user.js') },
        @{ Src = 'userChrome.css'; Dst = (Join-Path $profDir 'chrome\userChrome.css') }
    )) {
        $old = Join-Path $backupDir $pair.Src
        if (Test-Path -LiteralPath $old) {
            New-Item -ItemType Directory -Path (Split-Path $pair.Dst -Parent) -Force | Out-Null
            Copy-Item -LiteralPath $old -Destination $pair.Dst -Force
        } else {
            Remove-Item -LiteralPath $pair.Dst -Force -ErrorAction SilentlyContinue
        }
    }
    Write-Host "Ripristino completato da: $backupDir" -ForegroundColor Green
    exit 0
}

$profDir = Get-FirefoxProfileDir
if (-not $profDir) { throw "Nessun profilo Firefox rilevato. Avvia Firefox almeno una volta e riprova." }
Write-Host "==> Profilo rilevato: $profDir"

Stop-FirefoxClean

$backupDir = Join-Path $StateDir ("backups\" + (Get-Date -Format 'yyyyMMdd_HHmmss'))
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$policyDst = Join-Path $ffDir 'distribution\policies.json'
if (Test-Path -LiteralPath $policyDst) { Copy-Item -LiteralPath $policyDst -Destination (Join-Path $backupDir 'policies.json') -Force }
if (Test-Path -LiteralPath (Join-Path $profDir 'prefs.js')) { Copy-Item -LiteralPath (Join-Path $profDir 'prefs.js') -Destination (Join-Path $backupDir 'prefs.js') -Force }
if (Test-Path -LiteralPath (Join-Path $profDir 'user.js')) { Copy-Item -LiteralPath (Join-Path $profDir 'user.js') -Destination (Join-Path $backupDir 'user.js') -Force }
if (Test-Path -LiteralPath (Join-Path $profDir 'chrome\userChrome.css')) { Copy-Item -LiteralPath (Join-Path $profDir 'chrome\userChrome.css') -Destination (Join-Path $backupDir 'userChrome.css') -Force }
Set-Content -LiteralPath $LastBackupFile -Value $backupDir -Encoding UTF8
Set-Content -LiteralPath $LastProfileFile -Value $profDir -Encoding UTF8

$PolicyJson = @'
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
'@

Write-Host "==> Installazione policies.json..."
New-Item -ItemType Directory -Path (Split-Path $policyDst -Parent) -Force | Out-Null
Set-Content -LiteralPath $policyDst -Value $PolicyJson -Encoding UTF8
$null = Get-Content -LiteralPath $policyDst -Raw | ConvertFrom-Json

Write-Host "==> Applicazione chrome\userChrome.css..."
$cssBegin = '/* ==== FIREFOX SMART TUNED BEGIN ==== */'
$cssEnd   = '/* ==== FIREFOX SMART TUNED END ==== */'
$cssBlock = @"
$cssBegin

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

$cssEnd
"@

$cssTarget = Join-Path $profDir 'chrome\userChrome.css'
New-Item -ItemType Directory -Path (Split-Path $cssTarget -Parent) -Force | Out-Null
$existingCss = if (Test-Path -LiteralPath $cssTarget) { Get-Content -LiteralPath $cssTarget -Raw } else { '' }
$patCss = "(?ms)^\s*$([regex]::Escape($cssBegin)).*?$([regex]::Escape($cssEnd))\s*(\r?\n)?"
$existingCss = [regex]::Replace($existingCss, $patCss, '').TrimEnd()
$finalCss = if ($existingCss) { "$existingCss`r`n`r`n$cssBlock`r`n" } else { "$cssBlock`r`n" }
Set-Content -LiteralPath $cssTarget -Value $finalCss -Encoding UTF8

Write-Host "==> Aggiornamento Smart Toolbar in prefs.js..."
$prefsPath = Join-Path $profDir 'prefs.js'
if (Test-Path -LiteralPath $prefsPath) {
    $lines = @(Get-Content -LiteralPath $prefsPath)
    $prefName = 'browser.uiCustomization.state'
    $pattern = '^user_pref\("' + [regex]::Escape($prefName) + '",\s*"(.*)"\);$'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match $pattern) {
            $state = ([regex]::Unescape($Matches[1])) | ConvertFrom-Json
            if ($state.placements) {
                $nav = @($state.placements.'nav-bar')
                $wanted = @('back-button', 'forward-button', 'stop-reload-button', 'home-button', 'urlbar-container', 'screenshot-button', 'downloads-button', 'sidebar-button', 'unified-extensions-button')
                $keep = @($nav | Where-Object { $_ -match 'browser-action$' -or $_ -match 'action-button--' })
                $newNav = @()
                foreach ($id in ($wanted + $keep)) { if ($id -and $newNav -notcontains $id) { $newNav += $id } }
                $state.placements.'nav-bar' = $newNav
                $json = ($state | ConvertTo-Json -Depth 12 -Compress).Replace('\', '\\').Replace('"', '\"')
                $lines[$i] = 'user_pref("' + $prefName + '", "' + $json + '");'
                Set-Content -LiteralPath $prefsPath -Value $lines -Encoding UTF8
            }
            break
        }
    }
}

Write-Host "`nFirefox Smart Tuned applicato con successo!" -ForegroundColor Green
Write-Host "Riapri Firefox e verifica in about:policies."
