package vulkraft

import "core:log"
_ :: log

import "core:mem"
import vmem "core:mem/virtual"

import im "libs:imgui"
import "libs:imgui/imgui_impl_glfw"
import "libs:imgui/imgui_impl_vulkan"

import vk "vendor:vulkan"

ImGui :: struct {
	io:              ^im.IO,
	descriptor_pool: vk.DescriptorPool,
	perf_win:        ImGui_Performance,
	settings_win:    ImGui_Settings,
	arena:           vmem.Arena,
	alloc:           mem.Allocator,
}

ImGui_Performance :: struct {
	show:      bool,
	cpu_times: [dynamic]f32,
	gpu_times: [dynamic]f32,
}

ImGui_Settings :: struct {
	camera: ^Camera,
	render: ^Render_Settings,
	world:  ^World_Shape_Info,
}

imgui_init :: proc(ui: ^ImGui) {
	pool_sizes := [?]vk.DescriptorPoolSize {
		{.SAMPLER, 1000},
		{.COMBINED_IMAGE_SAMPLER, 1000},
		{.STORAGE_IMAGE, 1000},
		{.UNIFORM_TEXEL_BUFFER, 1000},
		{.STORAGE_TEXEL_BUFFER, 1000},
		{.UNIFORM_BUFFER, 1000},
		{.STORAGE_BUFFER, 1000},
		{.UNIFORM_BUFFER_DYNAMIC, 1000},
		{.STORAGE_BUFFER_DYNAMIC, 1000},
		{.INPUT_ATTACHMENT, 1000},
	}

	pool_info := vk.DescriptorPoolCreateInfo {
		sType         = .DESCRIPTOR_POOL_CREATE_INFO,
		flags         = {.FREE_DESCRIPTOR_SET},
		maxSets       = 1000,
		poolSizeCount = len(pool_sizes),
		pPoolSizes    = &pool_sizes[0],
	}

	result := vk.CreateDescriptorPool(ctx.device, &pool_info, nil, &ui.descriptor_pool)
	assert(result == .SUCCESS)

	im.CreateContext()
	im.StyleColorsDark()
	log.debug("Created ImGui context.")

	imgui_impl_vulkan.LoadFunctions(
		1004000,
		proc "c" (n: cstring, p: rawptr) -> vk.ProcVoidFunction {
			return vk.GetInstanceProcAddr((cast(^vk.Instance)p)^, n)
		},
		&ctx.instance,
	)

	imgui_impl_glfw.InitForVulkan(ctx.window, true)
	log.debug("Initialized GLFW backend for ImGui.")

	rendering_info := vk.PipelineRenderingCreateInfo {
		sType                   = .PIPELINE_RENDERING_CREATE_INFO,
		colorAttachmentCount    = 1,
		depthAttachmentFormat   = .D32_SFLOAT,
		pColorAttachmentFormats = &ctx.swapchain.format,
	}

	init_info := imgui_impl_vulkan.InitInfo {
		Instance = ctx.instance,
		PhysicalDevice = ctx.physical_device,
		Device = ctx.device,
		QueueFamily = ctx.graphics_queue.family_index,
		Queue = ctx.graphics_queue.queue,
		DescriptorPool = ui.descriptor_pool,
		MinImageCount = u32(len(ctx.swapchain.images)),
		ImageCount = u32(len(ctx.swapchain.images)),
		UseDynamicRendering = true,
		PipelineInfoMain = {MSAASamples = {._1}, PipelineRenderingCreateInfo = rendering_info},
	}

	imgui_impl_vulkan.Init(&init_info)
	log.debug("Initialized Vulkan backend for ImGui")

	// allocator
	{
		err := vmem.arena_init_growing(&g_imgui.arena)
		if err != .None {
			log.fatal("Could not create arena.")
		}
		g_imgui.alloc = vmem.arena_allocator(&g_imgui.arena)
	}

	// settings window setup
	{
		g_imgui.settings_win = {
			camera = &g_world.camera,
			render = &g_renderer.settings,
			world  = &g_world.shape,
		}
	}

	// performance info
	{
		g_imgui.perf_win = {
			cpu_times = make([dynamic]f32, 200, 200, g_imgui.alloc),
			gpu_times = make([dynamic]f32, 200, 200, g_imgui.alloc),
		}
	}
}

imgui_update :: proc() {
	g_imgui.io = im.GetIO()
}

imgui_new_frame :: proc() {
	imgui_impl_vulkan.NewFrame()
	imgui_impl_glfw.NewFrame()
	im.NewFrame()
}

imgui_render :: proc() {
	im.Render()
	command_buffer := g_renderer.command_buffers[g_renderer.frame_index]
	imgui_impl_vulkan.RenderDrawData(im.GetDrawData(), command_buffer)
}

imgui_set_cpu_frametime :: proc(frametime: f32) {
	@(static) counter: int
	@(static) sum: f32

	sum += frametime
	if counter == 0 {
		pop_front(&g_imgui.perf_win.cpu_times)
		append(&g_imgui.perf_win.cpu_times, sum / 20)
		sum = 0
	}

	counter = (counter + 1) % 20
}

imgui_set_gpu_frametime :: proc(frametime: f32) {
	@(static) counter: int
	@(static) sum: f32

	sum += frametime
	if counter == 0 {
		pop_front(&g_imgui.perf_win.gpu_times)
		append(&g_imgui.perf_win.gpu_times, sum / 20)
		sum = 0
	}

	counter = (counter + 1) % 20
}

imgui_show_perf :: proc() {
	perf := &g_imgui.perf_win
	im.Begin("Frame timings")
	im.Text("FPS: %.0f", 1000 / perf.cpu_times[len(perf.cpu_times) - 1])
	im.Spacing()
	im.Text("CPU Frametime: %.3fms", perf.cpu_times[len(perf.cpu_times) - 1])
	im.PlotLines("##", &perf.cpu_times[0], i32(len(perf.cpu_times)), graph_size = {500, 60})
	im.Spacing()
	im.Text("GPU Frametime: %.3fms", perf.gpu_times[len(perf.gpu_times) - 1])
	im.PlotLines("##", &perf.gpu_times[0], i32(len(perf.gpu_times)), graph_size = {500, 60})
	im.End()
}

imgui_show_settings :: proc() {
	st := &g_imgui.settings_win
	im.Begin("Settings")

	im.SliderInt("Render Distance", &st.world.render_distance, 1, 60)

	im.Spacing()

	if im.CollapsingHeader("Camera", {.DefaultOpen}) {
		im.SliderFloat("Field of View", &st.camera.fov, 1, 120)
		im.SliderFloat("Movement Speed", &st.camera.speed, 1, 1000, flags = {.Logarithmic})
		im.SliderFloat("Mouse Sensitivity", &st.camera.sensitivity, 0, 0.5)
	}

	im.Spacing()
	im.Spacing()
	if im.CollapsingHeader("Rendering", {.DefaultOpen}) {
		im.Checkbox("Enable Back Culling", &st.render.enable_back_culling)
		im.Checkbox("Enable Frustum Culling", &st.render.enable_frustum_culling)
	}

	im.End()
}

imgui_shutdown :: proc(ui: ImGui) {
	vmem.arena_destroy(&g_imgui.arena)

	imgui_impl_vulkan.Shutdown()
	imgui_impl_glfw.Shutdown()

	im.DestroyContext()
	vk.DestroyDescriptorPool(ctx.device, ui.descriptor_pool, nil)
}
