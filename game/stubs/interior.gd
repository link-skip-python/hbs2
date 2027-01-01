class_name Interior

static var _puff_look: GradientTexture2D

static func _puff() -> GradientTexture2D:
	if not _puff_look:
		_puff_look = GradientTexture2D.new()
		_puff_look.fill = GradientTexture2D.FILL_RADIAL
		_puff_look.fill_from = Vector2(0.5, 0.5)
		_puff_look.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_puff_look.gradient = g
	return _puff_look
