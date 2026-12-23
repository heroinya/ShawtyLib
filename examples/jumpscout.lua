-- shoots with the scout only at the top of the jump, where it is accurate
local shawtylib = loadstring(game:HttpGet("https://raw.githubusercontent.com/heroinya/ShawtyLib/main/ShawtyLib.lua"))()

shawtylib.on("tick", function()
	local me = shawtylib.me()
	if me.weapon ~= "scout" or me.on_ground then
		shawtylib.hitchance(nil) -- back to the menu
	elseif shawtylib.time_to_peak() > 0 then
		shawtylib.hitchance(95) -- on the way up: wait
	else
		shawtylib.hitchance(50)
	end
end)
