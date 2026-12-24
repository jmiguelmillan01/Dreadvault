class_name ContactShadow
extends MeshInstance3D

# Soft blob shadow glued to the floor. Shrinks and fades when the character hops, which
# "grounds" the exaggerated bounce/jump animations so they stop looking like floating.

var _follow: Node3D = null
var _base_y: float = 0.0
var _radius: float = 0.6
var _mat: StandardMaterial3D = null


func setup(follow_node: Node3D, radius: float) -> void:
	_follow = follow_node
	_base_y = follow_node.position.y if follow_node != null else 0.0
	_radius = radius

	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mesh = quad

	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.0, 0.0, 0.0, 0.62))
	grad.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64

	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_texture = tex
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = Vector3(0.0, 0.035, 0.0)
	scale = Vector3(_radius, 1.0, _radius)


func _process(_delta: float) -> void:
	if _follow == null or not is_instance_valid(_follow):
		return
	var lift: float = maxf(_follow.position.y - _base_y, 0.0)
	var k: float = clampf(1.0 - lift * 0.9, 0.35, 1.0)
	scale = Vector3(_radius * k, 1.0, _radius * k)
	_mat.albedo_color.a = clampf(0.45 + 0.55 * k, 0.0, 1.0)
