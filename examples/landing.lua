-- a ring where every jumping enemy comes down, and your grenade's path while you hold one
local shawtylib = loadstring(game:HttpGet("https://raw.githubusercontent.com/heroinya/ShawtyLib/main/ShawtyLib.lua"))()

local landings, grenade = {}, nil

shawtylib.every(0.1, function()
	landings, grenade = {}, nil
	for _, enemy in ipairs(shawtylib.enemies()) do
		local at, seconds = shawtylib.landing(enemy)
		if at then landings[#landings + 1] = { at = at, seconds = seconds, name = enemy.name } end
	end
	local held = shawtylib.weapon()
	if held == "he" or held == "molotov" then grenade = shawtylib.grenade_path(held) end
end)

shawtylib.on("frame", function()
	for _, l in ipairs(landings) do
		shawtylib.ring3d(l.at, 1.3, "red", 2)
		shawtylib.text3d(l.at, string.format("%s %.1f", l.name, l.seconds), "red", 14)
	end
	if grenade then
		shawtylib.path3d(grenade.points, "orange", 2)
		shawtylib.ring3d(grenade.landing, 1, "orange", 2)
	end
end)
