-- Trees are generated in 3 possible ways, fastest first:
--
-- 1. l-system decorations: small stuff where the engine doesnt cut it off,
--    trees without a bunch of variation
-- 2. async mapgen env: ongen sapling placed, swapped out with l-system in async
-- 3. Main env: stuff that would otherwise be cut off, etc.
--
-- see https://github.com/luanti-org/luanti/issues/16409

local m = moretrees
local mapgen_data_key = "moretrees:mapgen"
local fallback_notify_key = "moretrees:saplings"

-- max size of trees
local extents = {
	beech = { h = 9, r = 5 },
	apple_tree = { h = 9, r = 10 },
	oak = { h = 21, r = 15 },
	sequoia = { h = 49, r = 10 },
	palm = { h = 18, r = 16 },
	date_palm = { h = 32, r = 14 },
	cedar = { h = 28, r = 11 },
	rubber_tree = { h = 13, r = 9 },
	willow = { h = 14, r = 13 },
	poplar = { h = 27, r = 3 },
	poplar_small = { h = 13, r = 2 },
	birch1 = { h = 26, r = 10 },
	birch2 = { h = 21, r = 9 },
	spruce1 = { h = 34, r = 10 },
	spruce2 = { h = 29, r = 9 },
	jungletree_single = { h = 12, r = 6 },
	jungletree_double = { h = 34, r = 8 },
	fir = { h = 28, r = 8 },
}

local function variant(def, extent, extra)
	local v = { def = def, h = extent.h, r = extent.r }
	for k, val in pairs(extra or {}) do
		v[k] = val
	end
	return v
end

local function single(model, extent)
	return { variant(model, extent) }
end

local function jungletree_variants()
	local function jt(trunk_type, iterations, axiom, rules_a, rules_b)
		local def = table.copy(m.jungletree_model)
		def.trunk_type = trunk_type
		def.iterations = iterations
		def.axiom = axiom
		def.rules_a = rules_a
		def.rules_b = rules_b
		return def
	end
	local extra = {
		random_fields = {
			leaves2 = { "moretrees:jungletree_leaves_red", "moretrees:jungletree_leaves_yellow" },
			leaves2_chance = { min = 25, max = 75 },
		},
		clear_leaves = { r = 1, h = 10 },
	}
	return {
		variant(jt("single", 2, m.jt_axiom1, m.jt_rules_a1, m.jt_rules_b1), extents.jungletree_single, extra),
		variant(jt("double", 4, m.jt_axiom2, m.jt_rules_a2, m.jt_rules_b2), extents.jungletree_double, extra),
		variant(jt("crossed", 4, m.jt_axiom2, m.jt_rules_a2, m.jt_rules_b2), extents.jungletree_double, extra),
	}
end

