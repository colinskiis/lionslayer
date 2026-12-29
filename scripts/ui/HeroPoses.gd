extends RefCounted

# The seated wolf and eagle have their own sheet. Only the duo shares a seat.
const MARKET := {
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
			textures.append(region(poses[id][0], poses[id][1]))
	return textures
