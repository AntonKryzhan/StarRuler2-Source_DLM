#pragma once

#include "sr2_dlm.a.h"
#include <cstdio>
#include <cstdlib>

struct dn_r_Sr2Vertex {
	float f_u, f_v;
	float f_nx, f_ny, f_nz;
	float f_x, f_y, f_z;
};

struct dn_r_Sr2Face { uint16_t f_a, f_b, f_c; };

inline void sr2_dlm_check() {
	if(const char* message = dlm_native_last_error()) {
		std::fprintf(stderr, "Star Ruler 2 DLM error: %s\n", message);
		std::abort();
	}
}

inline void sr2_dlm_enter() {
	static thread_local const uint64_t thread = dlm_native_thread_init();
	(void)thread;
}
