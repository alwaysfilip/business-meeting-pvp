-- Race + Class character portrait & 3D preview engine.
-- Powers Wanted Poster mugshots (2D), the full-size interactive 3D Wanted
-- Poster (DressUpModel with iconic class armor), the Hit List Target Dossier,
-- the Revenge prompt and the 1v1 Duel Versus card.
local _, ns = ...

local W, Fmt = ns.W, ns.Fmt
local L = ns.L

local Portraits = {}
ns.Portraits = Portraits

local CLASSIC_RACES_TEX = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Races"

-- Playable races with atlas slugs and Classic sprite-sheet coordinates
-- (row 0..1 = male, row 2..3 = female; 4 columns of 0.25).
Portraits.RACES = {
	[1]  = { id = 1,  name = "Human",     slug = "human",     faction = "Alliance", col = 0, mRow = 0, fRow = 2 },
	[2]  = { id = 2,  name = "Orc",       slug = "orc",       faction = "Horde",    col = 3, mRow = 1, fRow = 3 },
	[3]  = { id = 3,  name = "Dwarf",     slug = "dwarf",     faction = "Alliance", col = 1, mRow = 0, fRow = 2 },
	[4]  = { id = 4,  name = "Night Elf", slug = "nightelf",  faction = "Alliance", col = 3, mRow = 0, fRow = 2 },
	[5]  = { id = 5,  name = "Undead",    slug = "undead",    altSlug = "scourge", faction = "Horde", col = 1, mRow = 1, fRow = 3 },
	[6]  = { id = 6,  name = "Tauren",    slug = "tauren",    faction = "Horde",    col = 0, mRow = 1, fRow = 3 },
	[7]  = { id = 7,  name = "Gnome",     slug = "gnome",     faction = "Alliance", col = 2, mRow = 0, fRow = 2 },
	[8]  = { id = 8,  name = "Troll",     slug = "troll",     faction = "Horde",    col = 2, mRow = 1, fRow = 3 },
	[9]  = { id = 9,  name = "Goblin",    slug = "goblin",    faction = "Horde" },
	[10] = { id = 10, name = "Blood Elf", slug = "bloodelf",  faction = "Horde" },
	[11] = { id = 11, name = "Draenei",   slug = "draenei",   faction = "Alliance" },
}

-- Ordered picker lists for BountyDialog (Classic/Forever core races & classes).
Portraits.RACE_ORDER = { 1, 2, 3, 4, 5, 6, 7, 8 }
Portraits.CLASS_ORDER = { 1, 2, 3, 4, 5, 7, 8, 9, 11 }

-- Iconic Classic/Forever silhouette items for 3D DressUpModel previews (TryOn is
-- always wrapped in pcall so any item unavailable in a build is safely skipped).
Portraits.CLASS_OUTFITS = {
	[1]  = { file = "WARRIOR", name = "Warrior", rgb = { 0.78, 0.61, 0.43 }, items = { 16733, 16730, 16731, 12784 } },
	[2]  = { file = "PALADIN", name = "Paladin", rgb = { 0.96, 0.55, 0.73 }, items = { 16953, 16958, 16955, 19364 } },
	[3]  = { file = "HUNTER",  name = "Hunter",  rgb = { 0.67, 0.83, 0.45 }, items = { 16937, 16942, 16939, 18713 } },
	[4]  = { file = "ROGUE",   name = "Rogue",   rgb = { 1.00, 0.96, 0.41 }, items = { 16908, 16905, 16832, 18816 } },
	[5]  = { file = "PRIEST",  name = "Priest",  rgb = { 1.00, 1.00, 1.00 }, items = { 16924, 16923, 16921, 18608 } },
	[7]  = { file = "SHAMAN",  name = "Shaman",  rgb = { 0.00, 0.44, 0.87 }, items = { 16945, 16950, 16947, 17182 } },
	[8]  = { file = "MAGE",    name = "Mage",    rgb = { 0.25, 0.78, 0.92 }, items = { 16917, 16916, 16914, 18842 } },
	[9]  = { file = "WARLOCK", name = "Warlock", rgb = { 0.53, 0.53, 0.93 }, items = { 16932, 16931, 16929, 18842 } },
	[11] = { file = "DRUID",   name = "Druid",   rgb = { 1.00, 0.49, 0.04 }, items = { 16902, 16897, 16900, 19356 } },
}

