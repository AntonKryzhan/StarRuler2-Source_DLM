#include "../bridge.h"
#include <algorithm>
#include <cassert>
#include <cstdint>
#include <cstdio>
#include <vector>

void test_materials() {
	auto material = sr2_material_default();
	assert(material.f_culling == 2 && material.f_depth_test == 1 && material.f_depth_write);
	assert(material.f_lighting && material.f_base == 0 && material.f_mipmap);
	assert(material.f_diffuse.f_r == 1.f && material.f_diffuse.f_a == 1.f);
	const unsigned expected[][5] = {{0,1,0,1,0},{1,1,1,1,0},{1,6,7,6,7},{1,6,7,6,7},{1,1,7,1,7}};
	for(unsigned base = 0; base < 5; ++base) {
		auto blend = sr2_material_blend(base,false);
		assert(blend.f_enabled == expected[base][0]);
		assert(blend.f_source_color == expected[base][1] && blend.f_destination_color == expected[base][2]);
		assert(blend.f_source_alpha == expected[base][3] && blend.f_destination_alpha == expected[base][4]);
		assert(blend.f_alpha_test == (base >= 2));
		if(base == 2 || base == 3) {
			auto intermediate = sr2_material_blend(base,true);
			assert(intermediate.f_source_alpha == 1 && intermediate.f_destination_alpha == 7);
		}
	}
	const uint8_t bytes[] = {7,19,31,43,59,71,83,97};
	for(unsigned format = 0; format < 4; ++format) {
		unsigned channels = format < 2 ? 1 : format == 2 ? 3 : 4;
		uint8_t result[12];
		std::fill(result,result+12,0xa5);
		assert(sr2_image_to_rgba(const_cast<uint8_t*>(bytes),2*channels,2,1,format,result,12));
		for(unsigned pixel = 0; pixel < 2; ++pixel) {
			for(unsigned channel = 0; channel < 4; ++channel) {
				uint8_t expectedByte = 255;
				if(format == 0 && channel < 3) expectedByte = bytes[pixel];
				if(format == 1 && channel == 3) expectedByte = bytes[pixel];
				if(format == 2 && channel < 3) expectedByte = bytes[pixel*3+channel];
				if(format == 3) expectedByte = bytes[pixel*4+channel];
				assert(result[pixel*4+channel] == expectedByte);
			}
		}
		for(unsigned i = 8; i < 12; ++i) assert(result[i] == 0xa5);
	}
	for(unsigned width : {1u,2u,3u,7u,16u}) for(unsigned height : {1u,2u,3u,9u,16u}) {
		std::vector<uint8_t> pixels(width*height*4,71), mip(std::max(width/2,1u)*std::max(height/2,1u)*4+4,0xa5);
		assert(sr2_rgba_downsample(pixels.data(),pixels.size(),width,height,mip.data(),mip.size()));
		for(size_t i = 0; i < mip.size()-4; ++i) assert(mip[i] == 71);
		for(size_t i = mip.size()-4; i < mip.size(); ++i) assert(mip[i] == 0xa5);
	}
	uint8_t pixels[] = {0,0,0,0,4,8,12,16,8,16,24,32,12,24,36,48};
	uint8_t mip[4] = {};
	assert(sr2_rgba_downsample(pixels,16,2,2,mip,4));
	assert(mip[0] == 6 && mip[1] == 12 && mip[2] == 18 && mip[3] == 24);
	std::fill(mip,mip+4,0xa5);
	assert(!sr2_rgba_downsample(pixels,15,2,2,mip,4));
	assert(!sr2_image_to_rgba(pixels,16,2,2,4,mip,4));
	for(auto value : mip) assert(value == 0xa5);
	sr2_dlm_check();
	std::puts("Star Ruler 2 DLM: original blend equations, image formats and mip boundaries verified");
}
