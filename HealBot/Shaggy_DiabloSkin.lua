--[[
	ChromieAIO: a "Diablo" HealBot skin to go with the Diablo art bar - new code by Shaggy.
	Bar texture and font are DiabolicUI's (Lars Norberg, MIT). Made once from the Standard skin,
	then it is yours to change in HealBot > Skins like any other skin (delete it and it comes back on the next login).
]]
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
local BAR  = [[Interface\AddOns\HealBot\DiabolicUI\media\statusbars\DiabolicUI_StatusBar_512x64_Dark_Warcraft]]
local FONT = [[Interface\AddOns\HealBot\DiabolicUI\media\fonts\ExocetBlizzardMedium.ttf]]
if LSM then
	LSM:Register("statusbar", "Diablo", BAR)
	LSM:Register("font", "Diablo Exocet", FONT)
end

local NAME = "Diablo"
local LOOK = {
	btexture = "Diablo", headtexture = "Diablo",
	btextfont = "Diablo Exocet", headtextfont = "Diablo Exocet", btextheight = 10, headtextheight = 10,
	bwidth = 130, bheight = 24, bcspace = 4, brspace = 3,
	bar2size = 3,                                                                  -- mana bar under each name
	SetBarClassColour = 0, SetBarCustomColour = 1, barcolr = .69, barcolg = .07, barcolb = .11,   -- blood-red health
	backcolr = .06, backcolg = .03, backcolb = .03, backcola = .85,               -- near-black panel
	borcolr = .45, borcolg = .32, borcolb = .18, borcola = .9,                    -- bronze border
	ShowHeader = 1, headbarcolr = .22, headbarcolg = .04, headbarcolb = .04, headbarcola = .9,
	headtxtcolr = 1, headtxtcolg = .82, headtxtcolb = 0, headtxtcola = 1,
	btextenabledcolr = 1, btextenabledcolg = .87, btextenabledcolb = .65, btextenabledcola = 1,
	highcolr = 1, highcolg = .82, highcolb = 0,
	targetcolr = .9, targetcolg = .25, targetcolb = .1,
	btextoutline = 1,                                                              -- outlined text, easier to read
	DiabloPanel = 1, DiabloBars = 1,                                               -- DiabolicUI frame art (below)
	bcspace = 8, brspace = 6,                                                      -- room for the bar borders
}

local function AddSkin()
	local S = Healbot_Config_Skins
	if type(S) ~= "table" or type(S.Skins) ~= "table" then return end
	for _, n in ipairs(S.Skins) do
		if n == NAME then
			-- made by an earlier version: add the frame art and the room it needs, once
			S.DiabloPanel = S.DiabloPanel or {}
			S.DiabloBars = S.DiabloBars or {}
			if S.DiabloPanel[NAME] == nil then
				S.DiabloPanel[NAME], S.DiabloBars[NAME] = 1, 1
				if S.bcspace and (S.bcspace[NAME] or 0) < 8 then S.bcspace[NAME] = 8 end
				if S.brspace and (S.brspace[NAME] or 0) < 6 then S.brspace[NAME] = 6 end
			end
			return
		end
	end
	local from = (HEALBOT_SKINS_STD and S.btexture and S.btexture[HEALBOT_SKINS_STD]) and HEALBOT_SKINS_STD or S.Skins[1]
	if not from then return end
	for key, t in pairs(S) do
		if key ~= "Skins" and type(t) == "table" and t[from] ~= nil then
			local v = t[from]
			if type(v) == "table" then local c = {} for a, b in pairs(v) do c[a] = b end v = c end
			t[NAME] = v
		end
	end
	for key, v in pairs(LOOK) do
		if type(S[key]) == "table" then S[key][NAME] = v end
	end
	table.insert(S.Skins, NAME)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99HealBot|r: new skin \"Diablo\" - pick it in HealBot > Skins.")
end

