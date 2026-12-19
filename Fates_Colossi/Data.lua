local Data = {}

Data.RequiredDivinationLevel = 77

Data.Items = {
    MemoryStone = 63916,
    StoneveinAmulet = 63917,
}

Data.MemoryStone = {
    ChargeVarbit = 62039, -- 0..1000
    FullCharge = 1000,
    MuralVarbit = 62056, -- 0 = no target, 1..7 = mural code
}

Data.Pathfinding = {
    MinimumWaypointDistance = 30,
    MaximumWaypointDistance = 35,
    ApproachSearchRadius = 3,
    MuralClickDistanceTiles = 20,
}

Data.Timing = {
    CanoeArrivalSettleSeconds = 5,
    RiverCrossingSettleSeconds = 3,
    TeleportArrivalSettleSeconds = 5,
    ReturnTeleportDelayMinSeconds = 3,
    ReturnTeleportDelayMaxSeconds = 6,
    TeleportRetryDelayMinSeconds = 5,
    TeleportRetryDelayMaxSeconds = 8,
    TeleportOptionDelaySeconds = 1.5,
    TeleportRetryOptionDelaySeconds = 3,
    TeleportTimeoutSeconds = 45,
    TeleportRetryTimeoutSeconds = 60,
}

Data.Healing = {
    TriggerPercent = 50,
    CriticalPercent = 30,
    ExcaliburRetrySeconds = 30,
    ActionSettleSeconds = 3,
    ExcaliburCooldownDebuffID = 14632,
    FoodRetrySeconds = 5,
}

-- Confirmed mural-code mapping from the in-game varbit observations.
Data.MuralByCode = {
    [1] = "Bat",
    [2] = "Unicorn",
    [3] = "Tree",
    [4] = "Wolf",
    [5] = "Fox",
    [6] = "Spider",
    [7] = "Millipede",
}

Data.Objects = {
    Colossus = { id = 140893, name = "colossus remnants", action = "Harvest" },
    Unicorn = { id = 140736, name = "unicorn mural", action = "Deposit", types = { 0, 12 } },
    Wolf = { id = 0, name = "wolf mural", action = "Deposit", types = { 0, 12 } },
    Bat = { id = 140743, name = "bat mural", action = "Deposit", types = { 0, 12 } },
    Tree = { id = 140748, name = "tree mural", action = "Deposit", types = { 0, 12 } },
    Fox = { id = 0, name = "fox mural", action = "Deposit", types = { 0, 12 } },
    Millipede = { id = 140752, name = "millipede mural", action = "Deposit", types = { 0, 12 } },
    Spider = { id = 140742, name = "spider mural", action = "Deposit", types = { 0, 12 } },

    SlipperyStone = { id = 140906, name = "slippery stone" },
    RiverCrossing = { id = 140904, name = "river crossing" },
    CanoeStation = { id = 136441, name = "canoe station", type = 0, action = "Travel" },
    Barricade = { id = 141016, name = "barricade", types = { 0, 12 } },
    SteppingStones = { id = 136449, name = "stepping stones", types = { 0, 12 } },
    RottenLog = { id = 0, name = "rotten log", types = { 0, 12 } },
}

-- Shared section used by mural routes that travel to a canoe.
-- Each named route runs these waypoints in order; no other waypoint is inferred.
Data.Routes = {
    ToCanoe = { "SlipperyStone", "RiverCrossing" },
}

-- Every route must be listed here. Missing entries intentionally stop safely.
-- "direct" means there are no known route objects between Colossus and the mural.
-- Canoe routes reuse Data.Routes.ToCanoe and then execute the listed local steps.
Data.MuralRoutes = {
    Unicorn = {
        mode = "direct",
        destination = "Unicorn",
    },
    Wolf = {
        mode = "route_walk",
        route = "ToCanoe",
        destination = "Wolf",
    },
    Millipede = {
        mode = "canoe",
        option = 3,
        canoeName = "Wendlewick (Grotto)",
        afterCanoe = { "SteppingStones" },
        destination = "Millipede",
    },
    Spider = {
        mode = "canoe",
        option = 2,
        canoeName = "Wendlewick (Farm)",
        afterCanoe = {},
        destination = "Spider",
    },
    Tree = {
        mode = "canoe",
        option = 4,
        canoeName = "Amberfell",
        afterCanoe = { "Barricade" },
        destination = "Tree",
    },
    Bat = {
        -- The Wiki places the mural in southern Shuruk-Ba. StarPath handles
        -- the walk; the live mural object takes priority over this fallback.
        mode = "direct",
        destination = "Bat",
    },
    Fox = {
        -- Wiki route: canoe to Linbog Village (option 6), then cross the log.
        -- The live Fox mural object is used for the final StarPath destination.
        mode = "canoe",
        option = 6,
        canoeName = "Linbog Village",
        afterCanoe = { "RottenLog" },
        destination = "Fox",
    },
}

