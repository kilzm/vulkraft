package vulkraft

import "core:log"
_ :: log

import glm "core:math/linalg/glsl"
import "core:mem"
import vmem "core:mem/virtual"

import "noise"

World_Shape_Info :: struct {
	render_distance: i32,
	prev, curr:      struct {
		center:       glm.ivec2,
		load, render: struct {
			xmin, xmax, ymin, ymax: i32,
		},
	},
}

World :: struct {
	seed:          u64,
	shape:         World_Shape_Info,
	work_queue:    Work_Queue,
	camera:        Camera,
	chunks:        map[glm.ivec2]^Chunk,
	draw_chunks:   [dynamic]^Chunk,
	delete_queue:  [dynamic]^Chunk,
	perlin_noises: [Noise_Usage]noise.Perlin,
	splines:       [Noise_Usage]noise.Spline,
	arena:         vmem.Arena,
	alloc:         mem.Allocator,
}

world_create :: proc(world: ^World, seed: u64) {
	world.seed = seed
	worldgen_init(world)

	err := vmem.arena_init_growing(&world.arena)
	if err != .None {
		log.fatal("Could not create arena.")
	}
	world.alloc = vmem.arena_allocator(&world.arena)
	world.chunks = make(type_of(world.chunks), allocator = world.alloc)
	world.draw_chunks = make(type_of(world.draw_chunks), allocator = world.alloc)

	world.shape.render_distance = 16 if ODIN_DEBUG else 48

	world.shape.curr = {
		center = 0,
		load = {
			xmin = -world.shape.render_distance - 1,
			xmax = world.shape.render_distance + 1,
			ymin = -world.shape.render_distance - 1,
			ymax = world.shape.render_distance + 1,
		},
		render = {
			xmin = -world.shape.render_distance,
			xmax = world.shape.render_distance,
			ymin = -world.shape.render_distance,
			ymax = world.shape.render_distance,
		},
	}

	world.shape.prev = world.shape.curr

	work_queue_create(&world.work_queue, world.alloc)

	shape := &world.shape.curr
	for x in shape.load.xmin ..= shape.load.xmax {
		for y in shape.load.ymin ..= shape.load.ymax {
			coord := glm.ivec2{x, y}
			world.chunks[coord] = chunk_create(world, coord)
			work_queue_append(&world.work_queue, .Generate, world.chunks[coord])
		}
	}
	for x in shape.render.xmin ..= shape.render.xmax {
		for y in shape.render.ymin ..= shape.render.ymax {
			work_queue_append(&world.work_queue, .Mesh, world.chunks[{x, y}])
			append(&world.draw_chunks, world.chunks[{x, y}])
		}
	}

	work_queue_start_work(&world.work_queue)
	work_queue_busy_wait_idle(&world.work_queue)

	camera_init(&world.camera)
	world.camera.position = {0, f32(world.chunks[{0, 0}].terrain_height[0][0]), 0}
}

world_update_shape :: proc(shape: ^World_Shape_Info, pos: glm.ivec2) -> (chunk_changed: bool) {
	if shape.prev.center == pos {
		return false
	}

	shape.prev = shape.curr

	if shape.curr.center == pos {
		return false
	}

	shape.curr = {
		center = pos,
		load = {
			xmin = pos.x - shape.render_distance - 1,
			xmax = pos.x + shape.render_distance + 1,
			ymin = pos.y - shape.render_distance - 1,
			ymax = pos.y + shape.render_distance + 1,
		},
		render = {
			xmin = pos.x - shape.render_distance,
			xmax = pos.x + shape.render_distance,
			ymin = pos.y - shape.render_distance,
			ymax = pos.y + shape.render_distance,
		},
	}

	return true
}

world_update :: proc(world: ^World) {
	block_pos := glm.ivec2{i32(world.camera.position.x), i32(world.camera.position.z)}

	chunk_pos := glm.ivec2 {
		block_pos.x / 16 if block_pos.x >= 0 else (block_pos.x - 15) / 16,
		block_pos.y / 16 if block_pos.y >= 0 else (block_pos.y - 15) / 16,
	}

	chunk_changed := world_update_shape(&world.shape, chunk_pos)

	if chunk_changed ||
	   len(world.draw_chunks) < int(world.shape.render_distance * world.shape.render_distance) {
		r := &world.shape.curr.render
		clear(&world.draw_chunks)
		for x in r.xmin ..= r.xmax {
			for y in r.ymin ..= r.ymax {
				chunk := world.chunks[{x, y}]
				if chunk == nil {
					continue
				}
				if .Has_Mesh in chunk.flags {
					append(&world.draw_chunks, chunk)
				}
			}
		}

		world_queue_work(world)
	}
}

world_queue_work :: proc(world: ^World) {
	if work_queue_idle(&world.work_queue) {
		l := world.shape.curr.load
		r := world.shape.curr.render

		// Remove chunks from world which are not in load distance
		for chunk in world.delete_queue {
			chunk_destroy(chunk)
		}
		clear(&world.delete_queue)
		for coord, chunk in world.chunks {
			if !(l.xmin <= coord.x &&
				   coord.x <= l.xmax &&
				   l.ymin <= coord.y &&
				   coord.y <= l.ymax) {
				delete_key(&world.chunks, chunk.position)
				append(&world.delete_queue, chunk)
			}
		}

		// Queue chunks to generate within the load distance
		for x in l.xmin ..= l.xmax {
			for y in l.ymin ..= l.ymax {
				position := glm.ivec2{x, y}
				if position not_in world.chunks {
					world.chunks[position] = chunk_create(world, position)
				}
				chunk := world.chunks[position]
				if .Has_Data not_in chunk.flags {
					work_queue_append(&world.work_queue, .Generate, chunk)
				}
			}
		}

		// Queue chunks to mesh within the render distance
		for x in r.xmin ..= r.xmax {
			for y in r.ymin ..= r.ymax {
				chunk := world.chunks[{x, y}]
				if .Has_Data in chunk.flags && .Has_Mesh not_in chunk.flags {
					work_queue_append(&world.work_queue, .Mesh, chunk)
				}
			}
		}

		work_queue_start_work(&world.work_queue)
	}
}

world_destroy :: proc(world: ^World) {
	work_queue_destroy(&world.work_queue)

	for chunk in world.delete_queue {
		chunk_destroy(chunk)
	}

	for _, chunk in world.chunks {
		chunk_destroy(chunk)
	}

	vmem.arena_destroy(&world.arena)
}
