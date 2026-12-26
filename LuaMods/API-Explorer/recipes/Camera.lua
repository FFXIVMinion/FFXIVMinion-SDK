-- Camera, Cutscene, Input, Alerts, Waymarks, Markers, System and Gearsets
-- recipes, for the Recipes sections and the generated api-examples files.
-- Changes (camera, keys, markers, settings, gear) are functions you call.
do
ApiExplorerRegistry.AddRecipes("Camera", [[
Camera reads and sets the gameplay camera: zoom distance, field of view and direction (heading
and pitch) with their limits and the control mode. `Camera.SetDirection` works only with standard
controls (ControlMode.ThirdPersonFixed); the native follower already keeps the camera behind the
player while it walks a path.]], {
    {
        id = "CameraView",
        title = "Read the camera",
        summary = "Zoom, field of view and direction with their limits and the control mode.",
        uses = { "Camera.GetZoom", "Camera.GetFoV", "Camera.GetDirection" },
        safe = true,
        needs = "character",
        expect = "^Camera: zoom %d",
        example = [[
local zoom, minZoom, maxZoom = Camera.GetZoom()
local fov = Camera.GetFoV()
local heading, pitch, mode = Camera.GetDirection()
log(string.format("Camera: zoom %.1f (%.1f to %.1f), FoV %.2f, heading %.0f degrees, pitch %.0f, mode %s", zoom or 0,
    minZoom or 0, maxZoom or 0, fov or 0, math.deg(heading or 0), math.deg(pitch or 0), tostring(mode)))]],
    },
    {
        id = "PointCamera",
        title = "Turn the camera toward a point",
        summary = "A function that turns the camera to look at a world point and zooms out, with standard controls only.",
        uses = { "Camera.GetDirection", "Camera.SetDirection", "Camera.GetZoom", "Camera.SetZoom" },
        example = [[
local function LookAt(x, z)
    local _, pitch, mode = Camera.GetDirection()
    if mode ~= Camera.ControlMode.ThirdPersonFixed then
        return false, "needs standard controls"
    end
    local px, _, pz = Entities.GetPlayer():GetPosition()
    local heading = math.atan2(x - px, z - pz) + math.pi -- heading points from you to the camera, opposite the view
    Camera.SetDirection(heading, pitch)
    local _, _, maxZoom = Camera.GetZoom()
    return Camera.SetZoom(maxZoom) -- the game eases toward it
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Cutscene", [[
Cutscene tells whether a movie or an event scene plays, whether a duty's cutscene can be skipped,
and skips one step at a time (`Cutscene.Skip`: answers "Skip cutscene?" or presses Escape after
2.5 seconds). Call Skip once per update while `Cutscene.IsPlaying()` returns a kind.]], {
    {
        id = "CutsceneState",
        title = "Tell whether a cutscene plays",
        summary = "What plays now and whether Sastasha's cutscene can be skipped.",
        uses = { "Cutscene.IsPlaying", "Cutscene.GetDutyCutscene" },
        safe = true,
        needs = "character",
        expect = "^Cutscene: ",
        example = [[
local SASTASHA = 4 -- ContentFinderCondition row 4
local cutsceneId, skippable = Cutscene.GetDutyCutscene(SASTASHA)
log(string.format("Cutscene: %s now; Sastasha's %s, skippable %s", Cutscene.IsPlaying() or "none", tostring(cutsceneId),
    tostring(skippable)))]],
    },
    {
        id = "SkipCutscenes",
        title = "Skip cutscenes",
        summary = "A step to call every update that skips whatever plays.",
        uses = { "Cutscene.IsPlaying", "Cutscene.Skip" },
        example = [[
local function SkipStep()
    if not Cutscene.IsPlaying() then
        return false
    end
    return Cutscene.Skip() -- one step: Yes to "Skip cutscene?", else Escape when allowed
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Input", [[
Input presses game input actions (Input.Id: JUMP, ESC, MOVE_FORE ...) through their first keyboard
binding, releases them, reads whether an action is pressed, and clicks at a screen point. These are
game input IDs, not Windows key codes. A press releases itself after at least 100 ms; key and mouse
events of the player arrive through `Event.Input`.]], {
    {
        id = "InputState",
        title = "Read whether game actions are pressed",
        summary = "Whether jump and forward movement are pressed now, and whether a synthetic click runs.",
        uses = { "Input.IsPressed", "Input.IsClicked" },
        safe = true,
        needs = "character",
        expect = "^Input: jump %a+",
        example = [[
log(string.format("Input: jump %s, forward %s, synthetic click %s", tostring(Input.IsPressed(Input.Id.JUMP)),
    tostring(Input.IsPressed(Input.Id.MOVE_FORE)), tostring(Input.IsClicked())))]],
    },
    {
        id = "PressKeys",
        title = "Jump, hold a key and click",
        summary = "Functions that jump once, hold forward and release it, and click a client-area point.",
        uses = { "Input.Press", "Input.Release", "Input.ClickAt", "Input.IsClicked" },
        example = [[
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
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Alerts", [[
Alerts shows short messages over the game in the runtime's own alert area (info, success,
warning, error), optionally sticky until the player closes them, and plays game UI sounds. Each
addon has its own alerts; they go away when it unloads.]], {
    {
        id = "Notify",
        title = "Tell the player something",
        summary = "Functions that show a warning with a sound, a sticky error, close one alert, and clear all of the addon's alerts.",
        uses = { "Alerts.Show", "Alerts.PlaySound", "Alerts.Dismiss", "Alerts.Clear" },
        example = [[
local lastAlert

local function Warn(text)
    Alerts.PlaySound(37) -- <se.1>
    lastAlert = Alerts.Show(text, Alerts.Severity.Warning, 6)
    return lastAlert
end

-- Stays until the player clicks its X; shows the time and a copy button.
local function ReportFailure(text)
    return Alerts.Show(text, Alerts.Severity.Error, nil, true)
end

local function CloseLast()
    return lastAlert and Alerts.Dismiss(lastAlert)
end

local function CloseAll()
    Alerts.Clear()
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Waymarks", [[
Waymarks reads and places the field markers A, B, C, D and 1 to 4 (marker numbers 1 to 8 in that
order), alone or all at once as a preset, and reads and places the presets saved in the game's
Waymark window. The game allows presets only in some content (result 6: not here).]], {
    {
        id = "ReadWaymarks",
        title = "Read the placed waymarks and saved presets",
        summary = "Each placed marker with its position, and the saved presets with their duty.",
        uses = { "Waymarks.Get", "Waymarks.GetSavedPresets" },
        safe = true,
        needs = "character",
        expect = "^Waymarks: %d+ placed",
        example = [[
local placed = {}
for marker = 1, Waymarks.Count do
    local active, x, _, z = Waymarks.Get(marker)
    if active then
        placed[#placed + 1] = string.format("%s at %.0f, %.0f", Waymarks.Names[marker], x, z)
    end
end
local presets = Waymarks.GetSavedPresets() or {}
log(string.format("Waymarks: %d placed %s; %d saved presets%s", #placed, table.concat(placed, ", "), #presets,
    presets[1] and (", first for duty " .. presets[1].contentFinderConditionId) or ""))]],
    },
    {
        id = "PlaceWaymarks",
        title = "Mark a spot and place a preset",
        summary = "Functions that put marker A at your feet, place A and B as a preset, place a saved preset, clear one and clear all.",
        uses = { "Waymarks.Place", "Waymarks.PlacePreset", "Waymarks.PlaceSavedPreset", "Waymarks.Clear", "Waymarks.ClearAll" },
        example = [[
local function MarkHere()
    local x, y, z = Entities.GetPlayer():GetPosition()
    return Waymarks.Place(1, x, y, z) -- 1 is A
end

-- Missing numbers are removed; result 6 means presets are not allowed here.
local function PlaceTwo(a, b)
    return Waymarks.PlacePreset({ [1] = a, [2] = b })
end

local function PlaceSaved(slot)
    return Waymarks.PlaceSavedPreset(slot) -- only in the duty it was saved for
end

local function ClearMarks(marker)
    if marker then
        return Waymarks.Clear(marker)
    end
    return Waymarks.ClearAll()
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Markers", [[
Markers reads and sets the target signs (attack 1 to 8, bind, ignore, shapes) on objects: which
object carries a sign slot, and which slot an object carries. Slot names are in `Markers.Names`.]], {
    {
        id = "ReadSigns",
        title = "Read the target signs",
        summary = "Each used sign with the object that carries it, and the sign on your target.",
        uses = { "Markers.Get", "Markers.FindSlot" },
        safe = true,
        needs = "character",
        expect = "^Signs: %d+ used",
        example = [[
local used = {}
for slot = 1, Markers.Count do
    local objectId = Markers.Get(slot)
    if objectId then
        local entity = Entities.Get(objectId)
        used[#used + 1] = string.format("%s on %s", Markers.Names[slot] or slot, entity and entity.Name or tostring(objectId))
    end
end
local target = Target.Get()
local slot = target and Markers.FindSlot(target.ObjectId)
log(string.format("Signs: %d used %s; target sign %s", #used, table.concat(used, ", "),
    tostring(slot and Markers.Names[slot])))]],
    },
    {
        id = "MarkKillOrder",
        title = "Number the enemies that fight you",
        summary = "A function that puts Attack1 to Attack5 on the enemies of your enmity list, for your party to follow.",
        uses = { "Markers.Set", "Markers.Clear" },
        example = [[
local function MarkKillOrder()
    for slot = 1, 5 do
        local enemyId = Entities.PlayerEnmity:GetAt(slot)
        if enemyId then
            Markers.Set(slot, enemyId)
        elseif Markers.Get(slot) then
            Markers.Clear(slot)
        end
    end
end]],
    },
})

ApiExplorerRegistry.AddRecipes("System", [[
System.Config reads and changes the game's own settings (SystemConfig): by name or position, with
type, default and range. It works before login. `System.Config.Set` goes through the game's setter,
which checks the limits and notifies the game.]], {
    {
        id = "ReadSettings",
        title = "Read game settings",
        summary = "The first settings with their type and value, a number setting's default and range, and a read by name.",
        uses = { "System.Config.Iterate", "System.Config.GetEntry", "System.Config.Get", "Api.ConfigEntry:GetLimits" },
        safe = true,
        expect = "^Settings: [1-9]%d*",
        example = [[
local count, firstNumber = 0, nil
for _, entry in System.Config.Iterate() do
    count = count + 1
    if not firstNumber and entry:GetLimits() ~= nil then
        firstNumber = entry
    end
end
log(string.format("Settings: %d", count))
if firstNumber then
    local default, minimum, maximum = firstNumber:GetLimits()
    local byName = System.Config.GetEntry(firstNumber.Name)
    log(string.format("%s = %s (type %s, default %s, %s to %s), same entry %s", firstNumber.Name,
        tostring(System.Config.Get(firstNumber.Name)), tostring(firstNumber.Type), tostring(default), tostring(minimum),
        tostring(maximum), tostring(byName and byName.Index == firstNumber.Index)))
end]],
    },
    {
        id = "ChangeSetting",
        title = "Change a game setting",
        summary = "A function that sets a number or switch setting within its range.",
        uses = { "System.Config.GetEntry", "Api.ConfigEntry:GetLimits", "System.Config.Set" },
        example = [[
local function SetSetting(name, value)
    local entry = System.Config.GetEntry(name)
    if not entry then
        return false, "unknown setting"
    end
    local _, minimum, maximum = entry:GetLimits()
    if type(value) == "number" and minimum and (value < minimum or value > maximum) then
        return false, "out of range"
    end
    return System.Config.Set(name, value) -- true and false become 1 and 0
end]],
    },
})

ApiExplorerRegistry.AddRecipes("System", [[
Gearsets reads the saved gearsets (name, job, item level and the item in each equipment position)
and the equipped one, equips a gearset with its glamour plate, and saves the worn gear into one.
Gearset numbers are the game's, 1 to `Gearsets.Capacity`.]], {
    {
        id = "ReadGearsets",
        title = "List the saved gearsets",
        summary = "Each saved gearset with job and item level, the equipped one, and its main hand.",
        uses = { "Gearsets.Get", "Gearsets.GetCurrent", "Api.Gearset:GetItem" },
        safe = true,
        needs = "character",
        expect = "^Gearsets: %d+ saved",
        example = [[
local saved = {}
for number = 1, Gearsets.Capacity do
    local gearset = Gearsets.Get(number)
    if gearset then
        saved[#saved + 1] = string.format("%d %s (job %s, item level %s)", number, tostring(gearset.Name),
            tostring(gearset.ClassJobId), tostring(gearset.ItemLevel))
    end
end
local current = Gearsets.GetCurrent()
local mainHand = current and current:GetItem(1) -- position 1: main hand
log(string.format("Gearsets: %d saved, equipped %s with main hand %s; %s", #saved, tostring(current and current.Index),
    tostring(mainHand and Items.GetItemName(mainHand)), table.concat(saved, "; ")))]],
    },
    {
        id = "SwitchGear",
        title = "Change job by gearset",
        summary = "Functions that equip the first gearset of a job and save the worn gear into the current set.",
        uses = { "Gearsets.Get", "Gearsets.Equip", "Gearsets.GetCurrent", "Gearsets.Update" },
        example = [[
local function EquipJob(classJobId)
    for number = 1, Gearsets.Capacity do
        local gearset = Gearsets.Get(number)
        if gearset and gearset.ClassJobId == classJobId then
            return Gearsets.Equip(number) -- with its linked glamour plate
        end
    end
    return false, "no gearset for the job"
end

local function SaveWornGear()
    local current = Gearsets.GetCurrent()
    if not current then
        return false, "no gearset equipped"
    end
    return Gearsets.Update(current.Index)
end]],
    },
}, "Gearsets")
end