Data.Teleport = {
    AbilityName = "Stonevein amulet",
    Option = 1,
    Destination = "Divine Fall",
}

-- Fallback destination tiles. If the mural object is loaded, its own tile is
-- preferred; StarPath plans the walkable approach from the player's position.
Data.Locations = {
    Colossus = { x = 3936, y = 1658, z = 0 },
    Unicorn = { x = 3968, y = 1558, z = 0 },
    Wolf = { x = 3818, y = 1627, z = 0 },
    Bat = { x = 4032, y = 1578, z = 0 },
    Tree = { x = 3798, y = 1545, z = 0 },
    Fox = { x = 3905, y = 1376, z = 0 },
    Millipede = { x = 5318, y = 1370, z = 0 },
    Spider = { x = 3630, y = 1679, z = 0 },
}

-- Recognition only. These rectangles never create a movement destination.
Data.Areas = {
    Colossus = { x1 = 3906, y1 = 1628, x2 = 3966, y2 = 1688 },
    Unicorn = { x1 = 3938, y1 = 1528, x2 = 3998, y2 = 1588 },
    Wolf = { x1 = 3788, y1 = 1597, x2 = 3848, y2 = 1657 },
    Bat = { x1 = 4002, y1 = 1548, x2 = 4062, y2 = 1608 },
    Tree = { x1 = 3768, y1 = 1515, x2 = 3828, y2 = 1575 },
    Fox = { x1 = 3875, y1 = 1346, x2 = 3935, y2 = 1406 },
    Millipede = { x1 = 5268, y1 = 1320, x2 = 5368, y2 = 1420 },
    Spider = { x1 = 3600, y1 = 1649, x2 = 3660, y2 = 1709 },
}

