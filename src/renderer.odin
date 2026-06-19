package vulkraft

import "core:log"
_ :: log

import glm "core:math/linalg/glsl"

import "vendor:glfw"
import vk "vendor:vulkan"

import blk "blocks/block"
import geo "geometry"
import vkh "vkhelper"

Renderer :: struct {
	using sync:            vkh.Synchronization(FRAMES_IN_FLIGHT),
	command_pools:         [FRAMES_IN_FLIGHT]vk.CommandPool,
	command_buffers:       [FRAMES_IN_FLIGHT]vk.CommandBuffer,
	timestamp_query_pools: [FRAMES_IN_FLIGHT]vk.QueryPool,
	present_semaphores:    [dynamic]vk.Semaphore,
	framebuffers_resized:  bool,
	depthbuffers:          [dynamic]vkh.Image,
	pipeline:              vkh.Pipeline,
	uniform_buffer:        Uniform_Buffer,
	textures:              blk.Textures,
	image_index:           u32,
	settings:              Render_Settings,
}

Render_Settings :: struct {
	enable_back_culling:    bool,
	enable_frustum_culling: bool,
}

g_renderer: Renderer

renderer_recreate_swapchain :: proc() {
	result := vk.DeviceWaitIdle(ctx.device)
	assert(result == .SUCCESS)

	width, height := glfw.GetFramebufferSize(ctx.window)
	for width == 0 && height == 0 {
		width, height = glfw.GetFramebufferSize(ctx.window)
		glfw.WaitEvents()
	}

	old_swapchain := ctx.swapchain
	vkh.create_swapchain(&ctx, {.COLOR_ATTACHMENT}, &old_swapchain)
	vkh.destroy_swapchain(&ctx, &old_swapchain)

	vkh.clear_depthbuffers(&ctx, &g_renderer.depthbuffers)
	vkh.create_depthbuffers(&ctx, &g_renderer.depthbuffers)
}

