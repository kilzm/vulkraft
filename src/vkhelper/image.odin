package vkhelper

import "core:log"
_ :: log

import "core:math"
import "core:mem"

import vk "vendor:vulkan"

import "libs:vma"

Image :: struct {
	image:      vk.Image,
	view:       vk.ImageView,
	allocation: vma.Allocation,
	info:       vma.Allocation_Info,
	extent:     vk.Extent3D,
	format:     vk.Format,
	mip_levels: u32,
}

create_image :: proc(
	ctx: ^Context,
	image: ^Image,
	extent: vk.Extent3D,
	format: vk.Format,
	usage: vk.ImageUsageFlags,
	mipmapped: bool = false,
) {
	image.extent = extent
	image.format = format
	image.mip_levels =
		u32(1) if !mipmapped else u32(math.floor(math.log2(f32(max(extent.width, extent.height))))) + 1

	image_info := vk.ImageCreateInfo {
		sType                 = .IMAGE_CREATE_INFO,
		imageType             = .D2,
		extent                = extent,
		arrayLayers           = 1,
		format                = format,
		usage                 = usage,
		mipLevels             = image.mip_levels,
		tiling                = .OPTIMAL,
		initialLayout         = .UNDEFINED,
		queueFamilyIndexCount = 1,
		samples               = {._1},
		sharingMode           = .EXCLUSIVE,
	}

	allocation_info := vma.Allocation_Create_Info {
		flags          = {},
		usage          = .Gpu_Only,
		required_flags = {.DEVICE_LOCAL},
	}

	result := vma.create_image(
		ctx.allocator,
		image_info,
		allocation_info,
		&image.image,
		&image.allocation,
		&image.info,
	)
	assert(result == .SUCCESS)

	aspect := vk.ImageAspectFlags{.COLOR}
	#partial switch format {
	case .D24_UNORM_S8_UINT, .D32_SFLOAT, .D16_UNORM, .X8_D24_UNORM_PACK32, .S8_UINT:
		aspect = {.DEPTH}
	}

	image_view_info := vk.ImageViewCreateInfo {
		sType = .IMAGE_VIEW_CREATE_INFO,
		image = image.image,
		viewType = .D2,
		format = format,
		subresourceRange = {
			aspectMask = aspect,
			levelCount = image.mip_levels,
			layerCount = vk.REMAINING_ARRAY_LAYERS,
		},
	}
	result = vk.CreateImageView(ctx.device, &image_view_info, nil, &image.view)
	assert(result == .SUCCESS)
}

create_image_with_data :: proc(
	ctx: ^Context,
	image: ^Image,
	data: rawptr,
	extent: vk.Extent3D,
	format: vk.Format,
	usage: vk.ImageUsageFlags,
	mipmapped: bool = false,
) {
	size := u64(extent.width * extent.height * extent.depth * 4)
	staging_buffer: Buffer
	create_buffer(
		ctx,
		&staging_buffer,
		size,
		{.TRANSFER_SRC},
		.Cpu_To_Gpu,
		{.Mapped, .Host_Access_Sequential_Write},
	)

	mem.copy(staging_buffer.info.mapped_data, data, int(size))

	create_image(ctx, image, extent, format, usage, mipmapped)

	begin_command(ctx, &ctx._cmd.graphics)

	transition_image_layout_to_transfer_dst(ctx, image.image, ctx._cmd.graphics.buffer)

	region := vk.BufferImageCopy {
		imageSubresource = {aspectMask = {.COLOR}, layerCount = 1},
		imageExtent = {extent.width, extent.height, 1},
	}

	vk.CmdCopyBufferToImage(
		ctx._cmd.graphics.buffer,
		staging_buffer.buffer,
		image.image,
		.TRANSFER_DST_OPTIMAL,
		1,
		&region,
	)

    if mipmapped {
        generate_mipmaps(ctx, image, ctx._cmd.graphics.buffer)
    } else {
        transition_image_layout_to_shader_read(ctx, image.image, ctx._cmd.graphics.buffer)
    }

	end_command(ctx, &ctx._cmd.graphics)

	destroy_buffer(ctx, staging_buffer)
}

