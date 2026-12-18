extends RefCounted

const Campaign := preload("res://scripts/campaign.gd")
const PREVIEW := preload("res://assets/scenery/preview.gdshader")
const PROJECTED := preload("res://assets/scenery/projected.gdshader")
const SCENE_DEFINE := "#define SCENERY_ID 0"
const REGIONS := preload("res://assets/scenery/motion_regions.svg")
const BELL_MASK := preload("res://assets/scenery/bell_mask.svg")
const MODES := ["靜態背景", "簡化動態", "完整動態"]
const PAPER_STAGES := ["paper-ferry", "paper-alley", "paper-shrine"]
# Stable artwork IDs for the shaders, independent of campaign ordering.
const LOCATIONS := [
	"platform", "last-train", "ticket-hall", "gate", "banquet", "belfry",
	"wharf", "theater", "beacon", "paper-ferry", "paper-alley", "paper-shrine", "printshop"
]


static var _projected := {}
static var _previews := {}


static func shader_for(stage: int, projected: bool) -> Shader:
	var cache := _projected if projected else _previews
	if not cache.has(stage):
		var location := LOCATIONS.find(Campaign.STAGES[stage].id)
		assert(location >= 0, "Missing scenery ID")
		var template: Shader = PROJECTED if projected else PREVIEW
		assert(template.code.contains(SCENE_DEFINE))
		if location == 0:
			cache[stage] = template
		else:
			var shader := Shader.new()
			shader.code = template.code.replace(SCENE_DEFINE, "#define SCENERY_ID %d" % location)
			cache[stage] = shader
	return cache[stage]


static func preview() -> ShaderMaterial:
	return ShaderMaterial.new()


static func select(mat: ShaderMaterial, stage: int, projected := false) -> void:
	var id: String = Campaign.STAGES[stage].id
	mat.shader = shader_for(stage, projected)
	mat.set_shader_parameter("artwork", Campaign.STAGES[stage].picture)
	if id in ["wharf", "theater", "paper-ferry", "paper-shrine"]:
		mat.set_shader_parameter("motion_regions", REGIONS)
	if id == "belfry":
		mat.set_shader_parameter("bell_mask", BELL_MASK)
	mat.set_shader_parameter("location_index", LOCATIONS.find(id))
	mat.set_shader_parameter("district", PAPER_STAGES.find(id))


static func omen_at(seconds: float) -> float:
	return sin(seconds * PI / 0.8) if seconds > 0.0 and seconds < 0.8 else 0.0


static func advance(mat: ShaderMaterial, mode: int, seconds: float, event := 0.0) -> void:
	mat.set_shader_parameter("movement", 0.5 * mode)
	mat.set_shader_parameter("clock_s", seconds if mode > 0 else 0.0)
	mat.set_shader_parameter("omen", event if mode == 2 else 0.0)
