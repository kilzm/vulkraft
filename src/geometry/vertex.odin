package geometry

import vk "vendor:vulkan"

Vertex_Position :: bit_field u32 {
	x:  u8 | 6,
	x_: u8 | 4,
	y:  u8 | 8,
	y_: u8 | 4,
	z:  u8 | 6,
	z_: u8 | 4,
}

Vertex_Extra :: bit_field u32 {
	t: u8 | 8,
	u: u8 | 4,
	v: u8 | 4,
	n: u8 | 4,
}

Vertex :: struct {
    pos: Vertex_Position,
    ext: Vertex_Extra,
}

@(private)
vertex_input_attributes := [?]vk.VertexInputAttributeDescription {
	{binding = 0, location = 0, format = .R32_UINT, offset = 0},
	{binding = 0, location = 1, format = .R32_UINT, offset = size_of(u32)},
}

vertex_get_input_attributes :: proc() -> []vk.VertexInputAttributeDescription {
	return vertex_input_attributes[:]
}

@(private)
vertex_input_binding := vk.VertexInputBindingDescription {
	binding   = 0,
	inputRate = .VERTEX,
	stride    = size_of(Vertex),
}

vertex_get_input_binding :: proc() -> vk.VertexInputBindingDescription {
	return vertex_input_binding
}

// Vertex :: struct {
// 	position:      glm.vec3,
// 	normal:        glm.vec3,
// 	texcoord:      glm.vec2,
// 	texture_index: i32,
// }
//
// @(private)
// vertex_input_attributes := [?]vk.VertexInputAttributeDescription {
// 	{binding = 0, location = 0, format = .R32G32B32_SFLOAT, offset = 0},
// 	{binding = 0, location = 1, format = .R32G32B32_SFLOAT, offset = size_of(f32) * 3},
// 	{binding = 0, location = 2, format = .R32G32_SFLOAT, offset = size_of(f32) * 6},
// 	{binding = 0, location = 3, format = .R32_SINT, offset = size_of(f32) * 8},
// }
//
// vertex_get_input_attributes :: proc() -> []vk.VertexInputAttributeDescription {
// 	return vertex_input_attributes[:]
// }
//
// @(private)
// vertex_input_binding := vk.VertexInputBindingDescription {
// 	binding   = 0,
// 	inputRate = .VERTEX,
// 	stride    = size_of(Vertex),
// }
//
// vertex_get_input_binding :: proc() -> vk.VertexInputBindingDescription {
// 	return vertex_input_binding
// }
