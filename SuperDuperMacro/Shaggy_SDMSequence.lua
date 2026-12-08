-- ShaggyAIO: one-button sequences for Super Duper Macro (GSE-style stepping).
-- Idea from GnomeSequencer (semlar) and GSE - Gnome Sequencer Enhanced (TimothyLuke); this is a small rewrite for 3.3.5a.
--
-- Write it in any SDM button or floating macro. Each press runs the NEXT step:
--
--   #showtooltip            <- lines above #sequence stay on the button itself (icon, tooltip)
--   #sequence
--   #reset combat           <- optional: back to step 1 when combat ends
--   #reset [mod:shift]      <- optional: back to step 1 while these conditions are true
--   #reset 10               <- optional: back to step 1 if you haven't pressed it for 10 seconds
--   #gcd 1.5                <- optional: makes it mashable - presses within 1.5 s of the last step repeat that
--                              step instead of skipping ahead, so the order you wrote is kept
--   #pre                    <- optional: lines run on EVERY press, before the step
--   /startattack
--   #steps                  <- one line = one step
--   /cast Spell A
--   /cast Spell B
--   /cast Spell C
--   #loop 2                 <- optional: after the last step go back to step 2 (step 1 = opener)
--   #post                   <- optional: lines run on EVERY press, after the step
--   /use 13
--
-- WoW only lets one global-cooldown spell start per press and no addon can check cooldowns/procs in combat,
-- so a step that can't be cast is skipped over by simply pressing again - the sequence never gets stuck.

local MAXTEXT = 1023 -- longest macrotext a button can run

local SNIPPET = [=[
	local n = self:GetAttribute("sdmq_n") or 0
	if n < 1 then return end
	local i = self:GetAttribute("sdmq_i") or 1
	local now = GetTime and GetTime()
	local reset
	local r = self:GetAttribute("sdmq_reset")
	if r and SecureCmdOptionParse(r) then i = 1 reset = true end
	local idle = self:GetAttribute("sdmq_idle")
	if idle and now then
		local last = self:GetAttribute("sdmq_last")
		if last and now - last > idle then i = 1 reset = true end
		self:SetAttribute("sdmq_last", now)
	end
	local pre, post = self:GetAttribute("sdmq_pre") or "", self:GetAttribute("sdmq_post") or ""
	local gcd = self:GetAttribute("sdmq_gcd")
	if gcd and now and not reset then
		local adv, cur = self:GetAttribute("sdmq_adv"), self:GetAttribute("sdmq_cur")
		if adv and cur and now - adv < gcd then
			-- pressed again inside the global cooldown: run the same step again instead of skipping ahead
			self:SetAttribute("macrotext", pre .. (self:GetAttribute("sdmq_s" .. cur) or "") .. post)
			return
		end
	end
	if i > n then i = 1 end
	self:SetAttribute("macrotext", pre .. (self:GetAttribute("sdmq_s" .. i) or "") .. post)
	self:SetAttribute("sdmq_cur", i)
	if now then self:SetAttribute("sdmq_adv", now) end
	i = i + 1
	if i > n then i = self:GetAttribute("sdmq_loop") or 1 end
	self:SetAttribute("sdmq_i", i)
]=]

sdm_seqPending = sdm_seqPending or {}
local wrapped, combatReset, idleReset, lastPress = {}, {}, {}, {}
local header

