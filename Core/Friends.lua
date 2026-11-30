-- Tracks online same-faction friends from both the in-game Character Friends
-- list (C_FriendList) and Battle.net Friends (C_BattleNet) playing WoW: Forever.
-- Used by Comm and Users to sync automatically with friends outside the
-- player's guild without duplicating traffic to guildmates or spamming friends
-- who do not run Business Meeting.
local _, ns = ...

local Util, Names = ns.Util, ns.Names

local Friends = {
	list = {}, -- foldedKey -> { key, name, online, source, bnetID }
	byGameAccount = {}, -- gameAccountID -> entry
	activePeers = {}, -- foldedKey -> server timestamp last heard running the addon
	count = 0,
	onlineCount = 0,
	ready = false,
}
ns.Friends = Friends

Friends.MAX_STATE_TARGETS = 25 -- cap fan-out for H/U/S frames
Friends.MAX_DISCOVERY_TARGETS = 40 -- cap fan-out for lightweight presence pings
Friends.ACTIVE_TTL = 7 * 86400 -- remember active addon peers for a week in memory

local function plain(value, kind)
	if value == nil or Util.IsSecret(value) then return nil end
	if kind and type(value) ~= kind then return nil end
	return value
end

local function isForeverWoW(info)
	local prog = plain(info.clientProgram, "string")
	local wowProg = _G.BNET_CLIENT_WOW or "WoW"
	if prog ~= wowProg and prog ~= "WoW" then return false end
	local myProject = plain(_G.WOW_PROJECT_ID, "number")
	local theirProject = plain(info.wowProjectID, "number")
	if myProject and theirProject and theirProject ~= myProject then return false end
	local myFaction = ns.Detect and ns.Detect.MyFaction()
	local theirFaction = plain(info.factionName, "string")
	if myFaction and theirFaction and theirFaction ~= myFaction then return false end
	return true
end

local function addEntry(list, byGameAccount, canon, online, source, bnetID, myKey)
	if not canon then return end
	local key = Names.Key(canon)
	if myKey and key == myKey then return end
	local e = list[key]
	if not e then
		e = { key = key, name = canon, online = online and true or false, source = source, bnetID = bnetID }
		list[key] = e
	else
		e.online = e.online or (online and true or false)
		if bnetID then e.bnetID = bnetID end
		if e.source ~= source then e.source = "both" end
	end
	if bnetID then byGameAccount[bnetID] = e end
end

local function scanCharFriends(list, byGameAccount, myKey)
	local fl = _G.C_FriendList
	if not (fl and fl.GetNumFriends and fl.GetFriendInfoByIndex) then return end
	local okN, n = pcall(fl.GetNumFriends)
	n = okN and plain(n, "number") or 0
	for i = 1, n do
		local okI, info = pcall(fl.GetFriendInfoByIndex, i)
		if okI and type(info) == "table" then
			local raw = plain(info.name, "string")
			local canon = raw and Names.Canon(raw)
			if canon then
				addEntry(list, byGameAccount, canon, plain(info.connected), "char", nil, myKey)
			end
		end
	end
end

local function scanBNetFriends(list, byGameAccount, myKey)
	local bn = _G.C_BattleNet
	if not (bn and bn.GetNumFriends and bn.GetFriendNumGameAccounts and bn.GetFriendGameAccountInfo) then return end
	local okN, n = pcall(bn.GetNumFriends)
	n = okN and plain(n, "number") or 0
	for i = 1, n do
		local okA, accts = pcall(bn.GetFriendNumGameAccounts, i)
		accts = okA and plain(accts, "number") or 0
		for j = 1, accts do
			local okI, info = pcall(bn.GetFriendGameAccountInfo, i, j)
			if okI and type(info) == "table" and plain(info.isOnline) and isForeverWoW(info) then
				local raw = plain(info.characterName, "string")
				local canon = raw and Names.Canon(raw)
				local gID = plain(info.gameAccountID, "number")
				if canon then
					addEntry(list, byGameAccount, canon, true, "bnet", gID, myKey)
				end
			end
		end
	end
end

