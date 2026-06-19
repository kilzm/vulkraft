package block

import "core:log"
_ :: log

import stbi "vendor:stb/image"
import vk "vendor:vulkan"

import vkh "../../vkhelper"

Texture_Type :: enum u16 {
	None,
	Daisy,
	Dirt,
	Grass,
	Grass_Side,
	Leaf,
	Log_Inside,
	Log_Side,
	Sand,
	Stone,
	Tall_Grass,
	Water,
}

Textures :: struct {
	images:            [Texture_Type]vkh.Image,
	sampler:           vk.Sampler,
	sprite_sampler:    vk.Sampler,
	descriptor_set:    vk.DescriptorSet,
	descriptor_pool:   vk.DescriptorPool,
	descriptor_layout: vk.DescriptorSetLayout,
}

textures_create :: proc(ctx: ^vkh.Context, textures: ^Textures) {
	_fill_textures(ctx, &textures.images)

	pool_size := vk.DescriptorPoolSize{.COMBINED_IMAGE_SAMPLER, len(Texture_Type)}

	pool_info := vk.DescriptorPoolCreateInfo {
		sType         = .DESCRIPTOR_POOL_CREATE_INFO,
		poolSizeCount = 1,
		pPoolSizes    = &pool_size,
		maxSets       = 1,
		flags         = {},
	}

	result := vk.CreateDescriptorPool(ctx.device, &pool_info, nil, &textures.descriptor_pool)
	assert(result == .SUCCESS)

	sampler_info := vk.SamplerCreateInfo {
		sType            = .SAMPLER_CREATE_INFO,
		flags            = {},
		magFilter        = .NEAREST,
		minFilter        = .NEAREST,
		mipmapMode       = .LINEAR,
		minLod           = 0,
		maxLod           = f32(textures.images[.Dirt].mip_levels),
		anisotropyEnable = true,
		maxAnisotropy    = 16,
		addressModeU     = .CLAMP_TO_EDGE,
		addressModeV     = .CLAMP_TO_EDGE,
		addressModeW     = .CLAMP_TO_EDGE,
	}
	vk.CreateSampler(ctx.device, &sampler_info, nil, &textures.sampler)

	sampler_info.mipmapMode = .NEAREST
	sampler_info.anisotropyEnable = false
	sampler_info.maxAnisotropy = 0
	sampler_info.maxLod = 0

	vk.CreateSampler(ctx.device, &sampler_info, nil, &textures.sprite_sampler)

	samplers: [Texture_Type]vk.Sampler
	for &sampler, type in samplers {
		#partial switch type {
		case .Tall_Grass, .Daisy:
			sampler = textures.sprite_sampler
		case:
			sampler = textures.sampler
		}
	}

	binding := vk.DescriptorSetLayoutBinding {
		binding         = 0,
		descriptorType  = .COMBINED_IMAGE_SAMPLER,
		descriptorCount = len(Texture_Type),
		stageFlags      = vk.ShaderStageFlags_ALL,
	}

	binding_flags := vk.DescriptorBindingFlags{.PARTIALLY_BOUND}

	layout_binding_flags := vk.DescriptorSetLayoutBindingFlagsCreateInfo {
		sType         = .DESCRIPTOR_SET_LAYOUT_BINDING_FLAGS_CREATE_INFO,
		bindingCount  = 1,
		pBindingFlags = &binding_flags,
	}

	layout_info := vk.DescriptorSetLayoutCreateInfo {
		sType        = .DESCRIPTOR_SET_LAYOUT_CREATE_INFO,
		pNext        = &layout_binding_flags,
		bindingCount = 1,
		pBindings    = &binding,
		flags        = {},
	}

	result = vk.CreateDescriptorSetLayout(
		ctx.device,
		&layout_info,
		nil,
		&textures.descriptor_layout,
	)
	assert(result == .SUCCESS)

	allocate_info := vk.DescriptorSetAllocateInfo {
		sType              = .DESCRIPTOR_SET_ALLOCATE_INFO,
		descriptorPool     = textures.descriptor_pool,
		descriptorSetCount = 1,
		pSetLayouts        = &textures.descriptor_layout,
	}

	result = vk.AllocateDescriptorSets(ctx.device, &allocate_info, &textures.descriptor_set)
	assert(result == .SUCCESS)

	image_infos: [Texture_Type]vk.DescriptorImageInfo
	for &image_info, type in image_infos {
		image_info.imageView = textures.images[type].view
		image_info.imageLayout = .SHADER_READ_ONLY_OPTIMAL
		image_info.sampler = samplers[type]
	}

	write_set := vk.WriteDescriptorSet {
		sType           = .WRITE_DESCRIPTOR_SET,
		dstSet          = textures.descriptor_set,
		dstBinding      = 0,
		dstArrayElement = 0,
		descriptorType  = .COMBINED_IMAGE_SAMPLER,
		descriptorCount = len(Texture_Type),
		pImageInfo      = &image_infos[Texture_Type(0)],
	}

	vk.UpdateDescriptorSets(ctx.device, 1, &write_set, 0, nil)
}

@(private)
_fill_textures :: proc(ctx: ^vkh.Context, images: ^[Texture_Type]vkh.Image) {
	_create_texture(ctx, &images[.None], "none")
	_create_texture(ctx, &images[.Daisy], "daisy")
	_create_texture(ctx, &images[.Dirt], "dirt")
	_create_texture(ctx, &images[.Grass], "grass")
	_create_texture(ctx, &images[.Grass_Side], "grass_side")
	_create_texture(ctx, &images[.Leaf], "leaf")
	_create_texture(ctx, &images[.Log_Inside], "log_inside")
	_create_texture(ctx, &images[.Log_Side], "log_side")
	_create_texture(ctx, &images[.Sand], "sand")
	_create_texture(ctx, &images[.Stone], "stone")
	_create_texture(ctx, &images[.Tall_Grass], "tall_grass")
	_create_texture(ctx, &images[.Water], "water")
}

@(private)
_create_texture :: proc(ctx: ^vkh.Context, image: ^vkh.Image, $name: string) {
	w, h, c: i32
	png := #load("../../../assets/textures/" + name + ".png")
	data := stbi.load_from_memory(raw_data(png), i32(len(png)), &w, &h, &c, 4)

	extent := vk.Extent3D{u32(w), u32(h), 1}
	vkh.create_image_with_data(
		ctx,
		image,
		data,
		extent,
		.R8G8B8A8_UNORM,
		{.TRANSFER_SRC, .TRANSFER_DST, .SAMPLED},
		true,
	)
	stbi.image_free(data)
}

textures_bind :: proc(
	textures: ^Textures,
	command_buffer: vk.CommandBuffer,
	pipeline_layout: vk.PipelineLayout,
) {
	vk.CmdBindDescriptorSets(
		command_buffer,
		.GRAPHICS,
		pipeline_layout,
		1,
		1,
		&textures.descriptor_set,
		0,
		nil,
	)
}

textures_destroy :: proc(ctx: ^vkh.Context, textures: ^Textures) {
	for image in textures.images {
		vkh.destroy_image(ctx, image)
	}
	vk.DestroySampler(ctx.device, textures.sampler, nil)
	vk.DestroySampler(ctx.device, textures.sprite_sampler, nil)
	vk.DestroyDescriptorSetLayout(ctx.device, textures.descriptor_layout, nil)
	vk.DestroyDescriptorPool(ctx.device, textures.descriptor_pool, nil)
}
