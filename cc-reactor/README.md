# Funny reactor

## Reqs:
- 2 pc's from cc tweaked (rec advanced for color)
- 2 ender modems from cc tweaked
- 6 monitors arranged in a 2x3 grid (2 tall, 3 wide)  
  Larger monitors works; the pc will autoadjust anyway

## Setup:
1. In both `receiver.lua` and `reactor.lua`, update:
    ```lua
    local channel = CHANGEME
    ```
    Replace `CHANGEME` with a random 5 digit number  
    **FYI** Use the same number in both scripts

2. In `reactor.lua`, update:
    ```lua
    local rBurnRate = CHANGEME
    ```
    Replace `CHANGEME` with the max burn rate ur reactor can handle without blowing up

3. **Don't touch** the `sleeptime` or `maxdmg` values

## PROTIP:
- For turbo water, use the Extended ME IO Port w/ accelerator cards, inf water cells + me storage bus
