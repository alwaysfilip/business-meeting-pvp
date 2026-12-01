-- Local character dossier cache: remembers race, class, body type (sex),
-- level and guild for any enemy player seen in the world or entered when
-- opening a contract. Merges seamlessly with guild-synced Hit List facts so
-- Wanted Posters, the Target Dossier and the Revenge popup always have the
-- richest portrait and intel available without changing the wire protocol.
local _, ns = ...

local Util, Names = ns.Util, ns.Names

local Dossier = {}
ns.Dossier = Dossier

Dossier.KEEP_DAYS = 180
Dossier.MAX_ENTRIES = 600

local LIVE_UNITS = { "target", "focus", "mouseover" }
for i = 1, 40 do LIVE_UNITS[#LIVE_UNITS + 1] = "nameplate" .. i end

local function plain(value, kind)
	if value == nil or Util.IsSecret(value) then return nil end
	if kind and type(value) ~= kind then return nil end
	return value
end

local function safe(fn, ...)
	if not fn then return nil end
	local ok, v = pcall(fn, ...)
	return ok and v or nil
end

function Dossier:Book(create)
	local holder = ns.db
	if not holder then return nil end
	if type(holder.dossier) ~= "table" then
		if not create then return nil end
		holder.dossier = {}
	end
	return holder.dossier
end

function Dossier:Prune(now)
	local book = self:Book(false)
	if not book then return end
	now = now or GetServerTime()
	local cutoff = now - Dossier.KEEP_DAYS * 86400
	local keys = {}
	for key, entry in pairs(book) do
		if type(entry) ~= "table" or (entry.t or 0) < cutoff then
			book[key] = nil
		else
			keys[#keys + 1] = key
		end
	end
	if #keys > Dossier.MAX_ENTRIES then
		table.sort(keys, function(a, b) return (book[a].t or 0) > (book[b].t or 0) end)
		for i = Dossier.MAX_ENTRIES + 1, #keys do book[keys[i]] = nil end
	end
end

--- Remember observed or manually chosen traits for a player.
function Dossier:Remember(info)
	if type(info) ~= "table" then return nil end
	local name = info.name
	local key = info.key or (name and Names.Key(Names.Canon(name, true) or name))
	if not key or key == "" then return nil end
	local book = self:Book(true)
	if not book then return nil end
	local entry = book[key]
	if type(entry) ~= "table" then
		entry = {}
		book[key] = entry
	end
	if name and name ~= "" then entry.name = name end
	if type(info.class) == "number" and info.class > 0 then entry.class = info.class end
	if type(info.race) == "number" and info.race > 0 then entry.race = info.race end
	if type(info.sex) == "number" and (info.sex == 2 or info.sex == 3) then entry.sex = info.sex end
	if type(info.level) == "number" and info.level > 0 then entry.level = info.level end
	if info.faction and info.faction ~= "" then entry.faction = info.faction end
	if info.guild and info.guild ~= "" then
		entry.guild = info.guild
	elseif info.guildChecked and info.guild == nil then
		entry.guild = nil
	end
	entry.t = GetServerTime()
	return entry
end

--- Find a currently visible unit token matching `key` (or its first name), so
--- live 3D previews can mirror the player's actual appearance when nearby.
function Dossier.FindLiveUnit(key)
	if not key or key == "" then return nil end
	for i = 1, #LIVE_UNITS do
		local unit = LIVE_UNITS[i]
		if plain(safe(_G.UnitExists, unit)) and plain(safe(_G.UnitIsPlayer, unit)) then
			local canon = Names.OfUnit(unit)
			if canon then
				local ukey = Names.Key(canon)
				if ukey == key or Names.FirstKey(canon) == key then return unit end
			end
		end
	end
	return nil
end

--- Build the richest available dossier for a player (or guild when scope == "g")
--- by combining guild-synced Hit List facts, recent sightings, local dossier
--- cache, and guild + personal fight records.
function Dossier:Resolve(key, name, scope)
	scope = scope or "p"
	if scope == "g" then
		return {
			scope = "g",
			key = key or (name and Util.Fold(name)) or "",
			name = name or "",
			guild = name,
		}
	end
	if (not key or key == "") and name and name ~= "" then
		local canon = Names.Canon(name, true)
		key = canon and Names.Key(canon) or Util.Fold(name)
	end
	key = key or ""

	local session = ns.session
	local store = session and session.store
	local book = self:Book(false)
	local cached = book and book[key] or nil
	local facts = store and store:Get("f:" .. key) or nil
	local seen = store and store:GetSeen(key) or nil
	local listed = store and store:IsListed(key) or false
	local listKey = listed and key or nil

	-- If keyed by a full name but listed under a first name (or vice versa),
	-- check the matching first-name facts/cache too.
	local first = name and Names.FirstKey(name)
	if first and first ~= key then
		if not facts and store then facts = store:Get("f:" .. first) end
		if not seen and store then seen = store:GetSeen(first) end
		if not cached and book then cached = book[first] end
		if not listed and store and store:IsListed(first) then
			listed = true
			listKey = first
		end
	end

	local recent = ns.Feuds and ns.Feuds:Recent(key) or nil
	local kills, deaths = 0, 0
	if store and listKey then kills, deaths = store:Score(listKey) end
	local myKills, myDeaths = 0, 0
	local mine = ns.Feuds and (ns.Feuds:Entry(listKey or key) or (first and ns.Feuds:Entry(first))) or nil
	if mine then myKills, myDeaths = mine.k or 0, mine.d or 0 end

	local displayName = (facts and facts.cur) or (recent and recent.name) or name or (cached and cached.name) or key
	local classID = (recent and recent.class) or (facts and facts.class) or (cached and cached.class)
	local raceID = (recent and recent.race) or (facts and facts.race) or (cached and cached.race)
	local sex = (recent and recent.sex) or (cached and cached.sex)
	local level = (recent and recent.level) or (facts and facts.level) or (cached and cached.level)
	local guild = (recent and recent.guild) or (facts and facts.guild) or (cached and cached.guild)
	local faction = (recent and recent.faction) or (cached and cached.faction)

	return {
		scope = "p",
		key = key,
		listKey = listKey,
		name = displayName,
		class = classID,
		race = raceID,
		sex = sex,
		level = level,
		guild = guild,
		faction = faction,
		seen = seen,
		kills = kills,
		deaths = deaths,
		myKills = myKills,
		myDeaths = myDeaths,
		listed = listed,
		unit = Dossier.FindLiveUnit(key),
	}
end

--- Your biggest personal Nemesis from the fight book (at least 2 deaths and
--- ahead of you in the head-to-head), or nil.
function Dossier:TopNemesis()
	local book = ns.Feuds and ns.Feuds:Book() or nil
	if not book then return nil end
	local bestKey, bestEntry, bestMargin = nil, nil, 0
	for key, e in pairs(book) do
		if type(e) == "table" then
			local d, k = e.d or 0, e.k or 0
			local margin = d - k
			if d >= 2 and margin > 0 then
				if not bestEntry or margin > bestMargin or (margin == bestMargin and d > (bestEntry.d or 0)) then
					bestKey, bestEntry, bestMargin = key, e, margin
				end
			end
		end
	end
	if not bestEntry then return nil end
	return {
		key = bestKey,
		name = bestEntry.n or bestKey,
		kills = bestEntry.k or 0,
		deaths = bestEntry.d or 0,
	}
end

function Dossier:Init()
	self:Prune(GetServerTime())
end
