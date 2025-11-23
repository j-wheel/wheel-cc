if fs.exists("getcrack.lua") then
    fs.delete("getcrack.lua")
end

local Main = require("CrackPlayer/Main")
Main.start()
