--[[
    LX_SPLITSCREEN_WELCOME_PACKAGE

    Every local character (player 1, 2, 3 or 4 in split-screen) gets a kit once.

      - The first character of each player in a save gets the full kit: an army ALICE pack worn on
        the back, filled with survival and building gear.
      - The ones after dying get a smaller one, so the shotgun cannot be farmed.

    What each kit brings is chosen group by group in the mod options (Options -> MODS).

    - Recorded in the character's modData: reloading never duplicates it.
    - Which players already had their full kit is recorded in the save (ModData), so a new save
      starts over.
    - Anything that does not fit in the bag goes to the main inventory.
    - If something is already worn on the back, the bag stays in the inventory
      (nothing you are wearing is ever replaced).
]]

LXWelcomePackage = LXWelcomePackage or {}
local M = LXWelcomePackage

local GIVEN = "LX_WelcomePackage"                                    -- character's modData, and the save's ModData
local OLD_FLAGS = { "LX_WelcomePackage_v1", "LX_WelcomePackage_v2" } -- characters who got it before v2.3.0

-- { fullType, count }. Water goes in the canteens.
M.KITS = {
    full = {
        bag = "Base.Bag_ALICEpack_Army",
        weapons = { { "Base.Shotgun", 1 }, { "Base.ShotgunShellsBox", 4 }, { "Base.Machete", 1 } },
        tools = { { "Base.Hammer", 1 }, { "Base.Screwdriver", 1 }, { "Base.BoltCutters", 1 }, { "Base.Crowbar", 1 },
            { "Base.BlowTorch", 1 }, { "Base.WeldingMask", 1 }, { "Base.WoodAxe", 1 }, { "Base.Saw", 1 },
            { "Base.NailsBox", 1 }, { "Base.Rope", 1 }, { "Base.HandTorch", 1 } },
        survival = { { "Base.Canteen", 1 }, { "Base.Bandage", 4 } },
    },
    small = {
        bag = "Base.Bag_Schoolbag",
        weapons = { { "Base.Machete", 1 } },
        tools = { { "Base.Hammer", 1 }, { "Base.Screwdriver", 1 }, { "Base.Crowbar", 1 }, { "Base.HandTorch", 1 } },
        survival = { { "Base.Canteen", 1 }, { "Base.Bandage", 2 } },
    },
}
local GROUPS = { "weapons", "tools", "survival" } -- packed in this order

local SAME, SMALL, NOTHING = 1, 2, 3 -- after dying
M.opt = {
    enabled = true, respawn = SMALL,
    full = { bag = true, weapons = true, tools = true, survival = true },
    small = { bag = true, weapons = false, tools = true, survival = true },
}
local opt = M.opt

local function log(msg) print("[LX_WelcomePackage] " .. tostring(msg)) end

local function fillWithWater(item)
    local fluids = item:getFluidContainer()
    if not fluids then return end
    fluids:Empty()
    fluids:addFluid(FluidType.Water, fluids:getCapacity())
end

-- Puts the item in the bag if it fits, otherwise in the main inventory.
local function put(player, bagInv, fullType)
    local item = instanceItem(fullType)
    if not item then return log("could not create " .. fullType) end
    if fullType == "Base.Canteen" then fillWithWater(item) end
    local target = bagInv and bagInv:hasRoomFor(player, item) and bagInv or player:getInventory()
    target:AddItem(item)
end

-- Returns whether there was anything to give.
local function giveKit(player, kit, chosen)
    local bag = chosen.bag and player:getInventory():AddItem(kit.bag) or nil
    local bagInv = bag and bag:getItemContainer() or nil
    local any = bag ~= nil
    for _, group in ipairs(GROUPS) do
        if chosen[group] then
            any = true
            for _, entry in ipairs(kit[group]) do
                for _ = 1, entry[2] do put(player, bagInv, entry[1]) end
            end
        end
    end
    -- wear it on the back if that slot is free
    local location = bag and bag:canBeEquipped()
    if location and location ~= "" and not player:getWornItem(location) then
        player:setWornItem(location, bag)
        syncVisuals(player)
    end
    return any
