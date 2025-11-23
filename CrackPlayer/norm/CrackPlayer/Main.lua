local Gui = require("CrackPlayer/GUI/Gui")
local TapeHandler = require("CrackPlayer/Handler/TapeHandler")
local SearchDownloadHandler = require("CrackPlayer/Handler/SearchDownloadHandler")
local ConfigHandler = require("CrackPlayer/Handler/ConfigHandler")

local CMVersion = ConfigHandler.loadConfig().version

local Main = {}

local function volumeMenu()
    local cfg = ConfigHandler.getConfig()
    local tape = TapeHandler.getTape()
    if not tape then
        return
    end

    local w, h = term.getSize()
    Gui.initTerminal()
    Gui.drawHeader("Volume")

    local currentVol = cfg.volume
    local volBarWidth = w - 20
    local volBarX = 10
    local volBarY = math.floor(h / 2) - 2

    local buttons = {}
    buttons.back = Gui.drawButton(w - 9, h - 3, 8, 1, "Back", Gui.colors.red)

    local function updateVolumeDisplay()
        term.setCursorPos(1, volBarY - 2)
        term.clearLine()
        Gui.centerText("Volume: " .. math.floor(currentVol * 100) .. "%", volBarY - 2)
        Gui.centerText("Drag to adjust", volBarY - 1)
        Gui.drawVolumeBar(volBarX, volBarY, volBarWidth, currentVol)
    end

    updateVolumeDisplay()

    while true do
        local e, btn, x, y = os.pullEvent()
        if e == "mouse_click" or e == "mouse_drag" then
            if y == volBarY and x >= volBarX and x < volBarX + volBarWidth then
                currentVol = (x - volBarX) / volBarWidth
                currentVol = math.min(1, math.max(0, currentVol))
                tape.setVolume(currentVol)
                cfg.volume = currentVol
                ConfigHandler.saveConfig()
                updateVolumeDisplay()
            elseif e == "mouse_click" and Gui.isInsideButton(x, y, buttons.back) then
                return
            end
        end
    end
end

local function downloadMenu()
    local w, h = term.getSize()
    Gui.initTerminal()
    Gui.drawHeader("Remote fetch")
    Gui.centerText("song name or url:", 4)
    local query = Gui.prompt("", 6)
    if query and #query > 0 then
        Gui.initTerminal()
        local success = DownloadHandler.downloadAndWrite(query)
        if success then
            term.setCursorPos(1, h - 2)
            Gui.centerText("Success", h - 2)
        end
    end
end

function Main.start()
    shell.openTab("CrackPlayer/Daemon/Daemon.lua")

    local tape = TapeHandler.getTape()
    local cfg = ConfigHandler.loadConfig()

    if not tape then
        Gui.initTerminal()
        term.setTextColor(colors.red)
        Gui.centerText("No tape drive found", 8)
        sleep(1.5)
        os.shutdown()
        return
    end

    tape.setVolume(cfg.volume)
    Gui.bootSplash()

    while true do
        Gui.initTerminal()
        Gui.drawHeader("CrackPlayer " .. CMVersion)

        local w, h = term.getSize()
        local tapeSizeMb = tape.getSize() / 1024 / 1024
        local tapePosMb = tape.getPosition() / 1024 / 1024

        term.setCursorPos(2, 3)
        term.setTextColor(Gui.colors.text)
        term.write("Tape sz: " .. string.format("%.2f MB", tapeSizeMb))

        local volBarWidth = w - 20
        local volBarX = 10
        local volBarY = 6
        term.setCursorPos(2, volBarY)
        term.write("Volume: " .. string.format("%d%%", math.floor(cfg.volume * 100)))
        Gui.drawVolumeBar(volBarX, volBarY, volBarWidth, cfg.volume)

        local buttonWidth = 16
        local buttonHeight = 1
        local buttonX = math.floor((w - buttonWidth) / 2)

        local buttons = {}
        buttons.search = Gui.drawButton(buttonX, 9, buttonWidth, buttonHeight, "Search", Gui.colors.buttonBackground)
        buttons.clear = Gui.drawButton(buttonX, 11, buttonWidth, buttonHeight, "Clear", Gui.colors.buttonBackground)
        buttons.exit = Gui.drawButton(buttonX, 13, buttonWidth, buttonHeight, "Exit", Gui.colors.buttonBackground)

        local e, btn, x, y = os.pullEvent()

        if
            (e == "mouse_click" or e == "mouse_drag")
            and y == volBarY
            and x >= volBarX
            and x < volBarX + volBarWidth
        then
            cfg.volume = (x - volBarX) / volBarWidth
            cfg.volume = math.min(1, math.max(0, cfg.volume))
            tape.setVolume(cfg.volume)
            ConfigHandler.saveConfig()
        elseif e == "mouse_click" then
            local action = nil
            for name, button in pairs(buttons) do
                if Gui.isInsideButton(x, y, button) then
                    action = name
                    break
                end
            end

            if action == "search" then
                SearchDownloadHandler.handleSearch()
            elseif action == "clear" then
                Gui.initTerminal()
                Gui.drawHeader("Clear Tape")
                Gui.centerText("You sure?", 8)

                local confirmButtons = {}
                confirmButtons.yes = Gui.drawButton(w / 2 - 12, 10, 10, 1, "Yes", Gui.colors.green)
                confirmButtons.no = Gui.drawButton(w / 2 + 2, 10, 10, 1, "No", Gui.colors.red)

                local confirm = Gui.handleButtonClick(confirmButtons)
                if confirm == "yes" then
                    Gui.initTerminal()
                    Gui.drawHeader("Clearing")
                    Gui.centerText("Clearing tape...", 8)
                    TapeHandler.clearTape()
                    Gui.centerText("Finished", 10)
                    sleep(1.5)
                end
            elseif action == "exit" then
                Gui.initTerminal()
                term.setTextColor(colors.red)
                Gui.centerText("Au revoir", 8)
                sleep(1)
                term.clear()
                term.setCursorPos(1, 1)
                os.shutdown()
                break
            end
        end
    end
end

return Main
