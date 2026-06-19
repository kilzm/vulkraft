package noise

import "core:log"
_ :: log

Spline_Point :: distinct [2]f64

Spline :: struct {
	y0:      f64,
	y1:      f64,
	points:  []Spline_Point,
	_points: [20]Spline_Point,
}


spline_init :: proc(spline: ^Spline, y0, y1: f64, intermediate: ..Spline_Point) {
	assert(len(intermediate) <= len(spline._points))
	spline.y0 = y0
	spline.y1 = y1
	for point, i in intermediate {
		spline._points[i] = point
	}
	spline.points = spline._points[:len(intermediate)]
}

spline_interpolate :: proc(spline: ^Spline, x: f64) -> f64 {
	x0, y0 := f64(-1), spline.y0

	for point in spline.points {
		x1, y1 := point.x, point.y
		if x <= x1 {
			return lerp((x - x0) / (x1 - x0), y0, y1)
		}
		x0, y0 = x1, y1
	}

	x1, y1 := f64(1), spline.y1
    return lerp((x - x0) / (x1 - x0), y0, y1)
}

