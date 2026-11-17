class_name HubBuilder
extends RefCounted
## Builds the Central Hub plaza (and the shared world materials/meshes the other rooms reuse).
##
## Everything is generated at load time from a handful of baked textures (tools/textures/
## gen_world_textures.py -> assets/textures/world) and procedural meshes, then merged per material
## or instanced with MultiMesh so the whole hub stays around 40 draw calls and ~40k triangles.
## Coordinates are Tabletop grid coordinates: the hub's 20x20 grid occupies x,z in [0,19]
## (CELL_SIZE 1), so the plaza is centred on C = (9.5, 0, 9.5).
##
## Human scale: doors 2.1 m, benches 0.48 m, barrels 0.9 m, torch posts 1.9 m, houses ~3.2 m walls.

const TEX_PATH := "res://assets/textures/world/%s_%s.png"
const C := Vector3(9.5, 0.0, 9.5)
const PLAZA_R := 9.0
const WALL_R := 11.6

static var _tex_cache: Dictionary = {}


# ─── Shared materials ───────────────────────────────────────────────

static func tex(tex_name: String, kind: String) -> Texture2D:
	var key := "%s/%s" % [tex_name, kind]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := TEX_PATH % [tex_name, kind]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[key] = t
	return t


## PBR material from a baked albedo+normal pair. `scale` is tiles per metre when triplanar (world
## space) or per mesh UV span otherwise.
static func material(tex_name: String, scale: float, tint: Color = Color.WHITE, rough: float = 0.9,
		triplanar: bool = true, normal_depth: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	var a := tex(tex_name, "albedo")
	if a:
		m.albedo_texture = a
	var n := tex(tex_name, "normal")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = normal_depth
	m.roughness = rough
	m.uv1_scale = Vector3(scale, scale, scale)
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func flat_material(color: Color, rough: float = 0.9, emissive: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	return m


# ─── Mesh helpers ───────────────────────────────────────────────────

static func _mi(parent: Node, mesh: Mesh, mat: Material, node_name: String, pos: Vector3 = Vector3.ZERO,
		shadow: bool = true) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	if not shadow:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, yaw: float = 0.0, roll: float = 0.0, pitch: float = 0.0) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	st.append_from(bm, 0, Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), center))


static func _cyl(st: SurfaceTool, center: Vector3, top_r: float, bottom_r: float, height: float, segs: int = 8) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = segs
	cm.rings = 1
	st.append_from(cm, 0, Transform3D(Basis.IDENTITY, center))


static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


## Surface of revolution around Y. `profile` is an Array of Vector2(radius, y) ordered so the
## outward normal ends up facing away from the axis / upward.
static func lathe(profile: Array, segs: int = 24) -> ArrayMesh:
	var st := _st()
	for i in range(profile.size() - 1):
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		st.set_smooth_group(i)
		for s in range(segs):
			var a0 := TAU * float(s) / float(segs)
			var a1 := TAU * float(s + 1) / float(segs)
			var v00 := Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var v01 := Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var v10 := Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var v11 := Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			st.set_uv(Vector2(u0, p0.y))
			st.add_vertex(v00)
			st.set_uv(Vector2(u1, p0.y))
			st.add_vertex(v01)
			st.set_uv(Vector2(u0, p1.y))
			st.add_vertex(v10)
			st.set_uv(Vector2(u1, p0.y))
			st.add_vertex(v01)
			st.set_uv(Vector2(u1, p1.y))
			st.add_vertex(v11)
			st.set_uv(Vector2(u0, p1.y))
			st.add_vertex(v10)
	st.generate_normals()
	return st.commit()


