--- Project: Resilience action box: the Q menu drawn as a numbered command list on the left of the screen, picked with the number keys or the mouse, in place of Z-City's radial wheel.
---@class hg.ActionBox
hg = hg or {}
hg.ActionBox = hg.ActionBox or {}

local ActionBox = hg.ActionBox

--- Most entries one page shows, matching the number keys 1 to 9.
ActionBox.MAX_ENTRIES = 9

--- Seconds between refreshes of the entries while the default Q menu is open.
ActionBox.REFRESH_INTERVAL = 0.25

--- Seconds the box takes to fade and slide in or out.
ActionBox.FADE_TIME = 0.12

--- Releasing the menu key sooner than this after opening leaves the box open, so a quick tap works like TF2's voice menu.
ActionBox.TAP_TIME = 0.3

local colBox = Color(32, 29, 27, 225)
local colBoxEdge = Color(92, 82, 72, 255)
local colTitle = Color(236, 227, 203)
local colItem = Color(222, 212, 190)
local colNumber = Color(232, 160, 72)
local colHover = Color(120, 72, 40, 200)
local colDim = Color(150, 140, 125)
local colRoleDefault = Color(128, 0, 0)

--- Creates the box fonts at a size that follows the screen height.
---@realm client
function ActionBox.CreateFonts()
    local scale = ScrH() / 1080

    surface.CreateFont("hg.ActionBox.Title", {
        font = "Roboto",
        size = math.max(18, math.Round(30 * scale)),
        weight = 800,
        extended = true,
    })

    surface.CreateFont("hg.ActionBox.Subtitle", {
        font = "Roboto",
        size = math.max(14, math.Round(20 * scale)),
        weight = 600,
        extended = true,
    })

    surface.CreateFont("hg.ActionBox.Item", {
        font = "Roboto",
        size = math.max(15, math.Round(23 * scale)),
        weight = 600,
        extended = true,
    })
end

ActionBox.CreateFonts()

hook.Add("OnScreenSizeChanged", "hg.ActionBox.Fonts", ActionBox.CreateFonts)

--- Returns whether the local player is in too much pain or too dazed to think straight, which garbles the menu like the old wheel did.
---@realm client
---@return boolean
function ActionBox.IsDazed()
    local organism = IsValid(lply) and lply.organism

    return organism and organism.pain and (organism.pain > 100 or organism.brain > 0.2) or false
end

--- Refills the default Q menu entries from every radialOptions hook, the same source the wheel used.
---@realm client
function ActionBox.CollectDefaultOptions()
    hg.radialOptions = {}

    local functions = hook.GetTable()["radialOptions"]

    if ( !functions ) then return end

    for _, func in SortedPairs(functions) do
        func()
    end
end

--- Returns the entries the box should list right now: the sub-choices of an open group, or the top-level entries.
---@realm client
---@return table entries Each entry is {text = string, icon = IMaterial|nil, color = Color|nil, option = table, subIndex = number|nil, group = boolean}
function ActionBox.GetEntries()
    local state = ActionBox.state

    if ( !state ) then return {} end

    if ( state.dazed ) then
        return {
            {
                text = hg.get_status_message and hg.get_status_message(lply) or "...",
                option = {function() RunConsoleCommand("hg_phrase") end},
            },
        }
    end

    local entries = {}

    if ( state.group ) then
        for i, label in ipairs(state.group[4] or {}) do
            table.insert(entries, {text = tostring(label), option = state.group, subIndex = i})
        end

        return entries
    end

    for _, option in ipairs(state.options or {}) do
        table.insert(entries, {
            text = option[2] or "",
            icon = option[5],
            color = option[6],
            option = option,
            group = option[3] == true,
        })
    end

    return entries
end

