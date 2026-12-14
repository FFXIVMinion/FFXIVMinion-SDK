# Input

Input presses game input actions (Input.Id: JUMP, ESC, MOVE_FORE ...) through their first keyboard
binding, releases them, reads whether an action is pressed, and clicks at a screen point. These are
game input IDs, not Windows key codes. A press releases itself after at least 100 ms; key and mouse
events of the player arrive through `Event.Input`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Jump, hold a key and click

Functions that jump once, hold forward and release it, and click a client-area point.

Changes game state. Uses `Input.Press`, `Input.Release`, `Input.ClickAt`, `Input.IsClicked`.

```lua
local function Jump()
    return Input.Press(Input.Id.JUMP) -- released by itself after at least 100 ms
end

local function HoldForward(hold)
    if hold then
        return Input.Press(Input.Id.MOVE_FORE)
    end
    return Input.Release(Input.Id.MOVE_FORE)
end

-- Client-area pixels; one click at a time.
local function ClickAt(x, y)
    if Input.IsClicked() then
        return false, "a click is running"
    end
    return Input.ClickAt(x, y, false, 2)
end
```

### Read whether game actions are pressed

Whether jump and forward movement are pressed now, and whether a synthetic click runs.

Read-only; needs a character in game. Uses `Input.IsPressed`, `Input.IsClicked`.

```lua
log(string.format("Input: jump %s, forward %s, synthetic click %s", tostring(Input.IsPressed(Input.Id.JUMP)),
    tostring(Input.IsPressed(Input.Id.MOVE_FORE)), tostring(Input.IsClicked())))
```

## Shown in recipes

- `Input.IsPressed(id)`: Returns whether the game currently reports an input action as pressed. See recipe "Read whether game actions are pressed".
- `Input.Press(id)`: Presses the first configured keyboard binding for a game input action. See recipe "Jump, hold a key and click".
- `Input.Release(id)`: Releases the first configured keyboard binding for a game input action. See recipe "Jump, hold a key and click".
- `Input.ClickAt(x, y, rightButton, requestedFrames)`: Starts one synthetic left or right mouse click at client-area coordinates. See recipe "Jump, hold a key and click".
- `Input.IsClicked()`: Returns whether a synthetic click started by Input.ClickAt is still between its button-down and button-up messages. See recipe "Jump, hold a key and click".
