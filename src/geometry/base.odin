package geometry

import glm "core:math/linalg/glsl"

Geo_Vertex :: struct {
	pos: [3]u8,
	uv:  [2]u8,
}

Direction :: enum u8 {
	U, // +y
	D, // -y
	N, // +z
	NE, // +x +z
	E, // +x
	SE, // +x -z
	S, // -z
	SW, // -x -z
	W, // -x
	NW, // -x +z
}

NORMALS := [Direction]glm.vec3 {
	.U  = {0, 1, 0},
	.D  = {0, -1, 0},
	.N  = {0, 0, 1},
	.NE = {1, 0, 1},
	.E  = {1, 0, 0},
	.SE = {1, 0, -1},
	.S  = {0, 0, -1},
	.SW = {-1, 0, -1},
	.W  = {-1, 0, 0},
	.NW = {-1, 0, 1},
}

INORMALS := [Direction]glm.ivec3 {
	.U  = {0, 1, 0},
	.D  = {0, -1, 0},
	.N  = {0, 0, 1},
	.NE = {1, 0, 1},
	.E  = {1, 0, 0},
	.SE = {1, 0, -1},
	.S  = {0, 0, -1},
	.SW = {-1, 0, -1},
	.W  = {-1, 0, 0},
	.NW = {-1, 0, 1},
}

UVS := [4][2]u8{{0, 8}, {8, 8}, {0, 0}, {8, 0}}
