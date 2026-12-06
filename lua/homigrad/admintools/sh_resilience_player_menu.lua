--- Project: Resilience player context menu: the staff options on a player, grouped into Class, Health, Items, Appearance and Moderation instead of one long list, with clearer wording, subclasses, and anyone spectating or dead brought into play when given a class.
hg = hg or {}
hg.PlayerMenu = hg.PlayerMenu or {}

local PlayerMenu = hg.PlayerMenu

--- Z-City's own options that now live inside the groups; they still do the work, but no longer show on their own.
---@type string[]
PlayerMenu.GROUPED = {
    "notify", "givegun", "strip", "fullstrip", "reset_org", "freeze", "snatch", "ragdollize",
    "vomit", "lobotomize", "killsilent", "removeply", "setplayerclass", "break_limb", "amputate_limb",
}

--- New wording of Z-City's options that stay on their own, for bodies and doors.
---@type table<string, string>
PlayerMenu.LABELS = {
    respawn_ply_in_rag = "Respawn someone in this body...",
    respawn_lply_in_rag = "Take over this body",
    respawn_ragply_in_rag = "Bring the owner back into this body",
    door_toggle = "Open or close",
    door_lock = "Lock",
    door_unlock = "Unlock",
}

--- Names the class menu shows, keyed by Z-City class name; classes not listed show their own name.
---@type table<string, string>
PlayerMenu.CLASS_NAMES = {
    default = "Citizen",
    Refugee = "Refugee",
    Rebel = "Rebel",
    Gordon = "Gordon Freeman",
    Metrocop = "Civil Protection",
    Combine = "Combine soldier",
    police = "Police",
    swat = "SWAT",
    nationalguard = "National Guard",
    commanderforces = "Commander forces",
    terrorist = "Terrorist",
    bloodz = "Bloodz",
    groove = "Groove",
    headcrabzombie = "Zombie",
    furry = "Furry",
    Slugcat = "Slugcat",
}

--- Subclasses each class can be given, in menu order, as {key, label}; the first is the plain class.
---@type table<string, table[]>
PlayerMenu.SUBCLASSES = {
    Rebel = {{"default", "Rifleman"}, {"medic", "Medic"}, {"sniper", "Sniper"}, {"grenadier", "Grenadier"}},
    Refugee = {{"default", "Refugee"}, {"medic", "Medic"}},
    Combine = {{"default", "Soldier"}, {"elite", "Elite"}, {"sniper", "Sniper"}, {"shotgunner", "Shotgunner"}},
}

--- Returns the player an entity stands for: the player, or the living owner of a ragdoll.
---@param ent Entity
---@return Player|nil
function PlayerMenu.GetPlayer(ent)
    if ( !IsValid(ent) ) then return end

    if ( ent:IsPlayer() ) then
        return ent
    end

    local owner = hg.RagdollOwner and hg.RagdollOwner(ent)

    if ( IsValid(owner) and owner:IsPlayer() and owner:Alive() ) then
        return owner
    end
end

--- Returns whether a staff member may use the grouped options on an entity.
---@param ent Entity
---@param ply Player
---@return boolean
function PlayerMenu.CanTarget(ent, ply)
    return IsValid(ply) and ply:ZCTools_GetAccess() and PlayerMenu.GetPlayer(ent) != nil
end

--- Returns one of Z-City's options if it can be used on an entity right now.
---@param name string
---@param ent Entity
---@return table|nil property
function PlayerMenu.GetUsable(name, ent)
    local property = properties.List[name]

    if ( !property ) then return end

    local filter = property.zbOriginalFilter or property.Filter

    if ( isfunction(filter) and filter(property, ent, LocalPlayer()) ) then
        return property
    end
end

