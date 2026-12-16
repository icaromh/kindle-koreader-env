---
name: kindle-koreader-setup
description: >-
  Reproducibly install, configure, and verify this repository's KOReader plugin stack
  (bookshelf, gota, TelegramDownloader, menu_customizer, syncall, plus built-in opds/newsdownloader)
  and companion services (Telegram bot, Raindrop.io, raindrop-opds-worker on Cloudflare Workers,
  or custom OPDS 1.2 servers) on a jailbroken Kindle over USB Mass Storage or Jobman Wi-Fi SSH,
  guiding the user through credential creation and validating configs end-to-end.
---

# Kindle KOReader Setup Skill

Use this skill whenever the user asks to set up, reproduce, update, or troubleshoot a jailbroken Kindle using the `kindle-koreader-env` repository. Walk the user through all prerequisites end-to-end so nothing is left half-configured.

## 1. Pre-Flight Checks

Before writing files or deploying:

1. **Inspect existing local configs** (do not overwrite existing non-example files unless asked):
   - `config/koreader/settings/gota.lua`
   - `config/koreader/settings/telegramdownloader.lua`
   - `config/koreader/settings/opds.lua`
   - `config/koreader/news/feed_config.lua`
2. **Detect how the Kindle is connected**:
   - **USB Mass Storage** (older Kindles, e.g., Paperwhite 4 / 10th Gen): check `/Volumes/Kindle/koreader`.
   - **MTP + Jobman Wi-Fi SSH** (modern Kindles, e.g., Paperwhite 12th Gen): MTP cannot mount as a macOS filesystem. Ask the user to enable **SSH over Wi-Fi** in **Jobman** and confirm the IP (e.g., `192.168.1.112`) and SSH password (default `kindle`).
3. **Verify KOReader is installed** on the Kindle (`/Volumes/Kindle/koreader` or `/mnt/us/koreader`). If not, instruct the user to run `;kpm update`, `;kpm install jobman`, and `;kpm install koreader` in the Kindle Home search bar (or run `/var/local/kmc/kindlehf/bin/kpm -y install koreader` over SSH).

## 2. Provision External Services & Write Local Configs

Never invent or commit secrets. Copy only the `.example` files the user wants to use into their gitignored `.lua` counterparts, guide the user through creating any missing tokens/services, and offer a **local-only edit option** if they prefer not to paste a secret in chat.

### A. Telegram Downloader Bot (`config/koreader/settings/telegramdownloader.lua`)

Walk the user step-by-step if they do not already have a bot:
1. Open Telegram, message **`@BotFather`**, send `/newbot`, choose a display name, and choose a username ending in `bot` (e.g. `my_kindle_sync_bot`). Copy the **HTTP API token** (`123456:ABC...`).
2. Open **`@userinfobot`** in Telegram (or send `/start` to the new bot and inspect `https://api.telegram.org/bot<TOKEN>/getUpdates` for `message.from.id`) to get the user's numeric Telegram `user_id`.
3. **Critical:** Open the new bot's chat in Telegram and tap **Start** (`/start`), otherwise Telegram will not deliver messages/files to the bot.
4. Validate the bot token before writing the config:
   ```bash
   curl -fsS "https://api.telegram.org/bot<TOKEN>/getMe"
   ```
5. Write `config/koreader/settings/telegramdownloader.lua` (from `telegramdownloader.lua.example`):
   ```lua
   return {
       ["directory"] = "/mnt/us/Books",
       ["offset"] = 0,
       ["token"] = "<BOT_TOKEN>",
       ["user_id"] = "<NUMERIC_USER_ID>",
   }
   ```
   *(Keep `user_id` as a quoted string matching the example template.)*

### B. Raindrop.io Bookmarks & Highlights (`config/koreader/settings/gota.lua`) *(optional)*

1. Guide the user to `https://app.raindrop.io/settings/integrations` → **Create new app** → **Create test token** (this same Raindrop Test Token can also be reused by `raindrop-opds-worker` below).
2. Validate the token:
   ```bash
   curl -fsS -H "Authorization: Bearer <TOKEN>" https://api.raindrop.io/rest/v1/user
   ```
3. Write `config/koreader/settings/gota.lua` from `gota.lua.example`.

### C. OPDS Catalogs & Article Sync (`config/koreader/settings/opds.lua`) *(optional)*

Ask whether the user wants **Raindrop OPDS sync** (via the companion worker repo), **another OPDS 1.2 server**, or **public catalogs only**:

