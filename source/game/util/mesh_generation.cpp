#ifdef SR2_DLM
#include "mesh.h"
#include "../../dlm/bridge.h"
#include <cstddef>
#include <memory>

Mesh* generateSphereMesh(unsigned int vertical, unsigned int horizontal) {
	if(vertical < 2) vertical = 2;
	if(horizontal < 2) horizontal = 2;
	sr2_dlm_enter();
	static_assert(sizeof(Vertex) == sizeof(dn_r_Sr2Vertex), "sphere vertex ABI");
	static_assert(offsetof(Vertex, u) == offsetof(dn_r_Sr2Vertex, f_u), "sphere UV ABI");
	static_assert(offsetof(Vertex, position) == offsetof(dn_r_Sr2Vertex, f_x), "sphere position ABI");
	static_assert(sizeof(Mesh::Face) == sizeof(dn_r_Sr2Face), "sphere index ABI");
	std::unique_ptr<Mesh> mesh(new Mesh());
	mesh->vertices.resize((size_t(vertical) + 1) * (size_t(horizontal) + 1));
	mesh->faces.resize(2 * (size_t(vertical) - 1) * size_t(horizontal));
	bool success = sr2_sphere_fill(vertical, horizontal,
		reinterpret_cast<dn_r_Sr2Vertex*>(mesh->vertices.data()), mesh->vertices.size(),
		reinterpret_cast<dn_r_Sr2Face*>(mesh->faces.data()), mesh->faces.size());
	sr2_dlm_check();
	if(!success) std::abort();
	return mesh.release();
}
#else
#include "mesh.h"
#include "constants.h"

Mesh* generateSphereMesh(unsigned int vertical, unsigned int horizontal) {
	if(vertical < 2)
		vertical = 2;
	if(horizontal < 2)
		horizontal = 2;

	float vf = (float)vertical, hf = (float)horizontal;

	Mesh& mesh = *(new Mesh());
	mesh.vertices.reserve((vertical+1) * (horizontal+1));

	//v == 0
	for(unsigned int h = 0; h <= horizontal; ++h) {
		Vertex vert;

		vert.position = vec3f(0,1,0);
		vert.normal = vert.position;
		vert.u = (float)h/hf;
		vert.v = 0;

		mesh.vertices.push_back(vert);
	}
	
	for(unsigned int v = 1; v < vertical; ++v) {
		float sinz = (float)sin(pi/2.f - (pi * (float)v/vf));
		float cosz = (float)cos(pi/2.f - (pi * (float)v/vf));

		for(unsigned int h = 0; h <= horizontal; ++h) {
			float angle = (float)twopi * (float)(h % horizontal)/hf; //Force angle on both ends to be identical
			Vertex vert;

			vert.position = vec3f(cos(angle) * cosz, sinz, sin(angle) * cosz);
			vert.normal = vert.position;
			vert.u = (float)h/hf;
			vert.v = (float)v/vf;

			mesh.vertices.push_back(vert);
		}
	}

	//v == vertical
	for(unsigned int h = 0; h <= horizontal; ++h) {
		Vertex vert;

		vert.position = vec3f(0,-1,0);
		vert.normal = vert.position;
		vert.u = (float)h/hf;
		vert.v = 1.f;

		mesh.vertices.push_back(vert);
	}
	
	mesh.faces.reserve((2 * (vertical-2) * horizontal) + (2 * horizontal));
	for(unsigned int v = 0; v < vertical; ++v) {
		unsigned int stride = horizontal+1, line = v * stride, nextline = (v+1) * stride;
		for(unsigned int h = 0; h < horizontal; ++h) {
			if(v != 0)
				mesh.faces.push_back(Mesh::Face(h+line,h+line+1,h+nextline));
			if(v != vertical-1)
				mesh.faces.push_back(Mesh::Face(h+line+1,h+nextline+1,h+nextline));
		}
	}

	return &mesh;
}

#endif