## Lumpy low-poly boulder (about 1 m across, flattened base) used by the MultiMesh scatter.
static func rock_mesh(seed_value: int = 7) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 9
	sm.rings = 5
	var arrays := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.6
	for i in range(verts.size()):
		var v := verts[i]
		var f := 0.78 + 0.45 * (noise.get_noise_3dv(v * 2.0) * 0.5 + 0.5)
		v = v * f
		v.y = maxf(v.y, -0.32)
		v.x *= 1.15
		verts[i] = v
	var st := _st()
	st.set_smooth_group(-1)
	for i in range(idx.size()):
		var v := verts[idx[i]]
		st.set_uv(Vector2(v.x, v.z))
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Tuft of grass: 5 bent blades (2 triangles each), vertex-coloured dark base -> light tip.
static func grass_mesh() -> ArrayMesh:
	var st := _st()
	var base := Color(0.07, 0.10, 0.04)
	var tip := Color(0.20, 0.27, 0.09)
	for b in range(5):
		var yaw := TAU * float(b) / 5.0 + 0.4 * float(b % 2)
		var dir := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-dir.z, 0, dir.x)
		var h := 0.28 + 0.07 * float(b % 3)
		var w := 0.045
		var lean := 0.10
		var p0 := dir * 0.04 - side * w
		var p1 := dir * 0.04 + side * w
		var m0 := dir * (0.07 + lean * 0.4) - side * w * 0.7 + Vector3(0, h * 0.55, 0)
		var m1 := dir * (0.07 + lean * 0.4) + side * w * 0.7 + Vector3(0, h * 0.55, 0)
		var t0 := dir * (0.07 + lean) + Vector3(0, h, 0)
		for tri in [[p0, p1, m0, base, base, base.lerp(tip, 0.5)], [p1, m1, m0, base, base.lerp(tip, 0.5), base.lerp(tip, 0.5)],
				[m0, m1, t0, base.lerp(tip, 0.5), base.lerp(tip, 0.5), tip]]:
			for k in range(3):
				st.set_color(tri[3 + k])
				st.add_vertex(tri[k])
	st.set_smooth_group(-1)
	st.generate_normals()
	return st.commit()


static func tree_meshes() -> Array:
	var trunk := _st()
	_cyl(trunk, Vector3(0, 0.6, 0), 0.10, 0.17, 1.2, 6)
	var leaves := _st()
	_cyl(leaves, Vector3(0, 1.7, 0), 0.0, 1.25, 1.9, 7)
	_cyl(leaves, Vector3(0, 2.7, 0), 0.0, 0.95, 1.7, 7)
	_cyl(leaves, Vector3(0, 3.6, 0), 0.0, 0.65, 1.5, 7)
	return [_finish(trunk), _finish(leaves)]


static func scatter(parent: Node, mesh: Mesh, mat: Material, xforms: Array, colors: Array, node_name: String,
		shadow: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() == xforms.size() and colors.size() > 0
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


static func _static_body(parent: Node, body_name: String) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = body_name
	parent.add_child(sb)
	return sb


static func _shape_box(body: StaticBody3D, center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), center)
	body.add_child(cs)


