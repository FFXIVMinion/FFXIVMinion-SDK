---@meta

-- FFXIVMinion Lua addon SDK -- graphical interface
--
-- Companion to FFXIVMinion.d.lua. This file declares the Dear ImGui api, like window, widget and
-- also the c++ managed general sidebar-panel surface an addon uses to draw its own interface. 
-- It is editor input only: addons must never load or execute it, and it must never be added
-- to a module.def file list.

-- Bindings and enums describe Dear ImGui 1.91.5. Flags in a *Flags table combine
-- with bit.bor; the non-flag tables are single choices. Style push calls are a
-- stack: every Push* needs its matching Pop*, and an unbalanced stack corrupts
-- every later widget in the frame.
--
-- Enum, index, count and flag arguments are checked before ImGui runs: a value
-- outside its enum, a count past the stack or table, or a flag combination ImGui
-- forbids raises a Lua error that names the function and the allowed values.

---Options accepted by RegisterSidebarPanel. Every field is optional; an absent
---field keeps the default listed here.
---@class Api.GUI.SidebarPanelOptions
---@field id? string # Panel identity. Defaults to the addon name, which is also the sidebar entry the addon owns. IDs starting with "__" are reserved for built-in windows.
---@field title? string # Sidebar entry label. Defaults to the addon name.
---@field tooltip? string # Hover text. Defaults to the addon name. A first line equal to the title is not repeated.
---@field icon? string # Glyph from Icons used as the entry icon, also in menus. Without any picture the entry shows the first letters of the title on a colored tile.
---@field iconId? integer # Game icon drawn instead of the glyph on the strip and in the Window Manager, 1 to 1999999. The glyph shows while it loads. Bad values raise.
---@field image? string # A PNG file of the addon drawn instead of `iconId` and the glyph, as in Api.Modes.Look: its path in the addon folder, at most 512 KiB and 128 x 128 pixels, best 64 x 64. A missing, bad or too large file raises.
---@field color? string|integer # The glyph's color: an IconColors name ("teal") or 0xAARRGGBB, alpha ignored. Does not change a game icon or an image. Bad values raise.
---@field sortOrder? integer # Order in the All windows list. Defaults to 0. The user orders pinned entries on the strip.
---@field visible? boolean # Show the panel immediately. Defaults to false.

---A native sidebar panel owned by one addon. Closing the window hides it;
---activation stays with the Profile/Addon Manager. A panel that was shown when
---its addon unloaded or Lua reloaded is shown again when the same id registers
---later in the same game session.
---@class Api.GUI.SidebarPanel

---Registers the calling addon's sidebar panel. One addon may own several panels
---by passing distinct `id` values. A panel is listed under the sidebar's "All
---windows" and is on the strip only after the player pins it; an addon cannot
---pin. A bot mode's windows open from its section's tool row
---(`Api.Modes.SectionTool`, `panel = id`).
---@param options Api.GUI.SidebarPanelOptions
---@return boolean registered # False when no sidebar exists, the addon name is unavailable, the id is invalid or reserved, or the panel id already belongs to another addon.
function RegisterSidebarPanel(options) end

---Removes a panel this addon registered.
---@param id? string # Panel identity. Defaults to the addon name.
---@return boolean removed # False when the panel is unknown or owned by another addon.
function UnregisterSidebarPanel(id) end

---Reports whether a panel this addon owns is currently shown.
---@param id? string # Panel identity. Defaults to the addon name.
---@return boolean visible # False when the panel is unknown or owned by another addon.
function IsSidebarPanelVisible(id) end

---Shows or hides a panel this addon owns. This is a view state only: it never
---loads, unloads or restarts the addon.
---@param id string # Panel identity. Unlike the other panel calls this one has no default; pass the addon name for the default panel.
---@param visible boolean
---@return boolean changed # False when the panel is unknown or owned by another addon.
function SetSidebarPanelVisible(id, visible) end

---Inverts the visibility of a panel this addon owns.
---@param id? string # Panel identity. Defaults to the addon name.
---@return boolean toggled # False when the panel is unknown or owned by another addon.
function ToggleSidebarPanel(id) end

-- ============================================================================
-- A SIDEBAR PANEL: a window with one saved setting
-- ============================================================================
-- The addon draws its own window in OnRender while the panel is visible; the
-- sidebar entry shows and hides it. Settings is the LocalDB helper from
-- "SETTINGS THAT SURVIVE RELOADS" in FFXIVMinion.d.lua. Measure sizes from
-- GUI.GetFrameHeight, so the window fits every font size.
--   -- A window in the sidebar with one saved setting (uses Settings from settings.lua).
--   local showPosition = true
--
--   function OnLoad()
--       Settings.Open()
--       showPosition = Settings.Get("showPosition", "true") == "true"
--       -- The default panel id is the addon name; the player opens it from the sidebar.
--       RegisterSidebarPanel({ title = "Position", tooltip = "Where the player stands", icon = Icons.Map })
--   end
--
--   local function DrawBody()
--       local changed
--       showPosition, changed = GUI.Checkbox("Show position", showPosition)
--       if changed then
--           Settings.Set("showPosition", showPosition)
--       end
--       GUI.Separator()
--       local player = Entities.GetPlayer()
--       local x, y, z
--       if player then
--           x, y, z = player:GetPosition()
--       end
--       if not showPosition then
--           GUI.TextDisabled("Hidden")
--       elseif x then
--           GUI.Text(string.format("%.1f, %.1f, %.1f", x, y, z))
--       else
--           GUI.TextDisabled("No player")
--       end
--   end
--
--   function OnRender()
--       if not IsSidebarPanelVisible() then
--           return                          -- hidden: draw nothing
--       end
--       local frame = GUI.GetFrameHeight()
--       GUI.SetNextWindowSize(frame * 14, frame * 6, ImGuiCond.FirstUseEver)
--       -- With a close button GUI.Begin returns open, visible. Closed: the binding
--       -- already ended the window, so only hide the panel. Otherwise End() once.
--       local open, visible = GUI.Begin("Position###" .. _ADDON, true)
--       if not open then
--           SetSidebarPanelVisible(_ADDON, false)
--           return
--       end
--       if visible then
--           DrawBody()
--       end
--       GUI.End()
--   end
-- ============================================================================

---The window, widget and utility functions an addon draws with. Every entry
---mirrors the same Dear ImGui 1.91.5 call; the per-function notes below state
---what the binding forwards to. Style pushes are a stack and an unbalanced one
---corrupts every later widget in the frame.
---@class Api.GUI
---@type Api.GUI
GUI = {}

-- GUI additions registered by LuaImGuiManager (not part of the sol2 bindings).

---Texture handles returned by GetIconTexture and GetIconTextureEx, and accepted
---by Image and ImageButton.
---@class Api.GUI.IconTexture

---Style-variable indices accepted by PushStyleVar and PopStyleVar. Scalar
---variables take one value and the two-component ones take two; the wrong
---variant raises an error.
---@param index integer # A value from ImGuiStyleVar.
---@param value number # Scalar style variable, or the x component of a two-component one.
---@overload fun(index: integer, valueX: number, valueY: number)
function GUI.PushStyleVar(index, value) end

---Pops pushed style variables. Every PushStyleVar needs a matching pop. A
---count above the number pushed raises an error.
---@overload fun(count: integer)
function GUI.PopStyleVar() end

---Draws a rectangle on the foreground draw list, over every open window.
---@param x number # Client-area x of the top-left corner.
---@param y number # Client-area y of the top-left corner.
---@param width number
---@param height number
---@param red number # 0 to 1.
---@param green number # 0 to 1.
---@param blue number # 0 to 1.
---@param alpha number # 0 to 1.
---@param thickness? number # Border thickness in pixels. Defaults to 1.5.
function GUI.DrawForegroundRect(x, y, width, height, red, green, blue, alpha, thickness) end

---Draws text on the foreground draw list, over every open window.
---@param x number # Client-area x of the text's top-left corner.
---@param y number # Client-area y of the text's top-left corner.
---@param text string
---@param red number # 0 to 1.
---@param green number # 0 to 1.
---@param blue number # 0 to 1.
---@param alpha number # 0 to 1.
function GUI.DrawForegroundText(x, y, text, red, green, blue, alpha) end

-- Window drawing. These draw into the current window between GUI.Begin and
-- GUI.End, for custom widgets such as switches, chips, status dots or a
-- timeline; outside a window they raise. Positions are screen coordinates as
-- returned by GUI.GetCursorScreenPos and GUI.GetItemRectMin. Colors are
-- 0xAARRGGBB integers, the format of Overlay.Color. Sizes raise when negative
-- or too large: rounding up to 256, thickness up to 32, radius up to 4096.
-- Pair them with GUI.InvisibleButton to make the drawing clickable.

---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@param color integer # 0xAARRGGBB.
---@param rounding? number # Corner radius in pixels. Default 0.
function GUI.DrawRectFilled(x1, y1, x2, y2, color, rounding) end

---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@param color integer # 0xAARRGGBB.
---@param rounding? number # Default 0.
---@param thickness? number # Default 1.
function GUI.DrawRect(x1, y1, x2, y2, color, rounding, thickness) end

---@param x number
---@param y number
---@param radius number
---@param color integer # 0xAARRGGBB.
function GUI.DrawCircleFilled(x, y, radius, color) end

---@param x number
---@param y number
---@param radius number
---@param color integer # 0xAARRGGBB.
---@param thickness? number # Default 1.
function GUI.DrawCircle(x, y, radius, color, thickness) end

---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@param color integer # 0xAARRGGBB.
---@param thickness? number # Default 1.
function GUI.DrawLine(x1, y1, x2, y2, color, thickness) end

---Draws text in the current font at a position. Raises above 1024 bytes.
---@param x number
---@param y number
---@param color integer # 0xAARRGGBB.
---@param text string
function GUI.DrawText(x, y, color, text) end

---Draws one line of text centered in a box by the ink of its glyphs, not by
---its line box. Use it for icons: Font Awesome glyphs are merged smaller than
---the text line, so centering by GUI.CalcTextSize draws them high and to the
---left. Raises above 1024 bytes.
---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@param color integer # 0xAARRGGBB.
---@param text string
function GUI.DrawTextCentered(x1, y1, x2, y2, color, text) end

---Draws a texture from GUI.GetIconTexture stretched into a rectangle, with
---rounded corners. Draws nothing while the icon is not loaded.
---@param textureHandle lightuserdata
---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@param rounding? number # Default 0.
function GUI.DrawImage(textureHandle, x1, y1, x2, y2, rounding) end

---Returns a stable handle for a game icon. The handle survives a graphics
---device reset; Image and ImageButton resolve the current texture just before
---drawing, so a handle may be cached for the addon's lifetime. A new icon may
---draw nothing for a few frames while many icons load.
---@param iconId integer # Game icon id, as used by game sheets.
---@param forceRefresh? boolean # Reload the icon from game data even when it is cached. Defaults to false.
---@return Api.GUI.IconTexture? texture # Nil when the icon is unknown or the texture manager is unavailable.
function GUI.GetIconTexture(iconId, forceRefresh) end

---Returns a handle for a game icon with an explicit language and resolution.
---@param iconId integer # Game icon id, as used by game sheets.
---@param language integer # Language code for the icon variant.
---@param highResolution? boolean # Prefer the high-resolution variant. Defaults to true.
---@param forceRefresh? boolean # Reload the icon from game data even when it is cached. Defaults to false.
---@return Api.GUI.IconTexture? texture # Nil when the icon is unknown or the texture manager is unavailable.
function GUI.GetIconTextureEx(iconId, language, highResolution, forceRefresh) end

---Draws an icon handle. Uses the icon's own size when width and height are omitted.
---@param textureHandle Api.GUI.IconTexture
---@param width? number # Defaults to the icon's width.
---@param height? number # Defaults to the icon's height.
function GUI.Image(textureHandle, width, height) end

---Draws a clickable icon handle.
---@param id string # Widget identity.
---@param textureHandle Api.GUI.IconTexture
---@param width? number # Defaults to the icon's width.
---@param height? number # Defaults to the icon's height.
---@return boolean pressed
function GUI.ImageButton(id, textureHandle, width, height) end

-- Drag and drop (Dear ImGui 1.91.5). A source follows the item it drags, a target
-- follows the item it accepts drops on:
--
--   GUI.ImageButton("kit" .. id, icon, 32, 32)
--   if GUI.BeginDragDropSource() then
--       GUI.SetDragDropPayload("action", id)
--       GUI.Image(icon, 32, 32) -- preview next to the mouse
--       GUI.EndDragDropSource()
--   end
--   GUI.Selectable("row" .. index)
--   if GUI.BeginDragDropTarget() then
--       local actionId = GUI.AcceptDragDropPayload("action")
--       if actionId then insertAt(index, actionId) end
--       GUI.EndDragDropTarget()
--   end
--
-- Call End* only when the matching Begin* returned true. A wrong call order raises
-- an error instead of reaching ImGui. When a callback fails between Begin* and End*,
-- the frame guard closes the source or target. The payload is copied, so a value
-- can be read on any later frame of the same drag.

---Starts a drag source on the previous item while it is dragged. Draw the preview
---between this call and EndDragDropSource; it shows in a tooltip next to the mouse.
---Raises when called inside another drag and drop source or target.
---@param flags? integer # ImGuiDragDropFlags; default None.
---@return boolean dragging # True while the previous item is being dragged.
function GUI.BeginDragDropSource(flags) end

