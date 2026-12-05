#pragma once

#ifdef SR2_DLM
#include "../dlm/bridge.h"
#include "render/camera.h"
#include "render/render_state.h"
#include "image.h"
#include "mesh.h"
#include <cstring>
#include <vector>

namespace render {

class DlmVulkanRenderer {
	void* instance;
	int status;

public:
	DlmVulkanRenderer(unsigned width, unsigned height) : instance(nullptr), status(0) {
		sr2_dlm_enter();
		auto opened = sr2_vk_open(width,height);
		sr2_dlm_check();
		instance = opened.f_instance;
		status = opened.f_status;
	}

	DlmVulkanRenderer(const DlmVulkanRenderer&) = delete;
	DlmVulkanRenderer& operator=(const DlmVulkanRenderer&) = delete;

	~DlmVulkanRenderer() {
		sr2_dlm_enter();
		sr2_vk_close(instance);
		sr2_dlm_check();
	}

	bool valid() const { return instance != nullptr; }
	int lastStatus() const { return status; }

	dn_r_Sr2VkReference upload(const Mesh& mesh) {
		sr2_dlm_enter();
		auto result = sr2_vk_mesh_upload(instance,
			reinterpret_cast<dn_r_Sr2Vertex*>(const_cast<Vertex*>(mesh.vertices.data())),mesh.vertices.size(),
			reinterpret_cast<dn_r_Sr2Face*>(const_cast<Mesh::Face*>(mesh.faces.data())),mesh.faces.size());
		sr2_dlm_check();
		status = result.f_status;
		return result.f_reference;
	}

	dn_r_Sr2VkReference upload(const Image& image, bool mipmap = true) {
		if(image.width == 0 || image.height == 0 || !image.grey || image.format < FMT_Grey || image.format >= FMT_INVALID) {
			status = -3;
			return dn_r_Sr2VkReference{};
		}
		sr2_dlm_enter();
		auto result = sr2_vk_image_upload(instance,image.grey,
			size_t(image.width)*image.height*ColorDepths[image.format],image.width,image.height,image.format,mipmap);
		sr2_dlm_check();
		status = result.f_status;
		return result.f_reference;
	}

	static dn_r_Sr2Matrix normalization(const Mesh& mesh) {
		sr2_dlm_enter();
		auto result = sr2_mesh_normalization(reinterpret_cast<dn_r_Sr2Vertex*>(const_cast<Vertex*>(mesh.vertices.data())),mesh.vertices.size());
		sr2_dlm_check();
		return result;
	}

	static dn_r_Sr2Material material(const RenderState& state, bool intermediate = false) {
		dn_r_Sr2Material result = {};
		result.f_culling = state.culling;
		result.f_depth_test = state.depthTest;
		result.f_base = state.baseMat;
		result.f_draw_mode = state.drawMode;
		result.f_depth_write = state.depthWrite;
		result.f_lighting = state.lighting;
		result.f_normalize_normals = state.normalizeNormals;
		result.f_intermediate = intermediate;
		result.f_wrap_u = state.wrapHorizontal;
		result.f_wrap_v = state.wrapVertical;
		result.f_filter_min = state.filterMin;
		result.f_filter_mag = state.filterMag;
		result.f_mipmap = state.mipmap;
		result.f_diffuse = dn_r_Sr2Color{state.diffuse.r,state.diffuse.g,state.diffuse.b,state.diffuse.a};
		return result;
	}

	bool removeMesh(dn_r_Sr2VkReference reference) {
		sr2_dlm_enter();
		status = sr2_vk_mesh_remove(instance,reference);
		sr2_dlm_check();
		return status == 0;
	}

	bool removeTexture(dn_r_Sr2VkReference reference) {
		sr2_dlm_enter();
		status = sr2_vk_texture_remove(instance,reference);
		sr2_dlm_check();
		return status == 0;
	}

	bool resize(unsigned width, unsigned height) {
		sr2_dlm_enter();
		status = sr2_vk_resize(instance,width,height);
		sr2_dlm_check();
		return status == 0;
	}

	dn_r_Sr2VkStats statistics() const {
		sr2_dlm_enter();
		auto result = sr2_vk_stats(instance);
		sr2_dlm_check();
		return result;
	}

	bool render(const Camera& camera, std::vector<dn_r_Sr2VkDraw>& draws, Image& image, Colorf clear = Colorf(0,0,0,1)) {
		if(!valid()) return false;
		auto size = statistics();
		image.resize(size.f_width,size.f_height,FMT_RGBA);
		sr2_dlm_enter();
		status = sr2_vk_frame(instance,camera.getViewProjection(true),draws.data(),draws.size(),
			dn_r_Sr2Color{clear.r,clear.g,clear.b,clear.a},reinterpret_cast<uint8_t*>(image.rgba),
			size_t(size.f_width)*size.f_height*4);
		sr2_dlm_check();
		return status == 0;
	}
};

}
#endif
