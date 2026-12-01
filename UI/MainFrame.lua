-- The main window, in eight tabs:
--   Hit list      who is Kill on Sight, plus a Target Dossier side card
--   Guilds        enemy guilds on the list (officers)
--   Contracts     Wanted Poster Board (2D grid + 3D inspect) or table list
--   Ranks         leaderboard with rank progress bar, tier chevrons & podium
--   History       saved BG scoreboards, 1v1 duels & heat-bar PvP hotspots
--   Ledger        Forever PvP rank, visual Honor/Marks/Rep bars & wishlist
--   Medals        Visual Medal Wall with live progress bars, or table list
--   Comms         which guildmates & friends run Business Meeting
local _, ns = ...

local W, Fmt, Names, Util, Roster = ns.W, ns.Fmt, ns.Names, ns.Util, ns.Roster
local Portraits, WantedPoster = ns.Portraits, ns.WantedPoster
local L = ns.L

local Main = { tab = "r", historyMode = "bg", ledgerMode = "overview", offset = 0, posterPage = 1,
	items = {}, selected = nil, stale = true }
ns.MainFrame = Main

local WIDTH, HEIGHT = 980, 520
local PAD = 14
local ROW_H, ROWS = 24, 14
local LIST_TOP = 118
local MAX_COLS = 8
local POSTERS_PER_PAGE = 4
local MEDAL_COLS, MEDAL_ROWS = 3, 4
local DOSSIER_W = 264
local TAB_ORDER = { "r", "g", "b", "m", "h", "l", "a", "u" }

local GREEN = "ff8fd18f"
local MEDAL_CAT_COLORS = {
	kills = { 0.90, 0.34, 0.32 },
	streaks = { 1.00, 0.68, 0.24 },
	revenge = { 0.94, 0.42, 0.42 },
	contracts = { 0.94, 0.78, 0.37 },
	guild = { 0.85, 0.64, 0.30 },
	bg = { 0.40, 0.72, 1.00 },
	duels = { 0.56, 0.84, 0.58 },
}

local function grey(text)
	return Fmt.Color(Fmt.GREY, text)
end

local function more(subject)
	return #subject.reports > 1 and grey(L.MORE:format(#subject.reports - 1)) or ""
end

local function contains(query, ...)
	for i = 1, select("#", ...) do
		local text = select(i, ...)
		if text and Util.Fold(text):find(query, 1, true) then return true end
	end
	return false
end

--- A listed player the way the bounty lookups want them: under the name they
--- go by now. Their list key (a first name, or an older name) goes alongside.
local function bountyInfo(subject)
	return { key = Names.Key(subject.name), name = subject.name, guild = subject.facts and subject.facts.guild }
end

local function bountyTarget(rec)
	if rec.scope == "g" then return Fmt.Color(Fmt.AMBER, "<" .. rec.name .. ">") end
	return Names.Display(rec.name)
end

--- Where the gold of a won bounty stands: "Kari Frost · owed, 36 h left".
local function debtStatus(debt, now)
	local text
	if debt.state == "paid" then
		text = Fmt.Color(GREEN, L.DEBT_PAID)
	elseif debt.state == "settled" then
		text = grey(L.DEBT_SETTLED)
	elseif debt.state == "sent" then
		text = Fmt.Color(Fmt.GOLD, L.DEBT_SENT)
	elseif debt.late then
		text = Fmt.Color(Fmt.RED, L.DEBT_LATE)
	elseif debt.state == "disputed" then
		text = Fmt.Color(Fmt.AMBER, L.DEBT_DISPUTED:format(ns.Debts.Left(debt, now)))
	else
		text = Fmt.Color(Fmt.AMBER, L.DEBT_OWED:format(ns.Debts.Left(debt, now)))
	end
	return L.DEBT_WON_BY:format(Names.Display(debt.winner)) .. " · " .. text
end

local function isPosterBoard()
	return Main.tab == "b" and (not ns.settings or ns.settings.bountyView ~= "list")
end

local function isMedalWall()
	return Main.tab == "a" and (not ns.settings or ns.settings.medalsView ~= "list")
end

local function showDossierDrawer()
	return Main.tab == "r" and Main.selected ~= nil and ns.session ~= nil
		and ns.session.store:Player(Main.selected) ~= nil
end

local function rankBadge(rank)
	if not rank then return "" end
	local n = rank.n or 1
	local r, g, b = 160, 170, 185
	if n >= 9 then
		r, g, b = 255, 110, 96
	elseif n >= 7 then
		r, g, b = 240, 199, 94
	elseif n >= 4 then
		r, g, b = 215, 180, 108
	end
	return W.Inline("chevrons", 11, r, g, b) .. " "
end

local function podiumPrefix(index)
	if index == 1 then return Fmt.Color("ffffd85c", "#1 ") end
	if index == 2 then return Fmt.Color("ffd6dce6", "#2 ") end
	if index == 3 then return Fmt.Color("ffdf9c62", "#3 ") end
	return ""
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------

local TABS = {}

-- Players ------------------------------------------------------------------

local PLAYERS_FULL_COLS = {
	{ title = L.COL_NAME, w = 180 }, { title = L.COL_LEVEL, w = 36 }, { title = L.COL_GUILD, w = 150 },
	{ title = L.COL_REASON, w = 220 }, { title = L.COL_BY, w = 110 }, { title = L.COL_SEEN, w = 150 },
	{ title = L.COL_SCORE, w = 60 },
}

local PLAYERS_COMPACT_COLS = {
	{ title = L.COL_NAME, w = 172 }, { title = L.COL_LEVEL, w = 34 }, { title = L.COL_GUILD, w = 136 },
	{ title = L.COL_REASON, w = 246 }, { title = L.COL_SCORE, w = 66 },
}