static func _shape_cyl(body: StaticBody3D, center: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	cs.shape = s
	cs.position = center
	body.add_child(cs)


static func polar(angle_deg: float, radius: float, y: float = 0.0) -> Vector3:
	var a := deg_to_rad(angle_deg)
	return C + Vector3(cos(a) * radius, y, sin(a) * radius)


## True when the point lies in one of the four road corridors leaving the plaza.
static func _in_corridor(p: Vector3, half_width: float) -> bool:
	var d := p - C
	return absf(d.x) < half_width or absf(d.z) < half_width


# ─── Public entry ───────────────────────────────────────────────────

## Builds the whole hub under `root`. Returns {"lights": Array[OmniLight3D], "bases": PackedFloat32Array}
## so the owner can flicker the torches without allocating per frame.
static func build(root: Node3D) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261109
	var lights: Array[OmniLight3D] = []
	var mats := {
		"grass": material("grass", 200.0 / 3.5, Color(0.9, 0.95, 0.85), 0.95, false),
		"cobble": material("cobble", 0.75, Color(0.92, 0.93, 1.0), 0.82),
		"flags": material("flags", 0.7, Color(0.95, 0.95, 1.0), 0.8),
		"wall": material("wall", 0.8, Color(0.95, 0.95, 1.0), 0.9),
		"plaster": material("wall", 0.6, Color(1.2, 1.1, 0.95), 0.92, true, 0.6),
		"roof": material("roof", 1.1, Color(1.0, 0.9, 0.9), 0.85),
		"wood": material("wood", 1.2, Color(0.9, 0.85, 0.8), 0.78),
		"rock": material("rock", 1.0, Color.WHITE, 0.92, true, 1.2),
		"water": flat_material(Color(0.07, 0.16, 0.20), 0.08),
		"iron": flat_material(Color(0.07, 0.07, 0.08), 0.5),
		"cloth": flat_material(Color(0.42, 0.13, 0.10), 0.95),
		"glow": flat_material(Color(1.0, 0.62, 0.22), 1.0, 1.0),
		"leaf": flat_material(Color(0.08, 0.14, 0.07), 0.95),
	}
	(mats["water"] as StandardMaterial3D).metallic_specular = 0.9
	(mats["glow"] as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	(mats["glow"] as StandardMaterial3D).albedo_color = Color(1.0, 0.7, 0.3)
	var grass_mat := flat_material(Color.WHITE, 1.0)
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["grass_blades"] = grass_mat

	_ground(root, mats)
	_plaza(root, mats)
	_fountain(root, mats, lights)
	_torches(root, mats, lights)
	_walls(root, mats, rng)
	_gates(root, mats)
	_buildings(root, mats)
	_props(root, mats)
	_rocks(root, mats, rng)
	_grass(root, mats, rng)
	_trees(root, mats, rng)
	_motes(root)

	var bases := PackedFloat32Array()
	for l in lights:
		bases.append(l.light_energy)
	return {"lights": lights, "bases": bases}


# ─── Ground / plaza ─────────────────────────────────────────────────

static func _ground(root: Node3D, mats: Dictionary) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	_mi(root, pm, mats["grass"], "GroundGrass", C + Vector3(0, -0.03, 0), false)


static func _plaza(root: Node3D, mats: Dictionary) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = PLAZA_R
	disc.bottom_radius = PLAZA_R
	disc.height = 0.10
	disc.radial_segments = 56
	disc.rings = 1
	_mi(root, disc, mats["cobble"], "PlazaCobble", C + Vector3(0, -0.01, 0), false)

	# Roads leaving the plaza along both axes.
	var roads := _st()
	for k in range(4):
		var dir := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(90.0 * k))
		_box(roads, C + dir * 25.0 + Vector3(0, -0.01, 0), Vector3(32.0, 0.08, 2.8), deg_to_rad(90.0 * k))
	_mi(root, _finish(roads), mats["cobble"], "Roads", Vector3.ZERO, false)

	# Kerb stones around the rim + stepped paving under the fountain.
	var kerb := _st()
	var n := 46
	for i in range(n):
		var a := TAU * float(i) / float(n)
		var p := C + Vector3(cos(a), 0, sin(a)) * (PLAZA_R + 0.05)
		_box(kerb, p + Vector3(0, 0.06, 0), Vector3(1.3, 0.16, 0.45), -a + PI * 0.5)
	# inlaid paving ring the torches stand on
	for i in range(60):
		var a2 := TAU * float(i) / 60.0
		_box(kerb, C + Vector3(cos(a2), 0, sin(a2)) * 7.6 + Vector3(0, 0.02, 0), Vector3(0.8, 0.05, 0.52), -a2 + PI * 0.5)
	for r in [3.4, 2.7]:
		_cyl(kerb, C + Vector3(0, 0.0 + (3.4 - r) * 0.06, 0), r, r + 0.1, 0.10 + (3.4 - r) * 0.1, 40)
	_mi(root, _finish(kerb), mats["flags"], "KerbAndSteps", Vector3.ZERO)


static func _fountain(root: Node3D, mats: Dictionary, lights: Array[OmniLight3D]) -> void:
	# Basin kept at radius ~1.35 u so Jon (grid 10,8) can stand beside it and still reach the shop.
	var basin := lathe([Vector2(1.35, 0.10), Vector2(1.35, 0.50), Vector2(1.25, 0.56), Vector2(1.12, 0.50),
		Vector2(1.08, 0.34), Vector2(0.0, 0.34)], 28)
	_mi(root, basin, mats["wall"], "FountainBasin", C)
	var column := lathe([Vector2(0.34, 0.3), Vector2(0.28, 0.45), Vector2(0.18, 0.85), Vector2(0.15, 1.15),
		Vector2(0.30, 1.22), Vector2(0.56, 1.36), Vector2(0.60, 1.52), Vector2(0.50, 1.49), Vector2(0.0, 1.38)], 24)
	_mi(root, column, mats["wall"], "FountainColumn", C)
	var water := CylinderMesh.new()
	water.top_radius = 1.12
	water.bottom_radius = 1.12
	water.height = 0.02
	water.radial_segments = 28
	water.rings = 1
	_mi(root, water, mats["water"], "FountainWater", C + Vector3(0, 0.44, 0), false)
	var orb := SphereMesh.new()
	orb.radius = 0.14
	orb.height = 0.28
	orb.radial_segments = 10
	orb.rings = 5
	_mi(root, orb, mats["glow"], "FountainOrb", C + Vector3(0, 1.72, 0), false)

	var l := OmniLight3D.new()
	l.name = "FountainLight"
	l.light_color = Color(1.0, 0.72, 0.38)
	l.light_energy = 2.0
	l.light_specular = 0.3
	l.omni_range = 10.0
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.position = C + Vector3(0, 2.0, 0)
	root.add_child(l)
	lights.append(l)

	var body := _static_body(root, "FountainBody")
	_shape_cyl(body, C + Vector3(0, 0.8, 0), 1.38, 1.6)


static func _torches(root: Node3D, mats: Dictionary, lights: Array[OmniLight3D]) -> void:
	var posts := _st()
	var flames: Array = []
	for k in range(6):
		var p := polar(30.0 + 60.0 * k, 7.6)
		_cyl(posts, p + Vector3(0, 0.55, 0), 0.04, 0.06, 1.1, 7)
		_cyl(posts, p + Vector3(0, 1.14, 0), 0.12, 0.05, 0.14, 8)
		_cyl(posts, p + Vector3(0, 0.04, 0), 0.13, 0.15, 0.08, 8)
		flames.append(Transform3D(Basis.IDENTITY, p + Vector3(0, 1.32, 0)))
		var l := OmniLight3D.new()
		l.name = "TorchLight%d" % k
		l.light_color = Color(1.0, 0.58, 0.22)
		l.light_energy = 1.7
		l.omni_range = 5.5
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		l.position = p + Vector3(0, 1.6, 0)
		root.add_child(l)
		lights.append(l)
		var cp := CPUParticles3D.new()
		cp.name = "TorchSparks%d" % k
		cp.amount = 6
		cp.lifetime = 1.1
		cp.direction = Vector3.UP
		cp.spread = 18.0
		cp.gravity = Vector3(0, 0.5, 0)
		cp.initial_velocity_min = 0.3
		cp.initial_velocity_max = 0.7
		var qm := QuadMesh.new()
		qm.size = Vector2(0.03, 0.03)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.albedo_color = Color(1.0, 0.6, 0.2)
		qm.material = qmat
		cp.mesh = qm
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cp.position = p + Vector3(0, 1.4, 0)
		root.add_child(cp)
	_mi(root, _finish(posts), mats["wood"], "TorchPosts", Vector3.ZERO)
	var fm := CylinderMesh.new()
	fm.top_radius = 0.0
	fm.bottom_radius = 0.075
	fm.height = 0.24
	fm.radial_segments = 6
	fm.rings = 1
	scatter(root, fm, mats["glow"], flames, [], "TorchFlames")


# ─── Walls, gates, buildings ────────────────────────────────────────

static func _walls(root: Node3D, mats: Dictionary, rng: RandomNumberGenerator) -> void:
	var st := _st()
	var body := _static_body(root, "WallBody")
	var step := 6.5
	var a := 0.0
	while a < 360.0:
		var near_gap := false
		for k in range(4):
			var d := absf(fposmod(a - 90.0 * k + 180.0, 360.0) - 180.0)
			if d < 11.0:
				near_gap = true
		a += step
		var ang := a - step
		if near_gap or rng.randf() < 0.12:
			continue
		var p := polar(ang, WALL_R)
		var south := p.z > C.z + 3.0
		var h := rng.randf_range(0.45, 0.8)
		if south:
			h = minf(h, 0.45)
		var yaw := -deg_to_rad(ang) + PI * 0.5
		var size := Vector3(0.55, h, 1.5)
		_box(st, p + Vector3(0, h * 0.5 - 0.04, 0), size, yaw)
		_shape_box(body, p + Vector3(0, h * 0.5, 0), size, yaw)
		if not south and rng.randf() < 0.35:
			_box(st, p + Vector3(0, h + 0.1, 0), Vector3(0.42, 0.22, 0.8), yaw + rng.randf_range(-0.12, 0.12))
	# Fallen blocks / rubble along the wall foot.
	for i in range(26):
		var ang := rng.randf() * 360.0
		var p := polar(ang, WALL_R + rng.randf_range(-1.2, 1.4))
		if _in_corridor(p, 1.6):
			continue
		var s := rng.randf_range(0.16, 0.34)
		_box(st, p + Vector3(0, s * 0.3, 0), Vector3(s, s * 0.7, s * 1.3), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
	_mi(root, _finish(st), mats["wall"], "RuinWalls", Vector3.ZERO)


static func _gates(root: Node3D, mats: Dictionary) -> void:
	var st := _st()
	var body := _static_body(root, "GateBody")
	# West and east arches stand in the gaps of the wall ring (tangent = Z axis there).
	for k in range(2):
		var centre := polar(180.0 * k, WALL_R)
		for side in [-1.0, 1.0]:
			var broken: bool = (k == 1 and side > 0.0)
			var ph := 1.3 if broken else 2.1
			var pp: Vector3 = centre + Vector3(0, 0, 1.6 * side)
			_box(st, pp + Vector3(0, ph * 0.5 - 0.03, 0), Vector3(0.6, ph, 0.6))
			_box(st, pp + Vector3(0, ph + 0.06, 0), Vector3(0.74, 0.16, 0.74))
			_box(st, pp + Vector3(0, 0.1, 0), Vector3(0.8, 0.2, 0.8))
			_shape_box(body, pp + Vector3(0, ph * 0.5, 0), Vector3(0.65, ph, 0.65))
		if k == 0:
			_box(st, centre + Vector3(0, 2.3, 0), Vector3(0.7, 0.42, 3.9), 0.0, 0.03)
		else:
			_box(st, centre + Vector3(0, 0.18, 0.8), Vector3(0.7, 0.32, 0.9), 0.3, 0.1)
			_box(st, centre + Vector3(0.4, 0.12, 1.9), Vector3(0.45, 0.24, 0.5), 0.9)
	# South gap: two low posts; north gap: sign post.
	for side in [-1.0, 1.0]:
		var sp := polar(90.0, WALL_R) + Vector3(1.8 * side, 0, 0)
		_box(st, sp + Vector3(0, 0.3, 0), Vector3(0.34, 0.6, 0.34))
		_box(st, sp + Vector3(0, 0.64, 0), Vector3(0.42, 0.1, 0.42))
	_mi(root, _finish(st), mats["wall"], "RuinGates", Vector3.ZERO)

	var wood := _st()
	var np := polar(270.0, WALL_R)
	_box(wood, np + Vector3(0, 0.8, 0), Vector3(0.09, 1.6, 0.09))
	_box(wood, np + Vector3(0.3, 1.3, 0.05), Vector3(0.72, 0.26, 0.05))
	_box(wood, np + Vector3(-0.26, 1.0, 0.05), Vector3(0.62, 0.22, 0.05), 0.0, 0.04)
	_mi(root, _finish(wood), mats["wood"], "SignPost", Vector3.ZERO)


## One timber-and-plaster house. Dimensions are metres-ish in WORLD units already scaled for the
## miniatures (a hero is ~0.9 u tall, so wall_h 1.8 u ~ 3.4 m of a 1.7 m person).
static func _building(plaster: SurfaceTool, timber: SurfaceTool, roof: SurfaceTool, glow: SurfaceTool,
		centre: Vector3, w: float, d: float, wall_h: float, pitch_deg: float, doors_x: float) -> void:
	_box(plaster, centre + Vector3(0, wall_h * 0.5, 0), Vector3(w, wall_h, d))
	var tan_p := tan(deg_to_rad(pitch_deg))
	var rise := (d * 0.5) * tan_p
	var run := d * 0.5 + 0.3
	var slope := run / cos(deg_to_rad(pitch_deg))
	for s in [-1.0, 1.0]:
		_box(roof, centre + Vector3(0, wall_h + rise + 0.07 - run * 0.5 * tan_p, run * 0.5 * s), Vector3(w + 0.5, 0.14, slope),
			0.0, 0.0, deg_to_rad(pitch_deg) * s)
	var pm := PrismMesh.new()
	pm.size = Vector3(d, rise, 0.25)
	for sx in [-1.0, 1.0]:
		plaster.append_from(pm, 0, Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)), centre + Vector3((w * 0.5 - 0.06) * sx, wall_h + rise * 0.5, 0)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(timber, centre + Vector3((w * 0.5) * sx, wall_h * 0.5, (d * 0.5) * sz), Vector3(0.18, wall_h + 0.06, 0.18))
	_box(timber, centre + Vector3(0, wall_h - 0.07, d * 0.5 + 0.02), Vector3(w, 0.13, 0.09))
	_box(timber, centre + Vector3(0, 0.7, d * 0.5 + 0.02), Vector3(w, 0.1, 0.07))
	_box(timber, centre + Vector3(doors_x, 0.6, d * 0.5 + 0.03), Vector3(0.62, 1.2, 0.09))
	_box(timber, centre + Vector3(doors_x, 1.28, d * 0.5 + 0.04), Vector3(0.8, 0.1, 0.12))
	for wx in [-w * 0.3, w * 0.3]:
		if absf(wx - doors_x) > 0.9:
			_box(glow, centre + Vector3(wx, 1.05, d * 0.5 + 0.03), Vector3(0.46, 0.38, 0.05))
			_box(timber, centre + Vector3(wx, 1.05, d * 0.5 + 0.05), Vector3(0.06, 0.42, 0.04))
			_box(timber, centre + Vector3(wx, 1.05, d * 0.5 + 0.05), Vector3(0.52, 0.05, 0.04))
	_box(plaster, centre + Vector3(w * 0.28, wall_h + rise + 0.35, -d * 0.15), Vector3(0.42, 1.2, 0.42))


static func _buildings(root: Node3D, mats: Dictionary) -> void:
	var plaster := _st()
	var timber := _st()
	var roof := _st()
	var glow := _st()
	_building(plaster, timber, roof, glow, Vector3(4.5, 0, -5.4), 5.0, 3.6, 1.8, 34.0, 0.7)
	_building(plaster, timber, roof, glow, Vector3(15.5, 0, -5.2), 4.0, 3.2, 1.7, 32.0, -0.6)
	# shop awning
	_box(timber, Vector3(15.5, 1.42, -3.1), Vector3(3.4, 0.06, 0.9), 0.0, 0.0, deg_to_rad(18.0))
	for sx in [-1.55, 1.55]:
		_box(timber, Vector3(15.5 + sx, 0.65, -2.7), Vector3(0.08, 1.3, 0.08))
	_mi(root, _finish(plaster), mats["plaster"], "BuildingWalls", Vector3.ZERO)
	_mi(root, _finish(timber), mats["wood"], "BuildingTimber", Vector3.ZERO)
	_mi(root, _finish(roof), mats["roof"], "BuildingRoofs", Vector3.ZERO)
	_mi(root, _finish(glow), mats["glow"], "BuildingWindows", Vector3.ZERO, false)
	var body := _static_body(root, "BuildingBody")
	_shape_box(body, Vector3(4.5, 1.2, -5.4), Vector3(5.0, 2.4, 3.6))
	_shape_box(body, Vector3(15.5, 1.2, -5.2), Vector3(4.0, 2.4, 3.2))


# ─── Props ──────────────────────────────────────────────────────────

static func _props(root: Node3D, mats: Dictionary) -> void:
	var body := _static_body(root, "PropBody")
	var kb := 0.55  # barrels/crates/benches are modelled at human size and scaled to the miniatures
	var barrel := lathe([Vector2(0.0, 0.0), Vector2(0.23, 0.0), Vector2(0.29, 0.14), Vector2(0.34, 0.45),
		Vector2(0.29, 0.78), Vector2(0.25, 0.9), Vector2(0.0, 0.9)], 12)
	var bx: Array = []
	for pr in [[238.0, 10.2], [245.0, 10.3], [296.0, 10.1], [303.0, 10.25], [308.0, 9.9], [28.0, 10.3], [152.0, 10.4]]:
		var p := polar(pr[0], pr[1])
		bx.append(Transform3D(Basis.from_euler(Vector3(0, pr[0], 0)).scaled(Vector3(kb, kb, kb)), p))
		_shape_cyl(body, p + Vector3(0, 0.25, 0), 0.19, 0.5)
	scatter(root, barrel, mats["wood"], bx, [], "Barrels", true)

	var crate := BoxMesh.new()
	crate.size = Vector3(0.75, 0.75, 0.75)
	var cx: Array = []
	for cr in [[256.0, 10.3, 0.0, 0.0], [256.0, 10.3, 0.41, 0.5], [258.5, 9.3, 0.0, 0.2], [283.0, 10.3, 0.0, 0.3],
			[285.0, 9.7, 0.0, 0.9], [283.5, 10.3, 0.41, 0.1], [128.0, 10.3, 0.0, 0.6]]:
		var p := polar(cr[0], cr[1], cr[2] + 0.2)
		cx.append(Transform3D(Basis.from_euler(Vector3(0, cr[3], 0)).scaled(Vector3(kb, kb, kb)), p))
		_shape_box(body, p, Vector3(0.41, 0.41, 0.41), cr[3])
	scatter(root, crate, mats["wood"], cx, [], "Crates", true)

	var bench := _st()
	_box(bench, Vector3(0, 0.48, 0), Vector3(1.9, 0.09, 0.46))
	_box(bench, Vector3(0.7, 0.23, 0), Vector3(0.12, 0.46, 0.4))
	_box(bench, Vector3(-0.7, 0.23, 0), Vector3(0.12, 0.46, 0.4))
	_box(bench, Vector3(0, 0.82, -0.21), Vector3(1.9, 0.34, 0.07))
	var benches: Array = []
	for ang in [45.0, 135.0, 225.0, 315.0]:
		var p := polar(ang, 6.0)
		var basis := Basis.from_euler(Vector3(0, -deg_to_rad(ang) + PI * 0.5 + PI, 0)).scaled(Vector3(kb, kb, kb))
		benches.append(Transform3D(basis, p))
		_shape_box(body, p + Vector3(0, 0.25, 0), Vector3(1.05, 0.5, 0.28), -deg_to_rad(ang) + PI * 0.5)
	scatter(root, _finish(bench), mats["wood"], benches, [], "Benches", true)

	# Market stall on the east side of the plaza.
	var stall := _st()
	var cloth := _st()
	var sc := polar(18.0, 7.4)
	var sy := -deg_to_rad(18.0) + PI * 0.5
	for sx in [-0.8, 0.8]:
		for sz in [-0.4, 0.4]:
			var off := Vector3(sx, 0, sz).rotated(Vector3.UP, sy)
			_box(stall, sc + off + Vector3(0, 0.6, 0), Vector3(0.07, 1.2, 0.07))
	_box(stall, sc + Vector3(0, 0.46, 0.05).rotated(Vector3.UP, sy), Vector3(1.4, 0.06, 0.55), sy)
	_box(stall, sc + Vector3(0, 0.22, 0.05).rotated(Vector3.UP, sy), Vector3(1.3, 0.44, 0.4), sy)
	_box(cloth, sc + Vector3(0, 1.25, 0).rotated(Vector3.UP, sy), Vector3(1.9, 0.04, 1.1), sy)
	_mi(root, _finish(stall), mats["wood"], "StallWood", Vector3.ZERO)
	_mi(root, _finish(cloth), mats["cloth"], "StallAwning", Vector3.ZERO)
	_shape_box(body, sc + Vector3(0, 0.25, 0.05).rotated(Vector3.UP, sy), Vector3(1.4, 0.5, 0.55), sy)


# ─── Scatter (MultiMesh) ────────────────────────────────────────────

static func _rocks(root: Node3D, mats: Dictionary, rng: RandomNumberGenerator) -> void:
	var xf: Array = []
	var col: Array = []
	for i in range(72):
		var inner := i < 30
		var r := rng.randf_range(8.7, 11.3) if inner else rng.randf_range(12.5, 34.0)
		var p := polar(rng.randf() * 360.0, r)
		if _in_corridor(p, 1.7) and r < 26.0:
			continue
		var s := rng.randf_range(0.10, 0.28) if inner else rng.randf_range(0.4, 1.5)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
		basis = basis.scaled(Vector3(s * rng.randf_range(0.8, 1.3), s * rng.randf_range(0.6, 1.0), s * rng.randf_range(0.8, 1.3)))
		xf.append(Transform3D(basis, p + Vector3(0, s * 0.15, 0)))
		var v := rng.randf_range(0.7, 1.2)
		col.append(Color(v, v * 0.98, v * 0.94))
	scatter(root, rock_mesh(11), mats["rock"], xf, col, "Rocks", true)


static func _grass(root: Node3D, mats: Dictionary, rng: RandomNumberGenerator) -> void:
	var xf: Array = []
	var col: Array = []
	var tries := 0
	while xf.size() < 1300 and tries < 6000:
		tries += 1
		var a := rng.randf() * 360.0
		var r := rng.randf_range(8.2, 9.0) if xf.size() < 90 else (9.2 + 24.0 * pow(rng.randf(), 0.8))
		var p := polar(a, r)
		if r > 9.1 and _in_corridor(p, 1.5) and r < 22.0:
			continue
		if absf(r - WALL_R) < 0.35:
			continue
		var s := rng.randf_range(0.6, 1.2)
		var basis := Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s))
		xf.append(Transform3D(basis, p))
		var v := rng.randf_range(0.65, 1.25)
		col.append(Color(v, v, v * rng.randf_range(0.8, 1.1)))
	scatter(root, grass_mesh(), mats["grass_blades"], xf, col, "GrassTufts", false)


