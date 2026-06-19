package vkhelper

import rt "base:runtime"
import "core:log"

import "vendor:glfw"
import vk "vendor:vulkan"

_create_logical_device :: proc(ctx: ^Context, device_extensions: []cstring) {
	queue_family_count: u32
	vk.GetPhysicalDeviceQueueFamilyProperties(ctx.physical_device, &queue_family_count, nil)
	queue_families := make([]vk.QueueFamilyProperties, queue_family_count)
	defer delete(queue_families)

	vk.GetPhysicalDeviceQueueFamilyProperties(
		ctx.physical_device,
		&queue_family_count,
		raw_data(queue_families),
	)

	graphics_queue_index := -1
	transfer_queue_index := -1

	for &queue_family, i in queue_families {
		glfw_support := glfw.GetPhysicalDevicePresentationSupport(
			ctx.instance,
			ctx.physical_device,
			u32(i),
		)
		if queue_family.queueCount > 0 &&
		   bool(glfw_support) &&
		   .GRAPHICS in queue_family.queueFlags {
			graphics_queue_index = i
			break
		}
	}

	for &queue_family, i in queue_families {
		if queue_family.queueCount > 0 &&
		   .TRANSFER in queue_family.queueFlags &&
		   .GRAPHICS not_in queue_family.queueFlags &&
		   .COMPUTE not_in queue_family.queueFlags {
			transfer_queue_index = i
			break
		}
	}

	if transfer_queue_index < 0 {
		transfer_queue_index = graphics_queue_index
		log.debug(
			"No dedicated transfer queue family found; reusing graphics queue family for transfers.",
		)
	}

	if graphics_queue_index < 0 {
		log.panic("Could not find a suitable graphics queue.")
	}

	if graphics_queue_index < 0 || transfer_queue_index < 0 {
		log.panic("Could not find separate transfer and graphics queues.")
	}


	queue_priority := f32(1.0)
	queue_create_infos := [2]vk.DeviceQueueCreateInfo {
		{
			sType = .DEVICE_QUEUE_CREATE_INFO,
			queueFamilyIndex = u32(graphics_queue_index),
			queueCount = 1,
			pQueuePriorities = &queue_priority,
		},
		{
			sType = .DEVICE_QUEUE_CREATE_INFO,
			queueFamilyIndex = u32(transfer_queue_index),
			queueCount = 1,
			pQueuePriorities = &queue_priority,
		},
	}

	indexing := vk.PhysicalDeviceDescriptorIndexingFeatures {
		sType = .PHYSICAL_DEVICE_DESCRIPTOR_INDEXING_FEATURES,
	}

	physical2 := vk.PhysicalDeviceFeatures2 {
		sType = .PHYSICAL_DEVICE_FEATURES_2,
		pNext = &indexing,
	}

	vk.GetPhysicalDeviceFeatures2(ctx.physical_device, &physical2)

	dynamic_rendering := vk.PhysicalDeviceDynamicRenderingFeatures {
		sType            = .PHYSICAL_DEVICE_DYNAMIC_RENDERING_FEATURES,
		pNext            = &physical2,
		dynamicRendering = true,
	}

	synchronization2 := vk.PhysicalDeviceSynchronization2Features {
		sType            = .PHYSICAL_DEVICE_SYNCHRONIZATION_2_FEATURES,
		pNext            = &dynamic_rendering,
		synchronization2 = true,
	}

	create_info := vk.DeviceCreateInfo {
		sType                   = .DEVICE_CREATE_INFO,
		pNext                   = &synchronization2,
		queueCreateInfoCount    = len(queue_create_infos),
		pQueueCreateInfos       = &queue_create_infos[0],
		enabledExtensionCount   = u32(len(device_extensions)),
		ppEnabledExtensionNames = raw_data(device_extensions),
	}

	result := vk.CreateDevice(ctx.physical_device, &create_info, nil, &ctx.device)
	if result != .SUCCESS {
		log.panic("Failed to create logical device.")
	}

	log.info("Created logical device.")

	ctx.graphics_queue.family_index = u32(graphics_queue_index)
	vk.GetDeviceQueue(ctx.device, ctx.graphics_queue.family_index, 0, &ctx.graphics_queue.queue)

	ctx.transfer_queue.family_index = u32(transfer_queue_index)
	vk.GetDeviceQueue(ctx.device, ctx.transfer_queue.family_index, 0, &ctx.transfer_queue.queue)
}

