--[[ BEGIN STANDARD HEADER ]]--

-- Imports
local _G = _G
local SVC_NAMESPACE = SVC_NAMESPACE

-- Isolate the environment
setfenv(1, SVC_NAMESPACE)

--[[ END STANDARD HEADER ]]--

-- Shaggy_Chat: Prat now lives in a subfolder, so the old auto-detect would find "Prat-3.0" only.
FolderLocation = "Prat-3.0" -- was: _G.debugstack():match("ns\\(.-)\\")


