local Gui = dofile("CrackPlayer/GUI/Gui.lua")
local TapeHandler = dofile("CrackPlayer/Handler/TapeHandler.lua")
local Urls = dofile("CrackPlayer/Config/urls.cfg")

local SearchDownloadHandler = {}

local MAX_VISIBLE_RESULTS = 5
local RESULT_HEIGHT = 3
local SPACING = 1
local MAX_RESULTS = 10

function SearchDownloadHandler.performSearch(query)
    local w, h = term.getSize()

    Gui.initTerminal()
    Gui.drawHeader("Searching")
    Gui.centerText("Searching for: " .. query, 4)

    local res = http.post(
        Urls.base .. Urls.endpoints.search,
        textutils.serializeJSON({
            query = query,
            max_results = MAX_RESULTS,
        }),
        Urls.headers
    )

    if not res then
        Gui.centerText("Err: Remote dead", 6)
        sleep(1.5)
        return false
    end

    local response = textutils.unserializeJSON(res.readAll())
    res.close()

    if not response or response.status ~= "success" then
        Gui.centerText("Err: " .. (response and response.detail or "Search failed"), 6)
        sleep(1.5)
        return false
    end

    return response.results
end

function SearchDownloadHandler.getRemote(songQuery)
    local tape = TapeHandler.getTape()
    if not tape then
        return false
    end

    local w, h = term.getSize()
    local progressY = h - 4

    Gui.initTerminal()
    Gui.drawHeader("Sample Rate")
    Gui.centerText("Select quality:", 4)

    local buttons = {
        sr48 = Gui.drawButton(w / 2 - 18, 6, 16, 1, "48kHz", Gui.colors.buttonBackground),
        sr96 = Gui.drawButton(w / 2 + 2, 6, 16, 1, "96kHz", Gui.colors.buttonBackground),
        back = Gui.drawButton(w / 2 - 4, h - 3, 10, 1, "Back", colors.red, colors.white),
    }

    local rate = 48000
    local selection = Gui.handleButtonClick(buttons)
    if selection == "back" then
        return false
    elseif selection == "sr96" then
        rate = 96000
    end

    Gui.initTerminal()
    term.setCursorPos(1, progressY - 2)
    term.clearLine()
    Gui.centerText("Fetching", progressY - 2)
    TapeHandler.clearTape()

    local res = http.post(
        Urls.base .. Urls.endpoints.download,
        textutils.serializeJSON({
            url = songQuery,
            name = "cc_song",
            sample_rate = rate,
        }),
        Urls.headers
    )

    if not res then
        Gui.centerText("Err: Remote dead", progressY - 2)
        sleep(1.5)
        return false
    end

    local response = textutils.unserializeJSON(res.readAll())
    res.close()
    if not response or response.status ~= "success" then
        Gui.centerText("Err: " .. (response and response.detail or "unknown"), progressY - 2)
        sleep(1.5)
        return false
    end

    term.setCursorPos(1, progressY - 2)
    term.clearLine()
    Gui.centerText("Fetching audio", progressY - 2)

    local dfpwm = http.get(Urls.base .. Urls.endpoints.stream, Urls.headers, true)
    if not dfpwm then
        Gui.centerText("Err: Fetching audio", progressY - 2)
        sleep(1.5)
        return false
    end

    local buffer = {}
    local totalBytes = 0
    local chunkSize = 16384

    term.setCursorPos(1, progressY - 2)
    term.clearLine()
    Gui.centerText("Buffering audio", progressY - 2)

    while true do
        local chunk = dfpwm.read(chunkSize)
        if not chunk then
            break
        end
        table.insert(buffer, chunk)
        totalBytes = totalBytes + #chunk
    end

    dfpwm.close()

    local tapeSize = tape.getSize()
    if totalBytes > tapeSize then
        term.setCursorPos(1, progressY - 2)
        term.clearLine()
        Gui.centerText("Audio sz > tape capacity", progressY - 2)
        Gui.centerText(
            string.format("Tape: %.2f MB | Audio: %.2f MB", tapeSize / 1024 / 1024, totalBytes / 1024 / 1024),
            progressY - 1
        )
        sleep(2)
        return false
    end

    tape.stop()
    tape.seek(-tapeSize)

    term.setCursorPos(1, progressY - 2)
    term.clearLine()
    Gui.centerText("Writing tape", progressY - 2)

    local startTime = os.epoch("local")
    local writtenBytes = 0
    for i, chunk in ipairs(buffer) do
        tape.write(chunk)
        writtenBytes = writtenBytes + #chunk
        if i % 10 == 0 then
            Gui.drawProgressBar(5, progressY, w - 10, writtenBytes, totalBytes)
        end
    end

    local writeTime = (os.epoch("local") - startTime) / 1000
    term.setCursorPos(1, progressY - 2)
    term.clearLine()
    Gui.centerText(string.format("Write took (%.1f seconds)", writeTime), progressY - 2)
    term.setCursorPos(1, progressY)
    term.clearLine()

    local stateFile = fs.open("CrackPlayer/Config/state.cfg", "w")
    if stateFile then
        stateFile.write(textutils.serialize({
            sampleRate = rate,
            trackName = response.title or songQuery,
        }))
        stateFile.close()
    end

    tape.seek(-tapeSize)
    sleep(0.5)
    return true
