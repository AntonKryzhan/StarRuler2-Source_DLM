#include <vulkan/vulkan.h>
#include <stdlib.h>
#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

typedef struct Sr2VkLoader {
    void* library;
    PFN_vkCreateInstance CreateInstance;
    PFN_vkDestroyInstance DestroyInstance;
    PFN_vkEnumeratePhysicalDevices EnumeratePhysicalDevices;
    PFN_vkGetPhysicalDeviceQueueFamilyProperties GetPhysicalDeviceQueueFamilyProperties;
    PFN_vkGetPhysicalDeviceMemoryProperties GetPhysicalDeviceMemoryProperties;
    PFN_vkCreateDevice CreateDevice;
    PFN_vkDestroyDevice DestroyDevice;
    PFN_vkGetDeviceQueue GetDeviceQueue;
    PFN_vkDeviceWaitIdle DeviceWaitIdle;
    PFN_vkCreateImage CreateImage;
    PFN_vkDestroyImage DestroyImage;
    PFN_vkGetImageMemoryRequirements GetImageMemoryRequirements;
    PFN_vkAllocateMemory AllocateMemory;
    PFN_vkFreeMemory FreeMemory;
    PFN_vkBindImageMemory BindImageMemory;
    PFN_vkCreateImageView CreateImageView;
    PFN_vkDestroyImageView DestroyImageView;
    PFN_vkCreateBuffer CreateBuffer;
    PFN_vkDestroyBuffer DestroyBuffer;
    PFN_vkGetBufferMemoryRequirements GetBufferMemoryRequirements;
    PFN_vkBindBufferMemory BindBufferMemory;
    PFN_vkMapMemory MapMemory;
    PFN_vkUnmapMemory UnmapMemory;
    PFN_vkCreateRenderPass CreateRenderPass;
    PFN_vkDestroyRenderPass DestroyRenderPass;
    PFN_vkCreateFramebuffer CreateFramebuffer;
    PFN_vkDestroyFramebuffer DestroyFramebuffer;
    PFN_vkCreateShaderModule CreateShaderModule;
    PFN_vkDestroyShaderModule DestroyShaderModule;
    PFN_vkCreatePipelineLayout CreatePipelineLayout;
    PFN_vkDestroyPipelineLayout DestroyPipelineLayout;
    PFN_vkCreateGraphicsPipelines CreateGraphicsPipelines;
    PFN_vkDestroyPipeline DestroyPipeline;
    PFN_vkCreateCommandPool CreateCommandPool;
    PFN_vkDestroyCommandPool DestroyCommandPool;
    PFN_vkAllocateCommandBuffers AllocateCommandBuffers;
    PFN_vkBeginCommandBuffer BeginCommandBuffer;
    PFN_vkEndCommandBuffer EndCommandBuffer;
    PFN_vkCmdBeginRenderPass CmdBeginRenderPass;
    PFN_vkCmdEndRenderPass CmdEndRenderPass;
    PFN_vkCmdBindPipeline CmdBindPipeline;
    PFN_vkCmdBindVertexBuffers CmdBindVertexBuffers;
    PFN_vkCmdBindIndexBuffer CmdBindIndexBuffer;
    PFN_vkCmdPushConstants CmdPushConstants;
    PFN_vkCmdDrawIndexed CmdDrawIndexed;
    PFN_vkCmdCopyImageToBuffer CmdCopyImageToBuffer;
    PFN_vkCmdPipelineBarrier CmdPipelineBarrier;
    PFN_vkQueueSubmit QueueSubmit;
    PFN_vkCreateFence CreateFence;
    PFN_vkWaitForFences WaitForFences;
    PFN_vkDestroyFence DestroyFence;
    PFN_vkResetCommandPool ResetCommandPool;
    PFN_vkResetFences ResetFences;
    PFN_vkCreateSampler CreateSampler;
    PFN_vkDestroySampler DestroySampler;
    PFN_vkCreateDescriptorSetLayout CreateDescriptorSetLayout;
    PFN_vkDestroyDescriptorSetLayout DestroyDescriptorSetLayout;
    PFN_vkCreateDescriptorPool CreateDescriptorPool;
    PFN_vkDestroyDescriptorPool DestroyDescriptorPool;
    PFN_vkAllocateDescriptorSets AllocateDescriptorSets;
    PFN_vkFreeDescriptorSets FreeDescriptorSets;
    PFN_vkUpdateDescriptorSets UpdateDescriptorSets;
    PFN_vkCmdBindDescriptorSets CmdBindDescriptorSets;
    PFN_vkCmdCopyBufferToImage CmdCopyBufferToImage;
    PFN_vkCmdSetScissor CmdSetScissor;
    PFN_vkCmdSetViewport CmdSetViewport;
    PFN_vkGetPhysicalDeviceFeatures GetPhysicalDeviceFeatures;
} Sr2VkLoader;

