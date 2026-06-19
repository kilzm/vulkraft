package vkhelper

import vk "vendor:vulkan"

Pipeline :: struct {
	pipeline: vk.Pipeline,
	layout:   vk.PipelineLayout,
}

create_pipeline :: proc(
	ctx: ^Context,
	pipeline: ^Pipeline,
	samples: vk.SampleCountFlags,
	attributes: []vk.VertexInputAttributeDescription,
	binding: ^vk.VertexInputBindingDescription,
	descriptor_set_layouts: []vk.DescriptorSetLayout,
	push_constant: ^vk.PushConstantRange,
	$vert_shader_path: string,
	$frag_shader_path: string,
) -> (
	ok: bool,
) {
	vert_shader_module := _create_shader_module(ctx, vert_shader_path) or_return
	defer vk.DestroyShaderModule(ctx.device, vert_shader_module, nil)

	frag_shader_module := _create_shader_module(ctx, frag_shader_path) or_return
	defer vk.DestroyShaderModule(ctx.device, frag_shader_module, nil)

	shader_stages := [2]vk.PipelineShaderStageCreateInfo {
		{
			sType = .PIPELINE_SHADER_STAGE_CREATE_INFO,
			stage = {.VERTEX},
			module = vert_shader_module,
			pName = "main",
		},
		{
			sType = .PIPELINE_SHADER_STAGE_CREATE_INFO,
			stage = {.FRAGMENT},
			module = frag_shader_module,
			pName = "main",
		},
	}

	vertex_input_state := vk.PipelineVertexInputStateCreateInfo {
		sType                           = .PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO,
		vertexBindingDescriptionCount   = 0 if binding == nil else 1,
		pVertexBindingDescriptions      = binding,
		vertexAttributeDescriptionCount = u32(len(attributes)),
		pVertexAttributeDescriptions    = &attributes[0],
	}

	input_assembly_state := vk.PipelineInputAssemblyStateCreateInfo {
		sType    = .PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO,
		topology = .TRIANGLE_LIST,
	}

	view_port_state := vk.PipelineViewportStateCreateInfo {
		sType         = .PIPELINE_VIEWPORT_STATE_CREATE_INFO,
		viewportCount = 1,
		scissorCount  = 1,
	}

	rasterization_state := vk.PipelineRasterizationStateCreateInfo {
		sType     = .PIPELINE_RASTERIZATION_STATE_CREATE_INFO,
		cullMode  = {.BACK},
		lineWidth = 1,
	}

	multisample_state := vk.PipelineMultisampleStateCreateInfo {
		sType                = .PIPELINE_MULTISAMPLE_STATE_CREATE_INFO,
		rasterizationSamples = {._1},
	}

	depth_stencil_state := vk.PipelineDepthStencilStateCreateInfo {
		sType            = .PIPELINE_DEPTH_STENCIL_STATE_CREATE_INFO,
		depthTestEnable  = true,
		depthWriteEnable = true,
		depthCompareOp   = .GREATER_OR_EQUAL,
		minDepthBounds   = 0,
		maxDepthBounds   = 1,
	}

	color_blend_attachment := vk.PipelineColorBlendAttachmentState {
		colorWriteMask      = {.R, .B, .G, .A},
		blendEnable         = true,
		srcColorBlendFactor = .SRC_ALPHA,
		dstColorBlendFactor = .ONE_MINUS_SRC_ALPHA,
		colorBlendOp        = .ADD,
		srcAlphaBlendFactor = .ONE,
		dstAlphaBlendFactor = .ZERO,
		alphaBlendOp        = .ADD,
	}

	color_blend_state := vk.PipelineColorBlendStateCreateInfo {
		sType           = .PIPELINE_COLOR_BLEND_STATE_CREATE_INFO,
		attachmentCount = 1,
		pAttachments    = &color_blend_attachment,
	}

	dynamic_states := [?]vk.DynamicState{.VIEWPORT, .SCISSOR, .CULL_MODE}

	dynamic_state := vk.PipelineDynamicStateCreateInfo {
		sType             = .PIPELINE_DYNAMIC_STATE_CREATE_INFO,
		dynamicStateCount = u32(len(dynamic_states)),
		pDynamicStates    = &dynamic_states[0],
	}

	pipeline_layout: vk.PipelineLayout
	{
		create_info := vk.PipelineLayoutCreateInfo {
			sType                  = .PIPELINE_LAYOUT_CREATE_INFO,
			setLayoutCount         = u32(len(descriptor_set_layouts)),
			pSetLayouts            = raw_data(descriptor_set_layouts),
			pushConstantRangeCount = 1 if push_constant != nil else 0,
			pPushConstantRanges    = push_constant,
		}
		result := vk.CreatePipelineLayout(ctx.device, &create_info, nil, &pipeline_layout)
		assert(result == .SUCCESS)
	}

	pipeline_rendering_info := vk.PipelineRenderingCreateInfo {
		sType                   = .PIPELINE_RENDERING_CREATE_INFO,
		colorAttachmentCount    = 1,
		depthAttachmentFormat   = .D32_SFLOAT,
		pColorAttachmentFormats = &ctx.swapchain.format,
	}

	{
		create_info := vk.GraphicsPipelineCreateInfo {
			sType               = .GRAPHICS_PIPELINE_CREATE_INFO,
			pNext               = &pipeline_rendering_info,
			stageCount          = len(shader_stages),
			pStages             = &shader_stages[0],
			pVertexInputState   = &vertex_input_state,
			pInputAssemblyState = &input_assembly_state,
			pViewportState      = &view_port_state,
			pRasterizationState = &rasterization_state,
			pMultisampleState   = &multisample_state,
			pDepthStencilState  = &depth_stencil_state,
			pColorBlendState    = &color_blend_state,
			pDynamicState       = &dynamic_state,
			layout              = pipeline_layout,
		}
		result := vk.CreateGraphicsPipelines(
			ctx.device,
			{},
			1,
			&create_info,
			nil,
			&pipeline.pipeline,
		)
		assert(result == .SUCCESS)
	}

	pipeline.layout = pipeline_layout

	return true
}

destroy_pipeline :: proc(ctx: ^Context, pipeline: ^Pipeline) {
	vk.DestroyPipeline(ctx.device, pipeline.pipeline, nil)
	vk.DestroyPipelineLayout(ctx.device, pipeline.layout, nil)
}

_create_shader_module :: proc(
	ctx: ^Context,
	$shader_path: string,
) -> (
	shader_module: vk.ShaderModule,
	ok: bool,
) {
	data := #load("../" + shader_path)
	size := len(data)

	create_info := vk.ShaderModuleCreateInfo {
		sType    = .SHADER_MODULE_CREATE_INFO,
		codeSize = int(size),
		pCode    = cast(^u32)raw_data(data),
	}

	result := vk.CreateShaderModule(ctx.device, &create_info, nil, &shader_module)
	assert(result == .SUCCESS)

	return shader_module, true
}
