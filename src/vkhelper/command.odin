package vkhelper

import vk "vendor:vulkan"

// Used for single time commands within the buffer utilities.
Cmd :: struct {
    pool: vk.CommandPool,
    buffer: vk.CommandBuffer,
    fence: vk.Fence,
    queue: vk.Queue,
}
Command :: struct {
    graphics: Cmd,
    transfer: Cmd,
}

create_command :: proc(ctx: ^Context) {
	create_command_pool(ctx, ctx.graphics_queue.family_index, &ctx._cmd.graphics.pool)
	create_command_buffer(ctx, ctx._cmd.graphics.pool, &ctx._cmd.graphics.buffer)
    ctx._cmd.graphics.queue = ctx.graphics_queue.queue

	create_command_pool(ctx, ctx.transfer_queue.family_index, &ctx._cmd.transfer.pool)
	create_command_buffer(ctx, ctx._cmd.transfer.pool, &ctx._cmd.transfer.buffer)
    ctx._cmd.transfer.queue = ctx.transfer_queue.queue

	fence_info := vk.FenceCreateInfo {
		sType = .FENCE_CREATE_INFO,
		flags = {.SIGNALED},
	}
	result := vk.CreateFence(ctx.device, &fence_info, nil, &ctx._cmd.graphics.fence)
	assert(result == .SUCCESS)
	result = vk.CreateFence(ctx.device, &fence_info, nil, &ctx._cmd.transfer.fence)
	assert(result == .SUCCESS)
}

destroy_command :: proc(ctx: ^Context) {
	destroy_command_pool(ctx, ctx._cmd.graphics.pool)
    vk.DestroyFence(ctx.device, ctx._cmd.graphics.fence, nil)

	destroy_command_pool(ctx, ctx._cmd.transfer.pool)
	vk.DestroyFence(ctx.device, ctx._cmd.transfer.fence, nil)
}

begin_command :: proc(ctx: ^Context, cmd: ^Cmd) {
	result := vk.ResetFences(ctx.device, 1, &cmd.fence)
	assert(result == .SUCCESS)

	begin_info := vk.CommandBufferBeginInfo {
		sType = .COMMAND_BUFFER_BEGIN_INFO,
		flags = {.ONE_TIME_SUBMIT},
	}

	result = vk.BeginCommandBuffer(cmd.buffer, &begin_info)
	assert(result == .SUCCESS)
}

end_command :: proc(ctx: ^Context, cmd: ^Cmd) {
    result := vk.EndCommandBuffer(cmd.buffer)
	assert(result == .SUCCESS)

	submit_info := vk.SubmitInfo {
		sType              = .SUBMIT_INFO,
		commandBufferCount = 1,
		pCommandBuffers    = &cmd.buffer,
	}
	result = vk.QueueSubmit(cmd.queue, 1, &submit_info, cmd.fence)
	assert(result == .SUCCESS)

	result = vk.WaitForFences(ctx.device, 1, &cmd.fence, true, max(u64))
	assert(result == .SUCCESS)

	result = vk.ResetCommandPool(ctx.device, cmd.pool, {})
	assert(result == .SUCCESS)
}
