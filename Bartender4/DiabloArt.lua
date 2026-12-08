--[[
	Diablo Art Bar for Bartender4 (ChromieAIO / !Shaggy_Core)
	New code by Shaggy, modelled on Bartender4's Blizzard Art Bar (CMTitan / Nevcairiel).

	Artwork from DiabolicUI by Lars Norberg (Goldpaw), MIT License:
	action bar frames for 1, 2 or 3 bars (with or without an XP groove), the vehicle frame,
	the demon and angel statues, the skull crest and the XP bar backdrops.

	Bartender4 > Diablo Art Bar: pick the layout, the statues, the skull and the XP groove,
	then "Fit action bars" to drop Bar 1 (and 2, 3) into the frame at the right size.
]]

local MEDIA = [[Interface\AddOns\Bartender4\media\DiabloArt\]]

-- fetch upvalues
local Bar = Bartender4.Bar.prototype

-- Each layout: button size, rows, the button area (w x h) the frame is drawn around,
-- and the art files. Measured from the textures: the inner box sits ~21px above the texture bottom.
local LAYOUTS = {
	ONE     = { size = 50, rows = 1, buttons = 12, tex = "DiabolicUI_ActionBarArt1Bar",   xp = "DiabolicUI_ActionBarArt1BarXP",  xpback = "DiabolicUI_XPBackdrop1Bar",  groove = 80.5 },
	TWO     = { size = 44, rows = 2, buttons = 12, tex = "DiabolicUI_ActionBarArt2Bars",  xp = "DiabolicUI_ActionBarArt2BarsXP", xpback = "DiabolicUI_XPBackdrop2Bars", groove = 122.5 },
	THREE   = { size = 36, rows = 3, buttons = 12, tex = "DiabolicUI_ActionBarArt3Bars",  xp = "DiabolicUI_ActionBarArt3BarsXP", xpback = "DiabolicUI_XPBackdrop3Bars", groove = 145.5 },
	VEHICLE = { size = 64, rows = 1, buttons = 6,  tex = "DiabolicUI_ActionBarArtVehicle" },  -- no longer offered; old settings switch to ONE
	-- long frames: the 1- and 2-bar art with its ends kept and its middle stretched, 24 buttons per row
	WIDE1   = { size = 40, rows = 1, buttons = 24, base = "ONE", wide = true },
	WIDE2   = { size = 36, rows = 2, buttons = 24, base = "TWO", wide = true },
}
for _, k in ipairs({ "WIDE1", "WIDE2" }) do
	local L, B = LAYOUTS[k], LAYOUTS[LAYOUTS[k].base]
	L.tex, L.xp, L.xpback, L.groove, L.baseSize = B.tex, B.xp, B.xpback, B.groove, B.size