void sr2_vk_loader_close(Sr2VkLoader* loader) {
    if(!loader) return;
#ifdef _WIN32
    if(loader->library) FreeLibrary((HMODULE)loader->library);
#else
    if(loader->library) dlclose(loader->library);
#endif
    free(loader);
}

Sr2VkLoader* sr2_vk_loader_open(void) {
    Sr2VkLoader* loader = (Sr2VkLoader*)calloc(1, sizeof(Sr2VkLoader));
    if(!loader) return NULL;
#ifdef _WIN32
    loader->library = (void*)LoadLibraryExW(L"vulkan-1.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
    #define LOAD(name) loader->name = (PFN_vk##name)GetProcAddress((HMODULE)loader->library, "vk" #name)
#else
    loader->library = dlopen("libvulkan.so.1", RTLD_NOW | RTLD_LOCAL);
    #define LOAD(name) loader->name = (PFN_vk##name)dlsym(loader->library, "vk" #name)
#endif
    if(!loader->library) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateInstance);
    if(!loader->CreateInstance) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyInstance);
    if(!loader->DestroyInstance) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(EnumeratePhysicalDevices);
    if(!loader->EnumeratePhysicalDevices) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(GetPhysicalDeviceQueueFamilyProperties);
    if(!loader->GetPhysicalDeviceQueueFamilyProperties) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(GetPhysicalDeviceMemoryProperties);
    if(!loader->GetPhysicalDeviceMemoryProperties) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateDevice);
    if(!loader->CreateDevice) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyDevice);
    if(!loader->DestroyDevice) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(GetDeviceQueue);
    if(!loader->GetDeviceQueue) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DeviceWaitIdle);
    if(!loader->DeviceWaitIdle) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateImage);
    if(!loader->CreateImage) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyImage);
    if(!loader->DestroyImage) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(GetImageMemoryRequirements);
    if(!loader->GetImageMemoryRequirements) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(AllocateMemory);
    if(!loader->AllocateMemory) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(FreeMemory);
    if(!loader->FreeMemory) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(BindImageMemory);
    if(!loader->BindImageMemory) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateImageView);
    if(!loader->CreateImageView) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyImageView);
    if(!loader->DestroyImageView) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateBuffer);
    if(!loader->CreateBuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyBuffer);
    if(!loader->DestroyBuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(GetBufferMemoryRequirements);
    if(!loader->GetBufferMemoryRequirements) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(BindBufferMemory);
    if(!loader->BindBufferMemory) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(MapMemory);
    if(!loader->MapMemory) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(UnmapMemory);
    if(!loader->UnmapMemory) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateRenderPass);
    if(!loader->CreateRenderPass) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyRenderPass);
    if(!loader->DestroyRenderPass) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateFramebuffer);
    if(!loader->CreateFramebuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyFramebuffer);
    if(!loader->DestroyFramebuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateShaderModule);
    if(!loader->CreateShaderModule) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyShaderModule);
    if(!loader->DestroyShaderModule) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreatePipelineLayout);
    if(!loader->CreatePipelineLayout) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyPipelineLayout);
    if(!loader->DestroyPipelineLayout) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateGraphicsPipelines);
    if(!loader->CreateGraphicsPipelines) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyPipeline);
    if(!loader->DestroyPipeline) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateCommandPool);
    if(!loader->CreateCommandPool) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyCommandPool);
    if(!loader->DestroyCommandPool) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(AllocateCommandBuffers);
    if(!loader->AllocateCommandBuffers) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(BeginCommandBuffer);
    if(!loader->BeginCommandBuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(EndCommandBuffer);
    if(!loader->EndCommandBuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdBeginRenderPass);
    if(!loader->CmdBeginRenderPass) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdEndRenderPass);
    if(!loader->CmdEndRenderPass) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdBindPipeline);
    if(!loader->CmdBindPipeline) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdBindVertexBuffers);
    if(!loader->CmdBindVertexBuffers) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdBindIndexBuffer);
    if(!loader->CmdBindIndexBuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdPushConstants);
    if(!loader->CmdPushConstants) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdDrawIndexed);
    if(!loader->CmdDrawIndexed) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdCopyImageToBuffer);
    if(!loader->CmdCopyImageToBuffer) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdPipelineBarrier);
    if(!loader->CmdPipelineBarrier) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(QueueSubmit);
    if(!loader->QueueSubmit) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateFence);
    if(!loader->CreateFence) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(WaitForFences);
    if(!loader->WaitForFences) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyFence);
    if(!loader->DestroyFence) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(ResetCommandPool);
    if(!loader->ResetCommandPool) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(ResetFences);
    if(!loader->ResetFences) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateSampler);
    if(!loader->CreateSampler) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroySampler);
    if(!loader->DestroySampler) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateDescriptorSetLayout);
    if(!loader->CreateDescriptorSetLayout) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyDescriptorSetLayout);
    if(!loader->DestroyDescriptorSetLayout) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CreateDescriptorPool);
    if(!loader->CreateDescriptorPool) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(DestroyDescriptorPool);
    if(!loader->DestroyDescriptorPool) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(AllocateDescriptorSets);
    if(!loader->AllocateDescriptorSets) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(FreeDescriptorSets);
    if(!loader->FreeDescriptorSets) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(UpdateDescriptorSets);
    if(!loader->UpdateDescriptorSets) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdBindDescriptorSets);
    if(!loader->CmdBindDescriptorSets) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdCopyBufferToImage);
    if(!loader->CmdCopyBufferToImage) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdSetScissor);
    if(!loader->CmdSetScissor) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(CmdSetViewport);
    if(!loader->CmdSetViewport) { sr2_vk_loader_close(loader); return NULL; }
    LOAD(GetPhysicalDeviceFeatures);
    if(!loader->GetPhysicalDeviceFeatures) { sr2_vk_loader_close(loader); return NULL; }
    #undef LOAD
    return loader;
}

