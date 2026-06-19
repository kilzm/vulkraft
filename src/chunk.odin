package vulkraft

import "core:log"
_ :: log

import glm "core:math/linalg/glsl"

import blk "blocks/block"
import geo "geometry"
import vkh "vkhelper"

CHUNK_WIDTH :: 16
CHUNK_HEIGHT :: 256
CHUNK_DEPTH :: 16

CHUNK_SURFACE :: CHUNK_WIDTH * CHUNK_DEPTH
CHUNK_VOLUME :: CHUNK_SURFACE * CHUNK_HEIGHT

Chunk_Data :: distinct [CHUNK_VOLUME]blk.Type

Chunk_Flag :: enum u8 {
	Created,
	Has_Data,
	Has_Mesh,
}

Chunk_Flags :: distinct bit_set[Chunk_Flag;u32]

Chunk :: struct {
	world:          ^World,
	position:       glm.ivec2,
	mesh:           Chunk_Mesh,
	data:           Chunk_Data,
	terrain_height: [CHUNK_WIDTH][CHUNK_DEPTH]i32,
	flags:          Chunk_Flags,
    aabb:           geo.Aabb,
}

Chunk_Mesh :: struct {
	vertices:      [dynamic]geo.Vertex,
	vertex_buffer: vkh.Buffer,
	indices:       [dynamic]u32,
	index_buffer:  vkh.Buffer,
}

chunk_create :: proc(world: ^World, position: glm.ivec2) -> (chunk: ^Chunk) {
	chunk = new(Chunk)
	chunk.world = world
	chunk.position = position
    min := glm.vec3{f32(position.x * CHUNK_WIDTH), 0, f32(position.y * CHUNK_WIDTH)}
    max := min + {CHUNK_WIDTH, CHUNK_HEIGHT, CHUNK_DEPTH}
    chunk.aabb = {min, max}
	chunk.flags += {.Created}
	return
}

chunk_generate :: proc(chunk: ^Chunk) {
	worldgen_generate_chunk_data(chunk)
	chunk.flags += {.Has_Data}
}

chunk_destroy :: proc(chunk: ^Chunk) {
	chunk_destroy_mesh(chunk)
	free(chunk)
}

chunk_destroy_mesh :: proc(chunk: ^Chunk) {
	delete(chunk.mesh.vertices)
	delete(chunk.mesh.indices)
	if .Has_Mesh in chunk.flags {
		vkh.destroy_buffer(&ctx, chunk.mesh.vertex_buffer)
		vkh.destroy_buffer(&ctx, chunk.mesh.index_buffer)
	}
}

chunk_get_block_i32 :: #force_inline proc(chunk: ^Chunk, x, y, z: i32) -> blk.Type {
	return chunk.data[y * CHUNK_SURFACE + z * CHUNK_WIDTH + x]
}

chunk_get_block_u8 :: #force_inline proc(chunk: ^Chunk, x, y, z: u8) -> blk.Type {
	x, y, z := u16(x), u16(y), u16(z)
	return chunk.data[y * CHUNK_SURFACE + z * CHUNK_WIDTH + x]
}

chunk_get_block :: proc {
	chunk_get_block_u8,
	chunk_get_block_i32,
}

chunk_get_block_vec :: #force_inline proc(chunk: ^Chunk, pos: glm.ivec3) -> blk.Type {
	return chunk_get_block(chunk, pos.x, pos.y, pos.z)
}

chunk_set_block_i32 :: #force_inline proc(chunk: ^Chunk, x, y, z: i32, type: blk.Type) {
	chunk.data[y * CHUNK_SURFACE + z * CHUNK_WIDTH + x] = type
}

chunk_set_block_u8 :: #force_inline proc(chunk: ^Chunk, x, y, z: u8, type: blk.Type) {
	x, y, z := u16(x), u16(y), u16(z)
	chunk.data[y * CHUNK_SURFACE + z * CHUNK_WIDTH + x] = type
}

chunk_set_block :: proc {
	chunk_set_block_u8,
	chunk_set_block_i32,
}

chunk_set_block_vec :: #force_inline proc(chunk: ^Chunk, pos: glm.ivec3, type: blk.Type) {
	chunk_set_block(chunk, pos.x, pos.y, pos.z, type)
}

chunk_get_neighbours :: proc(chunk: ^Chunk) -> (b, r, f, l: ^Chunk) {
	pos := chunk.position
	if back := pos + {0, 1}; back in chunk.world.chunks {
		b = chunk.world.chunks[back]
	}
	if right := pos + {1, 0}; right in chunk.world.chunks {
		r = chunk.world.chunks[right]
	}
	if front := pos - {0, 1}; front in chunk.world.chunks {
		f = chunk.world.chunks[front]
	}
	if left := pos - {1, 0}; left in chunk.world.chunks {
		l = chunk.world.chunks[left]
	}
	return
}

chunk_should_mesh_face :: proc(neighbour: ^blk.Block) -> bool {
	return .Transparent in neighbour.flags
}