end
local PAD = 4          -- space between buttons, as in DiabolicUI
local TEX_DROP = 21    -- how far the frame texture reaches below the button area
local TEX_EDGE = 9     -- transparent rows at the bottom of the frame textures (snap puts the art's edge on the screen edge)
local GROOVE_H = 8     -- height of the XP groove window in the frame textures
local STATUSBAR = [[Interface\AddOns\Bartender4\DiabolicUI\media\statusbars\DiabolicUI_StatusBar_512x64_Dark_Warcraft]]

local function AreaSize(L)
	return L.size * L.buttons + PAD * (L.buttons - 1), L.size * L.rows + PAD * (L.rows - 1)
end

-- the button area of the art a long frame is built from, at the art's own size
local function BaseArea(L)
	local B = LAYOUTS[L.base]
	return AreaSize(B)
end

local defaults = { profile = Bartender4:Merge({
	enabled = false,
	layout = "ONE",
	xp = false,
	leftArt = "DEMON",
	rightArt = "ANGEL",
	artSize = 192,
	skull = false,
	snap = true,
	gameMenu = false,
	gameMenuScale = 1,
}, Bartender4.Bar.defaults) }

-- register module
local DiabloArtMod = Bartender4:NewModule("DiabloArt")

-- create prototype information
local DiabloArt = setmetatable({}, {__index = Bar})

function DiabloArtMod:OnInitialize()
	defaults.profile.visibility.possess = false
	self.db = Bartender4.db:RegisterNamespace("DiabloArt", defaults)
	self:SetEnabledState(self.db.profile.enabled)
	if self.db.profile.gameMenu then self:SkinGameMenu() end
end

function DiabloArtMod:OnEnable()
	if not self.bar then
		local bar = setmetatable(Bartender4.Bar:Create("DiabloArt", self.db.profile, "Diablo Art"), {__index = DiabloArt})
		self.bar = bar
		-- holder: the button area. Kept behind the action bars and never takes the mouse.
		local holder = CreateFrame("Frame", "BT4DiabloArtHolder", bar)
		holder:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
		holder:SetFrameStrata("BACKGROUND")
		holder:SetFrameLevel(1)
		holder:EnableMouse(false)
		bar.holder = holder

		-- layers, bottom to top: XP backdrop (holder), XP bar, frame art (so the bar shows through the groove)
		local xpbar = CreateFrame("StatusBar", nil, holder)
		local rest = CreateFrame("StatusBar", nil, holder)
		local artf = CreateFrame("Frame", nil, holder)
		for _, f in ipairs({ rest, xpbar, artf }) do f:EnableMouse(false) end
		for _, f in ipairs({ rest, xpbar }) do f:SetStatusBarTexture(STATUSBAR) f:SetMinMaxValues(0, 1) f:SetValue(0) end
		rest:SetStatusBarColor(.25, .4, 1, .45)
		xpbar:SetStatusBarColor(.58, .2, .85)
		bar.xpbar, bar.rest, bar.artf = xpbar, rest, artf
		function holder:SetBaseLevel(n)
			self:SetFrameLevel(n) rest:SetFrameLevel(n + 1) xpbar:SetFrameLevel(n + 2) artf:SetFrameLevel(n + 3)
			if bar.hover then bar.hover:SetFrameLevel(n + 4) end
		end
		holder:SetBaseLevel(1)
		artf:SetAllPoints(holder)
		local ev = CreateFrame("Frame", nil, holder)
		for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "PLAYER_ENTERING_WORLD", "UPDATE_FACTION" }) do ev:RegisterEvent(e) end
		ev:SetScript("OnEvent", function() DiabloArtMod:UpdateXP() end)
		-- hover over the groove for the numbers
		local hover = CreateFrame("Frame", nil, artf)
		hover:SetAllPoints(xpbar)
		hover:EnableMouse(true)
		hover:SetScript("OnEnter", function(f) DiabloArtMod:XPTooltip(f) end)
		hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
		bar.hover = hover
		hover:SetFrameLevel(artf:GetFrameLevel() + 1)

		bar.center = artf:CreateTexture(nil, "BACKGROUND")
		bar.center:SetWidth(1024) bar.center:SetHeight(256)
		bar.center:SetPoint("BOTTOM", holder, "BOTTOM", 0, -TEX_DROP)

		-- three pieces for the long frames: left end, stretched middle, right end
		bar.capL = artf:CreateTexture(nil, "BACKGROUND")
		bar.mid  = artf:CreateTexture(nil, "BACKGROUND")
		bar.capR = artf:CreateTexture(nil, "BACKGROUND")

		bar.xpback2 = holder:CreateTexture(nil, "BACKGROUND")  -- right copy of the XP backdrop on the long frames
		bar.xpback = holder:CreateTexture(nil, "BACKGROUND")
		bar.xpback:SetWidth(1024) bar.xpback:SetHeight(32)

		bar.left = artf:CreateTexture(nil, "ARTWORK")
		bar.right = artf:CreateTexture(nil, "ARTWORK")

		bar.skull = artf:CreateTexture(nil, "OVERLAY")
		bar.skull:SetTexture(MEDIA .. "DiabolicUI_Artwork_Skull")
		bar.skull:SetWidth(512) bar.skull:SetHeight(128)
	end
	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()