---Sets the dragged value. Call it every frame between BeginDragDropSource and
---EndDragDropSource, or once per drag with ImGuiCond.Once.
---Raises outside a source, for a type of 0 or more than 32 bytes, a type starting
---with '_' (ImGui reserves those), a string over 4096 bytes or another value type.
---@param type string # Matches the type a target accepts.
---@param value string|number|boolean
---@param condition? integer # ImGuiCond.Always (default) or ImGuiCond.Once.
---@return boolean accepted # True when a target accepted the value in this or the previous frame.
function GUI.SetDragDropPayload(type, value, condition) end

---Ends a source that BeginDragDropSource opened.
function GUI.EndDragDropSource() end

---Makes the previous item a drop target while something is dragged over it.
---Raises when called inside another drag and drop source or target.
---@return boolean hovered # True while a drag is over the previous item.
function GUI.BeginDragDropTarget() end

---Returns the dropped value when the mouse is released over the target. With
---ImGuiDragDropFlags.AcceptBeforeDelivery it also returns the value while hovering;
---check delivered. ImGui draws its drop highlight unless AcceptNoDrawDefaultRect is set.
---Raises outside a target and for an invalid type.
---@param type string
---@param flags? integer # ImGuiDragDropFlags; default None.
---@return string|number|boolean|nil value # Nil when nothing of this type is dropped (or hovering, see flags).
---@return boolean? delivered # True on the frame the mouse is released.
---@return boolean? preview # True while hovering with the value.
function GUI.AcceptDragDropPayload(type, flags) end

---Ends a target that BeginDragDropTarget opened.
function GUI.EndDragDropTarget() end

---Returns what is being dragged, for example to highlight drop zones. Nothing while
---no drag is active or the source has not set its value yet.
---@return string? type
---@return string|number|boolean|nil value
function GUI.GetDragDropPayload() end

-- Windows

---Windows - Begin() = push window to the stack and start appending to it.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Begin`; see the upstream documentation for the full semantics.
---
---With `open`, the window has a close button and returns `open, visible`. When
---`open` is false the binding has already ended the window: do not call End().
---Otherwise call End() once, also when `visible` is false.
---@param name string
---@return boolean
---@overload fun(name: string, open: boolean): boolean, boolean
---@overload fun(name: string, open: boolean, flags: integer): boolean, boolean
function GUI.Begin(name) end

---Automatically called on the last call of Step() that returns false.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::End`; see the upstream documentation for the full semantics.
function GUI.End() end

-- Child Windows

---Child Windows - Use child windows to begin into a self-contained independent scrolling/clipping regions within a host window.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginChild`; see the upstream documentation for the full semantics.
---@param name string
---@return boolean
---@overload fun(name: string, sizeX: number): boolean
---@overload fun(name: string, sizeX: number, sizeY: number): boolean
---@overload fun(name: string, sizeX: number, sizeY: number, childFlags: integer): boolean
---@overload fun(name: string, sizeX: number, sizeY: number, childFlags: integer, flags: integer): boolean
function GUI.BeginChild(name) end

---Ends the child window BeginChild started; call it also when BeginChild returned false.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndChild`; see the upstream documentation for the full semantics.
function GUI.EndChild() end

-- Window Utilities

---get DPI scale currently associated to the current window's viewport.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetWindowDpiScale`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetWindowDpiScale() end

---get current window height (IT IS UNLIKELY YOU EVER NEED TO USE THIS).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetWindowHeight`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetWindowHeight() end

---get current window position in screen space (IT IS UNLIKELY YOU EVER NEED TO USE THIS. Consider always using GetCursorScreenPos() and GetContentRegionAvail() instead).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetWindowPos`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetWindowPos() end

---get current window size (IT IS UNLIKELY YOU EVER NEED TO USE THIS. Consider always using GetCursorScreenPos() and GetContentRegionAvail() instead).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetWindowSize`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetWindowSize() end

---The game screen's size, ImGui's display size (`ImGui::GetIO().DisplaySize`).
---@return number width Pixels.
---@return number height Pixels.
function GUI.GetDisplaySize() end

---get current window width (IT IS UNLIKELY YOU EVER NEED TO USE THIS).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetWindowWidth`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetWindowWidth() end

---Windows Utilities - 'current window' = the window we are appending into while inside a Begin()/End() block.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsWindowAppearing`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsWindowAppearing() end

---Whether the current window is collapsed to its title bar.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsWindowCollapsed`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsWindowCollapsed() end

---is current window focused? or its root/child, depending on flags.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsWindowFocused`; see the upstream documentation for the full semantics.
---@return boolean
---@overload fun(flags: integer): boolean
function GUI.IsWindowFocused() end

---is current window hovered and hoverable (e.g.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsWindowHovered`; see the upstream documentation for the full semantics.
---@return boolean
---@overload fun(flags: integer): boolean
function GUI.IsWindowHovered() end

---set next window background color alpha.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowBgAlpha`; see the upstream documentation for the full semantics.
---@param alpha number
function GUI.SetNextWindowBgAlpha(alpha) end

---set next window collapsed state.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowCollapsed`; see the upstream documentation for the full semantics.
---@param collapsed boolean
---@overload fun(collapsed: boolean, cond: integer)
function GUI.SetNextWindowCollapsed(collapsed) end

---set next window content size (~ scrollable client area, which enforce the range of scrollbars).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowContentSize`; see the upstream documentation for the full semantics.
---@param sizeX number
---@param sizeY number
function GUI.SetNextWindowContentSize(sizeX, sizeY) end

---set next window to be focused / top-most.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowFocus`; see the upstream documentation for the full semantics.
function GUI.SetNextWindowFocus() end

---set next window position. call before Begin(). use pivot=(0.5f,0.5f) to center on given point, etc.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowPos`; see the upstream documentation for the full semantics.
---@param posX number
---@param posY number
---@overload fun(posX: number, posY: number, cond: integer)
---@overload fun(posX: number, posY: number, cond: integer, pivotX: number, pivotY: number)
function GUI.SetNextWindowPos(posX, posY) end

---set next window size. set axis to 0.0f to force an auto-fit on this axis. call before Begin().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowSize`; see the upstream documentation for the full semantics.
---@param sizeX number
---@param sizeY number
---@overload fun(sizeX: number, sizeY: number, cond: integer)
function GUI.SetNextWindowSize(sizeX, sizeY) end

---set next window size limits. use 0.0f or FLT_MAX if you don't want limits. Use -1 for both min and max of same axis to preserve current size (which itself is a constraint). Use cal....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowSizeConstraints`; see the upstream documentation for the full semantics.
---@param minX number
---@param minY number
---@param maxX number
---@param maxY number
function GUI.SetNextWindowSizeConstraints(minX, minY, maxX, maxY) end

---(not recommended) set current window collapsed state.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetWindowCollapsed`; see the upstream documentation for the full semantics.
---@param collapsed boolean
---@overload fun(collapsed: boolean, cond: integer)
---@overload fun(name: string, collapsed: boolean)
---@overload fun(name: string, collapsed: boolean, cond: integer)
function GUI.SetWindowCollapsed(collapsed) end

---(not recommended) set current window to be focused / top-most.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetWindowFocus`; see the upstream documentation for the full semantics.
---@overload fun(name: string)
function GUI.SetWindowFocus() end

---[OBSOLETE] set font scale. Adjust IO.FontGlobalScale if you want to scale all windows. This is an old API! For correct scaling, prefer to reload font + rebuild ImFontAtlas + call s....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetWindowFontScale`; see the upstream documentation for the full semantics.
---@param scale number
function GUI.SetWindowFontScale(scale) end

---(not recommended) set current window position - call within Begin()/End().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetWindowPos`; see the upstream documentation for the full semantics.
---@param posX number
---@param posY number
---@overload fun(posX: number, posY: number, cond: integer)
---@overload fun(name: string, posX: number, posY: number)
---@overload fun(name: string, posX: number, posY: number, cond: integer)
function GUI.SetWindowPos(posX, posY) end

---(not recommended) set current window size - call within Begin()/End().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetWindowSize`; see the upstream documentation for the full semantics.
---@param sizeX number
---@param sizeY number
---@overload fun(sizeX: number, sizeY: number, cond: integer)
---@overload fun(name: string, sizeX: number, sizeY: number)
---@overload fun(name: string, sizeX: number, sizeY: number, cond: integer)
function GUI.SetWindowSize(sizeX, sizeY) end

-- Content Region

---available space from current position.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetContentRegionAvail`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetContentRegionAvail() end

-- Windows Scrolling

---get maximum scrolling amount ~~ ContentSize.x - WindowSize.x - DecorationsSize.x.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetScrollMaxX`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetScrollMaxX() end

---get maximum scrolling amount ~~ ContentSize.y - WindowSize.y - DecorationsSize.y.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetScrollMaxY`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetScrollMaxY() end

---get scrolling amount [0 .. GetScrollMaxX()].
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetScrollX`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetScrollX() end

---get scrolling amount [0 .. GetScrollMaxY()].
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetScrollY`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetScrollY() end

---adjust scrolling amount to make given position visible.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetScrollFromPosX`; see the upstream documentation for the full semantics.
---@param localX number
---@overload fun(localX: number, centerXRatio: number)
function GUI.SetScrollFromPosX(localX) end

---adjust scrolling amount to make given position visible.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetScrollFromPosY`; see the upstream documentation for the full semantics.
---@param localY number
---@overload fun(localY: number, centerYRatio: number)
function GUI.SetScrollFromPosY(localY) end

---adjust scrolling amount to make current cursor position visible.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetScrollHereX`; see the upstream documentation for the full semantics.
---@overload fun(centerXRatio: number)
function GUI.SetScrollHereX() end

---adjust scrolling amount to make current cursor position visible.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetScrollHereY`; see the upstream documentation for the full semantics.
---@overload fun(centerYRatio: number)
function GUI.SetScrollHereY() end

---set scrolling amount [0 .. GetScrollMaxX()].
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetScrollX`; see the upstream documentation for the full semantics.
---@param scrollX number
function GUI.SetScrollX(scrollX) end

---set scrolling amount [0 .. GetScrollMaxY()].
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetScrollY`; see the upstream documentation for the full semantics.
---@param scrollY number
function GUI.SetScrollY(scrollY) end

-- Parameters stacks (shared)

---get current font.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetFont`; see the upstream documentation for the full semantics.
---@return userdata
function GUI.GetFont() end

---get current font size (= height in pixels) of current font with current scale applied.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetFontSize`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetFontSize() end

---get UV coordinate for a white pixel, useful to draw custom shapes via the ImDrawList API.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetFontTexUvWhitePixel`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetFontTexUvWhitePixel() end

---retrieve style color as stored in ImGuiStyle structure.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetStyleColorVec4`; see the upstream documentation for the full semantics.
---@param idx integer
---@return number, number, number, number
function GUI.GetStyleColorVec4(idx) end

---Restores the font before the matching PushFont.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PopFont`; see the upstream documentation for the full semantics.
function GUI.PopFont() end

---Removes the last style color (or count colors) PushStyleColor added. A count
---above the number pushed raises an error.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PopStyleColor`; see the upstream documentation for the full semantics.
---@overload fun(count: integer)
function GUI.PopStyleColor() end

---use NULL as a shortcut to push default font.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PushFont`; see the upstream documentation for the full semantics.
---@param pFont userdata
function GUI.PushFont(pFont) end

---modify a style color. always use this if you modify the style after NewFrame().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PushStyleColor`; see the upstream documentation for the full semantics.
---@param idx integer
---@param colR number
---@param colG number
---@param colB number
---@param colA number
function GUI.PushStyleColor(idx, colR, colG, colB, colA) end

-- Parameters stacks (current window)

---width of item given pushed settings and current cursor position.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::CalcItemWidth`; see the upstream documentation for the full semantics.
---@return number
function GUI.CalcItemWidth() end

---Restores the item width before the matching PushItemWidth.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PopItemWidth`; see the upstream documentation for the full semantics.
function GUI.PopItemWidth() end

---Restores the wrap position before the matching PushTextWrapPos.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PopTextWrapPos`; see the upstream documentation for the full semantics.
function GUI.PopTextWrapPos() end

---push width of items for common large "item+label" widgets.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PushItemWidth`; see the upstream documentation for the full semantics.
---@param itemWidth number
function GUI.PushItemWidth(itemWidth) end

---push word-wrapping position for Text*() commands.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PushTextWrapPos`; see the upstream documentation for the full semantics.
---@overload fun(wrapLocalPosX: number)
function GUI.PushTextWrapPos() end

---set width of the _next_ common large "item+label" widget.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextItemWidth`; see the upstream documentation for the full semantics.
---@param itemWidth number
function GUI.SetNextItemWidth(itemWidth) end

-- Cursor / Layout

---vertically align upcoming text baseline to FramePadding.y so that it will align properly to regularly framed items (call if you have text on a line before a framed item).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::AlignTextToFramePadding`; see the upstream documentation for the full semantics.
function GUI.AlignTextToFramePadding() end

---lock horizontal starting position.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginGroup`; see the upstream documentation for the full semantics.
function GUI.BeginGroup() end

---add a dummy item of given size.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Dummy`; see the upstream documentation for the full semantics.
---@param sizeX number
---@param sizeY number
function GUI.Dummy(sizeX, sizeY) end

---unlock horizontal starting position + capture the whole group bounding box into one "item" (so you can use IsItemHovered() or layout primitives such as SameLine() on whole group, e....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndGroup`; see the upstream documentation for the full semantics.
function GUI.EndGroup() end

---[window-local] cursor position in window-local coordinates.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetCursorPos`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetCursorPos() end

---[window-local] ".
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetCursorPosX`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetCursorPosX() end

