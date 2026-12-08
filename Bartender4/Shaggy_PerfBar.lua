--[[
	Performance Bar for Bartender4 (ChromieAIO / !Shaggy_Core) - new code by Shaggy.
	A small movable bar with your frame rate and latency, coloured green / yellow / red.
	Hover it for bandwidth and memory. Move it like any Bartender bar (/bt unlock).
	The Diablo look uses DiabolicUI's font and tooltip border by Lars Norberg (Goldpaw), MIT License.
]]

local MEDIA = [[Interface\AddOns\Bartender4\DiabolicUI\media\]]
local Bar = Bartender4.Bar.prototype
local floor, max = math.floor, math.max

local DIABLO_FONT = MEDIA .. [[fonts\ExocetBlizzardMedium.ttf]]
local DIABLO_EDGE = MEDIA .. [[textures\DiabolicUI_Tooltip_Small]]

local defaults = { profile = Bartender4:Merge({
	enabled = true,
	fps = true,
	latency = true,
	colour = true,
	diablo = true,
	background = true,
	fontSize = 13,
	interval = 1,
}, Bartender4.Bar.defaults) }

local PerfMod = Bartender4:NewModule("ShaggyPerf")
local PerfBar = setmetatable({}, { __index = Bar })

function PerfMod:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("ShaggyPerf", defaults)
	self:SetEnabledState(self.db.profile.enabled)
end

-- green / yellow / red as hex, for the numbers
local function FpsColour(v)
	if v >= 50 then return "33ff33" elseif v >= 25 then return "ffd100" end
	return "ff3333"
end
local function MsColour(v)
	if v < 150 then return "33ff33" elseif v < 350 then return "ffd100" end
	return "ff3333"
end

function PerfMod:OnEnable()
	if not self.bar then
		local bar = setmetatable(Bartender4.Bar:Create("ShaggyPerf", self.db.profile, "Performance"), { __index = PerfBar })
		self.bar = bar

		local f = CreateFrame("Frame", "BT4ShaggyPerfFrame", bar)
		f:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
		f:EnableMouse(true)
		bar.box = f
		bar.text = f:CreateFontString(nil, "OVERLAY")
		bar.text:SetPoint("CENTER", f, "CENTER", 0, 0)

		f:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine("Performance")
			local down, up, lag = GetNetStats()
			GameTooltip:AddDoubleLine("Frame rate", ("%.0f fps"):format(GetFramerate()), 1, 1, 1, 1, 1, 1)
			GameTooltip:AddDoubleLine("Latency", ("%d ms"):format(lag or 0), 1, 1, 1, 1, 1, 1)
			GameTooltip:AddDoubleLine("Download", ("%.2f KB/s"):format(down or 0), 1, 1, 1, 1, 1, 1)
			GameTooltip:AddDoubleLine("Upload", ("%.2f KB/s"):format(up or 0), 1, 1, 1, 1, 1, 1)
			UpdateAddOnMemoryUsage()
			local total = 0
			for i = 1, GetNumAddOns() do total = total + (GetAddOnMemoryUsage(i) or 0) end
			GameTooltip:AddDoubleLine("Addon memory", ("%.1f MB"):format(total / 1024), 1, 1, 1, 1, 1, 1)
			GameTooltip:Show()
		end)
		f:SetScript("OnLeave", function() GameTooltip:Hide() end)

		local elapsed = 0
		f:SetScript("OnUpdate", function(_, e)
			elapsed = elapsed + e
			if elapsed < PerfMod.db.profile.interval then return end
			elapsed = 0
			PerfMod:Update()
		end)
	end
	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()
end

function PerfMod:OnDisable()
	if self.bar then self.bar:Disable() end
end

function PerfMod:ToggleOptions()
	if self.options then self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions end
end

