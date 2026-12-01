-- The dialog for posting a bounty on an enemy player or guild: points for
-- every kill, optionally gold/silver for the first one, and optional target
-- appearance (auto-filled when spotted) for the Wanted Poster preview.
local _, ns = ...

local W, Names, Codec, Portraits = ns.W, ns.Names, ns.Codec, ns.Portraits
local L = ns.L

local Dialog = { scope = "p", raceIdx = 0, classIdx = 0, sex = 2 }
ns.BountyDialog = Dialog

local function indexIn(list, val)
	if not val then return 0 end
	for i = 1, #list do
		if list[i] == val then return i end
	end
	return 0
end

function Dialog:UpdatePreview()
	local f = self.frame
	if not f or not f.preview then return end
	local isPlayer = self.scope == "p"
	f.appearLabel:SetShown(isPlayer)
	f.raceBtn:SetShown(isPlayer)
	f.classBtn:SetShown(isPlayer)
	f.sexBtn:SetShown(isPlayer)

	local raceID = isPlayer and Portraits.RACE_ORDER[self.raceIdx] or nil
	local classID = isPlayer and Portraits.CLASS_ORDER[self.classIdx] or nil
	local raceMeta = raceID and Portraits.RaceMeta(raceID)
	local classMeta = classID and Portraits.ClassMeta(classID)
	f.raceBtn:SetLabel(raceMeta and raceMeta.name or L.FIELD_RACE_ANY)
	f.classBtn:SetLabel(classMeta and classMeta.name or L.FIELD_CLASS_ANY)
	f.sexBtn:SetLabel(self.sex == 3 and L.FIELD_SEX_F or L.FIELD_SEX_M)

	local style = ns.WantedPoster and ns.WantedPoster.CurrentStyle() or "parchment"
	f.preview:Set({
		scope = self.scope,
		race = raceID,
		class = classID,
		sex = self.sex,
		level = self.level,
		name = f.name:GetText() or "",
	}, style)
end