local function fir_variants()
	local variants = {}
	for _, rules in ipairs({ { m.ct_rules_a1, m.ct_rules_b1 }, { m.ct_rules_a2, m.ct_rules_b2 } }) do
		for _, leaves in ipairs({ "moretrees:fir_leaves", "moretrees:fir_leaves_bright" }) do
			local def = table.copy(m.fir_model)
			def.leaves = leaves
			def.rules_a = rules[1]
			def.rules_b = rules[2]
			def.iterations = 7
			def.random_level = 5
			variants[#variants + 1] = variant(def, extents.fir, { clear_leaves = { r = 0, h = 5 } })
		end
	end
	return variants
end

local tree_list = {
	{ "beech", 1, m.beech_biome, single(m.beech_model, extents.beech) },
	{ "apple_tree", 1, m.apple_tree_biome, single(m.apple_tree_model, extents.apple_tree) },
	{ "oak", 1, m.oak_biome, single(m.oak_model, extents.oak) },
	{ "sequoia", 1, m.sequoia_biome, single(m.sequoia_model, extents.sequoia) },
	{ "palm", 1, m.palm_biome, single(m.palm_model, extents.palm) },
	{ "date_palm", 1, m.date_palm_biome, single(m.date_palm_model, extents.date_palm) },
	{ "date_palm", 2, m.date_palm_biome_2, single(m.date_palm_model, extents.date_palm) },
	{ "cedar", 1, m.cedar_biome, single(m.cedar_model, extents.cedar) },
	{ "rubber_tree", 1, m.rubber_tree_biome, single(m.rubber_tree_model, extents.rubber_tree) },
	{ "willow", 1, m.willow_biome, single(m.willow_model, extents.willow) },
	{
		"birch",
		1,
		m.birch_biome,
		{ variant(m.birch_model1, extents.birch1), variant(m.birch_model2, extents.birch2) },
	},
	{
		"spruce",
		1,
		m.spruce_biome,
		{ variant(m.spruce_model1, extents.spruce1), variant(m.spruce_model2, extents.spruce2) },
	},
	core.get_modpath("default") and { "jungletree", 1, m.jungletree_biome, jungletree_variants() } or false,
	{ "fir", 1, m.fir_biome, fir_variants() },
	core.get_modpath("snow") and { "fir", 2, m.fir_biome_snow, fir_variants() } or false,
	{ "poplar", 1, m.poplar_biome, single(m.poplar_model, extents.poplar) },
	{ "poplar", 2, m.poplar_biome_2, single(m.poplar_model, extents.poplar) },
	{ "poplar", 3, m.poplar_biome_3, single(m.poplar_model, extents.poplar) },
	{ "poplar_small", 4, m.poplar_small_biome, single(m.poplar_small_model, extents.poplar_small) },
	{ "poplar_small", 5, m.poplar_small_biome_2, single(m.poplar_small_model, extents.poplar_small) },
}

function translate_biome_defs(def, treename, index)
	return {
		name = treename .. "_" .. (index or 1),
		deco_type = "simple",
		place_on = def.place_on,
		sidelen = 16,
		fill_ratio = def.fill_ratio or 0.001,
		y_min = def.min_elevation,
		y_max = def.max_elevation,
		spawn_by = def.spawn_by,
		num_spawn_by = def.num_spawn_by,
		decoration = "moretrees:" .. treename .. "_sapling_ongen",
	}
end

local mapgen_entries = {}

local function register_sapling_decoration(deco, variants)
	core.register_decoration(deco)
	mapgen_entries[#mapgen_entries + 1] = {
		deco = deco.name,
		sapling = deco.decoration,
		variants = variants,
	}
end

local function get_chunk_rows()
	local chunksize
	if core.get_mapgen_chunksize then
		chunksize = core.get_mapgen_chunksize().y
	else
		chunksize = tonumber(core.get_mapgen_setting("chunksize")) or 5
	end
	return chunksize * 16, -math.floor(chunksize / 2) * 16
end

local band_range_min, band_range_max = -100, 300

local water_level = tonumber(core.get_mapgen_setting("water_level")) or 1

local function split_y_range(y_min, y_max, h)
	local fit, nofit = {}, {}
	local function add(list, lo, hi)
		if lo <= hi then
			list[#list + 1] = { lo, hi }
		end
	end
	add(nofit, y_min, math.min(y_max, water_level - 1))
	y_min = math.max(y_min, water_level)
	if y_min > y_max then
		return fit, nofit
	end
	if h <= 15 then
		add(fit, y_min, y_max)
		return fit, nofit
	end
	local row_height, row_offset = get_chunk_rows()
	local lo = math.max(y_min, band_range_min)
	local hi = math.min(y_max, band_range_max)
	if lo > hi then
		add(nofit, y_min, y_max)
		return fit, nofit
	end
	add(nofit, y_min, lo - 1)
	local bottom = math.floor((lo - row_offset) / row_height) * row_height + row_offset
	while bottom <= hi do
		local top = bottom + row_height - 1
		local last_fit = top + 15 - h
		add(fit, math.max(lo, bottom), math.min(hi, last_fit))
		add(nofit, math.max(lo, last_fit + 1), math.min(hi, top))
		bottom = bottom + row_height
	end
	add(nofit, hi + 1, y_max)
	return fit, nofit
end

local function can_use_lsystem_decoration(variants)
	for _, v in ipairs(variants) do
		if v.r > 16 or v.random_fields then
			return false
		end
	end
	return true
end

local lsystem_entries = {}

local function register_lsystem_decorations(base, variants)
	base = table.copy(base)
	base.deco_type = "lsystem"
	base.decoration = nil
	base.fill_ratio = base.fill_ratio / #variants
	for i, v in ipairs(variants) do
		local deco = table.copy(base)
		deco.name = base.name .. "_" .. i
		deco.treedef = table.copy(v.def)
		deco.treedef.axiom = "G" .. deco.treedef.axiom
		core.register_decoration(deco)
		lsystem_entries[#lsystem_entries + 1] = {
			deco = deco.name,
			fill_ratio = deco.fill_ratio,
			sidelen = deco.sidelen,
			y_min = deco.y_min or -31000,
			y_max = deco.y_max or 31000,
			trunk = v.def.trunk,
			trunk_type = v.def.trunk_type,
			place_on = deco.place_on,
		}
	end
end

local function register_tree(treename, index, biome_def, variants)
	local deco = translate_biome_defs(biome_def, treename, index)
	if not can_use_lsystem_decoration(variants) then
		register_sapling_decoration(deco, variants)
		return
	end
	local h = 0
	for _, v in ipairs(variants) do
		h = math.max(h, v.h)
	end
	local fit, nofit = split_y_range(deco.y_min or -31000, deco.y_max or 31000, h)
	for i, band in ipairs(fit) do
		local d = table.copy(deco)
		d.name = deco.name .. "_lsystem_" .. i
		d.y_min, d.y_max = band[1], band[2]
		register_lsystem_decorations(d, variants)
	end
	for i, band in ipairs(nofit) do
		local d = table.copy(deco)
		d.name = deco.name .. "_" .. i
		d.y_min, d.y_max = band[1], band[2]
		register_sapling_decoration(d, variants)
	end
end

for _, tree in ipairs(tree_list) do
	if tree then
		register_tree(unpack(tree))
	end
end

core.register_on_mods_loaded(function()
	local deco_ids = {}
	for _, entry in ipairs(mapgen_entries) do
		deco_ids[#deco_ids + 1] = core.get_decoration_id(entry.deco)
	end
	core.set_gen_notify({ decoration = true, custom = true }, deco_ids, { fallback_notify_key })
	core.ipc_set(mapgen_data_key, {
		entries = mapgen_entries,
		lsystem_entries = lsystem_entries,
		leaves_to_clear = xcompat.materials.apple_leaves,
		fallback_notify_key = fallback_notify_key,
	})
end)

core.register_mapgen_script(core.get_modpath("moretrees") .. "/mapgen_env.lua")

core.register_on_generated(function()
	local gennotify = core.get_mapgen_object("gennotify")
	local saplings = gennotify.custom and gennotify.custom[fallback_notify_key]
	if not saplings then
		return
	end
	for _, pos in ipairs(saplings) do
		core.get_node_timer(pos):start(math.random(2, 10))
	end
end)