--- Hides the grouped options from the top level of the menu on players' screens; the server still accepts them, since the groups send them.
function PlayerMenu.HideGrouped()
    for _, name in ipairs(PlayerMenu.GROUPED) do
        local property = properties.List[name]

        if ( !property ) then continue end

        property.zbOriginalFilter = property.zbOriginalFilter or property.Filter

        property.Filter = function(self, ent, ply)
            if ( CLIENT ) then return false end

            return self.zbOriginalFilter(self, ent, ply)
        end
    end

    for name, label in pairs(PlayerMenu.LABELS) do
        if ( properties.List[name] ) then
            properties.List[name].MenuLabel = label
        end
    end
end

PlayerMenu.HideGrouped()

if ( SERVER ) then
    --- Brings a player into play if they are spectating or dead, then runs the given change once they are alive.
    ---@param ply Player
    ---@param after fun(ply: Player)|nil
    function PlayerMenu.BringIntoPlay(ply, after)
        if ( ply:Team() == TEAM_SPECTATOR ) then
            ply:SetTeam(1)
        end

        if ( ply:Alive() ) then
            if ( after ) then
                after(ply)
            end

            return
        end

        ply:Spawn()

        if ( ApplyAppearance ) then
            ApplyAppearance(ply, nil, nil, nil, true)
        end

        ply:Give("weapon_hands_sh")
        ply:SelectWeapon("weapon_hands_sh")

        if ( after ) then
            timer.Simple(0, function()
                if ( IsValid(ply) and ply:Alive() ) then
                    after(ply)
                end
            end)
        end
    end

    --- Gives a player a class and subclass, bringing them in from spectating first.
    ---@param ply Player
    ---@param class string
    ---@param subClass string
    function PlayerMenu.SetClass(ply, class, subClass)
        PlayerMenu.BringIntoPlay(ply, function(target)
            target.subClass = subClass != "default" and subClass or nil
            target:SetPlayerClass(class)
        end)
    end

    --- Server side of the extra actions, keyed by action name.
    ---@type table<string, fun(staff: Player, target: Player)>
    PlayerMenu.ACTIONS = {
        wake = function(_, target)
            local organism = target.organism

            if ( !target:Alive() or !organism ) then return end

            organism.otrub = false
            organism.consciousness = 1
            organism.pain = 0

            if ( IsValid(target.FakeRagdoll) and hg.FakeUp ) then
                hg.FakeUp(target, true, true)
            end
        end,
        respawn = function(_, target)
            PlayerMenu.BringIntoPlay(target)
        end,
        randomlook = function(_, target)
            if ( ApplyAppearance and target:Alive() ) then
                ApplyAppearance(target, nil, true)
            end
        end,
        resetlook = function(_, target)
            if ( ApplyAppearance and target:Alive() ) then
                ApplyAppearance(target, nil, nil, nil, true)
            end
        end,
    }
end

properties.Add("zb_menu_message", {
    MenuLabel = "Send a message...",
    Order = 1,
    MenuIcon = "icon16/comment.png",
    Filter = function(_, ent, ply)
        return PlayerMenu.CanTarget(ent, ply)
    end,
    Action = function(_, ent)
        local property = properties.List.notify

        if ( property ) then
            property:Action(ent)
        end
    end,
})