1. **Option 1 — Deploy `raindrop-opds-worker` (Recommended for Raindrop article reading):**
   - Explain that `gota.koplugin` syncs bookmarks/highlights, while **`https://github.com/icaromh/raindrop-opds-worker`** turns any free Raindrop.io account into a public OPDS 1.2 catalog with Readability extraction into EPUB 3 / HTML.
   - To deploy it on **Cloudflare Workers** (or another compatible host), walk through or automate in a separate clone of `icaromh/raindrop-opds-worker`:
     1. Clone `https://github.com/icaromh/raindrop-opds-worker` and run `npm install`.
     2. Ensure Cloudflare auth (`npx cf login` or Wrangler/API auth) and create the KV namespace:
        ```bash
        npx cf kv namespaces create raindrop-opds-cache
        ```
     3. Update `cloudflare.config.ts` with the returned `ARTICLE_CACHE` KV namespace ID, your `accountId`, and either a custom `domains` entry or remove `domains` to use the public `*.workers.dev` URL.
     4. Create `.dev.vars` from `.dev.vars.example` with:
        - `RAINDROP_TOKEN` (the Raindrop Test Token)
        - `OPDS_AUTH_USER` and `OPDS_AUTH_PASS` (HTTP Basic Auth credentials you choose for KOReader)
     5. Build, deploy, and upload secrets:
        ```bash
        npm run build && npx cf deploy --secrets-file .dev.vars
        ```
     6. Take the deployed worker base URL (e.g. `https://raindrop-opds.<subdomain>.workers.dev`) and put `<BASE_URL>/opds` and `<BASE_URL>/opds/articles` (with `["sync"] = true`, `username`, and `password`) into `config/koreader/settings/opds.lua`.

2. **Option 2 — Use Any Other OPDS 1.2 Server:**
   - Any OPDS 1.2 server works (e.g. **Calibre Content Server**, **Calibre-Web**, **Kavita**, **Komga**, **FreshRSS**, or public unauthenticated catalogs like **Standard Ebooks** and **Project Gutenberg**).
   - Ask for each catalog's `title`, `url`, optional `username`/`password` (omit both keys for public/unauthenticated feeds), and whether `["sync"] = true` should be enabled on that feed.
   - Set `["settings"]["sync_dir"]` (e.g. `"/mnt/us/articles"` or `"/mnt/us/Books"`), which controls where `syncall.koplugin` / `OPDSBrowser:checkSyncDownload()` saves downloaded items.

3. **Validate each configured OPDS URL:**
   - Authenticated catalog:
     ```bash
     curl -fsS -u "<USER>:<PASS>" "<OPDS_URL>" | head -n 20
     ```
   - Public/unauthenticated catalog:
     ```bash
     curl -fsS "<OPDS_URL>" | head -n 20
     ```

### D. News Downloader (`config/koreader/news/feed_config.lua`) *(optional)*

- Ask if the user wants RSS/Atom feeds configured in `feed_config.lua` (copied from `feed_config.lua.example`).

### E. Optional Manual Plugin: Z-Library (`zlibrary.koplugin`) *(not bundled)*

- `zlibrary.koplugin` is **not** included in `scripts/install.sh` or `config/` in this repository. Do not install it unless the user explicitly asks for it.
- If requested, download `https://github.com/ZlibraryKO/zlibrary.koplugin` manually into `/mnt/us/koreader/plugins/zlibrary.koplugin` and configure `zlibrary_credentials.lua` inside that plugin directory on the device (or outside tracked files).

## 3. Deploy Using `scripts/install.sh`

1. Ensure `scripts/install.sh` is executable (`chmod +x scripts/install.sh`).
2. **USB mode**:
   ```bash
   ./scripts/install.sh usb
   ```
   Afterwards, run `dot_clean /Volumes/Kindle/koreader`, `sync`, and `diskutil eject /Volumes/Kindle` before telling the user to unplug.
3. **SSH mode** (macOS non-interactive password auth):
   - Create a temporary `askpass` script (with `chmod +x`), run `./scripts/install.sh ssh <KINDLE_IP>` with `DISPLAY=1 SSH_ASKPASS=... SSH_ASKPASS_REQUIRE=force`, and **delete the temporary `askpass` script immediately afterward**.

## 4. Post-Deploy Verification & End-to-End Smoke Test

1. Verify all deployed Lua configs parse cleanly using KOReader's own `luajit` (over SSH) or a balanced-syntax check (over USB):
   - `plugins/syncall.koplugin/main.lua`
   - Any created configs (`settings/gota.lua`, `settings/telegramdownloader.lua`, `settings/opds.lua`, `news/feed_config.lua`)
2. Guide the user through device-side KOReader settings (especially on **Paperwhite 12th Gen / `5.20.x`**):
   - **Virtual keyboard**: `Top Menu → ⚙️ (Settings) → Keyboard → Show virtual keyboard` (needed because `kindle-input-pt` advertises a hardware `KEYBOARD` capability).
   - **Clean Bookshelf**: Long-press `/mnt/us/Books` in File Browser → **Set as home folder** so `JAILBROKEN.txt`, `dictionaries`, and `README.md` stay hidden.
   - **OPDS Auto-Sync**: If using an OPDS feed with `syncall.koplugin`, ensure `["sync"] = true` is set in `opds.lua` (or long-press the catalog in **OPDS Catalog → Sync**) so `OPDSBrowser:checkSyncDownload()` syncs it.
   - **Custom Sleep Cover**: `Top Menu → ⚙️ (Settings) → Screen → Sleep screen → Wallpaper → Show custom image` → long-press `/mnt/us/koreader/wallpapers/cats_cover.png`.
3. **Live smoke test**: Ask the user to restart KOReader, send a sample `.epub` or `.pdf` to their Telegram bot (if configured), turn Wi-Fi ON, and pull down on Bookshelf (or tap **Sync Telegram + Articles** in More tools) to verify Telegram + OPDS downloads appear in `/mnt/us/Books` and `/mnt/us/articles`.
4. Confirm `git status --ignored -s` in `kindle-koreader-env` shows **zero** secret `.lua` files staged or tracked before any commit or push.