end

function DiabloArtMod:ApplyConfig()
	self.bar:ApplyConfig()
end

-- statues: the demon faces right (made for the left side), the angel faces left (made for the right side)
local function SetStatue(tex, which, side)
	if which == "NONE" then tex:Hide() return end
	tex:SetTexture(MEDIA .. (which == "ANGEL" and "DiabolicUI_Artwork_Angel" or "DiabolicUI_Artwork_Demon"))
	local natural = (which == "DEMON") and "LEFT" or "RIGHT"
	if natural == side then tex:SetTexCoord(0, 1, 0, 1) else tex:SetTexCoord(1, 0, 0, 1) end -- mirror if moved to the other side
	tex:Show()
end

function DiabloArt:ApplyConfig()
	local config = DiabloArtMod.db.profile
	Bar.ApplyConfig(self, config)

	if config.layout == "VEHICLE" then config.layout = "ONE" end   -- the vehicle frame is no longer offered
	local L = LAYOUTS[config.layout] or LAYOUTS.ONE
	local w, h = AreaSize(L)

	local k = L.wide and ((L.size + PAD) / (L.baseSize + PAD)) or 1
	-- keep the bottom centre where it was when the layout changes size
	if not config.snap and self.areaW and (self.areaW ~= w or self.areaH ~= h) and self:GetLeft() then
		local left, top = self:GetLeft(), self:GetTop()
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + (self.areaW - w) / 2, top - self.areaH + h)
		self:SavePosition()
	end
	self.areaW, self.areaH = w, h

	self:SetSize(w, h)
	self.holder:SetWidth(w)
	self.holder:SetHeight(h)

	if config.snap then
		self:Snap()
	elseif not config.position.x then
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOM", -w / 2, h + 2)
	end

	local xp = config.xp and L.xp
	local file = MEDIA .. (xp and L.xp or L.tex)
	local drop = TEX_DROP * k
	if L.wide then
		self.center:Hide()
		local bw = BaseArea(L)                                   -- button area inside the original art (px)
		local margin = (1024 - bw) / 2                           -- art outside the button area, each side
		local h = 256 * k
		for _, t in ipairs({ self.capL, self.mid, self.capR }) do
			t:SetTexture(file) t:SetHeight(h) t:ClearAllPoints() t:Show()
		end
		-- two copies of the bar, joined where its button rows meet: the left copy keeps the left end
		-- and all 12 slots, the right copy all 12 slots and the right end
		local piece = (margin + bw) / 1024
		self.capL:SetTexCoord(0, piece, 0, 1)
		-- each copy reaches exactly to the middle of the bar (plus 1px of overlap): scaling the art's 12 slots
		-- by k came out a pixel or two short of 12 real buttons, which left a thin gap in the middle
		local half = margin * k + w / 2 + 1
		self.capL:SetWidth(half)
		self.capL:SetPoint("BOTTOMLEFT", self.holder, "BOTTOMLEFT", -margin * k, -drop)
		self.capR:SetTexCoord(margin / 1024, 1, 0, 1)
		self.capR:SetWidth(half)
		self.capR:SetPoint("BOTTOMRIGHT", self.holder, "BOTTOMRIGHT", margin * k, -drop)
		self.mid:Hide()
	else
		for _, t in ipairs({ self.capL, self.mid, self.capR }) do t:Hide() end
		self.center:SetTexture(file)
		self.center:Show()
	end
	if xp then
		local y = (L.groove - TEX_DROP) * k
		self.xpback:SetTexture(MEDIA .. L.xpback)
		self.xpback:ClearAllPoints()
		self.xpback:SetHeight(32 * k)
		if L.wide then
			-- the XP groove is copied the same way as the frame: left part + right part, joined in the middle
			local bw = BaseArea(L)
			local margin = (1024 - bw) / 2
			local piece = (margin + bw) / 1024
			self.xpback:SetTexCoord(0, piece, 0, 1)
			self.xpback:SetWidth(margin * k + w / 2 + 1)
			self.xpback:SetPoint("LEFT", self.holder, "BOTTOMLEFT", -margin * k, y)
			self.xpback2:SetTexture(MEDIA .. L.xpback)
			self.xpback2:SetTexCoord(margin / 1024, 1, 0, 1)
			self.xpback2:SetHeight(32 * k)
			self.xpback2:SetWidth(margin * k + w / 2 + 1)
			self.xpback2:ClearAllPoints()
			self.xpback2:SetPoint("RIGHT", self.holder, "BOTTOMRIGHT", margin * k, y)
			self.xpback2:Show()
		else
			self.xpback:SetTexCoord(0, 1, 0, 1)
			self.xpback:SetWidth(1024)
			self.xpback:SetPoint("CENTER", self.holder, "BOTTOM", 0, y)
			self.xpback2:Hide()
		end
		self.xpback:Show()
		-- our own XP bar, exactly the size of the groove window
		for _, b in ipairs({ self.rest, self.xpbar }) do
			b:ClearAllPoints()
			b:SetPoint("LEFT", self.holder, "BOTTOMLEFT", 0, y)
			b:SetWidth(w) b:SetHeight(GROOVE_H * k)
		end
		self.hover:Show()
		DiabloArtMod:UpdateXP()
		-- the Bartender XP bar is not needed with the groove
		local XPM = Bartender4:GetModule("XPBar", true)
		if XPM and XPM:IsEnabled() then XPM.db.profile.enabled = false; XPM:Disable() end
	else
		self.xpback:Hide()
		self.xpback2:Hide()
		self.rest:Hide() self.xpbar:Hide() self.hover:Hide()
	end

	local s = config.artSize or 192
	local offset = s / 2 + 78
	for _, t in ipairs({ self.left, self.right }) do
		t:SetWidth(s) t:SetHeight(s)
		t:ClearAllPoints()
	end
	if L.wide then offset = offset - (1 - k) * 190 end         -- the ends of a long frame are drawn smaller
	self.left:SetPoint("BOTTOM", self.holder, "BOTTOM", -(w / 2 + offset), -drop)
	self.right:SetPoint("BOTTOM", self.holder, "BOTTOM", (w / 2 + offset + 4), -drop)
	SetStatue(self.left, config.leftArt, "LEFT")
	SetStatue(self.right, config.rightArt, "RIGHT")

	if config.skull then
		self.skull:ClearAllPoints()
		self.skull:SetPoint("BOTTOM", self.holder, "TOP", 0, (10 + (xp and 11 or 0)) * k)
		self.skull:Show()
	else
		self.skull:Hide()
	end