------------------------------------------------------------------------
-- Diablo frame art: DiabolicUI's tooltip frame around the HealBot panel, and its small frame around each bar
------------------------------------------------------------------------
local ART = [[Interface\AddOns\HealBot\DiabolicUI\media\textures\]]
local PANEL_BACKDROP = {
	bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
	edgeFile = ART .. "DiabolicUI_Tooltip_Small",
	edgeSize = 32, tile = false, tileSize = 0,
	insets = { left = 7, right = 7, top = 7, bottom = 7 },
}
local BAR_BACKDROP = { edgeFile = ART .. "DiabolicUI_Tooltip_Small", edgeSize = 12, insets = { left = 0, right = 0, top = 0, bottom = 0 } }

local function DiabloSetting(key)
	local S = Healbot_Config_Skins
	local t = S and S[key]
	return t and t[S.Current_Skin] == 1
end

local function FrameButton(b, on)
	if not b then return end
	if on then
		if not b.shaggyDiablo then
			local f = CreateFrame("Frame", nil, b)
			f:SetBackdrop(BAR_BACKDROP)
			f:EnableMouse(false)
			b.shaggyDiablo = f
		end
		-- the border goes around the health bar AND the mana bar under it (HealBot's "Bar3", outside the button)
		local f = b.shaggyDiablo
		local S = Healbot_Config_Skins
		local mana = b.GetName and b:GetName() and _G[b:GetName() .. "Bar3"]
		local manaSize = S and S.bar2size and S.bar2size[S.Current_Skin] or 0
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", b, "TOPLEFT", -4, 4)
		if mana and manaSize > 0 then
			f:SetPoint("BOTTOMRIGHT", mana, "BOTTOMRIGHT", 4, -4)
		else
			f:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 4, -4)
		end
		b.shaggyDiablo:SetFrameLevel(b:GetFrameLevel() + 4)
		b.shaggyDiablo:SetBackdropBorderColor(1, 1, 1, 1)
		b.shaggyDiablo:Show()
	elseif b.shaggyDiablo then
		b.shaggyDiablo:Hide()
	end
end

function HealBot_Shaggy_ApplyDiablo()
	local S = Healbot_Config_Skins
	if not S or not HealBot_Action then return end
	local cs = S.Current_Skin
	-- panel: a frame just outside HealBot's own, so the ornate edge never covers the bars
	local panel = DiabloSetting("DiabloPanel")
	if panel and not HealBot_Action.shaggyPanel then
		local f = CreateFrame("Frame", nil, HealBot_Action)
		f:SetPoint("TOPLEFT", -8, 8)
		f:SetPoint("BOTTOMRIGHT", 8, -8)
		f:SetBackdrop(PANEL_BACKDROP)
		-- the frame art reaches past HealBot's own frame: clicks there act like clicks on the frame
		-- (drag to move, right-click for the party menu)
		f:EnableMouse(true)
		f:SetScript("OnMouseDown", function(_, button) if HealBot_Action_OnMouseDown then HealBot_Action_OnMouseDown(HealBot_Action, button) end end)
		f:SetScript("OnMouseUp", function(_, button) if HealBot_Action_OnMouseUp then HealBot_Action_OnMouseUp(HealBot_Action, button) end end)
		HealBot_Action.shaggyPanel = f
		-- the target bar can sit outside HealBot's frame ("Keep my bars in place"): stretch the frame art over it
		local tb = _G["HealBot_Action_HealUnit56"]
		if tb then
			tb:HookScript("OnShow", function() HealBot_Shaggy_PanelExtent() end)
			tb:HookScript("OnHide", function() HealBot_Shaggy_PanelExtent() end)
		end
	end
	HealBot_Shaggy_PanelExtent()
	if HealBot_Action.shaggyPanel then
		local f = HealBot_Action.shaggyPanel
		if panel then
			f:SetFrameLevel(math.max(0, HealBot_Action:GetFrameLevel() - 1))
			if S.backcolr and S.backcolr[cs] then f:SetBackdropColor(S.backcolr[cs], S.backcolg[cs], S.backcolb[cs], S.backcola[cs]) end
			f:SetBackdropBorderColor(1, 1, 1, 1)
			HealBot_Action:SetBackdropColor(0, 0, 0, 0)
			HealBot_Action:SetBackdropBorderColor(0, 0, 0, 0)
			f:Show()
		else
			f:Hide()
			if S.backcolr and S.backcolr[cs] then
				HealBot_Action:SetBackdropColor(S.backcolr[cs], S.backcolg[cs], S.backcolb[cs], S.backcola[cs])
				HealBot_Action:SetBackdropBorderColor(S.borcolr[cs], S.borcolg[cs], S.borcolb[cs], S.borcola[cs])
			end
		end
	end
	-- bars and headers
	local bars = DiabloSetting("DiabloBars")
	for i = 1, 56 do FrameButton(_G["HealBot_Action_HealUnit" .. i], bars) end
	for i = 1, 40 do
		local h = _G["HealBot_Action_Header" .. i]
		if not h then break end
		FrameButton(h, bars)
	end
	FrameButton(_G["HealBot_Action_hbFocusButton"], bars)
