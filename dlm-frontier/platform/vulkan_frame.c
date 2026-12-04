#include <vulkan/vulkan.h>
#include <SDL.h>
#include <SDL_vulkan.h>
#include "frontier.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    VkBuffer buffer;
    VkDeviceMemory memory;
} Storage;

typedef struct {
    VkImageView view;
    VkFramebuffer framebuffer;
    VkSemaphore done;
} ScreenImage;

typedef struct {
    float clock[4];
    float camera[4];
    float controls[4];
} FrameConstants;

struct FrontierRenderer {
    SDL_Window *window;
    char shaders[4096];
    VkInstance instance;
    VkSurfaceKHR surface;
    VkPhysicalDevice physical;
    VkDevice device;
    uint32_t particle_count;
    VkQueue queue;
    uint32_t family;
    VkCommandPool commands;
    VkCommandBuffer command;
    VkFence idle;
    VkSemaphore acquired;

    Storage draws;
    Storage particles;
    FrontierDraw *mapped;
    VkDescriptorSetLayout bindings;
    VkDescriptorPool descriptors;
    VkDescriptorSet resources;
    VkPipelineLayout layout;
    VkPipeline compute;

    VkSwapchainKHR swapchain;
    VkExtent2D extent;
    VkRenderPass pass;
    VkImage hdr_image;
    VkDeviceMemory hdr_memory;
    VkImageView hdr_view;
    VkPipeline sky;
    VkPipeline objects;
    VkPipeline tone_map;
    ScreenImage *images;
    uint32_t image_count;
    int refresh;
    int reset_particles;
};

_Static_assert(sizeof(FrameConstants) == 48, "push constant size");
_Static_assert(FRONTIER_DEFAULT_PARTICLES % FRONTIER_PARTICLE_GROUP == 0, "dispatch covers the exact buffer");

static int vk_ok(VkResult result, const char *operation) {
    if (result == VK_SUCCESS) return 1;
    fprintf(stderr, "Vulkan %s failed (%d)\n", operation, (int)result);
    return 0;
}

static int create_instance(FrontierRenderer *r) {
    unsigned count = 0;
    if (!SDL_Vulkan_GetInstanceExtensions(r->window, &count, NULL) || !count) {
        fprintf(stderr, "Vulkan SDL extensions: %s\n", SDL_GetError());
        return 0;
    }
    const char **names = calloc(count, sizeof(*names));
    if (!names) return 0;
    if (!SDL_Vulkan_GetInstanceExtensions(r->window, &count, names)) {
        free(names);
        return 0;
    }
    const VkApplicationInfo application = {
        .sType = VK_STRUCTURE_TYPE_APPLICATION_INFO,
        .pApplicationName = "DLM Frontier", .applicationVersion = VK_MAKE_VERSION(0, 1, 0),
        .pEngineName = "DLM", .engineVersion = VK_MAKE_VERSION(0, 152, 1),
        .apiVersion = VK_API_VERSION_1_0
    };
    const VkInstanceCreateInfo settings = {
        .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &application,
        .enabledExtensionCount = count, .ppEnabledExtensionNames = names
    };
    const VkResult result = vkCreateInstance(&settings, NULL, &r->instance);
    free(names);
    if (!vk_ok(result, "create instance")) return 0;
    if (!SDL_Vulkan_CreateSurface(r->window, r->instance, &r->surface)) {
        fprintf(stderr, "Vulkan surface: %s\n", SDL_GetError());
        return 0;
    }
    return 1;
}

static int has_swapchain(VkPhysicalDevice device) {
    uint32_t count = 0;
    if (vkEnumerateDeviceExtensionProperties(device, NULL, &count, NULL) != VK_SUCCESS || !count)
        return 0;
    VkExtensionProperties *extensions = calloc(count, sizeof(*extensions));
    if (!extensions) return 0;
    int found = 0;
    if (vkEnumerateDeviceExtensionProperties(device, NULL, &count, extensions) == VK_SUCCESS) {
        for (uint32_t i = 0; i < count; ++i) {
            if (strcmp(extensions[i].extensionName, VK_KHR_SWAPCHAIN_EXTENSION_NAME) != 0) continue;
            found = 1;
            break;
        }
    }
    free(extensions);
    return found;
}

static int find_queue(VkPhysicalDevice device, VkSurfaceKHR surface, uint32_t *family) {
    uint32_t count = 0;
    vkGetPhysicalDeviceQueueFamilyProperties(device, &count, NULL);
    if (!count) return 0;
    VkQueueFamilyProperties *families = calloc(count, sizeof(*families));
    if (!families) return 0;
    vkGetPhysicalDeviceQueueFamilyProperties(device, &count, families);
    int found = 0;
    const VkQueueFlags required = VK_QUEUE_GRAPHICS_BIT | VK_QUEUE_COMPUTE_BIT;
    for (uint32_t i = 0; i < count; ++i) {
        if (!families[i].queueCount || (families[i].queueFlags & required) != required) continue;
        VkBool32 present = VK_FALSE;
        if (vkGetPhysicalDeviceSurfaceSupportKHR(device, i, surface, &present) != VK_SUCCESS || !present)
            continue;
        *family = i;
        found = 1;
        break;
    }
    free(families);
    return found;
}

