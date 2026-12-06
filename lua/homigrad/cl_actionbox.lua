--- Project: Resilience action box: the Q menu drawn as a numbered command list on the left of the screen in Z-City's own interface style, picked with the number keys or the mouse, in place of the radial wheel.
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

local colBox = Color(0, 0, 0, 175)
local colOutline = Color(255, 0, 0, 128)
local colTitle = Color(255, 255, 255)
local colItem = Color(235, 235, 235)
local colNumber = Color(150, 150, 150)
local colHover = Color(176, 40, 40, 100)
local colDim = Color(130, 130, 130)
local colRoleDefault = Color(128, 0, 0)

--- Categories of the default Q menu in the order they are listed; only categories with something in them are shown.
---@type table[]
ActionBox.CATEGORIES = {
    {key = "weapon", name = "Weapon"},
    {key = "gear", name = "Gear"},
    {key = "medical", name = "Medical"},
    {key = "crafting", name = "Crafting"},
    {key = "talk", name = "Talk"},
    {key = "role", name = "Role"},
    {key = "other", name = "Other"},
}

--- Category of each radialOptions hook, keyed by hook name; hooks not listed land in Other so nothing disappears.
---@type table<string, string>
ActionBox.HOOK_CATEGORIES = {
    ReloadOnFloor = "weapon",
    PlaceBipod = "weapon",
    weapon_manipulations = "weapon",
    ["77"] = "weapon",
    ["hg-ammomenu"] = "weapon",
    equipment = "gear",
    ["9NVG"] = "gear",
    ["1_zc_equipment"] = "gear",
    takearrow = "gear",
    DislocatedJoint = "medical",
    DislocatedJoint2 = "medical",
    DislocatedJaw = "medical",
    EngineerCraft = "crafting",
    tape_shard = "crafting",
    spear = "crafting",
    ["4"] = "talk",
    ["7"] = "talk",
    ["4.voices"] = "talk",
    CommanderSupportOptions = "role",
    CommanderSupplyMenu = "role",
    CMB_Airstrike = "role",
    scanprey = "role",
}

--- Hooks whose entries also sit on the first page above the categories, one key press away.
---@type table<string, boolean>
ActionBox.QUICK_HOOKS = {
    ["4"] = true,
    ["4.voices"] = true,
    ReloadOnFloor = true,
    ["77"] = true,
}

--- Hooks left out of the Q menu entirely: the snake that followed the cursor.
---@type table<string, boolean>
ActionBox.SKIPPED_HOOKS = {
    zmeyka_test = true,
}

--- Font for the box title.
ActionBox.FONT_TITLE = "ZB_InterfaceMediumLarge"

--- Font for the role line and the entries.
ActionBox.FONT_ITEM = "ZB_InterfaceMedium"

--- Returns whether the local player is in too much pain or too dazed to think straight, which garbles the menu like the old wheel did.
---@realm client
---@return boolean
function ActionBox.IsDazed()
    local organism = IsValid(lply) and lply.organism

    return organism and organism.pain and (organism.pain > 100 or organism.brain > 0.2) or false
end

--- Refills the default Q menu entries from every radialOptions hook, the same source the wheel used, tagging each entry with its category and skipping the cursor snake.
---@realm client
function ActionBox.CollectDefaultOptions()
    hg.radialOptions = {}

    local functions = hook.GetTable()["radialOptions"]

    if ( !functions ) then return end

    for name, func in SortedPairs(functions) do
        if ( ActionBox.SKIPPED_HOOKS[name] ) then continue end

        local before = #hg.radialOptions

        func()

        for i = before + 1, #hg.radialOptions do
            local option = hg.radialOptions[i]

            if ( istable(option) ) then
                option.zbCategory = ActionBox.HOOK_CATEGORIES[name] or "other"
                option.zbQuick = ActionBox.QUICK_HOOKS[name] == true
            end
        end
    end
end

--- Returns the display name of a category key.
---@realm client
---@param key string
---@return string
function ActionBox.GetCategoryName(key)
    for _, category in ipairs(ActionBox.CATEGORIES) do
        if ( category.key == key ) then
            return category.name
        end
    end

    return key
end