local function Parse(text)
	local head, seq, sec, found = {}, { pre = {}, steps = {}, post = {} }, "steps", false
	for line in text:gmatch("[^\r\n]+") do
		local t = strtrim(line)
		local low = t:lower()
		if not found then
			if low == "#sequence" then found = true else head[#head + 1] = line end
		elseif low == "#pre" or low == "#steps" or low == "#post" then
			sec = low:sub(2)
		elseif low:match("^#gcd") then
			seq.gcd = tonumber(low:match("^#gcd%s+([%d%.]+)"))
		elseif low:match("^#loop") then
			seq.loop = tonumber(low:match("^#loop%s+(%d+)"))
		elseif low:match("^#reset") then
			local arg = t:match("^#%a+%s+(.+)$")
			if arg and arg:lower() == "combat" then
				seq.combat = true
			elseif arg and tonumber(arg) and tonumber(arg) > 0 then
				seq.idle = tonumber(arg)
			elseif arg and arg:find("^%[") then
				seq.reset = arg .. " reset"
			end
		elseif t ~= "" and t:sub(1, 2) ~= "--" then
			tinsert(seq[sec], t)
		end
	end
	if not found then return end
	return head, seq
end

-- runs out of combat only (sdm_DoOrQueue)
function sdm_BuildSequence(name)
	local d = sdm_seqPending[name]
	if not d then return end
	if not header then
		header = CreateFrame("Frame", "sdm_seqHeader", UIParent, "SecureHandlerBaseTemplate")
	end
	local f = _G[name] or CreateFrame("Button", name, nil, "SecureActionButtonTemplate")
	f:SetAttribute("type", "macro")
	f:SetAttribute("sdmq_pre", d.pre)
	f:SetAttribute("sdmq_post", d.post)
	for i, s in ipairs(d.steps) do f:SetAttribute("sdmq_s" .. i, s) end
	f:SetAttribute("sdmq_n", #d.steps)
	f:SetAttribute("sdmq_loop", d.loop)
	f:SetAttribute("sdmq_reset", d.reset)
	f:SetAttribute("sdmq_idle", d.idle)
	f:SetAttribute("sdmq_last", nil)
	f:SetAttribute("sdmq_gcd", d.gcd)
	f:SetAttribute("sdmq_adv", nil)
	f:SetAttribute("sdmq_cur", nil)
	f:SetAttribute("sdmq_i", 1)
	if not wrapped[name] then
		SecureHandlerWrapScript(f, "OnClick", header, SNIPPET)
		f:HookScript("OnClick", function() lastPress[name] = GetTime() end)
		wrapped[name] = true
	end
	combatReset[name] = d.combat
	idleReset[name] = d.idle
end

-- called from sdm_SetUpMacro: returns the text to use for the macro itself, or nil if it isn't a sequence
function sdm_SetUpSequence(mTab)
	local text = mTab.text or ""
	if not text:lower():find("#sequence", 1, true) then return end
	local head, seq = Parse(text)
	if not head then return end
	local name = "sdmSeq" .. mTab.ID
	local label = "SDM sequence \"" .. tostring(mTab.name) .. "\": "
	if #seq.steps == 0 then
		print(label .. "has no steps (put one /command per line under #sequence or #steps).")
		return
	end
	local pre = #seq.pre > 0 and (table.concat(seq.pre, "\n") .. "\n") or ""
	local post = #seq.post > 0 and ("\n" .. table.concat(seq.post, "\n")) or ""
	for i, s in ipairs(seq.steps) do
		local over = pre:len() + s:len() + post:len() - MAXTEXT
		if over > 0 then print(label .. "step " .. i .. " (with #pre/#post) is " .. over .. " characters too long.") end
	end
	local loop = seq.loop
	if loop and (loop < 1 or loop > #seq.steps) then
		print(label .. "#loop " .. loop .. " is not a step number (1-" .. #seq.steps .. "); using 1.")
		loop = nil
	end
	sdm_seqPending[name] = { pre = pre, post = post, steps = seq.steps, loop = loop or 1, reset = seq.reset, combat = seq.combat, idle = seq.idle, gcd = seq.gcd }
	sdm_DoOrQueue("sdm_BuildSequence(" .. sdm_Stringer(name) .. ")")
	head[#head + 1] = "/click " .. name
	return table.concat(head, "\n")
end

function sdm_SequenceHelp()
	print("|cFF4DDBFFSDM one-button sequences|r - in a button or floating macro write:")
	print("  #sequence  then one /command per line = one step per press")
	print("  optional:  #pre (every press, before)  #post (every press, after)")
	print("  #loop N (after the last step go back to step N)  #reset combat  #reset [mod:shift]  #reset 10 (seconds idle)")
	print("  #gcd 1.5 (mashable: presses within 1.5 s repeat the step instead of skipping it)")
	print("  lines above #sequence stay on the button (e.g. #showtooltip).")
end

-- idle reset, out of combat (the secure part above also does it in combat)
local tick = 0
local idleFrame = CreateFrame("Frame")
idleFrame:SetScript("OnUpdate", function(_, elapsed)
	tick = tick + elapsed
	if tick < 1 then return end
	tick = 0
	if InCombatLockdown() then return end
	local now = GetTime()
	for name, secs in pairs(idleReset) do
		local f, last = _G[name], lastPress[name]
		if f and last and now - last > secs and f:GetAttribute("sdmq_i") ~= 1 then
			f:SetAttribute("sdmq_i", 1)
			f:SetAttribute("sdmq_adv", nil)
			lastPress[name] = nil
		end
	end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function()
	for name, on in pairs(combatReset) do
		if on and _G[name] then _G[name]:SetAttribute("sdmq_i", 1) _G[name]:SetAttribute("sdmq_adv", nil) end
	end
end)