static int create_device(FrontierRenderer *r) {
    uint32_t count = 0;
    if (!vk_ok(vkEnumeratePhysicalDevices(r->instance, &count, NULL), "enumerate devices") || !count)
        return 0;
    VkPhysicalDevice *devices = calloc(count, sizeof(*devices));
    if (!devices) return 0;
    int best_score = 0;
    if (vkEnumeratePhysicalDevices(r->instance, &count, devices) == VK_SUCCESS) {
        for (uint32_t i = 0; i < count; ++i) {
            VkPhysicalDeviceProperties props;
            vkGetPhysicalDeviceProperties(devices[i], &props);
            uint32_t family;
            if (!has_swapchain(devices[i]) || !find_queue(devices[i], r->surface, &family)) continue;
            const int score = props.deviceType == VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU ? 3 :
                props.deviceType == VK_PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU ? 2 : 1;
            if (score <= best_score) continue;
            r->physical = devices[i];
            r->family = family;
            best_score = score;
        }
    }
    free(devices);
    if (!r->physical) {
        fprintf(stderr, "No Vulkan queue supports graphics, compute and presentation to the window\n");
        return 0;
    }
    const float priority = 1.0f;
    const VkDeviceQueueCreateInfo queue = {
        .sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, .queueFamilyIndex = r->family,
        .queueCount = 1, .pQueuePriorities = &priority
    };
    const char *extension = VK_KHR_SWAPCHAIN_EXTENSION_NAME;
    const VkDeviceCreateInfo settings = {
        .sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO,
        .queueCreateInfoCount = 1, .pQueueCreateInfos = &queue,
        .enabledExtensionCount = 1, .ppEnabledExtensionNames = &extension
    };
    if (!vk_ok(vkCreateDevice(r->physical, &settings, NULL, &r->device), "create device")) return 0;
    vkGetDeviceQueue(r->device, r->family, 0, &r->queue);
    VkPhysicalDeviceProperties props;
    vkGetPhysicalDeviceProperties(r->physical, &props);
    printf("Vulkan device: %s | %u GPU particles\n", props.deviceName, r->particle_count);
    return 1;
}

static VkShaderModule shader(FrontierRenderer *r, const char *name) {
    char path[4096];
    const int length = snprintf(path, sizeof(path), "%s/%s.spv", r->shaders, name);
    if (length < 0 || (size_t)length >= sizeof(path)) return VK_NULL_HANDLE;
    SDL_RWops *file = SDL_RWFromFile(path, "rb");
    if (!file) {
        fprintf(stderr, "Shader %s: %s\n", path, SDL_GetError());
        return VK_NULL_HANDLE;
    }
    const Sint64 size = SDL_RWsize(file);
    uint32_t *code = NULL;
    if (size >= 20 && size <= (1 << 20) && size % 4 == 0) code = malloc((size_t)size);
    const int complete = code && SDL_RWread(file, code, 1, (size_t)size) == (size_t)size;
    SDL_RWclose(file);
    if (!complete) {
        fprintf(stderr, "Invalid SPIR-V: %s\n", path);
        free(code);
        return VK_NULL_HANDLE;
    }
    VkShaderModule module = VK_NULL_HANDLE;
    const VkShaderModuleCreateInfo settings = {
        .sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO,
        .codeSize = (size_t)size, .pCode = code
    };
    vk_ok(vkCreateShaderModule(r->device, &settings, NULL, &module), "load SPIR-V");
    free(code);
    return module;
}

static int allocate_memory(FrontierRenderer *r, VkMemoryRequirements needs,
                           VkMemoryPropertyFlags required, VkDeviceMemory *memory) {
    VkPhysicalDeviceMemoryProperties available;
    vkGetPhysicalDeviceMemoryProperties(r->physical, &available);
    for (uint32_t i = 0; i < available.memoryTypeCount; ++i) {
        if (!(needs.memoryTypeBits & (1u << i))) continue;
        if ((available.memoryTypes[i].propertyFlags & required) != required) continue;
        const VkMemoryAllocateInfo allocation = {
            .sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO,
            .allocationSize = needs.size, .memoryTypeIndex = i
        };
        return vk_ok(vkAllocateMemory(r->device, &allocation, NULL, memory), "allocate resource memory");
    }
    fprintf(stderr, "No Vulkan memory type supports flags 0x%x\n", required);
    return 0;
}

static int storage(FrontierRenderer *r, Storage *out, VkDeviceSize size, VkMemoryPropertyFlags required) {
    const VkBufferCreateInfo buffer = {
        .sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO, .size = size,
        .usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT, .sharingMode = VK_SHARING_MODE_EXCLUSIVE
    };
    if (!vk_ok(vkCreateBuffer(r->device, &buffer, NULL, &out->buffer), "create storage buffer")) return 0;
    VkMemoryRequirements needs;
    vkGetBufferMemoryRequirements(r->device, out->buffer, &needs);
    return allocate_memory(r, needs, required, &out->memory)
        && vk_ok(vkBindBufferMemory(r->device, out->buffer, out->memory, 0), "bind storage");
}

static void destroy_storage(VkDevice device, Storage allocation) {
    if (allocation.buffer) vkDestroyBuffer(device, allocation.buffer, NULL);
    if (allocation.memory) vkFreeMemory(device, allocation.memory, NULL);
}

