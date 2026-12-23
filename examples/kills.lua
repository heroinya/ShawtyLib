-- counts your kills and shows the last one
local shawtylib = loadstring(game:HttpGet("https://raw.githubusercontent.com/heroinya/ShawtyLib/main/ShawtyLib.lua"))()

local kills, last = shawtylib.load("kills", 0), nil

shawtylib.on("kill", function(enemy, info)
	kills = kills + 1
	last = enemy.name .. (info.headshot and " (head)" or "")
	shawtylib.save("kills", kills)
	shawtylib.notify("Killed " .. last)
end)

shawtylib.on("frame", function()
	shawtylib.text(20, 300, "Kills: " .. kills, "white", 16)
	if last then shawtylib.text(20, 320, "Last: " .. last, "gray", 14) end
end)