static func _trees(root: Node3D, mats: Dictionary, rng: RandomNumberGenerator) -> void:
	var xf: Array = []
	var tries := 0
	while xf.size() < 26 and tries < 400:
		tries += 1
		var p := polar(rng.randf() * 360.0, rng.randf_range(15.5, 38.0))
		if _in_corridor(p, 3.2) and (p - C).length() < 30.0:
			continue
		# keep clear of the two buildings
		if p.z < -1.0 and p.z > -10.0 and (absf(p.x - 4.5) < 5.0 or absf(p.x - 15.5) < 4.0):
			continue
		var s := rng.randf_range(0.7, 1.2)
		var basis := Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s, s))
		xf.append(Transform3D(basis, p))
	var parts := tree_meshes()
	scatter(root, parts[0], mats["wood"], xf, [], "TreeTrunks", true)
	scatter(root, parts[1], mats["leaf"], xf, [], "TreeLeaves", true)


static func _motes(root: Node3D) -> void:
	var cp := CPUParticles3D.new()
	cp.name = "Fireflies"
	cp.amount = 44
	cp.lifetime = 7.0
	cp.preprocess = 7.0
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(11.0, 1.2, 11.0)
	cp.direction = Vector3(0, 1, 0)
	cp.spread = 180.0
	cp.gravity = Vector3.ZERO
	cp.initial_velocity_min = 0.05
	cp.initial_velocity_max = 0.25
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.85, 0.45)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.8, 0.4)
	m.emission_energy_multiplier = 3.0
	qm.material = m
	cp.mesh = qm
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cp.position = C + Vector3(0, 1.4, 0)
	root.add_child(cp)
