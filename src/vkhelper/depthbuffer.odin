package vkhelper

import vk "vendor:vulkan"

create_depthbuffers :: proc(
	ctx: ^Context,
	depthbuffers: ^[dynamic]Image,
) {
	resize(depthbuffers, len(ctx.swapchain.images))
	for &depthbuffer in depthbuffers {
		create_image(
			ctx,
			&depthbuffer,
			{ctx.swapchain.extent.width, ctx.swapchain.extent.height, 1},
			.D32_SFLOAT,
			{.DEPTH_STENCIL_ATTACHMENT},
		)
	}
}

clear_depthbuffers :: proc(ctx: ^Context, depthbuffers: ^[dynamic]Image) {
	for depthbuffer in depthbuffers {
		destroy_image(ctx, depthbuffer)
	}
	clear(depthbuffers)
}

destroy_depthbuffers :: proc(ctx: ^Context, depthbuffers: [dynamic]Image) {
	for &depthbuffer in depthbuffers {
		destroy_image(ctx, depthbuffer)
	}
	delete(depthbuffers)
}
