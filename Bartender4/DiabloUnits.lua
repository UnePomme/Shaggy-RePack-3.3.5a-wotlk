--[[
	Diablo Orbs and Diablo NPC Bar for Bartender4 (ChromieAIO / !Shaggy_Core)
	New code by Shaggy. The orb drawing (a scroll frame that crops rotating moon/smoke layers,
	with a spark that follows the curve of the globe) follows DiabolicUI's orb handler.

	Artwork from DiabolicUI by Lars Norberg (Goldpaw), MIT License. The textures are read
	straight from the DiabolicUI folder inside this pack (UI\DiabolicUI\media), so they are
	there even when the full DiabolicUI module is switched off.

	Bartender4 > Diablo Orbs:    health and power globes (move them like any Bartender bar).
	Bartender4 > Diablo NPC Bar: the wide Diablo-style target bar at the top of the screen,
	                             with boss/elite borders, name, rank and threat glow.
]]

local MEDIA = [[Interface\AddOns\Bartender4\DiabolicUI\media\]]
local TEX, BARS, FONTS = MEDIA .. [[textures\]], MEDIA .. [[statusbars\]], MEDIA .. [[fonts\]]

local Bar = Bartender4.Bar.prototype
local floor, abs, sqrt, max, min = math.floor, math.abs, math.sqrt, math.max, math.min

