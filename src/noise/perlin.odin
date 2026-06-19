package noise
// improved perlin noise based on https://cs.nyu.edu/~perlin/noise/

import "core:math"
import "core:math/rand"

Perlin :: struct {
	permutation:          [512]i32,
	frequency, amplitude: f64,
}

perlin_init :: proc(noise: ^Perlin, seed: u64, frequency, amplitude: f64) {
	rand.reset(seed)
	copy(noise.permutation[:], id_permutation[:])
	rand.shuffle(noise.permutation[:256])
	copy(noise.permutation[256:], noise.permutation[:256])
    noise.amplitude = amplitude
    noise.frequency = frequency
}

perlin_sample_2d :: proc(noise: ^Perlin, x, y: f64) -> (res: f64) {
	p := noise.permutation[:]
	x, y := x, y
	xfloor, yfloor := math.floor(x), math.floor(y)
	xunit, yunit := i32(xfloor) & 255, i32(yfloor) & 255
	x, y = x - xfloor, y - yfloor
	u, v := fade(x), fade(y)

	a := p[xunit] + yunit
	aa := p[a]
	ab := p[a + 1]
	b := p[xunit + 1] + yunit
	ba := p[b]
	bb := p[b + 1]

	res = lerp(
		v,
		lerp(u, grad_2d(p[aa], x, y), grad_2d(p[ba], x - 1, y)),
		lerp(u, grad_2d(p[ab], x, y - 1), grad_2d(p[bb], x - 1, y - 1)),
	)

	return
}

@(private)
fade :: #force_inline proc(t: f64) -> f64 {
	return t * t * t * (t * (t * 6 - 15) + 10)
}

@(private)
lerp :: #force_inline proc(t, a, b: f64) -> f64 {
	return a + t * (b - a)
}

@(private)
grad_2d :: #force_inline proc(hash: i32, x, y: f64) -> f64 {
	h := hash & 7
	u, v: f64
	if h < 4 {
		u, v = x, y
	} else {
		u, v = y, x
	}

	return (u if (h & 1) == 0 else -u) + (v if (h & 2) == 0 else -v)
}


@(private)
id_permutation: [256]i32

@(init, private)
init_id_permutation :: proc "contextless" () {
	for &v, i in id_permutation {
		v = i32(i)
	}
}