end

local function alreadyGiven(player)
    local md = player:getModData()
    if md[GIVEN] then return true end
    for _, flag in ipairs(OLD_FLAGS) do
        if md[flag] then return true end
    end
    return false
end

function M.give(player, playerNum)
    if not opt.enabled then return end
    local save = ModData.getOrCreate(GIVEN)
    local first = not save[playerNum + 1]
    save[playerNum + 1] = true -- also for characters from before this was recorded
    if alreadyGiven(player) then return end
    player:getModData()[GIVEN] = true

    if not first and opt.respawn == NOTHING then return end
    local name = (first or opt.respawn == SAME) and "full" or "small"
    if not giveKit(player, M.KITS[name], opt[name]) then return end
    HaloTextHelper.addGoodText(player, getText("UI_LXWP_halo"))
    log(name .. " kit delivered to player " .. (playerNum + 1))
end

require("LXWP_Spawn").onReady(M.give)

-- ---------------------------------------------------------------- options
if PZAPI and PZAPI.ModOptions then
    local o = PZAPI.ModOptions:create("LXSplitWelcome", getText("UI_LXWP_name"))
    o:addDescription(getText("UI_LXWP_desc"))
    o:addSeparator()
    local tEnabled = o:addTickBox("ENABLED", getText("UI_LXWP_enable"), true, getText("UI_LXWP_enable_tip"))

    -- { key in opt, option id, text }. The ids of the full kit are the ones it always had.
    local function group(kit, prefix, rows)
        local ticks = {}
        for _, row in ipairs(rows) do
            ticks[row[1]] = o:addTickBox(prefix .. row[2], getText("UI_LXWP_" .. row[3]), opt[kit][row[1]],
                getText("UI_LXWP_" .. row[3] .. "_tip"))
        end
        return ticks
    end
    o:addTitle(getText("UI_LXWP_first"))
    local full = group("full", "", { { "bag", "BACKPACK", "backpack" }, { "weapons", "WEAPONS", "weapons" },
        { "tools", "TOOLS", "tools" }, { "survival", "SURVIVAL", "survival" } })
    o:addTitle(getText("UI_LXWP_again"))
    local cRespawn = o:addComboBox("RESPAWN", getText("UI_LXWP_respawn"), getText("UI_LXWP_respawn_tip"))
    cRespawn:addItem(getText("UI_LXWP_respawn_same"), false)
    cRespawn:addItem(getText("UI_LXWP_respawn_small"), true)
    cRespawn:addItem(getText("UI_LXWP_respawn_nothing"), false)
    local small = group("small", "SMALL_", { { "bag", "BACKPACK", "small_backpack" }, { "weapons", "WEAPONS", "small_weapons" },
        { "tools", "TOOLS", "small_tools" }, { "survival", "SURVIVAL", "small_survival" } })

    -- Greys out what is not in use. The combo box has no onChange of its own worth following: the
    -- small kit's switches are greyed when the settings are accepted.
    local function greyOut(on)
        for _, t in pairs(full) do t:setEnabled(on) end
        cRespawn:setEnabled(on)
        for _, t in pairs(small) do t:setEnabled(on and cRespawn:getValue() == SMALL) end
    end

    o.apply = function()
        opt.enabled = tEnabled:getValue() == true
        opt.respawn = cRespawn:getValue()
        for key, t in pairs(full) do opt.full[key] = t:getValue() == true end
        for key, t in pairs(small) do opt.small[key] = t:getValue() == true end
        greyOut(opt.enabled)
    end

    -- onChange runs on the click, BEFORE the options screen writes the new value into the
    -- option (MainOptions does that in its own apply()), so getValue() would still hand back
    -- the previous one here. Use the value we are given, and only touch the greying: the real
    -- settings are read in apply(), which PZAPI calls right after committing every value.
    tEnabled.onChange = function(_, value) greyOut(value == true) end

    -- PZAPI does not call apply() on load: force it on menu entry and on game start.
    Events.OnMainMenuEnter.Add(function() o:apply() end)
    Events.OnGameStart.Add(function() o:apply() end)
end
