-- ShawtyLib 1.0.1: a library for scripts of the penablox Lua window. How to use it: README.md
local VERSION = "1.0.1"

-- facts of the game (build v670)
local GAME = {
	tick = 1 / 64, gravity = 58.7, jump_speed = 20.958, run_speed = 20.044, max_bhop_speed = 29, max_desync = 84,
	jump_peak_speed = 1.31, -- slower than this up or down, a jump adds nothing to the spread
	grenade = { speed = 62, gravity = 23.48, drag = 0.04, radius = 0.35, he_fuse = 1.8, molotov_fuse = 2, inherit = 1.25 },
}
-- how far off a bullet can go, in radians: { without the scope, with it }
local GUNS = {
	scout = { stand = { 0.04, 0.0005 }, duck = { 0.02378, 0.000375 }, jump = { 0.005148, 0.005148 }, rise = 0.187848, move = 0.117, spread = { 0.000252, 0.000207 }, speed = { 15.962, 15.962 } },
	awp = { stand = { 0.12, 0.002 }, duck = { 0.0606, 0.0015 }, jump = { 0.13383, 0.13383 }, rise = 0.17286, move = 0.25, spread = { 0.0002, 0.0002 }, speed = { 13.88, 6.94 } },
	auto = { stand = { 0.0258, 0.0015 }, duck = { 0.01935, 0.001125 }, jump = { 0.15377, 0.15377 }, rise = 0.10769, move = 0.15048, spread = { 0.0003, 0.0003 }, speed = { 14.921, 8.328 } },
	deagle = { stand = { 0.003024, 0.003024 }, duck = { 0.0018, 0.0018 }, jump = { 0.036495, 0.334395 }, rise = 0.493938, move = 0.072, spread = { 0.0018, 0.0018 }, speed = { 15.962, 15.962 } },
	tec9 = { stand = { 0.0049, 0.00903 }, duck = { 0.00368, 0.00727 }, jump = { 0.07978, 0.07978 }, rise = 0.07117, move = 0.00381, spread = { 0.002, 0.0018 }, speed = { 16.656, 16.656 } },
	r8 = { stand = { 0.0015, 0.0015 }, duck = { 0.001, 0.001 }, jump = { 0.08, 0.08 }, rise = 0.12, move = 0.004, spread = { 0.0005, 0.0005 }, speed = { 15.2, 15.2 } },
}
local GUN_WORDS = { { "scout", "scout" }, { "ssg", "scout" }, { "awp", "awp" }, { "g3sg1", "auto" }, { "scar", "auto" }, { "deagle", "deagle" },
	{ "desert", "deagle" }, { "tec", "tec9" }, { "r8", "r8" }, { "revolver", "r8" }, { "molotov", "molotov" }, { "he grenade", "he" }, { "hegrenade", "he" },
	{ "zeus", "zeus" }, { "taser", "zeus" }, { "c4", "c4" }, { "knife", "knife" }, { "karambit", "knife" }, { "butterfly", "knife" } }
local COLORS = {
	white = Color3.fromRGB(255, 255, 255), black = Color3.fromRGB(0, 0, 0), red = Color3.fromRGB(235, 70, 70), green = Color3.fromRGB(90, 220, 120),
	blue = Color3.fromRGB(80, 160, 245), yellow = Color3.fromRGB(245, 210, 80), purple = Color3.fromRGB(160, 100, 245), pink = Color3.fromRGB(235, 100, 200),
	orange = Color3.fromRGB(245, 150, 60), gray = Color3.fromRGB(150, 155, 165),
}

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function round(v) return math.floor(v + 0.5) end