VkResult sr2_vkCreateInstance(Sr2VkLoader* loader, const VkInstanceCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkInstance* pInstance) {
    return loader->CreateInstance(pCreateInfo, pAllocator, pInstance);
}

void sr2_vkDestroyInstance(Sr2VkLoader* loader, VkInstance instance, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyInstance(instance, pAllocator);
}

VkResult sr2_vkEnumeratePhysicalDevices(Sr2VkLoader* loader, VkInstance instance, uint32_t* pPhysicalDeviceCount, VkPhysicalDevice* pPhysicalDevices) {
    return loader->EnumeratePhysicalDevices(instance, pPhysicalDeviceCount, pPhysicalDevices);
}

void sr2_vkGetPhysicalDeviceQueueFamilyProperties(Sr2VkLoader* loader, VkPhysicalDevice physicalDevice, uint32_t* pQueueFamilyPropertyCount, VkQueueFamilyProperties* pQueueFamilyProperties) {
    loader->GetPhysicalDeviceQueueFamilyProperties(physicalDevice, pQueueFamilyPropertyCount, pQueueFamilyProperties);
}

void sr2_vkGetPhysicalDeviceMemoryProperties(Sr2VkLoader* loader, VkPhysicalDevice physicalDevice, VkPhysicalDeviceMemoryProperties* pMemoryProperties) {
    loader->GetPhysicalDeviceMemoryProperties(physicalDevice, pMemoryProperties);
}

VkResult sr2_vkCreateDevice(Sr2VkLoader* loader, VkPhysicalDevice physicalDevice, const VkDeviceCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkDevice* pDevice) {
    return loader->CreateDevice(physicalDevice, pCreateInfo, pAllocator, pDevice);
}