static const VkShaderStageFlags frame_stages =
    VK_SHADER_STAGE_COMPUTE_BIT | VK_SHADER_STAGE_VERTEX_BIT | VK_SHADER_STAGE_FRAGMENT_BIT;

static int create_bindings(FrontierRenderer *r) {
    const VkDeviceSize draw_bytes = (FRONTIER_DRAW_LIMIT + r->particle_count) * sizeof(FrontierDraw);
    const VkDeviceSize particle_bytes = r->particle_count * 8 * sizeof(float);
    const VkMemoryPropertyFlags mapped_flags = VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT | VK_MEMORY_PROPERTY_HOST_COHERENT_BIT;
    if (!storage(r, &r->draws, draw_bytes, mapped_flags)) return 0;
    if (!storage(r, &r->particles, particle_bytes, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT)) return 0;
    void *mapped = NULL;
    if (!vk_ok(vkMapMemory(r->device, r->draws.memory, 0, draw_bytes, 0, &mapped), "map instances")) return 0;
    r->mapped = mapped;
    const VkDescriptorSetLayoutBinding bindings[] = {
        {0, VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 1, VK_SHADER_STAGE_COMPUTE_BIT | VK_SHADER_STAGE_VERTEX_BIT, NULL},
        {1, VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 1, VK_SHADER_STAGE_COMPUTE_BIT, NULL},
        {2, VK_DESCRIPTOR_TYPE_INPUT_ATTACHMENT, 1, VK_SHADER_STAGE_FRAGMENT_BIT, NULL}
    };
    const VkDescriptorSetLayoutCreateInfo bind_info = {
        .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = 3, .pBindings = bindings
    };
    if (!vk_ok(vkCreateDescriptorSetLayout(r->device, &bind_info, NULL, &r->bindings), "create bindings"))
        return 0;
    const VkPushConstantRange controls = {frame_stages, 0, sizeof(FrameConstants)};
    const VkPipelineLayoutCreateInfo layout = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = 1,
        .pSetLayouts = &r->bindings, .pushConstantRangeCount = 1, .pPushConstantRanges = &controls
    };
    if (!vk_ok(vkCreatePipelineLayout(r->device, &layout, NULL, &r->layout), "create pipeline layout")) return 0;
    const VkDescriptorPoolSize slots[] = {
        {VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 2}, {VK_DESCRIPTOR_TYPE_INPUT_ATTACHMENT, 1}
    };
    const VkDescriptorPoolCreateInfo pool = {
        .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO, .maxSets = 1,
        .poolSizeCount = 2, .pPoolSizes = slots
    };
    if (!vk_ok(vkCreateDescriptorPool(r->device, &pool, NULL, &r->descriptors), "create descriptor pool")) return 0;
    const VkDescriptorSetAllocateInfo alloc = {
        .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO,
        .descriptorPool = r->descriptors, .descriptorSetCount = 1, .pSetLayouts = &r->bindings
    };
    if (!vk_ok(vkAllocateDescriptorSets(r->device, &alloc, &r->resources), "allocate descriptors")) return 0;
    const VkDescriptorBufferInfo buffers[] = {
        {r->draws.buffer, 0, draw_bytes}, {r->particles.buffer, 0, particle_bytes}
    };
    VkWriteDescriptorSet writes[2] = {0};
    for (uint32_t i = 0; i < 2; ++i) {
        writes[i] = (VkWriteDescriptorSet){
            .sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = r->resources,
            .dstBinding = i, .descriptorCount = 1, .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER,
            .pBufferInfo = &buffers[i]
        };
    }
    vkUpdateDescriptorSets(r->device, 2, writes, 0, NULL);
    return 1;
}

static int create_compute(FrontierRenderer *r) {
    const VkShaderModule module = shader(r, "particles.comp");
    if (!module) return 0;
    const VkComputePipelineCreateInfo settings = {
        .sType = VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO,
        .stage = {
            .sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO,
            .stage = VK_SHADER_STAGE_COMPUTE_BIT, .module = module, .pName = "main"
        },
        .layout = r->layout
    };
    const VkResult result = vkCreateComputePipelines(r->device, VK_NULL_HANDLE, 1, &settings, NULL, &r->compute);
    vkDestroyShaderModule(r->device, module, NULL);
    return vk_ok(result, "create particle compute pipeline");
}

static int create_commands(FrontierRenderer *r) {
    const VkCommandPoolCreateInfo pool = {
        .sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO, .queueFamilyIndex = r->family,
        .flags = VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT
    };
    if (!vk_ok(vkCreateCommandPool(r->device, &pool, NULL, &r->commands), "create command pool")) return 0;
    const VkCommandBufferAllocateInfo settings = {
        .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO,
        .commandPool = r->commands, .level = VK_COMMAND_BUFFER_LEVEL_PRIMARY, .commandBufferCount = 1
    };
    if (!vk_ok(vkAllocateCommandBuffers(r->device, &settings, &r->command), "allocate command buffer")) return 0;
    const VkFenceCreateInfo fence = {
        .sType = VK_STRUCTURE_TYPE_FENCE_CREATE_INFO, .flags = VK_FENCE_CREATE_SIGNALED_BIT
    };
    const VkSemaphoreCreateInfo semaphore = {.sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO};
    return vk_ok(vkCreateFence(r->device, &fence, NULL, &r->idle), "create frame fence")
        && vk_ok(vkCreateSemaphore(r->device, &semaphore, NULL, &r->acquired), "create acquire semaphore");
}