---[window-local] ".
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetCursorPosY`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetCursorPosY() end

---cursor position, absolute coordinates.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetCursorScreenPos`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetCursorScreenPos() end

---[window-local] initial cursor position, in window-local coordinates.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetCursorStartPos`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetCursorStartPos() end

---~ FontSize + style.FramePadding.y * 2.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetFrameHeight`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetFrameHeight() end

---~ FontSize + style.FramePadding.y * 2 + style.ItemSpacing.y (distance in pixels between 2 consecutive lines of framed widgets).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetFrameHeightWithSpacing`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetFrameHeightWithSpacing() end

---~ FontSize.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetTextLineHeight`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetTextLineHeight() end

---~ FontSize + style.ItemSpacing.y (distance in pixels between 2 consecutive lines of text).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetTextLineHeightWithSpacing`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetTextLineHeightWithSpacing() end

---move content position toward the right, by indent_w, or style.IndentSpacing if indent_w <= 0.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Indent`; see the upstream documentation for the full semantics.
---@overload fun(indentW: number)
function GUI.Indent() end

---undo a SameLine() or force a new line when in a horizontal-layout context.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::NewLine`; see the upstream documentation for the full semantics.
function GUI.NewLine() end

---call between widgets or groups to layout them horizontally.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SameLine`; see the upstream documentation for the full semantics.
---@overload fun(offsetFromStartX: number)
---@overload fun(offsetFromStartX: number, spacing: number)
function GUI.SameLine() end

---separator, generally horizontal.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Separator`; see the upstream documentation for the full semantics.
function GUI.Separator() end

---[window-local] ".
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetCursorPos`; see the upstream documentation for the full semantics.
---@param localX number
---@param localY number
function GUI.SetCursorPos(localX, localY) end

---[window-local] ".
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetCursorPosX`; see the upstream documentation for the full semantics.
---@param localX number
function GUI.SetCursorPosX(localX) end

---[window-local] ".
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetCursorPosY`; see the upstream documentation for the full semantics.
---@param localY number
function GUI.SetCursorPosY(localY) end

---cursor position, absolute coordinates.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetCursorScreenPos`; see the upstream documentation for the full semantics.
---@param posX number
---@param posY number
function GUI.SetCursorScreenPos(posX, posY) end

---add vertical spacing.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Spacing`; see the upstream documentation for the full semantics.
function GUI.Spacing() end

---move content position back to the left, by indent_w, or style.IndentSpacing if indent_w <= 0.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Unindent`; see the upstream documentation for the full semantics.
---@overload fun(indentW: number)
function GUI.Unindent() end

-- ID stack / scopes

---calculate unique ID (hash of whole ID stack + given parameter).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetID`; see the upstream documentation for the full semantics.
---@param stringID string
---@return integer
function GUI.GetID(stringID) end

---pop from the ID stack.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PopID`; see the upstream documentation for the full semantics.
function GUI.PopID() end

---push string into the ID stack (will hash string).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PushID`; see the upstream documentation for the full semantics.
---@param stringID string
---@overload fun(intID: integer)
function GUI.PushID(stringID) end

-- Widgets: Text

---shortcut for Bullet()+Text().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BulletText`; see the upstream documentation for the full semantics.
---@param text string
function GUI.BulletText(text) end

---display text+label aligned the same way as value+label widgets.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::LabelText`; see the upstream documentation for the full semantics.
---@param label string
---@param text string
function GUI.LabelText(label, text) end

---formatted text.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Text`; see the upstream documentation for the full semantics.
---@param text string
function GUI.Text(text) end

---shortcut for PushStyleColor(ImGuiCol_Text, col); Text(fmt, ...); PopStyleColor();.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TextColored`; see the upstream documentation for the full semantics.
---@param colR number
---@param colG number
---@param colB number
---@param colA number
---@param text string
function GUI.TextColored(colR, colG, colB, colA, text) end

---shortcut for PushStyleColor(ImGuiCol_Text, style.Colors[ImGuiCol_TextDisabled]); Text(fmt, ...); PopStyleColor();.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TextDisabled`; see the upstream documentation for the full semantics.
---@param text string
function GUI.TextDisabled(text) end

---raw text without formatting. Roughly equivalent to Text("%s", text) but: A) doesn't require null terminated string if 'text_end' is specified, B) it's faster, no memory copy is don....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TextUnformatted`; see the upstream documentation for the full semantics.
---@param text string
function GUI.TextUnformatted(text) end

---shortcut for PushTextWrapPos(0.0f); Text(fmt, ...); PopTextWrapPos();. Note that this won't work on an auto-resizing window if there's no other widgets to extend the window width,....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TextWrapped`; see the upstream documentation for the full semantics.
---@param text string
function GUI.TextWrapped(text) end

-- Widgets: Main

---square button with an arrow shape.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ArrowButton`; see the upstream documentation for the full semantics.
---@param stringID string
---@param dir integer
---@return boolean
function GUI.ArrowButton(stringID, dir) end

---draw a small circle + keep the cursor on the same line.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Bullet`; see the upstream documentation for the full semantics.
function GUI.Bullet() end

---button.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Button`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
---@overload fun(label: string, sizeX: number, sizeY: number): boolean
function GUI.Button(label) end

---A checkbox; returns the new value and whether it was clicked this frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Checkbox`; see the upstream documentation for the full semantics.
---@param label string
---@param v boolean
---@return boolean, boolean
function GUI.Checkbox(label, v) end

---flexible button behavior without the visuals, frequently useful to build custom behaviors using the public api (along with IsItemActive, IsItemHovered, etc.).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InvisibleButton`; see the upstream documentation for the full semantics.
---@param stringID string
---@param sizeX number
---@param sizeY number
---@return boolean
function GUI.InvisibleButton(stringID, sizeX, sizeY) end

---A progress bar filled to fraction (0 to 1), with optional size and overlay text.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ProgressBar`; see the upstream documentation for the full semantics.
---@param fraction number
---@overload fun(fraction: number, sizeX: number, sizeY: number)
---@overload fun(fraction: number, sizeX: number, sizeY: number, overlay: string)
function GUI.ProgressBar(fraction) end

---use with e.g. if (RadioButton("one", my_value==1)) { my_value = 1; }.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::RadioButton`; see the upstream documentation for the full semantics.
---@param label string
---@param active boolean
---@return boolean
---@overload fun(label: string, v: integer, vButton: integer): integer, boolean
function GUI.RadioButton(label, active) end

---button with (FramePadding.y == 0) to easily embed within text.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SmallButton`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
function GUI.SmallButton(label) end

-- Widgets: Combo Box

---Widgets: Combo Box (Dropdown) - The BeginCombo()/EndCombo() api allows you to manage your contents and selection state however you want it, by creating e.g.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginCombo`; see the upstream documentation for the full semantics.
---@param label string
---@param previewValue string
---@return boolean
---@overload fun(label: string, previewValue: string, flags: integer): boolean
function GUI.BeginCombo(label, previewValue) end

---Separate items with \0 within a string, end item-list with \0\0. With a table,
---itemsCount above #items shows #items entries; a negative count raises an error.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Combo`; see the upstream documentation for the full semantics.
---@param label string
---@param currentItem integer
---@param items table
---@param itemsCount integer
---@return integer, boolean
---@overload fun(label: string, currentItem: integer, items: table, itemsCount: integer, popupMaxHeightInItems: integer): integer, boolean
---@overload fun(label: string, currentItem: integer, itemsSeparatedByZeros: string): integer, boolean
---@overload fun(label: string, currentItem: integer, itemsSeparatedByZeros: string, popupMaxHeightInItems: integer): integer, boolean
function GUI.Combo(label, currentItem, items, itemsCount) end

---only call EndCombo() if BeginCombo() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndCombo`; see the upstream documentation for the full semantics.
function GUI.EndCombo() end

-- Tooltips

---begin/append a tooltip window.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginTooltip`; see the upstream documentation for the full semantics.
function GUI.BeginTooltip() end

---only call EndTooltip() if BeginTooltip()/BeginItemTooltip() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndTooltip`; see the upstream documentation for the full semantics.
function GUI.EndTooltip() end

---set a text-only tooltip. Often used after a ImGui::IsItemHovered() check. Override any previous call to SetTooltip().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetTooltip`. The text is shown as
---is; it is never a printf format, so '%' needs no escaping.
---@param fmt string
function GUI.SetTooltip(fmt) end

-- Popups, Modals

---return true if the popup is open, and you can start outputting to it.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginPopup`; see the upstream documentation for the full semantics.
---@param str_id string
---@return boolean
---@overload fun(str_id: string, flags: integer): boolean
function GUI.BeginPopup(str_id) end

---open+begin popup when clicked on last item.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginPopupContextItem`; see the upstream documentation for the full semantics.
---@return boolean
---@overload fun(str_id: string): boolean
---@overload fun(str_id: string, popup_flags: integer): boolean
function GUI.BeginPopupContextItem() end

---open+begin popup when clicked in void (where there are no windows).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginPopupContextVoid`; see the upstream documentation for the full semantics.
---@return boolean
---@overload fun(str_id: string): boolean
---@overload fun(str_id: string, popup_flags: integer): boolean
function GUI.BeginPopupContextVoid() end

---open+begin popup when clicked on current window.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginPopupContextWindow`; see the upstream documentation for the full semantics.
---@return boolean
---@overload fun(str_id: string): boolean
---@overload fun(str_id: string, popup_flags: integer): boolean
function GUI.BeginPopupContextWindow() end

---return true if the modal is open, and you can start outputting to it.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginPopupModal`; see the upstream documentation for the full semantics.
---@param name string
---@return boolean
---@overload fun(name: string, open: boolean): boolean
---@overload fun(name: string, open: boolean, flags: integer): boolean
function GUI.BeginPopupModal(name) end

---manually close the popup we have begin-ed into.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::CloseCurrentPopup`; see the upstream documentation for the full semantics.
function GUI.CloseCurrentPopup() end

---only call EndPopup() if BeginPopupXXX() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndPopup`; see the upstream documentation for the full semantics.
function GUI.EndPopup() end

---return true if the popup is open.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsPopupOpen`; see the upstream documentation for the full semantics.
---@param str_id string
---@return boolean
---@overload fun(str_id: string, popup_flags: integer): boolean
function GUI.IsPopupOpen(str_id) end