void sr2_vkDestroyDevice(Sr2VkLoader* loader, VkDevice device, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyDevice(device, pAllocator);
}

void sr2_vkGetDeviceQueue(Sr2VkLoader* loader, VkDevice device, uint32_t queueFamilyIndex, uint32_t queueIndex, VkQueue* pQueue) {
    loader->GetDeviceQueue(device, queueFamilyIndex, queueIndex, pQueue);
}

VkResult sr2_vkDeviceWaitIdle(Sr2VkLoader* loader, VkDevice device) {
    return loader->DeviceWaitIdle(device);
}

VkResult sr2_vkCreateImage(Sr2VkLoader* loader, VkDevice device, const VkImageCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkImage* pImage) {
    return loader->CreateImage(device, pCreateInfo, pAllocator, pImage);
}

void sr2_vkDestroyImage(Sr2VkLoader* loader, VkDevice device, VkImage image, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyImage(device, image, pAllocator);
}

void sr2_vkGetImageMemoryRequirements(Sr2VkLoader* loader, VkDevice device, VkImage image, VkMemoryRequirements* pMemoryRequirements) {
    loader->GetImageMemoryRequirements(device, image, pMemoryRequirements);
}

VkResult sr2_vkAllocateMemory(Sr2VkLoader* loader, VkDevice device, const VkMemoryAllocateInfo* pAllocateInfo, const VkAllocationCallbacks* pAllocator, VkDeviceMemory* pMemory) {
    return loader->AllocateMemory(device, pAllocateInfo, pAllocator, pMemory);
}

void sr2_vkFreeMemory(Sr2VkLoader* loader, VkDevice device, VkDeviceMemory memory, const VkAllocationCallbacks* pAllocator) {
    loader->FreeMemory(device, memory, pAllocator);
}

VkResult sr2_vkBindImageMemory(Sr2VkLoader* loader, VkDevice device, VkImage image, VkDeviceMemory memory, VkDeviceSize memoryOffset) {
    return loader->BindImageMemory(device, image, memory, memoryOffset);
}

VkResult sr2_vkCreateImageView(Sr2VkLoader* loader, VkDevice device, const VkImageViewCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkImageView* pView) {
    return loader->CreateImageView(device, pCreateInfo, pAllocator, pView);
}

void sr2_vkDestroyImageView(Sr2VkLoader* loader, VkDevice device, VkImageView imageView, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyImageView(device, imageView, pAllocator);
}

VkResult sr2_vkCreateBuffer(Sr2VkLoader* loader, VkDevice device, const VkBufferCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkBuffer* pBuffer) {
    return loader->CreateBuffer(device, pCreateInfo, pAllocator, pBuffer);
}

void sr2_vkDestroyBuffer(Sr2VkLoader* loader, VkDevice device, VkBuffer buffer, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyBuffer(device, buffer, pAllocator);
}

void sr2_vkGetBufferMemoryRequirements(Sr2VkLoader* loader, VkDevice device, VkBuffer buffer, VkMemoryRequirements* pMemoryRequirements) {
    loader->GetBufferMemoryRequirements(device, buffer, pMemoryRequirements);
}

VkResult sr2_vkBindBufferMemory(Sr2VkLoader* loader, VkDevice device, VkBuffer buffer, VkDeviceMemory memory, VkDeviceSize memoryOffset) {
    return loader->BindBufferMemory(device, buffer, memory, memoryOffset);
}

VkResult sr2_vkMapMemory(Sr2VkLoader* loader, VkDevice device, VkDeviceMemory memory, VkDeviceSize offset, VkDeviceSize size, VkMemoryMapFlags flags, void** ppData) {
    return loader->MapMemory(device, memory, offset, size, flags, ppData);
}

void sr2_vkUnmapMemory(Sr2VkLoader* loader, VkDevice device, VkDeviceMemory memory) {
    loader->UnmapMemory(device, memory);
}

VkResult sr2_vkCreateRenderPass(Sr2VkLoader* loader, VkDevice device, const VkRenderPassCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkRenderPass* pRenderPass) {
    return loader->CreateRenderPass(device, pCreateInfo, pAllocator, pRenderPass);
}