TABS.r = {
	label = L.TAB_PLAYERS,
	columns = function() return showDossierDrawer() and PLAYERS_COMPACT_COLS or PLAYERS_FULL_COLS end,
	items = function(s) return s.store:Players() end,
	sort = function(a, b)
		local sa, sb = a.seen and a.seen.at or 0, b.seen and b.seen.at or 0
		if sa ~= sb then return sa > sb end
		local na, nb = a.reports[#a.reports].at, b.reports[#b.reports].at
		if na ~= nb then return na > nb end
		return a.key < b.key
	end,
	matches = function(subject, q)
		if contains(q, subject.name, subject.facts and subject.facts.guild) then return true end
		for i = 1, #subject.reports do
			if contains(q, subject.reports[i].reason, subject.reports[i].author) then return true end
		end
		return false
	end,
	cells = function(subject)
		local facts, seen, first = subject.facts, subject.seen, subject.reports[1]
		local session = ns.session
		local guild = ""
		if facts and facts.guild then
			local listed = session and session.store:IsGuildListed(facts.guild)
			guild = listed and Fmt.Color(Fmt.AMBER, "<" .. facts.guild .. ">") or ("<" .. facts.guild .. ">")
		end
		local where = grey(L.NOT_SEEN)
		if seen then
			local zone = Fmt.Zone(seen.map)
			where = Fmt.Ago(seen.at) .. (zone and (" · " .. zone) or "")
		end
		local name = Fmt.PlayerName(subject)
		local classIcon = W.ClassInline(subject.facts and subject.facts.class, 14)
		if classIcon ~= "" then name = classIcon .. " " .. name end
		if session and ns.Bounties:Worth(bountyInfo(subject), subject.key) > 0 then
			name = name .. " " .. W.Inline("coin", 11)
		end
		local lvl = facts and facts.level and tostring(facts.level) or grey("??")
		local score = Fmt.Score(subject.kills, subject.deaths)
		if showDossierDrawer() then
			return { name, lvl, guild, first.reason .. more(subject), score }
		end
		return {
			name, lvl, guild, first.reason .. more(subject), Names.Display(first.author) .. more(subject), where, score,
		}
	end,
	notice = function()
		local nem = ns.Dossier and ns.Dossier:TopNemesis()
		if nem then
			return Fmt.Color(Fmt.RED, L.DOSSIER_NEMESIS_LINE:format(Names.Display(nem.name), nem.kills, nem.deaths))
		end
		return ""
	end,
	empty = L.EMPTY_PLAYERS,
}

-- Guilds -------------------------------------------------------------------

TABS.g = {
	label = L.TAB_GUILDS,
	columns = {
		{ title = L.COL_GUILD, w = 250 }, { title = L.COL_REASON, w = 360 }, { title = L.COL_BY, w = 170 },
		{ title = L.COL_ADDED, w = 116 },
	},
	items = function(s) return s.store:Guilds() end,
	sort = function(a, b) return a.key < b.key end,
	matches = function(subject, q)
		if contains(q, subject.name) then return true end
		for i = 1, #subject.reports do
			if contains(q, subject.reports[i].reason, subject.reports[i].author) then return true end
		end
		return false
	end,
	cells = function(subject)
		local first = subject.reports[1]
		return {
			Fmt.Color(Fmt.AMBER, "<" .. subject.name .. ">"), first.reason .. more(subject),
			Names.Display(first.author) .. more(subject), Fmt.Ago(first.at),
		}
	end,
	notice = L.OFFICER_ONLY,
	empty = L.EMPTY_GUILDS,
}

-- Bounties -----------------------------------------------------------------

TABS.b = {
	label = L.TAB_BOUNTIES,
	columns = {
		{ title = L.COL_TARGET, w = 190 }, { title = L.COL_POINTS, w = 54 }, { title = L.COL_GOLD, w = 80 },
		{ title = L.COL_REWARD, w = 140 }, { title = L.COL_POSTED_BY, w = 120 }, { title = L.COL_CLAIMS, w = 230 },
		{ title = L.COL_POSTED, w = 90 },
	},
	items = function(s) return s.store:Bounties(nil, nil, GetServerTime()) end,
	matches = function(view, q)
		local rec = view.rec
		if contains(q, rec.name, rec.reward, rec.author) then return true end
		for i = 1, #view.claims do
			if contains(q, view.claims[i].author) then return true end
		end
		return false
	end,
	cells = function(view)
		local rec = view.rec
		local gold, silver = rec.gold or 0, rec.silver or 0
		local hasCoin = gold > 0 or silver > 0
		local openText = gold > 0 and L.BOUNTY_OPEN or (silver > 0 and L.BOUNTY_OPEN_SILVER or L.NO_CLAIMS)
		local claims = grey(openText)
		if view.debt then
			claims = debtStatus(view.debt, GetServerTime())
		elseif view.total > 0 then
			local parts = {}
			for i = 1, math.min(#view.claims, 3) do
				parts[#parts + 1] = Names.Display(view.claims[i].author) .. " " .. view.claims[i].count
			end
			claims = view.total .. "  " .. grey(table.concat(parts, ", "))
		end
		return {
			bountyTarget(rec), Fmt.Color(Fmt.GOLD, tostring(rec.points)),
			hasCoin and Fmt.MoneyCompact(gold, silver, 12) or grey("–"),
			rec.reward ~= "" and rec.reward or grey("–"), Names.Display(rec.author), claims, Fmt.Ago(rec.at),
		}
	end,
	notice = L.BOUNTY_NOTICE,
	empty = L.EMPTY_BOUNTIES,
}

-- Ranks --------------------------------------------------------------------

TABS.m = {
	label = L.TAB_RANKS,
	columns = {
		{ title = L.COL_NAME, w = 185 }, { title = L.COL_RANK, w = 155 }, { title = L.COL_OW, w = 58 },
		{ title = L.COL_BG, w = 58 }, { title = L.COL_TOTAL, w = 66 }, { title = L.COL_BOUNTY_POINTS, w = 96 },
		{ title = L.COL_DUELS, w = 88 }, { title = L.COL_ACHIEVEMENTS, w = 96 },
	},
	items = function() return ns.Progress:Roll() end,
	matches = function(m, q)
		return contains(q, m.name, m.rank and m.rank.title, m.dishonored and L.DISHONORED)
	end,
	cells = function(m, idx)
		local name = Names.Display(m.name)
		if m.me then name = Fmt.Color(Fmt.GOLD, name) end
		name = podiumPrefix(idx or 99) .. name
		local rank = m.rank and (rankBadge(m.rank) .. m.rank.title) or grey(L.UNRANKED)
		local points = tostring(m.points or 0)
		if m.dishonored then
			rank = W.Inline("skull", 11, 255, 110, 100) .. " " .. Fmt.Color(Fmt.RED, "[" .. L.DISHONORED .. "]")
			points = Fmt.Color(Fmt.RED, "0")
		end
		local dw, dl = m.duelWins or 0, m.duelLosses or 0
		local duels = (dw + dl > 0) and Fmt.Score(dw, dl) or grey("–")
		return {
			name, rank, tostring(m.owKills or 0), tostring(m.bgKills or 0),
			Fmt.Color(Fmt.GOLD, tostring(m.kills or 0)), points, duels,
			tostring(ns.Progress.CountBits(m.ach)) .. grey(" / " .. #ns.Achievements),
		}
	end,
	notice = function()
		local st = ns.Progress:Stats()
		if not st then return "" end
		local total = ns.Progress.TotalKills(st)
		local rank, nextTier = ns.Progress:MyRank()
		local text = (st.bgKills or 0) > 0
			and L.MY_RANK_SPLIT:format(rank and rank.title or L.UNRANKED, total, st.kills, st.bgKills)
			or L.MY_RANK:format(rank and rank.title or L.UNRANKED, total)
		if nextTier then text = text .. "   ·   " .. L.NEXT_RANK:format(nextTier.title, nextTier.kills - total) end
		return text
	end,
	empty = L.EMPTY_RANKS,
}

-- History (Battlegrounds, Duels & Hotspots) --------------------------------

local HISTORY_BG_COLS = {
	{ title = L.COL_MAP, w = 200 }, { title = L.COL_RESULT, w = 76 }, { title = L.COL_DURATION, w = 70 },
	{ title = L.COL_KB, w = 54 }, { title = L.COL_DEATHS, w = 64 }, { title = L.COL_HK, w = 54 },
	{ title = L.COL_HONOR, w = 90 }, { title = L.COL_WHEN, w = 140 },
}

local HISTORY_DUEL_COLS = {
	{ title = L.COL_OPPONENT, w = 240 }, { title = L.COL_RESULT, w = 90 }, { title = L.COL_DURATION, w = 80 },
	{ title = L.COL_ZONE, w = 240 }, { title = L.COL_WHEN, w = 150 },
}

local HISTORY_HOTSPOT_COLS = {
	{ title = L.COL_ZONE, w = 220 }, { title = L.COL_ACTIVITY, w = 140 }, { title = L.COL_SIGHTINGS, w = 80 },
	{ title = L.COL_KILLS, w = 64 }, { title = L.COL_DEATHS, w = 64 }, { title = L.COL_COORDS, w = 100 },
	{ title = L.COL_WHEN, w = 140 },
}

TABS.h = {
	label = L.TAB_HISTORY,
	personal = true,
	columns = function()
		if Main.historyMode == "duel" then return HISTORY_DUEL_COLS end
		if Main.historyMode == "hotspots" then return HISTORY_HOTSPOT_COLS end
		return HISTORY_BG_COLS
	end,
	items = function()
		if Main.historyMode == "hotspots" then return ns.Hotspots and ns.Hotspots:List() or {} end
		if not ns.History then return {} end
		return Main.historyMode == "duel" and ns.History:DuelList() or ns.History:BGList()
	end,
	matches = function(item, q)
		if Main.historyMode == "duel" then return contains(q, item.opponent, item.zone) end
		if Main.historyMode == "hotspots" then return contains(q, item.zone) end
		return contains(q, item.map)
	end,
	cells = function(item)
		if Main.historyMode == "hotspots" then
			local coords = (item.lastX and item.lastY) and Fmt.Coords(item.lastX, item.lastY):gsub("^%s+", "") or grey("–")
			return {
				Fmt.Color(Fmt.GOLD, item.zone or L.UNKNOWN), "",
				tostring(item.sightings or 0), tostring(item.kills or 0), tostring(item.deaths or 0),
				coords, Fmt.Ago(item.lastAt),
			}
		end
		if Main.historyMode == "duel" then
			local icon = W.ClassInline(item.class, 13)
			local hex = Fmt.ClassHex(item.class)
			local disp = Names.Display(item.opponent or "")
			local name = (icon ~= "" and (icon .. " ") or "") .. (hex and Fmt.Color(hex, disp) or disp)
			local res = item.won and Fmt.Color(GREEN, L.RESULT_WIN) or Fmt.Color(Fmt.RED, L.RESULT_LOSS)
			return {
				name, res, ns.History.FormatDuration(item.dur), item.zone or grey(L.UNKNOWN), Fmt.Ago(item.t),
			}
		end
		local res = item.win == true and Fmt.Color(GREEN, L.RESULT_WIN)
			or (item.win == false and Fmt.Color(Fmt.RED, L.RESULT_LOSS) or grey(L.RESULT_DRAW))
		return {
			item.map or "Battleground", res, ns.History.FormatDuration(item.dur),
			tostring(item.kb or 0), tostring(item.d or 0), tostring(item.hk or 0),
			(item.honor or 0) > 0 and Fmt.Color(Fmt.GOLD, tostring(item.honor)) or grey("0"),
			Fmt.Ago(item.t),
		}
	end,
	meter = function(item, allItems)
		if Main.historyMode ~= "hotspots" then return nil end
		local peak = (allItems and allItems[1] and allItems[1].score) or 1
		local score = item.score or 0
		local ratio = math.max(0.08, math.min(1, score / math.max(1, peak)))
		local color = { 0.85, 0.58, 0.22 }
		if ratio >= 0.75 then
			color = { 0.90, 0.28, 0.24 }
		elseif ratio >= 0.45 then
			color = { 0.96, 0.48, 0.20 }
		end
		return { col = 2, value = score, max = math.max(1, peak), color = color, text = tostring(item.total or 0) }
	end,
	notice = function()
		if Main.historyMode == "hotspots" then
			local list = ns.Hotspots and ns.Hotspots:List() or {}
			return L.HOTSPOTS_SUMMARY:format(#list)
		end
		if not ns.History then return "" end
		local sum = ns.History:Summary()
		if Main.historyMode == "duel" then
			local dwr = sum.duelWinRate and (sum.duelWinRate .. "%") or "–"
			return L.HISTORY_DUEL_SUMMARY:format(sum.duelWins, sum.duelLosses, dwr, sum.duelBest,
				sum.totalKills, sum.owKills, sum.bgKills)
		end
		local wr = sum.bgWinRate and (sum.bgWinRate .. "%") or "–"
		local hph = sum.honorPerHour > 0 and (" (" .. sum.honorPerHour .. "/h)") or ""
		return L.HISTORY_SUMMARY:format(sum.totalKills, sum.totalDeaths, sum.owKills, sum.owDeaths,
			sum.bgKills, sum.bgDeaths, sum.bgTotal, wr, sum.avgHonor, hph, sum.duelWins, sum.duelLosses)
	end,
	empty = function()
		if Main.historyMode == "duel" then return L.HISTORY_EMPTY_DUELS end
		if Main.historyMode == "hotspots" then return L.HISTORY_EMPTY_HOTSPOTS end
		return L.HISTORY_EMPTY_BGS
	end,
}

-- War Ledger (Forever PvP Progression & Vendor Wishlist) -------------------

local LEDGER_OVERVIEW_COLS = {
	{ title = L.LEDGER_COL_CATEGORY, w = 115 }, { title = L.LEDGER_COL_TRACK, w = 260 },
	{ title = L.LEDGER_COL_PROGRESS, w = 265 }, { title = L.LEDGER_COL_NOTE, w = 210 },
}

local LEDGER_WISH_COLS = {
	{ title = L.LEDGER_COL_ITEM, w = 310 }, { title = L.LEDGER_COL_COST, w = 300 },
	{ title = L.LEDGER_COL_STATUS, w = 220 },
}

local function formatItemCost(item)
	local parts = {}
	if (item.honor or 0) > 0 then parts[#parts + 1] = Fmt.Color(Fmt.GOLD, item.honor .. " Honor") end
	if (item.legacy or 0) > 0 then parts[#parts + 1] = Fmt.Color(Fmt.AMBER, item.legacy .. " Legacy") end
	for _, k in ipairs({ "wsg", "ab", "av", "ds" }) do
		local qty = item.marks and item.marks[k]
		if qty and qty > 0 then parts[#parts + 1] = qty .. " " .. k:upper() end
	end
	if (item.gold or 0) > 0 then parts[#parts + 1] = item.gold .. "g" end
	return table.concat(parts, " · ")
end

local function formatItemMissing(miss)
	if not miss or miss.ready then return Fmt.Color(GREEN, L.LEDGER_READY) end
	local parts = {}
	if (miss.needHonor or 0) > 0 then parts[#parts + 1] = miss.needHonor .. "H" end
	if (miss.needLegacy or 0) > 0 then parts[#parts + 1] = miss.needLegacy .. "L" end
	for _, k in ipairs({ "wsg", "ab", "av", "ds" }) do
		if (miss.needMarks and miss.needMarks[k] or 0) > 0 then
			parts[#parts + 1] = miss.needMarks[k] .. " " .. k:upper()
		end
	end
	if (miss.needGold or 0) > 0 then parts[#parts + 1] = miss.needGold .. "g" end
	return Fmt.Color(Fmt.GOLD, L.LEDGER_WISHED) .. " · " .. grey(table.concat(parts, ", "))
end

TABS.l = {
	label = L.TAB_LEDGER,
	personal = true,
	columns = function() return Main.ledgerMode == "wish" and LEDGER_WISH_COLS or LEDGER_OVERVIEW_COLS end,
	items = function()
		if not ns.Ledger then return {} end
		if Main.ledgerMode == "wish" then return ns.Ledger:CatalogList() end
		local snap = ns.Ledger:Snapshot()
		local rows = {}
		local hPct = snap.honorCap > 0 and math.floor(snap.honor * 100 / snap.honorCap + 0.5) or 0
		rows[#rows + 1] = {
			key = "honor", cat = "Currency", track = "Honor Points",
			prog = snap.honor .. " / " .. snap.honorCap .. " (" .. hPct .. "%)",
			val = snap.honor, max = snap.honorCap,
			color = hPct >= 95 and { 0.88, 0.26, 0.24 } or (hPct >= 85 and { 0.94, 0.62, 0.20 } or W.C.gold),
			note = hPct >= 95 and Fmt.Color(Fmt.RED, "Near cap!")
				or (hPct >= 85 and Fmt.Color(Fmt.AMBER, "Spend soon") or grey("Cap " .. snap.honorCap)),
		}
		rows[#rows + 1] = {
			key = "rank", cat = "Rank", track = "Forever PvP Rank",
			prog = "Rank " .. tostring(snap.rank or 0) .. (snap.rankPoints > 0 and (" · " .. snap.rankPoints .. " pts") or ""),
			val = snap.rankCap > 0 and snap.rankPoints or (snap.rank or 0),
			max = snap.rankCap > 0 and snap.rankCap or 14,
			color = { 0.78, 0.56, 0.24 },
			note = snap.rankCap > 0 and ("Cap " .. snap.rankCap) or grey("1–14"),
		}
		if snap.legacyPoints ~= nil then
			rows[#rows + 1] = {
				key = "legacy", cat = "Legacy", track = "PvP Legacy Points",
				prog = tostring(snap.legacyPoints), note = "",
			}
		end
		for i = 1, #snap.markList do
			local m = snap.markList[i]
			rows[#rows + 1] = {
				key = "mark:" .. m.key, cat = "BG Marks", track = m.label,
				prog = m.count .. " / " .. m.cap,
				val = m.count, max = m.cap,
				color = m.count >= m.cap and { 0.88, 0.26, 0.24 }
					or (m.count >= m.cap - 2 and { 0.94, 0.62, 0.20 } or { 0.30, 0.58, 0.86 }),
				note = m.count >= m.cap and Fmt.Color(Fmt.RED, "Capped")
					or (m.count >= m.cap - 2 and Fmt.Color(Fmt.AMBER, "Near cap") or ""),
			}
		end
		for i = 1, #snap.reps do
			local r = snap.reps[i]
			rows[#rows + 1] = {
				key = "rep:" .. r.name, cat = "Reputation", track = r.name,
				prog = r.standing .. (not r.exalted and (" · " .. r.value .. " / " .. r.max) or ""),
				val = r.exalted and 1 or r.value, max = r.exalted and 1 or r.max,
				color = r.exalted and { 0.42, 0.84, 0.52 } or { 0.26, 0.66, 0.48 },
				note = r.exalted and Fmt.Color(GREEN, "Exalted") or "",
			}
		end
		return rows
	end,
	matches = function(item, q)
		if Main.ledgerMode == "wish" then return contains(q, item.name) end
		return contains(q, item.cat, item.track, item.prog)
	end,
	cells = function(item)
		if Main.ledgerMode == "wish" then
			local status = grey("–")
			if item.wished then
				status = formatItemMissing(ns.Ledger and ns.Ledger:ItemMissing(item, Main.ledgerSnap))
			end
			return { item.link or item.name or "", formatItemCost(item), status }
		end
		return { grey(item.cat), item.track, item.val ~= nil and "" or item.prog, item.note or "" }
	end,
	meter = function(item)
		if Main.ledgerMode == "wish" or item.val == nil or not item.max or item.max <= 0 then return nil end
		return { col = 3, value = item.val, max = item.max, color = item.color or W.C.gold, text = item.prog }
	end,
	notice = function()
		if not ns.Ledger then return "" end
		local snap = ns.Ledger:Snapshot()
		Main.ledgerSnap = snap
		local ws = ns.Ledger:WishlistSummary()
		local base = L.LEDGER_SUMMARY:format(snap.rank or 0, snap.honor or 0, snap.honorCap or 25000, ws.count)
		if ws.count == 0 then return base end
		local missing = {}
		if ws.needHonor > 0 then
			local h = L.LEDGER_NEED:format(ws.needHonor)
			if ws.estBGs then h = h .. " (" .. L.LEDGER_EST_BGS:format(ws.estBGs) .. ")" end
			missing[#missing + 1] = h
		end
		if (ws.needLegacy or 0) > 0 then missing[#missing + 1] = ws.needLegacy .. " Legacy" end
		for _, k in ipairs({ "wsg", "ab", "av", "ds" }) do
			if (ws.needMarks[k] or 0) > 0 then missing[#missing + 1] = ws.needMarks[k] .. " " .. k:upper() end
		end
		if (ws.needGold or 0) > 0 then missing[#missing + 1] = ws.needGold .. "g" end
		if #missing == 0 then return base .. "  ·  " .. Fmt.Color(GREEN, L.LEDGER_READY) end
		return base .. "  ·  " .. table.concat(missing, " · ")
	end,
	empty = function() return Main.ledgerMode == "wish" and L.LEDGER_EMPTY_WISH or "" end,
}

-- Achievements -------------------------------------------------------------

TABS.a = {
	label = L.TAB_ACHIEVEMENTS,
	columns = {
		{ title = L.COL_ACHIEVEMENT, w = 200 }, { title = L.COL_DESCRIPTION, w = 420 }, { title = L.COL_EARNED, w = 130 },
		{ title = L.COL_GUILDMATES, w = 140 },
	},
	items = function(s)
		local st = ns.Progress:Stats() or { earned = {} }
		local d = ns.Progress:Derived(st)
		local members = s.store:Members()
		local out = {}
		for i, a in ipairs(ns.Achievements) do
			local others = 0
			for j = 1, #members do
				if members[j].akey ~= s.meKey and ns.Progress.Has(members[j].ach, i) then others = others + 1 end
			end
			local cur, goal = 0, 1
			if a.progress then
				local ok, c, g = pcall(a.progress, st, d)
				if ok and c and g then cur, goal = c, g end
			elseif st.earned[i] then
				cur, goal = 1, 1
			end
			if st.earned[i] then cur = goal end
			out[i] = { key = i, a = a, earned = st.earned[i], others = others, cur = cur, goal = goal }
		end
		return out
	end,
	sort = function(x, y)
		if (x.earned ~= nil) ~= (y.earned ~= nil) then return x.earned ~= nil end
		return x.key < y.key
	end,
	matches = function(item, q) return contains(q, item.a.name, item.a.desc) end,
	cells = function(item)
		local name = item.earned and Fmt.Color(Fmt.GOLD, item.a.name) or grey(item.a.name)
		return {
			name, item.earned and item.a.desc or grey(item.a.desc),
			item.earned and Fmt.Ago(item.earned) or grey("–"),
			item.others > 0 and tostring(item.others) or grey("0"),
		}
	end,
	notice = function()
		local st = ns.Progress:Stats()
		local n = 0
		if st then for _ in pairs(st.earned) do n = n + 1 end end
		return L.ACH_PROGRESS:format(n, #ns.Achievements)
	end,
	empty = "",
}

-- Addon users -------------------------------------------------------------

TABS.u = {
	label = L.TAB_USERS,
	columns = {
		{ title = L.COL_NAME, w = 240 }, { title = L.COL_VERSION, w = 150 }, { title = L.COL_STATUS, w = 320 },
		{ title = L.COL_HEARD, w = 160 },
	},
	items = function() return ns.Users:List() end,
	matches = function(u, q) return contains(q, u.name, u.version) end,
	cells = function(u)
		local name = Names.Display(u.name)
		if u.me then name = Fmt.Color(Fmt.GOLD, name) end
		local status = u.online and Fmt.Color(GREEN, L.USER_ONLINE) or grey(L.USER_OFFLINE)
		if u.source == "friend" and not u.me then
			status = status .. " · " .. Fmt.Color("ff69a8ff", L.USER_FRIEND)
		end
		if u.standing == "old" then
			status = status .. " · " .. Fmt.Color(Fmt.AMBER, L.USER_OLD)
		elseif u.standing == "new" then
			status = status .. " · " .. Fmt.Color(Fmt.AMBER, L.USER_NEW)
		end
		return { name, u.version or grey("?"), status, u.me and grey(L.USER_YOU) or Fmt.Ago(u.t) }
	end,
	notice = function()
		local sum = ns.Users:Summary()
		local text = sum.total > 0 and L.USERS_SUMMARY:format(sum.have, sum.total) or L.USERS_SUMMARY_PLAIN:format(sum.have)
		text = text .. "   ·   " .. L.USERS_ONLINE:format(sum.online)
		if (sum.friends or 0) > 0 then text = text .. "   ·   " .. L.USERS_FRIENDS:format(sum.friends) end
		if sum.old > 0 then text = text .. "   ·   " .. Fmt.Color(Fmt.AMBER, L.USERS_OLD:format(sum.old)) end
		if sum.new > 0 then text = text .. "   ·   " .. Fmt.Color(Fmt.AMBER, L.USERS_NEW:format(sum.new)) end
		return text
	end,
	empty = "",
}

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------

local function tipSubject(subject)
	if subject.kind == "r" then
		GameTooltip:AddLine(Fmt.PlayerName(subject))
		local what = Fmt.Describe(subject.facts)
		if what ~= "" then GameTooltip:AddLine(what, 1, 1, 1) end
		if subject.facts and subject.facts.guild then GameTooltip:AddLine("<" .. subject.facts.guild .. ">", 1, 0.7, 0.28) end
	else
		GameTooltip:AddLine("<" .. subject.name .. ">", 1, 0.7, 0.28)
	end
	for i = 1, #subject.reports do
		local rec = subject.reports[i]
		GameTooltip:AddLine(" ")
		if rec.reason ~= "" then GameTooltip:AddLine("“" .. rec.reason .. "”", 1, 1, 1, true) end
		GameTooltip:AddLine(L.TIP_BY:format(Names.Display(rec.author), Fmt.Ago(rec.at)), 0.66, 0.65, 0.61)
	end
	if (subject.kills or 0) + (subject.deaths or 0) > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L.TIP_SCORE:format(subject.kills, subject.deaths), 1, 1, 1)
	end
	local s = ns.session
	if s and subject.kind == "r" then
		local bounty = ns.Bounties:Line(bountyInfo(subject), subject.key)
		if bounty then GameTooltip:AddLine(bounty, 0.94, 0.78, 0.37) end
	end
	local seen = subject.seen
	if seen then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L.TIP_SEEN:format(Fmt.Ago(seen.at), (Fmt.Zone(seen.map) and (" · " .. Fmt.Zone(seen.map)) or "")
			.. Fmt.Coords(seen.x, seen.y)) .. (seen.by and L.TIP_SEEN_BY:format(Names.Display(seen.by)) or ""),
			0.66, 0.65, 0.61, true)
	end
end

local function tipBounty(view, posterHint)
	local rec = view.rec
	GameTooltip:AddLine(bountyTarget(rec))
	GameTooltip:AddLine(L.BOUNTY_WORTH:format(rec.points), 0.94, 0.78, 0.37)
	if (rec.gold or 0) > 0 or (rec.silver or 0) > 0 then
		GameTooltip:AddLine(L.BOUNTY_GOLD_FIRST:format(Fmt.Money(rec.gold, rec.silver)), 0.94, 0.78, 0.37, true)
	end
	if rec.reward ~= "" then GameTooltip:AddLine(L.BOUNTY_PROMISED:format(rec.reward), 1, 1, 1, true) end
	GameTooltip:AddLine(L.TIP_BY:format(Names.Display(rec.author), Fmt.Ago(rec.at)), 0.66, 0.65, 0.61)
	local debt = view.debt
	if debt then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(debtStatus(debt, GetServerTime()), 1, 1, 1, true)
		GameTooltip:AddLine(L.DEBT_WON_AT:format(Fmt.Ago(debt.at)), 0.66, 0.65, 0.61)
		if debt.open then GameTooltip:AddLine(L.DEBT_HOW, 0.66, 0.65, 0.61, true) end
	elseif #view.claims > 0 then
		GameTooltip:AddLine(" ")
		for i = 1, math.min(#view.claims, 10) do
			local c = view.claims[i]
			GameTooltip:AddDoubleLine(Names.Display(c.author), L.CLAIMS_N:format(c.count), 1, 1, 1, 0.79, 0.78, 0.74)
		end
	end
	if posterHint then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L.POSTER_DBLCLICK_HINT, 0.66, 0.65, 0.61, true)
	end
end

local function tipMember(m)
	GameTooltip:AddLine(Names.Display(m.name))
	if m.dishonored then
		GameTooltip:AddLine(L.TIP_DISHONORED:format(Fmt.Money(m.dishonored.gold, m.dishonored.silver),
			Names.Display(m.dishonored.winner)), 1, 0.54, 0.5, true)
	end
	GameTooltip:AddLine(m.rank and m.rank.title or L.UNRANKED, 0.94, 0.78, 0.37)
	GameTooltip:AddLine(L.MEMBER_LINE_SPLIT:format(m.kills or 0, m.owKills or 0, m.bgKills or 0, m.deaths or 0,
		m.best or 0, m.duelWins or 0, m.duelLosses or 0, m.dishonored and 0 or (m.points or 0)), 1, 1, 1, true)
	local earned = {}
	for i, a in ipairs(ns.Achievements) do
		if ns.Progress.Has(m.ach, i) then earned[#earned + 1] = a.name end
	end
	if #earned > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(table.concat(earned, ", "), 0.79, 0.78, 0.74, true)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.UPDATED:format(Fmt.Ago(m.ts)), 0.66, 0.65, 0.61)
end

local function tipHistory(item)
	if Main.historyMode == "hotspots" then
		GameTooltip:AddLine(item.zone or L.UNKNOWN, 0.94, 0.78, 0.37)
		GameTooltip:AddLine(("%s %d · %s %d · %s %d"):format(L.COL_SIGHTINGS, item.sightings or 0,
			L.COL_KILLS, item.kills or 0, L.COL_DEATHS, item.deaths or 0), 1, 1, 1)
		GameTooltip:AddLine(Fmt.Ago(item.lastAt), 0.66, 0.65, 0.61)
		return
	end
	local sum = ns.History and ns.History:Summary()
	if Main.historyMode == "duel" then
		GameTooltip:AddLine(Names.Display(item.opponent or ""))
		GameTooltip:AddLine(item.won and L.RESULT_WIN or L.RESULT_LOSS, item.won and 0.56 or 1, item.won and 0.82 or 0.54,
			item.won and 0.56 or 0.50)
		if sum then
			local vsOpp = item.key and sum.duelByOpponent[item.key]
			if vsOpp then
				GameTooltip:AddLine(L.HISTORY_VS_OPPONENT:format(Names.Display(vsOpp.name or item.opponent), vsOpp.w, vsOpp.l),
					1, 1, 1)
			end
			local vsCls = item.class and sum.duelByClass[item.class]
			local clsName = item.class and Fmt.ClassName(item.class)
			if vsCls and clsName then
				GameTooltip:AddLine(L.HISTORY_VS_CLASS:format(clsName, vsCls.w, vsCls.l), 0.79, 0.78, 0.74)
			end
		end
		if item.zone then GameTooltip:AddLine(item.zone, 0.79, 0.78, 0.74) end
		GameTooltip:AddLine(Fmt.Ago(item.t), 0.66, 0.65, 0.61)
		return
	end
	GameTooltip:AddLine((item.map or "Battleground") .. (item.score and ("  ·  " .. item.score) or ""), 0.94, 0.78, 0.37)
	GameTooltip:AddLine(L.MATCH_SUMMARY:format(ns.History.FormatDuration(item.dur), item.kb or 0, item.d or 0,
		item.hk or 0, item.honor or 0, Fmt.Ago(item.t)), 1, 1, 1, true)
	if (item.dmg or 0) > 0 or (item.heal or 0) > 0 then
		GameTooltip:AddLine(L.COL_DAMAGE .. " " .. ns.History.ShortNumber(item.dmg or 0) .. "  ·  "
			.. L.COL_HEALING .. " " .. ns.History.ShortNumber(item.heal or 0), 0.79, 0.78, 0.74)
	end
	local ms = sum and item.map and sum.byMap[item.map]
	if ms and (ms.wins + ms.losses) > 0 then
		local wr = math.floor(ms.wins * 100 / (ms.wins + ms.losses) + 0.5)
		GameTooltip:AddLine(L.HISTORY_MAP_RECORD:format(ms.name, ms.wins, ms.losses, wr), 0.79, 0.78, 0.74)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.HISTORY_DBLCLICK_BG, 0.66, 0.65, 0.61)
end

local function tipAchievement(item)
	GameTooltip:AddLine(item.a.name, 0.94, 0.78, 0.37)
	GameTooltip:AddLine(item.a.desc, 1, 1, 1, true)
	if item.goal and item.goal > 1 and not item.earned then
		GameTooltip:AddLine(("%d / %d"):format(item.cur or 0, item.goal), 0.79, 0.78, 0.74)
	end
	local s = ns.session
	if not s then return end
	local who = {}
	for _, m in ipairs(s.store:Members()) do
		if m.akey ~= s.meKey and ns.Progress.Has(m.ach, item.key) then who[#who + 1] = Names.Display(m.author) end
	end
	if #who > 0 then
		table.sort(who)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L.ALSO_EARNED:format(table.concat(who, ", ")), 0.79, 0.78, 0.74, true)
	end
end

local function tipUser(u)
	GameTooltip:AddLine(Names.Display(u.name))
	GameTooltip:AddLine(L.USER_VERSION:format(u.version or "?"), 1, 1, 1)
	if u.standing == "old" then
		GameTooltip:AddLine(L.USER_OLD_TIP, 1, 0.7, 0.28, true)
	elseif u.standing == "new" then
		GameTooltip:AddLine(L.USER_NEW_TIP, 1, 0.7, 0.28, true)
	end
	if not u.me then GameTooltip:AddLine(L.USER_HEARD:format(Fmt.Ago(u.t)), 0.66, 0.65, 0.61) end
end

local function showRowTooltip(row)
	local item = row.item
	if not item then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local tab = Main.tab
	if tab == "u" then
		tipUser(item)
	elseif tab == "r" or tab == "g" then
		tipSubject(item)
	elseif tab == "b" then
		tipBounty(item, true)
	elseif tab == "m" then
		tipMember(item)
	elseif tab == "h" then
		tipHistory(item)
	elseif tab == "l" then
		GameTooltip:AddLine(item.track or item.name or "", 0.94, 0.78, 0.37)
		if item.prog then GameTooltip:AddLine(item.prog, 1, 1, 1) end
		if item.id then
			GameTooltip:AddLine(formatItemCost(item), 1, 1, 1)
			local miss = ns.Ledger and ns.Ledger:ItemMissing(item, Main.ledgerSnap)
			if miss then GameTooltip:AddLine(formatItemMissing(miss), 1, 1, 1) end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(L.LEDGER_DBLCLICK_WISH, 0.66, 0.65, 0.61)
		end
	else
		tipAchievement(item)
	end
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Sub-views: Table Row, Poster Board, Medal Wall, Target Dossier, Rank Bar
---------------------------------------------------------------------------

local function createRow(parent, index)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(ROW_H)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_H)
	row:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.bg:SetTexture(W.FLAT)
	row.bg:SetVertexColor(1, 1, 1, 0)
	row.cells = {}
	for c = 1, MAX_COLS do
		local cell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		cell:SetJustifyH("LEFT")
		cell:SetWordWrap(false)
		row.cells[c] = cell
	end

	-- Inline visual bar for War Ledger progress and Hotspots heat
	local meter = CreateFrame("StatusBar", nil, row, "BackdropTemplate")
	meter:SetHeight(14)
	W.Skin(meter, W.C.well, W.C.edge)
	meter:SetStatusBarTexture(W.FLAT)
	meter:SetMinMaxValues(0, 1)
	meter:EnableMouse(false)
	meter.text = W.CapsFont(meter:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), 10)
	meter.text:SetPoint("CENTER", 0, 0)
	meter:Hide()
	row.meter = meter

	row:SetScript("OnEnter", function(self)
		self.hover = true
		Main:PaintRow(self)
		showRowTooltip(self)
	end)
	row:SetScript("OnLeave", function(self)
		self.hover = false
		Main:PaintRow(self)
		GameTooltip:Hide()
	end)
	row:SetScript("OnClick", function(self)
		local key = self.item and self.item.key
		Main.selected = (Main.selected ~= key) and key or nil
		Main:Refresh()
	end)
	row:SetScript("OnDoubleClick", function(self)
		local item = self.item
		if not item then return end
		if Main.tab == "b" and WantedPoster then
			Main.selected = item.key
			WantedPoster:Open(item)
		elseif Main.tab == "h" and Main.historyMode == "bg" and ns.MatchDialog then
			Main.selected = item.key
			ns.MatchDialog:Open(item)
		elseif Main.tab == "l" and Main.ledgerMode == "wish" and item.id and ns.Ledger then
			ns.Ledger:ToggleWish(item.id)
			Main:Refresh()
		end
	end)
	return row
end

local function createPosterBoard(parent)
	local board = CreateFrame("Frame", nil, parent)
	board:SetPoint("TOPLEFT", PAD, -104)
	board:SetPoint("TOPRIGHT", -PAD, -104)
	board:SetHeight(342)
	board:EnableMouseWheel(true)
	board:Hide()

	board.cards = {}
	local cardW, cardH, gap = 228, 336, 13
	for i = 1, POSTERS_PER_PAGE do
		local card = WantedPoster.CreateCard(board, cardW, cardH)
		card:SetPoint("TOPLEFT", (i - 1) * (cardW + gap), 0)
		card:SetScript("OnEnter", function(self)
			self.hover = true
			self:Paint(self.item and self.item.key == Main.selected)
			if self.item then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				tipBounty(self.item, true)
				GameTooltip:Show()
			end
		end)
		card:SetScript("OnLeave", function(self)
			self.hover = false
			self:Paint(self.item and self.item.key == Main.selected)
			GameTooltip:Hide()
		end)
		card:SetScript("OnClick", function(self, btn)
			if not self.item then return end
			if btn == "RightButton" then
				Main.selected = self.item.key
				WantedPoster:Open(self.item)
				Main:Render()
				Main:UpdateActions()
				return
			end
			local key = self.item.key
			Main.selected = (Main.selected ~= key) and key or nil
			Main:Render()
			Main:UpdateActions()
		end)
		card:SetScript("OnDoubleClick", function(self)
			if not self.item then return end
			Main.selected = self.item.key
			WantedPoster:Open(self.item)
			Main:Render()
			Main:UpdateActions()
		end)
		card:Hide()
		board.cards[i] = card
	end

	board:SetScript("OnMouseWheel", function(_, delta)
		local pages = math.max(1, math.ceil(#Main.items / POSTERS_PER_PAGE))
		local nextPage = math.max(1, math.min(pages, Main.posterPage - delta))
		if nextPage ~= Main.posterPage then
			Main.posterPage = nextPage
			Main:Render()
		end
	end)
	return board
end

local function createMedalCard(parent, w, h)
	local c = CreateFrame("Button", nil, parent, "BackdropTemplate")
	c:SetSize(w, h)
	W.Skin(c, W.C.well, W.C.edge)

	local crest = CreateFrame("Frame", nil, c)
	crest:SetSize(44, 44)
	crest:SetPoint("LEFT", 10, 0)
	crest.back = W.Glyph(crest, "disc", 40, W.C.panel, "BACKGROUND")
	crest.back:SetPoint("CENTER")
	crest.icon = crest:CreateTexture(nil, "ARTWORK")
	crest.icon:SetSize(22, 22)
	crest.icon:SetPoint("CENTER")
	crest.ring = W.Glyph(crest, "ring", 44, nil, "OVERLAY")
	crest.ring:SetPoint("CENTER")
	c.crest = crest

	c.meta = W.CapsFont(W.Label(c, "GameFontDisableSmall"), 9)
	c.meta:SetPoint("TOPRIGHT", -8, -8)
	c.meta:SetJustifyH("RIGHT")

	c.title = W.CapsFont(W.Label(c, "GameFontHighlightSmall"), 12)
	c.title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 10, -2)
	c.title:SetPoint("RIGHT", c.meta, "LEFT", -6, 0)
	c.title:SetWordWrap(false)

	c.desc = W.Label(c, "GameFontDisableSmall")
	c.desc:SetPoint("TOPLEFT", crest, "TOPRIGHT", 10, -18)
	c.desc:SetPoint("RIGHT", c, "RIGHT", -8, 0)
	c.desc:SetHeight(24)
	c.desc:SetWordWrap(true)
	if c.desc.SetMaxLines then c.desc:SetMaxLines(2) end

	local bar = CreateFrame("StatusBar", nil, c, "BackdropTemplate")
	bar:SetPoint("BOTTOMLEFT", crest, "BOTTOMRIGHT", 10, 2)
	bar:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -8, 2)
	bar:SetHeight(12)
	W.Skin(bar, { 0.02, 0.024, 0.03 }, W.C.edge)
	bar:SetStatusBarTexture(W.FLAT)
	bar:SetMinMaxValues(0, 1)
	bar.text = W.CapsFont(bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), 9)
	bar.text:SetPoint("CENTER", 0, 0)
	c.bar = bar

	c:SetScript("OnEnter", function(self)
		self.hover = true
		self:SetBackdropBorderColor(W.C.gold[1], W.C.gold[2], W.C.gold[3], 1)
		if self.item then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			tipAchievement(self.item)
			GameTooltip:Show()
		end
	end)
	c:SetScript("OnLeave", function(self)
		self.hover = false
		local earned = self.item and self.item.earned ~= nil
		local bc = earned and W.C.gold or W.C.edge
		self:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
		GameTooltip:Hide()
	end)
	return c
end

local function createMedalWall(parent, slider)
	local wall = CreateFrame("Frame", nil, parent)
	wall:SetPoint("TOPLEFT", PAD, -104)
	wall:SetPoint("TOPRIGHT", -(PAD + 18), -104)
	wall:SetHeight(344)
	wall:EnableMouseWheel(true)
	wall:Hide()

	wall.cards = {}
	local w, h, gx, gy = 304, 80, 11, 8
	for r = 1, MEDAL_ROWS do
		for col = 1, MEDAL_COLS do
			local idx = (r - 1) * MEDAL_COLS + col
			local card = createMedalCard(wall, w, h)
			card:SetPoint("TOPLEFT", (col - 1) * (w + gx), -(r - 1) * (h + gy))
			card:Hide()
			wall.cards[idx] = card
		end
	end

	wall:SetScript("OnMouseWheel", function(_, delta)
		local low, high = slider:GetMinMaxValues()
		slider:SetValue(math.max(low, math.min(high, slider:GetValue() - delta)))
	end)
	return wall
end

local function createDossierPanel(parent)
	local d = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	d:SetSize(DOSSIER_W, 350)
	d:SetPoint("TOPRIGHT", -PAD, -102)
	W.Skin(d, W.C.well, W.C.steel)
	W.Brackets(d, W.C.gold, 10)
	d:Hide()

	d.heading = W.Caption(d, L.DOSSIER_TITLE)
	d.heading:SetPoint("TOPLEFT", 10, -8)

	local close = W.Button(d, "X", 20, 18)
	close:SetPoint("TOPRIGHT", -6, -5)
	close:SetScript("OnClick", function()
		Main.selected = nil
		Main:Refresh()
	end)

	d.portrait = Portraits.Create2D(d, 68, 76, { small = true })
	d.portrait:SetPoint("TOPLEFT", 10, -26)

	d.name = W.CapsFont(W.Label(d, "GameFontHighlight"), 14)
	d.name:SetPoint("TOPLEFT", d.portrait, "TOPRIGHT", 8, -2)
	d.name:SetPoint("RIGHT", d, "RIGHT", -10, 0)
	d.name:SetWordWrap(false)

	d.desc = W.Label(d, "GameFontHighlightSmall")
	d.desc:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -4)
	d.desc:SetPoint("RIGHT", d, "RIGHT", -10, 0)
	d.desc:SetWordWrap(false)

	d.guild = W.Label(d, "GameFontHighlightSmall")
	d.guild:SetPoint("TOPLEFT", d.desc, "BOTTOMLEFT", 0, -3)
	d.guild:SetPoint("RIGHT", d, "RIGHT", -10, 0)
	d.guild:SetWordWrap(false)

	local tag = CreateFrame("Frame", nil, d, "BackdropTemplate")
	tag:SetSize(74, 16)
	tag:SetPoint("TOPLEFT", d.guild, "BOTTOMLEFT", 0, -6)
	tag.text = W.CapsFont(tag:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), 9)
	tag.text:SetPoint("CENTER", 0, 0)
	tag:Hide()
	d.tag = tag

	-- Guild vs Target W-L tug-of-war bar
	local recBox = CreateFrame("Frame", nil, d, "BackdropTemplate")
	recBox:SetPoint("TOPLEFT", 10, -110)
	recBox:SetPoint("TOPRIGHT", -10, -110)
	recBox:SetHeight(48)
	W.Skin(recBox, W.C.panel, W.C.edge)
	recBox.guildLbl = W.Label(recBox, "GameFontHighlightSmall")
	recBox.guildLbl:SetPoint("TOPLEFT", 8, -6)
	recBox.mineLbl = W.Label(recBox, "GameFontDisableSmall")
	recBox.mineLbl:SetPoint("TOPRIGHT", -8, -6)
	recBox.mineLbl:SetJustifyH("RIGHT")
	recBox.lost = recBox:CreateTexture(nil, "ARTWORK")
	recBox.lost:SetTexture(W.FLAT)
	recBox.lost:SetVertexColor(0.86, 0.28, 0.28, 1)
	recBox.lost:SetPoint("BOTTOMLEFT", 8, 10)
	recBox.lost:SetPoint("BOTTOMRIGHT", -8, 10)
	recBox.lost:SetHeight(6)
	recBox.won = recBox:CreateTexture(nil, "OVERLAY")
	recBox.won:SetTexture(W.FLAT)
	recBox.won:SetVertexColor(0.46, 0.84, 0.54, 1)
	recBox.won:SetHeight(6)
	recBox.won:SetPoint("LEFT", recBox.lost, "LEFT", 0, 0)
	d.recBox = recBox

	-- Active contract callout (optional)
	local cBox = CreateFrame("Frame", nil, d, "BackdropTemplate")
	cBox:SetPoint("TOPLEFT", 10, -166)
	cBox:SetPoint("TOPRIGHT", -10, -166)
	cBox:SetHeight(38)
	W.Skin(cBox, { 0.11, 0.09, 0.04 }, { 0.62, 0.49, 0.22 })
	cBox.label = W.CapsFont(W.Label(cBox, "GameFontNormalSmall", L.DOSSIER_CONTRACT), 9)
	cBox.label:SetPoint("TOPLEFT", 8, -5)
	cBox.label:SetTextColor(W.C.gold[1], W.C.gold[2], W.C.gold[3])
	cBox.val = W.Label(cBox, "GameFontHighlightSmall")
	cBox.val:SetPoint("BOTTOMLEFT", 8, 6)
	cBox.val:SetPoint("RIGHT", -78, 0)
	cBox.val:SetWordWrap(false)
	cBox.btn = W.Button(cBox, L.DOSSIER_VIEW_POSTER, 72, 22)
	cBox.btn:SetPoint("RIGHT", -6, 0)
	cBox.btn:SetSelected(true)
	cBox.btn:SetScript("OnClick", function()
		if d.bountyView and WantedPoster then WantedPoster:Open(d.bountyView) end
	end)
	cBox:Hide()
	d.contractBox = cBox

	d.intelHead = W.Caption(d, L.DOSSIER_INTEL)
	d.intelHead:SetPoint("TOPLEFT", 10, -212)

	d.intel = W.Label(d, "GameFontHighlightSmall")
	d.intel:SetPoint("TOPLEFT", d.intelHead, "BOTTOMLEFT", 0, -4)
	d.intel:SetPoint("RIGHT", d, "RIGHT", -10, 0)
	d.intel:SetJustifyV("TOP")
	d.intel:SetWordWrap(true)

	d.seen = W.Label(d, "GameFontDisableSmall")
	d.seen:SetPoint("BOTTOMLEFT", 10, 10)
	d.seen:SetPoint("BOTTOMRIGHT", -10, 10)
	d.seen:SetWordWrap(true)
	d.intel:SetPoint("BOTTOM", d.seen, "TOP", 0, 8)
	return d
end

local function createRankHeader(parent)
	local r = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	r:SetPoint("TOPLEFT", PAD, -100)
	r:SetPoint("TOPRIGHT", -PAD, -100)
	r:SetHeight(24)
	W.Skin(r, W.C.well, W.C.edge)

	local bar = CreateFrame("StatusBar", nil, r)
	bar:SetPoint("TOPLEFT", 2, -2)
	bar:SetPoint("BOTTOMRIGHT", -2, 2)
	bar:SetStatusBarTexture(W.FLAT)
	bar:SetStatusBarColor(W.C.gold[1] * 0.65, W.C.gold[2] * 0.65, W.C.gold[3] * 0.65, 1)
	bar:SetMinMaxValues(0, 1)
	r.bar = bar

	r.text = W.CapsFont(bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), 11)
	r.text:SetPoint("CENTER", 0, 0)
	r:Hide()
	return r
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

function Main:Build()
	local f = W.Panel(UIParent, "BusinessMeetingMainFrame")
	self.frame = f
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	W.Movable(f)
	f:Hide()
	tinsert(UISpecialFrames, "BusinessMeetingMainFrame")

	-- Header
	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("TOPLEFT", PAD, -9)
	icon:SetTexture(W.ICON)
	local title = W.Heading(f, nil, 18, W.C.text)
	title:SetText(W.Caps(ns.TITLE) .. " |c" .. W.GOLD_HEX .. "// PVP|r")
	title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	f.subtitle = W.Caption(f)
	f.subtitle:SetPoint("LEFT", title, "RIGHT", 10, -1)
	local close = W.Button(f, "X", 26, 22)
	close:SetPoint("TOPRIGHT", -PAD, -9)
	close:SetScript("OnClick", function() f:Hide() end)
	local options = W.Button(f, L.OPTIONS, 70, 22)
	options:SetPoint("RIGHT", close, "LEFT", -6, 0)
	options:SetScript("OnClick", function() ns:OpenOptions() end)
	local radar = W.Button(f, L.RADAR_TITLE, 70, 22)
	radar:SetPoint("RIGHT", options, "LEFT", -6, 0)
	radar:SetScript("OnClick", function() ns.RadarUI:Toggle() end)

	local rule = f:CreateTexture(nil, "ARTWORK")
	rule:SetTexture(W.FLAT)
	rule:SetVertexColor(W.C.edge[1], W.C.edge[2], W.C.edge[3], 1)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 1, -40)
	rule:SetPoint("TOPRIGHT", -1, -40)

	-- Tabs
	f.tabs = {}
	local prev
	for _, key in ipairs(TAB_ORDER) do
		local b = W.Button(f, TABS[key].label, 70, 26, "tab")
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("TOPLEFT", PAD, -50) end
		b:SetScript("OnClick", function() Main:SetTab(key) end)
		f.tabs[key] = b
		prev = b
	end
	f.tabPlayers, f.tabGuilds = f.tabs.r, f.tabs.g

	f.add = W.Button(f, L.ADD_TARGET, 130, 26, "danger")
	f.add:SetPoint("TOPRIGHT", -PAD, -50)
	f.add:SetScript("OnClick", function() Main:OnAdd() end)

	f.search = W.EditBox(f, 154, 26, 40)
	f.search:SetPoint("RIGHT", f.add, "LEFT", -10, 0)
	f.search:SetScript("OnTextChanged", function()
		Main.offset = 0
		Main.posterPage = 1
		Main:Refresh()
	end)
	local searchLabel = W.Caption(f, L.SEARCH)
	searchLabel:SetPoint("RIGHT", f.search, "LEFT", -6, 0)

	-- Notice + right-side view/style/paging controls
	f.viewBtn = W.Button(f, L.POSTER_VIEW_LIST, 72, 20)
	f.viewBtn:SetPoint("TOPRIGHT", -PAD, -79)
	f.viewBtn:SetScript("OnClick", function() Main:ToggleView() end)
	f.viewBtn:Hide()

	f.styleBtn = W.Button(f, L.POSTER_STYLE_NOIR, 78, 20)
	f.styleBtn:SetPoint("RIGHT", f.viewBtn, "LEFT", -4, 0)
	f.styleBtn:SetScript("OnClick", function()
		ns.settings.posterStyle = (WantedPoster.CurrentStyle() == "parchment") and "noir" or "parchment"
		Main:Render()
		if WantedPoster.frame and WantedPoster.frame:IsShown() then WantedPoster:Render() end
	end)
	f.styleBtn:Hide()

	f.pageNext = W.Button(f, ">", 22, 20)
	f.pageNext:SetPoint("RIGHT", f.styleBtn, "LEFT", -8, 0)
	f.pageNext:SetScript("OnClick", function()
		local pages = math.max(1, math.ceil(#Main.items / POSTERS_PER_PAGE))
		if Main.posterPage < pages then
			Main.posterPage = Main.posterPage + 1
			Main:Render()
		end
	end)
	f.pageNext:Hide()

	f.pageText = W.CapsFont(W.Label(f, "GameFontDisableSmall"), 10)
	f.pageText:SetPoint("RIGHT", f.pageNext, "LEFT", -4, 0)
	f.pageText:SetJustifyH("CENTER")
	f.pageText:Hide()

	f.pagePrev = W.Button(f, "<", 22, 20)
	f.pagePrev:SetPoint("RIGHT", f.pageText, "LEFT", -4, 0)
	f.pagePrev:SetScript("OnClick", function()
		if Main.posterPage > 1 then
			Main.posterPage = Main.posterPage - 1
			Main:Render()
		end
	end)
	f.pagePrev:Hide()

	f.notice = W.Label(f, "GameFontDisableSmall")
	f.notice:SetPoint("TOPLEFT", PAD, -82)
	f.notice:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)

	-- Ranks progress header bar
	f.rankBar = createRankHeader(f)

	-- Column headers
	f.heads = {}
	for c = 1, MAX_COLS do
		f.heads[c] = W.Caption(f)
	end

	-- List
	local list = CreateFrame("Frame", nil, f)
	f.list = list
	list:SetPoint("TOPLEFT", PAD, -LIST_TOP)
	list:SetPoint("TOPRIGHT", -(PAD + 18), -LIST_TOP)
	list:SetHeight(ROWS * ROW_H)
	list:EnableMouseWheel(true)
	f.rows = {}
	for i = 1, ROWS do
		f.rows[i] = createRow(list, i)
	end

	local slider = CreateFrame("Slider", nil, f, "BackdropTemplate")
	f.slider = slider
	slider:SetPoint("TOPRIGHT", -PAD, -LIST_TOP)
	slider:SetSize(12, ROWS * ROW_H)
	slider:SetOrientation("VERTICAL")
	W.Skin(slider, { 0.04, 0.04, 0.05 }, { 0.14, 0.15, 0.18 })
	slider:SetThumbTexture(W.FLAT)
	local thumb = slider:GetThumbTexture()
	thumb:SetSize(10, 36)
	thumb:SetVertexColor(W.C.gold[1], W.C.gold[2], W.C.gold[3], 1)
	slider:SetMinMaxValues(0, 0)
	slider:SetValueStep(1)
	slider:SetValue(0)
	slider:SetScript("OnValueChanged", function(_, value)
		local offset = math.floor(value + 0.5)
		if offset ~= Main.offset then
			Main.offset = offset
			Main:Render()
		end
	end)
	list:SetScript("OnMouseWheel", function(_, delta)
		local low, high = slider:GetMinMaxValues()
		slider:SetValue(math.max(low, math.min(high, slider:GetValue() - delta * 3)))
	end)

	-- Visual sub-views
	f.posterBoard = createPosterBoard(f)
	f.medalWall = createMedalWall(f, slider)
	f.dossier = createDossierPanel(f)

	f.empty = W.Label(f, "GameFontDisable")
	f.empty:SetPoint("CENTER", 0, -24)
	f.empty:SetJustifyH("CENTER")

	-- Actions on the selected row
	f.removeMine = W.Button(f, L.REMOVE_MINE, 150, 26)
	f.removeMine:SetPoint("BOTTOMLEFT", PAD, 34)
	f.removeMine:SetScript("OnClick", function() Main:OnRemoveMine() end)
	f.edit = W.Button(f, L.EDIT, 110, 26)
	f.edit:SetPoint("LEFT", f.removeMine, "RIGHT", 6, 0)
	f.edit:SetScript("OnClick", function() Main:OnEdit() end)
	f.bounty = W.Button(f, L.POST_BOUNTY, 130, 26)
	f.bounty:SetPoint("LEFT", f.edit, "RIGHT", 6, 0)
	f.bounty:SetScript("OnClick", function() Main:OnBounty() end)
	f.removeAll = W.Button(f, L.REMOVE_ALL, 210, 26, "danger")
	f.removeAll:SetPoint("LEFT", f.bounty, "RIGHT", 6, 0)
	f.removeAll:SetScript("OnClick", function() Main:OnRemoveAll() end)

	f.inspectPoster = W.Button(f, L.POSTER_INSPECT, 134, 26)
	f.inspectPoster:SetPoint("BOTTOMRIGHT", -PAD, 34)
	f.inspectPoster:SetScript("OnClick", function() Main:OnInspectPoster() end)
	f.inspectPoster:Hide()

	-- Footer
	local foot = f:CreateTexture(nil, "ARTWORK")
	foot:SetTexture(W.FLAT)
	foot:SetVertexColor(W.C.edge[1], W.C.edge[2], W.C.edge[3], 1)
	foot:SetHeight(1)
	foot:SetPoint("BOTTOMLEFT", 1, 26)
	foot:SetPoint("BOTTOMRIGHT", -1, 26)
	f.status = W.Label(f, "GameFontDisableSmall")
	f.status:SetPoint("BOTTOMLEFT", PAD, 8)
	f.syncStatus = W.Label(f, "GameFontDisableSmall")
	f.syncStatus:SetPoint("BOTTOMRIGHT", -PAD, 8)
	f.syncStatus:SetJustifyH("RIGHT")

	local sinceRefresh, sinceStatus = 0, 0
	f:SetScript("OnShow", function()
		Main:Refresh()
	end)
	f:SetScript("OnUpdate", function(_, elapsed)
		sinceRefresh = sinceRefresh + elapsed
		sinceStatus = sinceStatus + elapsed
		if Main.stale and sinceRefresh > 0.3 then
			sinceRefresh = 0
			Main:Refresh()
		elseif sinceStatus > 1 then
			sinceStatus = 0
			Main:UpdateStatus()
			Main:UpdateActions()
		end
	end)
end

---------------------------------------------------------------------------
-- State & layout
---------------------------------------------------------------------------

function Main:SetTab(tab)
	if self.tab == tab or not TABS[tab] then return end
	self.tab = tab
	self.offset = 0
	self.posterPage = 1
	self.selected = nil
	self:Refresh()
end

function Main:ToggleView()
	if self.tab == "b" then
		ns.settings.bountyView = isPosterBoard() and "list" or "board"
		self.offset = 0
		self.posterPage = 1
		self:Refresh()
	elseif self.tab == "a" then
		ns.settings.medalsView = isMedalWall() and "list" or "wall"
		self.offset = 0
		self:Refresh()
	end
end

function Main:UpdateRankBar()
	local f = self.frame
	if not (f and f.rankBar) then return end
	if self.tab ~= "m" or not ns.Progress then
		f.rankBar:Hide()
		return
	end
	local st = ns.Progress:Stats()
	if not st then
		f.rankBar:Hide()
		return
	end
	local total = ns.Progress.TotalKills(st)
	local rank, nextTier = ns.Progress:MyRank()
	local curBase = rank and rank.kills or 0
	if nextTier then
		local span = math.max(1, nextTier.kills - curBase)
		local prog = math.max(0, total - curBase)
		f.rankBar.bar:SetMinMaxValues(0, span)
		f.rankBar.bar:SetValue(math.min(span, prog))
		f.rankBar.text:SetText(W.Caps(L.RANK_PROGRESS_NEXT:format(
			rank and rank.title or L.UNRANKED, nextTier.title, total, nextTier.kills, nextTier.kills - total)))
	else
		f.rankBar.bar:SetMinMaxValues(0, 1)
		f.rankBar.bar:SetValue(1)
		f.rankBar.text:SetText(W.Caps(L.RANK_PROGRESS_MAX:format(total)))
	end
	f.rankBar:Show()
end

function Main:UpdateDossier()
	local f = self.frame
	if not (f and f.dossier) then return end
	if not showDossierDrawer() then
		f.dossier:Hide()
		return
	end
	local s = ns.session
	local subject = s.store:Player(self.selected)
	if not subject then
		f.dossier:Hide()
		return
	end
	local d = f.dossier
	local info = ns.Dossier and ns.Dossier:Resolve(subject.key, subject.name, "p") or {}
	local facts = subject.facts or {}
	local merged = {
		scope = "p",
		name = subject.name,
		class = facts.class or info.class,
		race = facts.race or info.race,
		sex = info.sex,
		level = facts.level or info.level,
		guild = facts.guild or info.guild,
		faction = info.faction,
	}
	d.portrait:Set(merged, "noir")

	local cr, cg, cb = Portraits.ClassRGB(merged.class)
	d.name:SetText(W.NameCaps(Names.Display(subject.name)))
	if cr then d.name:SetTextColor(cr, cg, cb) else d.name:SetTextColor(W.C.text[1], W.C.text[2], W.C.text[3]) end

	local desc = Fmt.Describe(merged)
	d.desc:SetText(desc ~= "" and desc or grey(L.UNKNOWN))
	if merged.guild then
		d.guild:SetText(Fmt.Color(Fmt.AMBER, "<" .. merged.guild .. ">"))
	else
		d.guild:SetText(grey(L.NO_GUILD))
	end

	-- Nemesis / Prey rivalry tag
	local mk, md = info.myKills or 0, info.myDeaths or 0
	if md >= 2 and md > mk then
		W.Skin(d.tag, { 0.48, 0.08, 0.09 }, { 0.94, 0.30, 0.30 })
		d.tag.text:SetText(L.DOSSIER_NEMESIS)
		d.tag.text:SetTextColor(1, 0.88, 0.88)
		d.tag:Show()
	elseif mk >= 3 and mk > md then
		W.Skin(d.tag, { 0.10, 0.32, 0.16 }, { 0.48, 0.85, 0.56 })
		d.tag.text:SetText(L.DOSSIER_PREY)
		d.tag.text:SetTextColor(0.86, 1, 0.88)
		d.tag:Show()
	else
		d.tag:Hide()
	end

	-- W-L record box + tug-of-war bar
	local gk, gd = subject.kills or 0, subject.deaths or 0
	d.recBox.guildLbl:SetText(L.DOSSIER_GUILD_REC .. ": " .. Fmt.Score(gk, gd))
	d.recBox.mineLbl:SetText(L.TILE_YOU .. ": " .. Fmt.Score(mk, md))
	local total = gk + gd
	local trackW = DOSSIER_W - 36
	d.recBox.lost:SetShown(total > 0)
	d.recBox.won:SetShown(gk > 0)
	if gk > 0 and total > 0 then d.recBox.won:SetWidth(math.max(2, trackW * gk / total)) end

	-- Active contract on this player?
	local pts, cnt, bList, gold, silver = ns.Bounties:Worth(bountyInfo(subject), subject.key)
	d.bountyView = (cnt and cnt > 0 and bList and bList[1]) or nil
	if d.bountyView then
		local money = ((gold or 0) > 0 or (silver or 0) > 0) and (Fmt.MoneyCompact(gold, silver, 11) .. " · ") or ""
		d.contractBox.val:SetText(money .. Fmt.Color(Fmt.GOLD, L.TILE_POINTS:format(pts)))
		d.contractBox:Show()
		d.intelHead:ClearAllPoints()
		d.intelHead:SetPoint("TOPLEFT", 10, -212)
	else
		d.contractBox:Hide()
		d.intelHead:ClearAllPoints()
		d.intelHead:SetPoint("TOPLEFT", 10, -166)
	end

	local lines = {}
	for i = 1, math.min(#subject.reports, 3) do
		local r = subject.reports[i]
		local q = r.reason ~= "" and ("“" .. r.reason .. "” ") or ""
		lines[#lines + 1] = q .. grey("— " .. Names.Display(r.author))
	end
	d.intel:SetText(table.concat(lines, "\n"))

	local seen = subject.seen
	if seen then
		local z = Fmt.Zone(seen.map)
		d.seen:SetText(L.TIP_SEEN:format(Fmt.Ago(seen.at), (z and (" · " .. z) or "") .. Fmt.Coords(seen.x, seen.y)))
	else
		d.seen:SetText(grey(L.NOT_SEEN))
	end
	d:Show()
end

--- Rebuild the visible list from the store.
function Main:Refresh()
	local f = self.frame
	if not f or not f:IsShown() then
		self.stale = true
		return
	end
	self.stale = false
	local session = ns.session
	local tab = TABS[self.tab]
	local items = {}
	local query = Util.Fold(Util.Clean(f.search:GetText() or "", 60))
	if session or tab.personal then
		local all = tab.items(session)
		for i = 1, #all do
			if query == "" or tab.matches(all[i], query) then items[#items + 1] = all[i] end
		end
		if tab.sort then table.sort(items, tab.sort) end
	end
	self.items = items
	self.query = query

	local posterMode = isPosterBoard()
	local medalWallMode = isMedalWall()
	local rankMode = self.tab == "m"
	local dossierOpen = showDossierDrawer()

	-- Configure view toggles & notice width
	f.viewBtn:SetShown(self.tab == "b" or self.tab == "a")
	f.styleBtn:SetShown(posterMode)
	if self.tab == "b" then
		f.viewBtn:SetLabel(posterMode and L.POSTER_VIEW_LIST or L.POSTER_VIEW_BOARD)
		f.styleBtn:SetLabel(WantedPoster.CurrentStyle() == "parchment" and L.POSTER_STYLE_NOIR or L.POSTER_STYLE_PARCHMENT)
	elseif self.tab == "a" then
		f.viewBtn:SetLabel(medalWallMode and L.MEDALS_VIEW_LIST or L.MEDALS_VIEW_WALL)
	end

	f.notice:ClearAllPoints()
	f.notice:SetPoint("TOPLEFT", PAD, -82)
	if posterMode then
		local multiPage = math.ceil(#items / POSTERS_PER_PAGE) > 1
		f.notice:SetPoint("RIGHT", multiPage and f.pagePrev or f.styleBtn, "LEFT", -8, 0)
	elseif self.tab == "b" or self.tab == "a" then
		f.notice:SetPoint("RIGHT", f.viewBtn, "LEFT", -8, 0)
	else
		f.notice:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	end

	-- Position list & slider cleanly depending on active sub-view
	local visibleRows = rankMode and (ROWS - 1) or ROWS
	local listTop = rankMode and (LIST_TOP + 26) or LIST_TOP
	local rightInset = dossierOpen and (PAD + DOSSIER_W + 10) or PAD

	f.list:ClearAllPoints()
	f.list:SetPoint("TOPLEFT", PAD, -listTop)
	f.list:SetPoint("TOPRIGHT", -(rightInset + 18), -listTop)
	f.list:SetHeight(visibleRows * ROW_H)

	f.slider:ClearAllPoints()
	if medalWallMode then
		f.slider:SetPoint("TOPRIGHT", -PAD, -104)
		f.slider:SetHeight(344)
	else
		f.slider:SetPoint("TOPRIGHT", -rightInset, -listTop)
		f.slider:SetHeight(visibleRows * ROW_H)
	end

	local last
	if posterMode then
		local pages = math.max(1, math.ceil(#items / POSTERS_PER_PAGE))
		if self.posterPage > pages then self.posterPage = pages end
		if self.posterPage < 1 then self.posterPage = 1 end
		last = 0
	elseif medalWallMode then
		local totalRows = math.ceil(#items / MEDAL_COLS)
		last = math.max(0, totalRows - MEDAL_ROWS)
	else
		last = math.max(0, #items - visibleRows)
	end
	if self.offset > last then self.offset = last end
	f.slider:SetMinMaxValues(0, last)
	f.slider:SetValue(self.offset)
	f.slider:SetShown(not posterMode and last > 0)

	for key, b in pairs(f.tabs) do b:SetSelected(key == self.tab) end
	local scopeText = ""
	if session then
		if session.guild then
			scopeText = " · <" .. session.guild .. ">"
		elseif session.personal then
			scopeText = " · " .. W.Caps(L.FRIENDS_LIST)
		end
	end
	f.subtitle:SetText(W.Caps(L.SUBTITLE) .. scopeText)
	local notice = tab.notice
	if type(notice) == "function" then notice = (session or tab.personal) and notice() or "" end
	f.notice:SetText(notice or "")

	local columns = type(tab.columns) == "function" and tab.columns() or tab.columns
	local showTable = not posterMode and not medalWallMode
	local x = 0
	for c = 1, MAX_COLS do
		local head, col = f.heads[c], columns[c]
		head:ClearAllPoints()
		if showTable and col then
			head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + x + 4, -(listTop - 16))
			head:SetText(W.Caps(col.title))
			head:Show()
			x = x + col.w
		else
			head:Hide()
		end
	end

	self:UpdateRankBar()
	self:UpdateDossier()
	self:Render()
	self:UpdateStatus()
	self:UpdateActions()
end

function Main:PaintRow(row)
	local selected = row.item and row.item.key == self.selected
	if selected then
		row.bg:SetVertexColor(0.55, 0.16, 0.12, 0.45)
	elseif row.hover then
		row.bg:SetVertexColor(1, 1, 1, 0.07)
	elseif self.tab == "m" and row.index and row.index <= 3 then
		local tint = row.index == 1 and { 0.83, 0.66, 0.30, 0.11 }
			or (row.index == 2 and { 0.72, 0.76, 0.84, 0.08 } or { 0.78, 0.48, 0.28, 0.08 })
		row.bg:SetVertexColor(tint[1], tint[2], tint[3], tint[4])
	else
		row.bg:SetVertexColor(1, 1, 1, (row.index % 2 == 0) and 0.025 or 0)
	end
end

function Main:RenderPosterBoard()
	local f = self.frame
	local pages = math.max(1, math.ceil(#self.items / POSTERS_PER_PAGE))
	if self.posterPage > pages then self.posterPage = pages end
	local showPaging = pages > 1
	f.pagePrev:SetShown(showPaging)
	f.pageNext:SetShown(showPaging)
	f.pageText:SetShown(showPaging)
	if showPaging then
		f.pageText:SetText(L.POSTER_PAGE:format(self.posterPage, pages))
		f.pagePrev:SetEnabled(self.posterPage > 1)
		f.pageNext:SetEnabled(self.posterPage < pages)
	end
	f.styleBtn:SetLabel(WantedPoster.CurrentStyle() == "parchment" and L.POSTER_STYLE_NOIR or L.POSTER_STYLE_PARCHMENT)

	local startIdx = (self.posterPage - 1) * POSTERS_PER_PAGE
	for i = 1, POSTERS_PER_PAGE do
		local card = f.posterBoard.cards[i]
		local item = self.items[startIdx + i]
		if item then
			card:Set(item, item.key == self.selected)
			card:Show()
		else
			card.item = nil
			card:Hide()
		end
	end
	f.posterBoard:Show()
end

function Main:RenderMedalWall()
	local f = self.frame
	local startIdx = self.offset * MEDAL_COLS
	for i = 1, MEDAL_COLS * MEDAL_ROWS do
		local card = f.medalWall.cards[i]
		local item = self.items[startIdx + i]
		card.item = item
		if item then
			local a = item.a
			local earned = item.earned ~= nil
			local catCol = MEDAL_CAT_COLORS[a.cat] or W.C.gold
			local bg = earned and { 0.11, 0.095, 0.048 } or W.C.well
			local border = earned and W.C.gold or W.C.edge
			W.Skin(card, bg, border)

			card.crest.icon:SetTexture(W.MEDIA .. (a.icon or "chevrons"))
			if earned then
				card.crest.back:SetVertexColor(0.20, 0.16, 0.07, 1)
				card.crest.icon:SetVertexColor(catCol[1], catCol[2], catCol[3], 1)
				card.crest.ring:SetVertexColor(W.C.gold[1], W.C.gold[2], W.C.gold[3], 1)
				card.title:SetText(W.Caps(a.name))
				card.title:SetTextColor(W.C.gold[1], W.C.gold[2], W.C.gold[3])
				card.desc:SetText(a.desc)
				card.desc:SetTextColor(W.C.soft[1], W.C.soft[2], W.C.soft[3])
				card.meta:SetText(W.Caps(Fmt.Ago(item.earned)))
				card.meta:SetTextColor(0.56, 0.85, 0.56)
				card.bar:SetMinMaxValues(0, 1)
				card.bar:SetValue(1)
				card.bar:SetStatusBarColor(W.C.gold[1] * 0.85, W.C.gold[2] * 0.85, W.C.gold[3] * 0.85, 1)
				card.bar.text:SetText(L.MEDAL_EARNED)
			else
				card.crest.back:SetVertexColor(0.05, 0.055, 0.068, 1)
				card.crest.icon:SetVertexColor(0.36, 0.38, 0.42, 0.8)
				card.crest.ring:SetVertexColor(0.26, 0.28, 0.32, 0.8)
				card.title:SetText(W.Caps(a.name))
				card.title:SetTextColor(W.C.muted[1], W.C.muted[2], W.C.muted[3])
				card.desc:SetText(a.desc)
				card.desc:SetTextColor(0.50, 0.52, 0.56)
				if item.others == 1 then
					card.meta:SetText(W.Caps(L.MEDAL_GUILDMATE_ONE))
				elseif item.others > 1 then
					card.meta:SetText(W.Caps(L.MEDAL_GUILDMATES:format(item.others)))
				else
					card.meta:SetText("")
				end
				card.meta:SetTextColor(W.C.muted[1], W.C.muted[2], W.C.muted[3])
				local goal = math.max(1, item.goal or 1)
				local cur = math.min(goal, item.cur or 0)
				card.bar:SetMinMaxValues(0, goal)
				card.bar:SetValue(cur)
				card.bar:SetStatusBarColor(catCol[1] * 0.55, catCol[2] * 0.55, catCol[3] * 0.55, 1)
				card.bar.text:SetText(("%d / %d"):format(cur, goal))
			end
			card:Show()
		else
			card:Hide()
		end
	end
	f.medalWall:Show()
end

--- Fill the visible rows (or active custom board/wall) from the current offset.
function Main:Render()
	local f = self.frame
	if not f then return end
	local tab = TABS[self.tab]
	local posterMode = isPosterBoard()
	local medalWallMode = isMedalWall()
	local rankMode = self.tab == "m"

	if not posterMode then
		f.posterBoard:Hide()
		f.pagePrev:Hide()
		f.pageNext:Hide()
		f.pageText:Hide()
	end
	if not medalWallMode then f.medalWall:Hide() end

	if posterMode then
		for i = 1, ROWS do f.rows[i]:Hide() end
		self:RenderPosterBoard()
	elseif medalWallMode then
		for i = 1, ROWS do f.rows[i]:Hide() end
		self:RenderMedalWall()
	else
		local columns = type(tab.columns) == "function" and tab.columns() or tab.columns
		local visibleRows = rankMode and (ROWS - 1) or ROWS
		for i = 1, ROWS do
			local row = f.rows[i]
			local item = (i <= visibleRows) and self.items[self.offset + i] or nil
			row.item = item
			row.index = self.offset + i
			if item then
				local cells = tab.cells(item, row.index)
				local meter = tab.meter and tab.meter(item, self.items) or nil
				local x = 0
				row.meter:Hide()
				for c = 1, MAX_COLS do
					local cell, col = row.cells[c], columns[c]
					cell:ClearAllPoints()
					if col then
						cell:SetPoint("LEFT", row, "LEFT", x + 4, 0)
						cell:SetWidth(col.w - 8)
						cell:SetText(cells[c] or "")
						cell:Show()
						if meter and meter.col == c then
							row.meter:ClearAllPoints()
							row.meter:SetPoint("LEFT", row, "LEFT", x + 4, 0)
							row.meter:SetWidth(math.max(24, col.w - 14))
							row.meter:SetMinMaxValues(0, math.max(1, meter.max))
							row.meter:SetValue(math.min(meter.max, math.max(0, meter.value)))
							row.meter:SetStatusBarColor(meter.color[1], meter.color[2], meter.color[3], 0.85)
							row.meter.text:SetText(meter.text or "")
							row.meter:Show()
						end
						x = x + col.w
					else
						cell:Hide()
					end
				end
				self:PaintRow(row)
				row:Show()
			else
				row.meter:Hide()
				row:Hide()
			end
		end
	end

	if #self.items == 0 then
		local text = L.STATUS_NO_GUILD
		if ns.session or tab.personal then
			local empty = type(tab.empty) == "function" and tab.empty() or tab.empty
			text = (self.query ~= "" and L.EMPTY_SEARCH) or empty
		end
		f.empty:SetText(text)
		f.empty:Show()
	else
		f.empty:Hide()
	end
end

function Main:UpdateActions()
	local f = self.frame
	if not f or not f:IsShown() then return end
	local session = ns.session
	local officer = session and Roster.AmOfficer() or false
	local tab = self.tab
	local list = tab == "r" or tab == "g"
	local mine = list and self.selected and ns:MyReport(tab, self.selected)

	f.removeMine:SetShown(list or tab == "b" or tab == "h" or tab == "l")
	f.inspectPoster:SetShown(tab == "b")
	if tab == "h" then
		f.removeMine:SetLabel(L.HISTORY_BGS)
		f.removeMine:SetSelected(self.historyMode == "bg")
		f.removeMine:SetEnabled(true)
		f.edit:SetShown(true)
		f.edit:SetLabel(L.HISTORY_DUELS)
		f.edit:SetSelected(self.historyMode == "duel")
		f.edit:SetEnabled(true)
		f.bounty:SetShown(true)
		f.bounty:SetLabel(L.HISTORY_HOTSPOTS)
		f.bounty:SetSelected(self.historyMode == "hotspots")
		f.bounty:SetEnabled(true)
		f.removeAll:SetShown(self.historyMode == "bg")
		f.removeAll:SetStyle("normal")
		f.removeAll:SetLabel(L.VIEW_SCOREBOARD)
		f.removeAll:SetEnabled(self.historyMode == "bg" and self.selected ~= nil)
	elseif tab == "l" then
		f.removeMine:SetLabel(L.LEDGER_OVERVIEW)
		f.removeMine:SetSelected(self.ledgerMode == "overview")
		f.removeMine:SetEnabled(true)
		f.edit:SetShown(true)
		f.edit:SetLabel(L.LEDGER_WISHLIST)
		f.edit:SetSelected(self.ledgerMode == "wish")
		f.edit:SetEnabled(true)
		f.bounty:SetShown(self.ledgerMode == "wish")
		f.bounty:SetLabel(L.LEDGER_TOGGLE_WISH)
		f.bounty:SetSelected(false)
		f.bounty:SetEnabled(self.ledgerMode == "wish" and self.selected ~= nil)
		f.removeAll:SetStyle("danger")
		f.removeAll:Hide()
	elseif tab == "b" then
		f.removeMine:SetSelected(false)
		f.edit:SetSelected(false)
		f.bounty:SetSelected(false)
		local rec = self.selected and session and session.store:Get(self.selected)
		local live = rec and not rec.del and rec.k == "b"
		local debt = live and session.store:Debt(rec, GetServerTime()) or nil
		local poster = live and rec.akey == session.meKey
		local winner = debt ~= nil and debt.wkey == session.meKey
		f.removeMine:SetLabel(officer and L.REMOVE_BOUNTY_ANY or L.REMOVE_BOUNTY)
		f.removeMine:SetEnabled(live and (officer or (poster and not (debt and debt.open))) or false)
		f.edit:SetShown(debt ~= nil and (winner or poster))
		f.edit:SetLabel(winner and L.DEBT_MARK_PAID or L.DEBT_MARK_SENT)
		f.edit:SetEnabled(debt ~= nil and ((winner and debt.open) or (poster and not winner and debt.state == "owed")))
		f.bounty:SetShown(winner)
		f.bounty:SetLabel(L.DEBT_NOT_RECEIVED)
		f.bounty:SetEnabled(winner and debt.state == "sent")
		f.removeAll:SetStyle("danger")
		f.removeAll:SetShown(officer and debt ~= nil)
		f.removeAll:SetLabel(L.DEBT_SETTLE)
		f.removeAll:SetEnabled(debt ~= nil and debt.open)
		f.inspectPoster:SetEnabled(live and true or false)
		f.inspectPoster:SetSelected(live and true or false)
	else
		f.removeMine:SetSelected(false)
		f.edit:SetSelected(false)
		f.bounty:SetSelected(false)
		f.edit:SetShown(list)
		f.edit:SetLabel(L.EDIT)
		f.edit:SetEnabled(mine and true or false)
		f.bounty:SetShown(list)
		f.bounty:SetLabel(L.POST_BOUNTY)
		f.bounty:SetEnabled(self.selected ~= nil)
		f.removeAll:SetStyle("danger")
		f.removeAll:SetShown(list and officer)
		f.removeAll:SetLabel(L.REMOVE_ALL)
		f.removeAll:SetEnabled(self.selected ~= nil)
		f.removeMine:SetLabel(L.REMOVE_MINE)
		f.removeMine:SetEnabled(mine and true or false)
	end

	f.add:Show()
	f.add.tip = nil
	if tab == "g" then
		f.add:SetLabel(L.ADD_GUILD)
		f.add:SetEnabled(officer)
		f.add.tip = (not officer) and L.MSG_NOT_OFFICER or nil
	elseif tab == "r" then
		local ok, info = pcall(ns.Detect.Inspect, "target")
		f.add:SetLabel((ok and info) and L.ADD_TARGET or L.ADD_PLAYER)
		f.add:SetEnabled(session ~= nil)
	elseif tab == "b" then
		f.add:SetLabel(L.POST_BOUNTY)
		f.add:SetEnabled(session ~= nil)
	elseif tab == "m" then
		f.add:SetLabel(L.EDIT_RANKS)
		f.add:SetShown(officer)
		f.add:SetEnabled(officer)
	elseif tab == "u" then
		f.add:SetLabel(L.REFRESH)
		f.add:SetEnabled(session ~= nil)
		f.add.tip = L.REFRESH_TIP
	else
		f.add:Hide()
	end
end

function Main:UpdateStatus()
	local f = self.frame
	if not f or not f:IsShown() then return end
	local session = ns.session
	if not session then
		f.status:SetText(L.STATUS_NO_GUILD)
		f.syncStatus:SetText("")
		return
	end
	local players, guilds = session.store:Counts()
	local sum = ns.Users:Summary()
	local peers = sum.online - 1 -- not counting myself
	local peerText
	if peers <= 0 then
		peerText = session.personal and L.STATUS_ALONE_FRIENDS or L.STATUS_ALONE
	elseif session.personal then
		peerText = L.STATUS_PEERS_FRIENDS:format(peers)
	elseif (sum.friends or 0) > 0 then
		peerText = L.STATUS_PEERS_MIXED:format(peers, sum.friends)
	else
		peerText = L.STATUS_PEERS:format(peers)
	end
	f.status:SetText(L.STATUS_COUNTS:format(players, guilds) .. "   ·   " .. peerText)

	local parts = {}
	local waiting = #session.store:DirtyIds()
	if waiting > 0 then parts[#parts + 1] = Fmt.Color(Fmt.AMBER, L.STATUS_PENDING:format(waiting)) end
	if session.sync.locked and (not ns.Comm or not ns.Comm.InLockdown or ns.Comm.InLockdown()) then
		parts[#parts + 1] = Fmt.Color(Fmt.AMBER, L.STATUS_LOCKED)
	elseif session.store.data.agreedAt then
		parts[#parts + 1] = L.STATUS_SYNCED:format(Fmt.Ago(session.store.data.agreedAt))
	elseif session.store.data.lastSync then
		parts[#parts + 1] = L.STATUS_CONTACT:format(Fmt.Ago(session.store.data.lastSync))
	end
	f.syncStatus:SetText(table.concat(parts, "   ·   "))
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

function Main:OnInspectPoster()
	if self.tab ~= "b" or not self.selected or not WantedPoster then return end
	for i = 1, #self.items do
		if self.items[i].key == self.selected then
			WantedPoster:Open(self.items[i])
			return
		end
	end
end

function Main:OnAdd()
	local tab = self.tab
	if tab == "g" then
		ns.AddDialog:Open("guild", {})
	elseif tab == "b" then
		local ok, info = pcall(ns.Detect.Inspect, "target")
		ns.BountyDialog:Open({ scope = "p", name = ok and info and info.name or nil, info = ok and info or nil })
	elseif tab == "m" then
		ns.RanksDialog:Open()
	elseif tab == "u" then
		ns:Print(ns.Users:Ask() and L.MSG_USERS_ASKED or L.MSG_USERS_WAIT)
	else
		local ok, info = pcall(ns.Detect.Inspect, "target")
		ns.AddDialog:Open("player", { info = ok and info or nil })
	end
end

function Main:OnRemoveMine()
	if self.tab == "h" then
		self.historyMode = "bg"
		self.selected = nil
		self.offset = 0
		self:Refresh()
		return
	end
	if self.tab == "l" then
		self.ledgerMode = "overview"
		self.selected = nil
		self.offset = 0
		self:Refresh()
		return
	end
	if not self.selected then return end
	if self.tab == "b" then
		if ns:RemoveBounty(self.selected) then
			self.selected = nil
			self:Refresh()
		end
	elseif ns:RemoveMine(self.tab, self.selected) then
		self.selected = nil
		self:Refresh()
	end
end

--- The second button: edit my reason, or have my say on a won bounty's gold.
function Main:OnEdit()
	if self.tab == "h" then
		self.historyMode = "duel"
		self.selected = nil
		self.offset = 0
		self:Refresh()
		return
	end
	if self.tab == "l" then
		self.ledgerMode = "wish"
		self.selected = nil
		self.offset = 0
		self:Refresh()
		return
	end
	local s = ns.session
	if not s or not self.selected then return end
	if self.tab == "b" then
		local rec = s.store:Get(self.selected)
		local debt = rec and s.store:Debt(rec, GetServerTime())
		if not debt then return end
		if debt.wkey == s.meKey then
			ns:MarkReceived(self.selected, "r")
		elseif debt.pkey == s.meKey then
			ns:MarkSent(self.selected, true)
		end
		return
	end
	local mine = ns:MyReport(self.tab, self.selected)
	if mine then ns.AddDialog:Open("edit", { kind = mine.k, name = mine.name, reason = mine.reason }) end
end

--- The officers' button: remove every report, settle a bounty debt, or open a saved scoreboard.
function Main:OnRemoveAll()
	if self.tab == "h" then
		if self.historyMode ~= "bg" or not self.selected then return end
		for _, m in ipairs(self.items) do
			if m.key == self.selected then
				if ns.MatchDialog then ns.MatchDialog:Open(m) end
				return
			end
		end
		return
	end
	if not self.selected then return end
	if self.tab == "b" then
		ns:SettleDebt(self.selected, true)
	elseif ns:RemoveAll(self.tab, self.selected) then
		self.selected = nil
	end
end

--- Post a bounty on the selected player or guild; on the bounty board, the
--- winner saying the gold never arrived.
function Main:OnBounty()
	if self.tab == "h" then
		self.historyMode = "hotspots"
		self.selected = nil
		self.offset = 0
		self:Refresh()
		return
	end
	if self.tab == "l" then
		if self.ledgerMode ~= "wish" or not self.selected or not ns.Ledger then return end
		for _, item in ipairs(self.items) do
			if item.key == self.selected and item.id then
				ns.Ledger:ToggleWish(item.id)
				self:Refresh()
				return
			end
		end
		return
	end
	local s = ns.session
	if not s or not self.selected then return end
	if self.tab == "b" then
		ns:MarkReceived(self.selected, "x")
		return
	end
	local subject = self.tab == "g" and s.store:Guild(self.selected) or s.store:Player(self.selected)
	if not subject then return end
	local info = (self.tab ~= "g" and ns.Dossier) and ns.Dossier:Resolve(subject.key, subject.name, "p") or nil
	ns.BountyDialog:Open({ scope = self.tab == "g" and "g" or "p", name = subject.name, info = info })
end

function Main:Toggle()
	if not self.frame then self:Build() end
	self.frame:SetShown(not self.frame:IsShown())
end

function Main:Show(tab)
	if not self.frame then self:Build() end
	if tab then self:SetTab(tab) end
	self.frame:Show()
end

function Main:Init()
	local function markStale()
		Main.stale = true
	end
	ns:Listen("LIST_CHANGED", markStale)
	ns:Listen("SESSION_CHANGED", markStale)
	ns:Listen("ROSTER_CHANGED", markStale)
	ns:Listen("FRIENDS_CHANGED", markStale)
	ns:Listen("PROGRESS_CHANGED", markStale)
	ns:Listen("HISTORY_CHANGED", markStale)
	ns:Listen("LEDGER_CHANGED", markStale)
	ns:Listen("HOTSPOTS_CHANGED", markStale)
	ns:Listen("USERS_CHANGED", markStale)
end