--- Rebuild the friend table from C_FriendList and C_BattleNet.
--- When a non-guild friend transitions from offline to online, stagger a
--- lightweight Presence ping so both sides discover each other automatically.
function Friends:Refresh()
	local prevOnline = {}
	for key, e in pairs(self.list) do
		if e.online then prevOnline[key] = true end
	end

	local list, byGameAccount = {}, {}
	local me = Names.Me()
	local myKey = me and Names.Key(me)
	scanCharFriends(list, byGameAccount, myKey)
	scanBNetFriends(list, byGameAccount, myKey)

	local total, online = 0, 0
	local newlyOnline = {}
	for key, e in pairs(list) do
		total = total + 1
		if e.online then
			online = online + 1
			if self.ready and not prevOnline[key] then
				newlyOnline[#newlyOnline + 1] = e
			end
		end
	end

	self.list = list
	self.byGameAccount = byGameAccount
	self.count = total
	self.onlineCount = online
	self.ready = true

	ns:Fire("FRIENDS_CHANGED")

	if ns.settings and ns.settings.friendSync and ns.Users and #newlyOnline > 0 then
		for i = 1, math.min(#newlyOnline, 10) do
			local entry = newlyOnline[i]
			local inGuild = ns.session and not ns.session.personal and ns.Roster and ns.Roster.IsMember(entry.key)
			if not inGuild then
				C_Timer.After(2 + i * 0.5, function()
					if ns.settings and ns.settings.friendSync and Friends.IsOnline(entry.key) then
						ns.Safe(ns.Users.PingFriend, ns.Users, entry, true)
					end
				end)
			end
		end
	end
end

--- Ask the server for a fresh character friends list (rate-limited).
function Friends:Request()
	local now = GetTime()
	if self.asked and now - self.asked < 15 then return end
	self.asked = now
	local fl = _G.C_FriendList
	if fl and fl.ShowFriends then pcall(fl.ShowFriends) end
end

function Friends.IsFriend(key)
	return key ~= nil and Friends.list[key] ~= nil
end

function Friends.IsOnline(key)
	local e = key and Friends.list[key]
	return e and e.online and true or false
end

function Friends.Entry(key)
	return key and Friends.list[key] or nil
end

--- Remember that a friend runs Business Meeting so state & sightings flow to them.
function Friends:MarkActive(key)
	if not key then return end
	local was = self.activePeers[key] ~= nil
	self.activePeers[key] = GetServerTime()
	if not was then ns:Fire("FRIENDS_CHANGED") end
end

--- True when `key` is a friend known to run Business Meeting.
function Friends:IsKnownUser(key)
	if not key then return false end
	local seen = self.activePeers[key]
	if seen and GetServerTime() - seen <= Friends.ACTIVE_TTL then return true end
	local book = ns.Users and ns.Users:Book()
	if book and book[key] then return true end
	local s = ns.session
	if s and s.sync and s.sync.peers and s.sync.peers[key] then return true end
	return false
end

--- Resolve an incoming BN_CHAT_MSG_ADDON gameAccountID to a canonical character
--- name and friend entry, verifying same faction and WoW: Forever project.
function Friends.ResolveGameAccount(gameAccountID)
	gameAccountID = plain(gameAccountID, "number")
	if not gameAccountID then return nil end
	local cached = Friends.byGameAccount[gameAccountID]
	if cached then return cached.name, cached end

	local bn = _G.C_BattleNet
	if not (bn and bn.GetGameAccountInfoByID) then return nil end
	local ok, info = pcall(bn.GetGameAccountInfoByID, gameAccountID)
	if not (ok and type(info) == "table") then return nil end
	if not isForeverWoW(info) then return nil end
	local raw = plain(info.characterName, "string")
	local canon = raw and Names.Canon(raw)
	if not canon then return nil end
	local key = Names.Key(canon)
	local me = Names.Me()
	if me and key == Names.Key(me) then return nil end
	local entry = Friends.list[key] or { key = key, name = canon, online = true, source = "bnet", bnetID = gameAccountID }
	entry.bnetID = gameAccountID
	entry.online = true
	Friends.list[key] = entry
	Friends.byGameAccount[gameAccountID] = entry
	return canon, entry
end

--- Online same-faction friends who are NOT already in our guild.
--- When `onlyKnownPeers` is true, only friends known to run Business Meeting
--- are returned (used for H/U/S traffic to avoid wasting bandwidth on friends
--- without the addon).
function Friends:OnlineTargets(onlyKnownPeers)
	local out = {}
	local inGuildSession = ns.session and not ns.session.personal and ns.Roster and ns.Roster.IsMember
	for key, e in pairs(self.list) do
		if e.online and not (inGuildSession and ns.Roster.IsMember(key)) then
			if not onlyKnownPeers or self:IsKnownUser(key) then
				out[#out + 1] = e
			end
		end
	end
	table.sort(out, function(a, b) return a.key < b.key end)
	local cap = onlyKnownPeers and Friends.MAX_STATE_TARGETS or Friends.MAX_DISCOVERY_TARGETS
	while #out > cap do table.remove(out) end
	return out
end

local pending = false
local function refreshSoon()
	if pending then return end
	pending = true
	C_Timer.After(0.5, function()
		pending = false
		Friends:Refresh()
	end)
end

function Friends:Init()
	ns:On("FRIENDLIST_UPDATE", refreshSoon)
	ns:On("BN_FRIEND_LIST_SIZE_CHANGED", refreshSoon)
	ns:On("BN_FRIEND_INFO_CHANGED", refreshSoon)
	ns:On("BN_FRIEND_ACCOUNT_ONLINE", refreshSoon)
	ns:On("BN_FRIEND_ACCOUNT_OFFLINE", refreshSoon)
	self:Request()
	self:Refresh()
end
