#version 450
layout(binding = 0) uniform sampler2D diffuseMap;
layout(binding = 1) uniform sampler2D normalMap;
layout(location = 0) in vec2 texcoord;
layout(location = 1) in vec3 surfaceNormal;
layout(location = 2) in vec3 localPosition;
layout(location = 0) out vec4 color;
layout(push_constant) uniform Draw {
    mat4 transform;
    vec4 normal0;
    vec4 normal1;
    vec4 normal2;
    vec4 diffuse;
} draw;
void main() {
    int flags = int(draw.normal0.w);
    vec4 texel = texture(diffuseMap, texcoord) * draw.diffuse;
    if ((flags & 2) != 0 && texel.a <= 0.0) discard;
    if ((flags & 1) != 0) {
        vec3 n = surfaceNormal;
        if ((flags & 4) != 0) {
            vec3 q0 = dFdx(localPosition), q1 = dFdy(localPosition);
            vec2 t0 = dFdx(texcoord), t1 = dFdy(texcoord);
            float determinant = t0.x * t1.y - t0.y * t1.x;
            if (abs(determinant) > 1e-10) {
                vec3 tangent = normalize((q0 * t1.y - q1 * t0.y) / determinant);
                vec3 bitangent = normalize((-q0 * t1.x + q1 * t0.x) / determinant);
                vec3 mapped = textureGrad(normalMap, texcoord, t0, t1).xyz * 2.0 - 1.0;
                n = mat3(tangent, bitangent, normalize(n)) * mapped;
            }
        }
        n = mat3(draw.normal0.xyz, draw.normal1.xyz, draw.normal2.xyz) * n;
        if ((flags & 12) != 0) n = normalize(n);
        float light = max(dot(n, normalize(vec3(-1.0, 0.7, -0.5))), 0.0);
        texel.rgb *= 0.12 + 0.88 * light;
    }
    color = texel;
}
