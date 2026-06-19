package vulkraft

import "core:log"
_ :: log

import "core:math"

import blk "blocks/block"
import "noise"

import "blocks"
_ :: blocks // initializes all block types

Noise_Usage :: enum u8 {
	Continentalness,
	Erosion,
	Peaks_Valleys,
	Vegetation,
}

_hash64 :: proc(x: u64) -> u64 {
	x := x
	x = (x ~ (x >> 30)) * 0xbf58476d1ce4e5b9
	x = (x ~ (x >> 27)) * 0x94d049bb133111eb
	x = x ~ (x >> 31)
	return x
}

worldgen_init :: proc(world: ^World) {
	perlins := &world.perlin_noises
	s0 := world.seed
	noise.perlin_init(&perlins[.Continentalness], s0, 0.002, 1)
	s1 := _hash64(s0)
	noise.perlin_init(&perlins[.Erosion], s1, 0.004, 1)
	s2 := _hash64(s1)
	noise.perlin_init(&perlins[.Peaks_Valleys], s2, 0.03, 0.8)
	s3 := _hash64(s2)
	noise.perlin_init(&perlins[.Vegetation], s3, 0.02, 1)

	splines := &world.splines
	noise.spline_init(
		&splines[.Continentalness],
		-20,
		80,
		{-0.4, -20},
		{-0.3, 10},
		{0.1, 10},
		{0.3, 80},
	)
	noise.spline_init(&splines[.Erosion], 1, 0, {-0.8, 1}, {0.6, 0})
	noise.spline_init(&splines[.Peaks_Valleys], -15, 15)
	noise.spline_init(
		&splines[.Vegetation],
		1,
		10,
		{-0.95, 2},
		{-0.9, 1},
		{-0.9, 0},
		{-0.1, 0},
		{0, 1},
		{0.1, 0},
		{0.3, 0},
        {0.3, 2},
		{0.6, 3},
		{0.9, 2},
		{0.9, 10},
	)
}

worldgen_get_noise_value_2d :: proc(
	world: ^World,
	usage: Noise_Usage,
	x, y: f64,
	octaves: u32,
) -> f64 {
	n := noise.perlin_sample_fba_2d(&world.perlin_noises[usage], x, y, octaves)
	return noise.spline_interpolate(&world.splines[usage], n)
}

worldgen_generate_chunk_data :: proc(chunk: ^Chunk) {
	world := chunk.world
	for ix in i32(0) ..< CHUNK_WIDTH {
		for iz in i32(0) ..< CHUNK_DEPTH {
			x := f64(ix + chunk.position.x * CHUNK_WIDTH)
			z := f64(iz + chunk.position.y * CHUNK_DEPTH)

			c := worldgen_get_noise_value_2d(world, .Continentalness, x, z, 4)
			e := worldgen_get_noise_value_2d(world, .Erosion, x, z, 3)
			pv := worldgen_get_noise_value_2d(world, .Peaks_Valleys, x, z, 4)

			worldgen_fill_terrain(chunk, ix, iz, c, e, pv)
			worldgen_replace_surface(chunk, ix, iz)
			worldgen_fill_water(chunk, ix, iz)

			v := worldgen_get_noise_value_2d(world, .Vegetation, x, z, 3)
			worldgen_place_vegetation(chunk, ix, iz, v)
		}
	}
	return
}

worldgen_fill_terrain :: proc(chunk: ^Chunk, x, z: i32, c, e, pv: f64) {
	terrain_height := 100 + i32(e * (c + pv))
	chunk.terrain_height[x][z] = terrain_height
	for y in 0 ..< terrain_height {
		chunk_set_block(chunk, x, y, z, .Stone)
	}
}

worldgen_replace_surface :: proc(chunk: ^Chunk, x, z: i32) {
	dirt := chunk.terrain_height[x][z] - 2
	assert(dirt > 0)
	grass := chunk.terrain_height[x][z]
	for y in dirt ..< grass {
		chunk_set_block(chunk, x, y, z, .Dirt)
	}
	chunk_set_block(chunk, x, grass, z, .Grass)
}

worldgen_fill_water :: proc(chunk: ^Chunk, x, z: i32) {
	for y in chunk.terrain_height[x][z] ..< 100 {
		chunk_set_block(chunk, x, y, z, .Water)
	}
	if chunk.terrain_height[x][z] == 99 {
		chunk_set_block(chunk, x, 99, z, .Sand)
	}
}

worldgen_place_vegetation :: proc(chunk: ^Chunk, x, z: i32, v: f64) {
	y := chunk.terrain_height[x][z] + 1
	place := chunk_get_block(chunk, x, y - 1, z) == .Grass
	if !place {
		return
	}

	block: blk.Type
	m := math.mod_f64(v, 0.005)
	density: f64
	switch v {
	case 2.1 ..< 2.9:
		block = .Log
		density = 0.01
	case 0.1 ..< 0.9:
		block = .Tall_Grass
		density = 1
	case 1.1 ..< 1.9:
		block = .Daisy
		density = 0.4
	}

	place = m < density / 1000
	if place {
        #partial switch block {
        case .Log:
            // for dy in i32(0) ..< 5 {
            //     chunk_set_block(chunk, x, y + dy, z, block)
            // }
            // for dx in i32(-2) ..= 2 {
            //     for dz in i32(-2) ..= 2 {
            //         if abs(dx) + abs(dz) <= 3 { // makes a rounded-ish canopy
            //             chunk_set_block(chunk, x + dx, y + 5, z + dz, .Leaf)
            //         }
            //     }
            // }
            //
        case:
            chunk_set_block(chunk, x, y, z, block)
        }
	}
}
