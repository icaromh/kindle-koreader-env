local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local NetworkMgr = require("ui/network/manager")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local _ = require("gettext")

local SyncAll = WidgetContainer:extend{
    name = "syncall",
    is_doc_only = false,
}

local is_syncing = false
local hook_installed = false

local function countFiles(dir)
    local n = 0
    local attr = lfs.attributes(dir, "mode")
    if attr ~= "directory" then return 0 end
    for entry in lfs.dir(dir) do
        if entry ~= "." and entry ~= ".." and entry:sub(-4) ~= ".sdr" then
            n = n + 1
        end
    end
    return n
end

local function showToast(msg, secs)
    UIManager:show(InfoMessage:new{
        text = msg,
        timeout = secs or 2,
    })
    UIManager:forceRePaint()
end

local function runTelegramSync()
    local fm_ok, FileManager = pcall(require, "apps/filemanager/filemanager")
    local fm = fm_ok and FileManager and FileManager.instance
    if fm and fm.TelegramDownloader and fm.TelegramDownloader.checkForNewFiles then
        fm.TelegramDownloader:loadSettings()
        fm.TelegramDownloader:checkForNewFiles()
        return true
    end
    local ev = Event:new("TelegramDownloadFiles")
    if fm and fm:handleEvent(ev) then return true end
    UIManager:broadcastEvent(ev)
    return true
end

local function runOPDSSync()
    local fm_ok, FileManager = pcall(require, "apps/filemanager/filemanager")
    local fm = fm_ok and FileManager and FileManager.instance
    if fm and fm.opds then
        local opds = fm.opds
        if opds.onSyncAllOPDSCatalogs then
            opds:onSyncAllOPDSCatalogs(false)
            return true
        end
        opds:loadSettings()
        local OPDSBrowser = package.loaded["opdsbrowser"]
        if not OPDSBrowser then
            local ok_b, mod = pcall(require, "opdsbrowser")
            if ok_b then OPDSBrowser = mod end
        end
        if OPDSBrowser then
            local browser = opds.opds_browser or OPDSBrowser:new{
                settings = opds.opds_settings,
                servers = opds.servers,
                downloads = opds.downloads,
                pending_syncs = opds.pending_syncs,
                title = _("OPDS catalog"),
                _manager = opds,
                close_callback = function()
                    opds.opds_browser = nil
                end,
            }
            opds.opds_browser = browser
            browser:checkSyncDownload()
            return true
        end
    end
    logger.warn("[syncall] OPDSBrowser not available for headless sync")
    return false
end

local function executeBothSyncs(after_cb)
    if is_syncing then return end
    is_syncing = true
    logger.info("[syncall] Starting Telegram + OPDS sync")

    local books_before = countFiles("/mnt/us/Books")
    local articles_before = countFiles("/mnt/us/articles")

    showToast(_("1/2 Checking Telegram…"), 1.5)
    local ok_tg, err_tg = pcall(runTelegramSync)
    if not ok_tg then
        logger.err("[syncall] Telegram sync error:", err_tg)
    end

    UIManager:scheduleIn(0.4, function()
        showToast(_("2/2 Syncing Raindrop Articles (OPDS)…"), 1.5)
        local ok_opds, err_opds = pcall(runOPDSSync)
        if not ok_opds then
            logger.err("[syncall] OPDS sync error:", err_opds)
        end

        UIManager:scheduleIn(2.0, function()
            is_syncing = false
            if after_cb then pcall(after_cb) end

            local books_diff = math.max(0, countFiles("/mnt/us/Books") - books_before)
            local articles_diff = math.max(0, countFiles("/mnt/us/articles") - articles_before)
            local tg_status = books_diff > 0 and string.format("+%d new", books_diff) or "up to date"
            local opds_status = articles_diff > 0 and string.format("+%d new", articles_diff) or "up to date"

            UIManager:scheduleIn(0.4, function()
                showToast(string.format("Sync Complete\n• Telegram (/Books): %s\n• Raindrop Articles: %s", tg_status, opds_status), 4)
            end)
        end)
    end)
end

local function installBookshelfPullHook(attempt)
    if hook_installed then return end
    attempt = attempt or 1
    local BookshelfWidget = package.loaded["lib/bookshelf_widget"]
    if type(BookshelfWidget) ~= "table" or type(BookshelfWidget._refreshLibrary) ~= "function" then
        if attempt < 20 then
            UIManager:scheduleIn(1.0, function()
                installBookshelfPullHook(attempt + 1)
            end)
        else
            logger.warn("[syncall] BookshelfWidget not loaded after 20s")
        end
        return
    end
    hook_installed = true
    logger.info("[syncall] Attached pull-to-refresh hook to BookshelfWidget")
    local orig_refresh = BookshelfWidget._refreshLibrary
    BookshelfWidget._refreshLibrary = function(self_widget, ...)
        if not is_syncing and NetworkMgr:isOnline() then
            executeBothSyncs(function()
                orig_refresh(self_widget)
            end)
            return
        end
        return orig_refresh(self_widget, ...)
    end
end

function SyncAll:init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    UIManager:scheduleIn(1.0, function()
        installBookshelfPullHook(1)
    end)
end

function SyncAll:onDispatcherRegisterActions()
    Dispatcher:registerAction("sync_all_telegram_opds", {
        category = "none",
        event = "SyncAllTelegramAndOPDS",
        title = _("Sync All: Telegram + Articles"),
        filemanager = true,
        general = true,
    })
end

function SyncAll:addToMainMenu(menu_items)
    if not self.ui.document then
        menu_items.sync_all = {
            text = _("Sync Telegram + Articles"),
            callback = function()
                self:runSyncAll()
            end,
        }
    end
end

function SyncAll:onSyncAllTelegramAndOPDS()
    self:runSyncAll()
    return true
end

function SyncAll:runSyncAll()
    if is_syncing then return end
    NetworkMgr:runWhenConnected(function()
        executeBothSyncs(function()
            UIManager:broadcastEvent(Event:new("BookshelfRefreshLibrary"))
        end)
    end)
end

return SyncAll
