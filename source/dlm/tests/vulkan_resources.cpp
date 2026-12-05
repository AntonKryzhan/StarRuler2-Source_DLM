#include "../bridge.h"
#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdio>
#include <thread>
#include <vector>

static dn_r_Sr2Matrix identity() {
	dn_r_Sr2Matrix matrix = {};
	for(unsigned i = 0; i < 16; i += 5) matrix.f_values.data[i] = 1.0;
	return matrix;
}

static void check(int status) {
	if(status) std::fprintf(stderr,"DLM persistent Vulkan failure %d\n",status);
	assert(status == 0);
	sr2_dlm_check();
}

static dn_r_Sr2VkReference texture(void* instance, uint8_t r, uint8_t g, uint8_t b, uint8_t a) {
	uint8_t pixel[] = {r,g,b,a};
	auto result = sr2_vk_texture_upload(instance,pixel,4,1,1,true);
	check(result.f_status);
	return result.f_reference;
}

static unsigned component(const std::vector<uint8_t>& image, unsigned width, unsigned x, unsigned y, unsigned channel) {
	return image[(y*width+x)*4+channel];
}

static void center(const std::vector<uint8_t>& image, unsigned width, unsigned height,
	int r, int g, int b, int a) {
	const int expected[] = {r,g,b,a};
	for(unsigned channel = 0; channel < 4; ++channel)
		assert(std::abs(int(component(image,width,width/2,height/2,channel))-expected[channel]) <= 1);
}

