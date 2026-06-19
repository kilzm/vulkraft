package vkhelper

import vk "vendor:vulkan"

Synchronization :: struct(FRAMES_IN_FLIGHT: u32) {
	fences:                                 [FRAMES_IN_FLIGHT]vk.Fence,
	acquire_semaphores, release_semaphores: [FRAMES_IN_FLIGHT]vk.Semaphore,
	frame_index:                            u32,
}

create_sync_objects :: proc(ctx: ^Context, sync: ^Synchronization($FRAMES_IN_FLIGHT)) {
	for i in 0 ..< FRAMES_IN_FLIGHT {
		{
			create_info := vk.FenceCreateInfo {
				sType = .FENCE_CREATE_INFO,
				flags = {.SIGNALED},
			}
			result := vk.CreateFence(ctx.device, &create_info, nil, &sync.fences[i])
			assert(result == .SUCCESS)
		}
		{
			create_info := vk.SemaphoreCreateInfo {
				sType = .SEMAPHORE_CREATE_INFO,
			}
            result := vk.CreateSemaphore(ctx.device, &create_info, nil, &sync.acquire_semaphores[i])
            assert(result == .SUCCESS)
			result = vk.CreateSemaphore(ctx.device, &create_info, nil, &sync.release_semaphores[i])
            assert(result == .SUCCESS)
		}
	}
}

destroy_sync_objects :: proc(ctx: ^Context, sync: ^Synchronization($FRAMES_IN_FLIGHT)) {
	for i in 0 ..< FRAMES_IN_FLIGHT {
		vk.DestroyFence(ctx.device, sync.fences[i], nil)
		vk.DestroySemaphore(ctx.device, sync.acquire_semaphores[i], nil)
		vk.DestroySemaphore(ctx.device, sync.release_semaphores[i], nil)
	}
}

recreate_acquire_semaphore :: proc(ctx: ^Context, sync: ^Synchronization($FRAMES_IN_FLIGHT)) {
	vk.DestroySemaphore(ctx.device, sync.acquire_semaphores[sync.frame_index], nil)
	create_info := vk.SemaphoreCreateInfo {
		sType = .SEMAPHORE_CREATE_INFO,
	}
	vk.CreateSemaphore(ctx.device, &create_info, nil, &sync.acquire_semaphores[sync.frame_index])
}

wait_fence :: proc(ctx: ^Context, sync: ^Synchronization($FRAMES_IN_FLIGHT)) {
    result := vk.WaitForFences(ctx.device, 1, &sync.fences[sync.frame_index], true, max(u64))
    assert(result == .SUCCESS)
}

reset_fence :: proc(ctx: ^Context, sync: ^Synchronization($FRAMES_IN_FLIGHT)) {
    result := vk.ResetFences(ctx.device, 1, &sync.fences[sync.frame_index])
    assert(result == .SUCCESS)
}