void sr2_vkDestroyRenderPass(Sr2VkLoader* loader, VkDevice device, VkRenderPass renderPass, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyRenderPass(device, renderPass, pAllocator);
}

VkResult sr2_vkCreateFramebuffer(Sr2VkLoader* loader, VkDevice device, const VkFramebufferCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkFramebuffer* pFramebuffer) {
    return loader->CreateFramebuffer(device, pCreateInfo, pAllocator, pFramebuffer);
}

void sr2_vkDestroyFramebuffer(Sr2VkLoader* loader, VkDevice device, VkFramebuffer framebuffer, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyFramebuffer(device, framebuffer, pAllocator);
}

VkResult sr2_vkCreateShaderModule(Sr2VkLoader* loader, VkDevice device, const VkShaderModuleCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkShaderModule* pShaderModule) {
    return loader->CreateShaderModule(device, pCreateInfo, pAllocator, pShaderModule);
}

void sr2_vkDestroyShaderModule(Sr2VkLoader* loader, VkDevice device, VkShaderModule shaderModule, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyShaderModule(device, shaderModule, pAllocator);
}

VkResult sr2_vkCreatePipelineLayout(Sr2VkLoader* loader, VkDevice device, const VkPipelineLayoutCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkPipelineLayout* pPipelineLayout) {
    return loader->CreatePipelineLayout(device, pCreateInfo, pAllocator, pPipelineLayout);
}

void sr2_vkDestroyPipelineLayout(Sr2VkLoader* loader, VkDevice device, VkPipelineLayout pipelineLayout, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyPipelineLayout(device, pipelineLayout, pAllocator);
}

VkResult sr2_vkCreateGraphicsPipelines(Sr2VkLoader* loader, VkDevice device, VkPipelineCache pipelineCache, uint32_t createInfoCount, const VkGraphicsPipelineCreateInfo* pCreateInfos, const VkAllocationCallbacks* pAllocator, VkPipeline* pPipelines) {
    return loader->CreateGraphicsPipelines(device, pipelineCache, createInfoCount, pCreateInfos, pAllocator, pPipelines);
}

void sr2_vkDestroyPipeline(Sr2VkLoader* loader, VkDevice device, VkPipeline pipeline, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyPipeline(device, pipeline, pAllocator);
}

VkResult sr2_vkCreateCommandPool(Sr2VkLoader* loader, VkDevice device, const VkCommandPoolCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkCommandPool* pCommandPool) {
    return loader->CreateCommandPool(device, pCreateInfo, pAllocator, pCommandPool);
}

void sr2_vkDestroyCommandPool(Sr2VkLoader* loader, VkDevice device, VkCommandPool commandPool, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyCommandPool(device, commandPool, pAllocator);
}

VkResult sr2_vkAllocateCommandBuffers(Sr2VkLoader* loader, VkDevice device, const VkCommandBufferAllocateInfo* pAllocateInfo, VkCommandBuffer* pCommandBuffers) {
    return loader->AllocateCommandBuffers(device, pAllocateInfo, pCommandBuffers);
}

VkResult sr2_vkBeginCommandBuffer(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, const VkCommandBufferBeginInfo* pBeginInfo) {
    return loader->BeginCommandBuffer(commandBuffer, pBeginInfo);
}

VkResult sr2_vkEndCommandBuffer(Sr2VkLoader* loader, VkCommandBuffer commandBuffer) {
    return loader->EndCommandBuffer(commandBuffer);
}

void sr2_vkCmdBeginRenderPass(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, const VkRenderPassBeginInfo* pRenderPassBegin, VkSubpassContents contents) {
    loader->CmdBeginRenderPass(commandBuffer, pRenderPassBegin, contents);
}

void sr2_vkCmdEndRenderPass(Sr2VkLoader* loader, VkCommandBuffer commandBuffer) {
    loader->CmdEndRenderPass(commandBuffer);
}

void sr2_vkCmdBindPipeline(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, VkPipelineBindPoint pipelineBindPoint, VkPipeline pipeline) {
    loader->CmdBindPipeline(commandBuffer, pipelineBindPoint, pipeline);
}

