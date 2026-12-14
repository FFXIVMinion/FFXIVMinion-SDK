-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
InputApiExplorer = {}

-- This is the reviewed public compatibility set registered by LuaInputManager.
-- Values are read from Input.Id at runtime, so this addon never copies numeric IDs.
local inputIdNames = [[
NotFound=-1 CTRL OK CANCEL ESC MENU MENU_OPTION MENU_SCALE MENU_PAD_SCALE LEFT RIGHT UP DOWN PAGEUP PAGEDOWN TOP
BOTTOM TAB_NEXT TAB_PREV TAB_BOTH_NEXT TAB_BOTH_PREV DELETE HIDE COPY NUM_0 NUM_1 NUM_2 NUM_3 NUM_4 NUM_5 NUM_6 NUM_7
NUM_8 NUM_9 PAD_OK PAD_CANCEL PAD_ENTER MOUSE_OK MOUSE_CANCEL PAD_MOD PAD_MOUSE_L PAD_MOUSE_R PAD_HIDE OPTION OPTION_PAD HIDE_GUI HOTBAR_UP HOTBAR_DOWN
HOTBAR_SET_1 HOTBAR_SET_2 HOTBAR_SET_3 HOTBAR_SET_4 HOTBAR_SET_5 HOTBAR_SET_6 HOTBAR_SET_7 HOTBAR_SET_8 HOTBAR_SET_9 HOTBAR_SET_10 HOTBAR_1_1 HOTBAR_1_2 HOTBAR_1_3 HOTBAR_1_4 HOTBAR_1_5 HOTBAR_1_6
HOTBAR_1_7 HOTBAR_1_8 HOTBAR_1_9 HOTBAR_1_0 HOTBAR_1_A HOTBAR_1_B HOTBAR_2_1 HOTBAR_2_2 HOTBAR_2_3 HOTBAR_2_4 HOTBAR_2_5 HOTBAR_2_6 HOTBAR_2_7 HOTBAR_2_8 HOTBAR_2_9 HOTBAR_2_0
HOTBAR_2_A HOTBAR_2_B HOTBAR_3_1 HOTBAR_3_2 HOTBAR_3_3 HOTBAR_3_4 HOTBAR_3_5 HOTBAR_3_6 HOTBAR_3_7 HOTBAR_3_8 HOTBAR_3_9 HOTBAR_3_0 HOTBAR_3_A HOTBAR_3_B HOTBAR_4_1 HOTBAR_4_2
HOTBAR_4_3 HOTBAR_4_4 HOTBAR_4_5 HOTBAR_4_6 HOTBAR_4_7 HOTBAR_4_8 HOTBAR_4_9 HOTBAR_4_0 HOTBAR_4_A HOTBAR_4_B HOTBAR_5_1 HOTBAR_5_2 HOTBAR_5_3 HOTBAR_5_4 HOTBAR_5_5 HOTBAR_5_6
HOTBAR_5_7 HOTBAR_5_8 HOTBAR_5_9 HOTBAR_5_0 HOTBAR_5_A HOTBAR_5_B HOTBAR_6_1 HOTBAR_6_2 HOTBAR_6_3 HOTBAR_6_4 HOTBAR_6_5 HOTBAR_6_6 HOTBAR_6_7 HOTBAR_6_8 HOTBAR_6_9 HOTBAR_6_0
HOTBAR_6_A HOTBAR_6_B HOTBAR_7_1 HOTBAR_7_2 HOTBAR_7_3 HOTBAR_7_4 HOTBAR_7_5 HOTBAR_7_6 HOTBAR_7_7 HOTBAR_7_8 HOTBAR_7_9 HOTBAR_7_0 HOTBAR_7_A HOTBAR_7_B HOTBAR_8_1 HOTBAR_8_2
HOTBAR_8_3 HOTBAR_8_4 HOTBAR_8_5 HOTBAR_8_6 HOTBAR_8_7 HOTBAR_8_8 HOTBAR_8_9 HOTBAR_8_0 HOTBAR_8_A HOTBAR_8_B HOTBAR_9_1 HOTBAR_9_2 HOTBAR_9_3 HOTBAR_9_4 HOTBAR_9_5 HOTBAR_9_6
HOTBAR_9_7 HOTBAR_9_8 HOTBAR_9_9 HOTBAR_9_0 HOTBAR_9_A HOTBAR_9_B HOTBAR_10_1 HOTBAR_10_2 HOTBAR_10_3 HOTBAR_10_4 HOTBAR_10_5 HOTBAR_10_6 HOTBAR_10_7 HOTBAR_10_8 HOTBAR_10_9 HOTBAR_10_0
HOTBAR_10_A HOTBAR_10_B HOTBAR_EX_1 HOTBAR_EX_2 HOTBAR_EX_3 HOTBAR_EX_4 HOTBAR_EX_5 HOTBAR_EX_6 HOTBAR_EX_7 HOTBAR_EX_8 HOTBAR_EX_9 HOTBAR_EX_0 HOTBAR_EX_A HOTBAR_EX_B HOTBAR_CONTENTS_ACT_L HOTBAR_CONTENTS_ACT_R
HOT_PAD_LEFT_TRG HOT_PAD_RIGHT_TRG HOT_PAD_CHANGE HOT_PAD_LL HOT_PAD_LU HOT_PAD_LR HOT_PAD_LD HOT_PAD_RL HOT_PAD_RU HOT_PAD_RR HOT_PAD_RD HOT_PAD_LL_L HOT_PAD_LU_L HOT_PAD_LR_L HOT_PAD_LD_L HOT_PAD_RL_L
HOT_PAD_RU_L HOT_PAD_RR_L HOT_PAD_RD_L HOT_PAD_CONTENT HOT_PAD_LL_R HOT_PAD_LU_R HOT_PAD_LR_R HOT_PAD_LD_R HOT_PAD_RL_R HOT_PAD_RU_R HOT_PAD_RR_R HOT_PAD_RD_R HOT_PAD_TOPAGE1 HOT_PAD_TOPAGE2 HOT_PAD_TOPAGE3 HOT_PAD_TOPAGE4
HOT_PAD_TOPAGE5 HOT_PAD_TOPAGE6 HOT_PAD_TOPAGE7 HOT_PAD_TOPAGE8 MENU_MAIN=237 MENU_SYSTEM MENU_FISH MENU_SYSCONFIG MENU_CONFIG MENU_CONTENT MENU_SOCIAL MENU_ACTION MENU_FREECOM MENU_ACHIVE MENU_JOURNAL MENU_GATHER
MENU_LINKSHELL MENU_STATUS MENU_BAG MENU_CRAFT MENU_MAP MENU_EMOTE MENU_RETURN MENU_TELEPO MENU_MARK MENU_LAYOUT MENU_MACRO MENU_MONSTER MENU_ARMORY MENU_SUPPORT MENU_HOWTO MENU_KEYBIND
MENU_LOGCOLOR MENU_CONTENT_INFO MENU_BUDDY MENU_PADCUSTOMIZE MENU_FISH_GUIDE MENU_RECOMMEND_LIST MENU_PARTY_MEMBER MENU_PC_SEARCH MENU_FRIEND_LIST MENU_BLACK_LIST MENU_EVENT_BAG MENU_LFG MENU_CIRCLE_LIST MENU_CIRCLE_RECRUIT MENU_MCGUFFIN MENU_QUEST_REPLAY
CMD_CHAT CMD_COMMAND CMD_REPLY CMD_REPLY_REV CMD_SAY CMD_PARTY CMD_LINKSHELL CMD_LINKSHELL_REV CMD_LINKSHELL_1 CMD_LINKSHELL_2 CMD_LINKSHELL_3 CMD_LINKSHELL_4 CMD_LINKSHELL_5 CMD_LINKSHELL_6 CMD_LINKSHELL_7 CMD_LINKSHELL_8
CMD_SHOUT CMD_YELL CMD_FREECOM CMD_ALLIANCE CMD_BEGINNER CMD_REPLY_ALWAYS CMD_REPLY_REV_ALWAYS CMD_SAY_ALWAYS CMD_PARTY_ALWAYS CMD_LINKSHELL_ALWAYS CMD_LINKSHELL_REV_ALWAYS CMD_LINKSHELL_1_ALWAYS CMD_LINKSHELL_2_ALWAYS CMD_LINKSHELL_3_ALWAYS CMD_LINKSHELL_4_ALWAYS CMD_LINKSHELL_5_ALWAYS
CMD_LINKSHELL_6_ALWAYS CMD_LINKSHELL_7_ALWAYS CMD_LINKSHELL_8_ALWAYS CMD_SHOUT_ALWAYS CMD_YELL_ALWAYS CMD_FREECOM_ALWAYS CMD_ALLIANCE_ALWAYS CMD_BEGINNER_ALWAYS MOVE_FORE MOVE_BACK MOVE_LEFT MOVE_RIGHT MOVE_STRIFE_L MOVE_STRIFE_R MOVE_AND_STEER CAMERA_UP
CAMERA_DOWN CAMERA_LEFT CAMERA_RIGHT CAMERA_ZOOMIN CAMERA_ZOOMOUT CAMERA_ZOOMMODE CAMERA_MODE CAMERA_RESET CAMERA_SAVE CAMERA_LOAD CAMERA_MOUSE_OK CAMERA_MOUSE_CANCEL CAMERA_FOCUS CAMERA_FORWARD CAMERA_BACKWARD FACE
SWARD NOTARGET_SWORD ATTACK JUMP AUTORUN_KEY AUTORUN_PAD WALK REST CIRCLE_ALL CIRCLE_PC CIRCLE_PARTY CIRCLE_ENEMY TARGET=361 TARGET_LOCK TARGET_FOCUS TARGET_LEFT
TARGET_RIGHT TARGET_NEXT TARGET_PREV TARGET_LIST_UP TARGET_LIST_DOWN TARGET_TTOT=386 TARGET_LASTTARGET TARGET_LASTENEMY TARGET_LASTATTACKER TARGET_PET TARGET_SELECT TARGET_CLOSEST_ENEMY TARGET_CLOSEST_PC TARGET_CLOSEST_NPC TARGET_CLICK_FILTER TARGET_GROUND_POINT_RESET
TARGET_CLOSEST_ENEMY=392 JUMP=348 CAM_TILT_UP=430 CAM_TILT_DOWN MENU_HOUSING MENU_PVP_PROFILE CAMERA_LOOKING MOVE_DESCENT=448 MOVE_RETENTION MOVE_ANGLE_RISING MOVE_ANGLE_DESCENT MASTER_VOLUME_MUTE=459 GROUP_POSE=456 KEY_SCREENSHOT=554 AUTORUN_KEY=349 BUDDY_TARGET=473
PVPTEAM_CHAT=482 PVPTEAM_CHAT_ALWAYS CMD_CWLINKSHELL=487 CMD_CWLINKSHELL_ALWAYS CMD_CWLINKSHELL_REV=493 CMD_CWLINKSHELL_1 CMD_CWLINKSHELL_2 CMD_CWLINKSHELL_3 CMD_CWLINKSHELL_4 CMD_CWLINKSHELL_5 CMD_CWLINKSHELL_6 CMD_CWLINKSHELL_7 CMD_CWLINKSHELL_8 CMD_CWLINKSHELL_ALWAYS_REV CMD_CWLINKSHELL_1_ALWAYS CMD_CWLINKSHELL_2_ALWAYS
CMD_CWLINKSHELL_3_ALWAYS CMD_CWLINKSHELL_4_ALWAYS CMD_CWLINKSHELL_5_ALWAYS CMD_CWLINKSHELL_6_ALWAYS CMD_CWLINKSHELL_7_ALWAYS CMD_CWLINKSHELL_8_ALWAYS QUICK_PANEL=523 PAD_JUMPANDCANCELCAST=525 PAD_LOCKANDSWARD PAD_SWARD PAD_DISMOUNT=538 PAD_MAP=524 PAD_MAP_ZOOM=549 PAD_MAP_RESET PAD_MAP_MENU PAD_SCREENSHOT=555
VIRTUAL_PAD_L1=654 VIRTUAL_PAD_L2 VIRTUAL_PAD_L3 VIRTUAL_PAD_R1 VIRTUAL_PAD_R2 VIRTUAL_PAD_R3 VIRTUAL_PAD_UP VIRTUAL_PAD_DOWN VIRTUAL_PAD_LEFT VIRTUAL_PAD_RIGHT VIRTUAL_PAD_TRIANGLE VIRTUAL_PAD_CROSS VIRTUAL_PAD_SQUARE VIRTUAL_PAD_CIRCLE VIRTUAL_PAD_START VIRTUAL_PAD_SELECT
VIRTUAL_PAD_LSTICK_UP VIRTUAL_PAD_LSTICK_DOWN VIRTUAL_PAD_LSTICK_LEFT VIRTUAL_PAD_LSTICK_RIGHT VIRTUAL_PAD_RSTICK_UP VIRTUAL_PAD_RSTICK_DOWN VIRTUAL_PAD_RSTICK_LEFT VIRTUAL_PAD_RSTICK_RIGHT
]]

