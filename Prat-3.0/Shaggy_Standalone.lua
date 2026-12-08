-- ShaggyAIO repack: Shaggy_NS gives this addon its own private table (it used to share one folder with the pack).
if not Shaggy_NS then
	local spaces = {}
	function Shaggy_NS(key)
		local t = spaces[key]
		if not t then t = {} spaces[key] = t end
		return t
	end
end
