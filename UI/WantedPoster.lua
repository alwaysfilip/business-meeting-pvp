-- Wanted Poster cards for the Contracts Poster Board and the full-size
-- interactive 3D Wanted Poster inspect modal. Supports both "parchment"
-- (weathered Azeroth tavern bounty poster) and "noir" (Continental dossier).
local _, ns = ...

local W, Fmt, Names, Portraits = ns.W, ns.Fmt, ns.Names, ns.Portraits
local L = ns.L

local WantedPoster = { force2D = false }
ns.WantedPoster = WantedPoster

-- Theme palettes for cards and the full poster modal.
local THEMES = {
	parchment = {
		bg = { 0.87, 0.79, 0.63 },
		bgInner = { 0.82, 0.73, 0.56 },
		border = { 0.36, 0.25, 0.14 },
		borderHover = { 0.72, 0.48, 0.16 },
		borderSel = { 0.76, 0.18, 0.14 },
		header = { 0.24, 0.13, 0.06 },
		subHeader = { 0.44, 0.28, 0.15 },
		name = { 0.14, 0.08, 0.04 },
		meta = { 0.34, 0.23, 0.13 },
		terms = { 0.20, 0.13, 0.07 },
		muted = { 0.42, 0.31, 0.20 },
		plaqueBg = { 0.76, 0.66, 0.48 },
		plaqueBorder = { 0.46, 0.33, 0.18 },
		rule = { 0.45, 0.33, 0.19 },
		pts = { 0.44, 0.26, 0.05 },
		goldHex = "ff7a4906",
		silverHex = "ff4a4842",
	},
	noir = {
		bg = { 0.063, 0.071, 0.086 },
		bgInner = { 0.043, 0.049, 0.060 },
		border = { 0.227, 0.247, 0.282 },
		borderHover = { 0.62, 0.49, 0.23 },
		borderSel = { 0.898, 0.282, 0.302 },
		header = { 0.831, 0.663, 0.306 },
		subHeader = { 0.604, 0.627, 0.663 },
		name = { 0.96, 0.95, 0.92 },
		meta = { 0.773, 0.784, 0.808 },
		terms = { 0.88, 0.87, 0.84 },
		muted = { 0.604, 0.627, 0.663 },
		plaqueBg = { 0.09, 0.075, 0.04 },
		plaqueBorder = { 0.54, 0.435, 0.20 },
		rule = { 0.227, 0.247, 0.282 },
		pts = { 0.94, 0.78, 0.37 },
		goldHex = "fff3d57a",
		silverHex = "ffd0d4dc",
	},
}

local function currentStyle()
	return (ns.settings and ns.settings.posterStyle == "noir") and "noir" or "parchment"
end
WantedPoster.CurrentStyle = currentStyle

--- Decide the stamp text & color palette for a bounty view.
function WantedPoster.StampFor(view, now)
	local rec = view.rec
	local debt = view.debt or (ns.session and ns.session.store:Debt(rec, now or GetServerTime()))
	if debt then
		if debt.state == "paid" or debt.state == "settled" then
			return L.POSTER_STAMP_PAID, { 0.14, 0.36, 0.18 }, { 0.48, 0.85, 0.56 }, { 0.86, 1, 0.88 }
		elseif debt.late then
			return L.POSTER_STAMP_LATE, { 0.48, 0.07, 0.08 }, { 0.94, 0.28, 0.28 }, { 1, 0.88, 0.88 }
		elseif debt.state == "sent" then
			return L.POSTER_STAMP_SENT, { 0.42, 0.31, 0.07 }, { 0.92, 0.75, 0.30 }, { 1, 0.95, 0.80 }
		else
			return L.POSTER_STAMP_CLAIMED, { 0.48, 0.24, 0.06 }, { 0.98, 0.62, 0.24 }, { 1, 0.92, 0.80 }
		end
	end
	if (rec.gold or 0) > 0 or (rec.silver or 0) > 0 then
		return L.POSTER_STAMP_ACTIVE, { 0.46, 0.09, 0.09 }, { 0.86, 0.66, 0.28 }, { 1, 0.93, 0.78 }
	end
	return L.POSTER_STAMP_OPEN, { 0.16, 0.20, 0.26 }, { 0.64, 0.54, 0.30 }, { 0.95, 0.88, 0.70 }