static void destroy_swapchain(FrontierRenderer *r) {
    if (r->sky) vkDestroyPipeline(r->device, r->sky, NULL);
    if (r->objects) vkDestroyPipeline(r->device, r->objects, NULL);
    if (r->tone_map) vkDestroyPipeline(r->device, r->tone_map, NULL);
    for (uint32_t i = 0; i < r->image_count; ++i) {
        ScreenImage *image = &r->images[i];
        if (image->framebuffer) vkDestroyFramebuffer(r->device, image->framebuffer, NULL);
        if (image->view) vkDestroyImageView(r->device, image->view, NULL);
        if (image->done) vkDestroySemaphore(r->device, image->done, NULL);
    }
    free(r->images);
    if (r->hdr_view) vkDestroyImageView(r->device, r->hdr_view, NULL);
    if (r->hdr_image) vkDestroyImage(r->device, r->hdr_image, NULL);
    if (r->hdr_memory) vkFreeMemory(r->device, r->hdr_memory, NULL);
    if (r->pass) vkDestroyRenderPass(r->device, r->pass, NULL);
    if (r->swapchain) vkDestroySwapchainKHR(r->device, r->swapchain, NULL);
    r->sky = VK_NULL_HANDLE;
    r->objects = VK_NULL_HANDLE;
    r->tone_map = VK_NULL_HANDLE;
    r->hdr_view = VK_NULL_HANDLE;
    r->hdr_image = VK_NULL_HANDLE;
    r->hdr_memory = VK_NULL_HANDLE;
    r->pass = VK_NULL_HANDLE;
    r->swapchain = VK_NULL_HANDLE;
    r->images = NULL;
    r->image_count = 0;
}

static int choose_format(FrontierRenderer *r, VkSurfaceFormatKHR *format) {
    uint32_t count = 0;
    if (!vk_ok(vkGetPhysicalDeviceSurfaceFormatsKHR(r->physical, r->surface, &count, NULL), "count formats") || !count)
        return 0;
    VkSurfaceFormatKHR *available = calloc(count, sizeof(*available));
    if (!available) return 0;
    const VkResult result = vkGetPhysicalDeviceSurfaceFormatsKHR(r->physical, r->surface, &count, available);
    if (result != VK_SUCCESS || !count) {
        free(available);
        return 0;
    }
    *format = available[0];
    if (format->format == VK_FORMAT_UNDEFINED) format->format = VK_FORMAT_B8G8R8A8_SRGB;
    for (uint32_t i = 0; i < count; ++i) {
        if (available[i].colorSpace != VK_COLOR_SPACE_SRGB_NONLINEAR_KHR) continue;
        if (available[i].format != VK_FORMAT_B8G8R8A8_SRGB && available[i].format != VK_FORMAT_R8G8B8A8_SRGB)
            continue;
        *format = available[i];
        break;
    }
    free(available);
    return 1;
}

static uint32_t extent_between(uint32_t value, uint32_t minimum, uint32_t maximum) {
    if (value < minimum) return minimum;
    if (value > maximum) return maximum;
    return value;
}

static const VkFormat hdr_format = VK_FORMAT_R16G16B16A16_SFLOAT;

static int render_pass(FrontierRenderer *r, VkFormat surface_format) {
    const VkAttachmentDescription targets[] = {
        {
            .format = hdr_format, .samples = VK_SAMPLE_COUNT_1_BIT,
            .loadOp = VK_ATTACHMENT_LOAD_OP_CLEAR, .storeOp = VK_ATTACHMENT_STORE_OP_DONT_CARE,
            .stencilLoadOp = VK_ATTACHMENT_LOAD_OP_DONT_CARE, .stencilStoreOp = VK_ATTACHMENT_STORE_OP_DONT_CARE,
            .initialLayout = VK_IMAGE_LAYOUT_UNDEFINED, .finalLayout = VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL
        },
        {
            .format = surface_format, .samples = VK_SAMPLE_COUNT_1_BIT,
            .loadOp = VK_ATTACHMENT_LOAD_OP_DONT_CARE, .storeOp = VK_ATTACHMENT_STORE_OP_STORE,
            .stencilLoadOp = VK_ATTACHMENT_LOAD_OP_DONT_CARE, .stencilStoreOp = VK_ATTACHMENT_STORE_OP_DONT_CARE,
            .initialLayout = VK_IMAGE_LAYOUT_UNDEFINED, .finalLayout = VK_IMAGE_LAYOUT_PRESENT_SRC_KHR
        }
    };
    const VkAttachmentReference scene = {0, VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL};
    const VkAttachmentReference hdr = {0, VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL};
    const VkAttachmentReference surface = {1, VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL};
    const VkSubpassDescription subpasses[] = {
        {
            .pipelineBindPoint = VK_PIPELINE_BIND_POINT_GRAPHICS,
            .colorAttachmentCount = 1, .pColorAttachments = &scene
        },
        {
            .pipelineBindPoint = VK_PIPELINE_BIND_POINT_GRAPHICS,
            .inputAttachmentCount = 1, .pInputAttachments = &hdr,
            .colorAttachmentCount = 1, .pColorAttachments = &surface
        }
    };
    const VkSubpassDependency dependencies[] = {
        {
            .srcSubpass = VK_SUBPASS_EXTERNAL, .dstSubpass = 0,
            .srcStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT,
            .dstStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT,
            .dstAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT
        },
        {
            .srcSubpass = 0, .dstSubpass = 1,
            .srcStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT,
            .dstStageMask = VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT,
            .srcAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT,
            .dstAccessMask = VK_ACCESS_INPUT_ATTACHMENT_READ_BIT,
            .dependencyFlags = VK_DEPENDENCY_BY_REGION_BIT
        },
        {
            .srcSubpass = VK_SUBPASS_EXTERNAL, .dstSubpass = 1,
            .srcStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT,
            .dstStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT,
            .dstAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT
        }
    };
    const VkRenderPassCreateInfo settings = {
        .sType = VK_STRUCTURE_TYPE_RENDER_PASS_CREATE_INFO,
        .attachmentCount = 2, .pAttachments = targets,
        .subpassCount = 2, .pSubpasses = subpasses,
        .dependencyCount = 3, .pDependencies = dependencies
    };
    return vk_ok(vkCreateRenderPass(r->device, &settings, NULL, &r->pass), "create HDR render pass");
}