-- fonts (DiabolicUI's own font objects only exist while the full module is on)
local function Font(name, size, flags)
	local f = CreateFont(name)
	f:SetFont(FONTS .. "ExocetBlizzardMedium.ttf", size, flags or "OUTLINE")
	f:SetShadowOffset(1, -1)
	f:SetShadowColor(0, 0, 0, .75)
	return f
end
local FontNumber = Font("ShaggyDiabloNumber", 13)
local FontName   = Font("ShaggyDiabloName", 16)
local FontSmall  = Font("ShaggyDiabloSmall", 11)
local FontPower  = Font("ShaggyDiabloPower", 9)   -- fits the 10-pixel power bar

local function Short(v)
	if v >= 1e6 then return ("%.1fm"):format(v / 1e6) end
	if v >= 1e4 then return ("%.1fk"):format(v / 1e3) end
	return tostring(v)
end

local hidden = CreateFrame("Frame") hidden:Hide()
local function HideBlizzard(frame)
	if not frame or InCombatLockdown() then return end
	frame:UnregisterAllEvents()
	frame:Hide()
	frame:SetParent(hidden)
end

------------------------------------------------------------------------
-- Orb widget
------------------------------------------------------------------------
local Orb = {}
Orb.__index = Orb

local function Spin(tex, degrees, seconds)
	local g = tex:CreateAnimationGroup()
	local a = g:CreateAnimation("Rotation")
	a:SetDegrees(degrees)
	a:SetDuration(seconds)
	g:SetLooping("REPEAT")
	g:Play()
end

local function NewOrb(parent)
	local o = setmetatable({ value = 0, shown = 0 }, Orb)
	local f = CreateFrame("Frame", nil, parent)
	o.frame = f

	o.back = f:CreateTexture(nil, "BACKGROUND")
	o.back:SetTexture(TEX .. "DiabolicUI_PlayerGlobes_150x150_Backdrop")
	o.back:SetVertexColor(0, 0, 0, 1)
	o.back:SetPoint("CENTER")

	local sf = CreateFrame("ScrollFrame", nil, f)
	sf:SetPoint("BOTTOM")
	local child = CreateFrame("Frame", nil, sf)
	sf:SetScrollChild(child)
	o.scroll, o.child = sf, child

	o.bar = child:CreateTexture(nil, "BACKGROUND")
	o.bar:SetTexture(TEX .. "DiabolicUI_HealthGlobe512x512_Gradient")
	o.bar:SetAllPoints()
	o.moon = child:CreateTexture(nil, "BORDER")
	o.moon:SetTexture(TEX .. "DiabolicUI_HealthGlobe512x512_Moon")
	o.moon:SetAllPoints()
	Spin(o.moon, -360, 20)
	o.smoke = child:CreateTexture(nil, "ARTWORK")
	o.smoke:SetTexture(TEX .. "DiabolicUI_HealthGlobe512x512_Smoke")
	o.smoke:SetAllPoints()
	Spin(o.smoke, 360, 30)
	local shadeFrame = CreateFrame("Frame", nil, child)
	shadeFrame:SetAllPoints()
	o.shade = shadeFrame:CreateTexture(nil, "OVERLAY")
	o.shade:SetTexture(TEX .. "DiabolicUI_HealthGlobe512x512_Shade")
	o.shade:SetAllPoints()
	o.shade:SetVertexColor(.1, .1, .1, .9)

	o.spark = child:CreateTexture(nil, "OVERLAY")
	o.spark:SetTexture(BARS .. "DiabolicUI_StatusBar_128x128_SparkVertical_Warcraft")
	o.spark:SetPoint("CENTER", sf, "TOP", 0, -1)
	o.spark:SetBlendMode("ADD")
	o.spark:SetAlpha(.6)

	local over = CreateFrame("Frame", nil, f)
	over:SetAllPoints()
	over:SetFrameLevel(f:GetFrameLevel() + 5)
	o.border = over:CreateTexture(nil, "ARTWORK")
	o.border:SetTexture(TEX .. "DiabolicUI_PlayerGlobes_150x150_Border")
	o.border:SetPoint("CENTER")
	o.text = over:CreateFontString(nil, "OVERLAY")
	o.text:SetFontObject(FontNumber)
	o.text:SetTextColor(229/255, 178/255, 25/255, .9)
	o.text:SetShadowColor(0, 0, 0, 1) o.text:SetShadowOffset(1, -1) -- readable on top of the liquid

	f:SetScript("OnUpdate", function(_, elapsed) o:OnUpdate(elapsed) end)
	return o
end

function Orb:SetSize(size)
	self.size = size
	self.frame:SetWidth(size) self.frame:SetHeight(size)
	self.child:SetWidth(size) self.child:SetHeight(size)
	self.scroll:SetWidth(size)
	local ring = size * 256 / 150
	self.back:SetWidth(ring) self.back:SetHeight(ring)
	self.border:SetWidth(ring) self.border:SetHeight(ring)
	self.text:ClearAllPoints()
	self.text:SetPoint("TOP", self.frame, "TOP", 0, -size * .14) -- inside the orb, top middle
	self:Draw(self.shown)
end

function Orb:SetColor(r, g, b)
	self.bar:SetVertexColor(r, g, b, .85)
	self.moon:SetVertexColor(r, g, b, .5)
	self.smoke:SetVertexColor(r, g, b, .5)
	self.spark:SetVertexColor((1 - r) * .3 + r, (1 - g) * .3 + g, (1 - b) * .3 + b)
end

function Orb:Draw(frac)
	local size = self.size or 150
	local h = frac * size
	if h <= .5 then
		self.scroll:Hide()
		self.spark:Hide()
		return
	end
	self.scroll:SetHeight(h)
	self.scroll:SetVerticalScroll(size - h)
	self.scroll:Show()
	if frac >= .995 then
		self.spark:Hide()
	else
		local r = size / 2
		local y = abs(r - h)
		local w = sqrt(max(r * r - y * y, 0)) * 2
		self.spark:SetWidth(max(w, .001))
		self.spark:SetHeight(size * .08 + w / size * size * .1)
		self.spark:Show()
	end
end

function Orb:SetValue(frac)
	self.value = min(max(frac, 0), 1)
end

function Orb:OnUpdate(elapsed)
	local goal, cur = self.value, self.shown
	if cur ~= goal then
		local step = (goal - cur) * min(elapsed / .2, 1)
		if abs(goal - cur) < .002 then cur = goal else cur = cur + step end
		self.shown = cur
		self:Draw(cur)
	end
end

------------------------------------------------------------------------
-- Diablo Orbs module (two Bartender bars: health and power)
------------------------------------------------------------------------
local orbDefaults = { profile = {
	enabled = false,
	size = 150,
	text = "COMBAT",      -- ALWAYS / COMBAT / NEVER
	hideBlizzard = false,
	powerColor = true,
	underArt = false,     -- orbs sit beneath the Diablo Art Bar frame (its ends cover them)
} }
-- each orb is its own Bartender bar with its own position/scale/fade settings
local orbBarDefaults = { profile = Bartender4:Merge({}, Bartender4.Bar.defaults) }

local OrbsMod = Bartender4:NewModule("DiabloOrbs")
local OrbBar = setmetatable({}, { __index = Bar })

local HEALTH_COLOR = { 175/255, 17/255, 28/255 }
local POWER_COLORS = {
	[0] = { 37/255, 37/255, 198/255 },   -- mana
	[1] = { 170/255, 20/255, 20/255 },   -- rage
	[2] = { 200/255, 120/255, 40/255 },  -- focus
	[3] = { 210/255, 180/255, 30/255 },  -- energy
	[6] = { 20/255, 150/255, 200/255 },  -- runic power
}

function OrbsMod:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("DiabloOrbs", orbDefaults)
	self.barDB = {
		health = Bartender4.db:RegisterNamespace("DiabloOrbHealth", orbBarDefaults),
		power = Bartender4.db:RegisterNamespace("DiabloOrbPower", orbBarDefaults),
	}
	self:SetEnabledState(self.db.profile.enabled)
end

local function UnitToShow()
	return (UnitHasVehicleUI and UnitHasVehicleUI("player")) and "vehicle" or "player"
end

function OrbsMod:MakeBar(id, name, kind)
	local bar = setmetatable(Bartender4.Bar:Create(id, self.barDB[kind].profile, name), { __index = OrbBar })
	bar.kind = kind
	local btn = CreateFrame("Button", "BT4" .. id .. "Button", bar, "SecureUnitButtonTemplate")
	btn:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	bar.btn = btn
	btn:SetAttribute("unit", "player")
	btn:SetAttribute("type1", "target")
	btn:RegisterForClicks("AnyUp")
	bar.orb = NewOrb(btn)
	bar.orb.frame:SetPoint("CENTER", btn, "CENTER")
	bar.orb:SetColor(unpack(kind == "health" and HEALTH_COLOR or POWER_COLORS[0]))
	return bar
end

function OrbsMod:OnEnable()
	if not self.health then
		-- both orbs share one profile; positions are kept per bar by their ids
		self.health = self:MakeBar("DiabloOrbHealth", "Diablo Health Orb", "health")
		self.power = self:MakeBar("DiabloOrbPower", "Diablo Power Orb", "power")
		local ev = CreateFrame("Frame")
		self.events = ev
		ev:SetScript("OnEvent", function(_, event, unit) OrbsMod:OnEvent(event, unit) end)
	end
	local ev = self.events
	for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_MANA", "UNIT_MAXMANA", "UNIT_RAGE", "UNIT_MAXRAGE",
		"UNIT_ENERGY", "UNIT_MAXENERGY", "UNIT_FOCUS", "UNIT_MAXFOCUS", "UNIT_RUNIC_POWER", "UNIT_MAXRUNIC_POWER",
		"UNIT_DISPLAYPOWER", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_ENTERING_WORLD",
		"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		ev:RegisterEvent(e)
	end
	self.health:Enable()
	self.power:Enable()
	self:ToggleOptions()
	self:ApplyConfig()
end

function OrbsMod:ToggleOptions()
	if self.options then self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions end
end

function OrbsMod:OnDisable()
	if self.events then self.events:UnregisterAllEvents() end
	if self.health then self.health:Disable() self.power:Disable() end
end

function OrbsMod:OnEvent(event, unit)
	if unit and unit ~= "player" and unit ~= "vehicle" then return end
	-- the Diablo Art Bar may be built after the orbs; apply the layering again once everything exists
	if event == "PLAYER_ENTERING_WORLD" and self.SetUnderArt then self.SetUnderArt(self.db.profile.underArt) end
	self:Update()
end

function OrbsMod:Update()
	if not self.health then return end
	local u = UnitToShow()
	local c = self.db.profile
	local hp, hpMax = UnitHealth(u), UnitHealthMax(u)
	local pw, pwMax = UnitPower(u), UnitPowerMax(u)
	self.health.orb:SetValue(hpMax > 0 and hp / hpMax or 0)
	self.power.orb:SetValue(pwMax > 0 and pw / pwMax or 0)
	if c.powerColor then
		local col = POWER_COLORS[UnitPowerType(u)] or POWER_COLORS[0]
		self.power.orb:SetColor(col[1], col[2], col[3])
	else
		self.power.orb:SetColor(unpack(POWER_COLORS[0]))
	end
	local show = c.text == "ALWAYS" or (c.text == "COMBAT" and (InCombatLockdown() or UnitAffectingCombat("player")))
	if show then
		self.health.orb.text:SetText(Short(hp))
		self.power.orb.text:SetText(Short(pw))
		self.health.orb.text:Show() self.power.orb.text:Show()
	else
		self.health.orb.text:Hide() self.power.orb.text:Hide()
	end
end

function OrbsMod.SetUnderArt(on)
	local art = _G.BT4DiabloArtHolder
	for _, bar in ipairs({ OrbsMod.health, OrbsMod.power }) do
		if bar then
			bar:SetFrameStrata(on and "BACKGROUND" or "MEDIUM")
			bar.btn:SetFrameStrata(on and "BACKGROUND" or "MEDIUM")
			bar.btn:SetFrameLevel(on and 2 or (bar:GetFrameLevel() + 1))
		end
	end
	if art then if art.SetBaseLevel then art:SetBaseLevel(on and 30 or 1) else art:SetFrameLevel(on and 30 or 1) end end
end

function OrbsMod:ApplyConfig()
	if not self.health then return end
	local c = self.db.profile
	self.health:ApplyConfig()
	self.power:ApplyConfig()
	OrbsMod.SetUnderArt(c.underArt)
	if c.hideBlizzard then HideBlizzard(PlayerFrame) end
	self:Update()
end

function OrbBar:ApplyConfig()
	local conf = OrbsMod.barDB[self.kind].profile
	Bar.ApplyConfig(self, conf)
	local s = OrbsMod.db.profile.size or 150
	self:SetSize(s, s)
	self.btn:SetWidth(s) self.btn:SetHeight(s)
	self.orb:SetSize(s)
	if not conf.position.x then
		self:ClearAllPoints()
		local x = (self.kind == "health") and -360 or 360
		self:SetPoint("TOPLEFT", UIParent, "BOTTOM", x - s / 2, s + 10)
	end
end

OrbBar.ClickThroughSupport = false
function OrbBar:ControlClickThrough() end

-- put the orbs at the two ends of the Diablo Art frame (under = tucked beneath its ends)
function OrbsMod:PlaceBesideArt(under)
	if InCombatLockdown() then return end
	local art = _G.BT4DiabloArtHolder
	if not art or not art:IsVisible() or not self.health then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Bartender4|r: turn on the Diablo Art Bar first.")
		return
	end
	local s = self.db.profile.size or 150
	for _, bar in ipairs({ self.health, self.power }) do
		local scale = art:GetEffectiveScale() / bar:GetEffectiveScale()
		local out = under and .30 or .55
		local cx = (bar.kind == "health") and (art:GetLeft() - s * out) or (art:GetRight() + s * out)
		local cy = art:GetBottom() + s * (under and .36 or .42)
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx * scale - s / 2, cy * scale + s / 2)
		bar:SavePosition()
	end
