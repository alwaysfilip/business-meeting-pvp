-- The revenge prompt: shown after the same enemy player has killed you
-- several times within a short while, outside instances and battlegrounds.
-- Shows the killer's race + class mugshot and offers both Hit List and an
-- instant Contract button. Never takes keyboard focus.
local _, ns = ...

local W, Fmt, Names, Portraits = ns.W, ns.Fmt, ns.Names, ns.Portraits
local L = ns.L

local Revenge = {}
ns.Revenge = Revenge

local SOUND = 8960 -- SOUNDKIT.READY_CHECK

function Revenge:Build()
	local f = W.Panel(UIParent, "BusinessMeetingRevengeFrame")
	self.frame = f
	f:SetSize(454, 240)
	f:SetPoint("TOP", UIParent, "TOP", 0, -240)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	W.Movable(f)
	f:Hide()
	tinsert(UISpecialFrames, "BusinessMeetingRevengeFrame")

	-- Unfinished business is the one red window
	W.TintBrackets(f, 0.898, 0.282, 0.302)

	-- Killer's Race + Class mugshot portrait
	f.portrait = Portraits.Create2D(f, 68, 76, { small = true })
	f.portrait:SetPoint("TOPLEFT", 16, -16)

	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(18, 18)
	f.icon:SetPoint("TOPLEFT", f.portrait, "TOPRIGHT", 12, -2)
	f.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")

	f.title = W.Heading(f, L.REVENGE_TITLE, 16, { 1, 0.54, 0.50 })
	f.title:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)

	f.text = W.Label(f, "GameFontHighlight")
	f.text:SetPoint("TOPLEFT", f.portrait, "TOPRIGHT", 12, -28)
	f.text:SetPoint("RIGHT", f, "RIGHT", -16, 0)
	f.text:SetJustifyH("LEFT")
	f.text:SetWordWrap(true)

	f.detail = W.Label(f, "GameFontDisableSmall")
	f.detail:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -6)
	f.detail:SetPoint("RIGHT", f, "RIGHT", -16, 0)
	f.detail:SetJustifyH("LEFT")
	f.detail:SetWordWrap(true)

	local reasonLabel = W.Caption(f, L.FIELD_REASON)
	reasonLabel:SetPoint("BOTTOMLEFT", 16, 86)
	f.reason = W.EditBox(f, 422, 26)
	f.reason:SetPoint("BOTTOMLEFT", 16, 56)
	f.reason:SetMaxBytes(ns.Codec.MAX_REASON + 1)
	f.reason:SetScript("OnEnterPressed", function() Revenge:Accept() end)

	f.ok = W.Button(f, L.REVENGE_ADD, 164, 28, "danger")
	f.ok:SetPoint("BOTTOMLEFT", 16, 14)
	f.ok:SetScript("OnClick", function() Revenge:Accept() end)

	f.bounty = W.Button(f, L.REVENGE_BOUNTY, 140, 28)
	f.bounty:SetPoint("LEFT", f.ok, "RIGHT", 6, 0)
	f.bounty:SetSelected(true)
	f.bounty:SetScript("OnClick", function() Revenge:OpenBounty() end)

	local no = W.Button(f, L.REVENGE_NO, 106, 28)
	no:SetPoint("BOTTOMRIGHT", -16, 14)
	no:SetScript("OnClick", function() f:Hide() end)
end

--- key: list key the fight is filed under; info: the killer as Detect saw
--- them; deaths: how many times within the window.
function Revenge:Show(key, info, deaths)
	if not ns.session then return end
	if not self.frame then self:Build() end
	local f = self.frame
	self.key, self.info, self.deaths = key, info, deaths

	local dossier = ns.Dossier and ns.Dossier:Resolve(key, info.name, "p") or {}
	f.portrait:Set({
		scope = "p",
		name = info.name,
		class = info.class or dossier.class,
		race = info.race or dossier.race,
		sex = info.sex or dossier.sex,
		level = info.level or dossier.level,
		faction = info.faction or dossier.faction,
	}, "noir")

	local display = Names.Display(info.name)
	local hex = Fmt.ClassHex(info.class)
	local name = hex and Fmt.Color(hex, display) or display
	local minutes = ns.settings.revengeWindow or 30
	f.text:SetText(L.REVENGE_TEXT:format(name, deaths, minutes))

	local parts = {}
	local what = Fmt.Describe(info)
	if what ~= "" then parts[#parts + 1] = what end
	if info.guild then parts[#parts + 1] = "<" .. info.guild .. ">" end
	local subject = ns.session.store:Player(key)
	if subject then
		parts[#parts + 1] = L.REVENGE_LISTED:format(#subject.reports)
	end
	f.detail:SetText(table.concat(parts, " · "))

	f.reason:SetText(L.REVENGE_REASON:format(deaths, minutes))
	f:Show()
	if ns.settings.sound and _G.PlaySound then pcall(_G.PlaySound, SOUND, "Master") end
end

function Revenge:Accept()
	local f, info = self.frame, self.info
	if not info then return end
	local done = ns:AddPlayer(info.name, f.reason:GetText() or "", info)
	if done then
		f.reason:ClearFocus()
		f:Hide()
		if ns.Progress then ns.Progress:Bump("revengeAdds") end
	end
end

function Revenge:OpenBounty()
	local f, info = self.frame, self.info
	if not info then return end
	local reason = f and f.reason and f.reason:GetText() or ""
	if f then
		f.reason:ClearFocus()
		f:Hide()
	end
	if ns.BountyDialog then
		ns.BountyDialog:Open({
			scope = "p",
			name = info.name,
			reward = reason,
			info = info,
		})
	end
end