properties.Add("zb_menu_class", {
    MenuLabel = "Class",
    Order = 2,
    MenuIcon = "icon16/group.png",
    Filter = function(_, ent, ply)
        return PlayerMenu.CanTarget(ent, ply)
    end,
    Action = function() end,
    SetClass = function(self, ent, class, subClass)
        self:MsgStart()
            net.WriteEntity(ent)
            net.WriteString(class)
            net.WriteString(subClass or "default")
        self:MsgEnd()
    end,
    MenuOpen = function(self, option, ent)
        local target = PlayerMenu.GetPlayer(ent)
        local menu = option:AddSubMenu()
        local names = {}

        for name in pairs(player.classList or {}) do
            table.insert(names, name)
        end

        table.sort(names, function(a, b)
            return (PlayerMenu.CLASS_NAMES[a] or a) < (PlayerMenu.CLASS_NAMES[b] or b)
        end)

        for _, name in ipairs(names) do
            local label = PlayerMenu.CLASS_NAMES[name] or name
            local bCurrent = IsValid(target) and target:Alive() and target.PlayerClassName == name
            local subClasses = PlayerMenu.SUBCLASSES[name]

            if ( subClasses ) then
                local subMenu, item = menu:AddSubMenu(label, function()
                    self:SetClass(ent, name, "default")
                end)

                if ( bCurrent ) then
                    item:SetIcon("icon16/tick.png")
                end

                for _, subClass in ipairs(subClasses) do
                    subMenu:AddOption(subClass[2], function()
                        self:SetClass(ent, name, subClass[1])
                    end)
                end
            else
                local item = menu:AddOption(label, function()
                    self:SetClass(ent, name, "default")
                end)

                if ( bCurrent ) then
                    item:SetIcon("icon16/tick.png")
                end
            end
        end
    end,
    Receive = function(self, _, ply)
        local ent = net.ReadEntity()
        local class = net.ReadString()
        local subClass = net.ReadString()

        if ( !self:Filter(ent, ply) or !player.classList[class] ) then return end

        local allowed = PlayerMenu.SUBCLASSES[class]
        local bAllowed = subClass == "default"

        for _, entry in ipairs(allowed or {}) do
            if ( entry[1] == subClass ) then
                bAllowed = true
            end
        end

        if ( !bAllowed ) then return end

        local target = PlayerMenu.GetPlayer(ent)

        PlayerMenu.SetClass(target, class, subClass)
        print(ply:Nick() .. " made " .. target:Nick() .. " a " .. class .. (subClass != "default" and (" (" .. subClass .. ")") or ""))
    end,
})

--- Adds one of Z-City's options to a group menu when it can be used, under a new label.
---@param menu Panel
---@param ent Entity
---@param name string
---@param label string|nil Leave out to use the option's own label, for options that change it themselves.
---@param icon string
local function AddExisting(menu, ent, name, label, icon)
    local property = PlayerMenu.GetUsable(name, ent)

    if ( !property ) then return end

    local item = menu:AddOption(label or property.MenuLabel, function()
        property:Action(ent)
    end)

    item:SetIcon(icon)

    return item
end

--- Adds one of Z-City's options that opens its own submenu, such as the limb choices, to a group menu.
---@param menu Panel
---@param ent Entity
---@param name string
---@param label string
---@param icon string
local function AddExistingSubMenu(menu, ent, name, label, icon)
    local property = PlayerMenu.GetUsable(name, ent)

    if ( !property or !isfunction(property.MenuOpen) ) then return end

    local item = menu:AddOption(label)

    item:SetIcon(icon)
    property:MenuOpen(item, ent)
end

properties.Add("zb_menu_action", {
    MenuLabel = "Actions",
    Order = 9999,
    Filter = function() return false end,
    Run = function(self, ent, action)
        self:MsgStart()
            net.WriteEntity(ent)
            net.WriteString(action)
        self:MsgEnd()
    end,
    Receive = function(_, _, ply)
        local ent = net.ReadEntity()
        local action = net.ReadString()

        if ( !IsValid(ply) or !ply:ZCTools_GetAccess() ) then return end

        local target = IsValid(ent) and ent:IsPlayer() and ent or PlayerMenu.GetPlayer(ent)
        local handler = PlayerMenu.ACTIONS[action]

        if ( !IsValid(target) or !handler ) then return end

        handler(ply, target)
        print(ply:Nick() .. " used " .. action .. " on " .. target:Nick())
    end,
})

--- Adds one of the new actions to a group menu.
---@param menu Panel
---@param ent Entity
---@param action string
---@param label string
---@param icon string
local function AddAction(menu, ent, action, label, icon)
    local item = menu:AddOption(label, function()
        properties.List.zb_menu_action:Run(ent, action)
    end)

    item:SetIcon(icon)