function Dialog:Build()
	local f = W.Panel(UIParent, "BusinessMeetingBountyDialog")
	self.frame = f
	f:SetSize(436, 386)
	f:SetPoint("CENTER", 0, 80)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	W.Movable(f)
	f:Hide()
	tinsert(UISpecialFrames, "BusinessMeetingBountyDialog")

	f.title = W.Heading(f, L.DIALOG_BOUNTY)
	f.title:SetPoint("TOPLEFT", 16, -14)

	-- Live mini Wanted Poster portrait preview in the top-right corner
	f.preview = Portraits.Create2D(f, 76, 86, { small = true })
	f.preview:SetPoint("TOPRIGHT", -16, -16)

	f.player = W.Button(f, L.FIELD_PLAYER, 110, 24)
	f.player:SetPoint("TOPLEFT", 16, -44)
	f.player:SetScript("OnClick", function() Dialog:SetScope("p") end)
	f.guild = W.Button(f, L.FIELD_GUILD, 110, 24)
	f.guild:SetPoint("LEFT", f.player, "RIGHT", 4, 0)
	f.guild:SetScript("OnClick", function() Dialog:SetScope("g") end)

	f.name = W.EditBox(f, 316, 26, 72)
	f.name:SetPoint("TOPLEFT", 16, -76)

	local pointsLabel = W.Caption(f, L.FIELD_POINTS)
	pointsLabel:SetPoint("TOPLEFT", 16, -112)
	f.points = W.EditBox(f, 70, 26, 3)
	f.points:SetPoint("TOPLEFT", 16, -128)
	f.points:SetNumeric(true)
	local pointsHint = W.Label(f, "GameFontDisableSmall", L.POINTS_HINT:format(Codec.MAX_POINTS))
	pointsHint:SetPoint("LEFT", f.points, "RIGHT", 8, 0)

	local goldLabel = W.Caption(f, L.FIELD_GOLD)
	goldLabel:SetPoint("TOPLEFT", 206, -112)
	f.gold = W.EditBox(f, 74, 26, 6)
	f.gold:SetPoint("TOPLEFT", 206, -128)
	f.gold:SetNumeric(true)
	local gTag = W.Label(f, "GameFontHighlightSmall", "|cfff0c75eg|r")
	gTag:SetPoint("LEFT", f.gold, "RIGHT", 4, 0)
	f.silver = W.EditBox(f, 44, 26, 2)
	f.silver:SetPoint("LEFT", gTag, "RIGHT", 8, 0)
	f.silver:SetNumeric(true)
	local sTag = W.Label(f, "GameFontHighlightSmall", "|cffd0d4dcs|r")
	sTag:SetPoint("LEFT", f.silver, "RIGHT", 4, 0)

	local rewardLabel = W.Caption(f, L.FIELD_REWARD)
	rewardLabel:SetPoint("TOPLEFT", 16, -162)
	f.reward = W.EditBox(f, 404, 26)
	f.reward:SetPoint("TOPLEFT", 16, -178)
	f.reward:SetMaxBytes(Codec.MAX_REWARD + 1)

	-- Optional appearance selectors (for the Wanted Poster thumbnail when unseen)
	f.appearLabel = W.Caption(f, L.FIELD_APPEARANCE)
	f.appearLabel:SetPoint("TOPLEFT", 16, -214)

	f.raceBtn = W.Button(f, L.FIELD_RACE_ANY, 152, 24)
	f.raceBtn:SetPoint("TOPLEFT", 16, -230)
	f.raceBtn:SetScript("OnClick", function()
		Dialog.raceIdx = (Dialog.raceIdx + 1) % (#Portraits.RACE_ORDER + 1)
		Dialog:UpdatePreview()
	end)

	f.classBtn = W.Button(f, L.FIELD_CLASS_ANY, 152, 24)
	f.classBtn:SetPoint("LEFT", f.raceBtn, "RIGHT", 6, 0)
	f.classBtn:SetScript("OnClick", function()
		Dialog.classIdx = (Dialog.classIdx + 1) % (#Portraits.CLASS_ORDER + 1)
		Dialog:UpdatePreview()
	end)

	f.sexBtn = W.Button(f, L.FIELD_SEX_M, 88, 24)
	f.sexBtn:SetPoint("LEFT", f.classBtn, "RIGHT", 6, 0)
	f.sexBtn:SetScript("OnClick", function()
		Dialog.sex = (Dialog.sex == 3) and 2 or 3
		Dialog:UpdatePreview()
	end)

	f.hint = W.Label(f, "GameFontHighlightSmall", L.BOUNTY_HINT)
	f.hint:SetPoint("TOPLEFT", 16, -264)
	f.hint:SetPoint("RIGHT", f, "RIGHT", -16, 0)
	f.hint:SetWordWrap(true)
	f.hint:SetTextColor(0.79, 0.78, 0.74)

	f.ok = W.Button(f, L.POST_BOUNTY, 196, 28, "danger")
	f.ok:SetPoint("BOTTOMLEFT", 16, 14)
	f.ok:SetScript("OnClick", function() Dialog:Submit() end)
	local cancel = W.Button(f, L.CANCEL, 196, 28)
	cancel:SetPoint("BOTTOMRIGHT", -16, 14)
	cancel:SetScript("OnClick", function() f:Hide() end)

	local order = { f.name, f.points, f.gold, f.silver, f.reward }
	for i, box in ipairs(order) do
		box:SetScript("OnEnterPressed", function() Dialog:Submit() end)
		box:SetScript("OnEscapePressed", function() f:Hide() end)
		box:SetScript("OnTabPressed", function() order[i % #order + 1]:SetFocus() end)
	end
end

function Dialog:SetScope(scope)
	self.scope = scope
	self.frame.player:SetSelected(scope == "p")
	self.frame.guild:SetSelected(scope == "g")
	self:UpdatePreview()
end

--- opts: scope ("p" or "g"), name, points, gold, silver, reward, info.
function Dialog:Open(opts)
	if not ns.session then
		ns:Print(L.MSG_NO_GUILD)
		return
	end
	if not self.frame then self:Build() end
	opts = opts or {}
	local f = self.frame
	self.scope = opts.scope or "p"
	local name = opts.name or ""
	-- Changing a bounty I already have up starts from what it says now.
	local existing = ns.Bounties:Mine(self.scope, name)
	if self.scope == "p" and name ~= "" then name = Names.Display(name) end
	local gold = opts.gold or (existing and existing.gold) or 0
	local silver = opts.silver or (existing and existing.silver) or 0

	-- Auto-populate appearance from passed info or existing dossier.
	local known = opts.info
	if not known and self.scope == "p" and name ~= "" and ns.Dossier then
		known = ns.Dossier:Resolve(nil, name, "p")
	end
	self.raceIdx = indexIn(Portraits.RACE_ORDER, known and known.race)
	self.classIdx = indexIn(Portraits.CLASS_ORDER, known and known.class)
	self.sex = (known and known.sex == 3) and 3 or 2
	self.level = known and known.level or nil
	self.guildName = known and known.guild or nil

	f.name:SetText(name)
	f.points:SetText(tostring(opts.points or (existing and existing.points) or 10))
	f.gold:SetText(gold > 0 and tostring(gold) or "")
	f.silver:SetText(silver > 0 and tostring(silver) or "")
	f.reward:SetText(opts.reward or (existing and existing.reward) or "")
	self:SetScope(self.scope)
	f:Show()
	if name == "" then f.name:SetFocus() else f.gold:SetFocus() end
end

function Dialog:Submit()
	local f = self.frame
	local name = f.name:GetText() or "" -- "First Surname" and stray spaces are sorted out by Names.Canon
	local rec = ns:PostBounty(self.scope, name, tonumber(f.points:GetText()) or 10, f.reward:GetText() or "",
		tonumber(f.gold:GetText()) or 0, tonumber(f.silver:GetText()) or 0)
	if rec then
		if self.scope == "p" and ns.Dossier then
			local raceID = Portraits.RACE_ORDER[self.raceIdx]
			local classID = Portraits.CLASS_ORDER[self.classIdx]
			if raceID or classID or self.level then
				ns.Dossier:Remember({
					key = rec.key,
					name = rec.name,
					race = raceID,
					class = classID,
					sex = self.sex,
					level = self.level,
					guild = self.guildName,
				})
			end
		end
		f:Hide()
	end
end