renderer_begin_rendering :: proc(delta_time: f32) -> (ok: bool) {
	vkh.wait_fence(&ctx, &g_renderer.sync)

	result := vk.AcquireNextImageKHR(
		ctx.device,
		ctx.swapchain.swapchain,
		max(u64),
		g_renderer.acquire_semaphores[g_renderer.frame_index],
		{},
		&g_renderer.image_index,
	)

	if result == .ERROR_OUT_OF_DATE_KHR ||
	   result == .SUBOPTIMAL_KHR ||
	   g_renderer.framebuffers_resized {
		g_renderer.framebuffers_resized = false
		renderer_recreate_swapchain()
		vkh.recreate_acquire_semaphore(&ctx, &g_renderer.sync)
		return
	}
	assert(result == .SUCCESS)

	vkh.reset_fence(&ctx, &g_renderer.sync)

	timestamps: [2]u64
	result = vk.GetQueryPoolResults(
		ctx.device,
		g_renderer.timestamp_query_pools[g_renderer.frame_index],
		0,
		u32(len(timestamps)),
		size_of(timestamps),
		&timestamps[0],
		size_of(timestamps[0]),
		{._64},
	)
	if result == .SUCCESS {
		frame_gpu_begin :=
			f64(timestamps[0]) *
			f64(ctx.physical_properties.properties.limits.timestampPeriod) *
			1e-6
		frame_gpu_end :=
			f64(timestamps[1]) *
			f64(ctx.physical_properties.properties.limits.timestampPeriod) *
			1e-6
		imgui_set_gpu_frametime(f32(frame_gpu_end - frame_gpu_begin))
		// frame_gpu_avg = frame_gpu_avg * 0.95 + (frame_gpu_end - frame_gpu_begin) * 0.05
		// log.infof("GPU frametime: %f ms.", frame_gpu_avg)
	}

	result = vk.ResetCommandPool(ctx.device, g_renderer.command_pools[g_renderer.frame_index], {})
	assert(result == .SUCCESS)

	begin_info := vk.CommandBufferBeginInfo {
		sType = .COMMAND_BUFFER_BEGIN_INFO,
		flags = {.ONE_TIME_SUBMIT},
	}

	command_buffer := g_renderer.command_buffers[g_renderer.frame_index]

	result = vk.BeginCommandBuffer(command_buffer, &begin_info)
	assert(result == .SUCCESS)

	vk.CmdResetQueryPool(
		command_buffer,
		g_renderer.timestamp_query_pools[g_renderer.frame_index],
		0,
		2,
	)
	vk.CmdWriteTimestamp(
		command_buffer,
		{.TOP_OF_PIPE},
		g_renderer.timestamp_query_pools[g_renderer.frame_index],
		0,
	)

	viewport := vk.Viewport {
		x        = 0,
		y        = 0,
		width    = f32(ctx.swapchain.extent.width),
		height   = f32(ctx.swapchain.extent.height),
		minDepth = 0,
		maxDepth = 1,
	}
	vk.CmdSetViewport(command_buffer, 0, 1, &viewport)

	scissor := vk.Rect2D{{0, 0}, ctx.swapchain.extent}
	vk.CmdSetScissor(command_buffer, 0, 1, &scissor)

	if g_renderer.settings.enable_back_culling {
		vk.CmdSetCullMode(command_buffer, {.BACK})
	} else {
		vk.CmdSetCullMode(command_buffer, {})
	}

	color_attachment := vk.RenderingAttachmentInfo {
		sType = .RENDERING_ATTACHMENT_INFO,
		imageView = ctx.swapchain.image_views[g_renderer.image_index],
		imageLayout = .COLOR_ATTACHMENT_OPTIMAL,
		loadOp = .CLEAR,
		storeOp = .STORE,
		clearValue = {color = {float32 = {0.5, 0.7, 1, 1}}},
	}
	depth_attachment := vk.RenderingAttachmentInfo {
		sType = .RENDERING_ATTACHMENT_INFO,
		imageView = g_renderer.depthbuffers[g_renderer.image_index].view,
		imageLayout = .DEPTH_ATTACHMENT_OPTIMAL,
		loadOp = .CLEAR,
		storeOp = .DONT_CARE,
		clearValue = {depthStencil = {0, 0}},
	}

	render_info := vk.RenderingInfo {
		sType                = .RENDERING_INFO,
		renderArea           = {{0, 0}, ctx.swapchain.extent},
		layerCount           = 1,
		colorAttachmentCount = 1,
		pColorAttachments    = &color_attachment,
		pDepthAttachment     = &depth_attachment,
	}

	draw_image := ctx.swapchain.images[g_renderer.image_index]

	vkh.transition_image_layout_to_color_attachment(&ctx, draw_image, command_buffer)
	depth_image := g_renderer.depthbuffers[g_renderer.image_index]
	vkh.transition_image_layout_to_depth_attachment(&ctx, depth_image.image, command_buffer)

	vk.CmdBeginRendering(command_buffer, &render_info)

	return true
}

renderer_end_rendering :: proc() {
	command_buffer := g_renderer.command_buffers[g_renderer.frame_index]
	draw_image := ctx.swapchain.images[g_renderer.image_index]

	vk.CmdEndRendering(command_buffer)

	vkh.transition_image_layout_to_present(&ctx, draw_image, command_buffer)

	vk.CmdWriteTimestamp(
		command_buffer,
		{.BOTTOM_OF_PIPE},
		g_renderer.timestamp_query_pools[g_renderer.frame_index],
		1,
	)

	result := vk.EndCommandBuffer(command_buffer)
	assert(result == .SUCCESS)

	wait_mask := vk.PipelineStageFlags{.COLOR_ATTACHMENT_OUTPUT}

	submit_info := vk.SubmitInfo {
		sType                = .SUBMIT_INFO,
		pWaitDstStageMask    = &wait_mask,
		waitSemaphoreCount   = 1,
		pWaitSemaphores      = &g_renderer.acquire_semaphores[g_renderer.frame_index],
		signalSemaphoreCount = 1,
		pSignalSemaphores    = &g_renderer.present_semaphores[g_renderer.image_index],
		commandBufferCount   = 1,
		pCommandBuffers      = &g_renderer.command_buffers[g_renderer.frame_index],
	}

	result = vk.QueueSubmit(
		ctx.graphics_queue.queue,
		1,
		&submit_info,
		g_renderer.fences[g_renderer.frame_index],
	)

	present_info := vk.PresentInfoKHR {
		sType              = .PRESENT_INFO_KHR,
		swapchainCount     = 1,
		pSwapchains        = &ctx.swapchain.swapchain,
		pImageIndices      = &g_renderer.image_index,
		waitSemaphoreCount = 1,
		pWaitSemaphores    = &g_renderer.present_semaphores[g_renderer.image_index],
	}

	result = vk.QueuePresentKHR(ctx.graphics_queue.queue, &present_info)
	if result == .ERROR_OUT_OF_DATE_KHR || result == .SUBOPTIMAL_KHR {
		renderer_recreate_swapchain()
	} else {
		assert(result == .SUCCESS)
	}

	g_renderer.frame_index = (g_renderer.frame_index + 1) % FRAMES_IN_FLIGHT
}

