module vulkan_abi

native {
    trust "sr2.vulkan.loader";

    record VkExtent2D repr(C) {
        width: U32;
        height: U32;
    }

    record VkExtent3D repr(C) {
        width: U32;
        height: U32;
        depth: U32;
    }

    record VkOffset2D repr(C) {
        x: I32;
        y: I32;
    }

    record VkOffset3D repr(C) {
        x: I32;
        y: I32;
        z: I32;
    }

    record VkRect2D repr(C) {
        offset: VkOffset2D;
        extent: VkExtent2D;
    }

    record VkInstanceCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        pApplicationInfo: Ptr<U8>;
        enabledLayerCount: U32;
        ppEnabledLayerNames: Ptr<Ptr<U8>>;
        enabledExtensionCount: U32;
        ppEnabledExtensionNames: Ptr<Ptr<U8>>;
    }

    record VkQueueFamilyProperties repr(C) {
        queueFlags: U32;
        queueCount: U32;
        timestampValidBits: U32;
        minImageTransferGranularity: VkExtent3D;
    }

    record VkMemoryType repr(C) {
        propertyFlags: U32;
        heapIndex: U32;
    }

    record VkMemoryHeap repr(C) {
        size: U64;
        flags: U32;
    }

    record VkPhysicalDeviceMemoryProperties repr(C) {
        memoryTypeCount: U32;
        memoryTypes: Array<VkMemoryType,32>;
        memoryHeapCount: U32;
        memoryHeaps: Array<VkMemoryHeap,16>;
    }

    record VkDeviceQueueCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        queueFamilyIndex: U32;
        queueCount: U32;
        pQueuePriorities: Ptr<F32>;
    }

    record VkDeviceCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        queueCreateInfoCount: U32;
        pQueueCreateInfos: Ptr<VkDeviceQueueCreateInfo>;
        enabledLayerCount: U32;
        ppEnabledLayerNames: Ptr<Ptr<U8>>;
        enabledExtensionCount: U32;
        ppEnabledExtensionNames: Ptr<Ptr<U8>>;
        pEnabledFeatures: Ptr<U8>;
    }

    record VkMemoryRequirements repr(C) {
        size: U64;
        alignment: U64;
        memoryTypeBits: U32;
    }

    record VkMemoryAllocateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        allocationSize: U64;
        memoryTypeIndex: U32;
    }

    record VkBufferCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        size: U64;
        usage: U32;
        sharingMode: U32;
        queueFamilyIndexCount: U32;
        pQueueFamilyIndices: Ptr<U32>;
    }

    record VkImageCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        imageType: U32;
        format: U32;
        extent: VkExtent3D;
        mipLevels: U32;
        arrayLayers: U32;
        samples: U32;
        tiling: U32;
        usage: U32;
        sharingMode: U32;
        queueFamilyIndexCount: U32;
        pQueueFamilyIndices: Ptr<U32>;
        initialLayout: U32;
    }

    record VkComponentMapping repr(C) {
        r: U32;
        g: U32;
        b: U32;
        a: U32;
    }

    record VkImageSubresourceRange repr(C) {
        aspectMask: U32;
        baseMipLevel: U32;
        levelCount: U32;
        baseArrayLayer: U32;
        layerCount: U32;
    }

    record VkImageSubresourceLayers repr(C) {
        aspectMask: U32;
        mipLevel: U32;
        baseArrayLayer: U32;
        layerCount: U32;
    }

    record VkImageViewCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        image: U64;
        viewType: U32;
        format: U32;
        components: VkComponentMapping;
        subresourceRange: VkImageSubresourceRange;
    }

    record VkAttachmentDescription repr(C) {
        flags: U32;
        format: U32;
        samples: U32;
        loadOp: U32;
        storeOp: U32;
        stencilLoadOp: U32;
        stencilStoreOp: U32;
        initialLayout: U32;
        finalLayout: U32;
    }

    record VkAttachmentReference repr(C) {
        attachment: U32;
        layout: U32;
    }

    record VkSubpassDescription repr(C) {
        flags: U32;
        pipelineBindPoint: U32;
        inputAttachmentCount: U32;
        pInputAttachments: Ptr<VkAttachmentReference>;
        colorAttachmentCount: U32;
        pColorAttachments: Ptr<VkAttachmentReference>;
        pResolveAttachments: Ptr<VkAttachmentReference>;
        pDepthStencilAttachment: Ptr<VkAttachmentReference>;
        preserveAttachmentCount: U32;
        pPreserveAttachments: Ptr<U32>;
    }

    record VkSubpassDependency repr(C) {
        srcSubpass: U32;
        dstSubpass: U32;
        srcStageMask: U32;
        dstStageMask: U32;
        srcAccessMask: U32;
        dstAccessMask: U32;
        dependencyFlags: U32;
    }

    record VkRenderPassCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        attachmentCount: U32;
        pAttachments: Ptr<VkAttachmentDescription>;
        subpassCount: U32;
        pSubpasses: Ptr<VkSubpassDescription>;
        dependencyCount: U32;
        pDependencies: Ptr<VkSubpassDependency>;
    }

    record VkFramebufferCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        renderPass: U64;
        attachmentCount: U32;
        pAttachments: Ptr<U64>;
        width: U32;
        height: U32;
        layers: U32;
    }

    record VkShaderModuleCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        codeSize: USize;
        pCode: Ptr<U32>;
    }

    record VkPushConstantRange repr(C) {
        stageFlags: U32;
        offset: U32;
        size: U32;
    }

    record VkPipelineLayoutCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        setLayoutCount: U32;
        pSetLayouts: Ptr<U64>;
        pushConstantRangeCount: U32;
        pPushConstantRanges: Ptr<VkPushConstantRange>;
    }

    record VkPipelineShaderStageCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        stage: U32;
        module: U64;
        pName: Ptr<U8>;
        pSpecializationInfo: Ptr<U8>;
    }

    record VkVertexInputBindingDescription repr(C) {
        binding: U32;
        stride: U32;
        inputRate: U32;
    }

    record VkVertexInputAttributeDescription repr(C) {
        location: U32;
        binding: U32;
        format: U32;
        offset: U32;
    }

    record VkPipelineVertexInputStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        vertexBindingDescriptionCount: U32;
        pVertexBindingDescriptions: Ptr<VkVertexInputBindingDescription>;
        vertexAttributeDescriptionCount: U32;
        pVertexAttributeDescriptions: Ptr<VkVertexInputAttributeDescription>;
    }

    record VkPipelineInputAssemblyStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        topology: U32;
        primitiveRestartEnable: U32;
    }

    record VkViewport repr(C) {
        x: F32;
        y: F32;
        width: F32;
        height: F32;
        minDepth: F32;
        maxDepth: F32;
    }

    record VkPipelineViewportStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        viewportCount: U32;
        pViewports: Ptr<VkViewport>;
        scissorCount: U32;
        pScissors: Ptr<VkRect2D>;
    }

    record VkPipelineRasterizationStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        depthClampEnable: U32;
        rasterizerDiscardEnable: U32;
        polygonMode: U32;
        cullMode: U32;
        frontFace: U32;
        depthBiasEnable: U32;
        depthBiasConstantFactor: F32;
        depthBiasClamp: F32;
        depthBiasSlopeFactor: F32;
        lineWidth: F32;
    }

    record VkPipelineMultisampleStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        rasterizationSamples: U32;
        sampleShadingEnable: U32;
        minSampleShading: F32;
        pSampleMask: Ptr<U32>;
        alphaToCoverageEnable: U32;
        alphaToOneEnable: U32;
    }

    record VkStencilOpState repr(C) {
        failOp: U32;
        passOp: U32;
        depthFailOp: U32;
        compareOp: U32;
        compareMask: U32;
        writeMask: U32;
        reference: U32;
    }

    record VkPipelineDepthStencilStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        depthTestEnable: U32;
        depthWriteEnable: U32;
        depthCompareOp: U32;
        depthBoundsTestEnable: U32;
        stencilTestEnable: U32;
        front: VkStencilOpState;
        back: VkStencilOpState;
        minDepthBounds: F32;
        maxDepthBounds: F32;
    }

    record VkPipelineColorBlendAttachmentState repr(C) {
        blendEnable: U32;
        srcColorBlendFactor: U32;
        dstColorBlendFactor: U32;
        colorBlendOp: U32;
        srcAlphaBlendFactor: U32;
        dstAlphaBlendFactor: U32;
        alphaBlendOp: U32;
        colorWriteMask: U32;
    }

    record VkPipelineColorBlendStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        logicOpEnable: U32;
        logicOp: U32;
        attachmentCount: U32;
        pAttachments: Ptr<VkPipelineColorBlendAttachmentState>;
        blendConstants: Array<F32,4>;
    }

    record VkGraphicsPipelineCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        stageCount: U32;
        pStages: Ptr<VkPipelineShaderStageCreateInfo>;
        pVertexInputState: Ptr<VkPipelineVertexInputStateCreateInfo>;
        pInputAssemblyState: Ptr<VkPipelineInputAssemblyStateCreateInfo>;
        pTessellationState: Ptr<U8>;
        pViewportState: Ptr<VkPipelineViewportStateCreateInfo>;
        pRasterizationState: Ptr<VkPipelineRasterizationStateCreateInfo>;
        pMultisampleState: Ptr<VkPipelineMultisampleStateCreateInfo>;
        pDepthStencilState: Ptr<VkPipelineDepthStencilStateCreateInfo>;
        pColorBlendState: Ptr<VkPipelineColorBlendStateCreateInfo>;
        pDynamicState: Ptr<VkPipelineDynamicStateCreateInfo>;
        layout: U64;
        renderPass: U64;
        subpass: U32;
        basePipelineHandle: U64;
        basePipelineIndex: I32;
    }

    record VkCommandPoolCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        queueFamilyIndex: U32;
    }

    record VkCommandBufferAllocateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        commandPool: U64;
        level: U32;
        commandBufferCount: U32;
    }

    record VkCommandBufferBeginInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        pInheritanceInfo: Ptr<U8>;
    }

    record VkClearValue repr(C) {
        words: Array<U32,4>;
    }

    record VkRenderPassBeginInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        renderPass: U64;
        framebuffer: U64;
        renderArea: VkRect2D;
        clearValueCount: U32;
        pClearValues: Ptr<VkClearValue>;
    }

    record VkBufferImageCopy repr(C) {
        bufferOffset: U64;
        bufferRowLength: U32;
        bufferImageHeight: U32;
        imageSubresource: VkImageSubresourceLayers;
        imageOffset: VkOffset3D;
        imageExtent: VkExtent3D;
    }

    record VkBufferMemoryBarrier repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        srcAccessMask: U32;
        dstAccessMask: U32;
        srcQueueFamilyIndex: U32;
        dstQueueFamilyIndex: U32;
        buffer: U64;
        offset: U64;
        size: U64;
    }

    record VkFenceCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
    }

    record VkSubmitInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        waitSemaphoreCount: U32;
        pWaitSemaphores: Ptr<U64>;
        pWaitDstStageMask: Ptr<U32>;
        commandBufferCount: U32;
        pCommandBuffers: Ptr<OpaqueHandle>;
        signalSemaphoreCount: U32;
        pSignalSemaphores: Ptr<U64>;
    }

    record VkSamplerCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        magFilter: U32;
        minFilter: U32;
        mipmapMode: U32;
        addressModeU: U32;
        addressModeV: U32;
        addressModeW: U32;
        mipLodBias: F32;
        anisotropyEnable: U32;
        maxAnisotropy: F32;
        compareEnable: U32;
        compareOp: U32;
        minLod: F32;
        maxLod: F32;
        borderColor: U32;
        unnormalizedCoordinates: U32;
    }

    record VkDescriptorSetLayoutBinding repr(C) {
        binding: U32;
        descriptorType: U32;
        descriptorCount: U32;
        stageFlags: U32;
        pImmutableSamplers: Ptr<U64>;
    }

    record VkDescriptorSetLayoutCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        bindingCount: U32;
        pBindings: Ptr<VkDescriptorSetLayoutBinding>;
    }

    record VkDescriptorPoolSize repr(C) {
        type: U32;
        descriptorCount: U32;
    }

    record VkDescriptorPoolCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        maxSets: U32;
        poolSizeCount: U32;
        pPoolSizes: Ptr<VkDescriptorPoolSize>;
    }

    record VkDescriptorSetAllocateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        descriptorPool: U64;
        descriptorSetCount: U32;
        pSetLayouts: Ptr<U64>;
    }

    record VkDescriptorImageInfo repr(C) {
        sampler: U64;
        imageView: U64;
        imageLayout: U32;
    }

    record VkWriteDescriptorSet repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        dstSet: U64;
        dstBinding: U32;
        dstArrayElement: U32;
        descriptorCount: U32;
        descriptorType: U32;
        pImageInfo: Ptr<VkDescriptorImageInfo>;
        pBufferInfo: Ptr<U8>;
        pTexelBufferView: Ptr<U64>;
    }

    record VkImageMemoryBarrier repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        srcAccessMask: U32;
        dstAccessMask: U32;
        oldLayout: U32;
        newLayout: U32;
        srcQueueFamilyIndex: U32;
        dstQueueFamilyIndex: U32;
        image: U64;
        subresourceRange: VkImageSubresourceRange;
    }

    record VkPipelineDynamicStateCreateInfo repr(C) {
        sType: U32;
        pNext: Ptr<U8>;
        flags: U32;
        dynamicStateCount: U32;
        pDynamicStates: Ptr<U32>;
    }

    record VkPhysicalDeviceFeatures repr(C) {
        robustBufferAccess: U32;
        fullDrawIndexUint32: U32;
        imageCubeArray: U32;
        independentBlend: U32;
        geometryShader: U32;
        tessellationShader: U32;
        sampleRateShading: U32;
        dualSrcBlend: U32;
        logicOp: U32;
        multiDrawIndirect: U32;
        drawIndirectFirstInstance: U32;
        depthClamp: U32;
        depthBiasClamp: U32;
        fillModeNonSolid: U32;
        depthBounds: U32;
        wideLines: U32;
        largePoints: U32;
        alphaToOne: U32;
        multiViewport: U32;
        samplerAnisotropy: U32;
        textureCompressionETC2: U32;
        textureCompressionASTC_LDR: U32;
        textureCompressionBC: U32;
        occlusionQueryPrecise: U32;
        pipelineStatisticsQuery: U32;
        vertexPipelineStoresAndAtomics: U32;
        fragmentStoresAndAtomics: U32;
        shaderTessellationAndGeometryPointSize: U32;
        shaderImageGatherExtended: U32;
        shaderStorageImageExtendedFormats: U32;
        shaderStorageImageMultisample: U32;
        shaderStorageImageReadWithoutFormat: U32;
        shaderStorageImageWriteWithoutFormat: U32;
        shaderUniformBufferArrayDynamicIndexing: U32;
        shaderSampledImageArrayDynamicIndexing: U32;
        shaderStorageBufferArrayDynamicIndexing: U32;
        shaderStorageImageArrayDynamicIndexing: U32;
        shaderClipDistance: U32;
        shaderCullDistance: U32;
        shaderFloat64: U32;
        shaderInt64: U32;
        shaderInt16: U32;
        shaderResourceResidency: U32;
        shaderResourceMinLod: U32;
        sparseBinding: U32;
        sparseResidencyBuffer: U32;
        sparseResidencyImage2D: U32;
        sparseResidencyImage3D: U32;
        sparseResidency2Samples: U32;
        sparseResidency4Samples: U32;
        sparseResidency8Samples: U32;
        sparseResidency16Samples: U32;
        sparseResidencyAliased: U32;
        variableMultisampleRate: U32;
        inheritedQueries: U32;
    }

    extern "C" fn sr2_vk_loader_open() -> OpaqueHandle from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vk_loader_close(loader: OpaqueHandle) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateInstance(loader: OpaqueHandle, pCreateInfo: Ptr<VkInstanceCreateInfo>, pAllocator: Ptr<U8>, pInstance: Ptr<OpaqueHandle>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyInstance(loader: OpaqueHandle, instance: OpaqueHandle, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkEnumeratePhysicalDevices(loader: OpaqueHandle, instance: OpaqueHandle, pPhysicalDeviceCount: Ptr<U32>, pPhysicalDevices: Ptr<OpaqueHandle>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkGetPhysicalDeviceQueueFamilyProperties(loader: OpaqueHandle, physicalDevice: OpaqueHandle, pQueueFamilyPropertyCount: Ptr<U32>, pQueueFamilyProperties: Ptr<VkQueueFamilyProperties>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkGetPhysicalDeviceMemoryProperties(loader: OpaqueHandle, physicalDevice: OpaqueHandle, pMemoryProperties: Ptr<VkPhysicalDeviceMemoryProperties>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateDevice(loader: OpaqueHandle, physicalDevice: OpaqueHandle, pCreateInfo: Ptr<VkDeviceCreateInfo>, pAllocator: Ptr<U8>, pDevice: Ptr<OpaqueHandle>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyDevice(loader: OpaqueHandle, device: OpaqueHandle, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkGetDeviceQueue(loader: OpaqueHandle, device: OpaqueHandle, queueFamilyIndex: U32, queueIndex: U32, pQueue: Ptr<OpaqueHandle>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDeviceWaitIdle(loader: OpaqueHandle, device: OpaqueHandle) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateImage(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkImageCreateInfo>, pAllocator: Ptr<U8>, pImage: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyImage(loader: OpaqueHandle, device: OpaqueHandle, image: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkGetImageMemoryRequirements(loader: OpaqueHandle, device: OpaqueHandle, image: U64, pMemoryRequirements: Ptr<VkMemoryRequirements>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkAllocateMemory(loader: OpaqueHandle, device: OpaqueHandle, pAllocateInfo: Ptr<VkMemoryAllocateInfo>, pAllocator: Ptr<U8>, pMemory: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkFreeMemory(loader: OpaqueHandle, device: OpaqueHandle, memory: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkBindImageMemory(loader: OpaqueHandle, device: OpaqueHandle, image: U64, memory: U64, memoryOffset: U64) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateImageView(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkImageViewCreateInfo>, pAllocator: Ptr<U8>, pView: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyImageView(loader: OpaqueHandle, device: OpaqueHandle, imageView: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateBuffer(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkBufferCreateInfo>, pAllocator: Ptr<U8>, pBuffer: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyBuffer(loader: OpaqueHandle, device: OpaqueHandle, buffer: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkGetBufferMemoryRequirements(loader: OpaqueHandle, device: OpaqueHandle, buffer: U64, pMemoryRequirements: Ptr<VkMemoryRequirements>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkBindBufferMemory(loader: OpaqueHandle, device: OpaqueHandle, buffer: U64, memory: U64, memoryOffset: U64) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkMapMemory(loader: OpaqueHandle, device: OpaqueHandle, memory: U64, offset: U64, size: U64, flags: U32, ppData: Ptr<Ptr<U8>>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkUnmapMemory(loader: OpaqueHandle, device: OpaqueHandle, memory: U64) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateRenderPass(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkRenderPassCreateInfo>, pAllocator: Ptr<U8>, pRenderPass: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyRenderPass(loader: OpaqueHandle, device: OpaqueHandle, renderPass: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateFramebuffer(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkFramebufferCreateInfo>, pAllocator: Ptr<U8>, pFramebuffer: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyFramebuffer(loader: OpaqueHandle, device: OpaqueHandle, framebuffer: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateShaderModule(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkShaderModuleCreateInfo>, pAllocator: Ptr<U8>, pShaderModule: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyShaderModule(loader: OpaqueHandle, device: OpaqueHandle, shaderModule: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreatePipelineLayout(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkPipelineLayoutCreateInfo>, pAllocator: Ptr<U8>, pPipelineLayout: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyPipelineLayout(loader: OpaqueHandle, device: OpaqueHandle, pipelineLayout: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateGraphicsPipelines(loader: OpaqueHandle, device: OpaqueHandle, pipelineCache: U64, createInfoCount: U32, pCreateInfos: Ptr<VkGraphicsPipelineCreateInfo>, pAllocator: Ptr<U8>, pPipelines: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyPipeline(loader: OpaqueHandle, device: OpaqueHandle, pipeline: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateCommandPool(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkCommandPoolCreateInfo>, pAllocator: Ptr<U8>, pCommandPool: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyCommandPool(loader: OpaqueHandle, device: OpaqueHandle, commandPool: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkAllocateCommandBuffers(loader: OpaqueHandle, device: OpaqueHandle, pAllocateInfo: Ptr<VkCommandBufferAllocateInfo>, pCommandBuffers: Ptr<OpaqueHandle>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkBeginCommandBuffer(loader: OpaqueHandle, commandBuffer: OpaqueHandle, pBeginInfo: Ptr<VkCommandBufferBeginInfo>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkEndCommandBuffer(loader: OpaqueHandle, commandBuffer: OpaqueHandle) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdBeginRenderPass(loader: OpaqueHandle, commandBuffer: OpaqueHandle, pRenderPassBegin: Ptr<VkRenderPassBeginInfo>, contents: U32) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdEndRenderPass(loader: OpaqueHandle, commandBuffer: OpaqueHandle) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdBindPipeline(loader: OpaqueHandle, commandBuffer: OpaqueHandle, pipelineBindPoint: U32, pipeline: U64) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdBindVertexBuffers(loader: OpaqueHandle, commandBuffer: OpaqueHandle, firstBinding: U32, bindingCount: U32, pBuffers: Ptr<U64>, pOffsets: Ptr<U64>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdBindIndexBuffer(loader: OpaqueHandle, commandBuffer: OpaqueHandle, buffer: U64, offset: U64, indexType: U32) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdPushConstants(loader: OpaqueHandle, commandBuffer: OpaqueHandle, layout: U64, stageFlags: U32, offset: U32, size: U32, pValues: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdDrawIndexed(loader: OpaqueHandle, commandBuffer: OpaqueHandle, indexCount: U32, instanceCount: U32, firstIndex: U32, vertexOffset: I32, firstInstance: U32) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdCopyImageToBuffer(loader: OpaqueHandle, commandBuffer: OpaqueHandle, srcImage: U64, srcImageLayout: U32, dstBuffer: U64, regionCount: U32, pRegions: Ptr<VkBufferImageCopy>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdPipelineBarrier(loader: OpaqueHandle, commandBuffer: OpaqueHandle, srcStageMask: U32, dstStageMask: U32, dependencyFlags: U32, memoryBarrierCount: U32, pMemoryBarriers: Ptr<U8>, bufferMemoryBarrierCount: U32, pBufferMemoryBarriers: Ptr<VkBufferMemoryBarrier>, imageMemoryBarrierCount: U32, pImageMemoryBarriers: Ptr<VkImageMemoryBarrier>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkQueueSubmit(loader: OpaqueHandle, queue: OpaqueHandle, submitCount: U32, pSubmits: Ptr<VkSubmitInfo>, fence: U64) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateFence(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkFenceCreateInfo>, pAllocator: Ptr<U8>, pFence: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkWaitForFences(loader: OpaqueHandle, device: OpaqueHandle, fenceCount: U32, pFences: Ptr<U64>, waitAll: U32, timeout: U64) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyFence(loader: OpaqueHandle, device: OpaqueHandle, fence: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkResetCommandPool(loader: OpaqueHandle, device: OpaqueHandle, commandPool: U64, flags: U32) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkResetFences(loader: OpaqueHandle, device: OpaqueHandle, fenceCount: U32, pFences: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateSampler(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkSamplerCreateInfo>, pAllocator: Ptr<U8>, pSampler: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroySampler(loader: OpaqueHandle, device: OpaqueHandle, sampler: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateDescriptorSetLayout(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkDescriptorSetLayoutCreateInfo>, pAllocator: Ptr<U8>, pSetLayout: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyDescriptorSetLayout(loader: OpaqueHandle, device: OpaqueHandle, descriptorSetLayout: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCreateDescriptorPool(loader: OpaqueHandle, device: OpaqueHandle, pCreateInfo: Ptr<VkDescriptorPoolCreateInfo>, pAllocator: Ptr<U8>, pDescriptorPool: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkDestroyDescriptorPool(loader: OpaqueHandle, device: OpaqueHandle, descriptorPool: U64, pAllocator: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkAllocateDescriptorSets(loader: OpaqueHandle, device: OpaqueHandle, pAllocateInfo: Ptr<VkDescriptorSetAllocateInfo>, pDescriptorSets: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkFreeDescriptorSets(loader: OpaqueHandle, device: OpaqueHandle, descriptorPool: U64, descriptorSetCount: U32, pDescriptorSets: Ptr<U64>) -> I32 from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkUpdateDescriptorSets(loader: OpaqueHandle, device: OpaqueHandle, descriptorWriteCount: U32, pDescriptorWrites: Ptr<VkWriteDescriptorSet>, descriptorCopyCount: U32, pDescriptorCopies: Ptr<U8>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdBindDescriptorSets(loader: OpaqueHandle, commandBuffer: OpaqueHandle, pipelineBindPoint: U32, layout: U64, firstSet: U32, descriptorSetCount: U32, pDescriptorSets: Ptr<U64>, dynamicOffsetCount: U32, pDynamicOffsets: Ptr<U32>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdCopyBufferToImage(loader: OpaqueHandle, commandBuffer: OpaqueHandle, srcBuffer: U64, dstImage: U64, dstImageLayout: U32, regionCount: U32, pRegions: Ptr<VkBufferImageCopy>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdSetScissor(loader: OpaqueHandle, commandBuffer: OpaqueHandle, firstScissor: U32, scissorCount: U32, pScissors: Ptr<VkRect2D>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkCmdSetViewport(loader: OpaqueHandle, commandBuffer: OpaqueHandle, firstViewport: U32, viewportCount: U32, pViewports: Ptr<VkViewport>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
    extern "C" fn sr2_vkGetPhysicalDeviceFeatures(loader: OpaqueHandle, physicalDevice: OpaqueHandle, pFeatures: Ptr<VkPhysicalDeviceFeatures>) -> Unit from "sr2.vulkan.loader" guarantees(NoUnwind);
}
