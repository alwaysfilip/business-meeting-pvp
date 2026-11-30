-- The game side of syncing: guild addon channel, automatic Character &
-- Battle.net friend sync (WHISPER / BNSendGameData), open-world Party/Raid
-- gold bounty sharing, lockdown handling, and the active session.
local _, ns = ...

local Util, Names, Roster = ns.Util, ns.Names, ns.Roster
local L = ns.L

local Comm = { lastSource = "guild" }
ns.Comm = Comm

---------------------------------------------------------------------------
-- Sending and the lockdown
---------------------------------------------------------------------------

--- True when Blizzard's instance / encounter chat messaging lockdown is active.
function Comm.InLockdown()
	local locked = _G.C_ChatInfo and _G.C_ChatInfo.InChatMessagingLockdown
	if locked then
		local ok, value = pcall(locked)
		if ok and not Util.IsSecret(value) and value then return true end
	end
	return false
end

function Comm.InGuild()
	return (_G.IsInGuild and _G.IsInGuild()) and true or false
end

--- True when addon messages can be sent to the guild or to active friend peers.
function Comm.CanSend()
	if Comm.InLockdown() then return false end
	if Comm.InGuild() then return true end
	if ns.settings and ns.settings.friendSync and ns.Friends then
		return #ns.Friends:OnlineTargets(true) > 0
	end
	return false
end

local function onSent(channel, didSend, result)
	if didSend then return end
	ns:Debug("send failed on %s: %s", tostring(channel), tostring(result))
	local session = ns.session
	if session and channel == "state" then session.sync:OnThrottled() end
end

local function sendRaw(prefix, text, chatType, target, channel)
	local ctl = _G.ChatThrottleLib
	if ctl and ctl.SendAddonMessage then
		local ok = pcall(ctl.SendAddonMessage, ctl, "NORMAL", prefix, text, chatType, target, "BusinessMeeting",
			onSent, channel)
		return ok
	end
	local chatInfo = _G.C_ChatInfo
	if not (chatInfo and chatInfo.SendAddonMessage) then return false end
	local ok, result = pcall(chatInfo.SendAddonMessage, prefix, text, chatType, target)
	local success = _G.Enum and _G.Enum.SendAddonMessageResult and _G.Enum.SendAddonMessageResult.Success or 0
	onSent(channel, ok and (result == true or result == success), result)
	return ok
end

--- Send one frame directly to a friend entry (preferring Battle.net game data
--- when available so offline transitions never produce chat errors).
function Comm.SendToFriend(entry, channel, text)
	if Comm.InLockdown() or not entry then return false end
	local prefix = channel == "sight" and ns.PREFIX_SIGHT or ns.PREFIX
	if entry.bnetID and _G.BNSendGameData then
		local ok = pcall(_G.BNSendGameData, entry.bnetID, prefix, text)
		if ok then return true end
	end
	if entry.name then
		return sendRaw(prefix, text, "WHISPER", entry.name, channel)
	end
	return false
end

--- Send one frame to a specific player by canonical name (uses Battle.net if
--- they are an online BNet friend, otherwise WHISPER).
function Comm.SendWhisper(channel, targetName, text)
	if Comm.InLockdown() or type(targetName) ~= "string" or targetName == "" then return false end
	local key = Names.Key(targetName)
	local friend = ns.Friends and ns.Friends.Entry(key)
	if friend and friend.online then
		return Comm.SendToFriend(friend, channel, text)
	end
	local prefix = channel == "sight" and ns.PREFIX_SIGHT or ns.PREFIX
	return sendRaw(prefix, text, "WHISPER", targetName, channel)
end

--- Send one frame to the open-world party or raid (never inside instances).
function Comm.SendGroup(channel, text)
	if Comm.InLockdown() then return false end
	if _G.IsInInstance then
		local ok, inInst, kind = pcall(_G.IsInInstance)
		if ok and inInst and kind ~= "none" then return false end
	end
	local chatType
	if _G.IsInRaid and _G.IsInRaid() then
		chatType = "RAID"
	elseif _G.IsInGroup and _G.IsInGroup() then
		chatType = "PARTY"
	else
		return false
	end
	local prefix = channel == "sight" and ns.PREFIX_SIGHT or ns.PREFIX
	return sendRaw(prefix, text, chatType, nil, channel)
end

