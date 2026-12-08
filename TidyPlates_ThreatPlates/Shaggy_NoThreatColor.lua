-- ShaggyAIO (new code by Shaggy): "not on the threat list" for Threat Plates' tank colours.
-- 3.3.5 nameplates only glow when you have aggro or are close to it, so "low threat" and "not on the mob's threat
-- list at all" look the same - and tank mode paints both red. For every mob that has a unit ID right now (your target,
-- focus, mouseover, and your party/raid members' targets) WoW does say whether you're on its threat list.
-- Those mobs are matched to their nameplates (by GUID when Tidy Plates knows it, else by name) and a mob you're not
-- on the list of gets the "good" colour (DPS "low threat", green by default) instead of red.

local byGuid, byName = {}, {}
local known = {}   -- guid -> { on = on its threat list?, name = mob name, t = last seen }
local KEEP = 6     -- seconds a mob is remembered after nobody has it targeted any more
local units = { "target", "focus", "mouseover", "targettarget", "pettarget" }
for i = 1, 4 do units[#units + 1] = "party" .. i .. "target" end
for i = 1, 40 do units[#units + 1] = "raid" .. i .. "target" end

local function Scan()
	local now = GetTime()
	local raidN, partyN = GetNumRaidMembers(), GetNumPartyMembers()
	for _, u in ipairs(units) do
		local raid = tonumber(u:match("^raid(%d+)") or "")
		local p = tonumber(u:match("^party(%d+)") or "")
		if (not raid or raid <= raidN) and (not p or p <= partyN)
			and UnitExists(u) and UnitCanAttack("player", u) and not UnitIsDead(u) then
			local g = UnitGUID(u)
			if g then
				local k = known[g] or {}
				k.on = UnitThreatSituation("player", u) ~= nil
				k.name = UnitName(u)
				k.t = now
				known[g] = k
			end
		end
	end
	wipe(byGuid) wipe(byName)
	for g, k in pairs(known) do
		if now - k.t > KEEP then
			known[g] = nil
		else
			byGuid[g] = k.on
			local n = k.name
			if n then
				if byName[n] == nil then byName[n] = k.on elseif byName[n] ~= k.on then byName[n] = "mixed" end
			end
		end
	end
end

-- true when this nameplate's mob is known not to have you on its threat list
function Shaggy_TP_NoThreat(unit)
	if not unit or unit.threatSituation ~= "LOW" then return false end -- a glowing plate always has you on its list
	if unit.guid and byGuid[unit.guid] ~= nil then return byGuid[unit.guid] == false end
	return unit.name ~= nil and byName[unit.name] == false
end

-- rescan a few times a second in combat; repaint the plates only when the answer changed
local last, tick = "", 0
local f = CreateFrame("Frame")
f:SetScript("OnUpdate", function(_, elapsed)
	tick = tick + elapsed
	if tick < 0.3 then return end
	tick = 0
	if not InCombatLockdown() then
		if last ~= "" then wipe(known) wipe(byGuid) wipe(byName) last = "" end
		return
	end
	Scan()
	local sig = {}
	for g, on in pairs(byGuid) do if not on then sig[#sig + 1] = g end end
	table.sort(sig)
	local now = table.concat(sig, ",")
	if now ~= last then
		last = now
		if TidyPlates and TidyPlates.ForceUpdate then TidyPlates:ForceUpdate() end
	end
end)