generate_mipmaps :: proc(ctx: ^Context, image: ^Image, command_buffer: vk.CommandBuffer) {
	mip_width, mip_height := i32(image.extent.width), i32(image.extent.height)

	image_barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		image = image.image,
		srcStageMask = {.TRANSFER},
		subresourceRange = {
			aspectMask = {.COLOR},
			baseArrayLayer = 0,
			layerCount = 1,
			levelCount = 1,
		},
	}

	dep_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &image_barrier,
	}

	for i in 1 ..< image.mip_levels {
		image_barrier.oldLayout = .TRANSFER_DST_OPTIMAL
		image_barrier.newLayout = .TRANSFER_SRC_OPTIMAL
		image_barrier.srcAccessMask = {.TRANSFER_WRITE}
		image_barrier.dstAccessMask = {.TRANSFER_READ}
		image_barrier.dstStageMask = {.TRANSFER}
		image_barrier.subresourceRange.baseMipLevel = i - 1

		vk.CmdPipelineBarrier2(command_buffer, &dep_info)

		blit := vk.ImageBlit {
			srcOffsets = {{0, 0, 0}, {mip_width, mip_height, 1}},
			srcSubresource = {aspectMask = {.COLOR}, mipLevel = i - 1, layerCount = 1},
			dstOffsets = {
				{0, 0, 0},
				{
					mip_width / 2 if mip_width > 1 else 1,
					mip_height / 2 if mip_height > 1 else 1,
					1,
				},
			},
			dstSubresource = {aspectMask = {.COLOR}, mipLevel = i, layerCount = 1},
		}
		vk.CmdBlitImage(
			command_buffer,
			image.image,
			.TRANSFER_SRC_OPTIMAL,
			image.image,
			.TRANSFER_DST_OPTIMAL,
			1,
			&blit,
			.LINEAR,
		)

		if mip_width > 1 {
			mip_width /= 2
		}
		if mip_height > 1 {
			mip_height /= 2
		}

		image_barrier.oldLayout = .TRANSFER_SRC_OPTIMAL
		image_barrier.newLayout = .SHADER_READ_ONLY_OPTIMAL
		image_barrier.srcAccessMask = {.TRANSFER_READ}
		image_barrier.dstAccessMask = {.SHADER_READ}
		image_barrier.dstStageMask = {.FRAGMENT_SHADER}

		vk.CmdPipelineBarrier2(command_buffer, &dep_info)
	}

    image_barrier.subresourceRange.baseMipLevel = image.mip_levels - 1
	image_barrier.oldLayout = .TRANSFER_DST_OPTIMAL
	image_barrier.newLayout = .SHADER_READ_ONLY_OPTIMAL
	image_barrier.srcAccessMask = {.TRANSFER_WRITE}
	image_barrier.dstAccessMask = {.SHADER_READ}
	image_barrier.dstStageMask = {.FRAGMENT_SHADER}

    vk.CmdPipelineBarrier2(command_buffer, &dep_info)
}

// COLOR_ATTACHMENT_OPTIMAL -> PRESENT_SRC_KHR
transition_image_layout_to_present :: proc(
	ctx: ^Context,
	image: vk.Image,
	command_buffer: vk.CommandBuffer,
) {
	image_barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		image = image,
		srcStageMask = {.COLOR_ATTACHMENT_OUTPUT},
		dstStageMask = {.BOTTOM_OF_PIPE},
		srcAccessMask = {.COLOR_ATTACHMENT_WRITE},
		dstAccessMask = {},
		oldLayout = .COLOR_ATTACHMENT_OPTIMAL,
		newLayout = .PRESENT_SRC_KHR,
		subresourceRange = {
			aspectMask = {.COLOR},
			levelCount = vk.REMAINING_MIP_LEVELS,
			layerCount = vk.REMAINING_ARRAY_LAYERS,
		},
	}

	dep_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &image_barrier,
	}

	vk.CmdPipelineBarrier2(command_buffer, &dep_info)
}

// UNDEFINED -> COLOR_ATTACHMENT_OPTIMAL
transition_image_layout_to_color_attachment :: proc(
	ctx: ^Context,
	image: vk.Image,
	command_buffer: vk.CommandBuffer,
) {
	image_barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		image = image,
		srcStageMask = {.COLOR_ATTACHMENT_OUTPUT},
		dstStageMask = {.COLOR_ATTACHMENT_OUTPUT},
		srcAccessMask = {},
		dstAccessMask = {.COLOR_ATTACHMENT_WRITE},
		oldLayout = .UNDEFINED,
		newLayout = .COLOR_ATTACHMENT_OPTIMAL,
		subresourceRange = {
			aspectMask = {.COLOR},
			levelCount = vk.REMAINING_MIP_LEVELS,
			layerCount = vk.REMAINING_ARRAY_LAYERS,
		},
	}

	dep_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &image_barrier,
	}

	vk.CmdPipelineBarrier2(command_buffer, &dep_info)
}