static int hdr_target(FrontierRenderer *r) {
    VkFormatProperties format;
    vkGetPhysicalDeviceFormatProperties(r->physical, hdr_format, &format);
    const VkFormatFeatureFlags needed = VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BIT | VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BLEND_BIT;
    if ((format.optimalTilingFeatures & needed) != needed) {
        fprintf(stderr, "FP16 color attachments with blending are unavailable\n");
        return 0;
    }
    const VkImageCreateInfo image = {
        .sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO, .imageType = VK_IMAGE_TYPE_2D,
        .format = hdr_format, .extent = {r->extent.width, r->extent.height, 1},
        .mipLevels = 1, .arrayLayers = 1, .samples = VK_SAMPLE_COUNT_1_BIT, .tiling = VK_IMAGE_TILING_OPTIMAL,
        .usage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT | VK_IMAGE_USAGE_INPUT_ATTACHMENT_BIT,
        .sharingMode = VK_SHARING_MODE_EXCLUSIVE, .initialLayout = VK_IMAGE_LAYOUT_UNDEFINED
    };
    if (!vk_ok(vkCreateImage(r->device, &image, NULL, &r->hdr_image), "create FP16 color image")) return 0;
    VkMemoryRequirements requirements;
    vkGetImageMemoryRequirements(r->device, r->hdr_image, &requirements);
    if (!allocate_memory(r, requirements, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT, &r->hdr_memory)
        || !vk_ok(vkBindImageMemory(r->device, r->hdr_image, r->hdr_memory, 0), "bind FP16 image")) return 0;
    const VkImageViewCreateInfo view = {
        .sType = VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO, .image = r->hdr_image,
        .viewType = VK_IMAGE_VIEW_TYPE_2D, .format = hdr_format,
        .subresourceRange = {VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1}
    };
    if (!vk_ok(vkCreateImageView(r->device, &view, NULL, &r->hdr_view), "create FP16 image view")) return 0;
    const VkDescriptorImageInfo input = {
        .imageView = r->hdr_view, .imageLayout = VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL
    };
    const VkWriteDescriptorSet binding = {
        .sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = r->resources,
        .dstBinding = 2, .descriptorCount = 1, .descriptorType = VK_DESCRIPTOR_TYPE_INPUT_ATTACHMENT,
        .pImageInfo = &input
    };
    vkUpdateDescriptorSets(r->device, 1, &binding, 0, NULL);
    return 1;
}

