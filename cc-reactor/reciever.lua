monitor.clear()
local modem=peripheral.find("modem")
local monitor=peripheral.find("monitor")
monitor.setTextScale(1) 

local channel = CHANGEME

local rMaxDmg = 10

local function pFit(s,w) s=tostring(s) return #s>w and s:sub(1,w) or s end

local function centerWL(y,s,col)
  local w=monitor.getSize()
  s=pFit(s,w)
  monitor.setTextColor(col or colors.white)
  monitor.setCursorPos(math.floor((w-#s)/2)+1,y)
  monitor.write(s)
end

local function centerL(y,sp)
  local w=monitor.getSize()
  local full="" for i=1,#sp do full=full..sp[i][1] end
  full=pFit(full,w)
  local x=math.floor((w-#full)/2)+1
  local used=0
  for i=1,#sp do
    local t,c=sp[i][1],sp[i][2]
    if used+#t>#full then t=t:sub(1,#full-used) end
    monitor.setTextColor(c) monitor.setCursorPos(x,y) monitor.write(t)
    x=x+#t used=used+#t if used>=#full then break end
  end
end

local function drawH()
  local w=monitor.getSize()
  local base="(C) CrackInc"
  monitor.setCursorPos(math.floor((w-#base)/2)+1,3)
  monitor.setTextColor(colors.red) monitor.write("(C) ")
  monitor.setTextColor(colors.white) monitor.write("Crack")
  monitor.setTextColor(colors.red) monitor.write("Inc")
end

local function statusC(msg)
  if not msg.formed then return colors.red end
  local dmg=msg.damage or 0
  local cap=(msg.coolantant and msg.coolantant.rCapacity) or 0
  local amt=(msg.coolantant and msg.coolantant.amount) or 0
  local r=cap>0 and amt/cap or 0
  if dmg>=rMaxDmg or r<0.5 then return colors.red end
  if dmg>0 or r<0.75 then return colors.yellow end
  if not msg.status then return colors.yellow end
  return colors.green
end

modem.open(channel)

while true do
  local _,_,rchan,_,msg=os.pullEvent("modem_message")
  if rchan==channel and type(msg)=="table" and msg.type=="reactorStatus" then
    monitor.clear() drawH()
    local _,h=monitor.getSize() local midY=math.floor(h/2)
    local dmg=tostring(math.floor((msg.damage or 0)+0.5)).."%"
    local cool=((msg.coolantant and msg.coolantant.amount) or 0).."/"..((msg.coolantant and msg.coolantant.rCapacity) or 0)
    local br=tostring(msg.burnRate or 0)
    local segs={
      {{"Reactor: ",colors.white},{msg.status and "Online" or "Offline",msg.status and colors.green or colors.red}},
      {{"Formed: ",colors.white},{msg.formed and "True" or "False",msg.formed and colors.green or colors.red}},
      {{"Damage: ",colors.white},{dmg,colors.cyan}},
      {{"Coolant: ",colors.white},{cool,colors.cyan}},
      {{"Burn rate: ",colors.white},{br,colors.cyan}}
    }
    monitor.setTextColor(statusC(msg))
    for i=1,#segs do centerL(midY-2+(i-1),segs[i]) end
  end
end