// UNDEFINED -> DEPTH_ATTACHMENT_OPTIMAL
transition_image_layout_to_depth_attachment :: proc(
	ctx: ^Context,
	image: vk.Image,
	command_buffer: vk.CommandBuffer,
) {
	image_barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		image = image,
		srcStageMask = {.EARLY_FRAGMENT_TESTS},
		dstStageMask = {.EARLY_FRAGMENT_TESTS},
		srcAccessMask = {},
		dstAccessMask = {.DEPTH_STENCIL_ATTACHMENT_WRITE},
		oldLayout = .UNDEFINED,
		newLayout = .DEPTH_ATTACHMENT_OPTIMAL,
		subresourceRange = {
			aspectMask = {.DEPTH},
			levelCount = vk.REMAINING_MIP_LEVELS,
			layerCount = vk.REMAINING_ARRAY_LAYERS,
		},
	}

	dep_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &image_barrier,
	}

	vk.CmdPipelineBarrier2(command_buffer, &dep_info)
}

// UNDEFINED -> TRANSFER_DST_OPTIMAL
transition_image_layout_to_transfer_dst :: proc(
	ctx: ^Context,
	image: vk.Image,
	command_buffer: vk.CommandBuffer,
) {
	image_barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		image = image,
		srcStageMask = {.TOP_OF_PIPE},
		dstStageMask = {.TRANSFER},
		srcAccessMask = {},
		dstAccessMask = {.TRANSFER_WRITE},
		oldLayout = .UNDEFINED,
		newLayout = .TRANSFER_DST_OPTIMAL,
		subresourceRange = {
			aspectMask = {.COLOR},
			levelCount = vk.REMAINING_MIP_LEVELS,
			layerCount = vk.REMAINING_ARRAY_LAYERS,
		},
	}

	dep_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &image_barrier,
	}

	vk.CmdPipelineBarrier2(command_buffer, &dep_info)
}

transition_image_layout_to_shader_read :: proc(
	ctx: ^Context,
	image: vk.Image,
	command_buffer: vk.CommandBuffer,
) {
	image_barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		image = image,
		srcStageMask = {.TRANSFER},
		dstStageMask = {.BOTTOM_OF_PIPE},
		srcAccessMask = {.TRANSFER_WRITE},
		dstAccessMask = {},
		oldLayout = .TRANSFER_DST_OPTIMAL,
		newLayout = .SHADER_READ_ONLY_OPTIMAL,
		subresourceRange = {
			aspectMask = {.COLOR},
			levelCount = vk.REMAINING_MIP_LEVELS,
			layerCount = vk.REMAINING_ARRAY_LAYERS,
		},
	}

	dep_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &image_barrier,
	}

	vk.CmdPipelineBarrier2(command_buffer, &dep_info)
}

_transition_image :: proc(
	ctx: ^Context,
	image: vk.Image,
	command_buffer: vk.CommandBuffer,
	old_layout, new_layout: vk.ImageLayout,
) {
	aspect: vk.ImageAspectFlags
	if new_layout == .DEPTH_ATTACHMENT_OPTIMAL {
		aspect += {.DEPTH}
	} else {
		aspect += {.COLOR}
	}

	image_barrier := vk.ImageMemoryBarrier2 {
		sType = .IMAGE_MEMORY_BARRIER_2,
		image = image,
		srcStageMask = {.ALL_COMMANDS},
		srcAccessMask = {.MEMORY_WRITE},
		dstStageMask = {.ALL_COMMANDS},
		dstAccessMask = {.MEMORY_WRITE, .MEMORY_READ},
		oldLayout = old_layout,
		newLayout = new_layout,
		subresourceRange = {
			aspectMask = aspect,
			levelCount = vk.REMAINING_MIP_LEVELS,
			layerCount = vk.REMAINING_ARRAY_LAYERS,
		},
	}

	dep_info := vk.DependencyInfo {
		sType                   = .DEPENDENCY_INFO,
		imageMemoryBarrierCount = 1,
		pImageMemoryBarriers    = &image_barrier,
	}

	vk.CmdPipelineBarrier2(command_buffer, &dep_info)
}

destroy_image :: proc(ctx: ^Context, image: Image) {
	vk.DestroyImageView(ctx.device, image.view, nil)
	vma.destroy_image(ctx.allocator, image.image, image.allocation)
}
