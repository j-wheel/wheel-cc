local ConfigHandler = dofile("CrackPlayer/Handler/ConfigHandler.lua")
local TapeHandler = dofile("CrackPlayer/Handler/TapeHandler.lua")
local Gui = dofile("CrackPlayer/GUI/Gui.lua")

local tape = TapeHandler.getTape()
if not tape then
    return
end

local statePath = "CrackPlayer/Config/state.cfg"
local currentSong = "No track"
local isPaused = false
local lastStateSerialized = ""
local rate = 48000

local function loadPlaybackState()
    if fs.exists(statePath) then
        local file = fs.open(statePath, "r")
        local contents = file.readAll()
        file.close()

        if contents ~= lastStateSerialized then
            lastStateSerialized = contents
            local data = textutils.unserialize(contents)
            return data or {}
        end
    end
    return nil
end

local function applyState(state)
    if not state then
        return
    end
    if state.trackName then
        currentSong = state.trackName
    end
    if state.sampleRate then
        rate = tonumber(state.sampleRate)
        tape.setSpeed(rate == 96000 and 2 or 1)
    end
end

local function getTapeStateString()
    if tape.getState() == "PLAYING" then
        return "Playing"
    elseif isPaused then
        return "Paused"
    else
        return "Stopped"
    end
end

local function seekTape(direction)
    local bytesPerSecond = rate / 8
    local bytesToSeek = bytesPerSecond * 5 * direction

    local pos = tape.getPosition()
    tape.seek(bytesToSeek)

    if pos + bytesToSeek < 0 then
        tape.seek(-tape.getSize())
    elseif pos + bytesToSeek > tape.getSize() then
        tape.seek(tape.getSize() - pos)
    end
end

local function playOrPause()
    pcall(function()
        if tape.getState() == "PLAYING" then
            tape.stop()
            isPaused = true
        else
            tape.play()
            isPaused = false
        end
    end)
end

local function drawControls(w, h)
    local buttons = {}
    local statusStr = getTapeStateString()
    local isPlaying = (statusStr == "Playing")

    local buttonY = h - 3
    local buttonWidth = 9
    local spacing = 1
    local totalWidth = (3 * buttonWidth) + (2 * spacing)
    local startX = math.floor((w - totalWidth) / 2)

    buttons.rewind = Gui.drawButton(startX, buttonY, buttonWidth, 1, "<< 5s", Gui.colors.buttonBackground)

    local playText = isPlaying and "Playing" or "Paused"
    local textColor = isPlaying and colors.green or colors.red
    buttons.playpause = Gui.drawButton(
        startX + buttonWidth + spacing,
        buttonY,
        buttonWidth,
        1,
        playText,
        Gui.colors.buttonBackground,
        textColor
    )

    buttons.forward = Gui.drawButton(
        startX + (2 * buttonWidth) + (2 * spacing),
        buttonY,
        buttonWidth,
        1,
        "5s >>",
        Gui.colors.buttonBackground
    )

    return buttons
end

local function updateScreen()
    local w, h = term.getSize()
    Gui.initTerminal()
    Gui.drawHeader("CrackPlayer Daemon")

    local statusStr = getTapeStateString()
    local displayName = currentSong
    if #displayName > w - 6 then
        displayName = string.sub(displayName, 1, w - 9) .. "..."
    end

    Gui.centerText(displayName, 4)

    local rateStr = string.format("Sample rate: %d kHz", rate / 1000)
    Gui.centerText(rateStr, 5)

    local buttons = drawControls(w, h)

    return buttons
end

local config = ConfigHandler.getConfig()
tape.setVolume(config.volume or 0.8)

applyState(loadPlaybackState())
local buttons = updateScreen()

while true do
    local event = { os.pullEventRaw() }
    local success, err = true, nil
    local w, h = term.getSize()

    if event[1] == "mouse_click" and event[2] == 1 then
        local x, y = event[3], event[4]
        local success, err = true, nil

        if buttons then
            if buttons.rewind and Gui.isInsideButton(x, y, buttons.rewind) then
                success, err = pcall(function()
                    seekTape(-1)
                end)
            elseif buttons.playpause and Gui.isInsideButton(x, y, buttons.playpause) then
                success, err = pcall(function()
                    playOrPause()
                end)
            elseif buttons.forward and Gui.isInsideButton(x, y, buttons.forward) then
                success, err = pcall(function()
                    seekTape(1)
                end)
            end
        end

        if not success and err then
            term.setCursorPos(1, h - 1)
            term.clearLine()
            term.setTextColor(colors.red)
            term.write("Error: " .. tostring(err))
            term.setTextColor(colors.white)
            sleep(1)
        end

        if clicked == "rewind" then
            success, err = pcall(function()
                seekTape(-1)
            end)
        elseif clicked == "playpause" then
            success, err = pcall(function()
                playOrPause()
            end)
        elseif clicked == "forward" then
            success, err = pcall(function()
                seekTape(1)
            end)
        end

        if not success and err then
            term.setCursorPos(1, h - 1)
            term.clearLine()
            term.setTextColor(colors.red)
            term.write("Error: " .. tostring(err))
            term.setTextColor(colors.white)
            sleep(1)
        end
    elseif event[1] == "key" then
        local key = event[2]
        if key == keys.space then
            pcall(function()
                playOrPause()
            end)
        elseif key == keys.left then
            pcall(function()
                seekTape(-1)
            end)
        elseif key == keys.right then
            pcall(function()
                seekTape(1)
            end)
        end
    end

    pcall(function()
        local newState = loadPlaybackState()
        applyState(newState)
    end)

    pcall(function()
        buttons = updateScreen()
    end)

    os.startTimer(0.5)
end
