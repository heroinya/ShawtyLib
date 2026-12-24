# ShawtyLib

Библиотека для луашек в penablox.

## Подключение

По ссылке, первой строкой своей луа:

```lua
local shawtylib = loadstring(game:HttpGet("https://raw.githubusercontent.com/heroinya/ShawtyLib/main/ShawtyLib.lua"))()
```

Или файлом: загрузи `ShawtyLib.lua` в игре как обычную луа, а в своей напиши:

```lua
local shawtylib = require("ShawtyLib").ShawtyLib.new()
client.set_event_callback("shutdown", shawtylib.close)
```

Дальше во всех примерах `shawtylib` уже подключена. Готовые файлы лежат в папке [examples](examples).

## Примеры

### Первая луа

```lua
shawtylib.on("kill", function(enemy, info)
	shawtylib.notify("Убил " .. enemy.name)
end)

shawtylib.on("frame", function()
	local enemy = shawtylib.nearest()
	if enemy then shawtylib.text3d(enemy.position, enemy.name .. " " .. enemy.health, "red") end
end)
```

### Бинд

```lua
local on = true
shawtylib.on_key("V", function() on = not on end)

shawtylib.on("frame", function()
	shawtylib.text(20, 280, on and "ON" or "OFF", on and "green" or "red", 16)
end)
```

### Jumpscout

```lua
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
```

### Автохитшанс

```lua
shawtylib.every(0.1, function()
	local enemy = shawtylib.nearest()
	local best = enemy and shawtylib.hit_chance(enemy.distance, "head", { speed = 0, on_ground = true })
	shawtylib.hitchance(best and math.max(35, math.floor(best * 0.8)) or nil)
end)
```

### Гренейд хелпер и точка приземления

```lua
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
```

### Хитлоги

```lua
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
```

### Счётчик убийств с сохранением

```lua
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
```

## События

`shawtylib.on(событие, функция)` возвращает функцию, которая снимает обработчик.

| Событие | Когда | Что приходит |
|---|---|---|
| `"tick"` | 64 раза в секунду | |
| `"frame"` | каждый кадр, только здесь можно рисовать | |
| `"kill"` | ты убил | `enemy`, `{ headshot, weapon }` |
| `"death"` | тебя убили | `enemy`, `{ headshot, weapon }` |
| `"hit"` | рейдж попал | `enemy`, `{ damage, hitbox, health, headshot }` |
| `"miss"` | рейдж промазал | `enemy`, `{ reason, hitbox }` |
| `"round"` | начался раунд | номер раунда |
| `"unload"` | луа выгружают | |

Любое другое имя уходит в игру как есть, например `shawtylib.on("player_spawn", ...)`. Убийство приходит один раз, а у убитого есть место, где он стоял: сама игра после смерти его уже не отдаёт. `enemy` может быть `nil`, если либка этого игрока ещё не видела.

## Игроки

| Функция | Что даёт |
|---|---|
| `shawtylib.enemies()` | список живых врагов |
| `shawtylib.nearest()` | ближайший враг |
| `shawtylib.at_crosshair()` | враг у прицела и сколько до него пикселей |
| `shawtylib.target()` | цель рейджа; игра ради ответа заново ищет её по всем врагам, это дорого, поэтому обновляется не чаще 4 раз в секунду. Если хватает ближайшего врага, бери `nearest()` |
| `shawtylib.me()` | ты: `alive`, `health`, `position`, `velocity`, `speed`, `on_ground`, `crouching`, `weapon`, `scoped` |
| `shawtylib.weapon()` | что в руках: `scout`, `awp`, `auto`, `deagle`, `tec9`, `r8`, `he`, `molotov`, `knife`, `zeus`, `c4`, `other` |

У врага есть `name`, `health`, `armor`, `position`, `velocity`, `speed`, `yaw`, `weapon`, `distance`, `in_air`, `crouching`, `scoped`, `player`, `slot` и функции:

- `enemy:head()`, `enemy:part("chest")`: где эта часть тела;
- `enemy:visible()`: нет ли стены между тобой и его головой;
- `enemy:alive()`.

## Расчёты

Числа взяты из сборки игры v670, после обновления могут поменяться.

| Функция | Что даёт |
|---|---|
| `shawtylib.hit_chance(дистанция, "head" или "body")` | шанс попасть в процентах из того, что в руках, с учётом бега, прыжка и прицела. Для ножа и гранат `nil` |
| `shawtylib.jump_peak()` | ты на вершине прыжка: там скаут точный |
| `shawtylib.time_to_peak()` | сколько секунд до вершины, на земле `nil` |
| `shawtylib.landing(enemy)` | куда и через сколько упадёт враг в воздухе |
| `shawtylib.predict(enemy, секунды)` | где будет враг. `movement.predict_position` в игре падает примерно в 14 раз быстрее, чем надо |
| `shawtylib.grenade_path("he" или "molotov")` | полёт гранаты: `points`, `bounces`, `landing`, `seconds` |
| `shawtylib.no_spread()` | идёт ли раунд без разброса |
| `shawtylib.game` | гравитация, скорость прыжка и другие числа |

В `hit_chance` можно подставить другое состояние: `shawtylib.hit_chance(60, "head", { weapon = "awp", scoped = true, speed = 0 })`.

`landing`, `grenade_path` и `visible` пускают лучи, поэтому считай их в `shawtylib.every(0.1, ...)`, а не каждый кадр.

## Настройки рейджа

`shawtylib.hitchance(50)`, `shawtylib.min_damage(30)`, `shawtylib.force_body(true)`. С `nil` настройка возвращается к меню. При выгрузке луа всё вернётся само.

## Рисование

Только внутри `shawtylib.on("frame", ...)`. Что не нарисовал в этом кадре, исчезает само.

| На экране | В мире |
|---|---|
| `shawtylib.line(x1, y1, x2, y2, цвет, толщина, видимость)` | `shawtylib.line3d(a, b, цвет, толщина, видимость)` |
| `shawtylib.text(x, y, текст, цвет, размер, по_центру)` | `shawtylib.text3d(точка, текст, цвет, размер)` |
| `shawtylib.circle(x, y, радиус, цвет, залить, видимость)` | `shawtylib.ring3d(центр, радиус, цвет, толщина, видимость)` |
| `shawtylib.box(x, y, ширина, высота, цвет, залить, видимость)` | `shawtylib.path3d(точки, цвет, толщина, видимость)` |

Цвет: `"red"`, `"#ff8800"` или `Color3`. Имена: white, black, red, green, blue, yellow, purple, pink, orange, gray. `shawtylib.screen()` даёт размер экрана, `shawtylib.to_screen(точка)` её место на экране.

## Остальное

| Функция | Что делает |
|---|---|
| `shawtylib.notify(текст, заголовок, секунды)` | уведомление |
| `shawtylib.save(имя, значение)`, `shawtylib.load(имя, если_пусто)` | сохранить и достать |
| `shawtylib.after(секунды, функция)`, `shawtylib.every(секунды, функция)` | один раз или постоянно; возвращают функцию отмены |
| `shawtylib.on_key("V", функция)` | один раз на нажатие, в чате не срабатывает |
| `shawtylib.down("V")` | зажата ли клавиша |
| `shawtylib.close()` | остановить либку |

## Ошибки

Ошибки в твоих функциях либка пишет в консоль со словом `[ShawtyLib]`, сама при этом продолжает работать.
