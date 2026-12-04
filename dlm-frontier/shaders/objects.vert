#version 450

struct Instance {
    vec4 geometry;
    vec4 color;
    vec4 traits;
};

layout(set = 0, binding = 0, std430) readonly buffer Instances {
    Instance instance[];
};

layout(push_constant) uniform Frame {
    vec4 clock;
    vec4 camera;
    vec4 controls;
} frame;

layout(location = 0) out vec2 local;
layout(location = 1) out vec4 tint;
layout(location = 2) flat out vec2 style;

const vec2 corners[6] = vec2[](
    vec2(-1, -1), vec2(1, -1), vec2(-1, 1),
    vec2(-1, 1), vec2(1, -1), vec2(1, 1)
);

void main() {
    Instance item = instance[gl_InstanceIndex];
    local = corners[gl_VertexIndex];
    tint = item.color;
    style = vec2(item.traits.x, item.traits.w);
    vec2 axis = item.traits.yz;
    vec2 normal = vec2(-axis.y, axis.x);
    vec2 extent = item.geometry.zw;
    vec2 position;
    if (item.traits.x == 5.0) {
        position = item.geometry.xy + local * extent;
    } else {
        float aspect = frame.clock.z;
        float view_scale = frame.clock.w * min(1.0, aspect / 1.48);
        if (item.traits.x == 3.0) {
            extent = vec2(max(extent.x, frame.controls.y * 1.2 / view_scale));
        }
        vec2 point = item.geometry.xy + axis * local.x * extent.x + normal * local.y * extent.y;
        position = (point - frame.camera.xy) * view_scale / vec2(aspect, 1.0);
    }
    gl_Position = vec4(position, 0.0, 1.0);
}
