#include "../bridge.h"
#include "mesh.h"
#include "color.h"
#include <cassert>
#include <climits>
#include <cmath>
#include <cstring>
#include <memory>
#include <random>
#include <thread>
#include <vector>

Mesh* generateSphereMesh(unsigned, unsigned);
Mesh* referenceSphereMesh(unsigned, unsigned);
void test_camera();
void test_vulkan_abi();
void test_vulkan(bool);
void test_materials();
void test_vulkan_resources(bool);

static unsigned range(std::mt19937& source, unsigned minimum, unsigned maximum) {
	unsigned span = maximum - minimum;
	if(!span) return minimum;
	unsigned mask = 0xffffffffu >> (32 - (32 - __builtin_clz(span)));
	unsigned result;
	do { result = source(); } while((result & mask) > span);
	return minimum + (result & mask);
}

static double unit(std::mt19937& source) {
	unsigned result;
	do { result = source(); } while(result == source.max());
	return double(result) / double(source.max());
}

static void test_rng(unsigned seed) {
	sr2_dlm_enter();
	std::mt19937 reference(seed);
	void* engine = sr2_rng_create(seed);
	sr2_dlm_check();
	assert(engine);
	for(unsigned i = 0; i < 20000; ++i) assert(sr2_rng_next(engine) == reference());
	const unsigned pairs[][2] = {{0,0},{3,3},{0,1},{0,2},{0,0xffffffff},
		{unsigned(INT_MIN),unsigned(INT_MAX)},{unsigned(-15),37},{5,4},{0,0x80000000}};
	for(const auto& pair : pairs)
		for(unsigned i = 0; i < 1000; ++i)
			assert(sr2_rng_range(engine, pair[0], pair[1]) == range(reference, pair[0], pair[1]));
	for(unsigned i = 0; i < 1000; ++i) assert(sr2_rng_double(engine) == unit(reference));
	for(unsigned i = 0; i < 128; ++i) {
		double expected = unit(reference) * (37.5 - (-15.0)) + (-15.0);
		assert(sr2_rng_double_range(engine, -15.0, 37.5) == expected);
		float expectedFloat = float(unit(reference) * double(32.75f - (-12.5f))) + (-12.5f);
		assert(sr2_rng_float_range(engine, -12.5f, 32.75f) == expectedFloat);
		double sum = 0.0;
		for(unsigned step = 0; step < 4; ++step) sum += unit(reference);
		assert(sr2_rng_normal(engine, -9.0, 11.0, 4) == -9.0 + (11.0-(-9.0))*sum/4.0);
		for(bool shell : {false,true}) {
			double radius = shell ? 2.0 + (7.0 - 2.0) * std::sqrt(unit(reference)) : 2.0;
			double theta = unit(reference) * 6.283185307179586;
			double u = unit(reference)*2.0-1.0;
			double scale = std::sqrt(1.0-u*u);
			auto vector = sr2_rng_vector3(engine,2.0,7.0,shell);
			assert(vector.f_x == scale*std::cos(theta)*radius);
			assert(vector.f_y == scale*std::sin(theta)*radius);
			assert(vector.f_z == u*radius);
			radius = shell ? 2.0 + (7.0 - 2.0) * std::sqrt(unit(reference)) : 2.0;
			theta = unit(reference) * 6.283185307179586;
			auto circle = sr2_rng_vector2(engine,2.0,7.0,shell);
			assert(circle.f_x == radius*std::cos(theta));
			assert(circle.f_y == radius*std::sin(theta));
		}
	}
	sr2_rng_seed(engine, seed);
	reference.seed(seed);
	for(unsigned i = 0; i < 1300; ++i) assert(sr2_rng_next(engine) == reference());
	sr2_rng_destroy(engine);
	sr2_dlm_check();
}

