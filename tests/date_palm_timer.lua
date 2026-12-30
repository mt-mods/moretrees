-- Standalone test: lua tests/date_palm_timer.lua (from the mod directory).
-- Model only the Luanti registration, node callbacks and timers used here.
local nodes, abms, lbms = {}, {}, {}
local timers = {}

local function key(p)
	return p.x .. "," .. p.y .. "," .. p.z
end

local function timer_at(p)
	local k = key(p)
	if not timers[k] then
		timers[k] = {
			set = function(self, timeout, elapsed)
				self.timeout, self.elapsed = timeout, elapsed
			end,
			is_started = function(self)
				return self.timeout ~= nil
			end,
			get_timeout = function(self)
				return self.timeout
			end,
			get_elapsed = function(self)
				return self.elapsed
			end,
		}
	end
	return timers[k]
end

local positions = {}
local registered = { ["moretrees:date_palm_trunk"] = { description = "Trunk", tiles = {} } }
local core = {
	registered_nodes = registered,
	get_translator = function()
		return function(s)
			return s
		end
	end,
	register_chatcommand = function() end,
	register_node = function(name, def)
		registered[name] = def
	end,
	register_abm = function(def)
		abms[#abms + 1] = def
	end,
	register_lbm = function(def)
		lbms[#lbms + 1] = def
	end,
	get_node_timer = timer_at,
	get_node = function(p)
		return nodes[key(p)] or { name = "air" }
	end,
	swap_node = function(p, n)
		nodes[key(p)] = n
	end,
	find_nodes_in_area = function(_, _, names)
		if names == "air" then
			return positions
		end
		return {}
	end,
}

function core.set_node(p, n)
	core.swap_node(p, n)
	local def = registered[n.name]
	if def and def.on_construct then
		def.on_construct(p)
	end
end

local moretrees = {
	dates_regrow_pollinated = true, dates_regrow_unpollinated_percent = 0,
	dates_flower_interval = 60, dates_flower_chance = 1, dates_female_percent = 100,
	dates_grow_interval = 60,
	dates_pollination_distance = 10, dates_blossom_search_iload = 0,
	dates_blossom_search_time_treshold = 0,
}
-- Force growth rolls only inside the module, without changing the real math library.
local env = {
	core = core,
	moretrees = moretrees,
	xcompat = {
		sounds = {
			node_sound_default = function()
				return {}
			end,
		},
	},
	math = setmetatable({
		random = function()
			return 1
		end,
	}, { __index = math }),
	ipairs = ipairs,
	pairs = pairs,
	string = string,
}

-- Provide the Lua 5.2+ loadfile environment parameter on 5.1 and LuaJIT too.
local load_with_env = loadfile
if setfenv then
	load_with_env = function(path, _, environment)
		return setfenv(assert(loadfile(path)), environment)
	end
end
assert(load_with_env("date_palm.lua", "t", env))()

local trunk = { x = 0, y = 0, z = 0 }
local blossom = { x = -2, y = 0, z = -2 }
abms[1].action(trunk, { name = "moretrees:date_palm_ffruit_trunk" })
-- Random 1 yields floor((1 - 18)/16) == -2.
assert(core.get_node(blossom).name == "moretrees:dates_f0", "expected a new female blossom")
assert(timer_at(blossom):is_started(), "new female blossom timer is missing")
local male = { x = 8, y = 0, z = 8 }
abms[1].action({ x = 10, y = 0, z = 10 }, { name = "moretrees:date_palm_mfruit_trunk" })
assert(core.get_node(male).name == "moretrees:dates_m0", "expected a new male blossom")
assert(timer_at(male):is_started(), "new male blossom timer is missing")
positions = { { x = 21, y = 0, z = 20 } }
abms[2].action({ x = 20, y = 0, z = 20 })
assert(core.get_node(positions[1]).name == "moretrees:dates_f4", "expected initial dates")
assert(timer_at(positions[1]):is_started(), "initial date timer is missing")
assert(lbms[1].run_at_every_load, "existing timerless dates need repair after mapblock reload")
local old = { x = 50, y = 0, z = 50 }
lbms[1].action(old)
assert(timer_at(old):is_started(), "old timerless dates must be restarted")
print("date palm timer tests passed")