---call to mark popup as open (don't call every frame!).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::OpenPopup`; see the upstream documentation for the full semantics.
---@param str_id string
---@overload fun(str_id: string, popup_flags: integer)
function GUI.OpenPopup(str_id) end

-- Tables

---Tables - Full-featured replacement for old Columns API. - See Demo->Tables for demo code.
---columns is 1 to 511; a table begun again in the same frame with the same id keeps its count.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginTable`; see the upstream documentation for the full semantics.
---@param id string
---@param columns integer
---@return boolean
---@overload fun(id: string, columns: integer, flags: integer): boolean
function GUI.BeginTable(id, columns) end

---only call EndTable() if BeginTable() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndTable`; see the upstream documentation for the full semantics.
function GUI.EndTable() end

---submit a row with headers cells based on data provided to TableSetupColumn() + submit context menu.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TableHeadersRow`; see the upstream documentation for the full semantics.
function GUI.TableHeadersRow() end

---append into the next column (or first column of next row if currently in last column).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TableNextColumn`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.TableNextColumn() end

---append into the first cell of a new row.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TableNextRow`; see the upstream documentation for the full semantics.
function GUI.TableNextRow() end

---append into the specified column (0 to the table's column count - 1).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TableSetColumnIndex`; see the upstream documentation for the full semantics.
---@param column integer
---@return boolean
function GUI.TableSetColumnIndex(column) end

---Tables: Headers & Columns declaration - Use TableSetupColumn() to specify label, resizing policy, default width/weight, id, various other flags etc.
---Call it after BeginTable and before the first row. initWidthOrWeight above 0 needs a
---Sizing* table flag or a WidthFixed/WidthStretch column flag.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TableSetupColumn`; see the upstream documentation for the full semantics.
---@param label string
---@overload fun(label: string, flags: integer)
---@overload fun(label: string, flags: integer, initWidthOrWeight: number)
function GUI.TableSetupColumn(label) end

-- Columns

---Legacy Columns API (prefer using Tables!) - You can also use SameLine(pos_x) to mimic simplified columns.
---count is 1 to 64.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Columns`; see the upstream documentation for the full semantics.
---@overload fun(count: integer)
---@overload fun(count: integer, id: string)
---@overload fun(count: integer, id: string, border: boolean)
function GUI.Columns() end

---get current column index.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetColumnIndex`; see the upstream documentation for the full semantics.
---@return integer
function GUI.GetColumnIndex() end

---get position of column line (in pixels, from the left side of the contents region).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetColumnOffset`; see the upstream documentation for the full semantics.
---@return number
---@overload fun(column_index: integer): number
function GUI.GetColumnOffset() end

---get column width (in pixels). pass -1 to use current column.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetColumnWidth`; see the upstream documentation for the full semantics.
---@return number
---@overload fun(column_index: integer): number
function GUI.GetColumnWidth() end

---Number of columns of the current legacy Columns set; 1 outside one.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetColumnsCount`; see the upstream documentation for the full semantics.
---@return integer
function GUI.GetColumnsCount() end

---next column, defaults to current row or next row if the current row is finished.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::NextColumn`; see the upstream documentation for the full semantics.
function GUI.NextColumn() end

---set position of column line (in pixels, from the left side of the contents region).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetColumnOffset`; see the upstream documentation for the full semantics.
---@param column_index integer
---@param offset_x number
function GUI.SetColumnOffset(column_index, offset_x) end

---set column width (in pixels). pass -1 to use current column.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetColumnWidth`; see the upstream documentation for the full semantics.
---@param column_index integer
---@param width number
function GUI.SetColumnWidth(column_index, width) end

-- Tab Bars, Tabs

---create and append into a TabBar.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginTabBar`; see the upstream documentation for the full semantics.
---@param str_id string
---@return boolean
---@overload fun(str_id: string, flags: integer): boolean
function GUI.BeginTabBar(str_id) end

---create a Tab. Returns true if the Tab is selected.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginTabItem`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
---@overload fun(label: string, open: boolean): boolean, boolean
---@overload fun(label: string, open: boolean, flags: integer): boolean, boolean
function GUI.BeginTabItem(label) end

---only call EndTabBar() if BeginTabBar() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndTabBar`; see the upstream documentation for the full semantics.
function GUI.EndTabBar() end

---only call EndTabItem() if BeginTabItem() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndTabItem`; see the upstream documentation for the full semantics.
function GUI.EndTabItem() end

---notify TabBar or Docking system of a closed tab/window ahead (useful to reduce visual flicker on reorderable tab bars).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetTabItemClosed`; see the upstream documentation for the full semantics.
---@param tab_or_docked_window_label string
function GUI.SetTabItemClosed(tab_or_docked_window_label) end

-- Docking

---Docking [BETA API] Enable with io.ConfigFlags |= ImGuiConfigFlags_DockingEnable.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DockSpace`; see the upstream documentation for the full semantics.
---@param id integer
---@overload fun(id: integer, sizeX: number, sizeY: number)
---@overload fun(id: integer, sizeX: number, sizeY: number, flags: integer)
function GUI.DockSpace(id) end

---Dock node ID of the current window; 0 when it is not docked.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetWindowDockID`; see the upstream documentation for the full semantics.
---@return integer
function GUI.GetWindowDockID() end

---is current window docked into another window?.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsWindowDocked`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsWindowDocked() end

---set next window dock id.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextWindowDockID`; see the upstream documentation for the full semantics.
---@param dock_id integer
---@overload fun(dock_id: integer, cond: integer)
function GUI.SetNextWindowDockID(dock_id) end

-- Logging / Capture

---helper to display buttons for logging to tty/file/clipboard.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::LogButtons`; see the upstream documentation for the full semantics.
---The "Log To File" button does nothing: there is no default log file.
---Not available to community addons.
function GUI.LogButtons() end

---stop logging (close file, etc.).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::LogFinish`; see the upstream documentation for the full semantics.
function GUI.LogFinish() end

---pass text data straight to log (without being displayed).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::LogText`; see the upstream documentation for the full semantics.
---@param fmt string
function GUI.LogText(fmt) end

---start logging to OS clipboard.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::LogToClipboard`; see the upstream documentation for the full semantics.
---Not available to community addons.
---@overload fun(auto_open_depth: integer)
function GUI.LogToClipboard() end

---start logging to file.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::LogToFile`; see the upstream documentation for the full semantics.
---`filename` is required and relative to the Logs folder in the launcher folder; it must stay
---inside Logs, and missing folders are created. Raises for an absolute path or one that leaves Logs.
---Not available to community addons.
---@param auto_open_depth integer
---@param filename string
function GUI.LogToFile(auto_open_depth, filename) end

---start logging to tty (stdout).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::LogToTTY`; see the upstream documentation for the full semantics.
---@overload fun(auto_open_depth: integer)
function GUI.LogToTTY() end

-- Clipping

---Removes the clip rectangle the matching PushClipRect added.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PopClipRect`; see the upstream documentation for the full semantics.
function GUI.PopClipRect() end

---Clipping - Mouse hovering is affected by ImGui::PushClipRect() calls, unlike direct calls to ImDrawList::PushClipRect() which are render only.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::PushClipRect`; see the upstream documentation for the full semantics.
---@param min_x number
---@param min_y number
---@param max_x number
---@param max_y number
---@param intersect_current boolean
function GUI.PushClipRect(min_x, min_y, max_x, max_y, intersect_current) end

-- Focus, Activation

---make last item the default focused item of of a newly appearing window.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetItemDefaultFocus`; see the upstream documentation for the full semantics.
function GUI.SetItemDefaultFocus() end

---focus keyboard on the next widget.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetKeyboardFocusHere`; see the upstream documentation for the full semantics.
---@overload fun(offset: integer)
function GUI.SetKeyboardFocusHere() end

-- Item/Widgets Utilities

---get lower-right bounding rectangle of the last item (screen space).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetItemRectMax`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetItemRectMax() end

---get upper-left bounding rectangle of the last item (screen space).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetItemRectMin`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetItemRectMin() end

---get size of last item.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetItemRectSize`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetItemRectSize() end

---is any item active?.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsAnyItemActive`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsAnyItemActive() end

---is any item focused?.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsAnyItemFocused`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsAnyItemFocused() end

---is any item hovered?.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsAnyItemHovered`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsAnyItemHovered() end

---was the last item just made active (item was previously inactive).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemActivated`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemActivated() end

---is the last item active? (e.g. button being held, text field being edited. This will continuously return true while holding mouse button on an item. Items that don't interact will....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemActive`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemActive() end

---is the last item hovered and mouse clicked on? (**) == IsMouseClicked(mouse_button) && IsItemHovered()Important.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemClicked`; see the upstream documentation for the full semantics.
---@return boolean
---@overload fun(mouse_button: integer): boolean
function GUI.IsItemClicked() end

---was the last item just made inactive (item was previously active).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemDeactivated`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemDeactivated() end

---was the last item just made inactive and made a value change when it was active? (e.g.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemDeactivatedAfterEdit`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemDeactivatedAfterEdit() end

---did the last item modify its underlying value this frame? or was pressed? This is generally the same as the "bool" return value of many widgets.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemEdited`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemEdited() end

---is the last item focused for keyboard/gamepad navigation?.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemFocused`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemFocused() end

---is the last item hovered? (and usable, aka not blocked by a popup, etc.).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemHovered`; see the upstream documentation for the full semantics.
---@return boolean
---@overload fun(flags: integer): boolean
function GUI.IsItemHovered() end

---was the last item open state toggled? set by TreeNode().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemToggledOpen`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemToggledOpen() end

---is the last item visible? (items may be out of sight because of clipping/scrolling).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsItemVisible`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsItemVisible() end

---allow next item to be overlapped by a subsequent item.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextItemAllowOverlap`; see the upstream documentation for the full semantics.
function GUI.SetNextItemAllowOverlap() end

-- Miscellaneous Utilities

---get global imgui frame count. incremented by 1 every frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetFrameCount`; see the upstream documentation for the full semantics.
---@return integer
function GUI.GetFrameCount() end

---get a string corresponding to the enum value (for display, saving, etc.).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetStyleColorName`; see the upstream documentation for the full semantics.
---@param idx integer
---@return string
function GUI.GetStyleColorName(idx) end

---get global imgui time. incremented by io.DeltaTime every frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetTime`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetTime() end

---test if rectangle (of given size, starting from cursor position) is visible / not clipped.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsRectVisible`; see the upstream documentation for the full semantics.
---@param sizeX number
---@param sizeY number
---@return boolean
---@overload fun(minX: number, minY: number, maxX: number, maxY: number): boolean
function GUI.IsRectVisible(sizeX, sizeY) end

-- Text Utilities

---Text Utilities.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::CalcTextSize`; see the upstream documentation for the full semantics.
---@param text string
---@return number, number
---@overload fun(text: string, hide_text_after_double_hash: boolean): number, number
---@overload fun(text: string, hide_text_after_double_hash: boolean, wrap_width: number): number, number
function GUI.CalcTextSize(text) end

-- Color Utilities

---Converts hue, saturation and value (0 to 1 each) to red, green and blue (0 to 1).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ColorConvertHSVtoRGB`; see the upstream documentation for the full semantics.
---@param h number
---@param s number
---@param v number
---@return number, number, number
function GUI.ColorConvertHSVtoRGB(h, s, v) end

---Converts red, green and blue (0 to 1 each) to hue, saturation and value (0 to 1).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ColorConvertRGBtoHSV`; see the upstream documentation for the full semantics.
---@param r number
---@param g number
---@param b number
---@return number, number, number
function GUI.ColorConvertRGBtoHSV(r, g, b) end

-- Inputs Utilities: Keyboard

---is key being held. Keys are ImGuiKey values or one ImGuiMod flag, as for IsKeyPressed and IsKeyReleased.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsKeyDown`; see the upstream documentation for the full semantics.
---@param user_key_index integer
---@return boolean
function GUI.IsKeyDown(user_key_index) end

---was key pressed (went from !Down to Down)? if repeat=true, uses io.KeyRepeatDelay / KeyRepeatRate.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsKeyPressed`; see the upstream documentation for the full semantics.
---@param user_key_index integer
---@return boolean
---@overload fun(user_key_index: integer, repeat: boolean): boolean
function GUI.IsKeyPressed(user_key_index) end

---was key released (went from Down to !Down)?.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsKeyReleased`; see the upstream documentation for the full semantics.
---@param user_key_index integer
---@return boolean
function GUI.IsKeyReleased(user_key_index) end

---Override io.WantCaptureKeyboard flag next frame (said flag is left for your application to handle, typically when true it instructs your app to ignore inputs).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextFrameWantCaptureKeyboard`; see the upstream documentation for the full semantics.
---@param want_capture_keyboard_value boolean
function GUI.SetNextFrameWantCaptureKeyboard(want_capture_keyboard_value) end

-- Inputs Utilities: Mouse

---get desired mouse cursor shape.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetMouseCursor`; see the upstream documentation for the full semantics.
---@return integer
function GUI.GetMouseCursor() end

---return the delta from the initial clicking position while the mouse button is pressed or was just released.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetMouseDragDelta`; see the upstream documentation for the full semantics.
---@return number, number
---@overload fun(button: integer): number, number
---@overload fun(button: integer, lock_threshold: number): number, number
function GUI.GetMouseDragDelta() end

---shortcut to ImGui::GetIO().MousePos provided by user, to be consistent with other calls.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetMousePos`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetMousePos() end

---retrieve mouse position at the time of opening popup we have BeginPopup() into (helper to avoid user backing that value themselves).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetMousePosOnOpeningCurrentPopup`; see the upstream documentation for the full semantics.
---@return number, number
function GUI.GetMousePosOnOpeningCurrentPopup() end

---[WILL OBSOLETE] is any mouse button held? This was designed for backends, but prefer having backend maintain a mask of held mouse buttons, because upcoming input queue system will....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsAnyMouseDown`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.IsAnyMouseDown() end

---did mouse button clicked? (went from !Down to Down).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsMouseClicked`; see the upstream documentation for the full semantics.
---@param button integer
---@return boolean
---@overload fun(button: integer, repeat: boolean): boolean
function GUI.IsMouseClicked(button) end

---did mouse button double-clicked? Same as GetMouseClickedCount() == 2.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsMouseDoubleClicked`; see the upstream documentation for the full semantics.
---@param button integer
---@return boolean
function GUI.IsMouseDoubleClicked(button) end

---is mouse button held?.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsMouseDown`; see the upstream documentation for the full semantics.
---@param button integer
---@return boolean
function GUI.IsMouseDown(button) end

---is mouse dragging? (uses io.MouseDraggingThreshold if lock_threshold < 0.0f).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsMouseDragging`; see the upstream documentation for the full semantics.
---@param button integer
---@return boolean
---@overload fun(button: integer, lock_threshold: number): boolean
function GUI.IsMouseDragging(button) end

---is mouse hovering given bounding rect (in screen space).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsMouseHoveringRect`; see the upstream documentation for the full semantics.
---@param min_x number
---@param min_y number
---@param max_x number
---@param max_y number
---@return boolean
---@overload fun(min_x: number, min_y: number, max_x: number, max_y: number, clip: boolean): boolean
function GUI.IsMouseHoveringRect(min_x, min_y, max_x, max_y) end

---did mouse button released? (went from Down to !Down).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::IsMouseReleased`; see the upstream documentation for the full semantics.
---@param button integer
---@return boolean
function GUI.IsMouseReleased(button) end

---Restarts the drag distance of a mouse button (default left).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ResetMouseDragDelta`; see the upstream documentation for the full semantics.
---@overload fun(button: integer)
function GUI.ResetMouseDragDelta() end

---set desired mouse cursor shape.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetMouseCursor`; see the upstream documentation for the full semantics.
---@param cursor_type integer
function GUI.SetMouseCursor(cursor_type) end

---Override io.WantCaptureMouse flag next frame (said flag is left for your application to handle, typical when true it instucts your app to ignore inputs).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextFrameWantCaptureMouse`; see the upstream documentation for the full semantics.
---@param want_capture_mouse boolean
function GUI.SetNextFrameWantCaptureMouse(want_capture_mouse) end

-- Clipboard Utilities

---Clipboard Utilities - Also see the LogToClipboard() function to capture GUI into clipboard, or easily output text data to the clipboard.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetClipboardText`; see the upstream documentation for the full semantics.
---Not available to community addons.
---@return string
function GUI.GetClipboardText() end

---Puts text on the Windows clipboard.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetClipboardText`; see the upstream documentation for the full semantics.
---@param text string
function GUI.SetClipboardText(text) end

-- Widgets: Inputs using Keyboard

---An input field; returns the new value and whether it changed this frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputDouble`; see the upstream documentation for the full semantics.
---@param label string
---@param v number
---@return number, boolean
---@overload fun(label: string, v: number, step: number): number, boolean
---@overload fun(label: string, v: number, step: number, step_fast: number): number, boolean
---@overload fun(label: string, v: number, step: number, step_fast: number, format: string): number, boolean
---@overload fun(label: string, v: number, step: number, step_fast: number, format: string, flags: integer): number, boolean
function GUI.InputDouble(label, v) end

---An input field; returns the new value and whether it changed this frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputFloat`; see the upstream documentation for the full semantics.
---@param label string
---@param v number
---@return number, boolean
---@overload fun(label: string, v: number, step: number): number, boolean
---@overload fun(label: string, v: number, step: number, step_fast: number): number, boolean
---@overload fun(label: string, v: number, step: number, step_fast: number, format: string): number, boolean
---@overload fun(label: string, v: number, step: number, step_fast: number, format: string, flags: integer): number, boolean
function GUI.InputFloat(label, v) end

---An input field for 2 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputFloat2`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return number[], boolean
---@overload fun(label: string, v: table, format: string): number[], boolean
---@overload fun(label: string, v: table, format: string, flags: integer): number[], boolean
function GUI.InputFloat2(label, v) end

---An input field for 3 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputFloat3`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return number[], boolean
---@overload fun(label: string, v: table, format: string): number[], boolean
---@overload fun(label: string, v: table, format: string, flags: integer): number[], boolean
---@overload fun(label: string, x: number, y: number, z: number): number, number, number, boolean
---@overload fun(label: string, x: number, y: number, z: number, format: string): number, number, number, boolean
---@overload fun(label: string, x: number, y: number, z: number, format: string, flags: integer): number, number, number, boolean
function GUI.InputFloat3(label, v) end

---An input field for 4 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputFloat4`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return number[], boolean
---@overload fun(label: string, v: table, format: string): number[], boolean
---@overload fun(label: string, v: table, format: string, flags: integer): number[], boolean
function GUI.InputFloat4(label, v) end

---An input field; returns the new value and whether it changed this frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputInt`; see the upstream documentation for the full semantics.
---@param label string
---@param v integer
---@return integer, boolean
---@overload fun(label: string, v: integer, step: integer): integer, boolean
---@overload fun(label: string, v: integer, step: integer, step_fast: integer): integer, boolean
---@overload fun(label: string, v: integer, step: integer, step_fast: integer, flags: integer): integer, boolean
function GUI.InputInt(label, v) end

---An input field for 2 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputInt2`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return integer[], boolean
---@overload fun(label: string, v: table, flags: integer): integer[], boolean
function GUI.InputInt2(label, v) end

---An input field for 3 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputInt3`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return integer[], boolean
---@overload fun(label: string, v: table, flags: integer): integer[], boolean
function GUI.InputInt3(label, v) end

---An input field for 4 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputInt4`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return integer[], boolean
---@overload fun(label: string, v: table, flags: integer): integer[], boolean
function GUI.InputInt4(label, v) end

---Widgets: Input with Keyboard - If you want to use InputText() with std::string or any custom dynamic string type, see misc/cpp/imgui_stdlib.h and comments in imgui_demo.cpp.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputText`; see the upstream documentation for the full semantics.
---@param label string
---@param text string
---@return string, boolean
---@overload fun(label: string, text: string, flags: integer): string, boolean
function GUI.InputText(label, text) end

---Edit UTF-8 text with explicit newlines. Returns the resulting text and whether it changed.
---Width/height default to ImGui's item width and eight text rows; a negative width uses the remaining space.
---ImGuiInputTextFlags.WordWrap soft-wraps at the field width, including while editing and resizing.
---Soft breaks never change the returned string. Enter inserts an explicit newline.
---WordWrap supports ReadOnly; do not combine it with Password or use it on single-line inputs.
---@param label string
---@param text string
---@return string, boolean
---@overload fun(label: string, text: string, sizeX: number, sizeY: number): string, boolean
---@overload fun(label: string, text: string, sizeX: number, sizeY: number, flags: integer): string, boolean
function GUI.InputTextMultiline(label, text) end

---A text field that shows hint while empty; returns the new text and whether it changed this frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::InputTextWithHint`; see the upstream documentation for the full semantics.
---@param label string
---@param hint string
---@param text string
---@return string, boolean
---@overload fun(label: string, hint: string, text: string, flags: integer): string, boolean
function GUI.InputTextWithHint(label, hint, text) end

-- Widgets: Color Editor / Picker

---Widgets: Color Editor/Picker (tip: the ColorEdit* functions have a little color square that can be left-clicked to open a picker, and right-clicked to open an option menu.) - Note....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ColorEdit3`; see the upstream documentation for the full semantics.
---@param label string
---@param col table
---@return any
---@overload fun(label: string, col: table, flags: integer): any
function GUI.ColorEdit3(label, col) end

---A color editor for a table of 4 components (0 to 1); returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ColorEdit4`; see the upstream documentation for the full semantics.
---@param label string
---@param col table
---@return any
---@overload fun(label: string, col: table, flags: integer): any
function GUI.ColorEdit4(label, col) end

---A color picker for a table of 3 components (0 to 1); returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ColorPicker3`; see the upstream documentation for the full semantics.
---@param label string
---@param col table
---@return any
---@overload fun(label: string, col: table, flags: integer): any
function GUI.ColorPicker3(label, col) end

---A color picker for a table of 4 components (0 to 1); returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ColorPicker4`; see the upstream documentation for the full semantics.
---@param label string
---@param col table
---@return any
---@overload fun(label: string, col: table, flags: integer): any
function GUI.ColorPicker4(label, col) end

-- Widgets: Trees

---if returning 'true' the header is open.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::CollapsingHeader`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
---@overload fun(label: string, flags: integer): boolean
---@overload fun(label: string, open: boolean): boolean, boolean
---@overload fun(label: string, open: boolean, flags: integer): boolean, boolean
function GUI.CollapsingHeader(label) end

---horizontal distance preceding label when using TreeNode*() or Bullet() == (g.FontSize + style.FramePadding.x*2) for a regular unframed TreeNode.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::GetTreeNodeToLabelSpacing`; see the upstream documentation for the full semantics.
---@return number
function GUI.GetTreeNodeToLabelSpacing() end

---set next TreeNode/CollapsingHeader open state.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SetNextItemOpen`; see the upstream documentation for the full semantics.
---@param is_open boolean
---@overload fun(is_open: boolean, cond: integer)
function GUI.SetNextItemOpen(is_open) end

---Widgets: Trees - TreeNode functions return true when the node is open, in which case you need to also call TreePop() when you are finished displaying the tree node contents.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TreeNode`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
---@overload fun(label: string, fmt: string): boolean
function GUI.TreeNode(label) end

---A tree node with ImGuiTreeNodeFlags; true while open, then call TreePop.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TreeNodeEx`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
---@overload fun(label: string, flags: integer): boolean
---@overload fun(label: string, flags: integer, fmt: string): boolean
function GUI.TreeNodeEx(label) end

---~ Unindent()+PopID().
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TreePop`; see the upstream documentation for the full semantics.
function GUI.TreePop() end

---~ Indent()+PushID(). Already called by TreeNode() when returning true, but you can call TreePush/TreePop yourself if desired.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::TreePush`; see the upstream documentation for the full semantics.
---@param str_id string
function GUI.TreePush(str_id) end

-- Widgets: Selectables

---Without `selected`, returns true when the item was clicked. With `selected`,
---returns the new selection state and whether it was clicked: an already
---selected item returns true as its first result in every frame, so test the
---second result to act on a click:
---    local _, pressed = GUI.Selectable(label, isCurrent)
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Selectable`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean pressed
---@overload fun(label: string, selected: boolean): selected: boolean, pressed: boolean
---@overload fun(label: string, selected: boolean, flags: integer): selected: boolean, pressed: boolean
---@overload fun(label: string, selected: boolean, flags: integer, sizeX: number, sizeY: number): selected: boolean, pressed: boolean
function GUI.Selectable(label) end

-- Widgets: List Boxes

---open a framed scrolling region.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginListBox`; see the upstream documentation for the full semantics.
---@param label string
---@param sizeX number
---@param sizeY number
---@return boolean
---@overload fun(label: string): boolean
function GUI.BeginListBox(label, sizeX, sizeY) end

---only call EndListBox() if BeginListBox() returned true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndListBox`; see the upstream documentation for the full semantics.
function GUI.EndListBox() end

---A list of items_count strings from items; returns the new selected index and whether it changed.
---items_count above #items shows #items entries; a negative count raises an error.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::ListBox`; see the upstream documentation for the full semantics.
---@param label string
---@param current_item integer
---@param items table
---@param items_count integer
---@return integer, boolean
---@overload fun(label: string, current_item: integer, items: table, items_count: integer, height_in_items: integer): integer, boolean
function GUI.ListBox(label, current_item, items, items_count) end

-- Widgets: Value() Helpers

---Widgets: Value() Helpers. - Those are merely shortcut to calling Text() with a format string. Output single value in "name: value" format (tip: freely declare more in your code to....
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::Value`; see the upstream documentation for the full semantics.
---@param prefix string
---@param b boolean
---@overload fun(prefix: string, v: integer)
---@overload fun(prefix: string, v: integer)
---@overload fun(prefix: string, v: number)
---@overload fun(prefix: string, v: number, float_format: string)
function GUI.Value(prefix, b) end

-- Widgets: Menu

---create and append to a full screen menu-bar.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginMainMenuBar`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.BeginMainMenuBar() end

---create a sub-menu entry. only call EndMenu() if this returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginMenu`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
---@overload fun(label: string, enabled: boolean): boolean
function GUI.BeginMenu(label) end

---append to menu-bar of current window (requires ImGuiWindowFlags_MenuBar flag set on parent window).
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::BeginMenuBar`; see the upstream documentation for the full semantics.
---@return boolean
function GUI.BeginMenuBar() end

---only call EndMainMenuBar() if BeginMainMenuBar() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndMainMenuBar`; see the upstream documentation for the full semantics.
function GUI.EndMainMenuBar() end

---only call EndMenu() if BeginMenu() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndMenu`; see the upstream documentation for the full semantics.
function GUI.EndMenu() end

---only call EndMenuBar() if BeginMenuBar() returns true!.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::EndMenuBar`; see the upstream documentation for the full semantics.
function GUI.EndMenuBar() end

---return true when activated.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::MenuItem`; see the upstream documentation for the full semantics.
---@param label string
---@return boolean
---@overload fun(label: string, shortcut: string): boolean
---@overload fun(label: string, shortcut: string, selected: boolean): boolean, boolean
---@overload fun(label: string, shortcut: string, selected: boolean, enabled: boolean): boolean, boolean
function GUI.MenuItem(label) end

-- Widgets: Drags

---If v_min >= v_max we have no bound.
---`format` takes at most one conversion of the widget's number type, with width and precision up to two digits; any other format falls back to the default.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragFloat`; see the upstream documentation for the full semantics.
---@param label string
---@param v number
---@return number, boolean
---@overload fun(label: string, v: number, v_speed: number): number, boolean
---@overload fun(label: string, v: number, v_speed: number, v_min: number): number, boolean
---@overload fun(label: string, v: number, v_speed: number, v_min: number, v_max: number): number, boolean
---@overload fun(label: string, v: number, v_speed: number, v_min: number, v_max: number, format: string): number, boolean
---@overload fun(label: string, v: number, v_speed: number, v_min: number, v_max: number, format: string, flags: integer): number, boolean
function GUI.DragFloat(label, v) end

---A drag field for 2 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragFloat2`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return any, boolean
---@overload fun(label: string, v: table, v_speed: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number, format: string): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number, format: string, flags: integer): any, boolean
function GUI.DragFloat2(label, v) end

---A drag field for 3 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragFloat3`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return any, boolean
---@overload fun(label: string, v: table, v_speed: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number, format: string): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number, format: string, flags: integer): any, boolean
function GUI.DragFloat3(label, v) end

---A drag field for 4 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragFloat4`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return any, boolean
---@overload fun(label: string, v: table, v_speed: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number, format: string): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: number, v_max: number, format: string, flags: integer): any, boolean
function GUI.DragFloat4(label, v) end

---If v_min >= v_max we have no bound.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragInt`; see the upstream documentation for the full semantics.
---@param label string
---@param v integer
---@return integer, boolean
---@overload fun(label: string, v: integer, v_speed: number): integer, boolean
---@overload fun(label: string, v: integer, v_speed: number, v_min: integer): integer, boolean
---@overload fun(label: string, v: integer, v_speed: number, v_min: integer, v_max: integer): integer, boolean
---@overload fun(label: string, v: integer, v_speed: number, v_min: integer, v_max: integer, format: string): integer, boolean
---@overload fun(label: string, v: integer, v_speed: number, v_min: integer, v_max: integer, format: string, flags: integer): integer, boolean
function GUI.DragInt(label, v) end

---A drag field for 2 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragInt2`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return any, boolean
---@overload fun(label: string, v: table, v_speed: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer, format: string): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer, format: string, flags: integer): any, boolean
function GUI.DragInt2(label, v) end

---A drag field for 3 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragInt3`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return any, boolean
---@overload fun(label: string, v: table, v_speed: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer, format: string): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer, format: string, flags: integer): any, boolean
function GUI.DragInt3(label, v) end

---A drag field for 4 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::DragInt4`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@return any, boolean
---@overload fun(label: string, v: table, v_speed: number): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer, format: string): any, boolean
---@overload fun(label: string, v: table, v_speed: number, v_min: integer, v_max: integer, format: string, flags: integer): any, boolean
function GUI.DragInt4(label, v) end

-- Widgets: Sliders

---A slider for an angle stored in radians and shown in degrees; returns the new value and whether it changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderAngle`; see the upstream documentation for the full semantics.
---@param label string
---@param v_rad number
---@return number, boolean
---@overload fun(label: string, v_rad: number, v_degrees_min: number): number, boolean
---@overload fun(label: string, v_rad: number, v_degrees_min: number, v_degrees_max: number): number, boolean
---@overload fun(label: string, v_rad: number, v_degrees_min: number, v_degrees_max: number, format: string): number, boolean
---@overload fun(label: string, v_rad: number, v_degrees_min: number, v_degrees_max: number, format: string, flags: integer): number, boolean
function GUI.SliderAngle(label, v_rad) end

---adjust format to decorate the value with a prefix or a suffix for in-slider labels or unit display.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderFloat`; see the upstream documentation for the full semantics.
---@param label string
---@param v number
---@param v_min number
---@param v_max number
---@return number, boolean
---@overload fun(label: string, v: number, v_min: number, v_max: number, format: string): number, boolean
---@overload fun(label: string, v: number, v_min: number, v_max: number, format: string, flags: integer): number, boolean
function GUI.SliderFloat(label, v, v_min, v_max) end

---A slider for 2 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderFloat2`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@param v_min number
---@param v_max number
---@return any, boolean
---@overload fun(label: string, v: table, v_min: number, v_max: number, format: string): any, boolean
---@overload fun(label: string, v: table, v_min: number, v_max: number, format: string, flags: integer): any, boolean
function GUI.SliderFloat2(label, v, v_min, v_max) end

---A slider for 3 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderFloat3`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@param v_min number
---@param v_max number
---@return any, boolean
---@overload fun(label: string, v: table, v_min: number, v_max: number, format: string): any, boolean
---@overload fun(label: string, v: table, v_min: number, v_max: number, format: string, flags: integer): any, boolean
function GUI.SliderFloat3(label, v, v_min, v_max) end

---A slider for 4 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderFloat4`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@param v_min number
---@param v_max number
---@return any, boolean
---@overload fun(label: string, v: table, v_min: number, v_max: number, format: string): any, boolean
---@overload fun(label: string, v: table, v_min: number, v_max: number, format: string, flags: integer): any, boolean
function GUI.SliderFloat4(label, v, v_min, v_max) end

---A slider; returns the new value and whether it changed this frame.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderInt`; see the upstream documentation for the full semantics.
---@param label string
---@param v integer
---@param v_min integer
---@param v_max integer
---@return integer, boolean
---@overload fun(label: string, v: integer, v_min: integer, v_max: integer, format: string): integer, boolean
function GUI.SliderInt(label, v, v_min, v_max) end

---A slider for 2 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderInt2`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@param v_min integer
---@param v_max integer
---@return any, boolean
---@overload fun(label: string, v: table, v_min: integer, v_max: integer, format: string): any, boolean
---@overload fun(label: string, v: table, v_min: integer, v_max: integer, format: string, flags: integer): any, boolean
function GUI.SliderInt2(label, v, v_min, v_max) end

---A slider for 3 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderInt3`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@param v_min integer
---@param v_max integer
---@return any, boolean
---@overload fun(label: string, v: table, v_min: integer, v_max: integer, format: string): any, boolean
---@overload fun(label: string, v: table, v_min: integer, v_max: integer, format: string, flags: integer): any, boolean
function GUI.SliderInt3(label, v, v_min, v_max) end

---A slider for 4 values in a table; returns them as a new table and whether they changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::SliderInt4`; see the upstream documentation for the full semantics.
---@param label string
---@param v table
---@param v_min integer
---@param v_max integer
---@return any, boolean
---@overload fun(label: string, v: table, v_min: integer, v_max: integer, format: string): any, boolean
---@overload fun(label: string, v: table, v_min: integer, v_max: integer, format: string, flags: integer): any, boolean
function GUI.SliderInt4(label, v, v_min, v_max) end

---A vertical slider of the given size; returns the new value and whether it changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::VSliderFloat`; see the upstream documentation for the full semantics.
---@param label string
---@param sizeX number
---@param sizeY number
---@param v number
---@param v_min number
---@param v_max number
---@return number, boolean
---@overload fun(label: string, sizeX: number, sizeY: number, v: number, v_min: number, v_max: number, format: string): number, boolean
---@overload fun(label: string, sizeX: number, sizeY: number, v: number, v_min: number, v_max: number, format: string, flags: integer): number, boolean
function GUI.VSliderFloat(label, sizeX, sizeY, v, v_min, v_max) end

---A vertical slider of the given size; returns the new value and whether it changed.
---
---Forwarded to Dear ImGui 1.91.5 `ImGui::VSliderInt`; see the upstream documentation for the full semantics.
---@param label string
---@param sizeX number
---@param sizeY number
---@param v integer
---@param v_min integer
---@param v_max integer
---@return integer, boolean
---@overload fun(label: string, sizeX: number, sizeY: number, v: integer, v_min: integer, v_max: integer, format: string): integer, boolean
---@overload fun(label: string, sizeX: number, sizeY: number, v: integer, v_min: integer, v_max: integer, format: string, flags: integer): integer, boolean
function GUI.VSliderInt(label, sizeX, sizeY, v, v_min, v_max) end

-- Enum tables published as globals. A *Flags entry combines with bit.bor.

---ImGuiWindowFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiWindowFlags
---@field None integer # Runtime value: 0.
---@field NoTitleBar integer # Runtime value: 1.
---@field NoResize integer # Runtime value: 2.
---@field NoMove integer # Runtime value: 4.
---@field NoScrollbar integer # Runtime value: 8.
---@field NoScrollWithMouse integer # Runtime value: 16.
---@field NoCollapse integer # Runtime value: 32.
---@field AlwaysAutoResize integer # Runtime value: 64.
---@field NoBackground integer # Runtime value: 128.
---@field NoSavedSettings integer # Runtime value: 256.
---@field NoMouseInputs integer # Runtime value: 512.
---@field MenuBar integer # Runtime value: 1024.
---@field HorizontalScrollbar integer # Runtime value: 2048.
---@field NoFocusOnAppearing integer # Runtime value: 4096.
---@field NoBringToFrontOnFocus integer # Runtime value: 8192.
---@field AlwaysVerticalScrollbar integer # Runtime value: 16384.
---@field AlwaysHorizontalScrollbar integer # Runtime value: 32768.
---@field NoNavInputs integer # Runtime value: 65536.
---@field NoNavFocus integer # Runtime value: 131072.
---@field UnsavedDocument integer # Runtime value: 262144.
---@field NoDocking integer # Runtime value: 524288.
---@field NoNav integer # Runtime value: 196608.
---@field NoDecoration integer # Runtime value: 43.
---@field NoInputs integer # Runtime value: 197120.
---@field ChildWindow integer # Runtime value: 16777216.
---@field Tooltip integer # Runtime value: 33554432.
---@field Popup integer # Runtime value: 67108864.
---@field Modal integer # Runtime value: 134217728.
---@field ChildMenu integer # Runtime value: 268435456.
---@field DockNodeHost integer # Runtime value: 536870912.
---@field AlwaysUseWindowPadding integer # Runtime value: 1073741824.
---@field NavFlattened integer # Runtime value: -2147483648. The obsolete window-flag spelling of the child flag; it is bit 31, so the negative value is expected.
---@type Api.ImGuiWindowFlags
ImGuiWindowFlags = {}

---ImGuiChildFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiChildFlags
---@field None integer # Runtime value: 0.
---@field Borders integer # Runtime value: 1.
---@field AlwaysUseWindowPadding integer # Runtime value: 2.
---@field ResizeX integer # Runtime value: 4.
---@field ResizeY integer # Runtime value: 8.
---@field AutoResizeX integer # Runtime value: 16.
---@field AutoResizeY integer # Runtime value: 32.
---@field AlwaysAutoResize integer # Runtime value: 64.
---@field FrameStyle integer # Runtime value: 128.
---@field NavFlattened integer # Runtime value: 256.
---@field Border integer # Runtime value: 1.
---@type Api.ImGuiChildFlags
ImGuiChildFlags = {}

---ImGuiItemFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiItemFlags
---@field None integer # Runtime value: 0.
---@field NoTabStop integer # Runtime value: 1.
---@field NoNav integer # Runtime value: 2.
---@field NoNavDefaultFocus integer # Runtime value: 4.
---@field ButtonRepeat integer # Runtime value: 8.
---@field AutoClosePopups integer # Runtime value: 16.
---@field AllowDuplicateId integer # Runtime value: 32.
---@type Api.ImGuiItemFlags
ImGuiItemFlags = {}

---ImGuiInputTextFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiInputTextFlags
---@field None integer # Runtime value: 0.
---@field CharsDecimal integer # Runtime value: 1.
---@field CharsHexadecimal integer # Runtime value: 2.
---@field CharsScientific integer # Runtime value: 4.
---@field CharsUppercase integer # Runtime value: 8.
---@field CharsNoBlank integer # Runtime value: 16.
---@field AllowTabInput integer # Runtime value: 32.
---@field EnterReturnsTrue integer # Runtime value: 64.
---@field EscapeClearsAll integer # Runtime value: 128.
---@field CtrlEnterForNewLine integer # Runtime value: 256.
---@field ReadOnly integer # Runtime value: 512.
---@field Password integer # Runtime value: 1024.
---@field AlwaysOverwrite integer # Runtime value: 2048.
---@field AutoSelectAll integer # Runtime value: 4096.
---@field ParseEmptyRefVal integer # Runtime value: 8192.
---@field DisplayEmptyRefVal integer # Runtime value: 16384.
---@field NoHorizontalScroll integer # Runtime value: 32768.
---@field WordWrap integer # Runtime value: 16777216. Multiline soft wrapping; preserves text bytes and disables horizontal scrolling. Not valid with Password.
---@field NoUndoRedo integer # Runtime value: 65536.
---@field CallbackCompletion integer # Runtime value: 131072.
---@field CallbackHistory integer # Runtime value: 262144.
---@field CallbackAlways integer # Runtime value: 524288.
---@field CallbackCharFilter integer # Runtime value: 1048576.
---@field CallbackResize integer # Runtime value: 2097152.
---@field CallbackEdit integer # Runtime value: 4194304.
---@type Api.ImGuiInputTextFlags
ImGuiInputTextFlags = {}

---ImGuiTreeNodeFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiTreeNodeFlags
---@field None integer # Runtime value: 0.
---@field Selected integer # Runtime value: 1.
---@field Framed integer # Runtime value: 2.
---@field AllowOverlap integer # Runtime value: 4.
---@field NoTreePushOnOpen integer # Runtime value: 8.
---@field NoAutoOpenOnLog integer # Runtime value: 16.
---@field DefaultOpen integer # Runtime value: 32.
---@field OpenOnDoubleClick integer # Runtime value: 64.
---@field OpenOnArrow integer # Runtime value: 128.
---@field Leaf integer # Runtime value: 256.
---@field Bullet integer # Runtime value: 512.
---@field FramePadding integer # Runtime value: 1024.
---@field SpanAvailWidth integer # Runtime value: 2048.
---@field SpanFullWidth integer # Runtime value: 4096.
---@field SpanTextWidth integer # Runtime value: 8192.
---@field SpanAllColumns integer # Runtime value: 16384.
---@field NavLeftJumpsBackHere integer # Runtime value: 32768.
---@field CollapsingHeader integer # Runtime value: 26.
---@field AllowItemOverlap integer # Runtime value: 4.
---@type Api.ImGuiTreeNodeFlags
ImGuiTreeNodeFlags = {}

---ImGuiPopupFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiPopupFlags
---@field None integer # Runtime value: 0.
---@field MouseButtonLeft integer # Runtime value: 0.
---@field MouseButtonRight integer # Runtime value: 1.
---@field MouseButtonMiddle integer # Runtime value: 2.
---@field MouseButtonMask_ integer # Runtime value: 31.
---@field MouseButtonDefault_ integer # Runtime value: 1.
---@field NoReopen integer # Runtime value: 32.
---@field NoOpenOverExistingPopup integer # Runtime value: 128.
---@field NoOpenOverItems integer # Runtime value: 256.
---@field AnyPopupId integer # Runtime value: 1024.
---@field AnyPopupLevel integer # Runtime value: 2048.
---@field AnyPopup integer # Runtime value: 3072.
---@type Api.ImGuiPopupFlags
ImGuiPopupFlags = {}

---ImGuiSelectableFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiSelectableFlags
---@field None integer # Runtime value: 0.
---@field NoAutoClosePopups integer # Runtime value: 1.
---@field SpanAllColumns integer # Runtime value: 2.
---@field AllowDoubleClick integer # Runtime value: 4.
---@field Disabled integer # Runtime value: 8.
---@field AllowOverlap integer # Runtime value: 16.
---@field DontClosePopups integer # Runtime value: 1.
---@field AllowItemOverlap integer # Runtime value: 16.
---@field Highlight integer # Runtime value: 32.
---@type Api.ImGuiSelectableFlags
ImGuiSelectableFlags = {}

---ImGuiComboFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiComboFlags
---@field None integer # Runtime value: 0.
---@field PopupAlignLeft integer # Runtime value: 1.
---@field HeightSmall integer # Runtime value: 2.
---@field HeightRegular integer # Runtime value: 4.
---@field HeightLarge integer # Runtime value: 8.
---@field HeightLargest integer # Runtime value: 16.
---@field NoArrowButton integer # Runtime value: 32.
---@field NoPreview integer # Runtime value: 64.
---@field WidthFitPreview integer # Runtime value: 128.
---@field HeightMask_ integer # Runtime value: 30.
---@type Api.ImGuiComboFlags
ImGuiComboFlags = {}

---ImGuiTabBarFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiTabBarFlags
---@field None integer # Runtime value: 0.
---@field Reorderable integer # Runtime value: 1.
---@field AutoSelectNewTabs integer # Runtime value: 2.
---@field TabListPopupButton integer # Runtime value: 4.
---@field NoCloseWithMiddleMouseButton integer # Runtime value: 8.
---@field NoTabListScrollingButtons integer # Runtime value: 16.
---@field NoTooltip integer # Runtime value: 32.
---@field DrawSelectedOverline integer # Runtime value: 64.
---@field FittingPolicyResizeDown integer # Runtime value: 128.
---@field FittingPolicyScroll integer # Runtime value: 256.
---@field FittingPolicyMask_ integer # Runtime value: 384.
---@field FittingPolicyDefault_ integer # Runtime value: 128.
---@type Api.ImGuiTabBarFlags
ImGuiTabBarFlags = {}

---ImGuiTabItemFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiTabItemFlags
---@field None integer # Runtime value: 0.
---@field UnsavedDocument integer # Runtime value: 1.
---@field SetSelected integer # Runtime value: 2.
---@field NoCloseWithMiddleMouseButton integer # Runtime value: 4.
---@field NoPushId integer # Runtime value: 8.
---@field NoTooltip integer # Runtime value: 16.
---@field NoReorder integer # Runtime value: 32.
---@field Leading integer # Runtime value: 64.
---@field Trailing integer # Runtime value: 128.
---@field NoAssumedClosure integer # Runtime value: 256.
---@type Api.ImGuiTabItemFlags
ImGuiTabItemFlags = {}

---ImGuiFocusedFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiFocusedFlags
---@field None integer # Runtime value: 0.
---@field ChildWindows integer # Runtime value: 1.
---@field RootWindow integer # Runtime value: 2.
---@field AnyWindow integer # Runtime value: 4.
---@field NoPopupHierarchy integer # Runtime value: 8.
---@field DockHierarchy integer # Runtime value: 16.
---@field RootAndChildWindows integer # Runtime value: 3.
---@type Api.ImGuiFocusedFlags
ImGuiFocusedFlags = {}

---ImGuiHoveredFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiHoveredFlags
---@field None integer # Runtime value: 0.
---@field ChildWindows integer # Runtime value: 1.
---@field RootWindow integer # Runtime value: 2.
---@field AnyWindow integer # Runtime value: 4.
---@field NoPopupHierarchy integer # Runtime value: 8.
---@field DockHierarchy integer # Runtime value: 16.
---@field AllowWhenBlockedByPopup integer # Runtime value: 32.
---@field AllowWhenBlockedByActiveItem integer # Runtime value: 128.
---@field AllowWhenOverlappedByItem integer # Runtime value: 256.
---@field AllowWhenOverlappedByWindow integer # Runtime value: 512.
---@field AllowWhenDisabled integer # Runtime value: 1024.
---@field NoNavOverride integer # Runtime value: 2048.
---@field AllowWhenOverlapped integer # Runtime value: 768.
---@field RectOnly integer # Runtime value: 928.
---@field RootAndChildWindows integer # Runtime value: 3.
---@field ForTooltip integer # Runtime value: 4096.
---@field Stationary integer # Runtime value: 8192.
---@field DelayNone integer # Runtime value: 16384.
---@field DelayShort integer # Runtime value: 32768.
---@field DelayNormal integer # Runtime value: 65536.
---@field NoSharedDelay integer # Runtime value: 131072.
---@type Api.ImGuiHoveredFlags
ImGuiHoveredFlags = {}

---ImGuiDockNodeFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiDockNodeFlags
---@field None integer # Runtime value: 0.
---@field KeepAliveOnly integer # Runtime value: 1.
---@field NoDockingOverCentralNode integer # Runtime value: 4.
---@field PassthruCentralNode integer # Runtime value: 8.
---@field NoDockingSplit integer # Runtime value: 16.
---@field NoResize integer # Runtime value: 32.
---@field AutoHideTabBar integer # Runtime value: 64.
---@field NoUndocking integer # Runtime value: 128.
---@field NoSplit integer # Runtime value: 16.
---@field NoDockingInCentralNode integer # Runtime value: 4.
---@type Api.ImGuiDockNodeFlags
ImGuiDockNodeFlags = {}

---ImGuiDragDropFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiDragDropFlags
---@field None integer # Runtime value: 0.
---@field SourceNoPreviewTooltip integer # Runtime value: 1.
---@field SourceNoDisableHover integer # Runtime value: 2.
---@field SourceNoHoldToOpenOthers integer # Runtime value: 4.
---@field SourceAllowNullID integer # Runtime value: 8.
---@field SourceExtern integer # Runtime value: 16.
---@field PayloadAutoExpire integer # Runtime value: 32.
---@field PayloadNoCrossContext integer # Runtime value: 64.
---@field PayloadNoCrossProcess integer # Runtime value: 128.
---@field AcceptBeforeDelivery integer # Runtime value: 1024.
---@field AcceptNoDrawDefaultRect integer # Runtime value: 2048.
---@field AcceptNoPreviewTooltip integer # Runtime value: 4096.
---@field AcceptPeekOnly integer # Runtime value: 3072.
---@field SourceAutoExpirePayload integer # Runtime value: 32.
---@type Api.ImGuiDragDropFlags
ImGuiDragDropFlags = {}

---ImGuiDataType values. One value only.
---@class Api.ImGuiDataType
---@field S8 integer # Runtime value: 0.
---@field U8 integer # Runtime value: 1.
---@field S16 integer # Runtime value: 2.
---@field U16 integer # Runtime value: 3.
---@field S32 integer # Runtime value: 4.
---@field U32 integer # Runtime value: 5.
---@field S64 integer # Runtime value: 6.
---@field U64 integer # Runtime value: 7.
---@field Float integer # Runtime value: 8.
---@field Double integer # Runtime value: 9.
---@field Bool integer # Runtime value: 10.
---@field COUNT integer # Runtime value: 11.
---@type Api.ImGuiDataType
ImGuiDataType = {}

---ImGuiDir values. One value only.
---@class Api.ImGuiDir
---@field None integer # Runtime value: -1.
---@field Left integer # Runtime value: 0.
---@field Right integer # Runtime value: 1.
---@field Up integer # Runtime value: 2.
---@field Down integer # Runtime value: 3.
---@field COUNT integer # Runtime value: 4.
---@type Api.ImGuiDir
ImGuiDir = {}

---ImGuiSortDirection values. One value only.
---@class Api.ImGuiSortDirection
---@field None integer # Runtime value: 0.
---@field Ascending integer # Runtime value: 1.
---@field Descending integer # Runtime value: 2.
---@type Api.ImGuiSortDirection
ImGuiSortDirection = {}

---ImGuiInputFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiInputFlags
---@field None integer # Runtime value: 0.
---@field Repeat integer # Runtime value: 1.
---@field RouteActive integer # Runtime value: 1024.
---@field RouteFocused integer # Runtime value: 2048.
---@field RouteGlobal integer # Runtime value: 4096.
---@field RouteAlways integer # Runtime value: 8192.
---@field RouteOverFocused integer # Runtime value: 16384.
---@field RouteOverActive integer # Runtime value: 32768.
---@field RouteUnlessBgFocused integer # Runtime value: 65536.
---@field RouteFromRootWindow integer # Runtime value: 131072.
---@field Tooltip integer # Runtime value: 262144.
---@type Api.ImGuiInputFlags
ImGuiInputFlags = {}

---ImGuiConfigFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiConfigFlags
---@field None integer # Runtime value: 0.
---@field NavEnableKeyboard integer # Runtime value: 1.
---@field NavEnableGamepad integer # Runtime value: 2.
---@field NoMouse integer # Runtime value: 16.
---@field NoMouseCursorChange integer # Runtime value: 32.
---@field NoKeyboard integer # Runtime value: 64.
---@field DockingEnable integer # Runtime value: 128.
---@field ViewportsEnable integer # Runtime value: 1024.
---@field DpiEnableScaleViewports integer # Runtime value: 16384.
---@field DpiEnableScaleFonts integer # Runtime value: 32768.
---@field IsSRGB integer # Runtime value: 1048576.
---@field IsTouchScreen integer # Runtime value: 2097152.
---@field NavEnableSetMousePos integer # Runtime value: 4.
---@field NavNoCaptureKeyboard integer # Runtime value: 8.
---@type Api.ImGuiConfigFlags
ImGuiConfigFlags = {}

---ImGuiBackendFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiBackendFlags
---@field None integer # Runtime value: 0.
---@field HasGamepad integer # Runtime value: 1.
---@field HasMouseCursors integer # Runtime value: 2.
---@field HasSetMousePos integer # Runtime value: 4.
---@field RendererHasVtxOffset integer # Runtime value: 8.
---@field PlatformHasViewports integer # Runtime value: 1024.
---@field HasMouseHoveredViewport integer # Runtime value: 2048.
---@field RendererHasViewports integer # Runtime value: 4096.
---@type Api.ImGuiBackendFlags
ImGuiBackendFlags = {}

---ImGuiCol values. One value only.
---@class Api.ImGuiCol
---@field Text integer # Runtime value: 0.
---@field TextDisabled integer # Runtime value: 1.
---@field WindowBg integer # Runtime value: 2.
---@field ChildBg integer # Runtime value: 3.
---@field PopupBg integer # Runtime value: 4.
---@field Border integer # Runtime value: 5.
---@field BorderShadow integer # Runtime value: 6.
---@field FrameBg integer # Runtime value: 7.
---@field FrameBgHovered integer # Runtime value: 8.
---@field FrameBgActive integer # Runtime value: 9.
---@field TitleBg integer # Runtime value: 10.
---@field TitleBgActive integer # Runtime value: 11.
---@field TitleBgCollapsed integer # Runtime value: 12.
---@field MenuBarBg integer # Runtime value: 13.
---@field ScrollbarBg integer # Runtime value: 14.
---@field ScrollbarGrab integer # Runtime value: 15.
---@field ScrollbarGrabHovered integer # Runtime value: 16.
---@field ScrollbarGrabActive integer # Runtime value: 17.
---@field CheckMark integer # Runtime value: 18.
---@field SliderGrab integer # Runtime value: 19.
---@field SliderGrabActive integer # Runtime value: 20.
---@field Button integer # Runtime value: 21.
---@field ButtonHovered integer # Runtime value: 22.
---@field ButtonActive integer # Runtime value: 23.
---@field Header integer # Runtime value: 24.
---@field HeaderHovered integer # Runtime value: 25.
---@field HeaderActive integer # Runtime value: 26.
---@field Separator integer # Runtime value: 27.
---@field SeparatorHovered integer # Runtime value: 28.
---@field SeparatorActive integer # Runtime value: 29.
---@field ResizeGrip integer # Runtime value: 30.
---@field ResizeGripHovered integer # Runtime value: 31.
---@field ResizeGripActive integer # Runtime value: 32.
---@field TabHovered integer # Runtime value: 33.
---@field Tab integer # Runtime value: 34.
---@field TabSelected integer # Runtime value: 35.
---@field TabSelectedOverline integer # Runtime value: 36.
---@field TabDimmed integer # Runtime value: 37.
---@field TabDimmedSelected integer # Runtime value: 38.
---@field TabDimmedSelectedOverline integer # Runtime value: 39.
---@field DockingPreview integer # Runtime value: 40.
---@field DockingEmptyBg integer # Runtime value: 41.
---@field PlotLines integer # Runtime value: 42.
---@field PlotLinesHovered integer # Runtime value: 43.
---@field PlotHistogram integer # Runtime value: 44.
---@field PlotHistogramHovered integer # Runtime value: 45.
---@field TableHeaderBg integer # Runtime value: 46.
---@field TableBorderStrong integer # Runtime value: 47.
---@field TableBorderLight integer # Runtime value: 48.
---@field TableRowBg integer # Runtime value: 49.
---@field TableRowBgAlt integer # Runtime value: 50.
---@field TextLink integer # Runtime value: 51.
---@field TextSelectedBg integer # Runtime value: 52.
---@field DragDropTarget integer # Runtime value: 53.
---@field NavCursor integer # Runtime value: 54.
---@field NavWindowingHighlight integer # Runtime value: 55.
---@field NavWindowingDimBg integer # Runtime value: 56.
---@field ModalWindowDimBg integer # Runtime value: 57.
---@field COUNT integer # Runtime value: 58.
---@field NavHighlight integer # Runtime value: 54.
---@field TabActive integer # Runtime value: 35.
---@field TabUnfocused integer # Runtime value: 37.
---@field TabUnfocusedActive integer # Runtime value: 38.
---@type Api.ImGuiCol
ImGuiCol = {}

---ImGuiStyleVar values. One value only.
---@class Api.ImGuiStyleVar
---@field Alpha integer # Runtime value: 0.
---@field DisabledAlpha integer # Runtime value: 1.
---@field WindowPadding integer # Runtime value: 2.
---@field WindowRounding integer # Runtime value: 3.
---@field WindowBorderSize integer # Runtime value: 4.
---@field WindowMinSize integer # Runtime value: 5.
---@field WindowTitleAlign integer # Runtime value: 6.
---@field ChildRounding integer # Runtime value: 7.
---@field ChildBorderSize integer # Runtime value: 8.
---@field PopupRounding integer # Runtime value: 9.
---@field PopupBorderSize integer # Runtime value: 10.
---@field FramePadding integer # Runtime value: 11.
---@field FrameRounding integer # Runtime value: 12.
---@field FrameBorderSize integer # Runtime value: 13.
---@field ItemSpacing integer # Runtime value: 14.
---@field ItemInnerSpacing integer # Runtime value: 15.
---@field IndentSpacing integer # Runtime value: 16.
---@field CellPadding integer # Runtime value: 17.
---@field ScrollbarSize integer # Runtime value: 18.
---@field ScrollbarRounding integer # Runtime value: 19.
---@field GrabMinSize integer # Runtime value: 20.
---@field GrabRounding integer # Runtime value: 21.
---@field TabRounding integer # Runtime value: 22.
---@field TabBorderSize integer # Runtime value: 23.
---@field TabBarBorderSize integer # Runtime value: 24.
---@field TabBarOverlineSize integer # Runtime value: 25.
---@field TableAngledHeadersAngle integer # Runtime value: 26.
---@field TableAngledHeadersTextAlign integer # Runtime value: 27.
---@field ButtonTextAlign integer # Runtime value: 28.
---@field SelectableTextAlign integer # Runtime value: 29.
---@field SeparatorTextBorderSize integer # Runtime value: 30.
---@field SeparatorTextAlign integer # Runtime value: 31.
---@field SeparatorTextPadding integer # Runtime value: 32.
---@field DockingSeparatorSize integer # Runtime value: 33.
---@field COUNT integer # Runtime value: 34.
---@type Api.ImGuiStyleVar
ImGuiStyleVar = {}

---ImGuiButtonFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiButtonFlags
---@field None integer # Runtime value: 0.
---@field MouseButtonLeft integer # Runtime value: 1.
---@field MouseButtonRight integer # Runtime value: 2.
---@field MouseButtonMiddle integer # Runtime value: 4.
---@field MouseButtonMask_ integer # Runtime value: 7.
---@field EnableNav integer # Runtime value: 8.
---@type Api.ImGuiButtonFlags
ImGuiButtonFlags = {}

---ImGuiColorEditFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiColorEditFlags
---@field None integer # Runtime value: 0.
---@field NoAlpha integer # Runtime value: 2.
---@field NoPicker integer # Runtime value: 4.
---@field NoOptions integer # Runtime value: 8.
---@field NoSmallPreview integer # Runtime value: 16.
---@field NoInputs integer # Runtime value: 32.
---@field NoTooltip integer # Runtime value: 64.
---@field NoLabel integer # Runtime value: 128.
---@field NoSidePreview integer # Runtime value: 256.
---@field NoDragDrop integer # Runtime value: 512.
---@field NoBorder integer # Runtime value: 1024.
---@field AlphaBar integer # Runtime value: 65536.
---@field AlphaPreview integer # Runtime value: 131072.
---@field AlphaPreviewHalf integer # Runtime value: 262144.
---@field HDR integer # Runtime value: 524288.
---@field DisplayRGB integer # Runtime value: 1048576.
---@field DisplayHSV integer # Runtime value: 2097152.
---@field DisplayHex integer # Runtime value: 4194304.
---@field Uint8 integer # Runtime value: 8388608.
---@field Float integer # Runtime value: 16777216.
---@field PickerHueBar integer # Runtime value: 33554432.
---@field PickerHueWheel integer # Runtime value: 67108864.
---@field InputRGB integer # Runtime value: 134217728.
---@field InputHSV integer # Runtime value: 268435456.
---@field DefaultOptions_ integer # Runtime value: 177209344.
---@field DisplayMask_ integer # Runtime value: 7340032.
---@field DataTypeMask_ integer # Runtime value: 25165824.
---@field PickerMask_ integer # Runtime value: 100663296.
---@field InputMask_ integer # Runtime value: 402653184.
---@type Api.ImGuiColorEditFlags
ImGuiColorEditFlags = {}

---ImGuiSliderFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiSliderFlags
---@field None integer # Runtime value: 0.
---@field AlwaysClamp integer # Runtime value: 1536.
---@field Logarithmic integer # Runtime value: 32.
---@field NoRoundToFormat integer # Runtime value: 64.
---@field NoInput integer # Runtime value: 128.
---@field WrapAround integer # Runtime value: 256.
---@field InvalidMask_ integer # Runtime value: 1879048207.
---@field ClampOnInput integer # Runtime value: 512.
---@field ClampZeroRange integer # Runtime value: 1024.
---@type Api.ImGuiSliderFlags
ImGuiSliderFlags = {}

---ImGuiTableFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiTableFlags
---@field None integer # Runtime value: 0.
---@field Resizable integer # Runtime value: 1.
---@field Reorderable integer # Runtime value: 2.
---@field Hideable integer # Runtime value: 4.
---@field Sortable integer # Runtime value: 8.
---@field NoSavedSettings integer # Runtime value: 16.
---@field ContextMenuInBody integer # Runtime value: 32.
---@field RowBg integer # Runtime value: 64.
---@field BordersInnerH integer # Runtime value: 128.
---@field BordersOuterH integer # Runtime value: 256.
---@field BordersInnerV integer # Runtime value: 512.
---@field BordersOuterV integer # Runtime value: 1024.
---@field BordersH integer # Runtime value: 384.
---@field BordersV integer # Runtime value: 1536.
---@field BordersInner integer # Runtime value: 640.
---@field BordersOuter integer # Runtime value: 1280.
---@field Borders integer # Runtime value: 1920.
---@field NoBordersInBody integer # Runtime value: 2048.
---@field NoBordersInBodyUntilResize integer # Runtime value: 4096.
---@field SizingFixedFit integer # Runtime value: 8192.
---@field SizingFixedSame integer # Runtime value: 16384.
---@field SizingStretchProp integer # Runtime value: 24576.
---@field SizingStretchSame integer # Runtime value: 32768.
---@field NoHostExtendX integer # Runtime value: 65536.
---@field NoHostExtendY integer # Runtime value: 131072.
---@field NoKeepColumnsVisible integer # Runtime value: 262144.
---@field PreciseWidths integer # Runtime value: 524288.
---@field NoClip integer # Runtime value: 1048576.
---@field PadOuterX integer # Runtime value: 2097152.
---@field NoPadOuterX integer # Runtime value: 4194304.
---@field NoPadInnerX integer # Runtime value: 8388608.
---@field ScrollX integer # Runtime value: 16777216.
---@field ScrollY integer # Runtime value: 33554432.
---@field SortMulti integer # Runtime value: 67108864.
---@field SortTristate integer # Runtime value: 134217728.
---@field HighlightHoveredColumn integer # Runtime value: 268435456.
---@field SizingMask_ integer # Runtime value: 57344.
---@type Api.ImGuiTableFlags
ImGuiTableFlags = {}

---ImGuiTableColumnFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiTableColumnFlags
---@field None integer # Runtime value: 0.
---@field Disabled integer # Runtime value: 1.
---@field DefaultHide integer # Runtime value: 2.
---@field DefaultSort integer # Runtime value: 4.
---@field WidthStretch integer # Runtime value: 8.
---@field WidthFixed integer # Runtime value: 16.
---@field NoResize integer # Runtime value: 32.
---@field NoReorder integer # Runtime value: 64.
---@field NoHide integer # Runtime value: 128.
---@field NoClip integer # Runtime value: 256.
---@field NoSort integer # Runtime value: 512.
---@field NoSortAscending integer # Runtime value: 1024.
---@field NoSortDescending integer # Runtime value: 2048.
---@field NoHeaderLabel integer # Runtime value: 4096.
---@field NoHeaderWidth integer # Runtime value: 8192.
---@field PreferSortAscending integer # Runtime value: 16384.
---@field PreferSortDescending integer # Runtime value: 32768.
---@field IndentEnable integer # Runtime value: 65536.
---@field IndentDisable integer # Runtime value: 131072.
---@field AngledHeader integer # Runtime value: 262144.
---@field IsEnabled integer # Runtime value: 16777216.
---@field IsVisible integer # Runtime value: 33554432.
---@field IsSorted integer # Runtime value: 67108864.
---@field IsHovered integer # Runtime value: 134217728.
---@field WidthMask_ integer # Runtime value: 24.
---@field IndentMask_ integer # Runtime value: 196608.
---@field StatusMask_ integer # Runtime value: 251658240.
---@field NoDirectResize_ integer # Runtime value: 1073741824.
---@type Api.ImGuiTableColumnFlags
ImGuiTableColumnFlags = {}

---ImGuiTableRowFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiTableRowFlags
---@field None integer # Runtime value: 0.
---@field Headers integer # Runtime value: 1.
---@type Api.ImGuiTableRowFlags
ImGuiTableRowFlags = {}

---ImGuiMouseButton values. One value only.
---@class Api.ImGuiMouseButton
---@field Left integer # Runtime value: 0.
---@field Right integer # Runtime value: 1.
---@field Middle integer # Runtime value: 2.
---@field COUNT integer # Runtime value: 5.
---@type Api.ImGuiMouseButton
ImGuiMouseButton = {}

---ImGuiMouseCursor values. One value only.
---@class Api.ImGuiMouseCursor
---@field None integer # Runtime value: -1.
---@field Arrow integer # Runtime value: 0.
---@field TextInput integer # Runtime value: 1.
---@field ResizeAll integer # Runtime value: 2.
---@field ResizeNS integer # Runtime value: 3.
---@field ResizeEW integer # Runtime value: 4.
---@field ResizeNESW integer # Runtime value: 5.
---@field ResizeNWSE integer # Runtime value: 6.
---@field Hand integer # Runtime value: 7.
---@field NotAllowed integer # Runtime value: 8.
---@field COUNT integer # Runtime value: 9.
---@type Api.ImGuiMouseCursor
ImGuiMouseCursor = {}

---ImGuiMouseSource values. One value only.
---@class Api.ImGuiMouseSource
---@field Mouse integer # Runtime value: 0.
---@field TouchScreen integer # Runtime value: 1.
---@field Pen integer # Runtime value: 2.
---@field COUNT integer # Runtime value: 3.
---@type Api.ImGuiMouseSource
ImGuiMouseSource = {}

---ImGuiCond values. One value only.
---@class Api.ImGuiCond
---@field None integer # Runtime value: 0.
---@field Always integer # Runtime value: 1.
---@field Once integer # Runtime value: 2.
---@field FirstUseEver integer # Runtime value: 4.
---@field Appearing integer # Runtime value: 8.
---@type Api.ImGuiCond
ImGuiCond = {}

---ImGuiTableBgTarget values. One value only.
---@class Api.ImGuiTableBgTarget
---@field None integer # Runtime value: 0.
---@field RowBg0 integer # Runtime value: 1.
---@field RowBg1 integer # Runtime value: 2.
---@field CellBg integer # Runtime value: 3.
---@type Api.ImGuiTableBgTarget
ImGuiTableBgTarget = {}

---ImGuiMultiSelectFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiMultiSelectFlags
---@field None integer # Runtime value: 0.
---@field SingleSelect integer # Runtime value: 1.
---@field NoSelectAll integer # Runtime value: 2.
---@field NoRangeSelect integer # Runtime value: 4.
---@field NoAutoSelect integer # Runtime value: 8.
---@field NoAutoClear integer # Runtime value: 16.
---@field NoAutoClearOnReselect integer # Runtime value: 32.
---@field BoxSelect1d integer # Runtime value: 64.
---@field BoxSelect2d integer # Runtime value: 128.
---@field BoxSelectNoScroll integer # Runtime value: 256.
---@field ClearOnEscape integer # Runtime value: 512.
---@field ClearOnClickVoid integer # Runtime value: 1024.
---@field ScopeWindow integer # Runtime value: 2048.
---@field ScopeRect integer # Runtime value: 4096.
---@field SelectOnClick integer # Runtime value: 8192.
---@field SelectOnClickRelease integer # Runtime value: 16384.
---@field NavWrapX integer # Runtime value: 65536.
---@type Api.ImGuiMultiSelectFlags
ImGuiMultiSelectFlags = {}

---ImGuiSelectionRequestType values. One value only.
---@class Api.ImGuiSelectionRequestType
---@field None integer # Runtime value: 0.
---@field SetAll integer # Runtime value: 1.
---@field SetRange integer # Runtime value: 2.
---@type Api.ImGuiSelectionRequestType
ImGuiSelectionRequestType = {}

---ImGuiViewportFlags values. Flags; combine with bit.bor.
---@class Api.ImGuiViewportFlags
---@field None integer # Runtime value: 0.
---@field IsPlatformWindow integer # Runtime value: 1.
---@field IsPlatformMonitor integer # Runtime value: 2.
---@field OwnedByApp integer # Runtime value: 4.
---@field NoDecoration integer # Runtime value: 8.
---@field NoTaskBarIcon integer # Runtime value: 16.
---@field NoFocusOnAppearing integer # Runtime value: 32.
---@field NoFocusOnClick integer # Runtime value: 64.
---@field NoInputs integer # Runtime value: 128.
---@field NoRendererClear integer # Runtime value: 256.
---@field NoAutoMerge integer # Runtime value: 512.
---@field TopMost integer # Runtime value: 1024.
---@field CanHostOtherWindows integer # Runtime value: 2048.
---@field IsMinimized integer # Runtime value: 4096.
---@field IsFocused integer # Runtime value: 8192.
---@type Api.ImGuiViewportFlags
ImGuiViewportFlags = {}