_select_physical_device :: proc(ctx: ^Context) {
	device_count: u32
	result := vk.EnumeratePhysicalDevices(ctx.instance, &device_count, nil)
	assert(result == .SUCCESS)
	log.debug("Found", device_count, "GPU(s).")

	if device_count == 0 {
		log.panic("No usable GPU found.")
	}

	physical_devices := make([]vk.PhysicalDevice, device_count)
	defer delete(physical_devices)
	result = vk.EnumeratePhysicalDevices(ctx.instance, &device_count, raw_data(physical_devices))
	assert(result == .SUCCESS)

	ctx.physical_device = physical_devices[0]

	for &device, i in physical_devices {
		properties := vk.PhysicalDeviceProperties{}
		vk.GetPhysicalDeviceProperties(device, &properties)

		if properties.deviceType == .DISCRETE_GPU {
			ctx.physical_device = device
		}
		log.debugf("GPU %d: %s.", i + 1, properties.deviceName)
	}

	vk.GetPhysicalDeviceProperties(ctx.physical_device, &ctx.physical_properties.properties)

	log.infof("Selected GPU: %s.", ctx.physical_properties.properties.deviceName)

	vk.GetPhysicalDeviceMemoryProperties(
		ctx.physical_device,
		&ctx.physical_properties.memory_properties,
	)
	for i in 0 ..< ctx.physical_properties.memory_properties.memoryHeapCount {
		heap := ctx.physical_properties.memory_properties.memoryHeaps[i]
		log.debugf(
			"Heap %d: Size: %d bytes. Device local: %t.",
			i,
			heap.size,
			.DEVICE_LOCAL in heap.flags,
		)
	}
}

_init_instance :: proc(ctx: ^Context, extensions: []cstring) {
	result: vk.Result
	application_info := vk.ApplicationInfo {
		sType              = .APPLICATION_INFO,
		pApplicationName   = "App",
		applicationVersion = vk.MAKE_VERSION(0, 1, 0),
		apiVersion         = vk.API_VERSION_1_3,
	}

	supported_layer_count: u32
	result = vk.EnumerateInstanceLayerProperties(&supported_layer_count, nil)
	assert(result == .SUCCESS)

	supported_layers := make([]vk.LayerProperties, supported_layer_count)
	defer delete(supported_layers)
	result = vk.EnumerateInstanceLayerProperties(
		&supported_layer_count,
		raw_data(supported_layers),
	)
	assert(result == .SUCCESS)

	log.debug("Supported Layers:")
	for &layer in supported_layers {
		log.debugf("%s %s", layer.layerName, layer.description)
	}

	supported_extension_count: u32
	result = vk.EnumerateInstanceExtensionProperties(nil, &supported_extension_count, nil)
	assert(result == .SUCCESS)

	supported_extensions := make([]vk.ExtensionProperties, supported_extension_count)
	defer delete(supported_extensions)
	result = vk.EnumerateInstanceExtensionProperties(
		nil,
		&supported_extension_count,
		raw_data(supported_extensions),
	)
	assert(result == .SUCCESS)

	log.debug("Supported Extensions:")
	for &extension in supported_extensions {
		log.debugf("%s", extension.extensionName)
	}

	when ODIN_DEBUG {
		enabled_layers := []cstring{"VK_LAYER_KHRONOS_validation"}
	} else {
		enabled_layers := []cstring{}
	}

	enable_validation_features := []vk.ValidationFeatureEnableEXT {
		.BEST_PRACTICES,
		.SYNCHRONIZATION_VALIDATION,
	}
	validation_features := vk.ValidationFeaturesEXT {
		sType                         = .VALIDATION_FEATURES_EXT,
		enabledValidationFeatureCount = u32(len(enable_validation_features)),
		pEnabledValidationFeatures    = raw_data(enable_validation_features),
	}

	create_info := vk.InstanceCreateInfo {
		sType                   = .INSTANCE_CREATE_INFO,
		pNext                   = &validation_features,
		pApplicationInfo        = &application_info,
		enabledLayerCount       = u32(len(enabled_layers)),
		ppEnabledLayerNames     = raw_data(enabled_layers),
		enabledExtensionCount   = u32(len(extensions)),
		ppEnabledExtensionNames = raw_data(extensions),
	}

	result = vk.CreateInstance(&create_info, nil, &ctx.instance)
	if result != .SUCCESS {
		log.panic("Error creating vulkan instance.")
	}

	log.info("Created vulkan instance.")
}

_init_debugging :: proc(ctx: ^Context) {
	debug_report_callback :: proc "system" (
		severity: vk.DebugUtilsMessageSeverityFlagsEXT,
		types: vk.DebugUtilsMessageTypeFlagsEXT,
		callback_data: ^vk.DebugUtilsMessengerCallbackDataEXT,
		user_data: rawptr,
	) -> b32 {
		context = rt.default_context()
		context.logger = (cast(^log.Logger)user_data)^
		if .ERROR in severity {
			log.error(callback_data.pMessage)
		} else if .WARNING in severity {
			log.warn(callback_data.pMessage)
		} else {
			log.debug(callback_data.pMessage)
		}
		return false
	}

	ctx.debug.logger = new_clone(context.logger)
	create_info := vk.DebugUtilsMessengerCreateInfoEXT {
		sType           = .DEBUG_UTILS_MESSENGER_CREATE_INFO_EXT,
		messageSeverity = {.ERROR, .WARNING},
		messageType     = {.GENERAL, .PERFORMANCE, .VALIDATION},
		pfnUserCallback = debug_report_callback,
		pUserData       = ctx.debug.logger,
	}
	result := vk.CreateDebugUtilsMessengerEXT(ctx.instance, &create_info, nil, &ctx.debug.callback)
	assert(result == .SUCCESS)
}