end

-- pin the frame to the bottom centre of the screen, its lower edge on the screen edge
function DiabloArt:Snap()
	local L = LAYOUTS[DiabloArtMod.db.profile.layout] or LAYOUTS.ONE
	local k = L.wide and ((L.size + PAD) / (L.baseSize + PAD)) or 1
	local w, h = AreaSize(L)
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", UIParent, "BOTTOM", -w / 2, h + (TEX_DROP - TEX_EDGE) * k)
end

-- a drag puts it where it was dropped; with snap on it goes back to the bottom
function DiabloArt:SavePosition()
	if DiabloArtMod.db.profile.snap then self:Snap() end
	Bar.SavePosition(self)
end

function DiabloArtMod:UpdateXP()
	local bar = self.bar
	if not bar or not bar.xpbar or not self.db.profile.xp then return end
	local cur, max, rested
	if UnitLevel("player") < MAX_PLAYER_LEVEL then
		cur, max, rested = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion() or 0
		bar.xpbar:SetStatusBarColor(rested > 0 and .25 or .58, rested > 0 and .4 or .2, rested > 0 and 1 or .85)
	else
		local name, standing, low, high, value = GetWatchedFactionInfo()
		if not name then bar.xpbar:Hide() bar.rest:Hide() return end
		cur, max, rested = value - low, high - low, 0
		local c = FACTION_BAR_COLORS[standing] or { r = 0, g = .6, b = .1 }
		bar.xpbar:SetStatusBarColor(c.r, c.g, c.b)
	end
	if max <= 0 then max = 1 end
	bar.xpbar:SetMinMaxValues(0, max) bar.xpbar:SetValue(cur)
	bar.rest:SetMinMaxValues(0, max) bar.rest:SetValue(math.min(max, cur + rested))
	bar.xpbar:Show()
	if rested > 0 then bar.rest:Show() else bar.rest:Hide() end
