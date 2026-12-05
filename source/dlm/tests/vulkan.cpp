#include "../bridge.h"
#include "mesh.h"
#include <algorithm>
#include <cassert>
#include <cstdio>
#include <memory>
#include <vector>

Mesh* generateSphereMesh(unsigned, unsigned);

static unsigned colored(const std::vector<uint8_t>& image) {
	unsigned count = 0;
	for(size_t i = 0; i < image.size(); i += 4) {
		assert(image[i+3] == 255);
		if(image[i] || image[i+1] || image[i+2]) ++count;
	}
	return count;
}

void test_vulkan(bool render) {
	dn_r_Sr2Matrix matrix = {};
	std::vector<uint8_t> untouched(64,0xa5);
	assert(sr2_vk_render_mesh(nullptr,0,nullptr,0,4,4,matrix,untouched.data(),untouched.size()) != 0);
	assert(untouched == std::vector<uint8_t>(64,0xa5));
	std::unique_ptr<Mesh> mesh(generateSphereMesh(32,64));
	auto* vertices = reinterpret_cast<dn_r_Sr2Vertex*>(mesh->vertices.data());
	auto* faces = reinterpret_cast<dn_r_Sr2Face*>(mesh->faces.data());
	const unsigned short original = mesh->faces[0].a;
	mesh->faces[0].a = 65535;
	assert(sr2_vk_render_mesh(vertices,mesh->vertices.size(),faces,mesh->faces.size(),4,4,matrix,untouched.data(),untouched.size()) != 0);
	mesh->faces[0].a = original;
	assert(untouched == std::vector<uint8_t>(64,0xa5));
	sr2_dlm_check();
	if(!render) return;
	const unsigned width = 256, height = 256;
	std::vector<uint8_t> image(width*height*4), reversed(image.size()), clipped(image.size());
	auto camera = sr2_camera_create();
	sr2_camera_radius(&camera,3.0);
	sr2_camera_constraints(&camera,0.1,100.0,60.0,1.0,width,height);
	matrix = sr2_camera_matrix(&camera,true);
	int status = sr2_vk_render_mesh(vertices,mesh->vertices.size(),faces,mesh->faces.size(),width,height,matrix,image.data(),image.size());
	if(status) std::fprintf(stderr,"DLM Vulkan mesh render failed with VkResult %d\n",status);
	assert(status == 0);
	assert(colored(image) > width*height/4 && colored(image) < width*height/2);
	assert(image[0] == 0 && image[1] == 0 && image[2] == 0);
	std::reverse(mesh->faces.begin(),mesh->faces.end());
	status = sr2_vk_render_mesh(vertices,mesh->vertices.size(),faces,mesh->faces.size(),width,height,matrix,reversed.data(),reversed.size());
	assert(status == 0);
	assert(image == reversed);
	sr2_camera_constraints(&camera,0.1,1.0,60.0,1.0,width,height);
	matrix = sr2_camera_matrix(&camera,true);
	status = sr2_vk_render_mesh(vertices,mesh->vertices.size(),faces,mesh->faces.size(),width,height,matrix,clipped.data(),clipped.size());
	assert(status == 0 && colored(clipped) == 0);
	sr2_dlm_check();
	std::puts("Star Ruler 2 DLM: Vulkan indexed drawing, depth ordering, clipping and GPU readback verified");
}