local function atlasExists(name)
	local api = _G.C_Texture and _G.C_Texture.GetAtlasInfo
	if not api or not name then return false end
	local ok, info = pcall(api, name)
	return ok and info ~= nil
end

--- Resolve race metadata, falling back to C_CreatureInfo for any Forever races
--- not in the static table.
function Portraits.RaceMeta(raceID)
	if not raceID then return nil end
	local known = Portraits.RACES[raceID]
	if known then return known end
	local api = _G.C_CreatureInfo and _G.C_CreatureInfo.GetRaceInfo
	if api then
		local ok, info = pcall(api, raceID)
		if ok and type(info) == "table" then
			local slug = type(info.clientFileString) == "string" and info.clientFileString:lower():gsub("%s+", "") or nil
			return { id = raceID, name = info.raceName or ("Race " .. tostring(raceID)), slug = slug }
		end
	end
	return nil
end

function Portraits.ClassMeta(classID)
	return classID and Portraits.CLASS_OUTFITS[classID] or nil
end

function Portraits.ClassRGB(classID)
	local r, g, b = Fmt.ClassRGB(classID)
	if r then return r, g, b end
	local meta = Portraits.ClassMeta(classID)
	if meta then return meta.rgb[1], meta.rgb[2], meta.rgb[3] end
	return nil
end

--- Apply the best available 2D race portrait onto `tex`.
--- Returns "atlas", "classic", or nil when race is unknown or unavailable.
function Portraits.ApplyRaceTexture(tex, raceID, sex)
	local meta = Portraits.RaceMeta(raceID)
	if not meta then return nil end
	local genderSlug = (sex == 3) and "female" or "male"
	local slugs = { meta.slug, meta.altSlug }
	for i = 1, #slugs do
		local s = slugs[i]
		if s and s ~= "" then
			for _, prefix in ipairs({ "raceicon128-", "raceicon-" }) do
				local atlas = prefix .. s .. "-" .. genderSlug
				if atlasExists(atlas) then
					local ok = pcall(tex.SetAtlas, tex, atlas, false)
					if ok then
						tex:SetTexCoord(0, 1, 0, 1)
						return "atlas"
					end
				end
			end
		end
	end
	if meta.col ~= nil then
		local row = (sex == 3) and meta.fRow or meta.mRow
		local l = meta.col * 0.25 + 0.015
		local r = (meta.col + 1) * 0.25 - 0.015
		local t = row * 0.25 + 0.015
		local b = (row + 1) * 0.25 - 0.015
		tex:SetTexture(CLASSIC_RACES_TEX)
		tex:SetTexCoord(l, r, t, b)
		return "classic"
	end
	return nil
end

local function setDesaturated(tex, flag)
	if tex and tex.SetDesaturated then pcall(tex.SetDesaturated, tex, flag and true or false) end
end

