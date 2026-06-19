package vkhelper

import vk "vendor:vulkan"

create_command_pool :: proc(ctx: ^Context, queue_family_index: u32, command_pool: ^vk.CommandPool) {
    create_info := vk.CommandPoolCreateInfo {
        sType = .COMMAND_POOL_CREATE_INFO,
        flags = {.TRANSIENT},
        queueFamilyIndex = queue_family_index,
    }

    result := vk.CreateCommandPool(ctx.device, &create_info, nil, command_pool)
    assert(result == .SUCCESS)
}

destroy_command_pool :: proc(ctx: ^Context, command_pool: vk.CommandPool) {
    vk.DestroyCommandPool(ctx.device, command_pool, nil)
}

create_command_buffer :: proc(ctx: ^Context, command_pool: vk.CommandPool, command_buffer: ^vk.CommandBuffer) {
    allocate_info := vk.CommandBufferAllocateInfo {
        sType = .COMMAND_BUFFER_ALLOCATE_INFO,
        level = .PRIMARY,
        commandBufferCount = 1,
        commandPool = command_pool,
    }

    result := vk.AllocateCommandBuffers(ctx.device, &allocate_info, command_buffer)
    assert(result == .SUCCESS)
}

create_command_buffers :: proc(ctx: ^Context, command_pool: vk.CommandPool, command_buffers: []vk.CommandBuffer) {
    allocate_info := vk.CommandBufferAllocateInfo {
        sType = .COMMAND_BUFFER_ALLOCATE_INFO,
        level = .PRIMARY,
        commandBufferCount = u32(len(command_buffers)),
        commandPool = command_pool,
    }

    result := vk.AllocateCommandBuffers(ctx.device, &allocate_info, raw_data(command_buffers))
    assert(result == .SUCCESS)
}