static int graphics_pipeline(FrontierRenderer *r, const char *vert, const char *frag,
                             VkBool32 translucent, uint32_t subpass, VkBool32 srgb, VkPipeline *out) {
    const VkShaderModule vs = shader(r, vert);
    const VkShaderModule fs = shader(r, frag);
    if (!vs || !fs) {
        if (vs) vkDestroyShaderModule(r->device, vs, NULL);
        if (fs) vkDestroyShaderModule(r->device, fs, NULL);
        return 0;
    }
    const VkSpecializationMapEntry color_space = {0, 0, sizeof(srgb)};
    const VkSpecializationInfo specialization = {1, &color_space, sizeof(srgb), &srgb};
    const VkPipelineShaderStageCreateInfo stages[] = {
        {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO,
         .stage = VK_SHADER_STAGE_VERTEX_BIT, .module = vs, .pName = "main"},
        {.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO,
         .stage = VK_SHADER_STAGE_FRAGMENT_BIT, .module = fs, .pName = "main",
         .pSpecializationInfo = subpass == 1 ? &specialization : NULL}
    };
    const VkPipelineVertexInputStateCreateInfo inputs = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO
    };
    const VkPipelineInputAssemblyStateCreateInfo assembly = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO,
        .topology = VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST
    };
    const VkViewport viewport = {0.0f, 0.0f, (float)r->extent.width, (float)r->extent.height, 0.0f, 1.0f};
    const VkRect2D bounds = {{0, 0}, r->extent};
    const VkPipelineViewportStateCreateInfo view = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO,
        .viewportCount = 1, .pViewports = &viewport, .scissorCount = 1, .pScissors = &bounds
    };
    const VkPipelineRasterizationStateCreateInfo raster = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO,
        .polygonMode = VK_POLYGON_MODE_FILL, .cullMode = VK_CULL_MODE_NONE,
        .frontFace = VK_FRONT_FACE_COUNTER_CLOCKWISE, .lineWidth = 1.0f
    };
    const VkPipelineMultisampleStateCreateInfo samples = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO,
        .rasterizationSamples = VK_SAMPLE_COUNT_1_BIT
    };
    const VkPipelineColorBlendAttachmentState color = {
        .blendEnable = translucent, .srcColorBlendFactor = VK_BLEND_FACTOR_SRC_ALPHA,
        .dstColorBlendFactor = VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA, .colorBlendOp = VK_BLEND_OP_ADD,
        .srcAlphaBlendFactor = VK_BLEND_FACTOR_ONE, .dstAlphaBlendFactor = VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA,
        .alphaBlendOp = VK_BLEND_OP_ADD, .colorWriteMask = VK_COLOR_COMPONENT_R_BIT |
            VK_COLOR_COMPONENT_G_BIT | VK_COLOR_COMPONENT_B_BIT | VK_COLOR_COMPONENT_A_BIT
    };
    const VkPipelineColorBlendStateCreateInfo blend = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO,
        .attachmentCount = 1, .pAttachments = &color
    };
    const VkGraphicsPipelineCreateInfo settings = {
        .sType = VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO,
        .stageCount = 2, .pStages = stages, .pVertexInputState = &inputs, .pInputAssemblyState = &assembly,
        .pViewportState = &view, .pRasterizationState = &raster, .pMultisampleState = &samples,
        .pColorBlendState = &blend, .layout = r->layout, .renderPass = r->pass, .subpass = subpass
    };
    const VkResult result = vkCreateGraphicsPipelines(r->device, VK_NULL_HANDLE, 1, &settings, NULL, out);
    vkDestroyShaderModule(r->device, fs, NULL);
    vkDestroyShaderModule(r->device, vs, NULL);
    return vk_ok(result, "create graphics pipeline");
}

static int swap_images(FrontierRenderer *r, VkFormat format) {
    uint32_t count = 0;
    if (!vk_ok(vkGetSwapchainImagesKHR(r->device, r->swapchain, &count, NULL), "count swap images") || !count)
        return 0;
    VkImage *colors = calloc(count, sizeof(*colors));
    ScreenImage *screens = calloc(count, sizeof(*screens));
    if (!colors || !screens || !vk_ok(vkGetSwapchainImagesKHR(r->device, r->swapchain, &count, colors), "get swap images")) {
        free(colors);
        free(screens);
        return 0;
    }
    r->images = screens;
    r->image_count = count;
    int success = 1;
    const VkSemaphoreCreateInfo semaphore = {.sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO};
    for (uint32_t i = 0; i < count; ++i) {
        const VkImageViewCreateInfo view = {
            .sType = VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO, .image = colors[i],
            .viewType = VK_IMAGE_VIEW_TYPE_2D, .format = format,
            .subresourceRange = {VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1}
        };
        if (!vk_ok(vkCreateImageView(r->device, &view, NULL, &screens[i].view), "create swap image view")) {
            success = 0;
            break;
        }
        const VkImageView attachments[] = {r->hdr_view, screens[i].view};
        const VkFramebufferCreateInfo settings = {
            .sType = VK_STRUCTURE_TYPE_FRAMEBUFFER_CREATE_INFO, .renderPass = r->pass,
            .attachmentCount = 2, .pAttachments = attachments,
            .width = r->extent.width, .height = r->extent.height, .layers = 1
        };
        if (!vk_ok(vkCreateFramebuffer(r->device, &settings, NULL, &screens[i].framebuffer), "create framebuffer")
            || !vk_ok(vkCreateSemaphore(r->device, &semaphore, NULL, &screens[i].done), "create presentation semaphore")) {
            success = 0;
            break;
        }
    }
    free(colors);
    return success;
}

