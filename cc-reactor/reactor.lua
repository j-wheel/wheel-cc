term.clear()
local modem = peripheral.find("modem")
local rMaxDmg = 10
local sleepT = 2

local rBurnRate = CHANGME
local channel = CHANGME

modem.open(channel)

local wStatus,LC="",colors.white

local function awaitReactor()
  while true do
    reactor=peripheral.find("fissionReactorLogicAdapter")
    if reactor and reactor.isFormed and reactor.getDamagePercent and reactor.getStatus then return end
    os.sleep(5)
  end
end

local function isFormed() return reactor and reactor.isFormed and reactor.isFormed() end

local function pFit(s,w) s=tostring(s) return #s>w and s:sub(1,w) or s end

local function centerWL(y,s,col)
  local w=term.getSize()
  s=pFit(s,w)
  term.setTextColor(col or colors.white)
  term.setCursorPos(math.floor((w-#s)/2)+1,y)
  term.write(s)
end

local function centerL(y,sp)
  local w=term.getSize()
  local pFull="" for i=1,#sp do pFull=pFull..sp[i][1] end
  pFull=pFit(pFull,w)
  local x=math.floor((w-#pFull)/2)+1
  local u=0
  for i=1,#sp do
    local t,c=sp[i][1],sp[i][2]
    if u+#t>#pFull then t=t:sub(1,#pFull-u) end
    term.setTextColor(c) term.setCursorPos(x,y) term.write(t)
    x=x+#t u=u+#t if u>=#pFull then break end
  end
end

local function drawH()
  local w=term.getSize()
  local crack="(C) CrackInc"
  term.setCursorPos(math.floor((w-#crack)/2)+1,3)
  term.setTextColor(colors.red) term.write("(C) ")
  term.setTextColor(colors.white) term.write("Crack")
  term.setTextColor(colors.red) term.write("Inc")
end

local function statusC()
  if not isFormed() then return colors.red end
  local rDmg=reactor.getDamagePercent() or 0
  local rCap=reactor.getCoolantCapacity() or 0
  local rAmt=(reactor.getCoolant() or {}).amount or 0
  local r=rCap>0 and rAmt/rCap or 0
  if rDmg>=rMaxDmg or r<0.5 then return colors.red end
  if rDmg>0 or r<0.75 then return colors.yellow end
  if not reactor.getStatus() then return colors.yellow end
  return colors.green
end

local function scramReactor()
  awaitReactor()
  if reactor.getStatus() then
    reactor.setBurnRate(0) reactor.scram()
    wStatus,LC="Reactor scrammed; burn rate set to 0",colors.red
  else
    wStatus,LC="Reactor already scrammed or inactive",colors.yellow
  end
end

local function getSafety()
  awaitReactor()
  if not isFormed() then return false end
  local rDmg=reactor.getDamagePercent() or 0
  local rCap=reactor.getCoolantCapacity() or 0
  local rAmt=(reactor.getCoolant() or {}).amount or 0
  if rDmg>=rMaxDmg then return false end
  if rCap>0 and rAmt<rCap/2 then return false end
  return true
end

local function runReactor()
  awaitReactor()
  if (reactor.getDamagePercent() or 0)==0 then
    reactor.activate() wStatus,LC="Reactor activated",colors.green
  else
    wStatus,LC="Activation failed; damage too high",colors.red
  end
end

local function setBurnRate()
  awaitReactor()
  if reactor.getStatus() then
    reactor.setBurnRate(rBurnRate)
  end
end

while true do
  awaitReactor()
  if not getSafety() then scramReactor()
  else
    if not reactor.getStatus() then runReactor() end
    setBurnRate()
  end

  local coolant=reactor.getCoolant()
  local coolantAmt=(coolant and coolant.amount) or 0
  local coolantCap=reactor.getCoolantCapacity() or 0

  modem.transmit(channel,channel,{
    type="reactorStatus",
    status=reactor.getStatus(),
    formed=isFormed(),
    damage=reactor.getDamagePercent(),
    burnRate=reactor.getBurnRate(),
    coolantant={amount=coolantAmt,rCapacity=coolantCap}
  })

  term.clear() drawH()
  local _,h=term.getSize() local midY=math.floor(h/2)

  local sp={}
  local t={
    function() local on=reactor.getStatus()
      sp[1]={{"Reactor: ",colors.white},{on and "Online" or "Offline",on and colors.green or colors.red}} end,
    function() local f=isFormed()
      sp[2]={{"Formed: ",colors.white},{f and "True" or "False",f and colors.green or colors.red}} end,
    function() local rDmg=tostring(math.floor((reactor.getDamagePercent() or 0)+0.5)).."%"
      sp[3]={{"Damage: ",colors.white},{rDmg,colors.cyan}} end,
    function() local c=tostring(coolantAmt).."/"..tostring(coolantCap)
      sp[4]={{"Coolant: ",colors.white},{c,colors.cyan}} end,
    function() local br=tostring(reactor.getBurnRate() or 0)
      sp[5]={{"Burn rate: ",colors.white},{br,colors.cyan}} end
  }
  parallel.waitForAll(table.unpack(t))

  term.setTextColor(statusC())
  for i=1,#sp do centerL(midY-2+(i-1),sp[i]) end
  if #wStatus>0 then centerWL(midY+4,wStatus,LC) wStatus="" end

  os.sleep(sleepT)
end
