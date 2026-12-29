extends RefCounted

# The seated wolf and eagle have their own sheet. Only the duo shares a seat.
const MARKET := {
	"badger": ["badger", Rect2(16,0,571,620)],
	"tiger": ["shop1", Rect2(60,0,500,607)],
	"chimp": ["shop1", Rect2(710,0,480,615)],
	"wolf": ["shop1", Rect2(50,608,510,646)],
	"eagle": ["shop1", Rect2(692,627,470,627)],
	"armadillo": ["shop2", Rect2(0,0,512,512)],
	"shark": ["shop2", Rect2(512,0,512,512)],
	"anteater": ["shop2", Rect2(1024,0,512,512)],
	"python": ["shop2", Rect2(0,512,512,512)],
	"duo": ["shop2", Rect2(512,512,512,512)]
}
const REST := {
	"badger": ["badger", Rect2(630,150,620,420)],
	"tiger": ["rest1", Rect2(0,0,627,614)],
	"chimp": ["rest1", Rect2(627,0,627,614)],
	"wolf": ["rest_pair", Rect2(0,0,874,860)],
	"eagle": ["rest_pair", Rect2(879,0,895,860)],
	"armadillo": ["rest2", Rect2(0,0,514,512)],
	"shark": ["rest2", Rect2(514,0,504,512)],
	"anteater": ["rest2", Rect2(1018,0,518,512)],
	"python": ["rest2", Rect2(0,580,500,390)],
	"duo": ["rest2", Rect2(500,580,640,390)]
}

static func region(sheet: String, rect: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = UITheme.load_tex("res://assets/art/market/%s.png" % sheet)
	texture.region = rect
	texture.filter_clip = true
	return texture

# Clip the extra fire painted behind Bristle so he can sleep beside the party fire.
static func _sleeping_badger(pose: AtlasTexture) -> MeshTexture:
	var outline := PackedVector2Array([
		Vector2(630,150), Vector2(850,150), Vector2(869,191), Vector2(905,197),
		Vector2(942,226), Vector2(962,244), Vector2(1010,240), Vector2(1055,244),
		Vector2(1094,258), Vector2(1120,271), Vector2(1163,307), Vector2(1250,348),
		Vector2(1250,570), Vector2(630,570)
	])
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	for point in outline:
		var local := point - pose.region.position
		vertices.append(Vector3(local.x, local.y, 0))
		uv.append(point / pose.atlas.get_size())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(outline)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var texture := MeshTexture.new()
	texture.base_texture = pose.atlas
	texture.image_size = pose.region.size
	texture.mesh = mesh
	return texture

static func gather(local_id: String, coop, resting: bool) -> Array[Texture2D]:
	var roster := [local_id]
	if coop and coop.active:
		for i in coop.party_ids.size():
			if i != coop.my_slot:
				roster.append(coop.party_ids[i])
	var poses := REST if resting else MARKET
	var textures: Array[Texture2D] = []
	for id in roster:
		if poses.has(id):
			var pose := region(poses[id][0], poses[id][1])
			textures.append(_sleeping_badger(pose) if resting and id == "badger" else pose)
	return textures
