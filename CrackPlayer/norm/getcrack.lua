local BASE_URL = ""
local HEADERS = {
    ["User-Agent"] = "",
    ["X-API-Key"] = "",
}

local FILES = {
    "startup.lua",
    "CrackPlayer/Main.lua",
    "CrackPlayer/Config/state.cfg",
    "CrackPlayer/Config/urls.cfg",
    "CrackPlayer/Config/Config.txt",
    "CrackPlayer/Daemon/Daemon.lua",
    "CrackPlayer/GUI/Gui.lua",
    "CrackPlayer/Handler/ConfigHandler.lua",
    "CrackPlayer/Handler/SearchDownloadHandler.lua",
    "CrackPlayer/Handler/TapeHandler.lua",
}

local function mkDirs()
    fs.makeDir("CrackPlayer")
    fs.makeDir("CrackPlayer/Config")
    fs.makeDir("CrackPlayer/Daemon")
    fs.makeDir("CrackPlayer/GUI")
    fs.makeDir("CrackPlayer/Handler")
end

local function getCrack(path)
    local url = BASE_URL .. path
    local request = http.get(url, HEADERS)
    if request then
        local content = request.readAll()
        request.close()
        local file = fs.open(path, "w")
        file.write(content)
        file.close()
        term.setTextColor(colors.green)
        print("OK: " .. path)
    else
        term.setTextColor(colors.red)
        print("ERR: " .. path)
    end
end

local function run()
    mkDirs()
    print("SETTING UP CRACKPLAYER\n")
    for _, path in ipairs(FILES) do
        getCrack(path)
    end
    print("\nDONE")
    os.reboot()
end

run()