end

function OrbsMod:SetupOptions()
	if not self.options then
		local function set(key) return function(info, val) self.db.profile[key] = val; OrbsMod:ApplyConfig() end end
		local function get(key) return function() return self.db.profile[key] end end
		local enabled = {
			type = "toggle", order = 1, name = "Enabled",
			desc = "Show Diablo-style health and power globes",
			get = get("enabled"), set = "ToggleModule", handler = self,
		}
		self.optionstable = {
			general = {
				type = "group", name = "General Settings", cmdInline = true, order = 1,
				args = {
					enabled = enabled,
					size = { type = "range", order = 10, name = "Orb size", min = 80, max = 260, step = 2,
						get = get("size"), set = set("size") },
					text = { type = "select", order = 11, name = "Numbers", desc = "When to show the health and power numbers above the orbs",
						values = { ALWAYS = "Always", COMBAT = "In combat", NEVER = "Never" },
						get = get("text"), set = set("text") },
					powerColor = { type = "toggle", order = 12, name = "Colour by power type",
						desc = "Rage red, energy yellow, runic power cyan; off keeps the orb blue",
						get = get("powerColor"), set = set("powerColor") },
					hideBlizzard = { type = "toggle", order = 13, name = "Hide Blizzard player frame",
						desc = "Hides the default player portrait (takes a /reload to bring it back)",
						get = get("hideBlizzard"), set = set("hideBlizzard") },
					place = { type = "execute", order = 14, name = "Place beside Diablo art",
						desc = "Move the orbs to the two ends of the Diablo Art Bar frame",
						func = function() OrbsMod:PlaceBesideArt() end },
					underArt = { type = "toggle", order = 15, name = "Under the Diablo frame",
						desc = "Draw the orbs beneath the Diablo Art Bar frame and tuck them under its two ends, as in Diablo",
						get = get("underArt"),
						set = function(info, val)
							self.db.profile.underArt = val
							OrbsMod:ApplyConfig()
							if val then OrbsMod:PlaceBesideArt(true) end
						end },
					note = { type = "description", order = 20,
						name = "Unlock Bartender (/bt unlock) to drag the orbs. Left-click an orb to target yourself." },
				},
			},
		}
		self.disabledoptions = { general = { type = "group", name = "General Settings", cmdInline = true, order = 1, args = { enabled = enabled } } }
		self.options = { order = 103, type = "group", name = "Diablo Orbs", desc = "Diablo health and power globes (DiabolicUI artwork)", childGroups = "tab" }
		Bartender4:RegisterBarOptions("DiabloOrbs", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions
end

------------------------------------------------------------------------
-- Diablo NPC Bar (target)
------------------------------------------------------------------------
local npcDefaults = { profile = Bartender4:Merge({
	enabled = false,
	power = true,
	percent = false,
	hideBlizzard = false,
	debuffs = true,      -- debuff icons under the bar
	myDebuffs = false,   -- only the ones you cast
	buffs = false,       -- buff icons too (after the debuffs)
}, Bartender4.Bar.defaults) }

local NPCMod = Bartender4:NewModule("DiabloNPC")
local NPCBar = setmetatable({}, { __index = Bar })

local BORDERS = {
	standard_single = { "DiabolicUI_Target_305x15_Border", "DiabolicUI_Target_305x15_BorderHighlight", "DiabolicUI_Target_305x15_Glow" },
	standard_double = { "DiabolicUI_Target_305x15_Border2Bars", "DiabolicUI_Target_305x15_Border2BarsHighlight", "DiabolicUI_Target_305x15_Glow2Bars" },
	elite_single    = { "DiabolicUI_Target_305x15_BorderElite", "DiabolicUI_Target_305x15_BorderHighlight", "DiabolicUI_Target_305x15_Glow" },
	boss_single     = { "DiabolicUI_Target_305x15_BorderBoss", "DiabolicUI_Target_305x15_BorderBossHighlight", "DiabolicUI_Target_305x15_GlowBoss" },
	boss_double     = { "DiabolicUI_Target_305x15_BorderBoss2Bars", "DiabolicUI_Target_305x15_BorderBoss2BarsHighlight", "DiabolicUI_Target_305x15_GlowBoss2Bars" },
}
local RANK = { worldboss = "Boss", rareelite = "Rare Elite", elite = "Elite", rare = "Rare" }

function NPCMod:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("DiabloNPC", npcDefaults)
	self:SetEnabledState(self.db.profile.enabled)
end

local function StatusBar(parent, w, h)
	local s = CreateFrame("StatusBar", nil, parent)
	s:SetWidth(w) s:SetHeight(h)
	s:SetStatusBarTexture(BARS .. "DiabolicUI_StatusBar_512x64_Dark_Warcraft")
	s:SetMinMaxValues(0, 1)
	s.spark = s:CreateTexture(nil, "OVERLAY")
	s.spark:SetTexture(BARS .. "DiabolicUI_StatusBar_128x128_Spark_Warcraft")
	s.spark:SetBlendMode("ADD")
	-- kept to the bar's own height (it used to stick out above and below the bar)
	s.spark:SetWidth(h) s.spark:SetHeight(h)
	s.text = s:CreateFontString(nil, "OVERLAY")
	s.text:SetFontObject(FontNumber)
	s.text:SetPoint("RIGHT", -6, 0)
	return s
end

-- aura icons under the target bar: debuffs (coloured border by type), then buffs if switched on
local AURA_SIZE, AURA_GAP, AURA_PER_ROW, AURA_MAX = 28, 4, 10, 20

local function AuraButton(holder, i)
	local b = CreateFrame("Frame", nil, holder)
	b:SetWidth(AURA_SIZE) b:SetHeight(AURA_SIZE)
	b:EnableMouse(true)
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetPoint("TOPLEFT", -1, 1) b.border:SetPoint("BOTTOMRIGHT", 1, -1)
	b.border:SetTexture(0, 0, 0, 1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(.08, .92, .08, .92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints()
	b.cd:SetReverse(true)
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", 2, -1)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		GameTooltip:SetUnitAura("target", self.index, self.filter)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:Hide()
	holder[i] = b
	return b
end

local function UpdateAuras(bar, c)
	local holder = bar.auras
	local list = {}
	local function scan(filter, harmful)
		for i = 1, 40 do
			if #list >= AURA_MAX then return end
			local name, _, icon, count, dtype, duration, expires = UnitAura("target", i, filter)
			if not name then return end
			list[#list + 1] = { index = i, filter = filter, icon = icon, count = count, dtype = dtype,
				duration = duration, expires = expires, harmful = harmful }
		end
	end
	if c.debuffs then scan(c.myDebuffs and "HARMFUL|PLAYER" or "HARMFUL", true) end
	if c.buffs then scan("HELPFUL", false) end

	local n = #list
	for i, a in ipairs(list) do
		local b = holder[i] or AuraButton(holder, i)
		b.index, b.filter = a.index, a.filter
		b.icon:SetTexture(a.icon)
		b.count:SetText((a.count and a.count > 1) and a.count or "")
		if a.harmful then
			local col = DebuffTypeColor[a.dtype or "none"] or DebuffTypeColor.none
			b.border:SetTexture(col.r, col.g, col.b, 1)
		else
			b.border:SetTexture(0, 0, 0, 1)
		end
		if a.duration and a.duration > 0 and a.expires then
			b.cd:SetCooldown(a.expires - a.duration, a.duration)
			b.cd:Show()
		else
			b.cd:Hide()
		end
		-- centred rows of up to AURA_PER_ROW
		local row = floor((i - 1) / AURA_PER_ROW)
		local inRow = math.min(AURA_PER_ROW, n - row * AURA_PER_ROW)
		local col = (i - 1) % AURA_PER_ROW
		b:ClearAllPoints()
		b:SetPoint("TOP", holder, "TOP", (col - (inRow - 1) / 2) * (AURA_SIZE + AURA_GAP), -row * (AURA_SIZE + AURA_GAP))
		b:Show()
	end
	for i = n + 1, #holder do holder[i]:Hide() end
end

local function SetBar(s, v, m)
	s:SetMinMaxValues(0, m > 0 and m or 1)
	s:SetValue(v)
	if m > 0 and v > 0 and v < m then
		s.spark:ClearAllPoints()
		s.spark:SetPoint("CENTER", s, "LEFT", s:GetWidth() * v / m, 0)
		s.spark:Show()
	else
		s.spark:Hide()
	end
end

function NPCMod:OnEnable()
	if not self.bar then
		local bar = setmetatable(Bartender4.Bar:Create("DiabloNPC", self.db.profile, "Diablo NPC Bar"), { __index = NPCBar })
		self.bar = bar
		bar:SetSize(346, 40)

		local u = CreateFrame("Button", "BT4DiabloNPCUnit", bar, "SecureUnitButtonTemplate")
		u:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
		u:SetWidth(346) u:SetHeight(40)
		u:SetAttribute("unit", "target")
		u:SetAttribute("type1", "target")
		u:RegisterForClicks("AnyUp")
		RegisterUnitWatch(u)
		bar.unit = u

		bar.back = u:CreateTexture(nil, "BACKGROUND")
		bar.back:SetWidth(512) bar.back:SetHeight(128)
		bar.back:SetPoint("TOP", 0, 53)

		bar.health = StatusBar(u, 305, 15)
		bar.health:SetPoint("TOP", 0, -3)
		bar.health.text:SetTextColor(240/255, 240/255, 240/255, .9)
		bar.power = StatusBar(u, 274, 10)
		bar.power:SetPoint("TOP", 0, -28)
		bar.power.text:SetFontObject(FontPower)
		bar.power.text:SetTextColor(229/255, 178/255, 25/255, .9)

		local over = CreateFrame("Frame", nil, u)
		over:SetAllPoints()
		over:SetFrameLevel(u:GetFrameLevel() + 4)
		bar.border = over:CreateTexture(nil, "BORDER")
		bar.border:SetWidth(512) bar.border:SetHeight(128)
		bar.border:SetPoint("TOP", 0, 53)
		bar.glow = over:CreateTexture(nil, "BACKGROUND")
		bar.glow:SetWidth(512) bar.glow:SetHeight(128)
		bar.glow:SetPoint("TOP", 0, 53)
		bar.highlight = over:CreateTexture(nil, "ARTWORK")
		bar.highlight:SetWidth(512) bar.highlight:SetHeight(128)
		bar.highlight:SetPoint("TOP", 0, 53)
		bar.highlight:Hide()

		bar.name = over:CreateFontString(nil, "OVERLAY")
		bar.name:SetFontObject(FontName)
		bar.name:SetPoint("BOTTOM", u, "TOP", 0, 8)
		bar.rank = over:CreateFontString(nil, "OVERLAY")
		bar.rank:SetFontObject(FontSmall)
		bar.rank:SetTextColor(.8, .7, .5)

		-- debuff (and optional buff) icons, under the level / rank line
		bar.auras = CreateFrame("Frame", nil, u)
		bar.auras:SetWidth(346) bar.auras:SetHeight(AURA_SIZE)
		bar.auras:SetPoint("TOP", bar.rank, "BOTTOM", 0, -6)

		u:SetScript("OnEnter", function(self)
			bar.highlight:Show()
			GameTooltip_SetDefaultAnchor(GameTooltip, self)
			GameTooltip:SetUnit("target")
			GameTooltip:Show()
		end)
		u:SetScript("OnLeave", function() bar.highlight:Hide() GameTooltip:Hide() end)

		local ev = CreateFrame("Frame")
		ev:SetScript("OnEvent", function(_, event, unit)
			if unit and unit ~= "target" then return end
			NPCMod:Update()
		end)
		self.events = ev
	end
	for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_MANA", "UNIT_MAXMANA",
		"UNIT_RAGE", "UNIT_MAXRAGE", "UNIT_ENERGY", "UNIT_MAXENERGY", "UNIT_FOCUS", "UNIT_MAXFOCUS",
		"UNIT_RUNIC_POWER", "UNIT_MAXRUNIC_POWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE",
		"UNIT_CLASSIFICATION_CHANGED", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_FACTION", "UNIT_AURA" }) do
		self.events:RegisterEvent(e)
	end
	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()
end

function NPCMod:ToggleOptions()
	if self.options then self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions end
end

function NPCMod:OnDisable()
	if self.events then self.events:UnregisterAllEvents() end
	if self.bar then self.bar:Disable() end
end

function NPCMod:Update()
	local bar = self.bar
	if not bar or not UnitExists("target") then return end
	local c = self.db.profile
	local hp, hpMax = UnitHealth("target"), UnitHealthMax("target")
	local pw, pwMax = UnitPower("target"), UnitPowerMax("target")
	local double = c.power and pwMax > 0

	-- health colour: class for players, reaction for NPCs, grey if tapped by others
	local r, g, b = .7, .1, .1
	if UnitIsPlayer("target") then
		local _, class = UnitClass("target")
		local col = class and RAID_CLASS_COLORS[class]
		if col then r, g, b = col.r, col.g, col.b end
	elseif UnitIsTapped("target") and not UnitIsTappedByPlayer("target") then
		r, g, b = .5, .5, .5
	else
		local react = UnitReaction("target", "player")
		if react and react >= 5 then r, g, b = .1, .6, .1
		elseif react == 4 then r, g, b = .8, .7, .1 end
	end
	bar.health:SetStatusBarColor(r, g, b)
	SetBar(bar.health, hp, hpMax)
	if c.percent then
		-- numbers and percent together: 12.3k / 14.5k  85%
		bar.health.text:SetText(Short(hp) .. " / " .. Short(hpMax) .. (hpMax > 0 and ("   " .. floor(hp / hpMax * 100 + .5) .. "%") or ""))
	else
		bar.health.text:SetText(Short(hp) .. " / " .. Short(hpMax))
	end

	if double then
		local col = POWER_COLORS[UnitPowerType("target")] or POWER_COLORS[0]
		bar.power:SetStatusBarColor(col[1], col[2], col[3])
		SetBar(bar.power, pw, pwMax)
		bar.power.text:SetText(Short(pw))
		bar.power:Show()
	else
		bar.power:Hide()
	end

	local class = UnitClassification("target")
	local boss = class == "worldboss" or (UnitLevel("target") or 0) < 0
	local kind = boss and "boss" or ((class == "elite" or class == "rareelite") and "elite" or "standard")
	local key = kind .. (double and "_double" or "_single")
	if not BORDERS[key] then key = (kind == "elite" and "standard" or kind) .. (double and "_double" or "_single") end
	local set = BORDERS[key]
	bar.back:SetTexture(TEX .. (double and "DiabolicUI_Target_305x15_Backdrop2Bars" or "DiabolicUI_Target_305x15_Backdrop"))
	bar.border:SetTexture(TEX .. set[1])
	bar.highlight:SetTexture(TEX .. set[2])
	bar.glow:SetTexture(TEX .. set[3])

	local threat = UnitThreatSituation("player", "target")
	if threat and threat > 0 then
		local tr, tg, tb = GetThreatStatusColor(threat)
		bar.glow:SetVertexColor(tr, tg, tb)
		bar.glow:Show()
	else
		bar.glow:Hide()
	end

	local level = UnitLevel("target")
	bar.name:SetText(UnitName("target") or "")
	local rank = boss and "Boss" or RANK[class]
	local text = (level and level > 0) and ("Level " .. level) or ""
	if rank then text = (text ~= "" and (text .. "  ") or "") .. rank end
	bar.rank:SetText(text)
	bar.rank:ClearAllPoints()
	bar.rank:SetPoint("TOP", bar.unit, "TOP", 0, (boss and -72 or -56) + (double and 0 or 12))
	UpdateAuras(bar, c)
end

function NPCMod:ApplyConfig()
	if not self.bar then return end
	self.bar:ApplyConfig()
	if self.db.profile.hideBlizzard then
		HideBlizzard(TargetFrame)
		HideBlizzard(ComboFrame)
	end
	self:Update()
end

function NPCBar:ApplyConfig()
	local c = NPCMod.db.profile
	Bar.ApplyConfig(self, c)
	self:SetSize(346, 40)
	if not c.position.x then
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "TOP", -173, -69)
	end
end

NPCBar.ClickThroughSupport = false
function NPCBar:ControlClickThrough() end

function NPCMod:SetupOptions()
	if not self.options then
		local function set(key) return function(info, val) self.db.profile[key] = val; NPCMod:ApplyConfig() end end
		local function get(key) return function() return self.db.profile[key] end end
		local enabled = {
			type = "toggle", order = 1, name = "Enabled",
			desc = "Show the Diablo-style target bar at the top of the screen",
			get = get("enabled"), set = "ToggleModule", handler = self,
		}
		self.optionstable = {
			general = {
				type = "group", name = "General Settings", cmdInline = true, order = 1,
				args = {
					enabled = enabled,
					power = { type = "toggle", order = 10, name = "Power bar", desc = "Show the target's mana/rage/energy under its health",
						get = get("power"), set = set("power") },
					percent = { type = "toggle", order = 11, name = "Health percent", desc = "Add the percent to the health numbers: 12.3k / 14.5k  85%",
						get = get("percent"), set = set("percent") },
					debuffs = { type = "toggle", order = 13, name = "Show debuffs", desc = "Debuff icons under the bar (border coloured by type: magic, curse, poison, disease)",
						get = get("debuffs"), set = set("debuffs") },
					myDebuffs = { type = "toggle", order = 14, name = "Only my debuffs", desc = "Only show the debuffs you cast",
						get = get("myDebuffs"), set = set("myDebuffs"), disabled = function() return not self.db.profile.debuffs end },
					buffs = { type = "toggle", order = 15, name = "Show buffs", desc = "Also show the target's buffs (after the debuffs)",
						get = get("buffs"), set = set("buffs") },
					hideBlizzard = { type = "toggle", order = 12, name = "Hide Blizzard target frame",
						desc = "Hides the default target portrait (takes a /reload to bring it back)",
						get = get("hideBlizzard"), set = set("hideBlizzard") },
					note = { type = "description", order = 20,
						name = "Boss and elite targets get the winged borders; the border glows with your threat. Unlock Bartender (/bt unlock) to move it." },
				},
			},
			-- the standard Bartender "Positioning" tab: anchor, exact X / Y, centre buttons, reset
			position = Bartender4.Bar.prototype:GetOptionObject().table.position,
		}
		self.disabledoptions = { general = { type = "group", name = "General Settings", cmdInline = true, order = 1, args = { enabled = enabled } } }
		self.options = { order = 104, type = "group", name = "Diablo NPC Bar", desc = "Diablo-style target bar (DiabolicUI artwork)", childGroups = "tab" }
		Bartender4:RegisterBarOptions("DiabloNPC", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions
end


------------------------------------------------------------------------
-- Diablo Menu Bar: DiabolicUI's big menu buttons; pick which ones you want (every icon in its icon sheet is used)
------------------------------------------------------------------------
local BTN_W, BTN_H, BTN_PAD = 61, 55, 3
local ICONS = TEX .. "DiabolicUI_40x40_MenuIconGrid"
local function IC(col, row) return { col * 40 / 255, (col * 40 + 39) / 255, row * 40 / 255, (row * 40 + 39) / 255 } end
local ICON_COORDS = {
	character = IC(0,0), spellbook = IC(1,0), talents = IC(2,0), achievements = IC(3,0), questlog = IC(4,0), worldmap = IC(5,0),
	guild = IC(0,1), horde = IC(1,1), alliance = IC(2,1), group = IC(3,1), raid = IC(4,1), encounterjournal = IC(5,1),
	store = IC(0,2), mainmenu = IC(1,2), bug = IC(2,2), unlocked = IC(3,2), locked = IC(4,2), chat = IC(5,2),
	mail = IC(0,3), bag = IC(1,3), mount = IC(2,3), neutral = IC(3,3), cog = IC(4,3), cogs = IC(5,3),
	bars = IC(0,4), twobars = IC(1,4), onebar = IC(2,4), empty = IC(3,4), onesidebar = IC(4,4), twosidebars = IC(5,4),
}

local function InCombat()
	if InCombatLockdown() then UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "Not in combat", 1, .1, .1) return true end
end

local function DiabloArt() return Bartender4:GetModule("DiabloArt", true) end
local LAYOUT_CYCLE = { ONE = "TWO", TWO = "THREE", THREE = "WIDE1", WIDE1 = "WIDE2", WIDE2 = "ONE" }
local LAYOUT_ICON = { ONE = "onebar", TWO = "twobars", THREE = "bars", WIDE1 = "onebar", WIDE2 = "twobars" }
local LAYOUT_NAME = { ONE = "one bar", TWO = "two bars", THREE = "three bars", WIDE1 = "one long row", WIDE2 = "two long rows" }

local function SideBar(id)
	if InCombat() then return end
	local AB = Bartender4:GetModule("ActionBars", true)
	if not AB then return end
	local bar = AB.actionbars and AB.actionbars[id]
	if bar and bar.config and bar.config.enabled then AB:DisableBar(id) else AB:EnableBar(id) end
end

local menuDrop
local function MicroMenu(anchor)
	if not menuDrop then menuDrop = CreateFrame("Frame", "ShaggyDiabloMicroMenu", UIParent, "UIDropDownMenuTemplate") end
	local function item(text, func, disabled) return { text = text, func = func, notCheckable = true, disabled = disabled } end
	local low = UnitLevel("player") < 10
	EasyMenu({
		{ text = "Menu", isTitle = true, notCheckable = true },
		item(CHARACTER_BUTTON or "Character", function() ToggleCharacter("PaperDollFrame") end),
		item(SPELLBOOK_ABILITIES_BUTTON or "Spellbook", function() ToggleSpellBook(BOOKTYPE_SPELL) end),
		item(TALENTS_BUTTON or "Talents", function() ToggleTalentFrame() end, low),
		item(ACHIEVEMENT_BUTTON or "Achievements", function() ToggleAchievementFrame() end),
		item(QUESTLOG_BUTTON or "Quest Log", function() ToggleFrame(QuestLogFrame) end),
		item(SOCIAL_BUTTON or "Social", function() ToggleFriendsFrame() end),
		item(LFG_BUTTON or "Dungeon Finder", function() if ToggleLFDParentFrame then ToggleLFDParentFrame() end end, low),
		item(PLAYER_V_PLAYER or "Player vs. Player", function() TogglePVPFrame() end, low),
		item(WORLD_MAP or "World Map", function() ToggleFrame(WorldMapFrame) end),
		item(HELP_BUTTON or "Help", function() ToggleHelpFrame() end),
		item(MAINMENU_BUTTON or "Game Menu", function()
			if GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) else ShowUIPanel(GameMenuFrame) end
		end),
		item(CANCEL or "Cancel", function() end),
	}, menuDrop, anchor, 0, 0, "MENU")
end

-- every button the bar can show, in the order they are laid out
local MENU_BUTTONS = {
	{ key = "bag", icon = "bag", name = "Bags", desc = "Open or close all your bags",
		click = function() if ToggleAllBags then ToggleAllBags() else OpenAllBags() end end },
	{ key = "character", icon = "character", name = "Character", desc = "Character sheet",
		click = function() ToggleCharacter("PaperDollFrame") end },
	{ key = "pets", icon = "mount", name = "Pets & Mounts", desc = "Your companions and mounts",
		click = function() ToggleCharacter("PetPaperDollFrame") end },
	{ key = "spellbook", icon = "spellbook", name = "Spellbook", desc = "Spellbook and abilities",
		click = function() ToggleSpellBook(BOOKTYPE_SPELL) end },
	{ key = "talents", icon = "talents", name = "Talents", desc = "Talents and glyphs",
		click = function() if UnitLevel("player") >= 10 then ToggleTalentFrame() end end },
	{ key = "achievements", icon = "achievements", name = "Achievements", desc = "Achievements and statistics",
		click = function() ToggleAchievementFrame() end },
	{ key = "questlog", icon = "questlog", name = "Quest Log", desc = "Your quests",
		click = function() ToggleFrame(QuestLogFrame) end },
	{ key = "social", icon = "group", name = "Social", desc = "Friends, who and chat channels",
		click = function() ToggleFriendsFrame(1) end },
	{ key = "guild", icon = "guild", name = "Guild", desc = "Your guild roster",
		click = function() ToggleFriendsFrame(3) end },
	{ key = "raid", icon = "raid", name = "Raid", desc = "Raid window",
		click = function() ToggleFriendsFrame(5) end },
	{ key = "lfg", icon = "encounterjournal", name = "Dungeon Finder", desc = "Look for a dungeon group",
		click = function() if ToggleLFDParentFrame then ToggleLFDParentFrame() end end },
	{ key = "pvp", icon = function() local f = UnitFactionGroup("player") return (f == "Horde" and "horde") or (f == "Alliance" and "alliance") or "neutral" end,
		name = "Player vs. Player", desc = "Honor, arena teams and battlegrounds",
		click = function() TogglePVPFrame() end },
	{ key = "worldmap", icon = "worldmap", name = "World Map", desc = "The world map",
		click = function() ToggleFrame(WorldMapFrame) end },
	{ key = "mail", icon = "mail", name = "Calendar", desc = "Events and holidays (mail icon from the DiabolicUI set)",
		click = function() if Calendar_Toggle then Calendar_Toggle() else LoadAddOn("Blizzard_Calendar") if Calendar_Toggle then Calendar_Toggle() end end end },
	{ key = "chat", icon = "chat", name = "Chat", desc = "Start typing in chat",
		click = function() ChatFrame_OpenChat("") end },
	{ key = "help", icon = "bug", name = "Help", desc = "Customer support and bug reports",
		click = function() ToggleHelpFrame() end },
	{ key = "options", icon = "cog", name = "Interface Options", desc = "The game's interface and addon settings",
		click = function() if InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) else ShowUIPanel(InterfaceOptionsFrame) end end },
	{ key = "bartender", icon = "cogs", name = "Action bar settings", desc = "Bartender4 settings (Diablo Art Bar, orbs, layouts, this bar)",
		click = function() if Bartender4.ChatCommand then Bartender4:ChatCommand("") end end },
	{ key = "lock", icon = function() return Bartender4.Locked and "locked" or "unlocked" end,
		name = "Lock / unlock bars", desc = "Unlock to move the bars, lock when done",
		click = function() if not InCombat() then Bartender4:ToggleLock() end end },
	{ key = "layout", icon = function() local a = DiabloArt() return LAYOUT_ICON[a and a.db.profile.layout or "ONE"] or "bars" end,
		name = "Diablo art layout", desc = function() local a = DiabloArt() return "Switch the Diablo Art Bar to the next layout (now: " .. (LAYOUT_NAME[a and a.db.profile.layout or "ONE"] or "?") .. ")" end,
		click = function()
			local a = DiabloArt()
			if not a or InCombat() then return end
			if not a:IsEnabled() then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Bartender4|r: turn on the Diablo Art Bar first.") return end
			a.db.profile.layout = LAYOUT_CYCLE[a.db.profile.layout] or "ONE"
			a:ApplyConfig()
			a:FitActionBars()
		end },
	{ key = "sidebar1", icon = "onesidebar", name = "Side bar 1", desc = "Show or hide action bar 4",
		click = function() SideBar(4) end },
	{ key = "sidebar2", icon = "twosidebars", name = "Side bar 2", desc = "Show or hide action bar 5",
		click = function() SideBar(5) end },
	{ key = "mainmenu", icon = "mainmenu", name = "Menu", desc = "A list of all the game windows and the game menu",
		click = function(self) MicroMenu(self) end },
}
-- not used: "store" (no in-game shop in 3.3.5) and "empty"