chunk_check_block_face :: proc(
	chunk: ^Chunk,
	neighbour_chunk: ^Chunk,
	dir: geo.Direction,
	pos: glm.ivec3,
) -> (
	visible: bool,
) {
	on_border: bool
	#partial switch dir {
	case .E:
		on_border = pos.x + 1 >= CHUNK_WIDTH
	case .W:
		on_border = pos.x - 1 < 0
	case .N:
		on_border = pos.z + 1 >= CHUNK_DEPTH
	case .S:
		on_border = pos.z - 1 < 0
	}

	if !on_border {
		normal := geo.INORMALS[dir]
		adjacent_block := blk.block_get(chunk_get_block_vec(chunk, pos + normal))
		return chunk_should_mesh_face(adjacent_block)
	}

	#partial switch dir {
	case .E:
		adjacent_block := blk.block_get(chunk_get_block_vec(neighbour_chunk, {0, pos.y, pos.z}))
		return chunk_should_mesh_face(adjacent_block)
	case .W:
		adjacent_block := blk.block_get(chunk_get_block_vec(neighbour_chunk, {15, pos.y, pos.z}))
		return chunk_should_mesh_face(adjacent_block)
	case .N:
		adjacent_block := blk.block_get(chunk_get_block_vec(neighbour_chunk, {pos.x, pos.y, 0}))
		return chunk_should_mesh_face(adjacent_block)
	case .S:
		adjacent_block := blk.block_get(chunk_get_block_vec(neighbour_chunk, {pos.x, pos.y, 15}))
		return chunk_should_mesh_face(adjacent_block)
	}
	return false
}

chunk_mesh :: proc(chunk: ^Chunk) {
	n, e, s, w := chunk_get_neighbours(chunk)
	for x in i32(0) ..< CHUNK_WIDTH {
		for y in i32(0) ..< CHUNK_HEIGHT {
			for z in i32(0) ..< CHUNK_DEPTH {
				pos := glm.ivec3{x, y, z}
				type := chunk_get_block_vec(chunk, pos)
				if type == .Air {
					continue
				}
				block := blk.block_get(type)
				switch block.mesh {
				case .Block:
					chunk_mesh_add_block(chunk, block, pos, n, e, s, w)
				case .Sprite:
					chunk_mesh_add_sprite(chunk, block, pos)
				}
			}
		}
	}
}

chunk_mesh_add_sprite :: proc(chunk: ^Chunk, block: ^blk.Block, pos: glm.ivec3) {
	mesh := &chunk.mesh
	upos := [3]u8{u8(pos.x), u8(pos.y), u8(pos.z)}

	for vertices, dir in geo.SPRITE_VERTICES {
		for index in geo.SPRITE_INDICES {
			append(&mesh.indices, index + u32(len(mesh.vertices)))
		}

		for geo_vertex, i in vertices {
			uv := geo.UVS[i]
			vpos := upos + geo_vertex

			vertex := geo.Vertex {
				pos = {x = vpos.x, y = vpos.y, z = vpos.z},
				ext = {n = u8(dir), u = uv[0], v = uv[1]},
			}

			vertex.ext.t = u8(blk.texture_mapping_get_type(block.texture, dir))

			append(&mesh.vertices, vertex)
		}
	}
}

chunk_mesh_add_block :: proc(
	chunk: ^Chunk,
	block: ^blk.Block,
	pos: glm.ivec3,
	n, e, s, w: ^Chunk,
) {
	upos := [3]u8{u8(pos.x), u8(pos.y), u8(pos.z)}
	if chunk_check_block_face(chunk, e, .E, pos) {
		chunk_mesh_add_face(&chunk.mesh, .E, block, upos)
	}
	if chunk_check_block_face(chunk, w, .W, pos) {
		chunk_mesh_add_face(&chunk.mesh, .W, block, upos)
	}
	if chunk_check_block_face(chunk, s, .S, pos) {
		chunk_mesh_add_face(&chunk.mesh, .S, block, upos)
	}
	if chunk_check_block_face(chunk, n, .N, pos) {
		chunk_mesh_add_face(&chunk.mesh, .N, block, upos)
	}
	if pos.y + 1 < CHUNK_HEIGHT && chunk_check_block_face(chunk, nil, .U, pos) {
		chunk_mesh_add_face(&chunk.mesh, .U, block, upos)
	}
	if pos.y - 1 >= 0 && chunk_check_block_face(chunk, nil, .D, pos) {
		chunk_mesh_add_face(&chunk.mesh, .D, block, upos)
	}
}

chunk_mesh_add_face :: proc(mesh: ^Chunk_Mesh, dir: geo.Direction, block: ^blk.Block, pos: [3]u8) {
	for index in geo.CUBE_INDICES {
		append(&mesh.indices, index + u32(len(mesh.vertices)))
	}

	for geo_vertex, i in geo.CUBE_VERTICES[dir] {
		uv := geo.UVS[i]
		vpos := pos + geo_vertex
		vertex := geo.Vertex {
			pos = {x = vpos.x, y = vpos.y, z = vpos.z},
			ext = {n = u8(dir), u = uv[0], v = uv[1]},
		}
		vertex.ext.t = u8(blk.texture_mapping_get_type(block.texture, dir))

		append(&mesh.vertices, vertex)
	}
}

chunk_load_buffers :: proc(chunk: ^Chunk) {
	vkh.create_local_buffer_with_data(
		&ctx,
		&chunk.mesh.vertex_buffer,
		chunk.mesh.vertices[:],
		{.VERTEX_BUFFER},
	)
	vkh.create_local_buffer_with_data(
		&ctx,
		&chunk.mesh.index_buffer,
		chunk.mesh.indices[:],
		{.INDEX_BUFFER},
	)
	chunk.flags += {.Has_Mesh}
}
