package vkhelper

import "core:log"

import "vendor:glfw"
import vk "vendor:vulkan"

Swapchain :: struct {
	swapchain:   vk.SwapchainKHR,
	images:      []vk.Image,
	image_views: []vk.ImageView,
	extent:      vk.Extent2D,
	format:      vk.Format,
	surface:     vk.SurfaceKHR,
}

create_swapchain :: proc(
	ctx: ^Context,
	usage: vk.ImageUsageFlags,
	old_swapchain: ^Swapchain = nil,
) -> (
	ok: bool,
) {
	supports_present: b32
	result := vk.GetPhysicalDeviceSurfaceSupportKHR(
		ctx.physical_device,
		ctx.graphics_queue.family_index,
		ctx.surface,
		&supports_present,
	)
	assert(result == .SUCCESS)
	if !supports_present {
		log.panic("Graphics queue does not support 'present'.")
	}

	format_count: u32
	result = vk.GetPhysicalDeviceSurfaceFormatsKHR(
		ctx.physical_device,
		ctx.surface,
		&format_count,
		nil,
	)
	assert(result == .SUCCESS)
	formats := make([]vk.SurfaceFormatKHR, format_count)
	defer delete(formats)
	result = vk.GetPhysicalDeviceSurfaceFormatsKHR(
		ctx.physical_device,
		ctx.surface,
		&format_count,
		raw_data(formats),
	)
	assert(result == .SUCCESS)
	if (format_count <= 0) {
		log.panic("No surface formats available.")
	}

	format := formats[0].format
	color_space := formats[0].colorSpace

	preferred_format := vk.Format.B8G8R8A8_UNORM
	preferred_color_space := vk.ColorSpaceKHR.SRGB_NONLINEAR

	for f in formats {
		if f.format == preferred_format && f.colorSpace == preferred_color_space {
			format = f.format
			color_space = f.colorSpace
			break
		}
	}

	ctx.swapchain.format = format

	surface_capabilities: vk.SurfaceCapabilitiesKHR
	result = vk.GetPhysicalDeviceSurfaceCapabilitiesKHR(
		ctx.physical_device,
		ctx.surface,
		&surface_capabilities,
	)
	assert(result == .SUCCESS)

	if surface_capabilities.currentExtent.width == max(u32) {
		width, height := glfw.GetFramebufferSize(ctx.window)
		ctx.swapchain.extent = {u32(width), u32(height)}
		ctx.swapchain.extent.width = clamp(
			ctx.swapchain.extent.width,
			surface_capabilities.minImageExtent.width,
			surface_capabilities.maxImageExtent.width,
		)
		ctx.swapchain.extent.height = clamp(
			ctx.swapchain.extent.height,
			surface_capabilities.minImageExtent.height,
			surface_capabilities.maxImageExtent.height,
		)
	} else {
		ctx.swapchain.extent = surface_capabilities.currentExtent
	}

	if surface_capabilities.maxImageCount == 0 {
		surface_capabilities.maxImageCount = 8
	}

	create_info := vk.SwapchainCreateInfoKHR {
		sType            = .SWAPCHAIN_CREATE_INFO_KHR,
		surface          = ctx.surface,
		minImageCount    = surface_capabilities.minImageCount,
		imageFormat      = format,
		imageColorSpace  = color_space,
		imageExtent      = ctx.swapchain.extent,
		imageArrayLayers = 1,
		imageUsage       = usage,
		imageSharingMode = .EXCLUSIVE,
		preTransform     = {.IDENTITY},
		compositeAlpha   = {.OPAQUE},
		presentMode      = .MAILBOX,
		oldSwapchain     = old_swapchain.swapchain if old_swapchain != nil else {},
	}

	result = vk.CreateSwapchainKHR(ctx.device, &create_info, nil, &ctx.swapchain.swapchain)
	assert(result == .SUCCESS)

	image_count: u32
	result = vk.GetSwapchainImagesKHR(ctx.device, ctx.swapchain.swapchain, &image_count, nil)
	assert(result == .SUCCESS)
	ctx.swapchain.images = make([]vk.Image, image_count)
	result = vk.GetSwapchainImagesKHR(
		ctx.device,
		ctx.swapchain.swapchain,
		&image_count,
		raw_data(ctx.swapchain.images),
	)
	assert(result == .SUCCESS)

	ctx.swapchain.image_views = make([]vk.ImageView, image_count)
	for &image_view, i in ctx.swapchain.image_views {
		create_info := vk.ImageViewCreateInfo {
			sType = .IMAGE_VIEW_CREATE_INFO,
			image = ctx.swapchain.images[i],
			viewType = .D2,
			format = format,
			subresourceRange = {
				aspectMask = {.COLOR},
				baseMipLevel = 0,
				levelCount = 1,
				baseArrayLayer = 0,
				layerCount = 1,
			},
		}
		vk.CreateImageView(ctx.device, &create_info, nil, &image_view)
	}

	return true
}

destroy_swapchain :: proc(ctx: ^Context, swapchain: ^Swapchain = nil) {
	swapchain := swapchain
	if swapchain == nil {
		swapchain = &ctx.swapchain
	}
	vk.DestroySwapchainKHR(ctx.device, swapchain.swapchain, nil)
	for &image_view in swapchain.image_views {
		vk.DestroyImageView(ctx.device, image_view, nil)
	}
	delete(swapchain.images)
	delete(swapchain.image_views)
}
