local ConfigHandler = {}

local CONFIG_FOLDER = "CrackPlayer/Config"
local CONFIG_FILE = "CrackPlayer/Config/Config.txt"

local defaultConfig = { volume = 0.8, version = "0.2" }
local currentConfig = {}

local function mkDirs()
    if not fs.exists(CONFIG_FOLDER) then
        fs.makeDir(CONFIG_FOLDER)
    end
end

function ConfigHandler.loadConfig()
    mkDirs()
    for k, v in pairs(defaultConfig) do
        currentConfig[k] = v
    end
    if fs.exists(CONFIG_FILE) then
        local file = fs.open(CONFIG_FILE, "r")
        if file then
            local data = textutils.unserialize(file.readAll())
            file.close()
            if data and type(data) == "table" then
                for key, val in pairs(data) do
                    currentConfig[key] = val
                end
            end
        end
    end
    return currentConfig
end

function ConfigHandler.saveConfig()
    mkDirs()
    local file = fs.open(CONFIG_FILE, "w")
    if file then
        file.write(textutils.serialize(currentConfig))
        file.close()
    end
end

function ConfigHandler.getConfig()
    return currentConfig
end

return ConfigHandler
