package vkhelper

import "core:mem"

import vma "libs:vma"

import vk "vendor:vulkan"

Buffer :: struct {
	buffer:     vk.Buffer,
	allocation: vma.Allocation,
	info:       vma.Allocation_Info,
}

create_buffer :: proc(
	ctx: ^Context,
	buffer: ^Buffer,
	size: u64,
	usage: vk.BufferUsageFlags,
	mem_usage: vma.Memory_Usage,
	flags: vma.Allocation_Create_Flags,
) {
	buffer_info := vk.BufferCreateInfo {
		sType = .BUFFER_CREATE_INFO,
		size  = vk.DeviceSize(size),
		usage = usage,
	}

	vma_alloc_info := vma.Allocation_Create_Info {
		usage = mem_usage,
		flags = flags,
	}

	result := vma.create_buffer(
		ctx.allocator,
		buffer_info,
		vma_alloc_info,
		&buffer.buffer,
		&buffer.allocation,
		&buffer.info,
	)
	assert(result == .SUCCESS)
}

destroy_buffer :: proc(ctx: ^Context, buffer: Buffer) {
	vma.destroy_buffer(ctx.allocator, buffer.buffer, buffer.allocation)
}

upload_data_to_buffer :: proc(ctx: ^Context, buffer: Buffer, data: []$T) {
	size := u64(size_of(T) * len(data))
	assert(size <= u64(buffer.info.size))
	staging_buffer: Buffer
	create_buffer(
		ctx,
		&staging_buffer,
		size,
		{.TRANSFER_SRC},
		.Auto,
		{.Host_Access_Sequential_Write, .Mapped},
	)

	mem.copy(staging_buffer.info.mapped_data, raw_data(data), int(size))

	begin_command(ctx, &ctx._cmd.transfer)

	copy_region := vk.BufferCopy {
		srcOffset = 0,
		dstOffset = 0,
		size      = vk.DeviceSize(size),
	}
	vk.CmdCopyBuffer(ctx._cmd.transfer.buffer, staging_buffer.buffer, buffer.buffer, 1, &copy_region)

	end_command(ctx, &ctx._cmd.transfer)

	destroy_buffer(ctx, staging_buffer)
}

/*
Specify buffer type through usage parameter.
*/
create_local_buffer :: proc(
	ctx: ^Context,
	buffer: ^Buffer,
	size: u64,
	usage: vk.BufferUsageFlags,
) {
	create_buffer(ctx, buffer, size, usage | {.TRANSFER_DST}, .Auto, {})
}

create_local_buffer_with_data :: proc(
	ctx: ^Context,
	buffer: ^Buffer,
	data: []$T,
	usage: vk.BufferUsageFlags,
) {
    size := u64(size_of(T) * len(data))
    create_local_buffer(ctx, buffer, size, usage)
    upload_data_to_buffer(ctx, buffer^, data)
}