end

properties.Add("zb_menu_health", {
    MenuLabel = "Health",
    Order = 3,
    MenuIcon = "icon16/heart.png",
    Filter = function(_, ent, ply)
        return PlayerMenu.CanTarget(ent, ply)
    end,
    Action = function() end,
    MenuOpen = function(_, option, ent)
        local target = PlayerMenu.GetPlayer(ent)
        local menu = option:AddSubMenu()
        local bDown = IsValid(target) and IsValid(target.FakeRagdoll)

        AddExisting(menu, ent, "reset_org", "Fully heal", "icon16/heart_add.png")
        AddAction(menu, ent, "wake", "Wake up", "icon16/lightbulb.png")
        AddExisting(menu, ent, "ragdollize", bDown and "Help up" or "Knock down", bDown and "icon16/arrow_up.png" or "icon16/arrow_down.png")
        menu:AddSpacer()
        AddExistingSubMenu(menu, ent, "break_limb", "Break a bone", "icon16/bullet_error.png")
        AddExistingSubMenu(menu, ent, "amputate_limb", "Amputate a limb", "icon16/cut_red.png")
        AddExisting(menu, ent, "vomit", "Make them vomit", "icon16/emoticon_unhappy.png")
        AddExisting(menu, ent, "lobotomize", "Damage the brain (+5%)", "icon16/error.png")
    end,
})

properties.Add("zb_menu_items", {
    MenuLabel = "Items",
    Order = 4,
    MenuIcon = "icon16/box.png",
    Filter = function(_, ent, ply)
        return PlayerMenu.CanTarget(ent, ply)
    end,
    Action = function() end,
    MenuOpen = function(_, option, ent)
        local menu = option:AddSubMenu()

        AddExisting(menu, ent, "givegun", "Give an item...", "icon16/add.png")
        AddExisting(menu, ent, "strip", "Take their weapons", "icon16/basket_delete.png")
        AddExisting(menu, ent, "fullstrip", "Take everything", "icon16/lorry_delete.png")
    end,
})

properties.Add("zb_menu_appearance", {
    MenuLabel = "Appearance",
    Order = 5,
    MenuIcon = "icon16/user_suit.png",
    Filter = function(_, ent, ply)
        local target = PlayerMenu.GetPlayer(ent)

        return PlayerMenu.CanTarget(ent, ply) and target:Alive()
    end,
    Action = function() end,
    MenuOpen = function(_, option, ent)
        local menu = option:AddSubMenu()

        AddAction(menu, ent, "randomlook", "Random appearance", "icon16/arrow_refresh.png")
        AddAction(menu, ent, "resetlook", "Their own appearance", "icon16/user.png")
    end,
})

properties.Add("zb_menu_moderation", {
    MenuLabel = "Moderation",
    Order = 6,
    MenuIcon = "icon16/shield.png",
    PrependSpacer = true,
    Filter = function(_, ent, ply)
        return PlayerMenu.CanTarget(ent, ply)
    end,
    Action = function() end,
    MenuOpen = function(_, option, ent)
        local target = PlayerMenu.GetPlayer(ent)
        local menu = option:AddSubMenu()
        local bAlive = IsValid(target) and target:Alive()

        if ( !bAlive or target:Team() == TEAM_SPECTATOR ) then
            AddAction(menu, ent, "respawn", "Bring into play", "icon16/user_go.png")
        end

        if ( bAlive ) then
            AddExisting(menu, ent, "freeze", nil, "icon16/control_pause_blue.png")
            AddExisting(menu, ent, "killsilent", "Kill quietly", "icon16/cross.png")
            AddExisting(menu, ent, "removeply", "Remove from the round", "icon16/door_out.png")
            AddExisting(menu, ent, "snatch", "Have them snatched", "icon16/user_delete.png")
        end
    end,
})
