#include "render/camera.h"
#undef SR2_DLM
#define Camera ReferenceCamera
#include "camera-reference.h"
#undef Camera
#define SR2_DLM
#include <cassert>
#include <cmath>
#include <cstdio>
#include <random>

static void same(double actual, double expected) {
	if(actual == expected) return;
	assert(std::isfinite(actual) && std::isfinite(expected));
	if(std::fabs(actual - expected) > 2e-9 * (1.0 + std::fabs(expected))) {
		std::fprintf(stderr, "Camera mismatch %.17g != %.17g\n", actual, expected);
		assert(false);
	}
}

static void same(const vec3d& actual, const vec3d& expected) {
	same(actual.x, expected.x);
	same(actual.y, expected.y);
	same(actual.z, expected.z);
}

struct CameraCommand {
	unsigned kind;
	double value, percent;
	vec3d motion;
	bool snap;
};

template<class T>
static void command(T& camera, const CameraCommand& cmd) {
	switch(cmd.kind) {
		case 0: camera.yaw(cmd.value, cmd.snap); break;
		case 1: camera.pitch(cmd.value, cmd.snap); break;
		case 2: camera.roll(cmd.value, cmd.snap); break;
		case 3: camera.abs_yaw(cmd.value, cmd.snap); break;
		case 4: camera.abs_pitch(cmd.value, cmd.snap); break;
		case 5: camera.abs_yaw_to(cmd.value, cmd.snap); break;
		case 6: camera.abs_pitch_to(cmd.value, cmd.snap); break;
		case 7: camera.zoom(std::exp(cmd.value)); break;
		case 8: camera.zoomTo(std::exp(cmd.value), cmd.motion, 3.0); break;
		case 9: camera.zoomAlong(std::exp(cmd.value), cmd.motion); break;
		case 10: camera.move_cam(cmd.motion); break;
		case 11: camera.move_cam_abs(cmd.motion); break;
		case 12: camera.move_world(cmd.motion); break;
		case 13: camera.move_world_abs(cmd.motion); break;
		case 14: camera.move_abs(cmd.motion); break;
		case 15: camera.animatePercentage(cmd.percent); break;
		case 16: camera.animate(cmd.percent); break;
		case 17: camera.snap(); break;
		case 18: camera.snapTranslation(); break;
		case 19: camera.setRadius(cmd.value * 2000.0); break;
		case 20: camera.setLinearZoom(cmd.snap); break;
		case 21: camera.setLockedRotation(cmd.snap); break;
		case 22: camera.setObjectCamera(cmd.snap); break;
		case 23: camera.setPositionBound(vec3d(-210,-130,-170),vec3d(300,290,410)); break;
		case 24: camera.setMaxDistance(cmd.percent * 2000.0 + 1.0); break;
		case 25: camera.resetRotation(); break;
		case 26: camera.resetZoom(); break;
		case 27: camera.setRenderConstraints(0.1,100000.0,20.0 + cmd.percent * 120.0,1.7,1920,1080); break;
	}
}