--- Apply corner badges (class crest + level seal + faction pill) onto a frame
--- that holds .classRing, .classIcon, .levelBadge, .levelText, .factionPill.
local function createCornerBadges(parent, small)
	local badgeSz = small and 20 or 26
	local classFrame = CreateFrame("Frame", nil, parent)
	classFrame:SetSize(badgeSz, badgeSz)
	classFrame:SetPoint("BOTTOMLEFT", 4, 4)
	classFrame.back = W.Glyph(classFrame, "disc", badgeSz - 2, W.C.well, "BACKGROUND")
	classFrame.back:SetPoint("CENTER")
	classFrame.icon = classFrame:CreateTexture(nil, "ARTWORK")
	classFrame.icon:SetSize(badgeSz - 5, badgeSz - 5)
	classFrame.icon:SetPoint("CENTER")
	classFrame.ring = W.Glyph(classFrame, "ring", badgeSz, nil, "OVERLAY")
	classFrame.ring:SetPoint("CENTER")
	parent.classFrame = classFrame

	local lvlSz = small and 20 or 24
	local lvlFrame = CreateFrame("Frame", nil, parent)
	lvlFrame:SetSize(lvlSz, lvlSz)
	lvlFrame:SetPoint("BOTTOMRIGHT", -4, 4)
	lvlFrame.back = W.Glyph(lvlFrame, "badge", lvlSz, nil, "ARTWORK")
	lvlFrame.back:SetPoint("CENTER")
	lvlFrame.text = W.CapsFont(lvlFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), small and 9 or 10)
	lvlFrame.text:SetPoint("CENTER", 0, 0)
	parent.lvlFrame = lvlFrame

	local faction = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	faction:SetSize(small and 44 or 54, small and 13 or 15)
	faction:SetPoint("TOPLEFT", 5, -5)
	faction.text = W.CapsFont(faction:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"), small and 8 or 9)
	faction.text:SetPoint("CENTER")
	faction:Hide()
	parent.factionPill = faction
end

local function updateCornerBadges(parent, dossier)
	local isGuild = dossier and dossier.scope == "g"
	local classID = not isGuild and dossier and dossier.class or nil
	if classID and W.SetClassIcon(parent.classFrame.icon, classID) then
		parent.classFrame.icon:SetVertexColor(1, 1, 1, 1)
		parent.classFrame:Show()
	else
		parent.classFrame:Hide()
	end

	local level = not isGuild and dossier and dossier.level or nil
	if level then
		parent.lvlFrame.text:SetText(tostring(level))
		parent.lvlFrame:Show()
	else
		parent.lvlFrame:Hide()
	end

	local raceMeta = not isGuild and dossier and Portraits.RaceMeta(dossier.race) or nil
	local fac = (dossier and dossier.faction) or (raceMeta and raceMeta.faction)
	if fac == "Horde" or fac == "Alliance" then
		if fac == "Horde" then
			W.Skin(parent.factionPill, { 0.42, 0.08, 0.09 }, { 0.78, 0.26, 0.26 }, 0.9)
			parent.factionPill.text:SetText("HORDE")
			parent.factionPill.text:SetTextColor(1, 0.86, 0.84)
		else
			W.Skin(parent.factionPill, { 0.08, 0.20, 0.42 }, { 0.30, 0.56, 0.88 }, 0.9)
			parent.factionPill.text:SetText("ALLIANCE")
			parent.factionPill.text:SetTextColor(0.84, 0.92, 1)
		end
		parent.factionPill:Show()
	else
		parent.factionPill:Hide()
	end
end

--- 2D layered race + class character portrait frame.
--- :Set(dossier, style) renders either the race portrait over a class gradient,
--- a class emblem silhouette, a guild war crest, or "NO PHOTO ON FILE".
function Portraits.Create2D(parent, width, height, opts)
	opts = opts or {}
	local small = opts.small or (math.min(width, height) < 76)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	f:SetSize(width, height)
	W.Skin(f, W.C.well, W.C.steel)

	f.grad = f:CreateTexture(nil, "BACKGROUND")
	f.grad:SetPoint("TOPLEFT", 1, -1)
	f.grad:SetPoint("BOTTOMRIGHT", -1, 1)

	f.vignetteBottom = f:CreateTexture(nil, "BORDER")
	f.vignetteBottom:SetTexture(W.FLAT)
	f.vignetteBottom:SetPoint("BOTTOMLEFT", 1, 1)
	f.vignetteBottom:SetPoint("BOTTOMRIGHT", -1, 1)
	f.vignetteBottom:SetHeight(math.max(18, math.floor(height * 0.28)))
	f.vignetteBottom:SetVertexColor(0, 0, 0, 0.45)

	local artSize = math.min(width - 14, height - 14)
	f.art = f:CreateTexture(nil, "ARTWORK")
	f.art:SetSize(artSize, artSize)
	f.art:SetPoint("CENTER", 0, small and 0 or 4)

	f.ring = W.Glyph(f, "ring", artSize + 6, nil, "OVERLAY")
	f.ring:SetPoint("CENTER", f.art, "CENTER")
	f.ring:Hide()

	f.noPhoto = W.CapsFont(W.Label(f, "GameFontHighlightSmall"), small and 9 or 11)
	f.noPhoto:SetPoint("BOTTOM", f, "BOTTOM", 0, small and 4 or 16)
	f.noPhoto:SetJustifyH("CENTER")
	f.noPhoto:Hide()

	f.noPhotoSub = W.Label(f, "GameFontDisableSmall")
	f.noPhotoSub:SetPoint("BOTTOM", f, "BOTTOM", 0, 4)
	f.noPhotoSub:SetJustifyH("CENTER")
	f.noPhotoSub:Hide()

	if not opts.noBadges then createCornerBadges(f, small) end

	function f:Set(dossier, style)
		dossier = dossier or {}
		local parchment = style == "parchment"
		local isGuild = dossier.scope == "g"
		local cr, cg, cb = Portraits.ClassRGB(not isGuild and dossier.class or nil)

		if parchment then
			self:SetBackdropBorderColor(0.38, 0.28, 0.16, 1)
			if cr then
				W.Gradient(self.grad, cr * 0.36 + 0.34, cg * 0.36 + 0.28, cb * 0.36 + 0.18)
			elseif isGuild then
				W.Gradient(self.grad, 0.44, 0.26, 0.16)
			else
				W.Gradient(self.grad, 0.48, 0.40, 0.29)
			end
			self.vignetteBottom:SetVertexColor(0.18, 0.12, 0.06, 0.42)
		else
			self:SetBackdropBorderColor(W.C.steel[1], W.C.steel[2], W.C.steel[3], 1)
			if cr then
				W.Gradient(self.grad, cr * 0.32, cg * 0.32, cb * 0.32)
			elseif isGuild then
				W.Gradient(self.grad, 0.28, 0.16, 0.07)
			else
				W.Gradient(self.grad, 0.08, 0.09, 0.11)
			end
			self.vignetteBottom:SetVertexColor(0, 0, 0, 0.50)
		end

		self.noPhoto:Hide()
		self.noPhotoSub:Hide()
		self.ring:Hide()
		setDesaturated(self.art, false)

		if isGuild then
			local sz = math.floor(artSize * 0.56)
			self.art:ClearAllPoints()
			self.art:SetTexture(W.MEDIA .. "guild")
			self.art:SetTexCoord(0, 1, 0, 1)
			self.art:SetSize(sz, sz)
			self.art:SetPoint("CENTER", 0, small and 0 or 8)
			if parchment then
				self.art:SetVertexColor(0.34, 0.18, 0.08, 0.92)
			else
				self.art:SetVertexColor(1, 0.72, 0.30, 1)
			end
			if not small then
				self.noPhoto:SetText(W.Caps(L.POSTER_GUILD_WANTED))
				self.noPhoto:SetTextColor(parchment and 0.28 or 0.94, parchment and 0.16 or 0.78, parchment and 0.08 or 0.37)
				self.noPhoto:Show()
			end
			self.shows = "guild"
		else
			local mode = Portraits.ApplyRaceTexture(self.art, dossier.race, dossier.sex)
			if mode then
				local sz = math.min(width - 18, height - 16)
				self.art:ClearAllPoints()
				self.art:SetSize(sz, sz)
				self.art:SetPoint("CENTER", 0, 0)
				if parchment then
					setDesaturated(self.art, true)
					self.art:SetVertexColor(0.95, 0.85, 0.68, 1)
				else
					self.art:SetVertexColor(1, 1, 1, 1)
				end
				if mode == "classic" then
					self.ring:SetSize(sz + 6, sz + 6)
					self.ring:SetVertexColor(parchment and 0.42 or 0.83, parchment and 0.30 or 0.66, parchment and 0.17 or 0.31, 0.9)
					self.ring:Show()
				end
				self.shows = "race"
			elseif dossier.class and W.SetClassIcon(self.art, dossier.class) then
				local sz = math.floor(artSize * 0.72)
				self.art:ClearAllPoints()
				self.art:SetSize(sz, sz)
				self.art:SetPoint("CENTER", 0, 0)
				if parchment then
					setDesaturated(self.art, true)
					self.art:SetVertexColor(0.92, 0.82, 0.66, 1)
				else
					self.art:SetVertexColor(1, 1, 1, 1)
				end
				self.ring:SetSize(sz + 8, sz + 8)
				self.ring:Show()
				self.shows = "class"
			else
				local sz = math.floor(artSize * 0.48)
				self.art:ClearAllPoints()
				self.art:SetTexture(W.MEDIA .. "skull")
				self.art:SetTexCoord(0, 1, 0, 1)
				self.art:SetSize(sz, sz)
				self.art:SetPoint("CENTER", 0, small and 0 or 10)
				if parchment then
					self.art:SetVertexColor(0.32, 0.24, 0.16, 0.65)
				else
					self.art:SetVertexColor(W.C.muted[1], W.C.muted[2], W.C.muted[3], 0.65)
				end
				if not small then
					self.noPhoto:SetText(W.Caps(L.POSTER_NO_PHOTO))
					self.noPhoto:SetTextColor(parchment and 0.28 or 0.78, parchment and 0.20 or 0.78, parchment and 0.13 or 0.80)
					self.noPhoto:Show()
					self.noPhotoSub:SetText(L.POSTER_NO_PHOTO_SUB)
					self.noPhotoSub:SetTextColor(parchment and 0.38 or 0.56, parchment and 0.29 or 0.58, parchment and 0.20 or 0.62)
					self.noPhotoSub:Show()
				end
				self.shows = "unknown"
			end
		end

		if self.classFrame then updateCornerBadges(self, dossier) end
	end

	return f
end

--- Interactive 3D DressUpModel character preview with automatic 2D portrait
--- fallback (and drag-to-rotate support).
function Portraits.Create3D(parent, width, height)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	f:SetSize(width, height)
	W.Skin(f, W.C.well, W.C.steel)

	-- Always build the 2D portrait underneath as backdrop & guaranteed fallback.
	f.fallback = Portraits.Create2D(f, width, height, { noBadges = true })
	f.fallback:SetAllPoints()

	local okModel, model = pcall(CreateFrame, "DressUpModel", nil, f)
	if okModel and model then
		f.model = model
		model:SetPoint("TOPLEFT", 2, -2)
		model:SetPoint("BOTTOMRIGHT", -2, 2)
		model:EnableMouse(true)
		model.facing = 0.22
		model:SetScript("OnModelLoaded", function(self)
			if self.SetPortraitZoom then pcall(self.SetPortraitZoom, self, 0.45) end
			if self.SetCamDistanceScale then pcall(self.SetCamDistanceScale, self, 1.05) end
			if self.SetPosition then pcall(self.SetPosition, self, 0, 0, -0.05) end
			if self.SetFacing then pcall(self.SetFacing, self, self.facing or 0.22) end
			if self.pendingOutfit and not self.dressed then
				self.dressed = true
				local items = self.pendingOutfit
				self.pendingOutfit = nil
				if self.Undress then pcall(self.Undress, self) end
				if self.TryOn then
					for i = 1, #items do pcall(self.TryOn, self, items[i]) end
				end
			end
		end)
		model:SetScript("OnMouseDown", function(self, btn)
			if btn == "LeftButton" and _G.GetCursorPosition then
				self.dragging = true
				self.dragX = select(1, _G.GetCursorPosition())
			end
		end)
		model:SetScript("OnMouseUp", function(self) self.dragging = false end)
		model:SetScript("OnHide", function(self) self.dragging = false end)
		model:SetScript("OnUpdate", function(self)
			if not self.dragging or not _G.GetCursorPosition then return end
			local cx = select(1, _G.GetCursorPosition())
			if cx and self.dragX then
				local dx = cx - self.dragX
				self.dragX = cx
				self.facing = (self.facing or 0.22) + dx * 0.015
				if self.SetFacing then pcall(self.SetFacing, self, self.facing) end
			end
		end)
		model:Hide()
	end

	-- Keep badges on a high overlay frame so they always sit above the 3D model.
	local overlay = CreateFrame("Frame", nil, f)
	overlay:SetAllPoints()
	overlay:SetFrameLevel((f:GetFrameLevel() or 1) + 5)
	createCornerBadges(overlay, false)
	f.overlay = overlay

	f.dragHint = W.CapsFont(W.Label(overlay, "GameFontDisableSmall", L.POSTER_DRAG_HINT), 9)
	f.dragHint:SetPoint("BOTTOM", overlay, "BOTTOM", 0, 5)
	f.dragHint:SetJustifyH("CENTER")
	f.dragHint:Hide()

	function f:Set(dossier, style, force2D)
		dossier = dossier or {}
		self.dossier = dossier
		self.style = style
		self.fallback:Set(dossier, style)
		updateCornerBadges(self.overlay, dossier)

		local m = self.model
		local isGuild = dossier.scope == "g"
		local can3D = m ~= nil and not force2D and not isGuild and (dossier.unit ~= nil or dossier.race ~= nil)
		local used3D = false

		if can3D then
			m:Show()
			m.pendingOutfit, m.dressed = nil, false
			if m.ClearModel then pcall(m.ClearModel, m) end
			local applied = false
			if dossier.unit and _G.UnitExists and m.SetUnit then
				local okE, exists = pcall(_G.UnitExists, dossier.unit)
				if okE and exists and not ns.Util.IsSecret(exists) then
					applied = pcall(m.SetUnit, m, dossier.unit)
				end
			end
			if not applied and dossier.race and m.SetCustomRace then
				local genderIdx = (dossier.sex == 3) and 1 or 0
				local outfit = Portraits.ClassMeta(dossier.class)
				m.pendingOutfit = outfit and outfit.items or nil
				applied = pcall(m.SetCustomRace, m, dossier.race, genderIdx)
				if applied then
					if m.Undress then pcall(m.Undress, m) end
					if outfit and outfit.items and m.TryOn then
						for i = 1, #outfit.items do
							pcall(m.TryOn, m, outfit.items[i])
						end
					end
				end
			end
			if applied then
				m.facing = 0.22
				if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 0.45) end
				if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1.05) end
				if m.SetPosition then pcall(m.SetPosition, m, 0, 0, -0.05) end
				if m.SetFacing then pcall(m.SetFacing, m, m.facing) end
				used3D = true
			else
				m:Hide()
			end
		elseif m then
			m:Hide()
		end

		-- When 3D is active, dim/hide the 2D art layer so only the themed backdrop
		-- shows behind the 3D character bust.
		self.fallback.art:SetShown(not used3D)
		self.fallback.ring:SetShown(not used3D and self.fallback.ring:IsShown())
		self.dragHint:SetShown(used3D)
		self.activeMode = used3D and "3d" or "2d"
	end

	return f
end
