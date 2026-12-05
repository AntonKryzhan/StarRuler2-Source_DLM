module vulkan_renderer
import vulkan
import materials

native {
    record Sr2VkReference repr(C) { owner: OpaqueHandle; index: U32; generation: U32; }
    record Sr2VkOpened repr(C) { instance: OpaqueHandle; status: I32; }
    record Sr2VkUploaded repr(C) { reference: Sr2VkReference; status: I32; }
    record Sr2VkDraw repr(C) {
        mesh: Sr2VkReference;
        texture: Sr2VkReference;
        normal_map: Sr2VkReference;
        material: Sr2Material;
        model: Sr2Matrix;
        clip: Bool;
        clip_x: I32;
        clip_y: I32;
        clip_width: U32;
        clip_height: U32;
    }
    record Sr2VkStats repr(C) {
        width: U32;
        height: U32;
        meshes: U32;
        textures: U32;
        bindings: U32;
        pipelines: U32;
        frames: U64;
    }
    record Sr2VkMeshSlot repr(C) {
        generation: U32;
        buffer: U64;
        memory: U64;
        vertex_bytes: U64;
        index_count: U32;
    }
    record Sr2VkTextureSlot repr(C) {
        generation: U32;
        image: U64;
        memory: U64;
        view: U64;
        levels: U32;
    }
    record Sr2VkBinding repr(C) {
        descriptor: U64;
        samplers: Array<U64,2>;
        texture: U32;
        texture_generation: U32;
        normal: U32;
        normal_generation: U32;
        key: U32;
    }
    record Sr2VkPipeline repr(C) { pipeline: U64; key: U32; }
    record Sr2VkPrepared repr(C) {
        pipeline: U64;
        descriptor: U64;
        geometry: U64;
        index_offset: U64;
        index_count: U32;
        constants: Array<F32,32>;
        scissor: VkRect2D;
        visible: Bool;
    }
    record Sr2VkRenderer repr(C) {
        core: Sr2VkContext;
        width: U32;
        height: U32;
        descriptor_layout: U64;
        descriptor_pool: U64;
        meshes: Buffer<Sr2VkMeshSlot>;
        textures: Buffer<Sr2VkTextureSlot>;
        bindings: Buffer<Sr2VkBinding>;
        pipelines: Buffer<Sr2VkPipeline>;
        frames: U64;
        poisoned: Bool;
    }
    record Sr2VkMeshOwner repr(C) { core: Sr2VkContext; mesh: Sr2VkMeshSlot; }
    record Sr2VkTextureOwner repr(C) {
        core: Sr2VkContext;
        texture: Sr2VkTextureSlot;
        staging: U64;
        staging_memory: U64;
        pending: Bool;
    }
    record Sr2VkTargetOwner repr(C) { core: Sr2VkContext; }

    fn sr2_vk_free_mesh(core: Sr2VkContext, mesh: &mut Sr2VkMeshSlot) -> Unit {
        unsafe {
        if mesh.buffer != 0 { sr2_vkDestroyBuffer(core.loader, core.device, mesh.buffer, null<U8>()); }
        if mesh.memory != 0 { sr2_vkFreeMemory(core.loader, core.device, mesh.memory, null<U8>()); }
        mesh.buffer = 0;
        mesh.memory = 0;
        mesh.index_count = 0;
        }
    }
    fn sr2_vk_free_texture(core: Sr2VkContext, texture: &mut Sr2VkTextureSlot) -> Unit {
        unsafe {
        if texture.view != 0 { sr2_vkDestroyImageView(core.loader, core.device, texture.view, null<U8>()); }
        if texture.image != 0 { sr2_vkDestroyImage(core.loader, core.device, texture.image, null<U8>()); }
        if texture.memory != 0 { sr2_vkFreeMemory(core.loader, core.device, texture.memory, null<U8>()); }
        texture.view = 0;
        texture.image = 0;
        texture.memory = 0;
        }
    }
    unsafe fn sr2_vk_mesh_release(owner: &mut Sr2VkMeshOwner) -> Unit {
        sr2_vk_free_mesh(owner.core, &mut owner.mesh);
    }
    unsafe fn sr2_vk_texture_release(owner: &mut Sr2VkTextureOwner) -> Unit {
        if owner.pending { sr2_vkDeviceWaitIdle(owner.core.loader, owner.core.device); }
        if owner.staging != 0 { sr2_vkDestroyBuffer(owner.core.loader, owner.core.device, owner.staging, null<U8>()); }
        if owner.staging_memory != 0 { sr2_vkFreeMemory(owner.core.loader, owner.core.device, owner.staging_memory, null<U8>()); }
        sr2_vk_free_texture(owner.core, &mut owner.texture);
    }
    fn sr2_vk_free_sampler(core: Sr2VkContext, sampler: U64) -> Unit {
        unsafe { if sampler != 0 { sr2_vkDestroySampler(core.loader,core.device,sampler,null<U8>()); } }
    }
    fn sr2_vk_free_pipeline(core: Sr2VkContext, pipeline: U64) -> Unit {
        unsafe { if pipeline != 0 { sr2_vkDestroyPipeline(core.loader,core.device,pipeline,null<U8>()); } }
    }
    fn sr2_vk_free_binding(core: Sr2VkContext, pool: U64, binding: &mut Sr2VkBinding) -> Unit guarantees(NoUnwind) {
        unsafe {
            if binding.descriptor != 0 { sr2_vkFreeDescriptorSets(core.loader,core.device,pool,1,as_raw(borrowed_ptr(&mut binding.descriptor))); }
        }
        for index in 0..len(&binding.samplers) { sr2_vk_free_sampler(core,binding.samplers[index]); }
        binding.descriptor = 0;
        binding.samplers = zero<Array<U64,2>>();
    }
    fn sr2_vk_renderer_release(renderer: &mut Sr2VkRenderer) -> Unit guarantees(NoUnwind) {
        let mut present: Bool = false;
        unsafe { present = sr2_vk_present(renderer.core.device); }
        if present {
            unsafe { sr2_vkDeviceWaitIdle(renderer.core.loader,renderer.core.device); }
            for index in 0..len(&renderer.bindings) {
                sr2_vk_free_binding(renderer.core,renderer.descriptor_pool,&mut renderer.bindings[index]);
            }
            for index in 0..len(&renderer.pipelines) { sr2_vk_free_pipeline(renderer.core,renderer.pipelines[index].pipeline); }
            for index in 0..len(&renderer.meshes) { sr2_vk_free_mesh(renderer.core,&mut renderer.meshes[index]); }
            for index in 0..len(&renderer.textures) { sr2_vk_free_texture(renderer.core,&mut renderer.textures[index]); }
            unsafe {
                if renderer.core.layout != 0 {
                    sr2_vkDestroyPipelineLayout(renderer.core.loader,renderer.core.device,renderer.core.layout,null<U8>());
                    renderer.core.layout = 0;
                }
                if renderer.descriptor_pool != 0 { sr2_vkDestroyDescriptorPool(renderer.core.loader,renderer.core.device,renderer.descriptor_pool,null<U8>()); }
                if renderer.descriptor_layout != 0 { sr2_vkDestroyDescriptorSetLayout(renderer.core.loader,renderer.core.device,renderer.descriptor_layout,null<U8>()); }
            }
        }
        unsafe { sr2_vk_release(&mut renderer.core); }
    }

    unsafe fn sr2_vk_target_release(owner: &mut Sr2VkTargetOwner) -> Unit {
        let core: &mut Sr2VkContext = &mut owner.core;
        if core.framebuffer != 0 { sr2_vkDestroyFramebuffer(core.loader, core.device, core.framebuffer, null<U8>()); }
        if core.render_pass != 0 { sr2_vkDestroyRenderPass(core.loader, core.device, core.render_pass, null<U8>()); }
        if core.color_view != 0 { sr2_vkDestroyImageView(core.loader, core.device, core.color_view, null<U8>()); }
        if core.depth_view != 0 { sr2_vkDestroyImageView(core.loader, core.device, core.depth_view, null<U8>()); }
        if core.color_image != 0 { sr2_vkDestroyImage(core.loader, core.device, core.color_image, null<U8>()); }
        if core.depth_image != 0 { sr2_vkDestroyImage(core.loader, core.device, core.depth_image, null<U8>()); }
        if core.color_memory != 0 { sr2_vkFreeMemory(core.loader, core.device, core.color_memory, null<U8>()); }
        if core.depth_memory != 0 { sr2_vkFreeMemory(core.loader, core.device, core.depth_memory, null<U8>()); }
        if core.readback != 0 { sr2_vkDestroyBuffer(core.loader, core.device, core.readback, null<U8>()); }
        if core.readback_memory != 0 { sr2_vkFreeMemory(core.loader, core.device, core.readback_memory, null<U8>()); }
    }

    unsafe fn sr2_vk_target(renderer: &mut Sr2VkRenderer, width: U32, height: U32) -> I32 {
        if width == 0 || height == 0 || width > 4096 || height > 4096 { return -3; }
        let mut target: Sr2VkContext = zero<Sr2VkContext>();
        target.loader = renderer.core.loader;
        target.device = renderer.core.device;
        target.memory = renderer.core.memory;
        let mut owner: Resource<Sr2VkTargetOwner,sr2_vk_target_release> = resource(Sr2VkTargetOwner(target));
        let value: &mut Sr2VkTargetOwner = resource_get_mut(&mut owner);
        let mut status: I32 = sr2_vk_image(value.core, width, height, false,
            as_raw(borrowed_ptr(&mut value.core.color_image)), as_raw(borrowed_ptr(&mut value.core.color_memory)), as_raw(borrowed_ptr(&mut value.core.color_view)));
        if status != 0 { return status; }
        status = sr2_vk_image(value.core, width, height, true,
            as_raw(borrowed_ptr(&mut value.core.depth_image)), as_raw(borrowed_ptr(&mut value.core.depth_memory)), as_raw(borrowed_ptr(&mut value.core.depth_view)));
        if status != 0 { return status; }
        status = sr2_vk_buffer(value.core, cast<U64>(width) * cast<U64>(height) * 4, 2,
            as_raw(borrowed_ptr(&mut value.core.readback)), as_raw(borrowed_ptr(&mut value.core.readback_memory)));
        if status != 0 { return status; }
        status = sr2_vk_render_pass(&mut value.core, width, height);
        if status != 0 { return status; }
        let mut previous: Sr2VkTargetOwner = Sr2VkTargetOwner(renderer.core);
        sr2_vk_target_release(&mut previous);
        renderer.core.color_image = value.core.color_image;
        renderer.core.color_memory = value.core.color_memory;
        renderer.core.color_view = value.core.color_view;
        renderer.core.depth_image = value.core.depth_image;
        renderer.core.depth_memory = value.core.depth_memory;
        renderer.core.depth_view = value.core.depth_view;
        renderer.core.readback = value.core.readback;
        renderer.core.readback_memory = value.core.readback_memory;
        renderer.core.render_pass = value.core.render_pass;
        renderer.core.framebuffer = value.core.framebuffer;
        renderer.width = width;
        renderer.height = height;
        value.core = zero<Sr2VkContext>();
        return 0;
    }

    unsafe fn sr2_vk_commands(core: &mut Sr2VkContext) -> I32 {
        let mut pool: VkCommandPoolCreateInfo = zero<VkCommandPoolCreateInfo>();
        pool.sType = 39;
        pool.queueFamilyIndex = core.family;
        let mut status: I32 = sr2_vkCreateCommandPool(core.loader, core.device, as_raw(borrowed_ptr(&mut pool)), null<U8>(), as_raw(borrowed_ptr(&mut core.command_pool)));
        if status != 0 { return status; }
        let mut allocation: VkCommandBufferAllocateInfo = zero<VkCommandBufferAllocateInfo>();
        allocation.sType = 40;
        allocation.commandPool = core.command_pool;
        allocation.commandBufferCount = 1;
        status = sr2_vkAllocateCommandBuffers(core.loader, core.device, as_raw(borrowed_ptr(&mut allocation)), as_raw(borrowed_ptr(&mut core.command)));
        if status != 0 { return status; }
        let mut fence: VkFenceCreateInfo = zero<VkFenceCreateInfo>();
        fence.sType = 8;
        return sr2_vkCreateFence(core.loader, core.device, as_raw(borrowed_ptr(&mut fence)), null<U8>(), as_raw(borrowed_ptr(&mut core.fence)));
    }
    unsafe fn sr2_vk_begin(renderer: &mut Sr2VkRenderer) -> I32 {
        let mut status: I32 = sr2_vkResetCommandPool(renderer.core.loader, renderer.core.device, renderer.core.command_pool, 0);
        if status != 0 { return status; }
        let mut info: VkCommandBufferBeginInfo = zero<VkCommandBufferBeginInfo>();
        info.sType = 42;
        info.flags = 1;
        return sr2_vkBeginCommandBuffer(renderer.core.loader, renderer.core.command, as_raw(borrowed_ptr(&mut info)));
    }
    unsafe fn sr2_vk_submit(renderer: &mut Sr2VkRenderer) -> I32 {
        let mut status: I32 = sr2_vkEndCommandBuffer(renderer.core.loader, renderer.core.command);
        if status != 0 { return status; }
        status = sr2_vkResetFences(renderer.core.loader, renderer.core.device, 1, as_raw(borrowed_ptr(&mut renderer.core.fence)));
        if status != 0 { return status; }
        let mut submit: VkSubmitInfo = zero<VkSubmitInfo>();
        submit.sType = 4;
        submit.commandBufferCount = 1;
        submit.pCommandBuffers = as_raw(borrowed_ptr(&mut renderer.core.command));
        status = sr2_vkQueueSubmit(renderer.core.loader, renderer.core.queue, 1, as_raw(borrowed_ptr(&mut submit)), renderer.core.fence);
        if status == 0 {
            status = sr2_vkWaitForFences(renderer.core.loader, renderer.core.device, 1, as_raw(borrowed_ptr(&mut renderer.core.fence)), 1, 30000000000);
        }
        if status != 0 { renderer.poisoned = true; }
        return status;
    }

    unsafe fn sr2_vk_descriptors(renderer: &mut Sr2VkRenderer) -> I32 {
        let mut bindings: Array<VkDescriptorSetLayoutBinding,2> = array<Array<VkDescriptorSetLayoutBinding,2>>(
            VkDescriptorSetLayoutBinding(0,1,1,16,null<U64>()), VkDescriptorSetLayoutBinding(1,1,1,16,null<U64>()));
        let mut info: VkDescriptorSetLayoutCreateInfo = zero<VkDescriptorSetLayoutCreateInfo>();
        info.sType = 32;
        info.bindingCount = 2;
        info.pBindings = data(&mut bindings);
        let mut status: I32 = sr2_vkCreateDescriptorSetLayout(renderer.core.loader, renderer.core.device,
            as_raw(borrowed_ptr(&mut info)), null<U8>(), as_raw(borrowed_ptr(&mut renderer.descriptor_layout)));
        if status != 0 { return status; }
        let mut size: VkDescriptorPoolSize = VkDescriptorPoolSize(1,8192);
        let mut pool: VkDescriptorPoolCreateInfo = zero<VkDescriptorPoolCreateInfo>();
        pool.sType = 33;
        pool.flags = 1;
        pool.maxSets = 4096;
        pool.poolSizeCount = 1;
        pool.pPoolSizes = as_raw(borrowed_ptr(&mut size));
        status = sr2_vkCreateDescriptorPool(renderer.core.loader, renderer.core.device, as_raw(borrowed_ptr(&mut pool)), null<U8>(), as_raw(borrowed_ptr(&mut renderer.descriptor_pool)));
        if status != 0 { return status; }
        let mut push: VkPushConstantRange = VkPushConstantRange(17,0,128);
        let mut layout: VkPipelineLayoutCreateInfo = zero<VkPipelineLayoutCreateInfo>();
        layout.sType = 30;
        layout.setLayoutCount = 1;
        layout.pSetLayouts = as_raw(borrowed_ptr(&mut renderer.descriptor_layout));
        layout.pushConstantRangeCount = 1;
        layout.pPushConstantRanges = as_raw(borrowed_ptr(&mut push));
        status = sr2_vkCreatePipelineLayout(renderer.core.loader, renderer.core.device, as_raw(borrowed_ptr(&mut layout)), null<U8>(), as_raw(borrowed_ptr(&mut renderer.core.layout)));
        if status != 0 { return status; }
        status = sr2_vk_material_vertex(renderer.core.loader, renderer.core.device, as_raw(borrowed_ptr(&mut renderer.core.vertex_shader)));
        if status != 0 { return status; }
        return sr2_vk_material_fragment(renderer.core.loader, renderer.core.device, as_raw(borrowed_ptr(&mut renderer.core.fragment_shader)));
    }

    unsafe fn sr2_vk_texture_image(owner: &mut Sr2VkTextureOwner, width: U32, height: U32, levels: U32) -> I32 {
        let mut info: VkImageCreateInfo = zero<VkImageCreateInfo>();
        info.sType = 14;
        info.imageType = 1;
        info.format = 37;
        info.extent = VkExtent3D(width,height,1);
        info.mipLevels = levels;
        info.arrayLayers = 1;
        info.samples = 1;
        info.usage = 6;
        let mut status: I32 = sr2_vkCreateImage(owner.core.loader, owner.core.device,
            as_raw(borrowed_ptr(&mut info)), null<U8>(), as_raw(borrowed_ptr(&mut owner.texture.image)));
        if status != 0 { return status; }
        let mut requirements: VkMemoryRequirements = zero<VkMemoryRequirements>();
        sr2_vkGetImageMemoryRequirements(owner.core.loader, owner.core.device, owner.texture.image, as_raw(borrowed_ptr(&mut requirements)));
        status = sr2_vk_allocate(owner.core, requirements, 1, as_raw(borrowed_ptr(&mut owner.texture.memory)));
        if status == -8 { status = sr2_vk_allocate(owner.core, requirements, 0, as_raw(borrowed_ptr(&mut owner.texture.memory))); }
        if status != 0 { return status; }
        status = sr2_vkBindImageMemory(owner.core.loader, owner.core.device, owner.texture.image, owner.texture.memory, 0);
        if status != 0 { return status; }
        let mut view: VkImageViewCreateInfo = zero<VkImageViewCreateInfo>();
        view.sType = 15;
        view.image = owner.texture.image;
        view.viewType = 1;
        view.format = 37;
        view.subresourceRange = VkImageSubresourceRange(1,0,levels,0,1);
        return sr2_vkCreateImageView(owner.core.loader, owner.core.device, as_raw(borrowed_ptr(&mut view)), null<U8>(), as_raw(borrowed_ptr(&mut owner.texture.view)));
    }

    unsafe fn sr2_vk_texture_store(renderer: &mut Sr2VkRenderer, texels: Ptr<U8>, count: USize,
        width: U32, height: U32, mipmap: Bool) -> Sr2VkUploaded {
        let empty: Sr2VkReference = zero<Sr2VkReference>();
        if renderer.poisoned { return Sr2VkUploaded(empty,-4); }
        if width == 0 || width > 4096 || height == 0 || height > 4096 || texels == null<U8>()
            || count < cast<USize>(width) * cast<USize>(height) * 4 { return Sr2VkUploaded(empty,-3); }
        let mut index: USize = len(&renderer.textures);
        for slot in 0..len(&renderer.textures) {
            if renderer.textures[slot].image == 0 && renderer.textures[slot].generation != 0 { index = slot; break; }
        }
        if index == len(&renderer.textures) {
            if index >= 65536 { return Sr2VkUploaded(empty,-10); }
            let mut slot: Sr2VkTextureSlot = zero<Sr2VkTextureSlot>();
            slot.generation = 1;
            push(&mut renderer.textures,slot);
        }
        let mut copies: Buffer<VkBufferImageCopy> = buffer<VkBufferImageCopy>(0);
        let mut w: U32 = width;
        let mut h: U32 = height;
        let mut bytes: USize = 0;
        while true {
            let mut copy: VkBufferImageCopy = zero<VkBufferImageCopy>();
            copy.bufferOffset = cast<U64>(bytes);
            copy.imageSubresource = VkImageSubresourceLayers(1,cast<U32>(len(&copies)),0,1);
            copy.imageExtent = VkExtent3D(w,h,1);
            push(&mut copies,copy);
            bytes = bytes + cast<USize>(w) * cast<USize>(h) * 4;
            if !mipmap || (w == 1 && h == 1) { break; }
            w = w / 2; h = h / 2;
            if w == 0 { w = 1; }
            if h == 0 { h = 1; }
        }
        let mut image_data: Buffer<U8> = buffer<U8>(bytes);
        let source: ForeignBuffer<U8> = foreign(texels,count);
        let base_bytes: USize = cast<USize>(width) * cast<USize>(height) * 4;
        for byte in 0..base_bytes { image_data[byte] = source[byte]; }
        for level in USize(1)..len(&copies) {
            let previous: VkBufferImageCopy = copies[level-1];
            let current: VkBufferImageCopy = copies[level];
            let previous_size: USize = cast<USize>(previous.imageExtent.width) * cast<USize>(previous.imageExtent.height) * 4;
            let current_size: USize = cast<USize>(current.imageExtent.width) * cast<USize>(current.imageExtent.height) * 4;
            if !sr2_rgba_downsample(ptr_offset(data(&mut image_data),cast<USize>(previous.bufferOffset)),previous_size,
                previous.imageExtent.width,previous.imageExtent.height,
                ptr_offset(data(&mut image_data),cast<USize>(current.bufferOffset)),current_size) { return Sr2VkUploaded(empty,-3); }
        }
        let mut owner: Resource<Sr2VkTextureOwner,sr2_vk_texture_release> = resource(
            Sr2VkTextureOwner(renderer.core,renderer.textures[index],0,0,false));
        let value: &mut Sr2VkTextureOwner = resource_get_mut(&mut owner);
        value.texture.levels = cast<U32>(len(&copies));
        let mut status: I32 = sr2_vk_texture_image(value,width,height,cast<U32>(len(&copies)));
        if status != 0 { return Sr2VkUploaded(empty,status); }
        status = sr2_vk_buffer(value.core,cast<U64>(bytes),1,as_raw(borrowed_ptr(&mut value.staging)),as_raw(borrowed_ptr(&mut value.staging_memory)));
        if status != 0 { return Sr2VkUploaded(empty,status); }
        let mut mapped: Ptr<U8> = null<U8>();
        status = sr2_vkMapMemory(value.core.loader,value.core.device,value.staging_memory,0,cast<U64>(bytes),0,as_raw(borrowed_ptr(&mut mapped)));
        if status != 0 { return Sr2VkUploaded(empty,status); }
        {
            let mut destination: ForeignBuffer<U8> = foreign(mapped,bytes);
            for byte in 0..bytes { destination[byte] = image_data[byte]; }
        }
        sr2_vkUnmapMemory(value.core.loader,value.core.device,value.staging_memory);
        status = sr2_vk_begin(renderer);
        if status != 0 { return Sr2VkUploaded(empty,status); }
        let mut barrier: VkImageMemoryBarrier = zero<VkImageMemoryBarrier>();
        barrier.sType = 45;
        barrier.dstAccessMask = 4096;
        barrier.newLayout = 7;
        barrier.srcQueueFamilyIndex = 4294967295;
        barrier.dstQueueFamilyIndex = 4294967295;
        barrier.image = value.texture.image;
        barrier.subresourceRange = VkImageSubresourceRange(1,0,value.texture.levels,0,1);
        sr2_vkCmdPipelineBarrier(value.core.loader,value.core.command,1,4096,0,
            0,null<U8>(),0,null<VkBufferMemoryBarrier>(),1,as_raw(borrowed_ptr(&mut barrier)));
        sr2_vkCmdCopyBufferToImage(value.core.loader,value.core.command,value.staging,value.texture.image,7,
            cast<U32>(len(&copies)),data(&mut copies));
        barrier.srcAccessMask = 4096;
        barrier.dstAccessMask = 32;
        barrier.oldLayout = 7;
        barrier.newLayout = 5;
        sr2_vkCmdPipelineBarrier(value.core.loader,value.core.command,4096,128,0,
            0,null<U8>(),0,null<VkBufferMemoryBarrier>(),1,as_raw(borrowed_ptr(&mut barrier)));
        value.pending = true;
        status = sr2_vk_submit(renderer);
        if status != 0 { return Sr2VkUploaded(empty,status); }
        value.pending = false;
        renderer.textures[index] = value.texture;
        value.texture = zero<Sr2VkTextureSlot>();
        return Sr2VkUploaded(Sr2VkReference(zero<OpaqueHandle>(),cast<U32>(index),renderer.textures[index].generation),0);
    }

    unsafe fn sr2_vk_mesh_store(renderer: &mut Sr2VkRenderer, vertices: Ptr<Sr2Vertex>, vertex_count: USize,
        faces: Ptr<Sr2Face>, face_count: USize) -> Sr2VkUploaded {
        let empty: Sr2VkReference = zero<Sr2VkReference>();
        if renderer.poisoned { return Sr2VkUploaded(empty,-4); }
        if vertex_count == 0 || vertex_count > 65536 || face_count == 0 || face_count > 300000
            || vertices == null<Sr2Vertex>() || faces == null<Sr2Face>() { return Sr2VkUploaded(empty,-3); }
        let input_vertices: ForeignBuffer<Sr2Vertex> = foreign(vertices,vertex_count);
        let input_faces: ForeignBuffer<Sr2Face> = foreign(faces,face_count);
        for index in 0..face_count {
            if cast<USize>(input_faces[index].a) >= vertex_count || cast<USize>(input_faces[index].b) >= vertex_count
                || cast<USize>(input_faces[index].c) >= vertex_count { return Sr2VkUploaded(empty,-3); }
        }
        let mut index: USize = len(&renderer.meshes);
        for slot in 0..len(&renderer.meshes) {
            if renderer.meshes[slot].buffer == 0 && renderer.meshes[slot].generation != 0 { index = slot; break; }
        }
        if index == len(&renderer.meshes) {
            if index >= 65536 { return Sr2VkUploaded(empty,-10); }
            let mut slot: Sr2VkMeshSlot = zero<Sr2VkMeshSlot>();
            slot.generation = 1;
            push(&mut renderer.meshes,slot);
        }
        let mut owner: Resource<Sr2VkMeshOwner,sr2_vk_mesh_release> = resource(Sr2VkMeshOwner(renderer.core,renderer.meshes[index]));
        let value: &mut Sr2VkMeshOwner = resource_get_mut(&mut owner);
        value.mesh.vertex_bytes = cast<U64>(vertex_count) * cast<U64>(size_of<Sr2Vertex>());
        value.mesh.index_count = cast<U32>(face_count * 3);
        let bytes: U64 = value.mesh.vertex_bytes + cast<U64>(face_count) * cast<U64>(size_of<Sr2Face>());
        let mut status: I32 = sr2_vk_buffer(value.core,bytes,192,as_raw(borrowed_ptr(&mut value.mesh.buffer)),as_raw(borrowed_ptr(&mut value.mesh.memory)));
        if status != 0 { return Sr2VkUploaded(empty,status); }
        let mut mapped: Ptr<U8> = null<U8>();
        status = sr2_vkMapMemory(value.core.loader,value.core.device,value.mesh.memory,0,bytes,0,as_raw(borrowed_ptr(&mut mapped)));
        if status != 0 { return Sr2VkUploaded(empty,status); }
        {
            let mut output_vertices: ForeignBuffer<Sr2Vertex> = foreign(handle_ptr<Sr2Vertex>(handle(mapped)),vertex_count);
            let mut output_faces: ForeignBuffer<Sr2Face> = foreign(
                handle_ptr<Sr2Face>(handle(ptr_offset(mapped,cast<USize>(value.mesh.vertex_bytes)))),face_count);
            for vertex in 0..vertex_count { output_vertices[vertex] = input_vertices[vertex]; }
            for face in 0..face_count { output_faces[face] = input_faces[face]; }
        }
        sr2_vkUnmapMemory(value.core.loader,value.core.device,value.mesh.memory);
        renderer.meshes[index] = value.mesh;
        value.mesh = zero<Sr2VkMeshSlot>();
        return Sr2VkUploaded(Sr2VkReference(zero<OpaqueHandle>(),cast<U32>(index),renderer.meshes[index].generation),0);
    }

    unsafe fn sr2_vk_find_pipeline(renderer: &mut Sr2VkRenderer, material: Sr2Material) -> I32 {
        let key: U32 = sr2_material_pipeline_key(material);
        for index in 0..len(&renderer.pipelines) {
            if renderer.pipelines[index].key == key { return cast<I32>(index); }
        }
        if len(&renderer.pipelines) >= 4096 { return -10; }
        if material.draw_mode != 0 && !renderer.core.wireframe { return -8; }
        let mut entry: Array<U8,5> = array<Array<U8,5>>(U8(109),U8(97),U8(105),U8(110),U8(0));
        let mut stages: Array<VkPipelineShaderStageCreateInfo,2> = zero<Array<VkPipelineShaderStageCreateInfo,2>>();
        stages[0].sType = 18;
        stages[0].stage = 1;
        stages[0].module = renderer.core.vertex_shader;
        stages[0].pName = data(&mut entry);
        stages[1].sType = 18;
        stages[1].stage = 16;
        stages[1].module = renderer.core.fragment_shader;
        stages[1].pName = data(&mut entry);
        let mut binding: VkVertexInputBindingDescription = VkVertexInputBindingDescription(0,32,0);
        let mut attributes: Array<VkVertexInputAttributeDescription,3> = array<Array<VkVertexInputAttributeDescription,3>>(
            VkVertexInputAttributeDescription(0,0,106,20),VkVertexInputAttributeDescription(1,0,106,8),
            VkVertexInputAttributeDescription(2,0,103,0));
        let mut input: VkPipelineVertexInputStateCreateInfo = zero<VkPipelineVertexInputStateCreateInfo>();
        input.sType = 19;
        input.vertexBindingDescriptionCount = 1;
        input.pVertexBindingDescriptions = as_raw(borrowed_ptr(&mut binding));
        input.vertexAttributeDescriptionCount = 3;
        input.pVertexAttributeDescriptions = data(&mut attributes);
        let mut assembly: VkPipelineInputAssemblyStateCreateInfo = zero<VkPipelineInputAssemblyStateCreateInfo>();
        assembly.sType = 20;
        assembly.topology = 3;
        let mut viewport_state: VkPipelineViewportStateCreateInfo = zero<VkPipelineViewportStateCreateInfo>();
        viewport_state.sType = 22;
        viewport_state.viewportCount = 1;
        viewport_state.pViewports = null<VkViewport>();
        viewport_state.scissorCount = 1;
        viewport_state.pScissors = null<VkRect2D>();
        let mut raster: VkPipelineRasterizationStateCreateInfo = zero<VkPipelineRasterizationStateCreateInfo>();
        raster.sType = 23;
        raster.lineWidth = 1.0;
        raster.cullMode = material.culling;
        raster.polygonMode = material.draw_mode;
        let mut samples: VkPipelineMultisampleStateCreateInfo = zero<VkPipelineMultisampleStateCreateInfo>();
        samples.sType = 24;
        samples.rasterizationSamples = 1;
        let mut depth: VkPipelineDepthStencilStateCreateInfo = zero<VkPipelineDepthStencilStateCreateInfo>();
        depth.sType = 25;
        if material.depth_test != 7 { depth.depthTestEnable = 1; }
        if material.depth_write { depth.depthWriteEnable = 1; }
        depth.depthCompareOp = material.depth_test;
        let mut blend_attachment: VkPipelineColorBlendAttachmentState = zero<VkPipelineColorBlendAttachmentState>();
        let blend_mode: Sr2Blend = sr2_material_blend(material.base,material.intermediate);
        blend_attachment.blendEnable = blend_mode.enabled;
        blend_attachment.srcColorBlendFactor = blend_mode.source_color;
        blend_attachment.dstColorBlendFactor = blend_mode.destination_color;
        blend_attachment.srcAlphaBlendFactor = blend_mode.source_alpha;
        blend_attachment.dstAlphaBlendFactor = blend_mode.destination_alpha;
        blend_attachment.colorWriteMask = 15;
        let mut blend: VkPipelineColorBlendStateCreateInfo = zero<VkPipelineColorBlendStateCreateInfo>();
        blend.sType = 26;
        blend.attachmentCount = 1;
        blend.pAttachments = as_raw(borrowed_ptr(&mut blend_attachment));
        let mut states: Array<U32,2> = array<Array<U32,2>>(U32(0),U32(1));
        let mut dynamic: VkPipelineDynamicStateCreateInfo = zero<VkPipelineDynamicStateCreateInfo>();
        dynamic.sType = 27;
        dynamic.dynamicStateCount = 2;
        dynamic.pDynamicStates = data(&mut states);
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
        info.pDynamicState = as_raw(borrowed_ptr(&mut dynamic));
        info.layout = renderer.core.layout;
        info.renderPass = renderer.core.render_pass;
        info.basePipelineIndex = -1;
        let index: USize = len(&renderer.pipelines);
        push(&mut renderer.pipelines,Sr2VkPipeline(0,key));
        let status: I32 = sr2_vkCreateGraphicsPipelines(renderer.core.loader, renderer.core.device, 0, 1,
            as_raw(borrowed_ptr(&mut info)), null<U8>(), as_raw(borrowed_ptr(&mut renderer.pipelines[index].pipeline)));
        if status != 0 {
            if renderer.pipelines[index].pipeline != 0 {
                sr2_vkDestroyPipeline(renderer.core.loader,renderer.core.device,renderer.pipelines[index].pipeline,null<U8>());
            }
            resize(&mut renderer.pipelines,index);
            return status;
        }
        return cast<I32>(index);
    }
    unsafe fn sr2_vk_find_binding(renderer: &mut Sr2VkRenderer, texture: U32, normal: U32,
        material: Sr2Material) -> I32 {
        let t: Sr2VkTextureSlot = renderer.textures[cast<USize>(texture)];
        let n: Sr2VkTextureSlot = renderer.textures[cast<USize>(normal)];
        let key: U32 = sr2_material_sampler_key(material);
        let mut slot: USize = len(&renderer.bindings);
        for index in 0..len(&renderer.bindings) {
            let item: Sr2VkBinding = renderer.bindings[index];
            if item.descriptor == 0 { slot = index; continue; }
            if item.key == key && item.texture == texture && item.texture_generation == t.generation
                && item.normal == normal && item.normal_generation == n.generation { return cast<I32>(index); }
        }
        if slot == len(&renderer.bindings) {
            if slot >= 4096 { return -10; }
            push(&mut renderer.bindings,zero<Sr2VkBinding>());
        }
        let value: &mut Sr2VkBinding = &mut renderer.bindings[slot];
        value.key = key;
        value.texture = texture;
        value.texture_generation = t.generation;
        value.normal = normal;
        value.normal_generation = n.generation;
        let mut images: Array<VkDescriptorImageInfo,2> = zero<Array<VkDescriptorImageInfo,2>>();
        let mut status: I32 = 0;
        for index in 0..USize(2) {
            let mut selected: Sr2VkTextureSlot = t;
            if index == 1 { selected = n; }
            let mut sampler: VkSamplerCreateInfo = zero<VkSamplerCreateInfo>();
            sampler.sType = 31;
            sampler.magFilter = material.filter_mag;
            sampler.minFilter = material.filter_min;
            sampler.mipmapMode = material.filter_min;
            sampler.addressModeU = sr2_material_address(material.wrap_u);
            sampler.addressModeV = sr2_material_address(material.wrap_v);
            sampler.addressModeW = 2;
            if material.mipmap { sampler.maxLod = cast<F32>(selected.levels - 1); }
            status = sr2_vkCreateSampler(renderer.core.loader,renderer.core.device,as_raw(borrowed_ptr(&mut sampler)),null<U8>(),as_raw(borrowed_ptr(&mut value.samplers[index])));
            if status != 0 { break; }
            images[index] = VkDescriptorImageInfo(value.samplers[index],selected.view,5);
        }
        if status == 0 {
            let mut allocation: VkDescriptorSetAllocateInfo = zero<VkDescriptorSetAllocateInfo>();
            allocation.sType = 34;
            allocation.descriptorPool = renderer.descriptor_pool;
            allocation.descriptorSetCount = 1;
            allocation.pSetLayouts = as_raw(borrowed_ptr(&mut renderer.descriptor_layout));
            status = sr2_vkAllocateDescriptorSets(renderer.core.loader,renderer.core.device,as_raw(borrowed_ptr(&mut allocation)),as_raw(borrowed_ptr(&mut value.descriptor)));
        }
        if status != 0 {
            sr2_vk_free_binding(renderer.core,renderer.descriptor_pool,value);
            return status;
        }
        let mut writes: Array<VkWriteDescriptorSet,2> = zero<Array<VkWriteDescriptorSet,2>>();
        for index in 0..USize(2) {
            writes[index].sType = 35;
            writes[index].dstSet = value.descriptor;
            writes[index].dstBinding = cast<U32>(index);
            writes[index].descriptorCount = 1;
            writes[index].descriptorType = 1;
            writes[index].pImageInfo = as_raw(borrowed_ptr(&mut images[index]));
        }
        sr2_vkUpdateDescriptorSets(renderer.core.loader,renderer.core.device,2,data(&mut writes),0,null<U8>());
        return cast<I32>(slot);
    }

    fn sr2_vk_mesh_index(renderer: &Sr2VkRenderer, owner: OpaqueHandle, reference: Sr2VkReference) -> I32 {
        if reference.owner != owner || cast<USize>(reference.index) >= len(&renderer.meshes) { return -3; }
        let slot: Sr2VkMeshSlot = renderer.meshes[cast<USize>(reference.index)];
        if slot.buffer == 0 || slot.generation == 0 || slot.generation != reference.generation { return -3; }
        return cast<I32>(reference.index);
    }
    fn sr2_vk_texture_index(renderer: &Sr2VkRenderer, owner: OpaqueHandle, reference: Sr2VkReference, default_index: U32) -> I32 {
        if reference.owner == zero<OpaqueHandle>() && reference.index == 0 && reference.generation == 0 {
            return cast<I32>(default_index);
        }
        if reference.owner != owner || cast<USize>(reference.index) >= len(&renderer.textures) { return -3; }
        let slot: Sr2VkTextureSlot = renderer.textures[cast<USize>(reference.index)];
        if slot.image == 0 || slot.generation == 0 || slot.generation != reference.generation { return -3; }
        return cast<I32>(reference.index);
    }

    unsafe fn sr2_vk_prepare(draw: Sr2VkDraw, view_projection: Sr2Matrix, width: U32, height: U32,
        output: &mut Sr2VkPrepared) -> Bool {
        if !sr2_material_valid(draw.material) { return false; }
        for index in 0..USize(16) {
            if !is_finite(draw.model.values[index]) || !is_finite(view_projection.values[index]) { return false; }
        }
        if draw.model.values[3] != 0.0 || draw.model.values[7] != 0.0
            || draw.model.values[11] != 0.0 || draw.model.values[15] != 1.0 { return false; }
        for column in 0..USize(4) {
            for row in 0..USize(4) {
                let result: F64 = view_projection.values[row] * draw.model.values[column*4]
                    + view_projection.values[row+4] * draw.model.values[column*4+1]
                    + view_projection.values[row+8] * draw.model.values[column*4+2]
                    + view_projection.values[row+12] * draw.model.values[column*4+3];
                if !is_finite(result) || sr2_abs(result) > 3.4028234663852886e38 { return false; }
                output.constants[column*4+row] = cast<F32>(result);
            }
        }
        let x: Sr2Vec3 = Sr2Vec3(draw.model.values[0],draw.model.values[1],draw.model.values[2]);
        let y: Sr2Vec3 = Sr2Vec3(draw.model.values[4],draw.model.values[5],draw.model.values[6]);
        let z: Sr2Vec3 = Sr2Vec3(draw.model.values[8],draw.model.values[9],draw.model.values[10]);
        let mut nx: Sr2Vec3 = sr2_vcross(y,z);
        let mut ny: Sr2Vec3 = sr2_vcross(z,x);
        let mut nz: Sr2Vec3 = sr2_vcross(x,y);
        let determinant: F64 = sr2_vdot(x,nx);
        if draw.material.lighting && (determinant == 0.0 || !is_finite(determinant)) { return false; }
        if determinant != 0.0 {
            nx = sr2_vscale(nx,1.0/determinant);
            ny = sr2_vscale(ny,1.0/determinant);
            nz = sr2_vscale(nz,1.0/determinant);
        }
        if draw.material.lighting && (!is_finite(nx.x) || !is_finite(nx.y) || !is_finite(nx.z)
            || !is_finite(ny.x) || !is_finite(ny.y) || !is_finite(ny.z)
            || !is_finite(nz.x) || !is_finite(nz.y) || !is_finite(nz.z)
            || sr2_abs(nx.x) > 3.4028234663852886e38 || sr2_abs(nx.y) > 3.4028234663852886e38
            || sr2_abs(nx.z) > 3.4028234663852886e38 || sr2_abs(ny.x) > 3.4028234663852886e38
            || sr2_abs(ny.y) > 3.4028234663852886e38 || sr2_abs(ny.z) > 3.4028234663852886e38
            || sr2_abs(nz.x) > 3.4028234663852886e38 || sr2_abs(nz.y) > 3.4028234663852886e38
            || sr2_abs(nz.z) > 3.4028234663852886e38) { return false; }
        output.constants[16] = cast<F32>(nx.x);
        output.constants[17] = cast<F32>(nx.y);
        output.constants[18] = cast<F32>(nx.z);
        output.constants[20] = cast<F32>(ny.x);
        output.constants[21] = cast<F32>(ny.y);
        output.constants[22] = cast<F32>(ny.z);
        output.constants[24] = cast<F32>(nz.x);
        output.constants[25] = cast<F32>(nz.y);
        output.constants[26] = cast<F32>(nz.z);
        let mut flags: U32 = 0;
        if draw.material.lighting { flags = flags | 1; }
        if sr2_material_blend(draw.material.base,draw.material.intermediate).alpha_test { flags = flags | 2; }
        if draw.normal_map.generation != 0 { flags = flags | 4; }
        if draw.material.normalize_normals { flags = flags | 8; }
        output.constants[19] = cast<F32>(flags);
        output.constants[28] = draw.material.diffuse.r;
        output.constants[29] = draw.material.diffuse.g;
        output.constants[30] = draw.material.diffuse.b;
        output.constants[31] = draw.material.diffuse.a;
        output.visible = true;
        output.scissor = VkRect2D(VkOffset2D(0,0),VkExtent2D(width,height));
        if draw.clip {
            let mut x0: I64 = cast<I64>(draw.clip_x);
            let mut y0: I64 = cast<I64>(draw.clip_y);
            let mut x1: I64 = x0 + cast<I64>(draw.clip_width);
            let mut y1: I64 = y0 + cast<I64>(draw.clip_height);
            if x0 < 0 { x0 = 0; }
            if y0 < 0 { y0 = 0; }
            if x1 > cast<I64>(width) { x1 = cast<I64>(width); }
            if y1 > cast<I64>(height) { y1 = cast<I64>(height); }
            if x1 <= x0 || y1 <= y0 { output.visible = false; }
            else { output.scissor = VkRect2D(VkOffset2D(cast<I32>(x0),cast<I32>(y0)),VkExtent2D(cast<U32>(x1-x0),cast<U32>(y1-y0))); }
        }
        return true;
    }

    fn sr2_vk_float_word(value: F32) -> U32 {
        let mut bytes: Array<U8,4> = zero<Array<U8,4>>();
        write_le<F32>(&mut bytes,0,value);
        return read_le<U32>(&bytes,0);
    }

    unsafe fn sr2_vk_frame_draw(renderer: &mut Sr2VkRenderer, instance: OpaqueHandle,
        view_projection: Sr2Matrix, commands: Ptr<Sr2VkDraw>, count: USize,
        clear_color: Sr2Color, pixels: Ptr<U8>, capacity: USize) -> I32 {
        if renderer.poisoned { return -4; }
        if count > 65536 || (count != 0 && commands == null<Sr2VkDraw>()) || pixels == null<U8>()
            || capacity < cast<USize>(renderer.width) * cast<USize>(renderer.height) * 4
            || !is_finite(clear_color.r) || !is_finite(clear_color.g)
            || !is_finite(clear_color.b) || !is_finite(clear_color.a) { return -3; }
        let draws: ForeignBuffer<Sr2VkDraw> = foreign(commands,count);
        let mut prepared: Buffer<Sr2VkPrepared> = buffer<Sr2VkPrepared>(count);
        for index in 0..count {
            let draw: Sr2VkDraw = draws[index];
            if sr2_vk_mesh_index(renderer,instance,draw.mesh) < 0
                || sr2_vk_texture_index(renderer,instance,draw.texture,0) < 0
                || sr2_vk_texture_index(renderer,instance,draw.normal_map,1) < 0 { return -3; }
            let width: U32 = renderer.width;
            let height: U32 = renderer.height;
            if !sr2_vk_prepare(draw,view_projection,width,height,&mut prepared[index]) { return -3; }
        }
        for index in 0..count {
            if !prepared[index].visible { continue; }
            let draw: Sr2VkDraw = draws[index];
            let pipeline: I32 = sr2_vk_find_pipeline(renderer,draw.material);
            if pipeline < 0 { return pipeline; }
            let texture: I32 = sr2_vk_texture_index(renderer,instance,draw.texture,0);
            let normal: I32 = sr2_vk_texture_index(renderer,instance,draw.normal_map,1);
            let binding: I32 = sr2_vk_find_binding(renderer,cast<U32>(texture),cast<U32>(normal),draw.material);
            if binding < 0 { return binding; }
            let mesh: Sr2VkMeshSlot = renderer.meshes[cast<USize>(draw.mesh.index)];
            prepared[index].pipeline = renderer.pipelines[cast<USize>(pipeline)].pipeline;
            prepared[index].descriptor = renderer.bindings[cast<USize>(binding)].descriptor;
            prepared[index].geometry = mesh.buffer;
            prepared[index].index_offset = mesh.vertex_bytes;
            prepared[index].index_count = mesh.index_count;
        }
        let mut status: I32 = sr2_vk_begin(renderer);
        if status != 0 { return status; }
        let mut clear: Array<VkClearValue,2> = zero<Array<VkClearValue,2>>();
        clear[0].words = array<Array<U32,4>>(sr2_vk_float_word(clear_color.r),sr2_vk_float_word(clear_color.g),
            sr2_vk_float_word(clear_color.b),sr2_vk_float_word(clear_color.a));
        clear[1].words[0] = 1065353216;
        let mut pass: VkRenderPassBeginInfo = zero<VkRenderPassBeginInfo>();
        pass.sType = 43;
        pass.renderPass = renderer.core.render_pass;
        pass.framebuffer = renderer.core.framebuffer;
        pass.renderArea = VkRect2D(VkOffset2D(0,0),VkExtent2D(renderer.width,renderer.height));
        pass.clearValueCount = 2;
        pass.pClearValues = data(&mut clear);
        sr2_vkCmdBeginRenderPass(renderer.core.loader,renderer.core.command,as_raw(borrowed_ptr(&mut pass)),0);
        let mut viewport: VkViewport = VkViewport(0.0,0.0,cast<F32>(renderer.width),cast<F32>(renderer.height),0.0,1.0);
        sr2_vkCmdSetViewport(renderer.core.loader,renderer.core.command,0,1,as_raw(borrowed_ptr(&mut viewport)));
        let mut offset: U64 = 0;
        for index in 0..count {
            let item: &mut Sr2VkPrepared = &mut prepared[index];
            if !item.visible { continue; }
            sr2_vkCmdSetScissor(renderer.core.loader,renderer.core.command,0,1,as_raw(borrowed_ptr(&mut item.scissor)));
            sr2_vkCmdBindPipeline(renderer.core.loader,renderer.core.command,0,item.pipeline);
            sr2_vkCmdBindDescriptorSets(renderer.core.loader,renderer.core.command,0,renderer.core.layout,0,1,
                as_raw(borrowed_ptr(&mut item.descriptor)),0,null<U32>());
            sr2_vkCmdBindVertexBuffers(renderer.core.loader,renderer.core.command,0,1,as_raw(borrowed_ptr(&mut item.geometry)),as_raw(borrowed_ptr(&mut offset)));
            sr2_vkCmdBindIndexBuffer(renderer.core.loader,renderer.core.command,item.geometry,item.index_offset,0);
            sr2_vkCmdPushConstants(renderer.core.loader,renderer.core.command,renderer.core.layout,17,0,128,
                handle_ptr<U8>(handle(data(&mut item.constants))));
            sr2_vkCmdDrawIndexed(renderer.core.loader,renderer.core.command,item.index_count,1,0,0,0);
        }
        sr2_vkCmdEndRenderPass(renderer.core.loader,renderer.core.command);
        let mut copy: VkBufferImageCopy = zero<VkBufferImageCopy>();
        copy.imageSubresource = VkImageSubresourceLayers(1,0,0,1);
        copy.imageExtent = VkExtent3D(renderer.width,renderer.height,1);
        sr2_vkCmdCopyImageToBuffer(renderer.core.loader,renderer.core.command,renderer.core.color_image,6,renderer.core.readback,1,as_raw(borrowed_ptr(&mut copy)));
        let bytes: U64 = cast<U64>(renderer.width) * cast<U64>(renderer.height) * 4;
        let mut barrier: VkBufferMemoryBarrier = zero<VkBufferMemoryBarrier>();
        barrier.sType = 44;
        barrier.srcAccessMask = 4096;
        barrier.dstAccessMask = 8192;
        barrier.srcQueueFamilyIndex = 4294967295;
        barrier.dstQueueFamilyIndex = 4294967295;
        barrier.buffer = renderer.core.readback;
        barrier.size = bytes;
        sr2_vkCmdPipelineBarrier(renderer.core.loader,renderer.core.command,4096,16384,0,
            0,null<U8>(),1,as_raw(borrowed_ptr(&mut barrier)),0,null<VkImageMemoryBarrier>());
        status = sr2_vk_submit(renderer);
        if status != 0 { return status; }
        let mut mapped: Ptr<U8> = null<U8>();
        status = sr2_vkMapMemory(renderer.core.loader,renderer.core.device,renderer.core.readback_memory,0,bytes,0,as_raw(borrowed_ptr(&mut mapped)));
        if status != 0 { return status; }
        {
            let source: ForeignBuffer<U8> = foreign(mapped,cast<USize>(bytes));
            let mut destination: ForeignBuffer<U8> = foreign(pixels,capacity);
            for index in 0..cast<USize>(bytes) { destination[index] = source[index]; }
        }
        sr2_vkUnmapMemory(renderer.core.loader,renderer.core.device,renderer.core.readback_memory);
        renderer.frames = renderer.frames + 1;
        return 0;
    }

    export fn sr2_vk_draw_default(mesh: Sr2VkReference, texture: Sr2VkReference, model: Sr2Matrix) -> Sr2VkDraw {
        return Sr2VkDraw(mesh,texture,zero<Sr2VkReference>(),sr2_material_default(),model,false,0,0,0,0);
    }

    export unsafe fn sr2_vk_open(width: U32, height: U32) -> Sr2VkOpened {
        if width == 0 || width > 4096 || height == 0 || height > 4096 { return Sr2VkOpened(zero<OpaqueHandle>(),-3); }
        let mut owner: Resource<Sr2VkRenderer,sr2_vk_renderer_release> = resource(zero<Sr2VkRenderer>());
        {
            let renderer: &mut Sr2VkRenderer = resource_get_mut(&mut owner);
            let mut status: I32 = sr2_vk_device(&mut renderer.core);
            if status != 0 { return Sr2VkOpened(zero<OpaqueHandle>(),status); }
            status = sr2_vk_commands(&mut renderer.core);
            if status != 0 { return Sr2VkOpened(zero<OpaqueHandle>(),status); }
            status = sr2_vk_target(renderer,width,height);
            if status != 0 { return Sr2VkOpened(zero<OpaqueHandle>(),status); }
            status = sr2_vk_descriptors(renderer);
            if status != 0 { return Sr2VkOpened(zero<OpaqueHandle>(),status); }
            let mut pixel: Array<U8,4> = array<Array<U8,4>>(U8(255),U8(255),U8(255),U8(255));
            let mut uploaded: Sr2VkUploaded = sr2_vk_texture_store(renderer,data(&mut pixel),4,1,1,false);
            if uploaded.status != 0 { return Sr2VkOpened(zero<OpaqueHandle>(),uploaded.status); }
            pixel = array<Array<U8,4>>(U8(128),U8(128),U8(255),U8(255));
            uploaded = sr2_vk_texture_store(renderer,data(&mut pixel),4,1,1,false);
            if uploaded.status != 0 { return Sr2VkOpened(zero<OpaqueHandle>(),uploaded.status); }
        }
        let bound: ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>> = thread_bind(move owner);
        let allocated: Box<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            box<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(move bound);
        return Sr2VkOpened(handle(into_raw(move allocated)),0);
    }

    export unsafe fn sr2_vk_close(instance: OpaqueHandle) -> Unit {
        if !sr2_vk_present(instance) { return; }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        { let checked: &Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get(&*pointer); }
        let owner: Box<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> = from_raw(pointer);
    }

    export unsafe fn sr2_vk_mesh_upload(instance: OpaqueHandle, vertices: Ptr<Sr2Vertex>, vertex_count: USize,
        faces: Ptr<Sr2Face>, face_count: USize) -> Sr2VkUploaded {
        if !sr2_vk_present(instance) { return Sr2VkUploaded(zero<Sr2VkReference>(),-3); }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        let owner: &mut Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get_mut(&mut *pointer);
        let renderer: &mut Sr2VkRenderer = resource_get_mut(owner);
        let mut result: Sr2VkUploaded = sr2_vk_mesh_store(renderer,vertices,vertex_count,faces,face_count);
        if result.status == 0 { result.reference.owner = instance; }
        return result;
    }

    export unsafe fn sr2_vk_texture_upload(instance: OpaqueHandle, texels: Ptr<U8>, bytes: USize,
        width: U32, height: U32, mipmap: Bool) -> Sr2VkUploaded {
        if !sr2_vk_present(instance) { return Sr2VkUploaded(zero<Sr2VkReference>(),-3); }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        let owner: &mut Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get_mut(&mut *pointer);
        let renderer: &mut Sr2VkRenderer = resource_get_mut(owner);
        let mut result: Sr2VkUploaded = sr2_vk_texture_store(renderer,texels,bytes,width,height,mipmap);
        if result.status == 0 { result.reference.owner = instance; }
        return result;
    }

    export unsafe fn sr2_vk_mesh_remove(instance: OpaqueHandle, reference: Sr2VkReference) -> I32 {
        if !sr2_vk_present(instance) { return -3; }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        let owner: &mut Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get_mut(&mut *pointer);
        let renderer: &mut Sr2VkRenderer = resource_get_mut(owner);
        let index: I32 = sr2_vk_mesh_index(renderer,instance,reference);
        if index < 0 { return index; }
        if renderer.poisoned { sr2_vkDeviceWaitIdle(renderer.core.loader,renderer.core.device); }
        sr2_vk_free_mesh(renderer.core,&mut renderer.meshes[cast<USize>(index)]);
        renderer.meshes[cast<USize>(index)].generation = wrapping_add(reference.generation,U32(1));
        return 0;
    }

    export unsafe fn sr2_vk_texture_remove(instance: OpaqueHandle, reference: Sr2VkReference) -> I32 {
        if !sr2_vk_present(instance) { return -3; }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        let owner: &mut Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get_mut(&mut *pointer);
        let renderer: &mut Sr2VkRenderer = resource_get_mut(owner);
        let index: I32 = sr2_vk_texture_index(renderer,instance,reference,0);
        if index < 2 { return -3; }
        if renderer.poisoned { sr2_vkDeviceWaitIdle(renderer.core.loader,renderer.core.device); }
        for binding in 0..len(&renderer.bindings) {
            let item: Sr2VkBinding = renderer.bindings[binding];
            if item.descriptor != 0 && (item.texture == cast<U32>(index) || item.normal == cast<U32>(index)) {
                sr2_vk_free_binding(renderer.core,renderer.descriptor_pool,&mut renderer.bindings[binding]);
            }
        }
        sr2_vk_free_texture(renderer.core,&mut renderer.textures[cast<USize>(index)]);
        renderer.textures[cast<USize>(index)].generation = wrapping_add(reference.generation,U32(1));
        return 0;
    }

    export unsafe fn sr2_vk_resize(instance: OpaqueHandle, width: U32, height: U32) -> I32 {
        if !sr2_vk_present(instance) { return -3; }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        let owner: &mut Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get_mut(&mut *pointer);
        let renderer: &mut Sr2VkRenderer = resource_get_mut(owner);
        if renderer.poisoned { return -4; }
        if width == renderer.width && height == renderer.height { return 0; }
        return sr2_vk_target(renderer,width,height);
    }

    export unsafe fn sr2_vk_frame(instance: OpaqueHandle, view_projection: Sr2Matrix, commands: Ptr<Sr2VkDraw>, count: USize,
        clear: Sr2Color, pixels: Ptr<U8>, capacity: USize) -> I32 {
        if !sr2_vk_present(instance) { return -3; }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        let owner: &mut Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get_mut(&mut *pointer);
        let renderer: &mut Sr2VkRenderer = resource_get_mut(owner);
        return sr2_vk_frame_draw(renderer,instance,view_projection,commands,count,clear,pixels,capacity);
    }

    export unsafe fn sr2_vk_stats(instance: OpaqueHandle) -> Sr2VkStats {
        if !sr2_vk_present(instance) { return zero<Sr2VkStats>(); }
        let pointer: Ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>> =
            handle_ptr<ThreadBound<Resource<Sr2VkRenderer,sr2_vk_renderer_release>>>(instance);
        let owner: &Resource<Sr2VkRenderer,sr2_vk_renderer_release> = thread_get(&*pointer);
        let renderer: &Sr2VkRenderer = resource_get(owner);
        let mut stats: Sr2VkStats = Sr2VkStats(renderer.width,renderer.height,0,0,0,cast<U32>(len(&renderer.pipelines)),renderer.frames);
        for index in 0..len(&renderer.meshes) { if renderer.meshes[index].buffer != 0 { stats.meshes = stats.meshes + 1; } }
        for index in 0..len(&renderer.textures) { if renderer.textures[index].image != 0 { stats.textures = stats.textures + 1; } }
        for index in 0..len(&renderer.bindings) { if renderer.bindings[index].descriptor != 0 { stats.bindings = stats.bindings + 1; } }
        return stats;
    }

    export unsafe fn sr2_vk_image_upload(instance: OpaqueHandle, pixels: Ptr<U8>, bytes: USize,
        width: U32, height: U32, format: U32, mipmap: Bool) -> Sr2VkUploaded {
        if !sr2_vk_present(instance) || width == 0 || width > 4096 || height == 0 || height > 4096 {
            return Sr2VkUploaded(zero<Sr2VkReference>(),-3);
        }
        let count: USize = cast<USize>(width) * cast<USize>(height) * 4;
        let mut converted: Buffer<U8> = buffer<U8>(count);
        if !sr2_image_to_rgba(pixels,bytes,width,height,format,data(&mut converted),count) {
            return Sr2VkUploaded(zero<Sr2VkReference>(),-3);
        }
        return sr2_vk_texture_upload(instance,data(&mut converted),count,width,height,mipmap);
    }
}