-- The names in list order, and their values for the id choice.
local inputIdLabels = {}
local inputIdValues = {}

local function makeInputIdChildren()
    local children = {}
    local seen = {}
    for encodedName in string.gmatch(inputIdNames, "%S+") do
        local name = string.match(encodedName, "^([^=]+)")
        if not seen[name] then
            seen[name] = true
            local value = Input.Id[name]
            assert(type(value) == "number", "Input.Id is missing " .. name)
            inputIdLabels[#inputIdLabels + 1] = name
            inputIdValues[#inputIdValues + 1] = value
            children[#children + 1] = {
                id = "Input.Id." .. name,
                name = name,
                kind = "integer constant",
                signature = "Input.Id." .. name .. ": integer",
                summary = "Game action: " .. name,
                returns = {
                    { name = "value", type = "integer", description = "The numeric ID this action uses." },
                },
                displayValue = tostring(value),
            }
        end
    end
    return children
end

local function makeMouseButton(name, value, meaning)
    return {
        id = "Input.MouseButton." .. name,
        name = name,
        kind = "integer constant",
        signature = "Input.MouseButton." .. name .. ": integer",
        summary = meaning,
        returns = {
            { name = "value", type = "integer", description = "Mouse event button value " .. tostring(value) .. "." },
        },
        displayValue = tostring(value),
    }
end

local function makeEvent(id, name, signature, summary, parameters)
    return {
        id = id,
        name = name,
        kind = "event",
        signature = signature,
        summary = summary,
        parameters = parameters,
        returns = {},
        liveKey = id,
        failure = "Events require a subscriber and may be dropped if the queue is full.",
    }
end

local integerId = {
    { name = "id", type = "integer", description = "A named game action from Input.Id." },
}
local inputGroup = {
    id = "Input",
    icon = Icons.Bolt,
    source = "FFXIVMinion.d.lua / Input",
    summary = "Read game input and send keys or clicks.",
    members = {
        {
            id = "Input.ClickAt",
            name = "ClickAt",
            kind = "function",
            signature = "Input.ClickAt(x: integer, y: integer, rightButton?: boolean, requestedFrames?: integer): boolean, string",
            summary = "Click a point in the game window.",
            parameters = {
                { name = "x", type = "integer", description = "X pixel in the game window." },
                { name = "y", type = "integer", description = "Y pixel in the game window." },
                { name = "rightButton", type = "boolean?", description = "True for right click; false for left." },
                { name = "requestedFrames", type = "integer?", description = "Click length in frames; defaults to 2." },
            },
            returns = {
                { name = "submitted", type = "boolean", description = "True when the click was accepted for delivery." },
                { name = "status", type = "string", description = "Submitted, Rejected (outside the window), Pending (click active) or Unavailable." },
            },
            action = "clickAt",
            command = true,
        },
        {
            id = "Input.Events",
            name = "Events",
            kind = "table",
            summary = "Keyboard and mouse events.",
            children = {
                makeEvent(
                    "Event.Input.KeyDown",
                    "KeyDown",
                    "Event.Input.KeyDown(virtualKey: integer, repeated: boolean)",
                    "Runs for a Windows key-down or system-key-down message, not while a runtime text field has focus.",
                    {
                        { name = "virtualKey", type = "integer", description = "Windows key code." },
                        { name = "repeated", type = "boolean", description = "True when the key was already down." },
                    }),
                makeEvent(
                    "Event.Input.KeyUp",
                    "KeyUp",
                    "Event.Input.KeyUp(virtualKey: integer)",
                    "Runs for a Windows key-up or system-key-up message after the key's KeyDown.",
                    {
                        { name = "virtualKey", type = "integer", description = "Windows key code." },
                    }),
                makeEvent(
                    "Event.Input.MouseButtonDown",
                    "MouseButtonDown",
                    "Event.Input.MouseButtonDown(button: integer, x: integer, y: integer, doubleClick: boolean)",
                    "Runs for a mouse-button down or double-click message.",
                    {
                        { name = "button", type = "integer", description = "One of the Input.MouseButton values." },
                        { name = "x", type = "integer", description = "Client-window X coordinate." },
                        { name = "y", type = "integer", description = "Client-window Y coordinate." },
                        { name = "doubleClick", type = "boolean", description = "True for a Windows double-click message." },
                    }),
                makeEvent(
                    "Event.Input.MouseButtonUp",
                    "MouseButtonUp",
                    "Event.Input.MouseButtonUp(button: integer, x: integer, y: integer)",
                    "Runs for a mouse-button up message.",
                    {
                        { name = "button", type = "integer", description = "One of the Input.MouseButton values." },
                        { name = "x", type = "integer", description = "Client-window X coordinate." },
                        { name = "y", type = "integer", description = "Client-window Y coordinate." },
                    }),
                makeEvent(
                    "Event.Input.MouseWheel",
                    "MouseWheel",
                    "Event.Input.MouseWheel(delta: integer, x: integer, y: integer, horizontal: boolean)",
                    "Runs for a vertical or horizontal Windows mouse-wheel message.",
                    {
                        { name = "delta", type = "integer", description = "Wheel change; usually 120 per notch." },
                        { name = "x", type = "integer", description = "Client-window X coordinate." },
                        { name = "y", type = "integer", description = "Client-window Y coordinate." },
                        { name = "horizontal", type = "boolean", description = "True for the horizontal wheel message." },
                    }),
            },
        },
        {
            id = "Input.Id",
            name = "Id",
            kind = "read-only table",
            signature = "Input.Id: table<string, integer>",
            summary = "Game action IDs, not keyboard keys.",
            children = makeInputIdChildren(),
        },
        {
            id = "Input.IsClicked",
            name = "IsClicked",
            kind = "function",
            signature = "Input.IsClicked(): boolean",
            summary = "True while ClickAt is active.",
            parameters = {},
            returns = {
                { name = "pending", type = "boolean", description = "True only while the click is still pending." },
            },
            liveKey = "clickPending",
        },
        {
            id = "Input.IsPressed",
            name = "IsPressed",
            kind = "function",
            signature = "Input.IsPressed(id: integer): boolean?",
            summary = "True while this action is pressed.",
            parameters = integerId,
            returns = {
                { name = "pressed", type = "boolean?", description = "True while pressed; nil when input is unavailable." },
            },
            failure = "Raises for an unknown ID.",
            liveKey = "inputPressed",
            action = "isPressed",
            role = "values",
        },
        {
            id = "Input.MouseButton",
            name = "MouseButton",
            kind = "table",
            signature = "Input.MouseButton: table<string, integer>",
            summary = "Mouse button codes.",
            children = {
                makeMouseButton("Left", Input.MouseButton.Left, "Left mouse button."),
                makeMouseButton("Right", Input.MouseButton.Right, "Right mouse button."),
                makeMouseButton("Middle", Input.MouseButton.Middle, "Middle mouse button."),
                makeMouseButton("X1", Input.MouseButton.X1, "First extra mouse button."),
                makeMouseButton("X2", Input.MouseButton.X2, "Second extra mouse button."),
            },
        },
        {
            id = "Input.Press",
            name = "Press",
            kind = "function",
            signature = "Input.Press(id: integer): boolean, string",
            summary = "Press the key bound to this action.",
            parameters = integerId,
            returns = {
                { name = "submitted", type = "boolean", description = "True if the press started or was extended." },
                { name = "status", type = "string", description = "Submitted, or Unavailable for an unknown action or missing key binding." },
            },
            sideEffect = "Releases the key after at least 100 ms. Press again to hold it longer.",
            action = "press",
            command = true,
        },
        {
            id = "Input.Release",
            name = "Release",
            kind = "function",
            signature = "Input.Release(id: integer): boolean, string",
            summary = "Release the key bound to this action.",
            parameters = integerId,
            returns = {
                { name = "submitted", type = "boolean", description = "True only when key-up was sent." },
                { name = "status", type = "string", description = "Submitted, or Unavailable for an unknown action, missing binding or no held key." },
            },
            action = "release",
            command = true,
        },
    },
}

ApiExplorerRegistry.Register(inputGroup)

---Seeds the group's own state. Input.Id is read, never copied.
function InputApiExplorer.Create(app, state)
    state.inputId = Input.Id.JUMP
    state.clickX = 0
    state.clickY = 0
    state.clickRight = false
    state.clickFrames = 2
    state.monitoring = false
    state.eventHandles = {}
end

---Applies values queued by the panel. The panel never writes state directly.
function InputApiExplorer.Apply(app, state, pending)
    if pending.inputId ~= nil then
        state.inputId = pending.inputId
    end
    if pending.clickX ~= nil then
        state.clickX = pending.clickX
    end
    if pending.clickY ~= nil then
        state.clickY = pending.clickY
    end
    if pending.clickRight ~= nil then
        state.clickRight = pending.clickRight
    end
    if pending.clickFrames ~= nil then
        state.clickFrames = math.max(2, math.min(120, pending.clickFrames))
    end
end

function InputApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Input" then
        return
    end
    local okPressed, pressed = app:CheckedCall("Input", "Input.IsPressed", Input.IsPressed, state.inputId)
    local okClicked, clicked = app:CheckedCall("Input", "Input.IsClicked", Input.IsClicked)

    app.live.inputPressed = okPressed and App.Display(pressed) or App.FormatResult(pressed)
    app.live.clickPending = okClicked and App.Display(clicked) or "Unavailable"
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("Input", "Event.Input", Event.Off, handle)
    end
    state.eventHandles = {}
    state.monitoring = false
end

-- Each payload goes to its event's live key, from the callback only.
local function startMonitoring(app, state)
    local subscriptions = {
        { Event.Input.KeyDown, function(virtualKey, repeated)
            app.live["Event.Input.KeyDown"] = "key=" .. tostring(virtualKey) .. ", repeated=" .. App.Display(repeated)
        end },
        { Event.Input.KeyUp, function(virtualKey)
            app.live["Event.Input.KeyUp"] = "key=" .. tostring(virtualKey)
        end },
        { Event.Input.MouseButtonDown, function(button, x, y, doubleClick)
            app.live["Event.Input.MouseButtonDown"] = "button=" .. tostring(button) .. ", x=" .. tostring(x) .. ", y=" .. tostring(y) ..
                ", double=" .. App.Display(doubleClick)
        end },
        { Event.Input.MouseButtonUp, function(button, x, y)
            app.live["Event.Input.MouseButtonUp"] = "button=" .. tostring(button) .. ", x=" .. tostring(x) .. ", y=" .. tostring(y)
        end },
        { Event.Input.MouseWheel, function(delta, x, y, horizontal)
            app.live["Event.Input.MouseWheel"] = "delta=" .. tostring(delta) .. ", x=" .. tostring(x) .. ", y=" .. tostring(y) ..
                ", horizontal=" .. App.Display(horizontal)
        end },
    }
    for _, subscription in ipairs(subscriptions) do
        local ok, handle = app:CheckedCall("Input", "Event.Input", Event.On, subscription[1], subscription[2])
        if not ok or not handle then
            stopMonitoring(app, state)
            return
        end
        state.eventHandles[#state.eventHandles + 1] = handle
    end
    state.monitoring = true
end

function InputApiExplorer.Execute(app, state, action)
    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
        return
    end
    local ok, result, status
    if action == "press" then
        ok, result, status = app:CheckedCall("Input", "Input.Press", Input.Press, state.inputId)
    elseif action == "release" then
        ok, result, status = app:CheckedCall("Input", "Input.Release", Input.Release, state.inputId)
    elseif action == "clickAt" then
        ok, result, status = app:CheckedCall("Input", "Input.ClickAt", Input.ClickAt, state.clickX, state.clickY, state.clickRight, state.clickFrames)
    elseif action == "isPressed" then
        ok, result = app:CheckedCall("Input", "Input.IsPressed", Input.IsPressed, state.inputId)
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Input", action, result, status) or App.FormatResult(result)
end

function InputApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

inputGroup.monitor = { action = "monitor", stateKey = "monitoring" }
local idInput = { { key = "inputId", label = "id", type = "choice", options = inputIdLabels, values = inputIdValues,
    tooltip = "A named game action from Input.Id" } }
inputGroup.inputs = {
    isPressed = idInput,
    press = idInput,
    release = idInput,
    clickAt = {
        { key = "clickX", label = "x", type = "int", tooltip = "X pixel in the game window" },
        { key = "clickY", label = "y", type = "int", tooltip = "Y pixel in the game window" },
        { key = "clickRight", label = "rightButton", type = "bool" },
        { key = "clickFrames", label = "requestedFrames", type = "int", tooltip = "2 to 120" },
    },
}

inputGroup.create = InputApiExplorer.Create
inputGroup.apply = InputApiExplorer.Apply
inputGroup.refresh = InputApiExplorer.Refresh
inputGroup.execute = InputApiExplorer.Execute
inputGroup.dispose = InputApiExplorer.Dispose
end