void test_vulkan_resources(bool render) {
	assert(sr2_vk_open(0,64).f_status != 0);
	assert(sr2_vk_mesh_upload(nullptr,nullptr,0,nullptr,0).f_status != 0);
	sr2_vk_close(nullptr);
	if(!render) return;
	const auto allocations = dlm_native_live_allocations();
	auto opened = sr2_vk_open(64,64);
	check(opened.f_status);
	void* instance = opened.f_instance;
	assert(instance);
	dn_r_Sr2Vertex vertices[] = {{0,0,0,0,1,-1,-1,0.5f},{1,0,0,0,1,1,-1,0.5f},
		{1,1,0,0,1,1,1,0.5f},{0,1,0,0,1,-1,1,0.5f}};
	dn_r_Sr2Face faces[] = {{0,1,2},{2,3,0}};
	auto mesh = sr2_vk_mesh_upload(instance,vertices,4,faces,2);
	check(mesh.f_status);
	uint8_t pixels[] = {255,0,0,255,0,255,0,255,0,0,255,255,255,255,255,255};
	auto checker = sr2_vk_texture_upload(instance,pixels,sizeof(pixels),2,2,true);
	check(checker.f_status);
	auto draw = sr2_vk_draw_default(mesh.f_reference,checker.f_reference,identity());
	draw.f_material.f_culling = 0;
	draw.f_material.f_depth_test = 7;
	draw.f_material.f_lighting = false;
	draw.f_material.f_filter_min = 0;
	draw.f_material.f_filter_mag = 0;
	draw.f_material.f_wrap_u = 2;
	draw.f_material.f_wrap_v = 2;
	const dn_r_Sr2Color black = {0,0,0,1};
	std::vector<uint8_t> image(64*64*4), previous;
	for(unsigned frame = 0; frame < 4; ++frame) {
		check(sr2_vk_frame(instance,identity(),&draw,1,black,image.data(),image.size()));
		if(frame) assert(image == previous);
		previous = image;
	}
	assert(component(image,64,16,16,0) == 255 && component(image,64,16,16,1) == 0);
	assert(component(image,64,48,16,1) == 255 && component(image,64,48,16,0) == 0);
	assert(component(image,64,16,48,2) == 255 && component(image,64,16,48,0) == 0);
	assert(component(image,64,48,48,0) == 255 && component(image,64,48,48,1) == 255);
	auto stats = sr2_vk_stats(instance);
	assert(stats.f_frames == 4 && stats.f_meshes == 1 && stats.f_textures == 3);
	assert(stats.f_bindings == 1 && stats.f_pipelines == 1);
	std::vector<uint8_t> clearImage(64*64*4,0);
	for(size_t i = 3; i < clearImage.size(); i += 4) clearImage[i] = 255;
	bool culled[2] = {};
	for(unsigned culling = 1; culling <= 3; ++culling) {
		auto selected = draw;
		selected.f_material.f_culling = culling;
		check(sr2_vk_frame(instance,identity(),&selected,1,black,image.data(),image.size()));
		if(culling <= 2) culled[culling-1] = image == clearImage;
		else assert(image == clearImage);
	}
	assert(culled[0] != culled[1]);
	dn_r_Sr2Vertex tiledVertices[4];
	std::copy(vertices,vertices+4,tiledVertices);
	for(auto& vertex : tiledVertices) vertex.f_u *= 2.f;
	auto tiledMesh = sr2_vk_mesh_upload(instance,tiledVertices,4,faces,2);
	check(tiledMesh.f_status);
	auto tiled = draw;
	tiled.f_mesh = tiledMesh.f_reference;
	for(unsigned wrap = 0; wrap < 4; ++wrap) {
		tiled.f_material.f_wrap_u = wrap;
		check(sr2_vk_frame(instance,identity(),&tiled,1,black,image.data(),image.size()));
		if(wrap == 0) assert(component(image,64,40,16,0) == 255 && component(image,64,40,16,1) == 0);
		if(wrap == 1) assert(component(image,64,40,16,0) == 0 && component(image,64,40,16,3) == 0);
		if(wrap >= 2) assert(component(image,64,40,16,0) == 0 && component(image,64,40,16,1) == 255);
	}
	std::vector<uint8_t> tinyChecker(64*64*4);
	for(unsigned y = 0; y < 64; ++y) for(unsigned x = 0; x < 64; ++x) {
		tinyChecker[(y*64+x)*4] = ((x+y)&1) ? 255 : 0;
		tinyChecker[(y*64+x)*4+1] = ((x+y)&1) ? 0 : 255;
		tinyChecker[(y*64+x)*4+3] = 255;
	}
	auto mipTexture = sr2_vk_texture_upload(instance,tinyChecker.data(),tinyChecker.size(),64,64,true);
	check(mipTexture.f_status);
	auto minified = draw;
	minified.f_texture = mipTexture.f_reference;
	minified.f_model.f_values.data[0] = 0.125;
	minified.f_model.f_values.data[5] = 0.125;
	check(sr2_vk_frame(instance,identity(),&minified,1,black,image.data(),image.size()));
	center(image,64,64,128,128,0,255);
	minified.f_material.f_mipmap = false;
	check(sr2_vk_frame(instance,identity(),&minified,1,black,image.data(),image.size()));
	assert(component(image,64,32,32,0) == 0 || component(image,64,32,32,0) == 255);
	auto green = texture(instance,0,255,0,128);
	auto transparent = texture(instance,0,255,0,0);
	auto normal = texture(instance,0,128,255,255);
	auto background = draw;
	background.f_texture = dn_r_Sr2VkReference{};
	background.f_material.f_diffuse = dn_r_Sr2Color{1,0,0,1};
	auto foreground = draw;
	foreground.f_texture = green;
	const int blend[][4] = {{0,255,0,128},{255,255,0,128},{127,128,0,191},{127,128,0,191},{127,255,0,255}};
	for(unsigned mode = 0; mode < 5; ++mode) {
		foreground.f_material.f_base = mode;
		dn_r_Sr2VkDraw pair[] = {background,foreground};
		check(sr2_vk_frame(instance,identity(),pair,2,black,image.data(),image.size()));
		center(image,64,64,blend[mode][0],blend[mode][1],blend[mode][2],blend[mode][3]);
	}
	foreground.f_material.f_base = 2;
	foreground.f_material.f_intermediate = true;
	dn_r_Sr2VkDraw pair[] = {background,foreground};
	check(sr2_vk_frame(instance,identity(),pair,2,black,image.data(),image.size()));
	center(image,64,64,127,128,0,255);
	foreground.f_material.f_intermediate = false;
	foreground.f_texture = transparent;
	foreground.f_material.f_depth_test = 1;
	foreground.f_model.f_values.data[14] = -0.25;
	background.f_material.f_depth_test = 1;
	auto blue = background;
	blue.f_material.f_diffuse = dn_r_Sr2Color{0,0,1,1};
	blue.f_model.f_values.data[14] = -0.1;
	dn_r_Sr2VkDraw layers[] = {background,foreground,blue};
	check(sr2_vk_frame(instance,identity(),layers,3,black,image.data(),image.size()));
	center(image,64,64,0,0,255,255);
	auto lit = draw;
	lit.f_texture = dn_r_Sr2VkReference{};
	lit.f_material.f_lighting = true;
	lit.f_material.f_normalize_normals = true;
	check(sr2_vk_frame(instance,identity(),&lit,1,black,image.data(),image.size()));
	const auto flat = image;
	lit.f_normal_map = normal;
	check(sr2_vk_frame(instance,identity(),&lit,1,black,image.data(),image.size()));
	assert(image != flat && component(image,64,32,32,0) > component(flat,64,32,32,0));
	auto clipped = draw;
	clipped.f_clip = true;
	clipped.f_clip_x = -4;
	clipped.f_clip_y = 5;
	clipped.f_clip_width = 20;
	clipped.f_clip_height = 20;
	check(sr2_vk_frame(instance,identity(),&clipped,1,black,image.data(),image.size()));
	unsigned active = 0;
	for(unsigned y = 0; y < 64; ++y) for(unsigned x = 0; x < 64; ++x) {
		if(component(image,64,x,y,0) || component(image,64,x,y,1) || component(image,64,x,y,2)) {
			assert(x < 16 && y >= 5 && y < 25);
			++active;
		}
	}
	assert(active == 16*20);
	check(sr2_vk_resize(instance,96,48));
	std::vector<uint8_t> resized(96*48*4);
	check(sr2_vk_frame(instance,identity(),&draw,1,black,resized.data(),resized.size()));
	assert(component(resized,96,24,12,0) == 255 && component(resized,96,72,12,1) == 255);
	assert(sr2_vk_resize(instance,0,32) != 0);
	stats = sr2_vk_stats(instance);
	assert(stats.f_width == 96 && stats.f_height == 48);
	bool affinity = false;
	std::thread other([&] {
		sr2_dlm_enter();
		sr2_vk_stats(instance);
		affinity = dlm_native_last_error() != nullptr;
		dlm_native_clear_error();
	});
	other.join();
	assert(affinity);
	std::fill(resized.begin(),resized.end(),0xa5);
	auto foreign = draw;
	foreign.f_mesh.f_owner = nullptr;
	assert(sr2_vk_frame(instance,identity(),&foreign,1,black,resized.data(),resized.size()) != 0);
	check(sr2_vk_mesh_remove(instance,mesh.f_reference));
	auto replacement = sr2_vk_mesh_upload(instance,vertices,4,faces,2);
	check(replacement.f_status);
	assert(replacement.f_reference.f_index == mesh.f_reference.f_index);
	assert(replacement.f_reference.f_generation != mesh.f_reference.f_generation);
	assert(sr2_vk_frame(instance,identity(),&draw,1,black,resized.data(),resized.size()) != 0);
	draw.f_mesh = replacement.f_reference;
	check(sr2_vk_texture_remove(instance,checker.f_reference));
	auto newTexture = texture(instance,255,255,255,255);
	assert(newTexture.f_index == checker.f_reference.f_index && newTexture.f_generation != checker.f_reference.f_generation);
	assert(sr2_vk_frame(instance,identity(),&draw,1,black,resized.data(),resized.size()) != 0);
	for(auto value : resized) assert(value == 0xa5);
	draw.f_texture = newTexture;
	check(sr2_vk_frame(instance,identity(),&draw,1,black,resized.data(),resized.size()));
	center(resized,96,48,255,255,255,255);
	sr2_vk_close(instance);
	sr2_dlm_check();
	assert(dlm_native_live_allocations() == allocations);
	std::puts("Star Ruler 2 DLM: persistent frames, textures, mip sampling, wrap modes, culling, normal maps, five blend modes, depth discard, clipping, resize, stale handles and thread ownership verified");
}
