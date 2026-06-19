package noise

perlin_sample_fba_2d :: proc(
	noise: ^Perlin,
	x, y: f64,
	octave_count: u32 = 1,
) -> (
	res: f64,
) {
    amplitude, frequency := noise.amplitude, noise.frequency
	for _ in 0 ..< octave_count {
		res += amplitude * perlin_sample_2d(noise, x * frequency, y * frequency)
		amplitude *= 0.5
		frequency *= 2.0
	}
    
    return
}
