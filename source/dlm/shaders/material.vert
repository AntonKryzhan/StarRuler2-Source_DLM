#version 450
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 uv;
layout(location = 0) out vec2 texcoord;
layout(location = 1) out vec3 surfaceNormal;
layout(location = 2) out vec3 localPosition;
layout(push_constant) uniform Draw {
    mat4 transform;
    vec4 normal0;
    vec4 normal1;
    vec4 normal2;
    vec4 diffuse;
} draw;
void main() {
    gl_Position = draw.transform * vec4(position, 1.0);
    texcoord = uv;
    surfaceNormal = normal;
    localPosition = position;
}
