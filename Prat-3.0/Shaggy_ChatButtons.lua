-- ChromieAIO: keep the chat window's buttons (scroll up / down, chat menu bubble, friends button) on the chat
-- window while it is dragged around. Without this they stayed where they were until something (clicking the
-- up arrow) made Blizzard re-anchor them.
local function FixButtons(cf)
	if not cf or not cf.buttonFrame then return end
	if FCF_SetButtonSide then
		-- Blizzard's own placement: left or right of the window, whichever side it was on
		pcall(FCF_SetButtonSide, cf, cf.buttonSide or "left", true)
	else
		local bf = cf.buttonFrame
		bf:ClearAllPoints()
		bf:SetPoint("BOTTOMRIGHT", cf, "BOTTOMLEFT", -2, -3)
		bf:SetPoint("TOPRIGHT", cf, "TOPLEFT", -2, 3)
	end
end

local moving = {}
local watcher = CreateFrame("Frame")
watcher:Hide()
watcher:SetScript("OnUpdate", function(self)
	local any
	for cf in pairs(moving) do FixButtons(cf) any = true end
	if not any then self:Hide() end
end)

local function Hook(cf)
	if not cf or cf.shaggyButtonHook then return end
	cf.shaggyButtonHook = true
	hooksecurefunc(cf, "StartMoving", function(self) moving[self] = true watcher:Show() end)
	hooksecurefunc(cf, "StopMovingOrSizing", function(self)
		moving[self] = nil
		FixButtons(self)
		if FCF_UpdateButtonSide then pcall(FCF_UpdateButtonSide, self) end
	end)
end

for i = 1, NUM_CHAT_WINDOWS or 10 do Hook(_G["ChatFrame" .. i]) end
-- temporary windows (whispers popped out into their own window) are made later
if FCF_OpenTemporaryWindow then
	hooksecurefunc("FCF_OpenTemporaryWindow", function()
		for _, name in ipairs(CHAT_FRAMES or {}) do Hook(_G[name]) end
	end)
end
