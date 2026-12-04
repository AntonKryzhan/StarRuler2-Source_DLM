#version 450

layout(input_attachment_index = 0, set = 0, binding = 2) uniform subpassInput scene;
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 output_color;

layout(constant_id = 0) const bool surface_srgb = true;

vec3 display_curve(vec3 signal) {
    vec3 n = signal * (2.51 * signal + 0.03);
    vec3 d = signal * (2.43 * signal + 0.59) + 0.14;
    return clamp(n / d, 0.0, 1.0);
}

vec3 to_srgb(vec3 rgb) {
    return mix(12.92 * rgb, 1.055 * pow(rgb, vec3(1.0 / 2.4)) - 0.055,
               greaterThan(rgb, vec3(0.0031308)));
}

void main() {
    vec3 hdr = max(subpassLoad(scene).rgb, vec3(0.0));
    vec2 center = uv - 0.5;
    float exposure = 1.35 - 0.12 * dot(center, center);
    vec3 color = display_curve(hdr * exposure);
    // Screen-space ordered brightness variation suppresses gradient banding.
    float noise = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    color = clamp(color + (noise - 0.5) * 0.0014, 0.0, 1.0);
    output_color = vec4(surface_srgb ? color : to_srgb(color), 1.0);
}
