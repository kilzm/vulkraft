package vulkraft

import glm "core:math/linalg/glsl"
import "core:mem"

import vk "vendor:vulkan"

import vkh "vkhelper"

Uniform_Buffer_Object :: struct #align (16) {
	model_view_matrix: glm.mat4,
	projection_matrix: glm.mat4,
	camera_position:   glm.vec3,
}

Uniform_Buffer :: struct {
	buffers:           [FRAMES_IN_FLIGHT]vkh.Buffer,
	descriptor_sets:   [FRAMES_IN_FLIGHT]vk.DescriptorSet,
	descriptor_pool:   vk.DescriptorPool,
	descriptor_layout: vk.DescriptorSetLayout,
}

uniform_buffer_create :: proc(ub: ^Uniform_Buffer) {
	for &buffer in ub.buffers {
		vkh.create_buffer(
			&ctx,
			&buffer,
			size_of(Uniform_Buffer_Object),
			{.UNIFORM_BUFFER},
			.Cpu_To_Gpu,
			{.Mapped},
		)
	}

	pool_size := vk.DescriptorPoolSize{.UNIFORM_BUFFER, FRAMES_IN_FLIGHT}

	pool_info := vk.DescriptorPoolCreateInfo {
		sType         = .DESCRIPTOR_POOL_CREATE_INFO,
		maxSets       = FRAMES_IN_FLIGHT,
		poolSizeCount = 1,
		pPoolSizes    = &pool_size,
	}

	result := vk.CreateDescriptorPool(ctx.device, &pool_info, nil, &ub.descriptor_pool)
	assert(result == .SUCCESS)

	binding := vk.DescriptorSetLayoutBinding{0, .UNIFORM_BUFFER, 1, {.VERTEX}, nil}

	layout_info := vk.DescriptorSetLayoutCreateInfo {
		sType        = .DESCRIPTOR_SET_LAYOUT_CREATE_INFO,
		bindingCount = 1,
		pBindings    = &binding,
	}

	result = vk.CreateDescriptorSetLayout(ctx.device, &layout_info, nil, &ub.descriptor_layout)
	assert(result == .SUCCESS)

	allocate_info := vk.DescriptorSetAllocateInfo {
		sType              = .DESCRIPTOR_SET_ALLOCATE_INFO,
		descriptorPool     = ub.descriptor_pool,
		descriptorSetCount = 1,
		pSetLayouts        = &ub.descriptor_layout,
	}

	for &set, i in ub.descriptor_sets {
		result = vk.AllocateDescriptorSets(ctx.device, &allocate_info, &set)
		assert(result == .SUCCESS)

		buffer_info := vk.DescriptorBufferInfo {
			buffer = ub.buffers[i].buffer,
			offset = 0,
			range  = size_of(Uniform_Buffer_Object),
		}

		write_set := vk.WriteDescriptorSet {
			sType           = .WRITE_DESCRIPTOR_SET,
			dstSet          = set,
			dstBinding      = 0,
			dstArrayElement = 0,
			descriptorType  = .UNIFORM_BUFFER,
			descriptorCount = 1,
			pBufferInfo     = &buffer_info,
		}

		vk.UpdateDescriptorSets(ctx.device, 1, &write_set, 0, nil)
	}
}

uniform_buffer_update :: proc(ub: ^Uniform_Buffer, frame_index: u32, ubo: Uniform_Buffer_Object) {
	ubo := ubo
	mem.copy(ub.buffers[frame_index].info.mapped_data, &ubo, size_of(Uniform_Buffer_Object))
}

uniform_buffer_bind :: proc(
	ub: ^Uniform_Buffer,
	command_buffer: vk.CommandBuffer,
	frame_index: u32,
	pipeline_layout: vk.PipelineLayout,
) {
	vk.CmdBindDescriptorSets(
		command_buffer,
		.GRAPHICS,
		pipeline_layout,
		0,
		1,
		&ub.descriptor_sets[frame_index],
		0,
		nil,
	)
}

uniform_buffer_destroy :: proc(ub: ^Uniform_Buffer) {
	for buffer in ub.buffers {
		vkh.destroy_buffer(&ctx, buffer)
	}
	vk.DestroyDescriptorSetLayout(ctx.device, ub.descriptor_layout, nil)
	vk.DestroyDescriptorPool(ctx.device, ub.descriptor_pool, nil)
}
