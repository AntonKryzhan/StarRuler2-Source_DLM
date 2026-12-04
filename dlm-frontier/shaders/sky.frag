#version 450

layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 output_color;

layout(push_constant) uniform Frame {
    vec4 clock;
    vec4 camera;
    vec4 controls;
} frame;

vec2 hash2(vec2 cell) {
    vec3 n = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
    n += dot(n, n.yzx + 33.33);
    return fract((n.xx + n.yz) * n.zy);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 w = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash2(i).x, hash2(i + vec2(1, 0)).x, w.x),
               mix(hash2(i + vec2(0, 1)).x, hash2(i + vec2(1)).x, w.x), w.y);
}

float cloud(vec2 p) {
    mat2 octave = mat2(1.63, 1.14, -1.14, 1.63);
    float sum = 0.0;
    float weight = 0.53;
    for (int i = 0; i < 5; ++i) {
        sum += weight * noise(p);
        p = octave * p + vec2(13.71, 2.41);
        weight *= 0.52;
    }
    return sum;
}

vec3 distant_stars(vec2 p, float frequency, float seed) {
    vec2 coordinates = p * frequency;
    vec2 cell = floor(coordinates);
    vec2 random = hash2(cell + seed);
    vec2 offset = fract(coordinates) - (0.18 + random * 0.65);
    float distance_to_light = length(offset);
    float temperature = hash2(cell + 281.1).x;
    float intensity = pow(random.y, 13.0) * (0.68 + 0.32 * sin(frame.clock.x * 0.61 + random.x * 124.0));
    float size = mix(0.025, 0.125, random.y * random.y);
    float light = intensity * (1.0 - smoothstep(0.0, size, distance_to_light));
    return light * mix(vec3(0.45, 0.68, 1.0), vec3(1.0, 0.73, 0.53), temperature);
}

void main() {
    vec2 view = (uv - 0.5) * vec2(frame.clock.z, 1.0);
    vec2 p = view + frame.camera.xy * 0.095;
    float field_seed = frame.controls.z * 0.001;
    vec2 warped = p * 2.45 + vec2(field_seed, -field_seed * 0.35);
    vec2 distortion = vec2(cloud(warped + 52.1), cloud(warped - 17.9));
    float main_cloud = cloud(warped + distortion * 2.45);
    float ribbon = exp(-3.1 * abs(p.y + p.x * 0.36 + 0.07 * sin(p.x * 6.0)));
    float nebula = pow(smoothstep(0.26, 0.79, main_cloud), 1.8) * ribbon;
    float drift = noise(p * 4.1 + distortion * 4.8 + 0.4);
    vec3 core = mix(vec3(0.13, 0.038, 0.31), vec3(0.018, 0.26, 0.34), drift);
    vec3 color = vec3(0.003, 0.006, 0.020) + core * nebula * 0.49;
    color += vec3(0.12, 0.036, 0.065) * pow(ribbon * main_cloud, 5.0);
    color += distant_stars(p, 95.0, 13.0) * 0.47;
    color += distant_stars(p + frame.camera.xy * 0.032, 45.0, 73.0) * 0.60;
    color *= max(0.42, 1.0 - 0.55 * dot(view, view));
    output_color = vec4(color, 1.0);
}