void sr2_vkCmdBindVertexBuffers(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, uint32_t firstBinding, uint32_t bindingCount, const VkBuffer* pBuffers, const VkDeviceSize* pOffsets) {
    loader->CmdBindVertexBuffers(commandBuffer, firstBinding, bindingCount, pBuffers, pOffsets);
}

void sr2_vkCmdBindIndexBuffer(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, VkBuffer buffer, VkDeviceSize offset, VkIndexType indexType) {
    loader->CmdBindIndexBuffer(commandBuffer, buffer, offset, indexType);
}

void sr2_vkCmdPushConstants(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, VkPipelineLayout layout, VkShaderStageFlags stageFlags, uint32_t offset, uint32_t size, const void* pValues) {
    loader->CmdPushConstants(commandBuffer, layout, stageFlags, offset, size, pValues);
}

void sr2_vkCmdDrawIndexed(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, uint32_t indexCount, uint32_t instanceCount, uint32_t firstIndex, int32_t vertexOffset, uint32_t firstInstance) {
    loader->CmdDrawIndexed(commandBuffer, indexCount, instanceCount, firstIndex, vertexOffset, firstInstance);
}

void sr2_vkCmdCopyImageToBuffer(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, VkImage srcImage, VkImageLayout srcImageLayout, VkBuffer dstBuffer, uint32_t regionCount, const VkBufferImageCopy* pRegions) {
    loader->CmdCopyImageToBuffer(commandBuffer, srcImage, srcImageLayout, dstBuffer, regionCount, pRegions);
}

void sr2_vkCmdPipelineBarrier(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, VkPipelineStageFlags srcStageMask, VkPipelineStageFlags dstStageMask, VkDependencyFlags dependencyFlags, uint32_t memoryBarrierCount, const VkMemoryBarrier* pMemoryBarriers, uint32_t bufferMemoryBarrierCount, const VkBufferMemoryBarrier* pBufferMemoryBarriers, uint32_t imageMemoryBarrierCount, const VkImageMemoryBarrier* pImageMemoryBarriers) {
    loader->CmdPipelineBarrier(commandBuffer, srcStageMask, dstStageMask, dependencyFlags, memoryBarrierCount, pMemoryBarriers, bufferMemoryBarrierCount, pBufferMemoryBarriers, imageMemoryBarrierCount, pImageMemoryBarriers);
}

VkResult sr2_vkQueueSubmit(Sr2VkLoader* loader, VkQueue queue, uint32_t submitCount, const VkSubmitInfo* pSubmits, VkFence fence) {
    return loader->QueueSubmit(queue, submitCount, pSubmits, fence);
}

VkResult sr2_vkCreateFence(Sr2VkLoader* loader, VkDevice device, const VkFenceCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkFence* pFence) {
    return loader->CreateFence(device, pCreateInfo, pAllocator, pFence);
}

VkResult sr2_vkWaitForFences(Sr2VkLoader* loader, VkDevice device, uint32_t fenceCount, const VkFence* pFences, VkBool32 waitAll, uint64_t timeout) {
    return loader->WaitForFences(device, fenceCount, pFences, waitAll, timeout);
}

void sr2_vkDestroyFence(Sr2VkLoader* loader, VkDevice device, VkFence fence, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyFence(device, fence, pAllocator);
}

VkResult sr2_vkResetCommandPool(Sr2VkLoader* loader, VkDevice device, VkCommandPool commandPool, VkCommandPoolResetFlags flags) {
    return loader->ResetCommandPool(device, commandPool, flags);
}

VkResult sr2_vkResetFences(Sr2VkLoader* loader, VkDevice device, uint32_t fenceCount, const VkFence* pFences) {
    return loader->ResetFences(device, fenceCount, pFences);
}

VkResult sr2_vkCreateSampler(Sr2VkLoader* loader, VkDevice device, const VkSamplerCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkSampler* pSampler) {
    return loader->CreateSampler(device, pCreateInfo, pAllocator, pSampler);
}

void sr2_vkDestroySampler(Sr2VkLoader* loader, VkDevice device, VkSampler sampler, const VkAllocationCallbacks* pAllocator) {
    loader->DestroySampler(device, sampler, pAllocator);
}

