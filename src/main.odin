package vulkraft

import "core:log"
_ :: log

import glm "core:math/linalg/glsl"

import im "libs:imgui"
import "vendor:glfw"
import vk "vendor:vulkan"

import blk "blocks/block"
import geo "geometry"
import vkh "vkhelper"

FRAMES_IN_FLIGHT :: 1

ctx: vkh.Context

g_world: World
g_imgui: ImGui

main :: proc() {
	// track: mem.Tracking_Allocator
	// mem.tracking_allocator_init(&track, context.allocator)
	// defer mem.tracking_allocator_destroy(&track)
	// context.allocator = mem.tracking_allocator(&track)

	logger := log.create_console_logger(
		.Debug when ODIN_DEBUG else .Debug,
		{.Level, .Time, .Line, .Procedure, .Short_File_Path, .Terminal_Color},
	)
	defer log.destroy_console_logger(logger)
	context.logger = logger

	run()

	// for _, leak in track.allocation_map {
	//     fmt.printf("%v leaked %m\n", leak.location, leak.size)
	// }
	// for bad_free in track.bad_free_array {
	// 	  fmt.printf("%v allocation %p was freed badly\n", bad_free.location, bad_free.memory)
	// }
}

run :: proc() {
	if !window_create() {
		return
	}
	defer window_destroy()

	input_init()

	renderer_init()
	defer renderer_exit()

	world_create(&g_world, 1234)

	delta_time: f32
	previous_time := glfw.GetTime()
	for !glfw.WindowShouldClose(ctx.window) {
        imgui_update()
		update(delta_time)
        window_handle_input()

		if ok := renderer_begin_rendering(delta_time); ok {
			draw_world(delta_time)

			imgui_new_frame()
			imgui_show_perf()
			imgui_show_settings()
			imgui_render()

			renderer_end_rendering()
		}

		current_time := glfw.GetTime()
		delta_time = f32(current_time - previous_time)
		previous_time = current_time
		imgui_set_cpu_frametime(delta_time * 1000)
	}
}

update :: proc(delta_time: f32) {
	input_update_cursor()

	cam := &g_world.camera
	if move_cam := glfw.GetInputMode(ctx.window, glfw.CURSOR) == glfw.CURSOR_DISABLED; move_cam {
		camera_rotate(cam, g_input.cursor.smooth.x, g_input.cursor.smooth.y)

		if !g_imgui.io.WantCaptureKeyboard {
			if g_input.keys[glfw.KEY_W] {
				camera_move_forward(cam, delta_time)
			}
			if g_input.keys[glfw.KEY_S] {
				camera_move_backward(cam, delta_time)
			}
			if g_input.keys[glfw.KEY_A] {
				camera_move_left(cam, delta_time)
			}
			if g_input.keys[glfw.KEY_D] {
				camera_move_right(cam, delta_time)
			}

			if g_input.keys[glfw.KEY_SPACE] {
				camera_move_up(cam, delta_time)
			}
			if g_input.keys[glfw.KEY_LEFT_SHIFT] {
				camera_move_down(cam, delta_time)
			}
		}
	}

	camera_update_direction(cam)
	width, height := f32(ctx.swapchain.extent.width), f32(ctx.swapchain.extent.height)
	camera_update_view(cam)
	camera_update_proj(cam, width / height)

	world_update(&g_world)
}

draw_world :: proc(delta_time: f32) {
	command_buffer := g_renderer.command_buffers[g_renderer.frame_index]
	vk.CmdBindPipeline(command_buffer, .GRAPHICS, g_renderer.pipeline.pipeline)

	blk.textures_bind(&g_renderer.textures, command_buffer, g_renderer.pipeline.layout)

	uniform_buffer_bind(
		&g_renderer.uniform_buffer,
		command_buffer,
		g_renderer.frame_index,
		g_renderer.pipeline.layout,
	)

	uniform_buffer_update(
		&g_renderer.uniform_buffer,
		g_renderer.frame_index,
		{g_world.camera.view, g_world.camera.proj, g_world.camera.position},
	)

	mvp_t := glm.transpose(g_world.camera.proj * g_world.camera.view)
	frustum := geo.frustum_make(mvp_t)

	for chunk in g_world.draw_chunks {
		if g_renderer.settings.enable_frustum_culling &&
		   !geo.frustum_test_aabb(frustum, chunk.aabb) {
			continue
		}

		offset := chunk.position * {CHUNK_WIDTH, CHUNK_DEPTH}
		chunk_offset := glm.vec3{f32(offset.x), 0, f32(offset.y)}
		vk.CmdPushConstants(
			command_buffer,
			g_renderer.pipeline.layout,
			{.VERTEX},
			0,
			size_of(glm.vec3),
			&chunk_offset,
		)

		vb_offset := vk.DeviceSize(0)
		vk.CmdBindVertexBuffers(command_buffer, 0, 1, &chunk.mesh.vertex_buffer.buffer, &vb_offset)

		vk.CmdBindIndexBuffer(command_buffer, chunk.mesh.index_buffer.buffer, 0, .UINT32)

		vk.CmdDrawIndexed(command_buffer, u32(len(chunk.mesh.indices)), 1, 0, 0, 0)
	}
}
