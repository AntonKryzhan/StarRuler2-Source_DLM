#version 450

layout(location = 0) in vec2 local;
layout(location = 1) in vec4 tint;
layout(location = 2) flat in vec2 style;
layout(location = 0) out vec4 output_color;

layout(push_constant) uniform Frame {
    vec4 clock;
    vec4 camera;
    vec4 controls;
} frame;

float hash(vec2 p) {
    vec3 n = fract(vec3(p.xyx) * 0.1031);
    n += dot(n, n.yzx + 33.33);
    return fract((n.x + n.y) * n.z);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 w = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), w.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), w.x), w.y);
}

vec4 globe(float radius) {
    float halo = exp(-10.0 * radius * radius) * (1.0 - smoothstep(0.61, 1.0, radius));
    float limb = exp(-39.0 * abs(radius - 0.53));
    vec3 atmosphere = tint.rgb * (halo * 0.35 + limb * 0.54);
    if (radius > 0.55) return vec4(atmosphere * 1.3, min(0.78, halo + limb * 0.45) * tint.a);
    vec2 sphere = local / 0.55;
    vec3 n = vec3(sphere, sqrt(max(0.0, 1.0 - dot(sphere, sphere))));
    vec3 sun = normalize(vec3(-0.49, -0.60, 0.62));
    float lambert = max(0.0, dot(n, sun));
    vec2 surface = sphere * 3.2;
    surface.x += style.y * 29.0 + frame.clock.x * 0.035;
    float matter = noise(surface) * 0.55 + noise(surface * 2.31 + 53.0) * 0.30
        + noise(surface * 5.29) * 0.15;
    float strata = 0.5 + 0.5 * sin(surface.y * 6.1 + matter * 3.0);
    vec3 rock = mix(tint.rgb * 0.18, tint.rgb * 0.83 + vec3(0.09, 0.07, 0.06),
                    smoothstep(0.32, 0.70, matter * 0.83 + strata * 0.17));
    float cloud = smoothstep(0.47, 0.83, noise(surface * 1.8 + 0.38 + frame.clock.x * 0.065));
    vec3 shaded = (rock + cloud * vec3(0.19, 0.24, 0.25)) * (0.11 + 0.89 * lambert);
    float ocean = 1.0 - smoothstep(0.41, 0.54, matter);
    float reflected = pow(max(0.0, dot(reflect(-sun, n), vec3(0, 0, 1))), 38.0);
    vec3 glitter = reflected * ocean * vec3(1.8, 2.5, 3.2);
    return vec4(shaded + glitter + atmosphere, tint.a * (1.0 - smoothstep(0.53, 0.55, radius) * 0.24));
}

void main() {
    float radius = length(local);
    if (style.x == 0.0) {
        output_color = globe(radius);
    } else if (style.x == 1.0) {
        float width = abs(local.y);
        float beam = exp(-4.3 * width * width) * (1.0 - smoothstep(0.56, 1.0, width));
        float packet = 0.64 + 0.36 * sin(local.x * 18.0 - frame.clock.x * 2.6 + style.y * 11.0);
        output_color = vec4(tint.rgb * (0.45 + 0.55 * beam), tint.a * beam * packet);
    } else if (style.x == 2.0) {
        float wing = max(abs(local.y) - 0.55 * (0.78 - local.x), max(local.x - 0.76, -local.x - 0.69));
        float body = 1.0 - smoothstep(-0.052, 0.035, wing);
        float engine = exp(-39.0 * dot(local + vec2(0.66, 0.0), local + vec2(0.66, 0.0)));
        float bridge = exp(-20.0 * abs(local.y)) * (0.5 + local.x * 0.38);
        output_color = vec4(tint.rgb * (0.52 + bridge) + engine * vec3(0.22, 0.54, 0.75),
                            min(1.0, body + engine * 0.79) * tint.a);
    } else if (style.x == 3.0) {
        float falloff = exp(-6.3 * radius * radius) * (1.0 - smoothstep(0.68, 1.0, radius));
        output_color = vec4(tint.rgb, tint.a * falloff);
    } else if (style.x == 4.0) {
        const float pi = 3.14159265;
        float ring = 1.0 - smoothstep(0.018, 0.053, abs(radius - 0.86));
        float angle = (atan(local.y, local.x) + pi) / (2.0 * pi);
        float arc = style.y >= 1.0 ? 1.0 : 1.0 - smoothstep(style.y, style.y + 0.012, angle);
        float notches = 0.66 + 0.34 * smoothstep(0.12, 0.26, fract(angle * 16.0));
        output_color = vec4(tint.rgb, tint.a * ring * arc * notches);
    } else if (style.x == 5.0) {
        float edge = 1.0 - smoothstep(0.80, 1.0, max(abs(local.x), abs(local.y)));
        output_color = vec4(tint.rgb, tint.a * edge);
    } else {
        float wave = exp(-46.0 * abs(radius - (1.0 - style.y) * 0.88 - 0.07));
        float nucleus = exp(-44.0 * radius * radius) * style.y;
        output_color = vec4(tint.rgb * (1.45 + 2.6 * nucleus), tint.a * (wave * 0.64 + nucleus));
    }
}
