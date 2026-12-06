--- Project: Resilience "Myself" button on the context menu's top bar: opens the same right-click options as clicking a player, aimed at your own player.
hg = hg or {}
hg.SelfMenu = hg.SelfMenu or {}

--- Label of the button on the top bar.
hg.SelfMenu.LABEL = "Myself"

--- Returns the entity the options should act on: your ragdoll while you are lying in one, otherwise your player.
---@realm client
---@return Entity
function hg.SelfMenu.GetTarget()
    local ply = LocalPlayer()

    if ( IsValid(ply.FakeRagdoll) ) then
        return ply.FakeRagdoll
    end

    return ply
end

--- Returns how many context menu options can be used on an entity by you.
---@realm client
---@param ent Entity
---@return number
function hg.SelfMenu.CountOptions(ent)
    local count = 0

    for _, property in pairs(properties.List or {}) do
        if ( isfunction(property.Filter) and property:Filter(ent, LocalPlayer()) ) then
            count = count + 1
        end
    end

    return count
end

--- Opens the context menu options for your own player at the cursor.
---@realm client
function hg.SelfMenu.Open()
    local target = hg.SelfMenu.GetTarget()

    if ( !IsValid(target) ) then return end

    if ( hg.SelfMenu.CountOptions(target) == 0 ) then
        notification.AddLegacy("There is nothing you can do to yourself from here.", NOTIFY_HINT, 3)
        surface.PlaySound("buttons/button10.wav")

        return
    end

    properties.OpenEntityMenu(target, {
        Entity = target,
        HitPos = target:WorldSpaceCenter(),
        HitNormal = vector_up,
        StartPos = EyePos(),
        Hit = true,
    })
end

--- Adds the button to a context menu top bar, styled like the bar's own menus, replacing one added before.
---@realm client
---@param bar Panel The DMenuBar.
function hg.SelfMenu.AddButton(bar)
    if ( IsValid(hg.SelfMenu.button) ) then
        hg.SelfMenu.button:Remove()
    end

    local reference

    for _, child in ipairs(bar:GetChildren()) do
        if ( isfunction(child.SetIsMenu) and child != hg.SelfMenu.button ) then
            reference = child

            break
        end
    end

    local button = bar:Add("DButton")
    button:SetText(hg.SelfMenu.LABEL)
    button:Dock(LEFT)
    button:DockMargin(5, 0, 0, 0)
    button:SetPaintBackground(false)

    if ( IsValid(reference) ) then
        button:SetFont(reference:GetFont())
        button:SetTextColor(reference:GetTextColor())
        button.Paint = reference.Paint
    end

    button:SizeToContentsX(16)
    button.DoClick = hg.SelfMenu.Open

    hg.SelfMenu.button = button
end

hook.Add("PopulateMenuBar", "hg.SelfMenu", function(bar)
    hg.SelfMenu.AddButton(bar)
end)

if ( menubar and IsValid(menubar.Control) ) then
    hg.SelfMenu.AddButton(menubar.Control)
end
