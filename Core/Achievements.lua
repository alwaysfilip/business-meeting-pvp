-- The medals (achievements). The position in this list is the bit a
-- guildmate's client reads, so entries are only ever appended: never reorder
-- or remove one. Names are in the addon's own language; what has to be done
-- is said plainly.
-- test(st, d): st is the player's counters (see Progress), d the figures
-- derived from the fight book (victims, maxOne, maxDeathsOne, classes,
-- maxGuild).
-- progress(st, d): returns current, goal for visual medal-wall progress bars.
local _, ns = ...

local function at(field, n)
	return function(st) return (st[field] or 0) >= n end
end

local function progAt(field, n)
	return function(st) return math.min(st and st[field] or 0, n), n end
end

local function totalKills(n)
	return function(st) return ((st.kills or 0) + (st.bgKills or 0)) >= n end
end

local function progTotalKills(n)
	return function(st)
		local v = st and ((st.kills or 0) + (st.bgKills or 0)) or 0
		return math.min(v, n), n
	end
end

local function derived(field, n)
	return function(_, d) return (d[field] or 0) >= n end
end

local function progDerived(field, n)
	return function(_, d) return math.min(d and d[field] or 0, n), n end
end

ns.Achievements = {
	--[[1]] { name = "First Blood", desc = "Land a killing blow on an enemy player.",
		cat = "kills", icon = "sword", test = totalKills(1), progress = progTotalKills(1) },
	--[[2]] { name = "Blooded", desc = "10 killing blows on enemy players.",
		cat = "kills", icon = "sword", test = totalKills(10), progress = progTotalKills(10) },
	--[[3]] { name = "Hired Gun", desc = "50 killing blows on enemy players.",
		cat = "kills", icon = "sword", test = totalKills(50), progress = progTotalKills(50) },
	--[[4]] { name = "Centurion", desc = "100 killing blows on enemy players.",
		cat = "kills", icon = "chevrons", test = totalKills(100), progress = progTotalKills(100) },
	--[[5]] { name = "Professional", desc = "500 killing blows on enemy players.",
		cat = "kills", icon = "chevrons", test = totalKills(500), progress = progTotalKills(500) },
	--[[6]] { name = "Living Legend", desc = "1000 killing blows on enemy players.",
		cat = "kills", icon = "skull", test = totalKills(1000), progress = progTotalKills(1000) },
	--[[7]] { name = "Clean Run", desc = "3 kills without dying in between.",
		cat = "streaks", icon = "chevrons", test = at("best", 3), progress = progAt("best", 3) },
	--[[8]] { name = "Untouchable", desc = "5 kills without dying in between.",
		cat = "streaks", icon = "chevrons", test = at("best", 5), progress = progAt("best", 5) },
	--[[9]] { name = "Not a Scratch", desc = "10 kills without dying in between.",
		cat = "streaks", icon = "chevrons", test = at("best", 10), progress = progAt("best", 10) },
	--[[10]] { name = "Payback", desc = "Kill a player who killed you in the last 30 minutes.",
		cat = "revenge", icon = "crosshair", test = at("payback", 1), progress = progAt("payback", 1) },
	--[[11]] { name = "Instant Karma", desc = "Kill your killer within 2 minutes.",
		cat = "revenge", icon = "crosshair", test = at("karma", 1), progress = progAt("karma", 1) },
	--[[12]] { name = "Never Forgets", desc = "Pay back 10 kills within 30 minutes.",
		cat = "revenge", icon = "crosshair", test = at("payback", 10), progress = progAt("payback", 10) },
	--[[13]] { name = "Target Down", desc = "Kill a player from the hit list (Kill on Sight).",
		cat = "revenge", icon = "skull", test = at("listedKills", 1), progress = progAt("listedKills", 1) },
	--[[14]] { name = "Crossing Names Off", desc = "Kill players from the hit list 25 times.",
		cat = "revenge", icon = "skull", test = at("listedKills", 25), progress = progAt("listedKills", 25) },
	--[[15]] { name = "Hostile Takeover", desc = "Kill a member of a listed guild.",
		cat = "guild", icon = "guild", test = at("guildListedKills", 1), progress = progAt("guildListedKills", 1) },
	--[[16]] { name = "Bad Blood", desc = "Kill members of the same enemy guild 10 times.",
		cat = "guild", icon = "guild", test = derived("maxGuild", 10), progress = progDerived("maxGuild", 10) },
	--[[17]] { name = "Standing Appointment", desc = "Kill the same enemy player 5 times.",
		cat = "revenge", icon = "crosshair", test = derived("maxOne", 5), progress = progDerived("maxOne", 5) },
	--[[18]] { name = "Nemesis", desc = "Be killed by the same enemy player 5 times.",
		cat = "revenge", icon = "skull", test = derived("maxDeathsOne", 5), progress = progDerived("maxDeathsOne", 5) },
	--[[19]] { name = "Black Book", desc = "Kill 25 different enemy players.",
		cat = "kills", icon = "skull", test = derived("victims", 25), progress = progDerived("victims", 25) },
	--[[20]] { name = "Infamous", desc = "Kill 100 different enemy players.",
		cat = "kills", icon = "skull", test = derived("victims", 100), progress = progDerived("victims", 100) },
	--[[21]] { name = "All Comers", desc = "Kill an enemy of 8 different classes.",
		cat = "kills", icon = "crosshair", test = derived("classes", 8), progress = progDerived("classes", 8) },
	--[[22]] { name = "Punching Up", desc = "Kill an enemy at least 5 levels above you.",
		cat = "kills", icon = "sword", test = at("giant", 1), progress = progAt("giant", 1) },
	--[[23]] { name = "Night Shift", desc = "Get a kill between midnight and 5 in the morning.",
		cat = "kills", icon = "stealth", test = at("night", 1), progress = progAt("night", 1) },
	--[[24]] { name = "First Contract", desc = "Fulfill a contract (a bounty).",
		cat = "contracts", icon = "coin", test = at("claims", 1), progress = progAt("claims", 1) },
	--[[25]] { name = "Reliable Contractor", desc = "Fulfill 10 contracts.",
		cat = "contracts", icon = "coin", test = at("claims", 10), progress = progAt("claims", 10) },
	--[[26]] { name = "Paying Client", desc = "Open a contract on someone.",
		cat = "contracts", icon = "coin", test = at("posted", 1), progress = progAt("posted", 1) },
	--[[27]] { name = "Naming Names", desc = "Add an enemy player to the hit list.",
		cat = "guild", icon = "crosshair", test = at("added", 1), progress = progAt("added", 1) },
	--[[28]] { name = "Spotter", desc = "Report 10 sightings of Kill on Sight players.",
		cat = "guild", icon = "crosshair", test = at("sightings", 10), progress = progAt("sightings", 10) },
	--[[29]] { name = "Eyes Everywhere", desc = "Report 100 sightings of Kill on Sight players.",
		cat = "guild", icon = "crosshair", test = at("sightings", 100), progress = progAt("sightings", 100) },
	--[[30]] { name = "Occupational Hazard", desc = "Die to enemy players 50 times.",
		cat = "revenge", icon = "skull", test = at("deaths", 50), progress = progAt("deaths", 50) },
	--[[31]] { name = "It's Personal", desc = "Add someone to the hit list from the unfinished business prompt.",
		cat = "revenge", icon = "skull", test = at("revengeAdds", 1), progress = progAt("revengeAdds", 1) },
	--[[32]] { name = "Battleground Regular", desc = "Win your first battleground.",
		cat = "bg", icon = "guild", test = at("bgWins", 1), progress = progAt("bgWins", 1) },
	--[[33]] { name = "War Veteran", desc = "Win 25 battlegrounds.",
		cat = "bg", icon = "guild", test = at("bgWins", 25), progress = progAt("bgWins", 25) },
	--[[34]] { name = "Field Marshal", desc = "Land 100 killing blows in battlegrounds.",
		cat = "bg", icon = "sword", test = at("bgKills", 100), progress = progAt("bgKills", 100) },
	--[[35]] { name = "Slaughterhouse", desc = "Land 500 killing blows in battlegrounds.",
		cat = "bg", icon = "sword", test = at("bgKills", 500), progress = progAt("bgKills", 500) },
	--[[36]] { name = "Dominating Performance", desc = "Land 10 or more killing blows in a single battleground.",
		cat = "bg", icon = "chevrons", test = at("bgBestKB", 10), progress = progAt("bgBestKB", 10) },
	--[[37]] { name = "Warsong Champion", desc = "Win 10 matches in Warsong Gulch.",
		cat = "bg", icon = "guild", test = at("wsgWins", 10), progress = progAt("wsgWins", 10) },
	--[[38]] { name = "Basin Tactician", desc = "Win 10 matches in Arathi Basin.",
		cat = "bg", icon = "guild", test = at("abWins", 10), progress = progAt("abWins", 10) },
	--[[39]] { name = "Island Raider", desc = "Win 10 matches in Darkspear Islands.",
		cat = "bg", icon = "guild", test = at("dsWins", 10), progress = progAt("dsWins", 10) },
	--[[40]] { name = "Honor Bound", desc = "Win your first 1v1 duel.",
		cat = "duels", icon = "sword", test = at("duelWins", 1), progress = progAt("duelWins", 1) },
	--[[41]] { name = "Duelist", desc = "Win 25 duels.",
		cat = "duels", icon = "sword", test = at("duelWins", 25), progress = progAt("duelWins", 25) },
	--[[42]] { name = "Undefeated", desc = "Win 5 duels in a row.",
		cat = "duels", icon = "chevrons", test = at("duelBest", 5), progress = progAt("duelBest", 5) },
}