end

function DiabloArtMod:XPTooltip(f)
	GameTooltip:SetOwner(f, "ANCHOR_TOP")
	if UnitLevel("player") < MAX_PLAYER_LEVEL then
		local cur, max, rested = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion()
		GameTooltip:AddLine("Experience")
		GameTooltip:AddDoubleLine("Level " .. UnitLevel("player"), string.format("%d / %d (%.1f%%)", cur, max, cur / math.max(max, 1) * 100), 1, 1, 1, 1, 1, 1)
		if rested then GameTooltip:AddDoubleLine("Rested", rested, .4, .6, 1, .4, .6, 1) end
	else
		local name, standing, low, high, value = GetWatchedFactionInfo()
		if not name then return end
		GameTooltip:AddLine(name)
		GameTooltip:AddDoubleLine(_G["FACTION_STANDING_LABEL" .. standing] or "", string.format("%d / %d", value - low, high - low), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:Show()
end

DiabloArt.ClickThroughSupport = false
function DiabloArt:ControlClickThrough()
end

------------------------------------------------------------------------
-- Fit action bars: Bar 1 at the bottom, then 2 and 3, sized and spaced to sit in the frame
------------------------------------------------------------------------
function DiabloArtMod:FitActionBars()
	if InCombatLockdown() then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Bartender4|r: Diablo Art - try again out of combat.")
		return
	end
	local config = self.db.profile
	local L = LAYOUTS[config.layout]
	if not L or L.rows < 1 or config.layout == "VEHICLE" or not self.bar then return end
	local AB = Bartender4:GetModule("ActionBars", true)
	if not AB then return end

	local art = self.bar.holder
	local artScale = art:GetEffectiveScale()
	local barScale = (self.bar:GetConfigScale() or 1) * L.size / 36   -- Bartender buttons are 36px
	local pad = PAD * 36 / L.size                                       -- so the gap is PAD px on screen

	local perRow = L.wide and 2 or 1                           -- long frames hold two 12-button bars per row
	for slot = 1, L.rows * perRow do
		local row = math.ceil(slot / perRow)
		local col = (slot - 1) % perRow                          -- 0 = left half, 1 = right half
		if not AB.actionbars[slot] or not AB.actionbars[slot].config.enabled then AB:EnableBar(slot) end
		local bar = AB.actionbars[slot]
		if bar then
			if bar.SetButtons then bar:SetButtons(L.wide and 12 or L.buttons) end
			bar:SetRows(1)
			bar:SetConfigScale(barScale)
			bar:SetPadding(pad)
			local b1 = bar.buttons and bar.buttons[1]
			if b1 and b1:GetLeft() then
				local tx = (art:GetLeft() + col * 12 * (L.size + PAD)) * artScale
				local ty = (art:GetBottom() + (row - 1) * (L.size + PAD)) * artScale
				local bs = bar:GetEffectiveScale()
				local dx = (tx - b1:GetLeft() * b1:GetEffectiveScale()) / bs
				local dy = (ty - b1:GetBottom() * b1:GetEffectiveScale()) / bs
				local left, top = bar:GetLeft(), bar:GetTop()
				bar:ClearAllPoints()
				bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + dx, top + dy)
				bar:SavePosition()
			end
		end
	end
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Bartender4|r: Diablo Art - action bars fitted. Lock your bars (/bt lock) when done.")
end