end

-- recompute next frame, once HealBot has finished sizing its frame
local extentFrame = CreateFrame("Frame")
extentFrame:Hide()
extentFrame:SetScript("OnUpdate", function(self)
	self:Hide()
	local f = HealBot_Action and HealBot_Action.shaggyPanel
	if not f then return end
	local left, right, top, bottom = 0, 0, 0, 0
	local tb = HealBot_Shaggy_OutsideTarget
	if tb and tb:IsShown() and tb:GetLeft() and HealBot_Action:GetLeft() then
		local s = tb:GetEffectiveScale() / HealBot_Action:GetEffectiveScale()
		left = math.max(0, HealBot_Action:GetLeft() - tb:GetLeft() * s)
		right = math.max(0, tb:GetRight() * s - HealBot_Action:GetRight())
		top = math.max(0, tb:GetTop() * s - HealBot_Action:GetTop())
		bottom = math.max(0, HealBot_Action:GetBottom() - tb:GetBottom() * s)
		-- the same margin HealBot leaves around its own bars, so the target bar isn't clipped by the edge
		local pad = 7
		if left > 0 then left = left + pad end
		if right > 0 then right = right + pad end
		if top > 0 then top = top + pad end
		if bottom > 0 then bottom = bottom + pad end
	end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", HealBot_Action, "TOPLEFT", -8 - left, 8 + top)
	f:SetPoint("BOTTOMRIGHT", HealBot_Action, "BOTTOMRIGHT", 8 + right, -8 - bottom)
end)
function HealBot_Shaggy_PanelExtent() extentFrame:Show() end

local function HookDiablo()
	if HealBot_Shaggy_DiabloHooked then return end
	HealBot_Shaggy_DiabloHooked = true
	local function apply() local ok, err = pcall(HealBot_Shaggy_ApplyDiablo) if not ok then geterrorhandler()(err) end end
	for _, fn in ipairs({ "HealBot_Panel_SetupBars", "HealBot_Action_ResetSkin", "HealBot_Action_OnShow" }) do
		if _G[fn] then hooksecurefunc(fn, apply) end
	end
	apply()
end

------------------------------------------------------------------------
-- ChromieAIO extras for every skin: text outline, and the target bar at the top instead of the bottom
------------------------------------------------------------------------
local OUTLINES = { [0] = "", [1] = "OUTLINE", [2] = "THICKOUTLINE" }
local OUTLINE_NAMES = { [0] = "None", [1] = "Outline", [2] = "Thick outline" }

local function SkinValue(key)
	local S = Healbot_Config_Skins
	local t = S and S[key]
	return t and t[S.Current_Skin] or 0
end

local function SetSkinValue(key, v)
	local S = Healbot_Config_Skins
	if not S then return end
	S[key] = S[key] or {}
	S[key][S.Current_Skin] = v
end

-- used by HealBot's bar and header text (HealBot_Action.lua / HealBot_Options.lua)
function HealBot_Shaggy_FontFlags()
	return OUTLINES[SkinValue("btextoutline")] or ""