end

function SearchDownloadHandler.drawSearchResult(index, result, selected, yOffset)
    local w, h = term.getSize()
    local yPos = 4 + (index - 1 - yOffset) * (RESULT_HEIGHT + SPACING)

    if yPos < 4 or yPos > h - 1 then
        return {
            x1 = 2,
            y1 = yPos,
            x2 = w - 2,
            y2 = yPos + RESULT_HEIGHT - 1,
            data = result,
            visible = false,
        }
    end

    local bgColor = selected and colors.cyan or colors.white
    local textColor = selected and colors.white or colors.black
    local titleBgColor = selected and Gui.colors.headerBackground or colors.gray

    paintutils.drawFilledBox(2, yPos, w - 2, yPos + RESULT_HEIGHT - 1, bgColor)
    paintutils.drawFilledBox(2, yPos, w - 2, yPos, titleBgColor)

    term.setTextColor(colors.white)
    term.setBackgroundColor(titleBgColor)
    term.setCursorPos(3, yPos)
    local title = result.title
    if #title > w - 6 then
        title = string.sub(title, 1, w - 9) .. "..."
    end
    term.write(title)

    term.setTextColor(textColor)
    term.setBackgroundColor(bgColor)
    term.setCursorPos(3, yPos + 1)
    term.write(result.duration .. " | " .. result.views)

    term.setCursorPos(3, yPos + 2)
    local uploader = result.uploader
    if #uploader > w - 6 then
        uploader = string.sub(uploader, 1, w - 9) .. "..."
    end
    term.write(uploader)

    return {
        x1 = 2,
        y1 = yPos,
        x2 = w - 2,
        y2 = yPos + RESULT_HEIGHT - 1,
        data = result,
        visible = true,
    }
end