renderer_init :: proc() {
	// settings
	g_renderer.settings = {
		enable_back_culling    = true,
		enable_frustum_culling = true,
	}

	required_instance_extensions := glfw.GetRequiredInstanceExtensions()
	instance_extensions: [dynamic]cstring
	defer delete(instance_extensions)
	append(&instance_extensions, ..required_instance_extensions[:])
	when ODIN_DEBUG {
		append(
			&instance_extensions,
			vk.EXT_DEBUG_UTILS_EXTENSION_NAME,
			vk.EXT_VALIDATION_FEATURES_EXTENSION_NAME,
		)
	}

	device_extensions := [?]cstring{vk.KHR_SWAPCHAIN_EXTENSION_NAME}

	vkh.init_context(&ctx, instance_extensions[:], device_extensions[:])
	vkh.create_swapchain(&ctx, {.COLOR_ATTACHMENT})

	// Create one release semaphore per swapchain image to avoid semaphore reuse issues.
	g_renderer.present_semaphores = make([dynamic]vk.Semaphore, len(ctx.swapchain.images))
	for &sem in g_renderer.present_semaphores {
		create_info := vk.SemaphoreCreateInfo { sType = .SEMAPHORE_CREATE_INFO }
		vk.CreateSemaphore(ctx.device, &create_info, nil, &sem)
	}

	uniform_buffer_create(&g_renderer.uniform_buffer)
	blk.textures_create(&ctx, &g_renderer.textures)

	push_constant := vk.PushConstantRange {
		stageFlags = {.VERTEX},
		offset     = 0,
		size       = size_of(glm.vec3),
	}

	vertex_binding := geo.vertex_get_input_binding()
	vkh.create_pipeline(
		&ctx,
		&g_renderer.pipeline,
		{._1},
		geo.vertex_get_input_attributes(),
		&vertex_binding,
		{g_renderer.uniform_buffer.descriptor_layout, g_renderer.textures.descriptor_layout},
		&push_constant,
		"../shaders/block.vert.spv",
		"../shaders/block.frag.spv",
	)

	for &query_pool in g_renderer.timestamp_query_pools {
		query_pool_info := vk.QueryPoolCreateInfo {
			sType      = .QUERY_POOL_CREATE_INFO,
			queryType  = .TIMESTAMP,
			queryCount = 2,
		}
		vk.CreateQueryPool(ctx.device, &query_pool_info, nil, &query_pool)
	}

	vkh.create_depthbuffers(&ctx, &g_renderer.depthbuffers)
	vkh.create_sync_objects(&ctx, &g_renderer.sync)
	for i in 0 ..< FRAMES_IN_FLIGHT {
		vkh.create_command_pool(&ctx, ctx.family_index, &g_renderer.command_pools[i])
		vkh.create_command_buffer(
			&ctx,
			g_renderer.command_pools[i],
			&g_renderer.command_buffers[i],
		)
	}

	imgui_init(&g_imgui)
}

renderer_exit :: proc() {
	result := vk.DeviceWaitIdle(ctx.device)
	assert(result == .SUCCESS)

	imgui_shutdown(g_imgui)

	for command_pool in g_renderer.command_pools {
		vkh.destroy_command_pool(&ctx, command_pool)
	}

	world_destroy(&g_world)

	vkh.destroy_sync_objects(&ctx, &g_renderer.sync)
	for sem in g_renderer.present_semaphores {
		vk.DestroySemaphore(ctx.device, sem, nil)
	}
	delete(g_renderer.present_semaphores)
	vkh.destroy_depthbuffers(&ctx, g_renderer.depthbuffers)
	for query_pool in g_renderer.timestamp_query_pools {
		vk.DestroyQueryPool(ctx.device, query_pool, nil)
	}

	vkh.destroy_pipeline(&ctx, &g_renderer.pipeline)
	uniform_buffer_destroy(&g_renderer.uniform_buffer)
	blk.textures_destroy(&ctx, &g_renderer.textures)

	vkh.destroy_swapchain(&ctx)
	vkh.exit_context(&ctx)
}