end

local function rewardMarkup(rec, theme)
	local gold, silver = rec.gold or 0, rec.silver or 0
	local parts = {}
	if gold > 0 then
		parts[#parts + 1] = "|c" .. theme.goldHex .. tostring(gold) .. "|r " .. W.Inline("coin", 13)
	end
	if silver > 0 then
		parts[#parts + 1] = "|c" .. theme.silverHex .. tostring(silver) .. "s|r"
	end
	if #parts > 0 then
		return table.concat(parts, " ") .. "   ·   " .. L.POSTER_REWARD_PTS:format(rec.points)
	end
	return L.POSTER_REWARD_PTS:format(rec.points)
end

local function dossierForView(view)
	local rec = view.rec
	if rec.scope == "g" then
		return { scope = "g", key = rec.key, name = rec.name, guild = rec.name }
	end
	if ns.Dossier then
		local d = ns.Dossier:Resolve(rec.key, rec.name, "p")
		if view.demoDossier then
			for k, v in pairs(view.demoDossier) do
				if d[k] == nil then d[k] = v end
			end
		end
		return d
	end
	return view.demoDossier or { scope = "p", key = rec.key, name = rec.name }
end

--- Build a formatted Wanted chat callout string and post it to Guild / Party / Raid.
function WantedPoster.Announce(view)
	if not view or not view.rec then return nil end
	local rec = view.rec
	local dossier = dossierForView(view)
	local payoutParts = {}
	local money = Fmt.Money(rec.gold, rec.silver)
	if money ~= "" then payoutParts[#payoutParts + 1] = money end
	payoutParts[#payoutParts + 1] = tostring(rec.points) .. " pts"
	local payout = table.concat(payoutParts, " + ")
	local terms = (rec.reward and rec.reward ~= "") and (' — "' .. rec.reward .. '"') or ""
	local client = Names.Display(rec.author)
	local msg
	if rec.scope == "g" then
		msg = L.POSTER_CHAT_GUILD:format(rec.name, payout, terms, client)
	else
		local desc = Fmt.Describe(dossier)
		local extra = desc ~= "" and (" (" .. desc .. ")") or ""
		msg = L.POSTER_CHAT_PLAYER:format(Names.Display(dossier.name or rec.name), extra, payout, terms, client)
	end

	local channel
	if _G.IsInGuild and _G.IsInGuild() then
		channel = "GUILD"
	elseif _G.IsInRaid and _G.IsInRaid() then
		channel = "RAID"
	elseif _G.IsInGroup and _G.IsInGroup() then
		channel = "PARTY"
	end

	if channel and _G.SendChatMessage then
		local ok = pcall(_G.SendChatMessage, msg, channel)
		if ok then
			ns:Print(L.POSTER_ANNOUNCED:format(channel:sub(1, 1) .. channel:sub(2):lower()))
			return msg, channel
		end
	end
	ns:Print(msg)
	return msg, "LOCAL"
end

---------------------------------------------------------------------------
-- Compact Wanted Poster Card (for the Contracts Poster Board grid)
---------------------------------------------------------------------------

function WantedPoster.CreateCard(parent, width, height)
	local card = CreateFrame("Button", nil, parent, "BackdropTemplate")
	card:SetSize(width, height)
	card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	W.Skin(card, THEMES.parchment.bg, THEMES.parchment.border)
	W.Brackets(card, W.C.gold, 12)

	-- Brass pin/tack (shown in parchment mode)
	card.tackShadow = W.Glyph(card, "disc", 12, { 0.22, 0.14, 0.08 }, "OVERLAY")
	card.tackShadow:SetPoint("TOP", 1, -6)
	card.tack = W.Glyph(card, "disc", 9, { 0.78, 0.58, 0.20 }, "OVERLAY")
	card.tack:SetPoint("TOP", 0, -6)

	-- Inner frame lines (for classic poster feel)
	card.ruleTop = card:CreateTexture(nil, "ARTWORK")
	card.ruleTop:SetTexture(W.FLAT)
	card.ruleTop:SetHeight(1)
	card.ruleTop:SetPoint("TOPLEFT", 12, -46)
	card.ruleTop:SetPoint("TOPRIGHT", -12, -46)

	card.header = W.CapsFont(W.Label(card, "GameFontNormalLarge"), 16)
	card.header:SetPoint("TOP", 0, -16)
	card.header:SetJustifyH("CENTER")

	card.subHeader = W.CapsFont(W.Label(card, "GameFontDisableSmall"), 9)
	card.subHeader:SetPoint("TOP", 0, -34)
	card.subHeader:SetJustifyH("CENTER")

	-- 2D Race + Class portrait thumbnail
	local portW, portH = width - 26, 118
	card.portrait = Portraits.Create2D(card, portW, portH)
	card.portrait:SetPoint("TOP", 0, -52)

	-- Status stamp overlaid on the portrait top-right
	local stamp = CreateFrame("Frame", nil, card.portrait, "BackdropTemplate")
	stamp:SetHeight(16)
	stamp:SetPoint("TOPRIGHT", -5, -5)
	stamp:SetFrameLevel((card.portrait:GetFrameLevel() or 1) + 4)
	stamp.text = W.CapsFont(stamp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), 9)
	stamp.text:SetPoint("CENTER", 0, 0)
	card.stamp = stamp

	-- Target name & race/class/guild subtitle
	card.name = W.CapsFont(W.Label(card, "GameFontHighlight"), 14)
	card.name:SetPoint("TOPLEFT", 10, -176)
	card.name:SetPoint("TOPRIGHT", -10, -176)
	card.name:SetJustifyH("CENTER")
	card.name:SetWordWrap(false)

	card.meta = W.Label(card, "GameFontHighlightSmall")
	card.meta:SetPoint("TOPLEFT", 10, -194)
	card.meta:SetPoint("TOPRIGHT", -10, -194)
	card.meta:SetJustifyH("CENTER")
	card.meta:SetWordWrap(false)

	-- Reward plaque
	local plaque = CreateFrame("Frame", nil, card, "BackdropTemplate")
	plaque:SetSize(width - 24, 30)
	plaque:SetPoint("TOP", 0, -214)
	plaque.text = W.CapsFont(W.Label(plaque, "GameFontHighlightSmall"), 12)
	plaque.text:SetPoint("CENTER", 0, 0)
	plaque.text:SetJustifyH("CENTER")
	card.plaque = plaque

	-- Terms quote
	card.terms = W.Label(card, "GameFontHighlightSmall")
	card.terms:SetPoint("TOPLEFT", 12, -250)
	card.terms:SetPoint("TOPRIGHT", -12, -250)
	card.terms:SetHeight(30)
	card.terms:SetJustifyH("CENTER")
	card.terms:SetJustifyV("TOP")
	card.terms:SetWordWrap(true)
	if card.terms.SetMaxLines then card.terms:SetMaxLines(2) end

	card.ruleBot = card:CreateTexture(nil, "ARTWORK")
	card.ruleBot:SetTexture(W.FLAT)
	card.ruleBot:SetHeight(1)
	card.ruleBot:SetPoint("BOTTOMLEFT", 12, 42)
	card.ruleBot:SetPoint("BOTTOMRIGHT", -12, 42)

	-- Footer: client & live status/last seen
	card.footer1 = W.Label(card, "GameFontDisableSmall")
	card.footer1:SetPoint("BOTTOMLEFT", 10, 24)
	card.footer1:SetPoint("BOTTOMRIGHT", -10, 24)
	card.footer1:SetJustifyH("CENTER")
	card.footer1:SetWordWrap(false)

	card.footer2 = W.Label(card, "GameFontDisableSmall")
	card.footer2:SetPoint("BOTTOMLEFT", 10, 9)
	card.footer2:SetPoint("BOTTOMRIGHT", -10, 9)
	card.footer2:SetJustifyH("CENTER")
	card.footer2:SetWordWrap(false)

	function card:Paint(selected)
		self.selected = selected and true or false
		local style = currentStyle()
		local t = THEMES[style]
		local border = self.selected and t.borderSel or (self.hover and t.borderHover or t.border)
		self:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 0.98)
		self:SetBackdropBorderColor(border[1], border[2], border[3], 1)
		local isNoir = style == "noir"
		for _, bar in ipairs(self.brackets or {}) do
			bar:SetShown(isNoir)
			if isNoir then
				local bc = self.selected and t.borderSel or W.C.gold
				bar:SetVertexColor(bc[1], bc[2], bc[3], 1)
			end
		end
		self.tack:SetShown(not isNoir)
		self.tackShadow:SetShown(not isNoir)
	end

	function card:Set(view, selected)
		self.item = view
		local rec = view.rec
		local style = currentStyle()
		local t = THEMES[style]
		local dossier = dossierForView(view)
		self.dossier = dossier

		local isGuild = rec.scope == "g"
		self.header:SetText(W.Caps(isGuild and L.POSTER_GUILD_WANTED or L.POSTER_WANTED))
		self.header:SetTextColor(t.header[1], t.header[2], t.header[3])
		self.subHeader:SetText(W.Caps(isGuild and L.POSTER_GUILD_SUB or L.POSTER_DEAD_OR_DEAD))
		self.subHeader:SetTextColor(t.subHeader[1], t.subHeader[2], t.subHeader[3])
		self.ruleTop:SetVertexColor(t.rule[1], t.rule[2], t.rule[3], 0.75)
		self.ruleBot:SetVertexColor(t.rule[1], t.rule[2], t.rule[3], 0.75)

		self.portrait:Set(dossier, style)

		local stampText, sBg, sBorder, sTxt = WantedPoster.StampFor(view)
		W.Skin(self.stamp, sBg, sBorder, 0.95)
		self.stamp.text:SetText(W.Caps(stampText))
		self.stamp.text:SetTextColor(sTxt[1], sTxt[2], sTxt[3])
		self.stamp:SetWidth(math.max(58, #stampText * 6 + 16))
		self.stamp:Show()

		local dispName = isGuild and ("<" .. rec.name .. ">") or Names.Display(dossier.name or rec.name)
		self.name:SetText(W.NameCaps(dispName))
		if style == "noir" then
			local cr, cg, cb = Portraits.ClassRGB(not isGuild and dossier.class or nil)
			if cr then
				self.name:SetTextColor(cr, cg, cb)
			elseif isGuild then
				self.name:SetTextColor(1, 0.70, 0.28)
			else
				self.name:SetTextColor(t.name[1], t.name[2], t.name[3])
			end
		else
			self.name:SetTextColor(t.name[1], t.name[2], t.name[3])
		end

		local meta = ""
		if isGuild then
			meta = L.TIP_GUILD_TITLE
		else
			local desc = Fmt.Describe(dossier)
			if desc ~= "" then meta = desc end
			if dossier.guild then meta = (meta ~= "" and (meta .. " · ") or "") .. "<" .. dossier.guild .. ">" end
			if meta == "" then meta = L.POSTER_UNIDENTIFIED end
		end
		self.meta:SetText(meta)
		self.meta:SetTextColor(t.meta[1], t.meta[2], t.meta[3])

		W.Skin(self.plaque, t.plaqueBg, t.plaqueBorder, 1)
		self.plaque.text:SetText(rewardMarkup(rec, t))
		self.plaque.text:SetTextColor(t.pts[1], t.pts[2], t.pts[3])

		if rec.reward and rec.reward ~= "" then
			self.terms:SetText("“" .. rec.reward .. "”")
			self.terms:SetTextColor(t.terms[1], t.terms[2], t.terms[3])
		else
			self.terms:SetText("—")
			self.terms:SetTextColor(t.muted[1], t.muted[2], t.muted[3])
		end

		self.footer1:SetText(L.POSTER_BY_ORDER:format(Names.Display(rec.author), Fmt.Ago(rec.at)))
		self.footer1:SetTextColor(t.muted[1], t.muted[2], t.muted[3])

		local subLine
		if view.debt then
			subLine = L.DEBT_WON_BY:format(Names.Display(view.debt.winner))
		elseif (view.total or 0) > 0 then
			subLine = L.POSTER_CLAIMS:format(view.total)
		elseif dossier.seen then
			local z = Fmt.Zone(dossier.seen.map)
			subLine = L.DOSSIER_SEEN .. ": " .. (z or Fmt.Ago(dossier.seen.at))
		elseif (dossier.kills or 0) + (dossier.deaths or 0) > 0 then
			subLine = L.TILE_GUILD .. ": " .. tostring(dossier.kills) .. "–" .. tostring(dossier.deaths)
		else
			subLine = L.NO_CLAIMS
		end
		self.footer2:SetText(subLine)
		self.footer2:SetTextColor(t.meta[1], t.meta[2], t.meta[3])

		self:Paint(selected)
	end

	return card
end

---------------------------------------------------------------------------
-- Full-Size Inspectable 3D Wanted Poster Modal
---------------------------------------------------------------------------

function WantedPoster:Build()
	local f = W.Panel(UIParent, "BusinessMeetingWantedPoster")
	self.frame = f
	f:SetSize(372, 502)
	f:SetPoint("CENTER", 0, 20)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	W.Movable(f)
	f:Hide()
	tinsert(UISpecialFrames, "BusinessMeetingWantedPoster")

	f.tackShadow = W.Glyph(f, "disc", 15, { 0.22, 0.14, 0.08 }, "OVERLAY")
	f.tackShadow:SetPoint("TOP", 1, -8)
	f.tack = W.Glyph(f, "disc", 11, { 0.80, 0.60, 0.22 }, "OVERLAY")
	f.tack:SetPoint("TOP", 0, -8)

	local close = W.Button(f, "X", 24, 22)
	close:SetPoint("TOPRIGHT", -10, -10)
	close:SetScript("OnClick", function() f:Hide() end)

	f.header = W.CapsFont(W.Label(f, "GameFontNormalLarge"), 22)
	f.header:SetPoint("TOP", 0, -22)
	f.header:SetJustifyH("CENTER")

	f.subHeader = W.CapsFont(W.Label(f, "GameFontDisableSmall"), 10)
	f.subHeader:SetPoint("TOP", 0, -47)
	f.subHeader:SetJustifyH("CENTER")

	f.ruleTop = f:CreateTexture(nil, "ARTWORK")
	f.ruleTop:SetTexture(W.FLAT)
	f.ruleTop:SetHeight(1)
	f.ruleTop:SetPoint("TOPLEFT", 18, -62)
	f.ruleTop:SetPoint("TOPRIGHT", -18, -62)

	-- Interactive 3D Character Preview (with 2D fallback)
	f.preview = Portraits.Create3D(f, 336, 198)
	f.preview:SetPoint("TOP", 0, -70)

	-- Prominent stamp over top-right of preview
	local stamp = CreateFrame("Frame", nil, f.preview.overlay, "BackdropTemplate")
	stamp:SetHeight(22)
	stamp:SetPoint("TOPRIGHT", -8, -8)
	stamp.text = W.CapsFont(stamp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), 11)
	stamp.text:SetPoint("CENTER", 0, 0)
	f.stamp = stamp

	f.name = W.CapsFont(W.Label(f, "GameFontNormalLarge"), 20)
	f.name:SetPoint("TOPLEFT", 18, -276)
	f.name:SetPoint("TOPRIGHT", -18, -276)
	f.name:SetJustifyH("CENTER")
	f.name:SetWordWrap(false)

	f.meta = W.Label(f, "GameFontHighlightSmall")
	f.meta:SetPoint("TOPLEFT", 18, -300)
	f.meta:SetPoint("TOPRIGHT", -18, -300)
	f.meta:SetJustifyH("CENTER")
	f.meta:SetWordWrap(false)

	local plaque = CreateFrame("Frame", nil, f, "BackdropTemplate")
	plaque:SetSize(336, 38)
	plaque:SetPoint("TOP", 0, -320)
	plaque.text = W.CapsFont(W.Label(plaque, "GameFontHighlight"), 15)
	plaque.text:SetPoint("CENTER", 0, 0)
	plaque.text:SetJustifyH("CENTER")
	f.plaque = plaque

	f.terms = W.Label(f, "GameFontHighlight")
	f.terms:SetPoint("TOPLEFT", 20, -366)
	f.terms:SetPoint("TOPRIGHT", -20, -366)
	f.terms:SetHeight(32)
	f.terms:SetJustifyH("CENTER")
	f.terms:SetJustifyV("TOP")
	f.terms:SetWordWrap(true)
	if f.terms.SetMaxLines then f.terms:SetMaxLines(2) end

	f.ruleBot = f:CreateTexture(nil, "ARTWORK")
	f.ruleBot:SetTexture(W.FLAT)
	f.ruleBot:SetHeight(1)
	f.ruleBot:SetPoint("TOPLEFT", 18, -402)
	f.ruleBot:SetPoint("TOPRIGHT", -18, -402)

	f.client = W.Label(f, "GameFontDisableSmall")
	f.client:SetPoint("TOPLEFT", 18, -410)
	f.client:SetPoint("TOPRIGHT", -18, -410)
	f.client:SetJustifyH("CENTER")

	f.intel = W.Label(f, "GameFontHighlightSmall")
	f.intel:SetPoint("TOPLEFT", 18, -428)
	f.intel:SetPoint("TOPRIGHT", -18, -428)
	f.intel:SetHeight(24)
	f.intel:SetJustifyH("CENTER")
	f.intel:SetWordWrap(true)

	-- Bottom buttons
	f.announce = W.Button(f, L.POSTER_ANNOUNCE, 108, 26, "danger")
	f.announce:SetPoint("BOTTOMLEFT", 18, 14)
	f.announce.tip = L.POSTER_ANNOUNCE_TIP
	f.announce:SetScript("OnClick", function()
		if WantedPoster.view then WantedPoster.Announce(WantedPoster.view) end
	end)

	f.modeBtn = W.Button(f, L.POSTER_MODE_3D, 54, 26)
	f.modeBtn:SetPoint("LEFT", f.announce, "RIGHT", 6, 0)
	f.modeBtn:SetScript("OnClick", function()
		WantedPoster.force2D = not WantedPoster.force2D
		WantedPoster:Render()
	end)

	f.styleBtn = W.Button(f, L.POSTER_STYLE_NOIR, 88, 26)
	f.styleBtn:SetPoint("LEFT", f.modeBtn, "RIGHT", 6, 0)
	f.styleBtn:SetScript("OnClick", function()
		ns.settings.posterStyle = (currentStyle() == "parchment") and "noir" or "parchment"
		WantedPoster:Render()
		if ns.MainFrame and ns.MainFrame.frame and ns.MainFrame.frame:IsShown() then
			ns.MainFrame:Render()
		end
	end)

	local done = W.Button(f, L.CLOSE, 74, 26)
	done:SetPoint("BOTTOMRIGHT", -18, 14)
	done:SetScript("OnClick", function() f:Hide() end)
end

function WantedPoster:Render()
	local f, view = self.frame, self.view
	if not (f and view and view.rec) then return end
	local rec = view.rec
	local style = currentStyle()
	local t = THEMES[style]
	local isNoir = style == "noir"
	local isGuild = rec.scope == "g"
	local dossier = dossierForView(view)

	W.Skin(f, t.bg, t.border, 0.99)
	for _, bar in ipairs(f.brackets or {}) do
		bar:SetShown(isNoir)
		if isNoir then bar:SetVertexColor(W.C.gold[1], W.C.gold[2], W.C.gold[3], 1) end
	end
	f.tack:SetShown(not isNoir)
	f.tackShadow:SetShown(not isNoir)

	f.header:SetText(W.Caps(isGuild and L.POSTER_GUILD_WANTED or L.POSTER_WANTED))
	f.header:SetTextColor(t.header[1], t.header[2], t.header[3])
	f.subHeader:SetText(W.Caps(isGuild and L.POSTER_GUILD_SUB or L.POSTER_DEAD_OR_DEAD))
	f.subHeader:SetTextColor(t.subHeader[1], t.subHeader[2], t.subHeader[3])
	f.ruleTop:SetVertexColor(t.rule[1], t.rule[2], t.rule[3], 0.8)
	f.ruleBot:SetVertexColor(t.rule[1], t.rule[2], t.rule[3], 0.8)

	f.preview:Set(dossier, style, self.force2D)

	local stampText, sBg, sBorder, sTxt = WantedPoster.StampFor(view)
	W.Skin(f.stamp, sBg, sBorder, 0.96)
	f.stamp.text:SetText(W.Caps(stampText))
	f.stamp.text:SetTextColor(sTxt[1], sTxt[2], sTxt[3])
	f.stamp:SetWidth(math.max(78, #stampText * 7 + 20))

	local dispName = isGuild and ("<" .. rec.name .. ">") or Names.Display(dossier.name or rec.name)
	f.name:SetText(W.NameCaps(dispName))
	if isNoir then
		local cr, cg, cb = Portraits.ClassRGB(not isGuild and dossier.class or nil)
		if cr then
			f.name:SetTextColor(cr, cg, cb)
		elseif isGuild then
			f.name:SetTextColor(1, 0.70, 0.28)
		else
			f.name:SetTextColor(t.name[1], t.name[2], t.name[3])
		end
	else
		f.name:SetTextColor(t.name[1], t.name[2], t.name[3])
	end

	local meta = ""
	if isGuild then
		meta = L.TIP_GUILD_TITLE
	else
		local desc = Fmt.Describe(dossier)
		if desc ~= "" then meta = desc end
		if dossier.guild then meta = (meta ~= "" and (meta .. " · ") or "") .. "<" .. dossier.guild .. ">" end
		if meta == "" then meta = L.POSTER_UNIDENTIFIED end
	end
	f.meta:SetText(meta)
	f.meta:SetTextColor(t.meta[1], t.meta[2], t.meta[3])

	W.Skin(f.plaque, t.plaqueBg, t.plaqueBorder, 1)
	f.plaque.text:SetText(rewardMarkup(rec, t))
	f.plaque.text:SetTextColor(t.pts[1], t.pts[2], t.pts[3])

	if rec.reward and rec.reward ~= "" then
		f.terms:SetText("“" .. rec.reward .. "”")
		f.terms:SetTextColor(t.terms[1], t.terms[2], t.terms[3])
	else
		f.terms:SetText("—")
		f.terms:SetTextColor(t.muted[1], t.muted[2], t.muted[3])
	end

	f.client:SetText(L.POSTER_BY_ORDER:format(Names.Display(rec.author), Fmt.Ago(rec.at)))
	f.client:SetTextColor(t.muted[1], t.muted[2], t.muted[3])

	local intelParts = {}
	if view.debt then
		intelParts[#intelParts + 1] = L.DEBT_WON_BY:format(Names.Display(view.debt.winner))
	elseif (view.total or 0) > 0 then
		intelParts[#intelParts + 1] = L.POSTER_CLAIMS:format(view.total)
	end
	if dossier.seen then
		local z = Fmt.Zone(dossier.seen.map)
		intelParts[#intelParts + 1] = L.DOSSIER_SEEN .. ": " .. Fmt.Ago(dossier.seen.at) .. (z and (" · " .. z) or "")
	end
	if (dossier.kills or 0) + (dossier.deaths or 0) > 0 then
		intelParts[#intelParts + 1] = L.TILE_GUILD .. " " .. tostring(dossier.kills) .. "–" .. tostring(dossier.deaths)
	end
	f.intel:SetText(#intelParts > 0 and table.concat(intelParts, "   ·   ") or L.NO_CLAIMS)
	f.intel:SetTextColor(t.meta[1], t.meta[2], t.meta[3])

	f.modeBtn:SetLabel(self.force2D and L.POSTER_MODE_2D or L.POSTER_MODE_3D)
	f.modeBtn:SetEnabled(not isGuild and (dossier.race ~= nil or dossier.unit ~= nil))
	f.styleBtn:SetLabel(isNoir and L.POSTER_STYLE_PARCHMENT or L.POSTER_STYLE_NOIR)
end

function WantedPoster:Open(view)
	if not view or not view.rec then return end
	if not self.frame then self:Build() end
	self.view = view
	self:Render()
	self.frame:Show()
end

--- Preview a sample Wanted Poster (/bm test poster).
function WantedPoster:OpenSample()
	local now = GetServerTime()
	self:Open({
		key = "sample",
		rec = {
			id = "sample",
			k = "b",
			scope = "p",
			key = "grimtusk-bloodaxe",
			name = "Grimtusk-Bloodaxe",
			author = Names.Me() or "Olaf-Stormborn",
			points = 25,
			gold = 50,
			silver = 0,
			reward = "Ganking lowbies in STV",
			at = now - 3600,
		},
		claims = {},
		total = 0,
		demoDossier = {
			scope = "p",
			name = "Grimtusk-Bloodaxe",
			class = 4,
			race = 2,
			sex = 2,
			level = 60,
			guild = "Hostile Takeover",
			kills = 4,
			deaths = 7,
		},
	})
end