function SearchDownloadHandler.drawSearchBar(query, selectedIndex, resultsCount)
    local w, h = term.getSize()

    paintutils.drawFilledBox(2, 2, w - 8, 2, colors.white)

    term.setTextColor(colors.black)
    term.setBackgroundColor(colors.white)
    term.setCursorPos(3, 2)

    if query == "" then
        term.setTextColor(colors.gray)
        term.write("Search Youtube...")
        term.setCursorPos(3, 2)
        term.setTextColor(colors.black)
    else
        term.write(query)
        term.setCursorPos(3 + #query, 2)
    end

    local backButton = {
        x = w - 6,
        y = 2,
        width = 6,
        height = 1,
        text = "Back",
        backgroundColor = colors.red,
        textColor = colors.white,
        enabled = true,
    }

    Gui.drawButton(
        backButton.x,
        backButton.y,
        backButton.width,
        backButton.height,
        backButton.text,
        backButton.backgroundColor,
        backButton.textColor
    )

    term.setCursorPos(3 + #query, 2)
    term.setCursorBlink(true)

    return nil, backButton
end

function SearchDownloadHandler.drawScrollBar(scrollPos, totalItems, visibleItems, startY, height)
    local w = term.getSize()
    local maxScroll = math.max(0, totalItems - visibleItems)

    if maxScroll <= 0 then
        return
    end

    local barHeight = math.max(1, math.floor(height * (visibleItems / totalItems)))
    local barPos = startY + math.floor((scrollPos / maxScroll) * (height - barHeight))

    term.setBackgroundColor(colors.gray)
    for y = startY, startY + height - 1 do
        term.setCursorPos(w, y)
        term.write(" ")
    end

    term.setBackgroundColor(colors.white)
    for y = barPos, math.min(barPos + barHeight - 1, startY + height - 1) do
        term.setCursorPos(w, y)
        term.write(" ")
    end

    return {
        track = {
            x1 = w,
            y1 = startY,
            x2 = w,
            y2 = startY + height - 1,
        },
        handle = {
            y1 = barPos,
            y2 = barPos + barHeight - 1,
        },
        height = height,
        maxScroll = maxScroll,
    }
end

function SearchDownloadHandler.drawDownloadButton(selectedIndex, resultsCount)
    local w, h = term.getSize()

    local buttonColor = selectedIndex > 0 and Gui.colors.green or colors.gray
    local textColor = selectedIndex > 0 and colors.white or colors.lightGray

    local buttonWidth = 9
    local buttonX = w - buttonWidth - 1
    local buttonY = h - 1

    if selectedIndex > 0 then
        term.setBackgroundColor(colors.black)
        term.setTextColor(colors.white)
        term.setCursorPos(2, h - 1)
        term.write("Results: " .. selectedIndex .. "/" .. resultsCount)
    end

    local button = Gui.drawButton(buttonX, buttonY, buttonWidth, 1, "Download", buttonColor, textColor)

    return {
        x = buttonX,
        y = buttonY,
        width = buttonWidth,
        height = 1,
        enabled = selectedIndex > 0,
    }
end

function SearchDownloadHandler.handleSearch()
    local w, h = term.getSize()
    local query = ""
    local results = {}
    local resultButtons = {}
    local selectedIndex = 0
    local scrollOffset = 0
    local searchFieldActive = true
    local scrollBarInfo = nil

    local maxVisibleResults = math.floor((h - 4) / (RESULT_HEIGHT + SPACING))
    MAX_VISIBLE_RESULTS = math.max(1, math.min(maxVisibleResults, MAX_RESULTS))

    local function redraw()
        Gui.initTerminal()

        local _, downloadButton = SearchDownloadHandler.drawSearchBar(query, selectedIndex, #results)

        if #results > 0 then
            local resultsStartY = 4
            local resultsEndY = h - 1
            local resultsHeight = resultsEndY - resultsStartY

            local maxScroll = math.max(0, #results - MAX_VISIBLE_RESULTS)
            scrollOffset = math.min(scrollOffset, maxScroll)

            scrollBarInfo = SearchDownloadHandler.drawScrollBar(
                scrollOffset,
                #results,
                MAX_VISIBLE_RESULTS,
                resultsStartY,
                resultsHeight
            )

            resultButtons = {}
            for i, result in ipairs(results) do
                local btn = SearchDownloadHandler.drawSearchResult(i, result, i == selectedIndex, scrollOffset)
                if btn then
                    resultButtons[i] = btn
                end
            end

            if selectedIndex > 0 then
                term.setBackgroundColor(colors.black)
                term.setTextColor(colors.white)
                term.setCursorPos(2, h - 1)
                term.write(selectedIndex .. "/" .. #results)
            end
        end

        if searchFieldActive then
            term.setCursorPos(3 + #query, 2)
            term.setCursorBlink(true)
        else
            term.setCursorBlink(false)
        end

        return nil, downloadButton
    end

    redraw()

    while true do
        local event, p1, p2, p3 = os.pullEvent()

        if event == "key" then
            if searchFieldActive then
                if p1 == keys.backspace and #query > 0 then
                    query = string.sub(query, 1, #query - 1)
                    redraw()
                elseif p1 == keys.enter then
                    results = SearchDownloadHandler.performSearch(query) or {}
                    selectedIndex = 0
                    scrollOffset = 0
                    searchFieldActive = false
                    redraw()
                end
            elseif p1 == keys.enter and selectedIndex > 0 and selectedIndex <= #results then
                local selected = results[selectedIndex]
                term.setCursorBlink(false)
                return SearchDownloadHandler.getRemote(selected.url)
            end
        elseif event == "char" and searchFieldActive then
            query = query .. p1
            redraw()
        elseif event == "paste" and searchFieldActive then
            query = query .. p1
            redraw()
        elseif event == "mouse_click" and p1 == 1 then
            if p3 == 2 and p2 >= 2 and p2 <= w - 8 then
                searchFieldActive = true
                redraw()
            elseif p2 >= w - 6 and p2 <= w - 1 and p3 == 2 then
                term.setCursorBlink(false)
                return false
            elseif resultButtons and #resultButtons > 0 then
                local clickedIndex = nil
                local clickedBtn = nil
                for i, btn in pairs(resultButtons) do
                    local actualY1 = 4 + (i - 1 - scrollOffset) * (RESULT_HEIGHT + SPACING)
                    local actualY2 = actualY1 + RESULT_HEIGHT - 1

                    if
                        p2 >= btn.x1
                        and p2 <= btn.x2
                        and p3 >= actualY1
                        and p3 <= actualY2
                        and actualY1 >= 4
                        and actualY2 <= h - 1
                    then
                        clickedIndex = i
                        clickedBtn = btn
                        break
                    end
                end

                if clickedIndex then
                    local wasSelected = (selectedIndex == clickedIndex)
                    selectedIndex = clickedIndex
                    searchFieldActive = false
                    redraw()

                    if wasSelected then
                        local timer = os.startTimer(0.5)
                        local event, param1, x, y

                        repeat
                            event, param1, x, y = os.pullEvent()

                            if event == "mouse_click" and param1 == 1 then
                                local actualY1 = 4 + (clickedIndex - 1 - scrollOffset) * (RESULT_HEIGHT + SPACING)
                                local actualY2 = actualY1 + RESULT_HEIGHT - 1

                                if x >= clickedBtn.x1 and x <= clickedBtn.x2 and y >= actualY1 and y <= actualY2 then
                                    term.setCursorBlink(false)
                                    return SearchDownloadHandler.getRemote(results[clickedIndex].url)
                                end
                            end
                        until event == "timer" and param1 == timer
                    end
                end
            elseif
                scrollBarInfo
                and p2 == scrollBarInfo.track.x1
                and p3 >= scrollBarInfo.track.y1
                and p3 <= scrollBarInfo.track.y2
            then
                if p3 < scrollBarInfo.handle.y1 then
                    scrollOffset = math.max(0, scrollOffset - MAX_VISIBLE_RESULTS)
                elseif p3 > scrollBarInfo.handle.y2 then
                    scrollOffset = math.min(scrollBarInfo.maxScroll, scrollOffset + MAX_VISIBLE_RESULTS)
                end
                redraw()
            else
                searchFieldActive = false
                redraw()
            end
        elseif event == "mouse_scroll" then
            if #results > MAX_VISIBLE_RESULTS then
                scrollOffset = math.max(0, math.min(#results - MAX_VISIBLE_RESULTS, scrollOffset + p1))
                redraw()
            end
        elseif event == "mouse_drag" and p1 == 1 and scrollBarInfo then
            if p2 == scrollBarInfo.track.x1 and p3 >= scrollBarInfo.track.y1 and p3 <= scrollBarInfo.track.y2 then
                local dragPos = (p3 - scrollBarInfo.track.y1) / scrollBarInfo.height
                scrollOffset = math.floor(dragPos * scrollBarInfo.maxScroll)
                scrollOffset = math.max(0, math.min(scrollBarInfo.maxScroll, scrollOffset))
                redraw()
            end
        end
    end
end

return SearchDownloadHandler
