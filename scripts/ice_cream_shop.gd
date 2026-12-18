class_name IceCreamShop
extends "res://scripts/refreshment_shop.gd"

const CART_TEXTURE := preload("res://assets/scene/props/ice_cream_cart.png")
const COLLISION_SIZE := Vector2(110.0, 78.0)

func _init() -> void:
	_configure_cart("ice_cream_shop", CART_TEXTURE, COLLISION_SIZE, 126.0, 56.0)
