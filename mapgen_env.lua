local entries
local lsystem_entries
local fallback_notify_key
local leaves_to_clear

local trunk_offsets = {
	single = { { 0, 0 } },
	double = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
	crossed = { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } },
}

local function init()
	local data = core.ipc_get("moretrees:mapgen")
	if not data then
		return false
	end
	fallback_notify_key = data.fallback_notify_key
	leaves_to_clear = data.leaves_to_clear
	lsystem_entries = {}
	for _, entry in ipairs(data.lsystem_entries) do
		entry.id = core.get_decoration_id(entry.deco)
		if entry.id then
			entry.offsets = trunk_offsets[entry.trunk_type] or trunk_offsets.single
			local place_on = entry.place_on
			entry.place_on = {}
			for _, name in ipairs(type(place_on) == "table" and place_on or { place_on }) do
				entry.place_on[name] = true
			end
			lsystem_entries[#lsystem_entries + 1] = entry
		end
	end
	entries = {}
	for _, entry in ipairs(data.entries) do
		local id = core.get_decoration_id(entry.deco)
		if id then
			for _, v in ipairs(entry.variants) do
				if v.def.fruit and not core.registered_nodes[v.def.fruit] then
					v.def.fruit = nil
				end
			end
			entries[#entries + 1] = {
				id = id,
				sapling = entry.sapling,
				variants = entry.variants,
			}
		end
	end
	return true
end

local function fits(pos, v, emin, emax)
	return pos.y + v.h <= emax.y
		and pos.y - 1 >= emin.y
		and pos.x - v.r >= emin.x
		and pos.x + v.r <= emax.x
		and pos.z - v.r >= emin.z
		and pos.z + v.r <= emax.z
end

local function randomize(def, random_fields, pr)
	for field, choice in pairs(random_fields) do
		if choice.min then
			def[field] = pr:next(choice.min, choice.max)
		else
			def[field] = choice[pr:next(1, #choice)]
		end
	end
end

local function clear_leaves(vm, pos, area)
	for x = pos.x - area.r, pos.x + area.r do
		for z = pos.z - area.r, pos.z + area.r do
			for y = pos.y, pos.y + area.h do
				local p = vector.new(x, y, z)
				if vm:get_node_at(p).name == leaves_to_clear then
					vm:set_node_at(p, { name = "air" })
				end
			end
		end
	end
end

local function fround(x)
	if x <= 0 then
		return 0
	end
	local m, e = math.frexp(x)
	local s = m * 16777216
	local r = math.floor(s + 0.5)
	if r - s == 0.5 and r % 2 == 1 then
		r = r - 1
	end
	return r / 16777216 * 2 ^ e
end

local replaceable = {}
local function is_replaceable(name)
	local r = replaceable[name]
	if r == nil then
		local def = core.registered_nodes[name]
		r = def and def.buildable_to and (def.liquidtype or "none") == "none" or false
		replaceable[name] = r
	end
	return r
end

local function fix_trunk_base(vm, entry, x, y, z)
	local trunk = entry.trunk
	for _, o in ipairs(entry.offsets) do
		local p = vector.new(x + o[1], y + 1, z + o[2])
		local above = vm:get_node_at(vector.offset(p, 0, 1, 0)).name
		if above == trunk and is_replaceable(vm:get_node_at(p).name) then
			vm:set_node_at(p, { name = trunk })
		end
	end
end

-- hack around engine trunk bases vs grass fight by using some lua reimplementation to fix them
local function fix_trunk_bases(vm, minp, maxp, blockseed)
	local heightmap = core.get_mapgen_object("heightmap")
	if not heightmap then
		return
	end
	local carea_size = maxp.x - minp.x + 1
	for _, entry in ipairs(lsystem_entries) do
		if maxp.y >= entry.y_min and entry.y_max >= minp.y then
			local ps = PcgRandom((blockseed + entry.id + 53) % 4294967296)
			local sidelen = entry.sidelen or 8
			if carea_size % sidelen ~= 0 then
				sidelen = carea_size
			end
			local deco_count_f = fround(sidelen * sidelen * fround(entry.fill_ratio))
			for z0 = 0, carea_size - 1, sidelen do
				for x0 = 0, carea_size - 1, sidelen do
					local deco_count = 0
					if deco_count_f >= 1 then
						deco_count = math.floor(deco_count_f)
					elseif deco_count_f > 0 then
						local r = ps:next() + 2147483648
						if fround(r) <= deco_count_f * 4294967296 then
							deco_count = 1
						end
					end
					local x_min, z_min = minp.x + x0, minp.z + z0
					for _ = 1, deco_count do
						local x = ps:next(x_min, x_min + sidelen - 1)
						local z = ps:next(z_min, z_min + sidelen - 1)
						local y = heightmap[carea_size * (z - minp.z) + (x - minp.x) + 1]
						if y >= entry.y_min and y <= entry.y_max and y >= minp.y and y <= maxp.y then
							fix_trunk_base(vm, entry, x, y, z)
						end
					end
				end
			end
		end
	end
end

core.register_on_generated(function(vm, minp, maxp, blockseed)
	if not entries and not init() then
		return
	end

	if #lsystem_entries > 0 then
		fix_trunk_bases(vm, minp, maxp, blockseed)
	end

	local gennotify = core.get_mapgen_object("gennotify")
	local emin, emax = vm:get_emerged_area()
	local pr
	local grown = false
	local fallback

	for _, entry in ipairs(entries) do
		local positions = gennotify["decoration#" .. entry.id]
		if positions then
			pr = pr or PcgRandom(blockseed)
			local variants = entry.variants
			for _, ground in ipairs(positions) do
				local pos = vector.offset(ground, 0, 1, 0)
				local v = variants[#variants == 1 and 1 or pr:next(1, #variants)]
				if vm:get_node_at(pos).name == entry.sapling then
					if fits(pos, v, emin, emax) then
						vm:set_node_at(pos, { name = "air" })
						if v.clear_leaves then
							clear_leaves(vm, pos, v.clear_leaves)
						end
						if v.random_fields then
							randomize(v.def, v.random_fields, pr)
						end
						core.spawn_tree_on_vmanip(vm, pos, v.def)
						grown = true
					else
						fallback = fallback or {}
						fallback[#fallback + 1] = pos
					end
				end
			end
		end
	end

	if grown then
		vm:calc_lighting()
	end
	if fallback then
		core.save_gen_notify(fallback_notify_key, fallback)
	end
end)
