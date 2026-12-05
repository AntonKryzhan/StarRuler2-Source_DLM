module vulkan
import vulkan_abi
import vulkan_shaders
import geometry
import math3d

native {
    record Sr2VkContext repr(C) {
        loader: OpaqueHandle;
        instance: OpaqueHandle;
        physical: OpaqueHandle;
        device: OpaqueHandle;
        queue: OpaqueHandle;
        family: U32;
        wireframe: Bool;
        memory: VkPhysicalDeviceMemoryProperties;
        color_image: U64;
        color_memory: U64;
        color_view: U64;
        depth_image: U64;
        depth_memory: U64;
        depth_view: U64;
        geometry: U64;
        geometry_memory: U64;
        readback: U64;
        readback_memory: U64;
        render_pass: U64;
        framebuffer: U64;
        vertex_shader: U64;
        fragment_shader: U64;
        layout: U64;
        pipeline: U64;
        command_pool: U64;
        command: OpaqueHandle;
        fence: U64;
    }

    unsafe fn sr2_vk_present(value: OpaqueHandle) -> Bool {
        return address(handle_ptr<U8>(value)) != 0;
    }

    unsafe fn sr2_vk_release(context: &mut Sr2VkContext) -> Unit {
        if sr2_vk_present(context.device) {
            sr2_vkDeviceWaitIdle(context.loader, context.device);
            if context.fence != 0 { sr2_vkDestroyFence(context.loader, context.device, context.fence, null<U8>()); }
            if context.command_pool != 0 { sr2_vkDestroyCommandPool(context.loader, context.device, context.command_pool, null<U8>()); }
            if context.pipeline != 0 { sr2_vkDestroyPipeline(context.loader, context.device, context.pipeline, null<U8>()); }
            if context.layout != 0 { sr2_vkDestroyPipelineLayout(context.loader, context.device, context.layout, null<U8>()); }
            if context.vertex_shader != 0 { sr2_vkDestroyShaderModule(context.loader, context.device, context.vertex_shader, null<U8>()); }
            if context.fragment_shader != 0 { sr2_vkDestroyShaderModule(context.loader, context.device, context.fragment_shader, null<U8>()); }
            if context.framebuffer != 0 { sr2_vkDestroyFramebuffer(context.loader, context.device, context.framebuffer, null<U8>()); }
            if context.render_pass != 0 { sr2_vkDestroyRenderPass(context.loader, context.device, context.render_pass, null<U8>()); }
            if context.color_view != 0 { sr2_vkDestroyImageView(context.loader, context.device, context.color_view, null<U8>()); }
            if context.depth_view != 0 { sr2_vkDestroyImageView(context.loader, context.device, context.depth_view, null<U8>()); }
            if context.color_image != 0 { sr2_vkDestroyImage(context.loader, context.device, context.color_image, null<U8>()); }
            if context.depth_image != 0 { sr2_vkDestroyImage(context.loader, context.device, context.depth_image, null<U8>()); }
            if context.geometry != 0 { sr2_vkDestroyBuffer(context.loader, context.device, context.geometry, null<U8>()); }
            if context.readback != 0 { sr2_vkDestroyBuffer(context.loader, context.device, context.readback, null<U8>()); }
            if context.color_memory != 0 { sr2_vkFreeMemory(context.loader, context.device, context.color_memory, null<U8>()); }
            if context.depth_memory != 0 { sr2_vkFreeMemory(context.loader, context.device, context.depth_memory, null<U8>()); }
            if context.geometry_memory != 0 { sr2_vkFreeMemory(context.loader, context.device, context.geometry_memory, null<U8>()); }
            if context.readback_memory != 0 { sr2_vkFreeMemory(context.loader, context.device, context.readback_memory, null<U8>()); }
            sr2_vkDestroyDevice(context.loader, context.device, null<U8>());
        }
        if sr2_vk_present(context.instance) { sr2_vkDestroyInstance(context.loader, context.instance, null<U8>()); }
        if sr2_vk_present(context.loader) { sr2_vk_loader_close(context.loader); }
    }

    unsafe fn sr2_vk_device(context: &mut Sr2VkContext) -> I32 {
        context.loader = sr2_vk_loader_open();
        if !sr2_vk_present(context.loader) { return -3; }
        let mut instance_info: VkInstanceCreateInfo = zero<VkInstanceCreateInfo>();
        instance_info.sType = 1;
        let mut status: I32 = sr2_vkCreateInstance(context.loader, as_raw(borrowed_ptr(&mut instance_info)), null<U8>(), as_raw(borrowed_ptr(&mut context.instance)));
        if status != 0 { return status; }
        let mut count: U32 = 0;
        status = sr2_vkEnumeratePhysicalDevices(context.loader, context.instance, as_raw(borrowed_ptr(&mut count)), null<OpaqueHandle>());
        if status != 0 { return status; }
        if count == 0 || count > 256 { return -3; }
        let mut adapters: Buffer<OpaqueHandle> = buffer<OpaqueHandle>(cast<USize>(count));
        status = sr2_vkEnumeratePhysicalDevices(context.loader, context.instance, as_raw(borrowed_ptr(&mut count)), data(&mut adapters));
        if status != 0 { return status; }
        for adapter in 0..cast<USize>(count) {
            let mut queue_count: U32 = 0;
            sr2_vkGetPhysicalDeviceQueueFamilyProperties(context.loader, adapters[adapter], as_raw(borrowed_ptr(&mut queue_count)), null<VkQueueFamilyProperties>());
            if queue_count == 0 || queue_count > 256 { continue; }
            let mut queues: Buffer<VkQueueFamilyProperties> = buffer<VkQueueFamilyProperties>(cast<USize>(queue_count));
            sr2_vkGetPhysicalDeviceQueueFamilyProperties(context.loader, adapters[adapter], as_raw(borrowed_ptr(&mut queue_count)), data(&mut queues));
            for queue in 0..cast<USize>(queue_count) {
                if queues[queue].queueCount == 0 || (queues[queue].queueFlags & 1) == 0 { continue; }
                context.physical = adapters[adapter];
                context.family = cast<U32>(queue);
                break;
            }
            if sr2_vk_present(context.physical) { break; }
        }
        if !sr2_vk_present(context.physical) { return -3; }
        sr2_vkGetPhysicalDeviceMemoryProperties(context.loader, context.physical, as_raw(borrowed_ptr(&mut context.memory)));
        if context.memory.memoryTypeCount > 32 || context.memory.memoryHeapCount > 16 { return -3; }
        let mut priority: F32 = 1.0;
        let mut queue_info: VkDeviceQueueCreateInfo = zero<VkDeviceQueueCreateInfo>();
        queue_info.sType = 2;
        queue_info.queueFamilyIndex = context.family;
        queue_info.queueCount = 1;
        queue_info.pQueuePriorities = as_raw(borrowed_ptr(&mut priority));
        let mut device_info: VkDeviceCreateInfo = zero<VkDeviceCreateInfo>();
        device_info.sType = 3;
        device_info.queueCreateInfoCount = 1;
        device_info.pQueueCreateInfos = as_raw(borrowed_ptr(&mut queue_info));
        let mut features: VkPhysicalDeviceFeatures = zero<VkPhysicalDeviceFeatures>();
        sr2_vkGetPhysicalDeviceFeatures(context.loader, context.physical, as_raw(borrowed_ptr(&mut features)));
        context.wireframe = features.fillModeNonSolid != 0;
        let mut enabled: VkPhysicalDeviceFeatures = zero<VkPhysicalDeviceFeatures>();
        enabled.fillModeNonSolid = features.fillModeNonSolid;
        device_info.pEnabledFeatures = handle_ptr<U8>(handle(as_raw(borrowed_ptr(&mut enabled))));
        status = sr2_vkCreateDevice(context.loader, context.physical, as_raw(borrowed_ptr(&mut device_info)), null<U8>(), as_raw(borrowed_ptr(&mut context.device)));
        if status != 0 { return status; }
        sr2_vkGetDeviceQueue(context.loader, context.device, context.family, 0, as_raw(borrowed_ptr(&mut context.queue)));
        if !sr2_vk_present(context.queue) { return -3; }
        return 0;
    }

    unsafe fn sr2_vk_allocate(context: Sr2VkContext, requirements: VkMemoryRequirements,
        flags: U32, memory: Ptr<U64>) -> I32 {
        let mut choice: U32 = 32;
        for index in 0..cast<USize>(context.memory.memoryTypeCount) {
            if (requirements.memoryTypeBits & (U32(1) << cast<U32>(index))) != 0
                && (context.memory.memoryTypes[index].propertyFlags & flags) == flags {
                choice = cast<U32>(index);
                break;
            }
        }
        if choice == 32 { return -8; }
        let mut info: VkMemoryAllocateInfo = zero<VkMemoryAllocateInfo>();
        info.sType = 5;
        info.allocationSize = requirements.size;
        info.memoryTypeIndex = choice;
        return sr2_vkAllocateMemory(context.loader, context.device, as_raw(borrowed_ptr(&mut info)), null<U8>(), memory);
    }

    unsafe fn sr2_vk_image(context: Sr2VkContext, width: U32, height: U32,
        depth: Bool, image: Ptr<U64>, memory: Ptr<U64>, view: Ptr<U64>) -> I32 {
        let mut format: U32 = 37;
        let mut usage: U32 = 17;
        let mut aspect: U32 = 1;
        if depth { format = 126; usage = 32; aspect = 2; }
        let mut image_info: VkImageCreateInfo = zero<VkImageCreateInfo>();
        image_info.sType = 14;
        image_info.imageType = 1;
        image_info.format = format;
        image_info.extent = VkExtent3D(width, height, 1);
        image_info.mipLevels = 1;
        image_info.arrayLayers = 1;
        image_info.samples = 1;
        image_info.usage = usage;
        let mut status: I32 = sr2_vkCreateImage(context.loader, context.device, as_raw(borrowed_ptr(&mut image_info)), null<U8>(), image);
        if status != 0 { return status; }
        let mut requirements: VkMemoryRequirements = zero<VkMemoryRequirements>();
        sr2_vkGetImageMemoryRequirements(context.loader, context.device, *image, as_raw(borrowed_ptr(&mut requirements)));
        status = sr2_vk_allocate(context, requirements, 0, memory);
        if status != 0 { return status; }
        status = sr2_vkBindImageMemory(context.loader, context.device, *image, *memory, 0);
        if status != 0 { return status; }
        let mut view_info: VkImageViewCreateInfo = zero<VkImageViewCreateInfo>();
        view_info.sType = 15;
        view_info.image = *image;
        view_info.viewType = 1;
        view_info.format = format;
        view_info.subresourceRange = VkImageSubresourceRange(aspect, 0, 1, 0, 1);
        return sr2_vkCreateImageView(context.loader, context.device, as_raw(borrowed_ptr(&mut view_info)), null<U8>(), view);
    }

    unsafe fn sr2_vk_buffer(context: Sr2VkContext, size: U64, usage: U32,
        buffer: Ptr<U64>, memory: Ptr<U64>) -> I32 {
        let mut info: VkBufferCreateInfo = zero<VkBufferCreateInfo>();
        info.sType = 12;
        info.size = size;
        info.usage = usage;
        let mut status: I32 = sr2_vkCreateBuffer(context.loader, context.device, as_raw(borrowed_ptr(&mut info)), null<U8>(), buffer);
        if status != 0 { return status; }
        let mut requirements: VkMemoryRequirements = zero<VkMemoryRequirements>();
        sr2_vkGetBufferMemoryRequirements(context.loader, context.device, *buffer, as_raw(borrowed_ptr(&mut requirements)));
        status = sr2_vk_allocate(context, requirements, 6, memory);
        if status != 0 { return status; }
        return sr2_vkBindBufferMemory(context.loader, context.device, *buffer, *memory, 0);
    }

    unsafe fn sr2_vk_render_pass(context: &mut Sr2VkContext, width: U32, height: U32) -> I32 {
        let mut attachments: Array<VkAttachmentDescription,2> = zero<Array<VkAttachmentDescription,2>>();
        attachments[0] = VkAttachmentDescription(0,37,1,1,0,2,1,0,6);
        attachments[1] = VkAttachmentDescription(0,126,1,1,1,2,1,0,3);
        let mut color: VkAttachmentReference = VkAttachmentReference(0,2);
        let mut depth: VkAttachmentReference = VkAttachmentReference(1,3);
        let mut subpass: VkSubpassDescription = zero<VkSubpassDescription>();
        subpass.colorAttachmentCount = 1;
        subpass.pColorAttachments = as_raw(borrowed_ptr(&mut color));
        subpass.pDepthStencilAttachment = as_raw(borrowed_ptr(&mut depth));
        let mut dependencies: Array<VkSubpassDependency,2> = zero<Array<VkSubpassDependency,2>>();
        dependencies[0] = VkSubpassDependency(4294967295,0,1,1280,0,1280,0);
        dependencies[1] = VkSubpassDependency(0,4294967295,1024,4096,256,2048,0);
        let mut info: VkRenderPassCreateInfo = zero<VkRenderPassCreateInfo>();
        info.sType = 38;
        info.attachmentCount = 2;
        info.pAttachments = data(&mut attachments);
        info.subpassCount = 1;
        info.pSubpasses = as_raw(borrowed_ptr(&mut subpass));
        info.dependencyCount = 2;
        info.pDependencies = data(&mut dependencies);
        let mut status: I32 = sr2_vkCreateRenderPass(context.loader, context.device, as_raw(borrowed_ptr(&mut info)), null<U8>(), as_raw(borrowed_ptr(&mut context.render_pass)));
        if status != 0 { return status; }
        let mut views: Array<U64,2> = array<Array<U64,2>>(context.color_view,context.depth_view);
        let mut framebuffer: VkFramebufferCreateInfo = zero<VkFramebufferCreateInfo>();
        framebuffer.sType = 37;
        framebuffer.renderPass = context.render_pass;
        framebuffer.attachmentCount = 2;
        framebuffer.pAttachments = data(&mut views);
        framebuffer.width = width;
        framebuffer.height = height;
        framebuffer.layers = 1;
        return sr2_vkCreateFramebuffer(context.loader, context.device, as_raw(borrowed_ptr(&mut framebuffer)), null<U8>(), as_raw(borrowed_ptr(&mut context.framebuffer)));
    }

    unsafe fn sr2_vk_pipeline(context: &mut Sr2VkContext, width: U32, height: U32) -> I32 {
        let mut vertex: Array<U32,311> = sr2_vk_vert_code();
        let mut fragment: Array<U32,202> = sr2_vk_frag_code();
        let mut shader: VkShaderModuleCreateInfo = zero<VkShaderModuleCreateInfo>();
        shader.sType = 16;
        shader.codeSize = len(&vertex) * 4;
        shader.pCode = data(&mut vertex);
        let mut status: I32 = sr2_vkCreateShaderModule(context.loader, context.device, as_raw(borrowed_ptr(&mut shader)), null<U8>(), as_raw(borrowed_ptr(&mut context.vertex_shader)));
        if status != 0 { return status; }
        shader.codeSize = len(&fragment) * 4;
        shader.pCode = data(&mut fragment);
        status = sr2_vkCreateShaderModule(context.loader, context.device, as_raw(borrowed_ptr(&mut shader)), null<U8>(), as_raw(borrowed_ptr(&mut context.fragment_shader)));
        if status != 0 { return status; }
        let mut push: VkPushConstantRange = VkPushConstantRange(1,0,64);
        let mut layout_info: VkPipelineLayoutCreateInfo = zero<VkPipelineLayoutCreateInfo>();
        layout_info.sType = 30;
        layout_info.pushConstantRangeCount = 1;
        layout_info.pPushConstantRanges = as_raw(borrowed_ptr(&mut push));
        status = sr2_vkCreatePipelineLayout(context.loader, context.device, as_raw(borrowed_ptr(&mut layout_info)), null<U8>(), as_raw(borrowed_ptr(&mut context.layout)));
        if status != 0 { return status; }
        let mut entry: Array<U8,5> = array<Array<U8,5>>(U8(109),U8(97),U8(105),U8(110),U8(0));
        let mut stages: Array<VkPipelineShaderStageCreateInfo,2> = zero<Array<VkPipelineShaderStageCreateInfo,2>>();
        stages[0].sType = 18;
        stages[0].stage = 1;
        stages[0].module = context.vertex_shader;
        stages[0].pName = data(&mut entry);
        stages[1].sType = 18;
        stages[1].stage = 16;
        stages[1].module = context.fragment_shader;
        stages[1].pName = data(&mut entry);
        let mut binding: VkVertexInputBindingDescription = VkVertexInputBindingDescription(0,32,0);
        let mut attributes: Array<VkVertexInputAttributeDescription,2> = array<Array<VkVertexInputAttributeDescription,2>>(
            VkVertexInputAttributeDescription(0,0,106,20),VkVertexInputAttributeDescription(1,0,106,8));
        let mut input: VkPipelineVertexInputStateCreateInfo = zero<VkPipelineVertexInputStateCreateInfo>();
        input.sType = 19;
        input.vertexBindingDescriptionCount = 1;
        input.pVertexBindingDescriptions = as_raw(borrowed_ptr(&mut binding));
        input.vertexAttributeDescriptionCount = 2;
        input.pVertexAttributeDescriptions = data(&mut attributes);
        let mut assembly: VkPipelineInputAssemblyStateCreateInfo = zero<VkPipelineInputAssemblyStateCreateInfo>();
        assembly.sType = 20;
        assembly.topology = 3;
        let mut viewport: VkViewport = VkViewport(0.0,0.0,cast<F32>(width),cast<F32>(height),0.0,1.0);
        let mut rectangle: VkRect2D = VkRect2D(VkOffset2D(0,0),VkExtent2D(width,height));
        let mut viewport_state: VkPipelineViewportStateCreateInfo = zero<VkPipelineViewportStateCreateInfo>();
        viewport_state.sType = 22;
        viewport_state.viewportCount = 1;
        viewport_state.pViewports = as_raw(borrowed_ptr(&mut viewport));
        viewport_state.scissorCount = 1;
        viewport_state.pScissors = as_raw(borrowed_ptr(&mut rectangle));
        let mut raster: VkPipelineRasterizationStateCreateInfo = zero<VkPipelineRasterizationStateCreateInfo>();
        raster.sType = 23;
        raster.lineWidth = 1.0;
        let mut samples: VkPipelineMultisampleStateCreateInfo = zero<VkPipelineMultisampleStateCreateInfo>();
        samples.sType = 24;
        samples.rasterizationSamples = 1;
        let mut depth: VkPipelineDepthStencilStateCreateInfo = zero<VkPipelineDepthStencilStateCreateInfo>();
        depth.sType = 25;
        depth.depthTestEnable = 1;
        depth.depthWriteEnable = 1;
        depth.depthCompareOp = 1;
        let mut blend_attachment: VkPipelineColorBlendAttachmentState = zero<VkPipelineColorBlendAttachmentState>();
        blend_attachment.colorWriteMask = 15;
        let mut blend: VkPipelineColorBlendStateCreateInfo = zero<VkPipelineColorBlendStateCreateInfo>();
        blend.sType = 26;
        blend.attachmentCount = 1;
        blend.pAttachments = as_raw(borrowed_ptr(&mut blend_attachment));
        let mut info: VkGraphicsPipelineCreateInfo = zero<VkGraphicsPipelineCreateInfo>();
        info.sType = 28;
        info.stageCount = 2;
        info.pStages = data(&mut stages);
        info.pVertexInputState = as_raw(borrowed_ptr(&mut input));
        info.pInputAssemblyState = as_raw(borrowed_ptr(&mut assembly));
        info.pViewportState = as_raw(borrowed_ptr(&mut viewport_state));
        info.pRasterizationState = as_raw(borrowed_ptr(&mut raster));
        info.pMultisampleState = as_raw(borrowed_ptr(&mut samples));
        info.pDepthStencilState = as_raw(borrowed_ptr(&mut depth));
        info.pColorBlendState = as_raw(borrowed_ptr(&mut blend));
        info.layout = context.layout;
        info.renderPass = context.render_pass;
        info.basePipelineIndex = -1;
        return sr2_vkCreateGraphicsPipelines(context.loader, context.device, 0, 1, as_raw(borrowed_ptr(&mut info)), null<U8>(), as_raw(borrowed_ptr(&mut context.pipeline)));
    }

    unsafe fn sr2_vk_record(context: &mut Sr2VkContext, width: U32, height: U32,
        vertex_bytes: U64, index_count: U32, matrix: Sr2Matrix) -> I32 {
        let mut pool: VkCommandPoolCreateInfo = zero<VkCommandPoolCreateInfo>();
        pool.sType = 39;
        pool.queueFamilyIndex = context.family;
        let mut status: I32 = sr2_vkCreateCommandPool(context.loader, context.device, as_raw(borrowed_ptr(&mut pool)), null<U8>(), as_raw(borrowed_ptr(&mut context.command_pool)));
        if status != 0 { return status; }
        let mut allocation: VkCommandBufferAllocateInfo = zero<VkCommandBufferAllocateInfo>();
        allocation.sType = 40;
        allocation.commandPool = context.command_pool;
        allocation.commandBufferCount = 1;
        status = sr2_vkAllocateCommandBuffers(context.loader, context.device, as_raw(borrowed_ptr(&mut allocation)), as_raw(borrowed_ptr(&mut context.command)));
        if status != 0 { return status; }
        let mut begin: VkCommandBufferBeginInfo = zero<VkCommandBufferBeginInfo>();
        begin.sType = 42;
        begin.flags = 1;
        status = sr2_vkBeginCommandBuffer(context.loader, context.command, as_raw(borrowed_ptr(&mut begin)));
        if status != 0 { return status; }
        let mut clear: Array<VkClearValue,2> = zero<Array<VkClearValue,2>>();
        clear[0].words[3] = 1065353216;
        clear[1].words[0] = 1065353216;
        let mut pass: VkRenderPassBeginInfo = zero<VkRenderPassBeginInfo>();
        pass.sType = 43;
        pass.renderPass = context.render_pass;
        pass.framebuffer = context.framebuffer;
        pass.renderArea = VkRect2D(VkOffset2D(0,0),VkExtent2D(width,height));
        pass.clearValueCount = 2;
        pass.pClearValues = data(&mut clear);
        sr2_vkCmdBeginRenderPass(context.loader, context.command, as_raw(borrowed_ptr(&mut pass)), 0);
        sr2_vkCmdBindPipeline(context.loader, context.command, 0, context.pipeline);
        let mut offset: U64 = 0;
        sr2_vkCmdBindVertexBuffers(context.loader, context.command, 0, 1, as_raw(borrowed_ptr(&mut context.geometry)), as_raw(borrowed_ptr(&mut offset)));
        sr2_vkCmdBindIndexBuffer(context.loader, context.command, context.geometry, vertex_bytes, 0);
        let mut transform: Array<F32,16> = zero<Array<F32,16>>();
        for index in 0..USize(16) { transform[index] = cast<F32>(matrix.values[index]); }
        sr2_vkCmdPushConstants(context.loader, context.command, context.layout, 1, 0, 64,
            handle_ptr<U8>(handle(data(&mut transform))));
        sr2_vkCmdDrawIndexed(context.loader, context.command, index_count, 1, 0, 0, 0);
        sr2_vkCmdEndRenderPass(context.loader, context.command);
        let mut copy: VkBufferImageCopy = zero<VkBufferImageCopy>();
        copy.imageSubresource = VkImageSubresourceLayers(1,0,0,1);
        copy.imageExtent = VkExtent3D(width,height,1);
        sr2_vkCmdCopyImageToBuffer(context.loader, context.command, context.color_image, 6, context.readback, 1, as_raw(borrowed_ptr(&mut copy)));
        let mut barrier: VkBufferMemoryBarrier = zero<VkBufferMemoryBarrier>();
        barrier.sType = 44;
        barrier.srcAccessMask = 4096;
        barrier.dstAccessMask = 8192;
        barrier.srcQueueFamilyIndex = 4294967295;
        barrier.dstQueueFamilyIndex = 4294967295;
        barrier.buffer = context.readback;
        barrier.size = cast<U64>(width) * cast<U64>(height) * 4;
        sr2_vkCmdPipelineBarrier(context.loader, context.command, 4096, 16384, 0,
            0, null<U8>(), 1, as_raw(borrowed_ptr(&mut barrier)), 0, null<VkImageMemoryBarrier>());
        status = sr2_vkEndCommandBuffer(context.loader, context.command);
        if status != 0 { return status; }
        let mut fence: VkFenceCreateInfo = zero<VkFenceCreateInfo>();
        fence.sType = 8;
        status = sr2_vkCreateFence(context.loader, context.device, as_raw(borrowed_ptr(&mut fence)), null<U8>(), as_raw(borrowed_ptr(&mut context.fence)));
        if status != 0 { return status; }
        let mut submit: VkSubmitInfo = zero<VkSubmitInfo>();
        submit.sType = 4;
        submit.commandBufferCount = 1;
        submit.pCommandBuffers = as_raw(borrowed_ptr(&mut context.command));
        status = sr2_vkQueueSubmit(context.loader, context.queue, 1, as_raw(borrowed_ptr(&mut submit)), context.fence);
        if status != 0 { return status; }
        return sr2_vkWaitForFences(context.loader, context.device, 1, as_raw(borrowed_ptr(&mut context.fence)), 1, 30000000000);
    }

    export unsafe fn sr2_vk_render_mesh(vertices: Ptr<Sr2Vertex>, vertex_count: USize,
        faces: Ptr<Sr2Face>, face_count: USize, width: U32, height: U32,
        matrix: Sr2Matrix, pixels: Ptr<U8>, capacity: USize) -> I32 {
        if vertex_count == 0 || vertex_count > 65536 || face_count == 0 || face_count > 300000
            || width == 0 || width > 4096 || height == 0 || height > 4096
            || capacity < cast<USize>(width) * cast<USize>(height) * 4
            || vertices == null<Sr2Vertex>() || faces == null<Sr2Face>() || pixels == null<U8>() { return -3; }
        let input_vertices: ForeignBuffer<Sr2Vertex> = foreign(vertices, vertex_count);
        let input_faces: ForeignBuffer<Sr2Face> = foreign(faces, face_count);
        for index in 0..face_count {
            if cast<USize>(input_faces[index].a) >= vertex_count
                || cast<USize>(input_faces[index].b) >= vertex_count
                || cast<USize>(input_faces[index].c) >= vertex_count { return -3; }
        }
        let mut owner: Resource<Sr2VkContext,sr2_vk_release> = resource(zero<Sr2VkContext>());
        let context: &mut Sr2VkContext = resource_get_mut(&mut owner);
        let mut status: I32 = sr2_vk_device(context);
        if status != 0 { return status; }
        status = sr2_vk_image(*context, width, height, false, as_raw(borrowed_ptr(&mut context.color_image)), as_raw(borrowed_ptr(&mut context.color_memory)), as_raw(borrowed_ptr(&mut context.color_view)));
        if status != 0 { return status; }
        status = sr2_vk_image(*context, width, height, true, as_raw(borrowed_ptr(&mut context.depth_image)), as_raw(borrowed_ptr(&mut context.depth_memory)), as_raw(borrowed_ptr(&mut context.depth_view)));
        if status != 0 { return status; }
        let vertex_bytes: U64 = cast<U64>(vertex_count) * cast<U64>(size_of<Sr2Vertex>());
        let geometry_bytes: U64 = vertex_bytes + cast<U64>(face_count) * cast<U64>(size_of<Sr2Face>());
        status = sr2_vk_buffer(*context, geometry_bytes, 192, as_raw(borrowed_ptr(&mut context.geometry)), as_raw(borrowed_ptr(&mut context.geometry_memory)));
        if status != 0 { return status; }
        let pixel_bytes: U64 = cast<U64>(width) * cast<U64>(height) * 4;
        status = sr2_vk_buffer(*context, pixel_bytes, 2, as_raw(borrowed_ptr(&mut context.readback)), as_raw(borrowed_ptr(&mut context.readback_memory)));
        if status != 0 { return status; }
        let mut mapped: Ptr<U8> = null<U8>();
        status = sr2_vkMapMemory(context.loader, context.device, context.geometry_memory, 0, geometry_bytes, 0, as_raw(borrowed_ptr(&mut mapped)));
        if status != 0 { return status; }
        {
            let mut output_vertices: ForeignBuffer<Sr2Vertex> = foreign(handle_ptr<Sr2Vertex>(handle(mapped)), vertex_count);
            for index in 0..vertex_count { output_vertices[index] = input_vertices[index]; }
            let mut output_faces: ForeignBuffer<Sr2Face> = foreign(handle_ptr<Sr2Face>(handle(ptr_offset(mapped, cast<USize>(vertex_bytes)))), face_count);
            for index in 0..face_count { output_faces[index] = input_faces[index]; }
        }
        sr2_vkUnmapMemory(context.loader, context.device, context.geometry_memory);
        status = sr2_vk_render_pass(context, width, height);
        if status != 0 { return status; }
        status = sr2_vk_pipeline(context, width, height);
        if status != 0 { return status; }
        status = sr2_vk_record(context, width, height, vertex_bytes, cast<U32>(face_count * 3), matrix);
        if status != 0 { return status; }
        status = sr2_vkMapMemory(context.loader, context.device, context.readback_memory, 0, pixel_bytes, 0, as_raw(borrowed_ptr(&mut mapped)));
        if status != 0 { return status; }
        {
            let input: ForeignBuffer<U8> = foreign(mapped, cast<USize>(pixel_bytes));
            let mut output: ForeignBuffer<U8> = foreign(pixels, capacity);
            for index in 0..cast<USize>(pixel_bytes) { output[index] = input[index]; }
        }
        sr2_vkUnmapMemory(context.loader, context.device, context.readback_memory);
        return 0;
    }
}
