---
name: kindle-koreader-setup
description: >-
  Reproducibly install, configure, and verify this repository's KOReader plugin stack
  (bookshelf, gota, zlibrary, TelegramDownloader, menu_customizer, syncall) and settings
  on a jailbroken Kindle over USB Mass Storage or Jobman Wi-Fi SSH, prompting for any
  missing credentials and validating configs before/after deployment.
---

# Kindle KOReader Setup Skill

Use this skill whenever the user asks to set up, reproduce, update, or troubleshoot a jailbroken Kindle using the `kindle-koreader-env` repository.

## 1. Pre-Flight Checks

Before writing files or deploying:

1. **Inspect existing local configs** (do not overwrite existing non-example files unless asked):
   - `config/koreader/settings/gota.lua`
   - `config/koreader/settings/telegramdownloader.lua`
   - `config/koreader/settings/opds.lua`
   - `config/zlibrary/zlibrary_credentials.lua`
   - `config/koreader/news/feed_config.lua`
2. **Detect how the Kindle is connected**:
   - **USB Mass Storage** (older Kindles, e.g., Paperwhite 4 / 10th Gen): check `/Volumes/Kindle/koreader`.
   - **MTP + Jobman Wi-Fi SSH** (modern Kindles, e.g., Paperwhite 12th Gen): MTP cannot mount as a macOS filesystem. Ask the user to enable **SSH over Wi-Fi** in **Jobman** and confirm the IP (e.g., `192.168.1.112`) and SSH password (default `kindle`).
3. **Verify KOReader is installed** on the Kindle (`/Volumes/Kindle/koreader` or `/mnt/us/koreader`). If not, instruct the user to run `;kpm update` and `;kpm install jobman` / `;kpm install koreader` in the Kindle Home search bar (or run `/var/local/kmc/kindlehf/bin/kpm -y install koreader` over SSH).

## 2. Prompt for Missing Credentials

Never invent or commit secrets. For any missing secret config file (where only `*.example` exists), prompt the user clearly for what is needed and offer a **local-only edit option** if they prefer not to paste a password in chat:

1. **Raindrop (`gota.lua`)**:
   - Ask for a **Raindrop Test Token** (from `https://app.raindrop.io/settings/integrations` → Create new app → Create test token).
   - Validate with: `curl -sS -H "Authorization: Bearer <TOKEN>" https://api.raindrop.io/rest/v1/user`
2. **Telegram (`telegramdownloader.lua`)**:
   - Ask for **Bot Token** (`@BotFather` → `/newbot`) and **numeric `user_id`** (`@userinfobot`).
   - Remind the user to tap **Start** (`/start`) in their bot chat once.
   - Validate with: `curl -sS "https://api.telegram.org/bot<TOKEN>/getMe"`
3. **OPDS (`opds.lua`)** *(optional)*:
   - Ask for OPDS catalog URL(s), username, password, and preferred `sync_dir` (`/mnt/us/articles` or `/mnt/us/Books`).
   - Validate with: `curl -sI -u "<USER>:<PASS>" "<OPDS_URL>"`
4. **Z-Library (`zlibrary_credentials.lua`)** *(optional)*:
   - Offer to create `config/zlibrary/zlibrary_credentials.lua` from `zlibrary_credentials.lua.example` so the user can fill in `email`/`password` or `userId`/`userKey` (`remix_userid`/`remix_userkey` cookies) locally in their editor before deployment.
5. **News Downloader (`feed_config.lua`)** *(optional)*:
   - Ask if they have RSS/Atom feed URLs to include.

## 3. Deploy Using `scripts/install.sh`

1. Ensure `scripts/install.sh` is executable (`chmod +x scripts/install.sh`).
2. **USB mode**:
   ```bash
   ./scripts/install.sh usb
   ```
   Afterwards, run `dot_clean /Volumes/Kindle/koreader`, `sync`, and `diskutil eject /Volumes/Kindle` before telling the user to unplug.
3. **SSH mode** (macOS non-interactive password auth):
   - Create a temporary `askpass` script (with `chmod +x`), run with `DISPLAY=1 SSH_ASKPASS=... SSH_ASKPASS_REQUIRE=force`, and **delete the temporary `askpass` script immediately afterward**.
   - Alternatively run `./scripts/install.sh ssh <KINDLE_IP>`.

## 4. Post-Deploy Verification

1. Verify all Lua configs parse cleanly using KOReader's own `luajit` (when on SSH) or Python balanced-syntax check (when on USB):
   - `plugins/syncall.koplugin/main.lua`
   - `settings/gota.lua`, `settings/telegramdownloader.lua`, `settings/opds.lua`
   - `plugins/zlibrary.koplugin/zlibrary_credentials.lua`
2. Remind the user of the two device-specific KOReader settings if setting up a fresh **Paperwhite 12th Gen (`5.20.x`)**:
   - **Virtual keyboard**: `Top Menu → ⚙️ (Settings) → Keyboard → Show virtual keyboard` (needed because `kindle-input-pt` advertises a hardware `KEYBOARD` capability).
   - **Clean Bookshelf**: Long-press `/mnt/us/Books` in File Browser → **Set as home folder** so `JAILBROKEN.txt`, `dictionaries`, and `README.md` stay hidden.
   - **OPDS Auto-Sync**: Long-press the target OPDS catalog (e.g. `Raindrop - Articles`) in **OPDS Catalog** → **Sync** once so `syncall.koplugin` / `OPDSBrowser:checkSyncDownload()` knows which catalog to sync.
3. Confirm `git status` in `kindle-koreader-env` shows **zero** untracked or staged secret `.lua` files before any commit or push.
