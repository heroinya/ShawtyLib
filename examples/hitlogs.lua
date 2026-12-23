-- the last five shots in the corner of the screen
local shawtylib = loadstring(game:HttpGet("https://raw.githubusercontent.com/heroinya/ShawtyLib/main/ShawtyLib.lua"))()

local logs = {}

local function add(text, color)
	table.insert(logs, 1, { text = text, color = color, till = os.clock() + 5 })
	logs[6] = nil
end

shawtylib.on("hit", function(enemy, info)
	add("Hit " .. (enemy and enemy.name or "?") .. " in the " .. tostring(info.hitbox) .. " for " .. tostring(info.damage), "green")
end)

shawtylib.on("miss", function(enemy, info)
	add("Missed " .. (enemy and enemy.name or "?") .. ": " .. tostring(info.reason), "red")
end)

shawtylib.on("frame", function()
	local y = 300
	for _, log in ipairs(logs) do
		if os.clock() < log.till then
			shawtylib.text(20, y, log.text, log.color, 14)
			y = y + 18
		end
	end
end)