------------------------------------------------------------------------
-- Diablo Escape menu: DiabolicUI's game menu look (big 300x51 buttons, ornate border), as in its gamemenu module
------------------------------------------------------------------------
local DUI = [[Interface\AddOns\Bartender4\DiabolicUI\media\]]
local GM_BTN_W, GM_BTN_H, GM_SPACE = 300, 51, 4
local gmSkinned

local gmFont = CreateFont("ShaggyDiabloGameMenuFont")
gmFont:SetFont(DUI .. [[fonts\ExocetBlizzardMedium.ttf]], 15, "")
gmFont:SetShadowOffset(1.25, -1.25)
gmFont:SetShadowColor(0, 0, 0, 1)

local GM_COLOR = { 1, 234/255, 137/255 }

-- 3.3.5 has no SetShown
local function SetShown(r, on) if on then r:Show() else r:Hide() end end

local function GMButtonLayers(b)
	local over, down = b:IsMouseOver(), b.shaggyDown
	SetShown(b.shaggyNormal, not over and not down)
	SetShown(b.shaggyHigh, over and not down)
	SetShown(b.shaggyPush, down)
	b.shaggyText:ClearAllPoints()
	b.shaggyText:SetPoint("CENTER", 0, down and -3 or 0)
	if over or down then b.shaggyText:SetTextColor(1, 1, 1) else b.shaggyText:SetTextColor(unpack(GM_COLOR)) end
end

local function GMTex(b, file)
	local t = b:CreateTexture(nil, "ARTWORK")
	t:SetTexture(DUI .. [[textures\]] .. file)
	t:SetWidth(512) t:SetHeight(128)
	t:SetPoint("CENTER")
	return t
end

local function GMSkinButton(b)
	if b.shaggyText then return end
	b:SetNormalTexture("") b:SetHighlightTexture("") b:SetPushedTexture("")
	if b.SetDisabledTexture then b:SetDisabledTexture("") end
	local fs = b:GetFontString()
	if fs then fs:SetAlpha(0) end
	b.shaggyNormal = GMTex(b, "DiabolicUI_UIButton_300x51_Normal")
	b.shaggyHigh = GMTex(b, "DiabolicUI_UIButton_300x51_Highlight")
	b.shaggyPush = GMTex(b, "DiabolicUI_UIButton_300x51_Pushed")
	b.shaggyText = b:CreateFontString(nil, "OVERLAY")
	b.shaggyText:SetFontObject(gmFont)
	b:HookScript("OnEnter", GMButtonLayers)
	b:HookScript("OnLeave", GMButtonLayers)
	b:HookScript("OnMouseDown", function(self) self.shaggyDown = true GMButtonLayers(self) end)
	b:HookScript("OnMouseUp", function(self) self.shaggyDown = nil GMButtonLayers(self) end)
	b:HookScript("OnHide", function(self) self.shaggyDown = nil end)
end

-- keep the menu in the middle of the screen at any size. Blizzard's panel manager places it after it is
-- shown (hanging from the top of the screen, so a bigger or smaller scale and our taller layout pushed it off
-- centre), so this also runs whenever anything moves the frame (see SkinGameMenu)
local gmCentering
local function GMCenter()
	if gmCentering or not GameMenuFrame then return end
	gmCentering = true
	GameMenuFrame:ClearAllPoints()
	GameMenuFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	gmCentering = nil
end