static int refresh_swapchain(FrontierRenderer *r) {
    int width, height;
    SDL_Vulkan_GetDrawableSize(r->window, &width, &height);
    if (width <= 0 || height <= 0 || (SDL_GetWindowFlags(r->window) & SDL_WINDOW_MINIMIZED)) return 0;
    if (!vk_ok(vkDeviceWaitIdle(r->device), "wait to rebuild surface")) return -1;

    VkSurfaceCapabilitiesKHR caps;
    if (!vk_ok(vkGetPhysicalDeviceSurfaceCapabilitiesKHR(r->physical, r->surface, &caps), "surface capabilities"))
        return -1;
    VkExtent2D extent = caps.currentExtent;
    if (extent.width == UINT32_MAX) {
        extent.width = extent_between((uint32_t)width, caps.minImageExtent.width, caps.maxImageExtent.width);
        extent.height = extent_between((uint32_t)height, caps.minImageExtent.height, caps.maxImageExtent.height);
    }
    if (!extent.width || !extent.height) return 0;
    if (!(caps.supportedUsageFlags & VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT)) {
        fprintf(stderr, "Vulkan surface does not support a color attachment\n");
        return -1;
    }
    VkSurfaceFormatKHR format;
    if (!choose_format(r, &format)) return -1;
    destroy_swapchain(r);
    r->extent = extent;
    uint32_t count = caps.minImageCount + 1;
    if (caps.maxImageCount && count > caps.maxImageCount) count = caps.maxImageCount;
    const VkCompositeAlphaFlagBitsKHR alpha =
        (VkCompositeAlphaFlagBitsKHR)(caps.supportedCompositeAlpha & (0u - caps.supportedCompositeAlpha));
    const VkSwapchainCreateInfoKHR settings = {
        .sType = VK_STRUCTURE_TYPE_SWAPCHAIN_CREATE_INFO_KHR, .surface = r->surface,
        .minImageCount = count, .imageFormat = format.format, .imageColorSpace = format.colorSpace,
        .imageExtent = extent, .imageArrayLayers = 1, .imageUsage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT,
        .imageSharingMode = VK_SHARING_MODE_EXCLUSIVE, .preTransform = caps.currentTransform,
        .compositeAlpha = alpha, .presentMode = VK_PRESENT_MODE_FIFO_KHR, .clipped = VK_TRUE
    };
    const VkResult result = vkCreateSwapchainKHR(r->device, &settings, NULL, &r->swapchain);
    if (result == VK_ERROR_OUT_OF_DATE_KHR) return 0;
    const VkBool32 srgb = format.format == VK_FORMAT_B8G8R8A8_SRGB
        || format.format == VK_FORMAT_R8G8B8A8_SRGB || format.format == VK_FORMAT_A8B8G8R8_SRGB_PACK32;
    if (!vk_ok(result, "create swapchain") || !render_pass(r, format.format) || !hdr_target(r)
        || !graphics_pipeline(r, "sky.vert", "sky.frag", VK_FALSE, 0, srgb, &r->sky)
        || !graphics_pipeline(r, "objects.vert", "objects.frag", VK_TRUE, 0, srgb, &r->objects)
        || !graphics_pipeline(r, "sky.vert", "tonemap.frag", VK_FALSE, 1, srgb, &r->tone_map)
        || !swap_images(r, format.format)) return -1;
    r->refresh = 0;
    return 1;
}

static int encode_frame(FrontierRenderer *r, uint32_t image, uint32_t count, FrontierFrame frame) {
    if (!vk_ok(vkResetCommandBuffer(r->command, 0), "reset command buffer")) return 0;
    const VkCommandBufferBeginInfo begin = {
        .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO,
        .flags = VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT
    };
    if (!vk_ok(vkBeginCommandBuffer(r->command, &begin), "begin command buffer")) return 0;
    const float aspect = (float)r->extent.width / (float)r->extent.height;
    const FrameConstants constants = {
        .clock = {frame.time, frame.delta, aspect, frame.zoom},
        .camera = {frame.focus_x, frame.focus_y, frame.flash_x, frame.flash_y},
        .controls = {frame.flash_period, 2.0f / (float)r->extent.height, frame.seed,
            (frame.reset || r->reset_particles ? 1.0f : 0.0f) + (frame.inspection ? 2.0f : 0.0f)}
    };
    vkCmdPushConstants(r->command, r->layout, frame_stages, 0, sizeof(constants), &constants);
    const VkMemoryBarrier prior_particles = {
        .sType = VK_STRUCTURE_TYPE_MEMORY_BARRIER,
        .srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT,
        .dstAccessMask = VK_ACCESS_SHADER_READ_BIT | VK_ACCESS_SHADER_WRITE_BIT
    };
    vkCmdPipelineBarrier(r->command, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT,
                         0, 1, &prior_particles, 0, NULL, 0, NULL);
    vkCmdBindPipeline(r->command, VK_PIPELINE_BIND_POINT_COMPUTE, r->compute);
    vkCmdBindDescriptorSets(r->command, VK_PIPELINE_BIND_POINT_COMPUTE, r->layout, 0, 1, &r->resources, 0, NULL);
    vkCmdDispatch(r->command, r->particle_count / FRONTIER_PARTICLE_GROUP, 1, 1);
    const VkMemoryBarrier particle_positions = {
        .sType = VK_STRUCTURE_TYPE_MEMORY_BARRIER,
        .srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT, .dstAccessMask = VK_ACCESS_SHADER_READ_BIT
    };
    vkCmdPipelineBarrier(r->command, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_VERTEX_SHADER_BIT,
                         0, 1, &particle_positions, 0, NULL, 0, NULL);

    const VkClearValue black = {.color = {{0.0f, 0.0f, 0.0f, 1.0f}}};
    const VkRenderPassBeginInfo pass = {
        .sType = VK_STRUCTURE_TYPE_RENDER_PASS_BEGIN_INFO,
        .renderPass = r->pass, .framebuffer = r->images[image].framebuffer,
        .renderArea = {{0, 0}, r->extent}, .clearValueCount = 1, .pClearValues = &black
    };
    vkCmdBeginRenderPass(r->command, &pass, VK_SUBPASS_CONTENTS_INLINE);
    vkCmdBindPipeline(r->command, VK_PIPELINE_BIND_POINT_GRAPHICS, r->sky);
    vkCmdDraw(r->command, 3, 1, 0, 0);
    vkCmdBindPipeline(r->command, VK_PIPELINE_BIND_POINT_GRAPHICS, r->objects);
    vkCmdBindDescriptorSets(r->command, VK_PIPELINE_BIND_POINT_GRAPHICS, r->layout, 0, 1, &r->resources, 0, NULL);
    vkCmdDraw(r->command, 6, r->particle_count, 0, FRONTIER_DRAW_LIMIT);
    if (count) vkCmdDraw(r->command, 6, count, 0, 0);
    vkCmdNextSubpass(r->command, VK_SUBPASS_CONTENTS_INLINE);
    vkCmdBindPipeline(r->command, VK_PIPELINE_BIND_POINT_GRAPHICS, r->tone_map);
    vkCmdDraw(r->command, 3, 1, 0, 0);
    vkCmdEndRenderPass(r->command);
    return vk_ok(vkEndCommandBuffer(r->command), "end command buffer");
}