--- Returns the entries on the current page: up to nine, or eight plus a "More..." entry when the list is longer.
---@realm client
---@return table visible
function ActionBox.GetVisibleEntries()
    local state = ActionBox.state
    local entries = ActionBox.GetEntries()

    if ( !state or #entries <= ActionBox.MAX_ENTRIES ) then
        return entries
    end

    local perPage = ActionBox.MAX_ENTRIES - 1
    local pages = math.ceil(#entries / perPage)

    state.page = math.Clamp(state.page or 1, 1, pages)

    local visible = {}

    for i = (state.page - 1) * perPage + 1, math.min(state.page * perPage, #entries) do
        table.insert(visible, entries[i])
    end

    table.insert(visible, {text = "More... (" .. state.page .. "/" .. pages .. ")", more = true})

    return visible
end

--- Opens the box with the given entries, or with the default Q menu when none are given; returns the panel, which closes with :Close().
---@realm client
---@param options table|nil Entries in the wheel's format: {func, text, isGroup, groupLabels, icon, color, selectColor}
---@param bAutoClose boolean|nil Keep the box open after a pick, for menus that close themselves
---@return Panel
function ActionBox.Open(options, bAutoClose)
    if ( IsValid(MENUPANELHUYHUY) ) then
        MENUPANELHUYHUY:Remove()
    end

    if ( !options ) then
        ActionBox.CollectDefaultOptions()
    end

    hg.radialOptions = options or hg.radialOptions

    ActionBox.state = {
        options = hg.radialOptions,
        bDefault = options == nil,
        bAutoClose = bAutoClose,
        dazed = ActionBox.IsDazed(),
        group = nil,
        page = 1,
        hovered = nil,
        nextRefresh = 0,
        openedAt = RealTime(),
    }

    local panel = vgui.Create("DPanel")
    panel:SetPos(0, 0)
    panel:SetSize(ScrW(), ScrH())
    panel:MakePopup()
    panel:SetKeyboardInputEnabled(false)
    panel:SetAlpha(0)
    panel:AlphaTo(255, ActionBox.FADE_TIME)
    panel.bAutoClose = bAutoClose
    panel.Paint = ActionBox.Paint
    panel.Think = ActionBox.Think

    function panel:Close()
        if ( !IsValid(self) ) then return end

        ActionBox.state = nil

        self:AlphaTo(0, ActionBox.FADE_TIME * 0.5, 0, function()
            if ( IsValid(self) ) then
                self:Remove()
            end
        end)
    end

    MENUPANELHUYHUY = panel

    return panel
end

--- Keeps the default Q menu's entries up to date while it is open, as the wheel did.
---@realm client
function ActionBox.Think()
    local state = ActionBox.state

    if ( !state or !state.bDefault or state.group or RealTime() < state.nextRefresh ) then return end

    state.nextRefresh = RealTime() + ActionBox.REFRESH_INTERVAL
    ActionBox.CollectDefaultOptions()
    state.options = hg.radialOptions
end

--- Returns the box's position and size and the height of one entry row for the given entry count.
---@realm client
---@param count number
---@return number x, number y, number w, number h, number rowH, number headerH
function ActionBox.GetLayout(count)
    surface.SetFont("hg.ActionBox.Item")

    local _, itemH = surface.GetTextSize("Ag")
    local rowH = math.Round(itemH * 1.35)
    local headerH = math.Round(rowH * 2.3)
    local w = math.Round(ScrW() * 0.22)
    local h = headerH + rowH * math.max(count, 1) + math.Round(rowH * 1.4)
    local x = math.Round(ScrW() * 0.02)
    local y = math.Round(ScrH() * 0.5 - h * 0.5)

    return x, y, w, h, rowH, headerH
end

--- Draws the box: the player's name and role as the title, then the numbered entries and a hint line.
---@realm client
---@param panel Panel
---@param w number
---@param h number
function ActionBox.Paint(panel, w, h)
    local state = ActionBox.state

    if ( !state ) then return end

    local entries = ActionBox.GetVisibleEntries()
    local x, y, boxW, boxH, rowH, headerH = ActionBox.GetLayout(#entries)
    local slide = math.Clamp((RealTime() - state.openedAt) / ActionBox.FADE_TIME, 0, 1)

    x = x - math.Round((1 - slide) * 16)

    draw.RoundedBox(8, x - 2, y - 2, boxW + 4, boxH + 4, colBoxEdge)
    draw.RoundedBox(8, x, y, boxW, boxH, colBox)

    local pad = math.Round(rowH * 0.55)
    local title = state.group and (state.group[2] or "") or (IsValid(lply) and lply:GetPlayerName() or "")
    local subtitle = state.group and "Choose one" or (lply.role and lply.role.name or "")
    local subtitleColor = state.group and colDim or (lply.role and lply.role.color or colRoleDefault)

    draw.SimpleText(title, "hg.ActionBox.Title", x + pad, y + pad, colTitle, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText(subtitle, "hg.ActionBox.Subtitle", x + pad, y + pad + rowH, subtitleColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

    local mouseX, mouseY = input.GetCursorPos()
    local hovered

    for i, entry in ipairs(entries) do
        local rowY = y + headerH + (i - 1) * rowH
        local bHover = mouseX >= x and mouseX <= x + boxW and mouseY >= rowY and mouseY < rowY + rowH

        if ( bHover ) then
            hovered = i
            draw.RoundedBox(4, x + 4, rowY, boxW - 8, rowH, colHover)
        end

        if ( entry.color and IsColor(entry.color) ) then
            surface.SetDrawColor(entry.color.r, entry.color.g, entry.color.b, 255)
            surface.DrawRect(x + 4, rowY + 3, 3, rowH - 6)
        end

        local textX = x + pad

        draw.SimpleText(i .. ".", "hg.ActionBox.Item", textX, rowY + rowH * 0.5, colNumber, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        textX = textX + math.Round(rowH * 1.1)

        if ( entry.icon ) then
            local iconSize = rowH - 6

            surface.SetMaterial(entry.icon)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(textX, rowY + 3, iconSize, iconSize)
            textX = textX + iconSize + 6
        end

        local label = entry.text != "" and entry.text or (entry.icon and "" or "...")

        if ( entry.group ) then
            label = label .. "  >"
        end

        draw.SimpleText(label, "hg.ActionBox.Item", textX, rowY + rowH * 0.5, colItem, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    state.hovered = hovered

    local hint = state.group and "0. Back" or "0. Cancel"

    draw.SimpleText(hint, "hg.ActionBox.Item", x + pad, y + boxH - math.Round(rowH * 0.9), colDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

--- Runs one entry, opening its sub-list when it is a group, and closes the box the same way the wheel did afterwards.
---@realm client
---@param index number Position of the entry in the list
---@param mouseClick number 1 for a left click or key press, 2 for a right click
function ActionBox.Choose(index, mouseClick)
    local state = ActionBox.state
    local panel = MENUPANELHUYHUY

    if ( !state or !IsValid(panel) ) then return end

    local entry = ActionBox.GetVisibleEntries()[index]

    if ( !entry ) then return end

    if ( entry.more ) then
        state.page = (state.page or 1) + 1

        if ( (state.page - 1) * (ActionBox.MAX_ENTRIES - 1) >= #ActionBox.GetEntries() ) then
            state.page = 1
        end

        return
    end

    if ( entry.group ) then
        state.group = entry.option
        state.page = 1
        state.hovered = nil

        return
    end

    hook.Run("RadialMenuPressed")

    local func = entry.option[1]
    local keepOpen

    if ( isfunction(func) ) then
        keepOpen = func(mouseClick, entry.subIndex or 1)
    end

    if ( keepOpen != -1 and IsValid(panel) and mouseClick != (keepOpen or 2) and !panel.bAutoClose ) then
        panel:Close()
    end
end

--- Handles the wheel's old "press": runs the entry under the mouse, or closes the box when nothing is hovered, unless the menu key was only tapped.
---@realm client
---@param mouseClick number 1 for a left click or releasing the menu key, 2 for a right click
function ActionBox.Press(mouseClick)
    local state = ActionBox.state
    local panel = MENUPANELHUYHUY

    if ( !state or !IsValid(panel) ) then return end

    if ( state.hovered ) then
        ActionBox.Choose(state.hovered, mouseClick)

        return
    end

    if ( RealTime() - state.openedAt < ActionBox.TAP_TIME ) then return end

    if ( mouseClick == 1 and !panel.bAutoClose ) then
        hook.Run("RadialMenuPressed")
        panel:Close()
    end
end

--- Goes back from a group to the main list, or closes the box from the main list.
---@realm client
function ActionBox.Back()
    local state = ActionBox.state

    if ( !state ) then return end

    if ( state.group ) then
        state.group = nil
        state.page = 1

        return
    end

    hook.Run("RadialMenuPressed")

    if ( IsValid(MENUPANELHUYHUY) ) then
        MENUPANELHUYHUY:Close()
    end
end

--- Turns the number keys into picks while the box is open: slot1 to slot9 choose an entry and slot10 (the 0 key) goes back.
---@realm client
---@param ply Player
---@param bind string
---@param pressed boolean
---@return boolean|nil
function ActionBox.HandleBind(ply, bind, pressed)
    if ( !ActionBox.state or !IsValid(MENUPANELHUYHUY) or !pressed ) then return end

    local slot = tonumber(string.match(bind, "^slot(%d+)$"))

    if ( !slot ) then return end

    if ( slot == 10 or slot == 0 ) then
        ActionBox.Back()
    else
        ActionBox.Choose(slot, 1)
    end

    return true
end

hook.Add("PlayerBindPress", "hg.ActionBox.Numbers", ActionBox.HandleBind)
