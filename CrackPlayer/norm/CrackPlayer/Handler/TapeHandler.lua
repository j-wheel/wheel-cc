local TapeHandler = {}
local tape = peripheral.find("tape_drive")

function TapeHandler.getTape()
    return tape
end

function TapeHandler.rewindTape()
    if not tape then
        return
    end
    tape.stop()
    tape.seek(-tape.getSize())
end

function TapeHandler.clearTape()
    if not tape then
        return
    end
    TapeHandler.rewindTape()
    local sz = tape.getSize()
    for i = 1, sz, 4096 do
        local zeros = string.rep(string.char(0), math.min(4096, sz - i + 1))
        tape.write(zeros)
    end
    TapeHandler.rewindTape()
end

function TapeHandler.playInBackground()
    if not tape then
        return
    end
    shell.openTab(function()
        tape.stop()
        tape.seek(-tape.getSize())
        tape.play()
        while tape.getState() == "PLAYING" do
            sleep(0.1)
        end
        tape.seek(-tape.getSize())
    end)
end

return TapeHandler
