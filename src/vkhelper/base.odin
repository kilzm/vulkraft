package vkhelper

import "core:log"

import "libs:vma"

import "vendor:glfw"
import vk "vendor:vulkan"

Queue :: struct {
	queue:        vk.Queue,
	family_index: u32,
}

PhysicalDeviceProperties :: struct {
	properties:        vk.PhysicalDeviceProperties,
	memory_properties: vk.PhysicalDeviceMemoryProperties,
}

Debug :: struct {
	callback: vk.DebugUtilsMessengerEXT,
	logger:   ^log.Logger,
}

Context :: struct {
	window:               glfw.WindowHandle,
	instance:             vk.Instance,
	debug:                Debug,
	physical_device:      vk.PhysicalDevice,
	physical_properties:  PhysicalDeviceProperties,
	device:               vk.Device,
	surface:              vk.SurfaceKHR,
	swapchain:            Swapchain,
	allocator:            vma.Allocator,
	_cmd:                 Command,
	using graphics_queue: Queue,
	transfer_queue:       Queue,
}

init_context :: proc(ctx: ^Context, instance_extensions: []cstring, device_extensions: []cstring) {
	context.user_ptr = &ctx.instance

	get_proc_address :: proc(p: rawptr, name: cstring) {
		(cast(^rawptr)p)^ = glfw.GetInstanceProcAddress((^vk.Instance)(context.user_ptr)^, name)
	}

	vk.load_proc_addresses(get_proc_address)
	_init_instance(ctx, instance_extensions)
	vk.load_proc_addresses(get_proc_address)
	when ODIN_DEBUG {
		_init_debugging(ctx)
	}

	_select_physical_device(ctx)

	_create_logical_device(ctx, device_extensions)

	result := glfw.CreateWindowSurface(ctx.instance, ctx.window, nil, &ctx.surface)
	assert(result == .SUCCESS)

	vkfunctions := vma.create_vulkan_functions()
	allocator_info := vma.Allocator_Create_Info {
		flags              = {},
		vulkan_api_version = 1003000,
		instance           = ctx.instance,
		physical_device    = ctx.physical_device,
		device             = ctx.device,
		vulkan_functions   = &vkfunctions,
	}

	result = vma.create_allocator(allocator_info, &ctx.allocator)
	if result != .SUCCESS {
		log.panic("Failed to create vma allocator.")
	}

	create_command(ctx)
}

exit_context :: proc(ctx: ^Context) {
	vk.DeviceWaitIdle(ctx.device)
	destroy_command(ctx)
	vma.destroy_allocator(ctx.allocator)
	vk.DestroySurfaceKHR(ctx.instance, ctx.surface, nil)
	vk.DestroyDevice(ctx.device, nil)
	when ODIN_DEBUG {
		vk.DestroyDebugUtilsMessengerEXT(ctx.instance, ctx.debug.callback, nil)
	}
	free(ctx.debug.logger)
	vk.DestroyInstance(ctx.instance, nil)
}