FrontierRenderer *renderer_create(SDL_Window *window, const char *shader_directory, uint32_t particle_count) {
    FrontierRenderer *r = calloc(1, sizeof(*r));
    if (!r) return NULL;
    r->window = window;
    r->particle_count = particle_count;
    r->refresh = 1;
    r->reset_particles = 1;
    if (SDL_strlcpy(r->shaders, shader_directory, sizeof(r->shaders)) >= sizeof(r->shaders)
        || !create_instance(r) || !create_device(r) || !create_commands(r)
        || !create_bindings(r) || !create_compute(r)) {
        renderer_destroy(r);
        return NULL;
    }
    return r;
}

int renderer_frame(FrontierRenderer *r, const FrontierDraw *draws, size_t count, FrontierFrame frame) {
    if (!r || count > FRONTIER_DRAW_LIMIT) return -1;
    if (SDL_GetWindowFlags(r->window) & SDL_WINDOW_MINIMIZED) return 0;
    if (!vk_ok(vkWaitForFences(r->device, 1, &r->idle, VK_TRUE, UINT64_MAX), "wait for frame")) return -1;
    if (r->refresh) {
        const int ready = refresh_swapchain(r);
        if (ready <= 0) return ready;
    }
    uint32_t index = 0;
    const VkResult acquire = vkAcquireNextImageKHR(r->device, r->swapchain, UINT64_MAX, r->acquired, VK_NULL_HANDLE, &index);
    if (acquire == VK_ERROR_OUT_OF_DATE_KHR) { r->refresh = 1; return 0; }
    if (acquire == VK_SUBOPTIMAL_KHR) r->refresh = 1;
    else if (!vk_ok(acquire, "acquire swap image")) return -1;

    if (count) memcpy(r->mapped, draws, count * sizeof(*draws));
    if (!encode_frame(r, index, (uint32_t)count, frame)) return -1;
    const VkPipelineStageFlags wait_at = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT;
    const VkSemaphore done = r->images[index].done;
    const VkSubmitInfo submit = {
        .sType = VK_STRUCTURE_TYPE_SUBMIT_INFO,
        .waitSemaphoreCount = 1, .pWaitSemaphores = &r->acquired, .pWaitDstStageMask = &wait_at,
        .commandBufferCount = 1, .pCommandBuffers = &r->command,
        .signalSemaphoreCount = 1, .pSignalSemaphores = &done
    };
    if (!vk_ok(vkResetFences(r->device, 1, &r->idle), "reset frame fence")
        || !vk_ok(vkQueueSubmit(r->queue, 1, &submit, r->idle), "submit frame")) return -1;
    r->reset_particles = 0;
    const VkPresentInfoKHR present = {
        .sType = VK_STRUCTURE_TYPE_PRESENT_INFO_KHR,
        .waitSemaphoreCount = 1, .pWaitSemaphores = &done,
        .swapchainCount = 1, .pSwapchains = &r->swapchain, .pImageIndices = &index
    };
    const VkResult shown = vkQueuePresentKHR(r->queue, &present);
    if (shown == VK_ERROR_OUT_OF_DATE_KHR) { r->refresh = 1; return 0; }
    if (shown == VK_SUBOPTIMAL_KHR) { r->refresh = 1; return 1; }
    return vk_ok(shown, "present frame") ? 1 : -1;
}

void renderer_destroy(FrontierRenderer *r) {
    if (!r) return;
    if (r->device) {
        vkDeviceWaitIdle(r->device);
        destroy_swapchain(r);
        if (r->compute) vkDestroyPipeline(r->device, r->compute, NULL);
        if (r->descriptors) vkDestroyDescriptorPool(r->device, r->descriptors, NULL);
        if (r->layout) vkDestroyPipelineLayout(r->device, r->layout, NULL);
        if (r->bindings) vkDestroyDescriptorSetLayout(r->device, r->bindings, NULL);
        if (r->mapped) vkUnmapMemory(r->device, r->draws.memory);
        destroy_storage(r->device, r->particles);
        destroy_storage(r->device, r->draws);
        if (r->acquired) vkDestroySemaphore(r->device, r->acquired, NULL);
        if (r->idle) vkDestroyFence(r->device, r->idle, NULL);
        if (r->commands) vkDestroyCommandPool(r->device, r->commands, NULL);
        vkDestroyDevice(r->device, NULL);
    }
    if (r->surface) vkDestroySurfaceKHR(r->instance, r->surface, NULL);
    if (r->instance) vkDestroyInstance(r->instance, NULL);
    free(r);
}
