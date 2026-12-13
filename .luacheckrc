-- Lua 5.1, the version of the 3.3.5a client.
std = "lua51"
max_line_length = 120
exclude_files = { ".luarocks", "lua_modules" }

-- Game API the addon reads. It defines no globals of its own.
read_globals = {
    "CreateFrame",
    "ENTER_BATTLE",
    "ENTER_DUNGEON",
    "GameFontNormal",
    "GetBattlefieldPortExpiration",
    "GetBattlefieldStatus",
    "GetTime",
    "LFDDungeonReadyDialog",
    "LFDDungeonReadyDialogEnterDungeonButton",
    "LFDDungeonReadyDialogLeaveQueueButton",
    "SecondsToTime",
    "StaticPopup_DisplayedFrames",
    "StaticPopup_FindVisible",
    "UIParent",
    "hooksecurefunc",
}

files["spec/**/*.lua"] = {
    std = "+busted",
    -- The tests play the game, so they define its API.
    globals = { "_G" },
    allow_defined_top = true,
    max_line_length = 130,
}