static void compare(render::Camera& actual, render::ReferenceCamera& expected, double fov = 65.0) {
	same(actual.getPosition(), expected.getPosition());
	same(actual.getFinalPosition(), expected.getFinalPosition());
	same(actual.getLookAt(), expected.getLookAt());
	same(actual.getFinalLookAt(), expected.getFinalLookAt());
	same(actual.getFacing(), expected.getFacing());
	same(actual.getRight(), expected.getRight());
	same(actual.getUp(), expected.getUp());
	same(actual.getRotation().xyz, expected.getRotation().xyz);
	same(actual.getRotation().w, expected.getRotation().w);
	same(actual.getRadius(), expected.getRadius());
	same(actual.getDistance(), expected.getDistance());
	same(actual.getYaw(), expected.getYaw());
	same(actual.getPitch(), expected.getPitch());
	same(actual.getRoll(), expected.getRoll());
	assert(actual.inverted() == expected.inverted());
	for(double percent : {0.0,0.25,1.0})
		same(actual.getMovedPosition(vec3d(17,-23,91),percent), expected.getMovedPosition(vec3d(17,-23,91),percent));
	vec3d position, lookAt, up, refPosition, refLookAt, refUp;
	actual.toLookAt(position,lookAt,up);
	expected.toLookAt(refPosition,refLookAt,refUp);
	same(position,refPosition); same(lookAt,refLookAt); same(up,refUp);
	auto vulkan = actual.getViewProjection(true);
	const double* m = vulkan.f_values.data;
	for(double x : {0.0,0.5,1.0}) for(double y : {0.0,0.5,1.0}) {
		auto a = actual.screenToRay(x,y), b = expected.screenToRay(x,y);
		same(a.start,b.start); same(a.end,b.end);
		double clipX = m[0]*a.end.x + m[4]*a.end.y + m[8]*a.end.z + m[12];
		double clipY = m[1]*a.end.x + m[5]*a.end.y + m[9]*a.end.z + m[13];
		double clipW = m[3]*a.end.x + m[7]*a.end.y + m[11]*a.end.z + m[15];
		same((clipX/clipW+1.0)*0.5,x);
		same((clipY/clipW+1.0)*0.5,y);
	}
	vec3d point = actual.getPosition() + actual.getFacing() * 531.0 + actual.getRight() * 17.0 + actual.getUp() * 23.0;
	same(actual.screenAngle(point),expected.screenAngle(point));
	assert(actual.screenPos(point) == expected.screenPos(point));
	vec3d forward = expected.getFacing().normalized();
	vec3d right = forward.cross(expected.getUp()).normalized();
	vec3d cameraUp = right.cross(forward);
	vec3d cameraPosition = expected.getPosition();
	Matrix view;
	view[0] = right.x; view[4] = right.y; view[8] = right.z;
	view[1] = cameraUp.x; view[5] = cameraUp.y; view[9] = cameraUp.z;
	view[2] = -forward.x; view[6] = -forward.y; view[10] = -forward.z;
	view[12] = -right.dot(cameraPosition);
	view[13] = -cameraUp.dot(cameraPosition);
	view[14] = forward.dot(cameraPosition);
	Matrix referenceProjection = Matrix::projection(fov,1.7,0.1,100000.0);
	Matrix referenceMatrix = referenceProjection * view;
	auto matrix = actual.getViewProjection(false);
	for(unsigned i = 0; i < 16; ++i) same(matrix.f_values.data[i],referenceMatrix[i]);
	sr2_dlm_check();
}

void test_camera() {
	assert(dlm_native_sizeof_Sr2Camera() == sizeof(dn_r_Sr2Camera));
	assert(dlm_native_alignof_Sr2Camera() == alignof(dn_r_Sr2Camera));
	assert(dlm_native_offset_Sr2Camera_locked_rotation() == offsetof(dn_r_Sr2Camera,f_locked_rotation));
	for(unsigned seed : {0u,319u,0xffffffffu}) {
		render::Camera actual;
		render::ReferenceCamera expected;
		actual.setRenderConstraints(0.1,100000.0,65.0,1.7,1920,1080);
		expected.setRenderConstraints(0.1,100000.0,65.0,1.7,1920,1080);
		compare(actual,expected);
		std::mt19937 random(seed);
		double fov = 65.0;
		for(unsigned i = 0; i < 5000; ++i) {
			CameraCommand cmd;
			cmd.kind = random()%28;
			cmd.value = (double(random()%2001)-1000.0)*0.0007;
			cmd.percent = double(random()%1001)*0.001;
			cmd.motion = vec3d(double(int(random()%101)-50),double(int(random()%101)-50),double(int(random()%101)-50))*0.02;
			cmd.snap = (random()&1) != 0;
			command(actual,cmd); command(expected,cmd);
			if(cmd.kind == 27) fov = 20.0 + cmd.percent * 120.0;
			compare(actual,expected,fov);
		}
	}
	for(double aspect : {0.5,1.0,1.777777777777778}) {
		auto projection = sr2_projection(65.0,aspect,0.1,1000.0,false);
		Matrix original = Matrix::projection(65.0,aspect,0.1,1000.0);
		for(unsigned i = 0; i < 16; ++i) same(projection.f_values.data[i], original[i]);
		auto vulkan = sr2_projection(65.0,aspect,0.1,1000.0,true);
		const double* m = vulkan.f_values.data;
		same((m[10]*-0.1+m[14])/0.1,0.0);
		same((m[10]*-1000.0+m[14])/1000.0,1.0);
		assert(m[5] < 0 && m[0] > 0);
	}
	std::puts("Star Ruler 2 DLM: 15000 original camera commands, picking rays and Vulkan clip coordinates verified");
}