local menuDefaults = { profile = Bartender4:Merge({
	enabled = false,
	hideBartenderMenus = false,
	perRow = 12,
	buttons = { bag = true, mainmenu = true, bartender = true },
}, Bartender4.Bar.defaults) }

local MenuMod = Bartender4:NewModule("DiabloMenu")
local MenuBar = setmetatable({}, { __index = Bar })

function MenuMod:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("DiabloMenu", menuDefaults)
	self:SetEnabledState(self.db.profile.enabled)
end

local function IconOf(def) return type(def.icon) == "function" and def.icon() or def.icon end

local function NewButton(bar, def)
	local b = CreateFrame("Button", "BT4DiabloMenu_" .. def.key, bar)
	b:SetWidth(BTN_W) b:SetHeight(BTN_H)
	b:RegisterForClicks("AnyUp")
	b.def = def
	b.art = b:CreateTexture(nil, "BORDER")
	b.art:SetWidth(128) b.art:SetHeight(128)
	b.art:SetPoint("TOPLEFT", -34, 37)
	b.art:SetTexture(TEX .. "DiabolicUI_UIButton_61x55_Normal")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetWidth(40) b.icon:SetHeight(40)
	b.icon:SetPoint("CENTER")
	b.icon:SetTexture(ICONS)
	b.icon:SetAlpha(.8)
	function b:Refresh() self.icon:SetTexCoord(unpack(ICON_COORDS[IconOf(self.def)] or ICON_COORDS.empty)) end
	b:Refresh()
	b:SetScript("OnMouseDown", function(self)
		self.art:SetTexture(TEX .. "DiabolicUI_UIButton_61x55_Pushed")
		self.icon:ClearAllPoints() self.icon:SetPoint("CENTER", 0, -4)
	end)
	b:SetScript("OnMouseUp", function(self)
		self.art:SetTexture(TEX .. "DiabolicUI_UIButton_61x55_Normal")
		self.icon:ClearAllPoints() self.icon:SetPoint("CENTER")
	end)
	b:SetScript("OnEnter", function(self)
		self.icon:SetAlpha(1)
		self:Refresh()
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:AddLine(def.name)
		local d = type(def.desc) == "function" and def.desc() or def.desc
		if d then GameTooltip:AddLine(d, 1, 1, 1, true) end
		if self.freeSlots then GameTooltip:AddLine("Free bag slots: " .. self.freeSlots, 1, .82, 0) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(self) self.icon:SetAlpha(.8) GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self, mouse)
		def.click(self, mouse)
		self:Refresh()
	end)
	if def.key == "bag" then
		-- ShaggyAIO: free bag slots on the bag button (normal bags only - profession bags don't count)
		b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
		b.count:SetPoint("BOTTOMRIGHT", -6, 6)
		local font, size = b.count:GetFont()
		if font then b.count:SetFont(font, size, "OUTLINE") end
		local function Update()
			local free = 0
			for bag = 0, NUM_BAG_SLOTS or 4 do
				local n, bagType = GetContainerNumFreeSlots(bag)
				if n and (bagType == 0 or bagType == nil) then free = free + n end
			end
			b.freeSlots = free
			b.count:SetText(free)
			if free == 0 then b.count:SetTextColor(1, .15, .15)
			elseif free <= 5 then b.count:SetTextColor(1, .82, 0)
			else b.count:SetTextColor(1, 1, 1) end
		end
		local ev = CreateFrame("Frame", nil, b)
		ev:RegisterEvent("BAG_UPDATE")
		ev:RegisterEvent("PLAYER_ENTERING_WORLD")
		ev:SetScript("OnEvent", Update)
		b:HookScript("OnShow", Update)
		Update()
	end
	return b
end

function MenuMod:OnEnable()
	if not self.bar then
		local bar = setmetatable(Bartender4.Bar:Create("DiabloMenu", self.db.profile, "Diablo Menu"), { __index = MenuBar })
		self.bar = bar
		bar.menuButtons = {}
		for _, def in ipairs(MENU_BUTTONS) do bar.menuButtons[#bar.menuButtons + 1] = NewButton(bar, def) end
	end
	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()
end

function MenuMod:ToggleOptions()
	if self.options then self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions end
end

function MenuMod:OnDisable()
	if self.bar then self.bar:Disable() end
end

function MenuMod:HideBartenderMenus(hide)
	for _, name in ipairs({ "BagBar", "MicroMenu" }) do
		local m = Bartender4:GetModule(name, true)
		if m and m.db then
			if hide and m:IsEnabled() then m.db.profile.enabled = false; m:Disable()
			elseif not hide and not m:IsEnabled() then m.db.profile.enabled = true; m:Enable() end
		end
	end
end

function MenuMod:ApplyConfig()
	if not self.bar then return end
	self.bar:ApplyConfig()
end

-- lay out the chosen buttons, right-aligned rows (the bar keeps its bottom-right corner)
function MenuBar:Layout()
	local c = MenuMod.db.profile
	local shown = {}
	for _, b in ipairs(self.menuButtons) do
		if c.buttons[b.def.key] then shown[#shown + 1] = b else b:Hide() end
	end
	local n = math.max(#shown, 1)
	local perRow = math.max(1, math.min(c.perRow or 12, n))
	local rows = math.ceil(n / perRow)
	local w, h = perRow * BTN_W + (perRow - 1) * BTN_PAD, rows * BTN_H + (rows - 1) * 10
	for i, b in ipairs(shown) do
		local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
		b:ClearAllPoints()
		-- a Bartender bar is a 1x1 frame at the top-left corner of its overlay, so lay out from there downwards
		b:SetPoint("TOPLEFT", self, "TOPLEFT", col * (BTN_W + BTN_PAD), -(rows - 1 - row) * (BTN_H + 10))
		b:Refresh()
		b:Show()
	end
	return w, h
end

function MenuBar:ApplyConfig()
	local c = MenuMod.db.profile
	Bar.ApplyConfig(self, c)
	local w, h = self:Layout()
	-- keep the bottom-right corner where it was when the size changes
	if self.menuW and (self.menuW ~= w or self.menuH ~= h) and self:GetLeft() then
		local left, top = self:GetLeft(), self:GetTop()
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + self.menuW - w, top - self.menuH + h)
		self:SavePosition()
	end
	self.menuW, self.menuH = w, h
	self:SetSize(w, h)
	if not c.position.x then
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", -w - 20, h + 30)
	end
end

MenuBar.ClickThroughSupport = false
function MenuBar:ControlClickThrough() end

function MenuMod:SetupOptions()
	if not self.options then
		local enabled = {
			type = "toggle", order = 1, name = "Enabled",
			desc = "Show DiabolicUI's big menu buttons",
			get = function() return self.db.profile.enabled end, set = "ToggleModule", handler = self,
		}
		local buttons = {
			type = "group", name = "Buttons", order = 2,
			args = {
				desc = { type = "description", order = 0, name = "Tick the buttons you want on the bar. They are laid out in this order." },
				all = { type = "execute", order = 1, name = "All", width = "half",
					func = function() for _, d in ipairs(MENU_BUTTONS) do self.db.profile.buttons[d.key] = true end MenuMod:ApplyConfig() end },
				none = { type = "execute", order = 2, name = "None", width = "half",
					func = function() for _, d in ipairs(MENU_BUTTONS) do self.db.profile.buttons[d.key] = false end MenuMod:ApplyConfig() end },
			},
		}
		for i, d in ipairs(MENU_BUTTONS) do
			local key = d.key
			buttons.args[key] = {
				type = "toggle", order = 10 + i, name = d.name,
				desc = type(d.desc) == "string" and d.desc or nil,
				get = function() return self.db.profile.buttons[key] end,
				set = function(info, val) self.db.profile.buttons[key] = val; MenuMod:ApplyConfig() end,
			}
		end
		self.optionstable = {
			general = {
				type = "group", name = "General Settings", cmdInline = true, order = 1,
				args = {
					enabled = enabled,
					scale = { type = "range", order = 4, name = "Scale", desc = "Size of the menu buttons",
						min = .4, max = 2, step = .01, bigStep = .05, isPercent = true,
						get = function() return MenuMod.bar and MenuMod.bar:GetConfigScale() or 1 end,
						set = function(info, val) if MenuMod.bar then MenuMod.bar:SetConfigScale(val) end end },
					perRow = { type = "range", order = 5, name = "Buttons per row", min = 1, max = 23, step = 1,
						get = function() return self.db.profile.perRow end,
						set = function(info, val) self.db.profile.perRow = val; MenuMod:ApplyConfig() end },
					hideBartenderMenus = { type = "toggle", order = 10, name = "Hide Bartender bag bar and micro menu",
						desc = "These buttons do the same job, so the small bag bar and micro menu can go",
						get = function() return self.db.profile.hideBartenderMenus end,
						set = function(info, val) self.db.profile.hideBartenderMenus = val; MenuMod:HideBartenderMenus(val) end },
					note = { type = "description", order = 20,
						name = "Pick the buttons on the Buttons tab. Unlock Bartender (/bt unlock) to move the bar." },
				},
			},
			buttons = buttons,
			-- the standard Bartender "Positioning" tab: anchor, exact X / Y, centre buttons, reset
			position = Bartender4.Bar.prototype:GetOptionObject().table.position,
		}
		self.disabledoptions = { general = { type = "group", name = "General Settings", cmdInline = true, order = 1, args = { enabled = enabled } } }
		self.options = { order = 105, type = "group", name = "Diablo Menu", desc = "Diablo-style menu buttons (DiabolicUI artwork)", childGroups = "tab" }
		Bartender4:RegisterBarOptions("DiabloMenu", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions
end