end

local function Redraw()
	if HealBot_setOptions_Timer then HealBot_setOptions_Timer(150) HealBot_setOptions_Timer(160) end
end

local function AddControls()
	-- Skins > Bar text: outline slider next to Text Alignment
	if HealBot_Options_FontHeight and not HealBot_Options_ShaggyOutline then
		local sl = CreateFrame("Slider", "HealBot_Options_ShaggyOutline", HealBot_Options_FontHeight:GetParent(), "OptionsSliderTemplate")
		sl:SetHeight(16)
		if HealBot_Options_TextAlign then
			-- share the Text Alignment row: that slider gets half the width, the outline slider the other half
			HealBot_Options_TextAlign:SetWidth(150)
			sl:SetWidth(150)
			sl:SetPoint("TOPLEFT", HealBot_Options_TextAlign, "TOPRIGHT", 25, 0)
		else
			sl:SetWidth(194)
			sl:SetPoint("TOPLEFT", HealBot_Options_FontHeight, "BOTTOMLEFT", 0, -26)
		end
		sl:SetMinMaxValues(0, 2) sl:SetValueStep(1)
		_G[sl:GetName() .. "Low"]:SetText("") _G[sl:GetName() .. "High"]:SetText("")
		local function label() _G[sl:GetName() .. "Text"]:SetText("Text outline: " .. OUTLINE_NAMES[SkinValue("btextoutline")]) end
		sl:SetScript("OnShow", function(self) self.loading = true self:SetValue(SkinValue("btextoutline")) self.loading = nil label() end)
		sl:SetScript("OnValueChanged", function(self, v)
			if self.loading then return end
			SetSkinValue("btextoutline", floor(v + .5)) label() Redraw()
		end)
	end
	-- Skins > Bar text: Diablo art tick boxes, above Text Alignment
	if HealBot_Options_TextAlign and not HealBot_Options_ShaggyDiabloPanel then
		local function box(name, label, key, anchor, x, y)
			local cb = CreateFrame("CheckButton", name, HealBot_Options_TextAlign:GetParent(), "SendMailRadioButtonTemplate")
			cb:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", x, y)
			local t = cb:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
			t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
			t:SetText(label)
			cb:SetScript("OnShow", function(self) self:SetChecked(SkinValue(key) == 1) end)
			cb:SetScript("OnClick", function(self)
				SetSkinValue(key, self:GetChecked() and 1 or 0)
				pcall(HealBot_Shaggy_ApplyDiablo)
			end)
			return cb
		end
		local p = box("HealBot_Options_ShaggyDiabloPanel", "Diablo frame around the panel", "DiabloPanel", HealBot_Options_TextAlign, 0, 30)
		box("HealBot_Options_ShaggyDiabloBars", "Diablo border on each bar", "DiabloBars", p, 190, -16)
	end
	-- Skins > Healing: "Target bar first" under "Restrict Target Bar"
	if HealBot_Options_TargetMode and not HealBot_Options_ShaggyTargetFirst then
		local cb = CreateFrame("CheckButton", "HealBot_Options_ShaggyTargetFirst", HealBot_Options_TargetMode:GetParent(), "SendMailRadioButtonTemplate")
		cb:SetPoint("TOPLEFT", HealBot_Options_TargetMode, "BOTTOMLEFT", 0, -4)
		local t = cb:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		t:SetText("Target bar first (top of the list)")
		cb:SetScript("OnShow", function(self) self:SetChecked(SkinValue("TargetFirst") == 1) end)
		cb:SetScript("OnClick", function(self)
			SetSkinValue("TargetFirst", self:GetChecked() and 1 or 0)
			-- the same as HealBot's own target options: rebuild the bars shortly
			if (Delay_RecalcParty or 0) < 2 then Delay_RecalcParty = 2 end
		end)
	end
	-- same line, to the right: keep your own bars where they are when a target appears
	if HealBot_Options_ShaggyTargetFirst and not HealBot_Options_ShaggyTargetOutside then
		local cb = CreateFrame("CheckButton", "HealBot_Options_ShaggyTargetOutside", HealBot_Options_ShaggyTargetFirst:GetParent(), "SendMailRadioButtonTemplate")
		cb:SetPoint("LEFT", HealBot_Options_ShaggyTargetFirst, "RIGHT", 175, 0)
		local t = cb:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		t:SetText("Keep my bars in place")
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine("Keep my bars in place")
			GameTooltip:AddLine("The target bar sits just outside the frame - after your bars, or before them with \"Target bar first\" - so picking a target never moves your own bars.", 1, 1, 1, true)
			GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
		cb:SetScript("OnShow", function(self) self:SetChecked(SkinValue("TargetOutside") == 1) end)
		cb:SetScript("OnClick", function(self)
			SetSkinValue("TargetOutside", self:GetChecked() and 1 or 0)
			if (Delay_RecalcParty or 0) < 2 then Delay_RecalcParty = 2 end
		end)
	end