--- Hand one frame to the guild channel and/or online friends.
--- channel is "state" or "sight". Returns false when nothing could be queued.
function Comm.Send(channel, text)
	if Comm.InLockdown() then return false end
	local prefix = channel == "sight" and ns.PREFIX_SIGHT or ns.PREFIX
	local sentAny = false
	if Comm.InGuild() then
		if sendRaw(prefix, text, "GUILD", nil, channel) then sentAny = true end
	end
	if ns.settings and ns.settings.friendSync and ns.Friends then
		local isPresence = (channel == "sight" and text:sub(1, 1) == "P")
		local targets = ns.Friends:OnlineTargets(not isPresence)
		for i = 1, #targets do
			if Comm.SendToFriend(targets[i], channel, text) then sentAny = true end
		end
	end
	return sentAny
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------

local function dispatchFrame(prefix, text, who, source, friendEntry)
	local session = ns.session
	if not session then return end
	if prefix == ns.PREFIX then
		Comm.lastSource = source
		session.sync:OnFrame(who, text)
		Comm.lastSource = "guild"
	elseif text:sub(1, 1) == "P" then
		if ns.Users then ns.Users:OnFrame(who, text, source, friendEntry) end
	elseif text:sub(1, 1) == "G" then
		if ns.Bounties then ns.Bounties:OnGoldShare(who, text, source) end
	elseif ns.Sightings then
		ns.Sightings:OnFrame(who, text)
	end
end

local function onAddonMessage(prefix, text, channel, sender)
	-- In restricted contexts these can be secret values, which must not even
	-- be compared.
	if Util.IsSecret(prefix) or Util.IsSecret(text) or Util.IsSecret(channel) or Util.IsSecret(sender) then return end
	if prefix ~= ns.PREFIX and prefix ~= ns.PREFIX_SIGHT then return end
	if type(text) ~= "string" then return end
	if channel == "GUILD" and Comm.onRaw then Comm.onRaw(prefix, text, sender) end
	if not ns.session then return end
	local who = Names.OfSender(sender)
	if not who then return end

	if channel == "GUILD" then
		dispatchFrame(prefix, text, who, "guild", nil)
		return
	end

	if channel == "PARTY" or channel == "RAID" then
		if ns.settings and ns.settings.groupBounties and prefix == ns.PREFIX_SIGHT and text:sub(1, 1) == "G" then
			if ns.Bounties then ns.Bounties:OnGoldShare(who, text, "group") end
		end
		return
	end

	if channel == "WHISPER" then
		local key = Names.Key(who)
		local isFriend = ns.Friends and ns.Friends.IsFriend(key)
		local isGuildie = Roster.IsMember(key)
		if prefix == ns.PREFIX_SIGHT and text:sub(1, 1) == "G" then
			if (ns.settings and (ns.settings.groupBounties or ns.settings.friendSync)) then
				if ns.Bounties then ns.Bounties:OnGoldShare(who, text, isFriend and "friend" or "whisper") end
			end
			return
		end
		if not (ns.settings and ns.settings.friendSync) then return end
		if not (isFriend or isGuildie) then return end
		if isFriend and ns.Friends then ns.Friends:MarkActive(key) end
		dispatchFrame(prefix, text, who, isGuildie and "guild" or "friend", ns.Friends and ns.Friends.Entry(key))
	end
end

local function onBNAddonMessage(prefix, text, _, gameAccountID)
	if Util.IsSecret(prefix) or Util.IsSecret(text) or Util.IsSecret(gameAccountID) then return end
	if not (ns.settings and ns.settings.friendSync) then return end
	if prefix ~= ns.PREFIX and prefix ~= ns.PREFIX_SIGHT then return end
	if type(text) ~= "string" or not ns.session or not ns.Friends then return end
	local who, entry = ns.Friends.ResolveGameAccount(gameAccountID)
	if not (who and entry) then return end
	ns.Friends:MarkActive(entry.key)
	dispatchFrame(prefix, text, who, Roster.IsMember(entry.key) and "guild" or "friend", entry)
end

---------------------------------------------------------------------------
-- Session: guild list, or personal/friends list when not in a guild
---------------------------------------------------------------------------

local function announce(rec, sender, _, direct)
	-- Only speak about changes as they happen, never about the backlog that
	-- arrives while catching up.
	if not direct or not ns.settings.chat then return end
	if rec.k == "b" or rec.k == "k" then
		if ns.Bounties then ns.Bounties.Announce(rec, sender) end
		return
	end
	if rec.k == "d" then
		if ns.Debts then ns.Debts.Announce(rec, sender) end
		return
	end
	if rec.k ~= "r" and rec.k ~= "g" then return end
	local now = GetServerTime()
	if now - rec.ts > 120 then return end
	local subject = rec.k == "g" and ("<" .. rec.name .. ">") or Names.Display(rec.name)
	if rec.del then
		ns:Print(L.MSG_REMOVED:format(Names.Display(sender), subject))
	else
		ns:Print(L.MSG_ADDED:format(Names.Display(sender), subject, rec.reason or ""))
	end