-- Confirmed healing food from the RuneScape Wiki.
-- Keys are lowercase inventory names; heal values are life points (LP).
-- Multi-bite and healing-over-time foods keep their per-use values separate.
-- Raw ingredients, harmful foods, and items with random/conditional healing
-- are deliberately excluded so a later auto-eat routine can use a safe list.
-- Sources: runescape.wiki/w/Food, /w/Cooking, and /w/Food/Fish.
Data.Food = {
    HealingByName = {
        ["minnow"] = { healLP = 150, bites = 1 },
        ["bread"] = { healLP = 200, bites = 1 },
        ["doughnut"] = { healLP = 200, bites = 1 },
        ["roll"] = { healLP = 250, bites = 1 },
        ["square sandwich"] = { healLP = 250, bites = 1 },
        ["crayfish"] = { healLP = 200, bites = 1 },
        ["shrimps"] = { healLP = 200, bites = 1 },
        ["sardine"] = { healLP = 200, bites = 1 },
        ["herring"] = { healLP = 200, bites = 1 },
        ["mackerel"] = { healLP = 250, bites = 1 },
        ["anchovies"] = { healLP = 200, bites = 1 },
        ["cooked chicken"] = { healLP = 200, bites = 1 },
        ["cooked meat"] = { healLP = 200, bites = 1 },
        ["poorly-cooked bird meat"] = { healLP = 200, bites = 1 },
        ["ugthanki meat"] = { healLP = 200, bites = 1 },
        ["cooked rabbit"] = { healLP = 200, bites = 1 },
        ["roast rabbit"] = { healLP = 320, bites = 1 },
        ["cooked crab meat"] = { healLP = 420, bites = 1 },
        ["cooked chompy"] = { healLP = 600, bites = 1 },
        ["cooked jubbly"] = { healLP = 820, bites = 1 },
        ["trout"] = { healLP = 375, bites = 1 },
        ["cod"] = { healLP = 450, bites = 1 },
        ["pike"] = { healLP = 500, bites = 1 },
        ["salmon"] = { healLP = 625, bites = 1 },
        ["tuna"] = { healLP = 750, bites = 1 },
        ["rainbow fish"] = { healLP = 1100, bites = 1 },
        ["cooked slimy eel"] = { healLP = 700, bites = 1 },
        ["cave eel"] = { healLP = 950, bites = 1 },
        ["lava eel"] = { healLP = 1325, bites = 1 },
        ["lobster"] = { healLP = 1200, bites = 1 },
        ["bass"] = { healLP = 1300, bites = 1 },
        ["swordfish"] = { healLP = 1400, bites = 1 },
        ["desert sole"] = { healLP = 1450, bites = 1 },
        ["catfish"] = { healLP = 1500, bites = 1 },
        ["monkfish"] = { healLP = 1600, bites = 1 },
        ["ghostly sole"] = { healLP = 1650, bites = 1 },
        ["beltfish"] = { healLP = 1650, bites = 1 },
        ["shark"] = { healLP = 2000, bites = 1 },
        ["sea turtle"] = { healLP = 2050, bites = 1 },
        ["great white shark"] = { healLP = 2100, bites = 1 },
        ["cavefish"] = { healLP = 2200, bites = 1 },
        ["manta ray"] = { healLP = 2275, bites = 1 },
        ["rocktail"] = { healLP = 2300, bites = 1 },
        ["tiger shark"] = { healLP = 2375, bites = 1 },
        ["sailfish"] = { healLP = 2400, bites = 1 },

        ["cooked karambwan"] = { healLP = 750, bites = 1, nonSolid = true },
        ["green blubber jellyfish"] = { healLP = 500, bites = 3, nonSolid = true },
        ["blue blubber jellyfish"] = { healLP = 750, bites = 3, nonSolid = true },
        ["cake"] = { healLP = 333, bites = 3 },
        ["chocolate cake"] = { healLP = 416, bites = 3 },
        ["plain pizza"] = { healLP = 437, bites = 2 },
        ["meat pizza"] = { healLP = 562, bites = 2 },
        ["anchovy pizza"] = { healLP = 687, bites = 2 },
        ["pineapple pizza"] = { healLP = 812, bites = 2 },
        ["wild pie"] = { healLP = 1062, bites = 2 },
        ["summer pie"] = { healLP = 1187, bites = 2 },
        ["potato with cheese"] = { healLP = 1175, bites = 1 },
        ["baked potato"] = { healLP = 200, bites = 1 },
        ["potato with butter"] = { healLP = 975, bites = 1 },
        ["chilli potato"] = { healLP = 1250, bites = 1 },
        ["egg potato"] = { healLP = 1375, bites = 1 },
        ["mushroom potato"] = { healLP = 2000, bites = 1 },
        ["tuna potato"] = { healLP = 2125, bites = 1 },
        ["baron shark"] = { healLP = 2000, healOverTimeLP = 500, bites = 1 },
        ["preserved meat"] = { healLP = 2200, bites = 1 },
        ["juju gumbo"] = { healLP = 2250, healOverTimeLP = 500, bites = 1 },
        ["great maki"] = { healLP = 2100, bites = 1 },
        ["rocktail soup"] = { healLP = 2500, bites = 1, overheal = true },
        ["sailfish soup"] = { healLP = 2600, bites = 1, overheal = true },
        ["stew"] = { healLP = 500, bites = 1 },
        ["curry"] = { healLP = 1200, bites = 1 },
        ["giant chinchompa meat"] = { healLP = 2700, bites = 1, overheal = true },
        ["giant kebbit meat"] = { healLP = 2800, bites = 1, overheal = true },
        ["fury shark"] = { healLP = 2800, combatHealLP = 2475, bites = 1 },
        ["great gunkan"] = { healLP = 1500, healOverTimeLP = 1350, bites = 1 },
        ["primal feast"] = { healLP = 2500, bites = 1 },
    },
}

-- Used if a route object is outside the loaded-object list while approaching.
Data.RouteTiles = {
    SlipperyStone = { x = 3918, y = 1652, z = 0 },
    RottenLog = { x = 3894, y = 1439, z = 0 },
}

return Data