local function GMLayout()
	local f = GameMenuFrame
	-- every button on the menu (Blizzard's and any an addon added), top to bottom as they were placed
	local list = {}
	for _, c in ipairs({ f:GetChildren() }) do
		if c:GetObjectType() == "Button" and c:IsShown() and c ~= f.shaggyTitleHolder then
			list[#list + 1] = c
		end
	end
	if not f.shaggyOrder then
		-- the first time, keep Blizzard's order (it reads top to bottom)
		f.shaggyOrder = {}
		table.sort(list, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
		for i, b in ipairs(list) do f.shaggyOrder[b] = i end
	end
	local n = 0
	for _, b in ipairs(list) do if not f.shaggyOrder[b] then n = n + 1 f.shaggyOrder[b] = 50 + n end end
	-- "Return to Game" always last
	if GameMenuButtonContinue then f.shaggyOrder[GameMenuButtonContinue] = 1000 end
	table.sort(list, function(a, b) return f.shaggyOrder[a] < f.shaggyOrder[b] end)
	local y = -44
	for _, b in ipairs(list) do
		GMSkinButton(b)
		b:SetWidth(GM_BTN_W) b:SetHeight(GM_BTN_H)
		b:ClearAllPoints()
		b:SetPoint("TOP", f, "TOP", 0, y)
		b.shaggyText:SetText(b:GetText() or "")
		GMButtonLayers(b)
		y = y - GM_BTN_H - GM_SPACE
	end
	f:SetWidth(GM_BTN_W + 56)
	f:SetHeight(-y + 24)
	f:SetScale(DiabloArtMod.db and DiabloArtMod.db.profile.gameMenuScale or 1)
	GMCenter()
end

function DiabloArtMod:SkinGameMenu()
	if gmSkinned or not GameMenuFrame then return end
	gmSkinned = true
	local f = GameMenuFrame
	for i = 1, f:GetNumRegions() do
		local r = select(i, f:GetRegions())
		if r and r:GetObjectType() == "Texture" then r:SetTexture("") r:SetAlpha(0)
		elseif r and r:GetObjectType() == "FontString" then r:SetAlpha(0) end
	end
	f:SetBackdrop({
		bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
		edgeFile = DUI .. [[textures\DiabolicUI_Tooltip_Border.tga]],
		edgeSize = 32, tile = false, tileSize = 0,
		insets = { left = 23, right = 23, top = 23, bottom = 23 },
	})
	f:SetBackdropColor(0, 0, 0, .95)
	f:SetBackdropBorderColor(1, 1, 1, 1)
	local title = f:CreateFontString(nil, "OVERLAY")
	title:SetFontObject(gmFont)
	title:SetTextColor(unpack(GM_COLOR))
	title:SetPoint("TOP", 0, -22)
	title:SetText(MAINMENU_BUTTON or "Game Menu")
	f:HookScript("OnShow", GMLayout)
	hooksecurefunc(f, "SetPoint", function()
		if DiabloArtMod.db and DiabloArtMod.db.profile.gameMenu then GMCenter() end
	end)
	if f:IsShown() then GMLayout() end
end

------------------------------------------------------------------------
-- Options (Bartender4 > Diablo Art Bar)
------------------------------------------------------------------------
function DiabloArtMod:SetupOptions()
	if not self.options then
		self.optionobject = Bar:GetOptionObject()
		local function set(key) return function(info, val) self.db.profile[key] = val; DiabloArtMod:ApplyConfig() end end
		-- changes that move or resize the frame also refit the action bars
		local function setFit(key) return function(info, val)
			self.db.profile[key] = val; DiabloArtMod:ApplyConfig()
			if not InCombatLockdown() then DiabloArtMod:FitActionBars() end
		end end
		local function get(key) return function() return self.db.profile[key] end end
		local statues = { NONE = "None", DEMON = "Demon", ANGEL = "Angel" }

		local enabled = {
			type = "toggle", order = 1, name = "Enabled",
			desc = "Show the Diablo art behind your action bars",
			get = get("enabled"), set = "ToggleModule", handler = self,
		}
		self.optionobject:AddElement("general", "enabled", enabled)
		self.optionobject:AddElement("general", "layout", {
			type = "select", order = 40, name = "Layout",
			desc = "The frame to draw: one big bar (50px buttons), two bars (44px), three bars (36px), or a long frame with two bars side by side (40px) or two long rows (36px, Bars 1-4)",
			values = { ONE = "One action bar", TWO = "Two action bars", THREE = "Three action bars",
				WIDE1 = "Two bars side by side (one long row)", WIDE2 = "Four bars (two long rows)" },
			get = get("layout"), set = setFit("layout"),
		})
		self.optionobject:AddElement("general", "xp", {
			type = "toggle", order = 41, name = "Experience bar groove",
			desc = "Use the frame with a groove along the top, with an XP bar in it (reputation at max level, for the faction you watch). Hover over it for the numbers.",
			get = get("xp"), set = setFit("xp"),
			disabled = function() return self.db.profile.layout == "VEHICLE" end,
		})
		self.optionobject:AddElement("general", "snap", {
			type = "toggle", order = 41.5, name = "Snap to bottom of screen",
			desc = "Keep the frame centred on the bottom edge of the screen. Turn off to drag it anywhere.",
			get = get("snap"), set = setFit("snap"),
		})
		self.optionobject:AddElement("general", "skull", {
			type = "toggle", order = 42, name = "Skull crest",
			desc = "Show the skull crest above the frame",
			get = get("skull"), set = set("skull"),
		})
		self.optionobject:AddElement("general", "leftArt", {
			type = "select", order = 43, name = "Left statue",
			desc = "The statue to the left of the frame", values = statues,
			get = get("leftArt"), set = set("leftArt"),
		})
		self.optionobject:AddElement("general", "rightArt", {
			type = "select", order = 44, name = "Right statue",
			desc = "The statue to the right of the frame", values = statues,
			get = get("rightArt"), set = set("rightArt"),
		})
		self.optionobject:AddElement("general", "artSize", {
			type = "range", order = 45, name = "Statue size",
			desc = "Size of the demon and angel statues (DiabolicUI uses 256, this pack 192)",
			min = 96, max = 320, step = 8,
			get = get("artSize"), set = set("artSize"),
		})
		self.optionobject:AddElement("general", "gameMenu", {
			type = "toggle", order = 47, name = "Diablo Escape menu",
			desc = "Give the Escape (game) menu DiabolicUI's big buttons and border. Switching it off takes a /reload.",
			get = get("gameMenu"),
			set = function(info, val)
				self.db.profile.gameMenu = val
				if val then DiabloArtMod:SkinGameMenu() else DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Bartender4|r: type /reload to get the normal Escape menu back.") end
			end,
		})
		self.optionobject:AddElement("general", "gameMenuScale", {
			type = "range", order = 48, name = "Escape menu size",
			desc = "Size of the Diablo Escape menu.",
			min = .5, max = 1.5, step = .01, bigStep = .05, isPercent = true,
			disabled = function() return not self.db.profile.gameMenu end,
			get = get("gameMenuScale"),
			set = function(info, val)
				self.db.profile.gameMenuScale = val
				if GameMenuFrame and DiabloArtMod.db.profile.gameMenu and gmSkinned then GMLayout() end
			end,
		})
		self.optionobject:AddElement("general", "fit", {
			type = "execute", order = 46, name = "Fit action bars",
			desc = "Move and size Bar 1 (and Bars 2-4 for the bigger and long frames) so they sit inside the frame, Out of combat only.",
			func = function() DiabloArtMod:FitActionBars() end,
			disabled = function() return self.db.profile.layout == "VEHICLE" end,
		})

		self.disabledoptions = {
			general = {
				type = "group",
				name = "General Settings",
				cmdInline = true,
				order = 1,
				args = { enabled = enabled },
			}
		}
		self.options = {
			order = 102,
			type = "group",
			name = "Diablo Art Bar",
			desc = "Configure the Diablo Art Bar (DiabolicUI artwork)",
			childGroups = "tab",
		}
		Bartender4:RegisterBarOptions("DiabloArt", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionobject.table or self.disabledoptions
end