VkResult sr2_vkCreateDescriptorSetLayout(Sr2VkLoader* loader, VkDevice device, const VkDescriptorSetLayoutCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkDescriptorSetLayout* pSetLayout) {
    return loader->CreateDescriptorSetLayout(device, pCreateInfo, pAllocator, pSetLayout);
}

void sr2_vkDestroyDescriptorSetLayout(Sr2VkLoader* loader, VkDevice device, VkDescriptorSetLayout descriptorSetLayout, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyDescriptorSetLayout(device, descriptorSetLayout, pAllocator);
}

VkResult sr2_vkCreateDescriptorPool(Sr2VkLoader* loader, VkDevice device, const VkDescriptorPoolCreateInfo* pCreateInfo, const VkAllocationCallbacks* pAllocator, VkDescriptorPool* pDescriptorPool) {
    return loader->CreateDescriptorPool(device, pCreateInfo, pAllocator, pDescriptorPool);
}

void sr2_vkDestroyDescriptorPool(Sr2VkLoader* loader, VkDevice device, VkDescriptorPool descriptorPool, const VkAllocationCallbacks* pAllocator) {
    loader->DestroyDescriptorPool(device, descriptorPool, pAllocator);
}

VkResult sr2_vkAllocateDescriptorSets(Sr2VkLoader* loader, VkDevice device, const VkDescriptorSetAllocateInfo* pAllocateInfo, VkDescriptorSet* pDescriptorSets) {
    return loader->AllocateDescriptorSets(device, pAllocateInfo, pDescriptorSets);
}

VkResult sr2_vkFreeDescriptorSets(Sr2VkLoader* loader, VkDevice device, VkDescriptorPool descriptorPool, uint32_t descriptorSetCount, const VkDescriptorSet* pDescriptorSets) {
    return loader->FreeDescriptorSets(device, descriptorPool, descriptorSetCount, pDescriptorSets);
}

void sr2_vkUpdateDescriptorSets(Sr2VkLoader* loader, VkDevice device, uint32_t descriptorWriteCount, const VkWriteDescriptorSet* pDescriptorWrites, uint32_t descriptorCopyCount, const VkCopyDescriptorSet* pDescriptorCopies) {
    loader->UpdateDescriptorSets(device, descriptorWriteCount, pDescriptorWrites, descriptorCopyCount, pDescriptorCopies);
}

void sr2_vkCmdBindDescriptorSets(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, VkPipelineBindPoint pipelineBindPoint, VkPipelineLayout layout, uint32_t firstSet, uint32_t descriptorSetCount, const VkDescriptorSet* pDescriptorSets, uint32_t dynamicOffsetCount, const uint32_t* pDynamicOffsets) {
    loader->CmdBindDescriptorSets(commandBuffer, pipelineBindPoint, layout, firstSet, descriptorSetCount, pDescriptorSets, dynamicOffsetCount, pDynamicOffsets);
}

void sr2_vkCmdCopyBufferToImage(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, VkBuffer srcBuffer, VkImage dstImage, VkImageLayout dstImageLayout, uint32_t regionCount, const VkBufferImageCopy* pRegions) {
    loader->CmdCopyBufferToImage(commandBuffer, srcBuffer, dstImage, dstImageLayout, regionCount, pRegions);
}

void sr2_vkCmdSetScissor(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, uint32_t firstScissor, uint32_t scissorCount, const VkRect2D* pScissors) {
    loader->CmdSetScissor(commandBuffer, firstScissor, scissorCount, pScissors);
}

void sr2_vkCmdSetViewport(Sr2VkLoader* loader, VkCommandBuffer commandBuffer, uint32_t firstViewport, uint32_t viewportCount, const VkViewport* pViewports) {
    loader->CmdSetViewport(commandBuffer, firstViewport, viewportCount, pViewports);
}

void sr2_vkGetPhysicalDeviceFeatures(Sr2VkLoader* loader, VkPhysicalDevice physicalDevice, VkPhysicalDeviceFeatures* pFeatures) {
    loader->GetPhysicalDeviceFeatures(physicalDevice, pFeatures);
}
