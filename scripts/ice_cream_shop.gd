class_name IceCreamShop
extends StaticBody2D

const CART_TEXTURE := preload("res://assets/scene/props/ice_cream_cart.png")
const COLLISION_SIZE := Vector2(110.0, 78.0)
const COLLISION_OFFSET := Vector2(0.0, -10.0)
const PURCHASE_DISTANCE := 48.0
var structure_type := "ice_cream_shop"

func _ready() -> void:
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = int(round(global_position.y + COLLISION_OFFSET.y + COLLISION_SIZE.y * 0.5))
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = COLLISION_SIZE
	collision.shape = shape
	collision.position = COLLISION_OFFSET
	add_child(collision)
	queue_redraw()

func player_is_next_to(player_position: Vector2) -> bool:
	return world_rect().grow(PURCHASE_DISTANCE).has_point(player_position)

func world_rect() -> Rect2:
	return Rect2(global_position + COLLISION_OFFSET - COLLISION_SIZE * 0.5, COLLISION_SIZE)

func _draw() -> void:
	var bottom_y := COLLISION_OFFSET.y + COLLISION_SIZE.y * 0.5 + 4.0
	draw_set_transform(Vector2(-2.0, bottom_y - 4.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 56.0, Color(0.25, 0.22, 0.17, 0.19))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var draw_w := 126.0
	var draw_h := draw_w * float(CART_TEXTURE.get_height()) / float(CART_TEXTURE.get_width())
	draw_texture_rect(CART_TEXTURE, Rect2(Vector2(-draw_w * 0.5 + 2.0, bottom_y - draw_h), Vector2(draw_w, draw_h)), false)
