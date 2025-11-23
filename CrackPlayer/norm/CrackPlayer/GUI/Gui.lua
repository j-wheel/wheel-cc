local ConfigHandler = dofile("CrackPlayer/Handler/ConfigHandler.lua")

local CMVersion = ConfigHandler.loadConfig().version

local Gui = {}

Gui.colors = {
    background = colors.black,
    text = colors.pink,
    buttonBackground = colors.gray,
    buttonText = colors.white,
    headerBackground = colors.blue,
    headerText = colors.white,
    errorText = colors.red,
    successText = colors.green,
    progressBar = colors.lime,
    progressBackground = colors.gray,
    volumeBar = colors.orange,
    neonPurple = colors.purple,
    red = colors.red,
    green = colors.green,
}

function Gui.initPalette()
    local colorConfig = {
        [colors.black] = { 0, 0, 0 },
        [colors.gray] = { 43 / 255, 43 / 255, 43 / 255 },
        [colors.lightGray] = { 0.85, 0.85, 0.85 },
        [colors.white] = { 0.9, 0.9, 0.9 },
        [colors.red] = { 0.7, 0, 0 },
        [colors.green] = { 0.2, 0.5, 0.2 },
        [colors.lime] = { 0, 0.8, 0.2 },
        [colors.blue] = { 0.2, 0.4, 0.8 },
        [colors.orange] = { 1, 0.5, 0 },
        [colors.purple] = { 0.75, 0, 0.75 },
    }
    for color, rgb in pairs(colorConfig) do
        term.setPaletteColour(color, table.unpack(rgb))
    end
end

function Gui.initTerminal()
    Gui.initPalette()
    term.setBackgroundColor(Gui.colors.background)
    term.setTextColor(Gui.colors.text)
    term.clear()
end

function Gui.centerText(txt, y)
    local w = term.getSize()
    local x = math.floor((w - #txt) / 2) + 1
    if y then
        term.setCursorPos(x, y)
    else
        local _, currentY = term.getCursorPos()
        term.setCursorPos(x, currentY)
    end
    term.write(txt)
end

function Gui.drawButton(x, y, width, height, text, bgColor, textColor)
    bgColor = bgColor or Gui.colors.buttonBackground
    textColor = textColor or Gui.colors.text

    term.setBackgroundColor(bgColor)
    term.setTextColor(textColor)
    for row = y, y + height - 1 do
        term.setCursorPos(x, row)
        term.write(string.rep(" ", width))
    end

    local textX = x + math.floor((width - #text) / 2)
    local textY = y + math.floor(height / 2)
    term.setCursorPos(textX, textY)
    term.write(text)

    term.setBackgroundColor(Gui.colors.background)
    term.setTextColor(Gui.colors.text)

    return { x = x, y = y, width = width, height = height }
end

function Gui.isInsideButton(cx, cy, button)
    return cx >= button.x
        and cx <= button.x + button.width - 1
        and cy >= button.y
        and cy <= button.y + button.height - 1
end

function Gui.handleButtonClick(buttons)
    while true do
        local e, side, cx, cy = os.pullEvent("mouse_click")
        for id, btn in pairs(buttons) do
            if Gui.isInsideButton(cx, cy, btn) then
                return id
            end
        end
    end
end

function Gui.prompt(msg, y)
    local w = term.getSize()
    y = y or select(2, term.getCursorPos())
    term.setCursorPos(1, y)
    term.clearLine()
    term.setTextColor(Gui.colors.text)
    term.write(msg)
    return read()
end

function Gui.drawProgressBar(x, y, width, progress, maxProgress)
    local pct = math.min(1, progress / maxProgress)
    local filledWidth = math.floor(width * pct)

    term.setBackgroundColor(Gui.colors.progressBackground)
    term.setCursorPos(x, y)
    term.write(string.rep(" ", width))

    term.setBackgroundColor(Gui.colors.progressBar)
    term.setCursorPos(x, y)
    term.write(string.rep(" ", filledWidth))

    local pctStr = string.format("%3d%%", math.floor(pct * 100))
    term.setCursorPos(x + math.floor((width - 4) / 2), y)
    term.setBackgroundColor(Gui.colors.progressBar)
    term.setTextColor(Gui.colors.background)
    term.write(pctStr)

    term.setBackgroundColor(Gui.colors.background)
    term.setTextColor(Gui.colors.text)
end

function Gui.drawVolumeBar(x, y, width, volume)
    local pct = volume * 100
    local filledWidth = math.floor(width * volume)

    term.setBackgroundColor(Gui.colors.progressBackground)
    term.setCursorPos(x, y)
    term.write(string.rep(" ", width))

    if filledWidth > 0 then
        term.setBackgroundColor(colors.pink)
        term.setCursorPos(x, y)
        term.write(string.rep(" ", filledWidth))
    end

    local text = string.format("%3d%%", math.floor(pct))
    local textX = x + math.floor((width - #text) / 2)
    term.setCursorPos(textX, y)

    if textX + #text - 1 <= x + filledWidth - 1 then
        term.setBackgroundColor(colors.pink)
    else
        term.setBackgroundColor(Gui.colors.progressBackground)
    end

    term.setTextColor(Gui.colors.red)
    term.write(text)

    term.setBackgroundColor(Gui.colors.background)
    term.setTextColor(Gui.colors.text)
end

function Gui.drawHeader(title)
    local w = term.getSize()
    term.setBackgroundColor(Gui.colors.red)
    term.setTextColor(Gui.colors.headerText)
    term.setCursorPos(1, 1)
    term.write(string.rep(" ", w))
    Gui.centerText(title, 1)
    term.setBackgroundColor(Gui.colors.background)
    term.setTextColor(Gui.colors.text)
end

function Gui.loadingDots(centerY, loadingText, cycles, delay)
    local w = term.getSize()
    delay = delay or 0.1
    cycles = cycles or 10

    for i = 1, cycles do
        term.setCursorPos(math.floor((w - #loadingText - 3) / 2), centerY)
        term.clearLine()
        term.write(loadingText .. string.rep(".", (i % 5)))
        sleep(delay)
    end
end

function Gui.bootSplash()
    Gui.initTerminal()
    local w, h = term.getSize()
    local midY = math.floor(h / 2)
    term.setTextColor(Gui.colors.neonPurple)
    Gui.centerText("CrackPlayer " .. CMVersion, midY - 4)
    term.setTextColor(Gui.colors.red)
    Gui.centerText("(c) CrackInc", midY - 2)
    local loadingText = "INIT CRACKHOOK"
    for i = 1, 10 do
        term.setCursorPos(math.floor((w - #loadingText) / 2), midY + 1)
        term.write(loadingText .. string.rep(".", i))
        sleep(0.1)
    end
end

return Gui