end

-- ChromieAIO: the layout options - "Stack downward" (Skins > Bars) and "Target above my bar" (Skins > Healing)
local function AddLayoutControls()
	local function radio(name, parent, text, tip, key)
		local cb = CreateFrame("CheckButton", name, parent, "SendMailRadioButtonTemplate")
		local t = cb:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		t:SetText(text)
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(text)
			GameTooltip:AddLine(tip, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
		cb:SetScript("OnShow", function(self) self:SetChecked(SkinValue(key) == 1) end)
		cb:SetScript("OnClick", function(self)
			SetSkinValue(key, self:GetChecked() and 1 or 0)
			if (Delay_RecalcParty or 0) < 2 then Delay_RecalcParty = 2 end
		end)
		return cb
	end
	if HealBot_Options_BarTextureS and not HealBot_Options_ShaggyGrowDown then
		local cb = radio("HealBot_Options_ShaggyGrowDown", HealBot_Options_BarTextureS:GetParent(), "Stack downward",
			"New players are added below the last bar, in one column, instead of side by side. Turn it off to use Number of Columns again.", "GrowDown")
		cb:SetPoint("BOTTOMLEFT", HealBot_Options_BarTextureS, "TOPLEFT", 28, 12)
	end
	if HealBot_Options_TargetMode and not HealBot_Options_ShaggyTargetAbove then
		local cb = radio("HealBot_Options_ShaggyTargetAbove", HealBot_Options_TargetMode:GetParent(), "Target above my bar",
			"The target bar sits right above your own bar, outside the frame, so your bars never move. Best with bars side by side.", "TargetAbove")
		cb:SetPoint("LEFT", HealBot_Options_TargetMode, "RIGHT", 215, 0)
	end
end

-- ChromieAIO: HealBot's "Hide party frames" (Skins > General) is switched on once for every skin, so the
-- Blizzard party frames don't sit next to HealBot's bars. Untick it there to get them back.
local function HidePartyOnce()
	local S = Healbot_Config_Skins
	if not S or not S.HidePartyFrames or S.ShaggyHidePartyDone then return end
	S.ShaggyHidePartyDone = 1
	for _, skin in ipairs(S.Skins or {}) do S.HidePartyFrames[skin] = 1 end
	if S.Current_Skin then S.HidePartyFrames[S.Current_Skin] = 1 end
	if HealBot_Options_DisablePartyFrame and not InCombatLockdown() then
		HealBot_Options_DisablePartyFrame()
		HealBot_trackPartyFrames = true
	end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	local ok, err = pcall(AddSkin)
	if not ok then geterrorhandler()(err) end
	ok, err = pcall(AddControls)
	if not ok then geterrorhandler()(err) end
	ok, err = pcall(AddLayoutControls)
	if not ok then geterrorhandler()(err) end
	ok, err = pcall(HidePartyOnce)
	if not ok then geterrorhandler()(err) end
	ok, err = pcall(HookDiablo)
	if not ok then geterrorhandler()(err) end
end)