function PerfMod:Update()
	local bar, c = self.bar, self.db.profile
	if not bar then return end
	local parts = {}
	if c.fps then
		local v = floor(GetFramerate() + .5)
		parts[#parts + 1] = (c.colour and ("|cff" .. FpsColour(v)) or "") .. v .. (c.colour and "|r" or "") .. " fps"
	end
	if c.latency then
		local v = select(3, GetNetStats()) or 0
		parts[#parts + 1] = (c.colour and ("|cff" .. MsColour(v)) or "") .. v .. (c.colour and "|r" or "") .. " ms"
	end
	if #parts == 0 then parts[1] = "fps / ms" end
	bar.text:SetText(table.concat(parts, "   "))
	-- size the box (and the Bartender bar) to the text; only grow, so it doesn't wobble as numbers change
	local w = max(bar.box.minW or 0, floor(bar.text:GetStringWidth() + (c.background and 28 or 8)))
	local h = floor(c.fontSize + (c.background and 16 or 6))
	if w ~= bar.box:GetWidth() or h ~= bar.box:GetHeight() then
		bar.box.minW = w
		bar.box:SetWidth(w) bar.box:SetHeight(h)
		bar:SetSize(w, h)
	end
end

function PerfMod:ApplyConfig()
	if not self.bar then return end
	local bar, c = self.bar, self.db.profile
	bar:ApplyConfig()
	local font = c.diablo and DIABLO_FONT or STANDARD_TEXT_FONT
	bar.text:SetFont(font, c.fontSize, "OUTLINE")
	bar.text:SetShadowOffset(1, -1)
	bar.text:SetShadowColor(0, 0, 0, .75)
	bar.text:SetTextColor(1, .82, 0)
	if c.background then
		bar.box:SetBackdrop({
			bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
			edgeFile = c.diablo and DIABLO_EDGE or [[Interface\Tooltips\UI-Tooltip-Border]],
			tile = true, tileSize = 16, edgeSize = c.diablo and 24 or 14,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		bar.box:SetBackdropColor(0, 0, 0, .75)
		bar.box:SetBackdropBorderColor(1, 1, 1, 1)
	else
		bar.box:SetBackdrop(nil)
	end
	bar.box.minW = nil
	self:Update()
end

function PerfBar:ApplyConfig()
	local c = PerfMod.db.profile
	Bar.ApplyConfig(self, c)
	if not c.position.x then
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", -180, 40)
	end
end

PerfBar.ClickThroughSupport = false
function PerfBar:ControlClickThrough() end

function PerfMod:SetupOptions()
	if not self.options then
		local function set(key) return function(info, val) self.db.profile[key] = val; PerfMod:ApplyConfig() end end
		local function get(key) return function() return self.db.profile[key] end end
		local enabled = {
			type = "toggle", order = 1, name = "Enabled",
			desc = "Show a small bar with your frame rate and latency",
			get = get("enabled"), set = "ToggleModule", handler = self,
		}
		self.optionstable = {
			general = {
				type = "group", name = "General Settings", cmdInline = true, order = 1,
				args = {
					enabled = enabled,
					scale = { type = "range", order = 4, name = "Scale",
						min = .5, max = 2, step = .01, bigStep = .05, isPercent = true,
						get = function() return PerfMod.bar and PerfMod.bar:GetConfigScale() or 1 end,
						set = function(info, val) if PerfMod.bar then PerfMod.bar:SetConfigScale(val) end end },
					fontSize = { type = "range", order = 5, name = "Text size", min = 8, max = 24, step = 1,
						get = get("fontSize"), set = set("fontSize") },
					fps = { type = "toggle", order = 10, name = "Frame rate (fps)", get = get("fps"), set = set("fps") },
					latency = { type = "toggle", order = 11, name = "Latency (ms)", get = get("latency"), set = set("latency") },
					colour = { type = "toggle", order = 12, name = "Colour the numbers",
						desc = "Green is good, yellow is so-so, red is bad", get = get("colour"), set = set("colour") },
					diablo = { type = "toggle", order = 13, name = "Diablo look", desc = "DiabolicUI font and border",
						get = get("diablo"), set = set("diablo") },
					background = { type = "toggle", order = 14, name = "Background and border",
						get = get("background"), set = set("background") },
					interval = { type = "range", order = 20, name = "Update every (seconds)", min = .5, max = 5, step = .5,
						get = get("interval"), set = set("interval") },
					note = { type = "description", order = 30,
						name = "Hover the bar for bandwidth and addon memory. Unlock Bartender (/bt unlock) to move it." },
				},
			},
			-- the standard Bartender "Positioning" tab: anchor, exact X / Y, centre buttons, reset
			position = Bartender4.Bar.prototype:GetOptionObject().table.position,
		}
		self.disabledoptions = { general = { type = "group", name = "General Settings", cmdInline = true, order = 1, args = { enabled = enabled } } }
		self.options = { order = 106, type = "group", name = "Performance (fps / ms)", desc = "Frame rate and latency counter", childGroups = "tab" }
		Bartender4:RegisterBarOptions("ShaggyPerf", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionstable or self.disabledoptions
end