--- Turns one Q menu option into a box entry.
---@realm client
---@param option table
---@return table entry
function ActionBox.MakeEntry(option)
    return {
        text = option[2] or "",
        icon = option[5],
        color = option[6],
        option = option,
        group = option[3] == true,
    }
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

    if ( !state.bDefault ) then
        for _, option in ipairs(state.options or {}) do
            table.insert(entries, ActionBox.MakeEntry(option))
        end

        return entries
    end

    if ( state.category ) then
        for _, option in ipairs(state.options or {}) do
            if ( option.zbCategory == state.category ) then
                table.insert(entries, ActionBox.MakeEntry(option))
            end
        end

        return entries
    end

    local counts = {}

    for _, option in ipairs(state.options or {}) do
        if ( option.zbQuick ) then
            table.insert(entries, ActionBox.MakeEntry(option))
        end

        if ( option.zbCategory ) then
            counts[option.zbCategory] = (counts[option.zbCategory] or 0) + 1
        end
    end

    for _, category in ipairs(ActionBox.CATEGORIES) do
        if ( counts[category.key] ) then
            table.insert(entries, {
                text = category.name .. " (" .. counts[category.key] .. ")",
                categoryKey = category.key,
            })
        end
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
        category = nil,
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
---@return number x, number y, number w, number h, number rowH, number headerH, number titleH
function ActionBox.GetLayout(count)
    surface.SetFont(ActionBox.FONT_TITLE)

    local _, titleH = surface.GetTextSize("Ag")

    surface.SetFont(ActionBox.FONT_ITEM)

    local _, itemH = surface.GetTextSize("Ag")
    local rowH = math.Round(itemH * 1.35)
    local pad = math.Round(rowH * 0.55)
    local headerH = pad + titleH + itemH + math.Round(pad * 0.8)
    local w = math.Round(ScrW() * 0.22)
    local h = headerH + rowH * math.max(count, 1) + math.Round(rowH * 1.4)
    local x = math.Round(ScrW() * 0.02)
    local y = math.Round(ScrH() * 0.5 - h * 0.5)

    return x, y, w, h, rowH, headerH, titleH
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
    local x, y, boxW, boxH, rowH, headerH, titleH = ActionBox.GetLayout(#entries)
    local slide = math.Clamp((RealTime() - state.openedAt) / ActionBox.FADE_TIME, 0, 1)

    x = x - math.Round((1 - slide) * 16)

    surface.SetDrawColor(colBox)
    surface.DrawRect(x, y, boxW, boxH)
    surface.SetDrawColor(colOutline)
    surface.DrawOutlinedRect(x, y, boxW, boxH, 2)

    local pad = math.Round(rowH * 0.55)
    local playerName = IsValid(lply) and lply:GetPlayerName() or ""
    local title = state.group and (state.group[2] or "") or (state.category and ActionBox.GetCategoryName(state.category) or playerName)
    local subtitle = state.group and "Choose one" or (state.category and playerName or (lply.role and lply.role.name or ""))
    local subtitleColor = (state.group or state.category) and colDim or (lply.role and lply.role.color or colRoleDefault)

    draw.SimpleText(title, ActionBox.FONT_TITLE, x + pad, y + pad, colTitle, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText(subtitle, ActionBox.FONT_ITEM, x + pad, y + pad + titleH, subtitleColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

    local mouseX, mouseY = input.GetCursorPos()
    local hovered

    for i, entry in ipairs(entries) do
        local rowY = y + headerH + (i - 1) * rowH
        local bHover = mouseX >= x and mouseX <= x + boxW and mouseY >= rowY and mouseY < rowY + rowH

        if ( bHover ) then
            hovered = i
            surface.SetDrawColor(colHover)
            surface.DrawRect(x + 4, rowY, boxW - 8, rowH)
        end

        if ( entry.color and IsColor(entry.color) ) then
            surface.SetDrawColor(entry.color.r, entry.color.g, entry.color.b, 255)
            surface.DrawRect(x + 4, rowY + 3, 3, rowH - 6)
        end

        local textX = x + pad

        draw.SimpleText(i .. ".", ActionBox.FONT_ITEM, textX, rowY + rowH * 0.5, colNumber, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        textX = textX + math.Round(rowH * 1.1)

        if ( entry.icon ) then
            local iconSize = rowH - 6

            surface.SetMaterial(entry.icon)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(textX, rowY + 3, iconSize, iconSize)
            textX = textX + iconSize + 6
        end

        local lines = string.Explode("\n", entry.text != "" and entry.text or (entry.icon and "" or "..."))
        local label = string.Trim(table.remove(lines, 1) or "")
        local hint = string.Trim(table.concat(lines, "  "))

        if ( entry.group or entry.categoryKey ) then
            label = label .. "  >"
        end

        local labelW = draw.SimpleText(label, ActionBox.FONT_ITEM, textX, rowY + rowH * 0.5, colItem, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        if ( hint != "" ) then
            draw.SimpleText(hint, ActionBox.FONT_ITEM, textX + labelW + math.Round(rowH * 0.5), rowY + rowH * 0.5, colDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    state.hovered = hovered

    local hint = (state.group or state.category) and "0. Back" or "0. Cancel"

    draw.SimpleText(hint, ActionBox.FONT_ITEM, x + pad, y + boxH - math.Round(rowH * 0.9), colDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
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

    if ( entry.categoryKey ) then
        state.category = entry.categoryKey
        state.page = 1
        state.hovered = nil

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

--- Goes back from a group to its category, from a category to the main list, or closes the box from the main list.
---@realm client
function ActionBox.Back()
    local state = ActionBox.state

    if ( !state ) then return end

    if ( state.group ) then
        state.group = nil
        state.page = 1

        return
    end

    if ( state.category ) then
        state.category = nil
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
