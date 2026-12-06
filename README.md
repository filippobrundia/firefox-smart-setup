# ⚡ Firefox Smart Setup (Linux & Windows)

Kit portabile cross-platform basato su **WinOpt Firefox Smart Tuned (v4.7)** + ottimizzazioni extra per **RAM (8 GB), SSD e accelerazione video hardware VA-API su Linux**.

## Contenuto
- `index.html` — Mini Web App per GitHub Pages che rileva automaticamente **Linux** o **Windows** e fornisce il comando a 1 riga + download diretto.
- `setup-linux.sh` — Script auto-contenuto per Linux (`/etc/firefox/policies/policies.json`, `chrome/userChrome.css`, Smart Toolbar, backup automatico, opzione `--revert`).
- `setup-windows.ps1` — Script auto-contenuto per Windows (`Program Files\Mozilla Firefox\distribution\policies.json`, `chrome\userChrome.css`, Smart Toolbar, backup automatico, opzione `-Revert`).

## Come attivare il pulsante nel tuo Account Mozilla (60 secondi)

1. **Crea un repository pubblico su GitHub** chiamato `firefox-smart-setup` e carica questi 4 file (`index.html`, `setup-linux.sh`, `setup-windows.ps1`, `README.md`).
2. Nel repository vai in **Settings → Pages → Source: Deploy from a branch → `main` / `/ (root)` → Save**.
3. Dopo ~30 secondi ottieni il tuo link (es. `https://<tuo-username>.github.io/firefox-smart-setup/`):
   - Aprilo in Firefox.
   - Trascinalo nella **Barra dei Segnalibri** rinominandolo **`⚡ Setup Firefox`**.
   - Clicca sull’Account Mozilla → **Sincronizza adesso**.

Da quel momento, su qualsiasi futuro PC Windows o Linux: **login su Firefox → click su `⚡ Setup Firefox` → copia e lancia 1 comando → fatto!**
