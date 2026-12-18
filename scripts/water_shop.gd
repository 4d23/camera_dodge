class_name WaterShop
extends "res://scripts/refreshment_shop.gd"

const CART_TEXTURE := preload("res://assets/scene/props/water_cart.png")
const COLLISION_SIZE := Vector2(104.0, 76.0)

func _init() -> void:
	_configure_cart("water_shop", CART_TEXTURE, COLLISION_SIZE, 122.0, 54.0)
