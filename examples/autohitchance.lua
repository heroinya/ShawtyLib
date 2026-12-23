-- asks for 80% of what the gun can do from this distance
local shawtylib = loadstring(game:HttpGet("https://raw.githubusercontent.com/heroinya/ShawtyLib/main/ShawtyLib.lua"))()

shawtylib.on("tick", function()
	local target = shawtylib.target()
	local best = target and shawtylib.hit_chance(target.distance, "head", { speed = 0, on_ground = true })
	shawtylib.hitchance(best and math.max(35, math.floor(best * 0.8)) or nil)
end)