static void test_mesh() {
	const unsigned counts[][2] = {{0,0},{1,1},{2,2},{3,4},{16,32},{64,128},{257,256}};
	for(const auto& count : counts) {
		std::unique_ptr<Mesh> expected(referenceSphereMesh(count[0],count[1]));
		std::unique_ptr<Mesh> actual(generateSphereMesh(count[0],count[1]));
		assert(expected->vertices.size() == actual->vertices.size());
		assert(expected->faces.size() == actual->faces.size());
		assert(std::memcmp(expected->faces.data(), actual->faces.data(), expected->faces.size()*sizeof(Mesh::Face)) == 0);
		for(size_t i = 0; i < expected->vertices.size(); ++i) {
			const float* a = reinterpret_cast<const float*>(&expected->vertices[i]);
			const float* b = reinterpret_cast<const float*>(&actual->vertices[i]);
			for(size_t component = 0; component < 8; ++component)
				assert(std::fabs(a[component] - b[component]) <= 0.0000002f);
		}
	}
}

template<class T>
static T mix(T a, T b, float percent) { return a + (b - a) * percent; }
template<>
Color mix(Color a, Color b, float percent) { return a.getInterpolated(b, percent); }

template<class T>
static T curve(const std::vector<T>& values, T def, float percent) {
	unsigned count = (unsigned)values.size();
	if(!count) return def;
	if(count == 1) return values[0];
	if(count == 2) return mix(values[0], values[1], percent);
	if(count > 100) count = 100;
	T buffer[512];
	T* dest = &buffer[0];
	--count;
	for(unsigned i = 0; i < count; ++i) dest[i] = mix(values[i], values[i+1], percent);
	T* source = dest + count;
	while(--count != 0) {
		std::swap(source,dest);
		for(unsigned i = 0; i < count; ++i) dest[i] = mix(source[i],source[i+1],percent);
	}
	return dest[0];
}

static void test_particles() {
	std::mt19937 random(317);
	for(size_t count : {size_t(0),size_t(1),size_t(2),size_t(3),size_t(99),size_t(100),size_t(255)}) {
		std::vector<float> sizes(count);
		std::vector<Color> colors(count);
		for(size_t i=0;i<count;++i) {
			sizes[i] = float(int(random()%1000)-500)*0.004f;
			colors[i].color = random();
		}
		for(unsigned i=0;i<=100;++i) {
			float percent = float(i)/100.f;
			float expected = curve(sizes,1.f,percent);
			float actual = sr2_bezier_float(sizes.data(),count,1.f,percent);
			assert(expected == actual);
			Color expectedColor = curve(colors,Color(53,17,192,42),percent);
			unsigned actualColor = sr2_bezier_color(reinterpret_cast<uint32_t*>(colors.data()),count,Color(53,17,192,42).color,percent);
			assert(expectedColor.color == actualColor);
		}
	}
	for(float time : {0.f,0.016f,0.1f,1.f,2.f}) {
		auto next = sr2_particle_step(1021.7,-250.3,999.5,0.23f,-2.1f,13.4f,0.2f,1.5f,time);
		assert(next.f_age == 0.2f+time);
		assert(next.f_expired == (0.2f+time >= 1.5f));
		if(!next.f_expired) {
			assert(next.f_x == 1021.7 + double(0.23f*time));
			assert(next.f_y == -250.3 + double(-2.1f*time));
			assert(next.f_z == 999.5 + double(13.4f*time));
		}
	}
	sr2_dlm_check();
}

int main(int argc, char** argv) {
	sr2_dlm_enter();
	assert(dlm_native_sizeof_Sr2Vertex() == sizeof(Vertex));
	assert(dlm_native_sizeof_Sr2Face() == sizeof(Mesh::Face));
	assert(dlm_native_sizeof_Sr2ParticleStep() == sizeof(dn_r_Sr2ParticleStep));
	for(unsigned seed : {0u,1u,5489u,4294967295u}) test_rng(seed);
	std::thread first([]{test_rng(123);}), second([]{test_rng(987);});
	first.join(); second.join();
	test_mesh();
	test_particles();
	test_camera();
	test_vulkan_abi();
	test_vulkan(argc > 1 && std::strcmp(argv[1],"--vulkan") == 0);
	test_materials();
	test_vulkan_resources(argc > 1 && std::strcmp(argv[1],"--vulkan") == 0);
	std::puts("Star Ruler 2 DLM: RNG sequences, signed ranges, threads, mesh topology and particle curves agree with C++");
}