-- the value of a call into the game, nil when the function is missing or fails
local function ask(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(fn, ...)
	if ok then return a, b, c, d end
	return nil
end

local function kindOf(name)
	local low = string.lower(tostring(name or ""))
	if low == "he" then return "he" end
	for _, word in ipairs(GUN_WORDS) do
		if string.find(low, word[1], 1, true) then return word[2] end
	end
	return "other"
end

local function new()
	local shawtylib = { version = VERSION, game = GAME, colors = COLORS }
	local closed = false
	local handlers, hooked = {}, {}
	local complained = {}

	local function complain(where, err)
		if complained[where] then return end
		complained[where] = true
		print("[ShawtyLib] " .. where .. ": " .. tostring(err))
	end

	local function clock() return os.clock() end

	-- ---------------------------------------------------------------- events
	local function fire(event, a, b, c)
		local list = handlers[event]
		if not list then return end
		for i = #list, 1, -1 do
			local h = list[i]
			if h.dead then
				table.remove(list, i)
			else
				local ok, err = pcall(h.fn, a, b, c)
				if not ok then complain("error in your '" .. event .. "' handler", err) end
			end
		end
	end

	local function listened(event) return handlers[event] ~= nil and #handlers[event] > 0 end

	local function hook(event, fn)
		if hooked[event] then return end
		hooked[event] = true
		client.set_event_callback(event, function(a, b, c)
			if not closed then fn(a, b, c) end
		end)
	end

	-- own events; every other name goes to the game as it is
	local OWN = { tick = true, frame = true, kill = true, hit = true, miss = true, death = true, round = true, unload = true }

	function shawtylib.on(event, fn)
		if type(event) ~= "string" or type(fn) ~= "function" then error("shawtylib.on(event, function): wrong arguments", 2) end
		handlers[event] = handlers[event] or {}
		local h = { fn = fn, dead = false }
		table.insert(handlers[event], 1, h) -- called from the end of the list: the first one added runs first
		if not OWN[event] then hook(event, function(a, b, c) fire(event, a, b, c) end) end
		return function() h.dead = true end
	end

	-- ---------------------------------------------------------------- players
	local Enemy = {}
	Enemy.__index = Enemy

	-- a hitbox: "head", "chest", "pelvis", "left_arm", "right_arm", "left_leg", "right_leg"
	function Enemy:part(name) return ask(entity.get_player_hitbox_position, self.player, name) end
	function Enemy:head() return self:part("head") end
	function Enemy:alive() return ask(entity.is_alive, self.player) == true end

	-- nothing between your eyes and the head (or another part)
	function Enemy:visible(part)
		local from, to = shawtylib.eye(), self:part(part or "head")
		if not (from and to) then return false end
		local fraction, who = ask(trace.line, from, to)
		return fraction ~= nil and (fraction >= 0.97 or who == self.player or (who ~= nil and who == self.slot))
	end

	local known = {} -- slot and name -> the last snapshot
	local list, listedAt = {}, -10

	function shawtylib.eye() return ask(client.eye_position) end

	function shawtylib.enemies()
		local now = clock()
		if now >= listedAt and now - listedAt < 0.01 then return list end
		list, listedAt = {}, now
		local mine = ask(entity.get_player_position, ask(entity.get_local_player))
		for _, player in ipairs(ask(entity.get_enemies) or {}) do
			if ask(entity.is_alive, player) then
				local info = ask(entity.get_info, player) or {}
				local slot = ask(entity.get_player_slot, player)
				local at = info.position or ask(entity.get_player_position, player)
				local e = setmetatable({
					player = player, slot = slot, name = info.name or ask(entity.get_player_name, player) or player.Name, health = info.health or ask(entity.get_player_health, player) or 100,
					armor = info.armor or 0, position = at, velocity = info.velocity or Vector3.new(0, 0, 0), speed = info.speed or 0, yaw = info.yaw or 0,
					weapon = kindOf(info.weapon_name or info.weapon), in_air = info.is_in_air == true, crouching = info.is_crouching == true,
					scoped = info.is_scoped == true, distance = mine and at and (at - mine).Magnitude or 0,
				}, Enemy)
				list[#list + 1] = e
				if slot then known[slot] = e end
				if e.name then known[e.name] = e end
			end
		end
		return list
	end

	function shawtylib.nearest()
		local best = nil
		for _, e in ipairs(shawtylib.enemies()) do
			if not best or e.distance < best.distance then best = e end
		end
		return best
	end

	-- the enemy closest to the crosshair and how many pixels away
	function shawtylib.at_crosshair()
		local w, h = shawtylib.screen()
		local best, off = nil, math.huge
		for _, e in ipairs(shawtylib.enemies()) do
			local head = e:head()
			local x, y = nil, nil
			if head then x, y = shawtylib.to_screen(head) end
			if x then
				local d = math.sqrt((x - w / 2) ^ 2 + (y - h / 2) ^ 2)
				if d < off then best, off = e, d end
			end
		end
		return best, best and off or nil
	end

	local function isMe(who)
		if who == nil then return false end
		local me = ask(entity.get_local_player)
		if not me then return false end
		if who == me then return true end
		if type(who) == "string" then return who == me.Name end
		if type(who) == "number" then return who == ask(entity.get_player_slot, me) or who == me.UserId end
		local ok, same = pcall(function() return who.Name == me.Name end)
		return ok and same
	end

	-- the last snapshot of somebody, in whatever form the game names them
	local function find(who)
		if who == nil then return nil end
		if known[who] then return known[who] end
		local slot = ask(entity.get_player_slot, who)
		if slot and known[slot] then return known[slot] end
		local ok, name = pcall(function() return who.Name end)
		return ok and name and known[name] or nil
	end

	function shawtylib.me()
		local player = ask(entity.get_local_player)
		local v = ask(movement.get_velocity) or Vector3.new(0, 0, 0)
		return {
			player = player, alive = player ~= nil and ask(entity.is_alive, player) == true, health = player and ask(entity.get_player_health, player) or 0,
			position = player and ask(entity.get_player_position, player), velocity = v, speed = math.sqrt(v.X * v.X + v.Z * v.Z),
			on_ground = ask(movement.is_grounded) ~= false, crouching = ask(movement.is_ducking) == true, weapon = shawtylib.weapon(), scoped = shawtylib.scoped(),
		}
	end

	-- "scout", "awp", "auto", "deagle", "tec9", "r8", "he", "molotov", "knife", "zeus", "c4" or "other"
	function shawtylib.weapon()
		local w = ask(weapon.get_active) or ask(client.get_weapon)
		if type(w) ~= "table" then return "other" end
		local kind = kindOf(w.id)
		return kind ~= "other" and kind or kindOf(w.name)
	end

	function shawtylib.scoped() return (tonumber(ask(weapon.get_scope_level)) or 0) > 0 end

	-- the ragebot's target. The game runs a whole ragebot search to answer, so it is asked four times a second at most
	local target, targetAt = nil, -10
	function shawtylib.target()
		local now = clock()
		if now >= targetAt and now - targetAt < 0.25 then return target end
		targetAt = now
		local t = ask(rage.get_target)
		target = nil
		if type(t) == "table" and (t.player ~= nil or t.slot ~= nil) then
			shawtylib.enemies()
			target = find(t.slot) or find(t.player)
		end
		return target
	end

	-- ---------------------------------------------------------------- calculations
	function shawtylib.no_spread()
		local srv = ask(client.get_server_info)
		return type(srv) == "table" and srv.nospread == true
	end

	-- in the air and at the top of the jump: the three ticks when a scout is accurate
	function shawtylib.jump_peak()
		local v = ask(movement.get_velocity)
		return v ~= nil and ask(movement.is_grounded) == false and math.abs(v.Y) <= GAME.jump_peak_speed
	end

	-- seconds until the top of your jump: 0 at the top and after it, nil on the ground
	function shawtylib.time_to_peak()
		local v = ask(movement.get_velocity)
		if not v or ask(movement.is_grounded) ~= false then return nil end
		return math.max(0, (v.Y - GAME.jump_peak_speed) / GAME.gravity)
	end

	-- chance in percent to hit from this distance. part: "head" (default) or "body".
	-- state: anything other than right now, { weapon, scoped, speed, vertical, on_ground, crouching }
	function shawtylib.hit_chance(distance, part, state)
		state = state or {}
		if shawtylib.no_spread() and state.no_spread ~= false then return 100 end
		local me = shawtylib.me()
		local function pick(key, now) if state[key] ~= nil then return state[key] end return now end
		local gun = GUNS[pick("weapon", me.weapon)]
		if not gun then return nil end
		local i = pick("scoped", me.scoped) and 2 or 1
		local speed, vertical = pick("speed", me.speed), pick("vertical", me.velocity.Y)
		local ground, duck = pick("on_ground", me.on_ground), pick("crouching", me.crouching)
		local base = duck and gun.duck[i] or gun.stand[i]
		local off, slow = base + (ground and 0 or gun.jump[i]), gun.speed[i] * 0.34
		if speed > 1 then
			local share = 0
			if duck then share = 0.2 * clamp(speed / math.max(slow, 4), 0, 1)
			elseif speed > slow then share = clamp((speed - slow) / (gun.speed[i] * 0.95 - slow), 0, 1) ^ 0.25 end
			off = off + share * gun.move
		end
		if not ground then off = off + clamp((math.sqrt(math.abs(vertical)) - 1.14451) / 3.43352 * gun.rise, 0, 2 * gun.rise) end
		off = base + (math.min(1, off) - base) * 1.25 + gun.spread[i] / 2
		return round(100 * math.min(1, (part == "body" and 0.85 or 0.55) / (math.max(distance, 0.1) * off)))
	end

	-- a flight with the game's gravity, four ticks per trace. stop: seconds to look ahead
	local function fly(p, v, stop)
		local x, y, z, vx, vy, vz = p.X, p.Y, p.Z, v.X, v.Y, v.Z
		local path, ticks = { p }, math.ceil(stop * 64 - 1e-6)
		local done = 0
		while done < ticks do
			local n = math.min(4, ticks - done)
			local nx, ny, nz, wy = x, y, z, vy
			for _ = 1, n do
				wy = wy - GAME.gravity * GAME.tick
				nx, ny, nz = nx + vx * GAME.tick, ny + wy * GAME.tick, nz + vz * GAME.tick
			end
			local fraction, who, hit, normal = ask(trace.line, Vector3.new(x, y + 0.3, z), Vector3.new(nx, ny, nz))
			local struck = type(fraction) == "number" and fraction < 1 and who == nil and hit ~= nil
			if struck and (normal == nil or normal.Y > 0.65) and wy <= 0 then
				path[#path + 1] = hit
				return hit, (done + n * fraction) * GAME.tick, path, true
			elseif struck and normal then
				local into = vx * normal.X + vz * normal.Z
				vx, vz = vx - normal.X * into, vz - normal.Z * into
				nx, nz = x, z
			end
			x, y, z, vy, done = nx, ny, nz, wy, done + n
			path[#path + 1] = Vector3.new(x, y, z)
		end
		return path[#path], ticks * GAME.tick, path, false
	end

	-- where an enemy in the air comes down: position, seconds, path. nil for one on the ground
	function shawtylib.landing(enemy)
		if not (enemy and enemy.in_air and enemy.position) then return nil end
		local at, seconds, path, landed = fly(enemy.position, enemy.velocity, 2)
		if landed then return at, seconds, path end
		return nil
	end

	-- where an enemy will be. The game's movement.predict_position falls about 14 times too fast
	function shawtylib.predict(enemy, seconds)
		if not (enemy and enemy.position) then return nil end
		if enemy.in_air then return (fly(enemy.position, enemy.velocity, seconds)) end
		return enemy.position + enemy.velocity * seconds
	end

	-- the flight of a grenade thrown now: { points, bounces, landing, seconds }. kind: "he" (default) or "molotov"
	function shawtylib.grenade_path(kind, from, look)
		local G, camera = GAME.grenade, workspace.CurrentCamera.CFrame
		from, look = from or camera.Position, look or camera.LookVector
		local flat = math.sqrt(look.X * look.X + look.Z * look.Z)
		local pitch = math.deg(math.atan2(look.Y, flat))
		local angle = math.rad(pitch + (90 - math.abs(pitch)) * 2 / 15)
		local hx, hz = flat > 1e-3 and look.X / flat or 0, flat > 1e-3 and look.Z / flat or -1
		local dx, dy, dz = hx * math.cos(angle), math.sin(angle), hz * math.cos(angle)
		local own = ask(movement.get_velocity) or Vector3.new(0, 0, 0)
		local fast = math.sqrt(own.X * own.X + own.Y * own.Y + own.Z * own.Z)
		local take = G.inherit * (fast > 35 and 35 / fast or 1)
		local x, y, z = from.X + dx * 1.25, from.Y + dy * 1.25 - 0.2, from.Z + dz * 1.25
		local vx, vy, vz = dx * G.speed + own.X * take, dy * G.speed + own.Y * take, dz * G.speed + own.Z * take
		local points, bounces = { Vector3.new(x, y, z) }, {}
		local ticks, slow = math.ceil((kind == "molotov" and G.molotov_fuse or G.he_fuse) * 64 - 1e-6), 1 - G.drag / 64
		local t, single = 0, 0
		while t < ticks do
			local n = single > 0 and 1 or math.min(4, ticks - t)
			local nx, ny, nz, wx, wy, wz = x, y, z, vx, vy, vz
			for _ = 1, n do
				wx, wy, wz = wx * slow, (wy - G.gravity / 64) * slow, wz * slow
				nx, ny, nz = nx + wx / 64, ny + wy / 64, nz + wz / 64
			end
			local mx, my, mz = nx - x, ny - y, nz - z
			local len = math.sqrt(mx * mx + my * my + mz * mz)
			if len < 1e-4 then break end
			local far = 1 + G.radius / len
			local fraction, _, hit, normal = ask(trace.line, Vector3.new(x, y, z), Vector3.new(x + mx * far, y + my * far, z + mz * far))
			local struck = type(fraction) == "number" and fraction < 1 and hit ~= nil and normal ~= nil
			if struck and n > 1 then
				single = n -- something is in the way: this part again, tick by tick
			else
				t, single = t + n, math.max(0, single - 1)
				local stop = false
				if struck then
					local ax, ay, az = normal.X, normal.Y, normal.Z
					local into = wx * ax + wy * ay + wz * az
					if into < 0 then
						wx, wy, wz = wx * 0.65 - ax * into * 1.1, wy * 0.65 - ay * into * 1.1, wz * 0.65 - az * into * 1.1
						local left = wx * wx + wy * wy + wz * wz
						if ay >= 0.7 and left < 0.36 then stop = true
						elseif ay >= 0.7 and left < 3.24 then
							local up = wx * ax + wy * ay + wz * az
							wx, wy, wz = (wx - ax * up) * 0.3, (wy - ay * up) * 0.3, (wz - az * up) * 0.3
						end
					end
					bounces[#bounces + 1] = hit
					if kind == "molotov" and ay >= 0.65 then stop = true end
					nx, ny, nz = hit.X + ax * G.radius, hit.Y + ay * G.radius, hit.Z + az * G.radius
				end
				x, y, z, vx, vy, vz = nx, ny, nz, wx, wy, wz
				points[#points + 1] = Vector3.new(x, y, z)
				if stop then break end
			end
		end
		return { points = points, bounces = bounces, landing = points[#points], seconds = t / 64 }
	end

	-- ---------------------------------------------------------------- ragebot settings, given back on unload
	local sent = {}
	local function override(name, value)
		if sent[name] == value then return end
		sent[name] = value
		if type(rage[name]) == "function" then pcall(rage[name], value) end
	end
	-- a number to set, nil to go back to the menu
	function shawtylib.hitchance(percent) override("override_hitchance", percent) end
	function shawtylib.min_damage(damage) override("override_min_damage", damage) end
	function shawtylib.force_body(on) override("override_force_baim", on) end

	-- ---------------------------------------------------------------- drawing: call these inside shawtylib.on("frame", ...)
	local pools, used, drawing = { Line = {}, Circle = {}, Square = {}, Text = {} }, { Line = 0, Circle = 0, Square = 0, Text = 0 }, false

	function shawtylib.color(c, g, b)
		if type(c) == "number" then return Color3.fromRGB(c, g or 0, b or 0) end
		if type(c) == "string" then
			local hex = string.match(c, "^#(%x%x%x%x%x%x)$")
			if hex then return Color3.fromRGB(tonumber(string.sub(hex, 1, 2), 16), tonumber(string.sub(hex, 3, 4), 16), tonumber(string.sub(hex, 5, 6), 16)) end
			return COLORS[string.lower(c)] or COLORS.white
		end
		return c or COLORS.white
	end

	local function item(kind, color, opacity)
		if not drawing then
			complain("drawing", "shawtylib.line, shawtylib.text and the others only work inside shawtylib.on(\"frame\", function() ... end)")
			return nil
		end
		used[kind] = used[kind] + 1
		local pool = pools[kind]
		local o = pool[used[kind]]
		if not o then
			o = Drawing.new(kind)
			pool[used[kind]] = o
		end
		o.Color, o.Transparency, o.Visible = shawtylib.color(color), clamp(opacity or 1, 0, 1), true
		return o
	end

	function shawtylib.screen()
		local size = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
		if size then return size.X, size.Y end
		return 1920, 1080
	end

	-- a point of the world on the screen: x, y, or nil when it is behind you
	function shawtylib.to_screen(point)
		local x, y, on = ask(render.world_to_screen, point)
		if on and type(x) == "number" and type(y) == "number" then return x, y end
		return nil
	end

	function shawtylib.line(x1, y1, x2, y2, color, width, opacity)
		local o = item("Line", color, opacity)
		if o then o.From, o.To, o.Thickness = Vector2.new(x1, y1), Vector2.new(x2, y2), width or 1 end
	end
	function shawtylib.circle(x, y, radius, color, filled, opacity)
		local o = item("Circle", color, opacity)
		if o then o.Position, o.Radius, o.Filled, o.Thickness, o.NumSides = Vector2.new(x, y), radius, filled == true, 1, 32 end
	end
	function shawtylib.box(x, y, w, h, color, filled, opacity)
		local o = item("Square", color, opacity)
		if o then o.Position, o.Size, o.Filled, o.Thickness = Vector2.new(x, y), Vector2.new(w, h), filled == true, 1 end
	end
	function shawtylib.text(x, y, text, color, size, centered)
		local o = item("Text", color, 1)
		if o then o.Text, o.Position, o.Size, o.Center, o.Outline = tostring(text), Vector2.new(x, y), size or 14, centered == true, true end
	end

	-- the same in the world
	function shawtylib.line3d(a, b, color, width, opacity)
		local x1, y1 = shawtylib.to_screen(a)
		local x2, y2 = shawtylib.to_screen(b)
		if x1 and x2 then shawtylib.line(x1, y1, x2, y2, color, width, opacity) end
	end
	function shawtylib.path3d(points, color, width, opacity)
		for i = 2, #points do shawtylib.line3d(points[i - 1], points[i], color, width, opacity) end
	end
	function shawtylib.ring3d(center, radius, color, width, opacity)
		local points = {}
		for i = 0, 16 do
			local a = i / 16 * 2 * math.pi
			points[i + 1] = Vector3.new(center.X + math.cos(a) * radius, center.Y, center.Z + math.sin(a) * radius)
		end
		shawtylib.path3d(points, color, width, opacity)
	end
	function shawtylib.text3d(point, text, color, size)
		local x, y = shawtylib.to_screen(point)
		if x then shawtylib.text(x, y, text, color, size, true) end
	end

	-- ---------------------------------------------------------------- the rest
	function shawtylib.notify(text, title, seconds) ask(notify, title or "ShawtyLib", tostring(text), seconds or 3) end

	function shawtylib.save(name, value)
		ask(database.write, name, value)
		ask(database.flush)
	end
	function shawtylib.load(name, default)
		local value = ask(database.read, name)
		if value == nil then return default end
		return value
	end

	local timers = {}
	local function timer(seconds, fn, again)
		local t = { at = clock() + seconds, every = again and seconds or nil, fn = fn, dead = false }
		timers[#timers + 1] = t
		return function() t.dead = true end
	end
	function shawtylib.after(seconds, fn) return timer(seconds, fn, false) end
	function shawtylib.every(seconds, fn) return timer(seconds, fn, true) end

	function shawtylib.down(key) return ask(input.is_key_down, key) == true and ask(input.is_typing) ~= true end
	local keys = {}
	-- runs once per press
	function shawtylib.on_key(key, fn)
		local k = { key = key, fn = fn, was = shawtylib.down(key), dead = false }
		keys[#keys + 1] = k
		return function() k.dead = true end
	end

	-- ---------------------------------------------------------------- the engine of it all
	local lookedAt, killed = -10, {}

	local function onTick()
		if closed then return end
		local now = clock()
		if (listened("kill") or listened("hit") or listened("miss") or listened("death")) and (now < lookedAt or now - lookedAt >= 0.1) then
			lookedAt = now
			shawtylib.enemies() -- a dead player has no position any more: the last one is remembered
		end
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.dead then
				table.remove(timers, i)
			elseif now >= t.at then
				if t.every then t.at = now + t.every else t.dead = true end
				local ok, err = pcall(t.fn)
				if not ok then complain("error in your timer", err) end
			end
		end
		for i = #keys, 1, -1 do
			local k = keys[i]
			if k.dead then
				table.remove(keys, i)
			else
				local is = shawtylib.down(k.key)
				local pressed = is and not k.was
				k.was = is
				if pressed then
					local ok, err = pcall(k.fn)
					if not ok then complain("error in your key handler", err) end
				end
			end
		end
		fire("tick")
	end

	local function kill(who, info)
		local enemy = find(who)
		local key, now = enemy and enemy.slot or who, clock()
		if key == nil or (killed[key] and now - killed[key] < 1) then return end -- told twice: once by the hit, once by the death
		killed[key] = now
		fire("kill", enemy or { name = tostring(who) }, info)
	end

	events.on_tick(onTick)
	hook("paint", function()
		local before = {}
		for kind, n in pairs(used) do before[kind], used[kind] = n, 0 end
		drawing = true
		fire("frame")
		drawing = false
		for kind, n in pairs(before) do
			for i = used[kind] + 1, n do pools[kind][i].Visible = false end
		end
	end)
	hook("player_death", function(e)
		if type(e) ~= "table" then return end
		if isMe(e.victim) then fire("death", find(e.attacker), { weapon = e.weapon, headshot = e.headshot == true })
		elseif isMe(e.attacker) then kill(e.victim, { weapon = e.weapon, headshot = e.headshot == true }) end
	end)
	hook("aim_hit", function(e)
		if type(e) ~= "table" then return end
		local who = e.target or e.player
		local info = { damage = e.damage, hitbox = e.hitbox, health = e.health_remaining, headshot = e.hitbox == "head" }
		fire("hit", find(who), info)
		if tonumber(e.health_remaining) and tonumber(e.health_remaining) <= 0 then kill(who, info) end
	end)
	hook("aim_miss", function(e)
		if type(e) == "table" then fire("miss", find(e.target or e.player), { reason = e.reason, hitbox = e.hitbox }) end
	end)
	hook("round_start", function(e)
		known, killed = {}, {}
		fire("round", type(e) == "table" and e.round or nil)
	end)

	-- stops everything and gives the ragebot settings back; runs by itself when the script is unloaded
	function shawtylib.close()
		if closed then return end
		fire("unload")
		closed = true
		for name in pairs(sent) do override(name, nil) end
		for _, pool in pairs(pools) do
			for _, o in ipairs(pool) do pcall(function() o:Destroy() end) end
		end
		pools, handlers, timers, keys = { Line = {}, Circle = {}, Square = {}, Text = {} }, {}, {}, {}
	end
	hook("shutdown", shawtylib.close)

	return shawtylib
end

-- for require("ShawtyLib").ShawtyLib.new(), when the library is loaded as a script of its own
ShawtyLib = { version = VERSION, new = new }
return new()