end

local function denied(rec, sender)
	if not ns.settings.chat then return end
	local subject
	if rec.k == "t" then
		subject = L.RANK_LADDER
	elseif rec.k == "m" or rec.k == "k" or rec.k == "c" or rec.k == "d" then
		subject = Names.Display(rec.author)
	else
		subject = (rec.k == "g" or rec.scope == "g") and ("<" .. rec.name .. ">") or Names.Display(rec.name)
	end
	ns:Print(L.MSG_DENIED:format(Names.Display(sender), subject))
end

function ns:UnbindGuild()
	if self.ticker then
		self.ticker:Cancel()
		self.ticker = nil
	end
	if self.session then
		self.session = nil
		self:Fire("SESSION_CHANGED")
	end
end

local function bindSession(sessionKey, data, guildName, personal)
	if ns.session and ns.session.sessionKey == sessionKey then return end
	ns:UnbindGuild()
	local me = Names.Me()
	if not me then return end

	local store = ns.Store.New(data, GetServerTime())
	local sync = ns.Sync.New(store, {
		now = GetTime,
		time = GetServerTime,
		random = function(a, b) return a + (b - a) * math.random() end,
		send = Comm.Send,
		canSend = Comm.CanSend,
		hasLoopback = Comm.InGuild,
		me = me,
		roster = { Ready = Roster.Ready, IsOfficer = Roster.IsOfficer },
	})
	sync.onApplied = announce
	sync.onDenied = denied
	sync.onHeard = function(sender, proto)
		if ns.Users then ns.Users:Heard(sender, nil, proto, Comm.lastSource) end
	end

	ns.session = {
		sessionKey = sessionKey,
		guild = guildName,
		personal = personal and true or false,
		store = store,
		sync = sync,
		me = me,
		meKey = Names.Key(me),
	}
	store:OnChange(function(id, rec, old)
		ns:Fire("LIST_CHANGED", id, rec, old)
	end)
	sync:Start()
	ns.ticker = C_Timer.NewTicker(0.5, function()
		ns.Safe(sync.Tick, sync)
		if sync.newerSeen and not ns.toldNewer then
			ns.toldNewer = true
			ns:Print(L.MSG_NEWER)
		end
	end)
	ns:Debug(personal and "session bound to friends list" or "session bound to the guild list")
	ns:Fire("SESSION_CHANGED")
end

--- Open (or create) the list for this guild and start syncing it.
function ns:BindGuild(guildName)
	local data = self.db.guilds[guildName]
	if type(data) ~= "table" then
		data = {}
		self.db.guilds[guildName] = data
	end
	bindSession("guild:" .. guildName, data, guildName, false)
end

--- Open (or create) the faction-scoped Friends/Personal list when not in a guild.
function ns:BindPersonal()
	local faction = (ns.Detect and ns.Detect.MyFaction()) or "Default"
	self.db.friends = type(self.db.friends) == "table" and self.db.friends or {}
	local data = self.db.friends[faction]
	if type(data) ~= "table" then
		data = {}
		self.db.friends[faction] = data
	end
	bindSession("friends:" .. faction, data, nil, true)
end

--- Follow the player in and out of guilds, falling back to Friends mode when
--- guildless and friendSync is enabled.
function ns:CheckGuild()
	local guild = Roster.GuildName()
	if guild then
		self:BindGuild(guild)
	elseif not Comm.InGuild() then
		if self.settings and self.settings.friendSync then
			self:BindPersonal()
		else
			self:UnbindGuild()
		end
	end
	-- In a guild whose name has not loaded yet: keep what we have and wait
	-- for the next roster event.
end

function Comm:Init()
	local register = _G.C_ChatInfo and _G.C_ChatInfo.RegisterAddonMessagePrefix
	if register then
		Comm.registered = { pcall(register, ns.PREFIX) }
		Comm.registeredSight = { pcall(register, ns.PREFIX_SIGHT) }
	end
	ns:On("CHAT_MSG_ADDON", onAddonMessage)
	ns:On("BN_CHAT_MSG_ADDON", onBNAddonMessage)
	ns:On("PLAYER_GUILD_UPDATE", function() ns:CheckGuild() end)
	ns:On("GUILD_ROSTER_UPDATE", function() ns:CheckGuild() end)
	ns:On("ADDON_RESTRICTION_STATE_CHANGED", function() ns:Fire("LOCK_CHANGED") end)
	ns:On("PLAYER_ENTERING_WORLD", function() ns:Fire("LOCK_CHANGED") end)
	ns:CheckGuild()
end
