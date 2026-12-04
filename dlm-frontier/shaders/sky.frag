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

vec3 nebula(vec2 p, float seed, bool inspection) {
    vec2 major = mat2(0.91, 0.41, -0.41, 0.91) * p;
    vec2 gradient = vec2(cloud(p * 2.55 + vec2(seed, 55.1)),
                         cloud(p * 2.68 + vec2(-19.1, seed)));
    float spine = major.y - 0.12 * sin(major.x * 5.2 + seed * 0.47)
        - 0.22 * (gradient.x - 0.5);
    float knot = exp(-1.6 * (major.x + 0.35) * (major.x + 0.35));
    float clump = exp(-4.4 * (major.x - 0.31) * (major.x - 0.31));
    vec3 radiance = vec3(0.0);
    float transmission = 1.0;
    for (int step = 0; step < 7; ++step) {
        float depth = (float(step) - 3.0) / 3.0;
        vec2 ray = (major + vec2(depth * 0.23, depth * 0.19)) * 3.25;
        ray += gradient * vec2(3.0, 3.6) + vec2(seed * 0.9, seed * -0.6);
        float mass = noise(ray) * 0.55 + noise(ray * 2.43 + 10.83) * 0.30
            + noise(ray * 5.7 + 71.4) * 0.15;
        float wisps = 1.0 - smoothstep(0.014, 0.19, abs(noise(ray * vec2(5.1, 0.73)) - 0.49));
        float bend = spine + depth * 0.09 + (mass - 0.5) * 0.49;
        float filament = exp(-bend * bend * (13.0 + 26.0 * wisps));
        float heat = smoothstep(-0.74, 0.49, major.x + (mass - 0.5) * 0.87);
        float dust_lane = smoothstep(0.015, 0.138, abs(bend - 0.078 * sin(major.x * 8.0 + depth)));
        float volume = smoothstep(0.29, 0.75, mass) * filament * (knot * 0.73 + clump * 0.64);
        float opacity = (1.0 - exp(-volume * (0.32 + wisps * 0.41))) * (0.41 + 0.59 * dust_lane);
        vec3 cool = mix(vec3(0.12, 0.025, 0.46), vec3(0.036, 0.58, 0.78), gradient.y);
        vec3 warm = mix(vec3(0.71, 0.056, 0.25), vec3(0.97, 0.39, 0.14), mass);
        vec3 shell = mix(cool, warm, heat);
        float glow = (0.59 + wisps * 0.61 + mass * mass * 0.55) * (inspection ? 1.30 : 0.85);
        radiance += transmission * opacity * shell * glow;
        transmission *= 1.0 - opacity;
    }
    return radiance;
}

void main() {
    bool inspection = frame.controls.w >= 2.0;
    vec2 view = (uv - 0.5) * vec2(frame.clock.z, 1.0);
    vec2 p = view * (inspection ? 0.94 : 1.14) + frame.camera.xy * 0.12;
    float field_seed = frame.controls.z * 0.001;
    vec3 color = vec3(0.002, 0.005, 0.015) + nebula(p, field_seed, inspection);
    color += distant_stars(p, 95.0, 13.0 + field_seed) * 0.44;
    color += distant_stars(p + frame.camera.xy * 0.032, 45.0, 73.0 + field_seed) * 0.66;
    color *= max(0.42, 1.0 - 0.57 * dot(view, view));
    output_color = vec4(color, 1.0);
}
