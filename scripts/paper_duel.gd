extends RefCounted

const ART := preload("res://assets/boss/paper_duel.gdshader")
const NAME_SLIP := preload("res://assets/boss/mirror_name.svg")
const PIECES := {
	"shadow_cutter": preload("res://assets/boss/scissors.svg"),
	"vermilion_palanquin": preload("res://assets/boss/bridal_shadow.svg"),
}
const ROLES := ["soul_lantern", "shadow_cutter", "vermilion_palanquin"]


static func pose(art: ShaderMaterial, phase: String, elapsed: float, motion: int) -> void:
	art.set_shader_parameter("breath", sin(elapsed * 2.5) * 0.5 * motion if phase in ["word","intro"] else 0.0)
	art.set_shader_parameter("intro", 1.0 - smoothstep(0.0, 1.35, elapsed) if phase == "intro" else 0.0)
