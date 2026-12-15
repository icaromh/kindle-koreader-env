# kindle-koreader-env

Reproducible KOReader setup, plugins, custom one-tap sync (`syncall.koplugin`), and configuration templates for jailbroken Kindle devices (tested on **Paperwhite 4 / 10th Gen** via SpiderCat and **Paperwhite 12th Gen** via Véra on firmware `5.20.2.0.1`).

---

## Included Plugins

| Plugin | Version | Purpose |
| :--- | :--- | :--- |
| [`bookshelf.koplugin`](https://github.com/AndyHazz/bookshelf.koplugin) | `v6.6.2` | Custom bookshelf home screen, reading streaks, and OPDS/library tabs |
| [`gota.koplugin`](https://github.com/cristenger/gota.koplugin-for-raindrop) | `v2.3.0` | Raindrop.io bookmarks, collections, notes & highlights |
| [`TelegramDownloader.koplugin`](https://github.com/Evgeniy-94/TelegramDownloader.koplugin) | `v1.0.4` | Pull EPUB/PDF files sent to your personal Telegram bot into `/mnt/us/Books` |
| [`menu_customizer.koplugin`](https://github.com/JoeBumm/Koreader-Menu-customizer) | `v2.0.2` | Hide unused KOReader menu items |
| `syncall.koplugin` *(included)* | `v1.0.0` | **One-tap & pull-to-refresh sync**: runs TelegramDownloader + OPDS Sync (`OPDSBrowser:checkSyncDownload()`) + Bookshelf refresh with explicit step & summary modals |
| Built-in (`opds`, `newsdownloader`, `calibre`) | KOReader `v2026.07.2` | OPDS catalogs (e.g. Raindrop OPDS sync), RSS news, Calibre wireless transfer |

---

## Repository Layout

```text
kindle-koreader-env/
├── plugins/
│   └── syncall.koplugin/          # Custom one-tap Telegram + OPDS + Bookshelf refresh plugin
├── config/
│   └── koreader/
│       ├── settings/
│       │   ├── gota.lua.example
│       │   ├── opds.lua.example
│       │   └── telegramdownloader.lua.example
│       └── news/
│           └── feed_config.lua.example
├── wallpapers/
│   └── cats_cover.png             # 1272x1696 sleep screen cover (PW12)
└── scripts/
    └── install.sh                 # Downloads pinned plugins & deploys via USB or Jobman SSH
```

---

## Prerequisites (On Kindle)

1. Jailbreak your Kindle via [KindleModding](https://kindlemodding.org/) (e.g. **SpiderCat** or **Véra**) and remove any disk-filler files afterward.
2. In the Kindle Home search bar, install **Jobman** and **KOReader**:
   ```text
   ;kpm update
   ;kpm install jobman
   ;kpm install koreader
   ```

---

## Automated Agent Skill

This repo includes a project-local Agent Skill at [`.agents/skills/kindle-koreader-setup/SKILL.md`](.agents/skills/kindle-koreader-setup/SKILL.md). When you open this repository in an AI coding agent, the agent can automatically follow it to detect your Kindle (USB or Jobman SSH), prompt for missing credentials, validate tokens, and run `scripts/install.sh`.

---

## Quick Setup & Deploy

### 1. Fill in Your Secret Configs (Gitignored)
Copy the `.example` templates you use and fill in your credentials (real config files are ignored by `.gitignore` so secrets are never committed):

```bash
cp config/koreader/settings/gota.lua.example config/koreader/settings/gota.lua
cp config/koreader/settings/telegramdownloader.lua.example config/koreader/settings/telegramdownloader.lua
cp config/koreader/settings/opds.lua.example config/koreader/settings/opds.lua
cp config/koreader/news/feed_config.lua.example config/koreader/news/feed_config.lua
```

### 2. Deploy to Kindle
- **Via Jobman Wi-Fi SSH** *(recommended for MTP Kindles like Paperwhite 12th Gen)*:
  Enable **SSH over Wi-Fi** in Jobman, then run:
  ```bash
  chmod +x scripts/install.sh
  ./scripts/install.sh ssh 192.168.1.112
  ```
- **Via USB Mass Storage** *(older Kindles mounted at `/Volumes/Kindle`)*:
  ```bash
  ./scripts/install.sh usb
  ```

---

## Post-Install Tweaks in KOReader

1. **Paperwhite 12th Gen Virtual Keyboard Fix:**
   `5.20.x` devices expose `kindle-input-pt` with a `KEYBOARD` capability, causing KOReader to hide the on-screen keyboard. Enable it at:
   `Top Menu → ⚙️ (Settings) → Keyboard → Show virtual keyboard`
2. **Keep System Files Off Bookshelf:**
   In KOReader File Browser, long-press `/mnt/us/Books` → **Set as home folder** (`home_dir = "/mnt/us/Books"`).
3. **Pull-to-Refresh Sync (`syncall.koplugin`):**
   - Pull down on any Bookshelf tab while Wi-Fi is ON to run **TelegramDownloader** + **OPDS Sync** + **Bookshelf refresh**.
   - Or trigger **`Sync Telegram + Articles`** from **More tools (`🔧`)** / **Dispatcher (`Sync All: Telegram + Articles`)**.
4. **Custom Sleep Cover:**
   `Top Menu → ⚙️ (Settings) → Screen → Sleep screen → Wallpaper → Show custom image` → long-press `/mnt/us/koreader/wallpapers/cats_cover.png`.
