class_name RefreshmentShop
extends StaticBody2D
## Shared base for museum refreshment carts (WaterShop and IceCreamShop).

const COLLISION_OFFSET := Vector2(0.0, -10.0)
const PURCHASE_DISTANCE := 48.0

var structure_type := "shop"
var _cart_texture: Texture2D
var _collision_size := Vector2(104.0, 76.0)
var _draw_width := 122.0
var _shadow_radius := 54.0

func _configure_cart(
	kind: String,
	texture: Texture2D,
	collision_size: Vector2,
	draw_width: float,
	shadow_radius: float
) -> void:
	structure_type = kind
	_cart_texture = texture
	_collision_size = collision_size
	_draw_width = draw_width
	_shadow_radius = shadow_radius

func _ready() -> void:
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = int(round(global_position.y + COLLISION_OFFSET.y + _collision_size.y * 0.5))
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = _collision_size
	collision.shape = shape
	collision.position = COLLISION_OFFSET
	add_child(collision)
	queue_redraw()

func player_is_next_to(player_position: Vector2) -> bool:
	return world_rect().grow(PURCHASE_DISTANCE).has_point(player_position)

func world_rect() -> Rect2:
	return Rect2(global_position + COLLISION_OFFSET - _collision_size * 0.5, _collision_size)

func _draw() -> void:
	if _cart_texture == null:
		return
	var bottom_y := COLLISION_OFFSET.y + _collision_size.y * 0.5 + 4.0
	draw_set_transform(Vector2(-2.0, bottom_y - 4.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, _shadow_radius, Color(0.25, 0.22, 0.17, 0.19))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var draw_h := _draw_width * float(_cart_texture.get_height()) / float(_cart_texture.get_width())
	draw_texture_rect(
		_cart_texture,
		Rect2(Vector2(-_draw_width * 0.5 + 2.0, bottom_y - draw_h), Vector2(_draw_width, draw_h)),
		false
	)
