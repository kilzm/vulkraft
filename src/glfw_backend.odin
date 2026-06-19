package vulkraft

import "core:log"

import "vendor:glfw"

Input :: struct {
	keys:   [glfw.KEY_LAST + 1]bool,
	cursor: struct {
		cur, smooth: [2]f32,
        smoothness: f32,
	},
}
g_input: Input

window_create :: proc() -> bool {
	if !glfw.Init() {
		log.panic("Failed to initialize glfw.")
	}
	log.info("Initialized glfw.")

	glfw.WindowHint(glfw.CLIENT_API, glfw.NO_API)

	ctx.window = glfw.CreateWindow(1480, 720, "Vulkan Window", glfw.GetPrimaryMonitor(), nil)
	if ctx.window == nil {
		log.panic("Failed to create glfw window.")
	}
	log.info("Created glfw window.")

	glfw.SetInputMode(ctx.window, glfw.RAW_MOUSE_MOTION, 1)

	glfw.SetFramebufferSizeCallback(
		ctx.window,
		proc "c" (window: glfw.WindowHandle, width, height: i32) {
			g_renderer.framebuffers_resized = true
		},
	)

	return true
}

window_handle_input :: proc() {
	glfw.PollEvents()

	if !g_imgui.io.WantCaptureKeyboard {
		if g_input.keys[glfw.KEY_C] {
			glfw.SetInputMode(ctx.window, glfw.CURSOR, glfw.CURSOR_DISABLED)
		}

		if g_input.keys[glfw.KEY_ESCAPE] {
			glfw.SetInputMode(ctx.window, glfw.CURSOR, glfw.CURSOR_NORMAL)
		}
	}
}

window_destroy :: proc() {
	glfw.DestroyWindow(ctx.window)
	glfw.Terminate()
}

input_init :: proc() {
    g_input.cursor.smoothness = 0.7
	glfw.SetKeyCallback(
		ctx.window,
		proc "c" (window: glfw.WindowHandle, key, scancode, action, mods: i32) {
			g_input.keys[key] = action != glfw.RELEASE
		},
	)
}

input_update_cursor :: proc() {
    xpos, ypos := glfw.GetCursorPos(ctx.window)
    cs := &g_input.cursor
    dx := cs.cur.x - f32(xpos)
    dy := f32(ypos) - cs.cur.y
    cs.smooth.x = cs.smoothness * cs.smooth.x + (1 - cs.smoothness) * dx
    cs.smooth.y = cs.smoothness * cs.smooth.y + (1 - cs.smoothness) * dy
    cs.cur = {f32(xpos), f32(ypos)}
}
