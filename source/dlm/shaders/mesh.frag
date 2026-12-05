#version 450
layout(location = 0) in vec3 surfaceNormal;
layout(location = 0) out vec4 color;
void main() {
    vec3 n = normalize(surfaceNormal);
    float diffuse = max(dot(n, normalize(vec3(-1.0, 0.7, -0.5))), 0.0);
    color = vec4(vec3(0.12, 0.45, 0.72) * (0.12 + 0.88 * diffuse), 1.0);
}
