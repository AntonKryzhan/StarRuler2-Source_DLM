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

float hash(vec3 p) {
    p = fract(p * vec3(0.1031, 0.11369, 0.13787));
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    vec3 w = f * f * (3.0 - 2.0 * f);
    float near_face = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), w.x),
                          mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), w.x), w.y);
    float far_face = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), w.x),
                         mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), w.x), w.y);
    return mix(near_face, far_face, w.z);
}

float land_mass(vec3 p) {
    return noise(p) * 0.60 + noise(p * 2.07 + 13.1) * 0.27 + noise(p * 4.23 + 6.17) * 0.13;
}

vec4 globe(float radius) {
    const float edge = 0.61;
    float phase = fract(style.y);
    int material = int(style.y);
    vec3 sun = normalize(vec3(-0.74, -0.22, 0.64));
    vec3 atmosphere = tint.rgb * 0.73;
    if (material == 0) atmosphere = vec3(0.12, 0.49, 1.0);
    if (material == 4) atmosphere = vec3(0.86, 0.26, 0.09);
    float light_side = 0.26 + 0.74 * clamp(dot(normalize(vec2(-0.96, -0.28)), local) / edge + 0.18, 0.0, 1.0);
    float rim = exp(-24.0 * abs(radius - edge)) * light_side;
    float disc_mask = 1.0 - smoothstep(edge - 0.012, edge + 0.009, radius);
    if (radius > edge + 0.01) {
        float glow = rim * (1.0 - smoothstep(edge + 0.02, 0.99, radius));
        return vec4(atmosphere * glow * 1.5, glow * 0.69 * tint.a);
    }

    vec2 sphere = local / edge;
    vec3 normal = normalize(vec3(sphere, sqrt(max(0.0, 1.0 - dot(sphere, sphere)))));
    float yaw = phase * 6.2831853 + frame.clock.x * 0.083;
    float c = cos(yaw);
    float s = sin(yaw);
    vec3 surface = vec3(c * normal.x - s * normal.z, normal.y, s * normal.x + c * normal.z);
    vec3 p = surface * 3.2 + vec3(phase * 28.1, phase * 91.3, phase * 47.2);
    float relief = land_mass(p + 0.84 * noise(p * 1.87 + 45.4));
    float detail = noise(p * 11.7 + 7.8);
    float lambert = max(0.0, dot(normal, sun));
    float specular = pow(max(0.0, dot(reflect(-sun, normal), vec3(0, 0, 1))), 32.0);
    float cloud = 0.0;
    vec3 emissive = vec3(0);
    vec3 albedo;
    if (material == 0) {
        float continents = smoothstep(0.475, 0.54, relief);
        float shallows = smoothstep(0.40, 0.506, relief) * (1.0 - continents);
        vec3 ocean = mix(vec3(0.008, 0.044, 0.21), vec3(0.017, 0.45, 0.56), shallows);
        vec3 land = mix(vec3(0.07, 0.21, 0.064), vec3(0.48, 0.33, 0.14), smoothstep(0.52, 0.80, relief));
        albedo = mix(ocean, land, continents) * (0.72 + detail * 0.48);
        float polar_ice = smoothstep(0.68, 0.91, abs(normal.y) + (relief - 0.5) * 0.33);
        albedo = mix(albedo, vec3(0.76, 0.89, 0.99), polar_ice);
        float clouds = land_mass(p * 1.37 + vec3(0.0, 13.4, frame.clock.x * 0.12));
        cloud = smoothstep(0.50, 0.72, clouds) * 0.66;
        emissive = specular * (1.0 - continents) * (1.0 - cloud) * vec3(1.6, 2.30, 2.6);
    } else if (material == 1) {
        float canyons = 1.0 - smoothstep(0.018, 0.09, abs(noise(p * 3.4) - 0.46));
        albedo = mix(vec3(0.16, 0.069, 0.031), vec3(0.89, 0.51, 0.28),
                     smoothstep(0.24, 0.73, relief)) * (0.78 + detail * 0.27 - canyons * 0.24);
    } else if (material == 2) {
        float turbulence = noise(surface * 5.2 + vec3(0.0, phase * 81.0, 2.1));
        float folds = surface.y * 22.0 + turbulence * 2.05 + 0.58 * sin(surface.x * 7.0 + surface.z * 6.0);
        float bands = sin(folds) * 0.63 + sin(folds * 2.53 + 1.5) * 0.25;
        albedo = mix(vec3(0.24, 0.080, 0.047), vec3(0.97, 0.76, 0.54), smoothstep(-0.81, 0.82, bands));
        float vortex = length((surface.xy - vec2(0.3, -0.25)) * vec2(1.0, 2.25));
        float storm = exp(-30.0 * vortex * vortex) * smoothstep(0.1, 0.85, surface.z);
        albedo = mix(albedo, vec3(0.83, 0.30, 0.14), storm * 0.86);
        albedo *= (0.87 + detail * 0.24);
    } else if (material == 3) {
        float ice = smoothstep(0.34, 0.66, relief);
        float fractures = 1.0 - smoothstep(0.008, 0.045, abs(noise(p * 5.0 + 34.0) - 0.51));
        albedo = mix(vec3(0.11, 0.26, 0.42), vec3(0.73, 0.93, 1.0), ice)
            * (0.85 + detail * 0.25 - fractures * 0.38);
        emissive = specular * vec3(0.17, 0.38, 0.56);
    } else {
        float crust = land_mass(p * 2.31 + 18.0);
        float lava = (1.0 - smoothstep(0.009, 0.046, abs(crust - 0.48))) * smoothstep(0.38, 0.63, relief);
        albedo = mix(vec3(0.026, 0.023, 0.032), vec3(0.28, 0.099, 0.073), relief);
        emissive = vec3(2.40, 0.41, 0.038) * lava * (0.53 + detail * 0.47);
    }
    albedo = mix(albedo, vec3(0.88, 0.92, 0.97), cloud);
    vec3 color = albedo * (0.065 + 1.02 * lambert) + atmosphere * rim * 0.23 + emissive;
    return vec4(color, min(1.0, disc_mask + rim * 0.43) * tint.a);
}

vec4 stellar_light(float radius) {
    float phase = style.y * 19.0;
    float temperature = noise(vec3(local * 17.0, phase + frame.clock.x * 0.19));
    float granules = noise(vec3(local * 48.0 + phase, frame.clock.x * 0.37));
    float disc = 1.0 - smoothstep(0.336, 0.35, radius);
    float latitude = atan(local.y, local.x);
    float threads = 0.47 + 0.30 * sin(latitude * 17.0 + phase + frame.clock.x * 0.43)
                  + 0.23 * sin(latitude * 8.0 - frame.clock.x * 0.23);
    float corona_length = max(0.0, radius - 0.31);
    float corona = exp(-corona_length * (10.4 - threads * 5.7))
        * (1.0 - smoothstep(0.52, 1.0, radius));
    float limb = 0.72 + 0.28 * sqrt(max(0.0, 1.0 - min(1.0, radius * radius / 0.12)));
    vec3 radiance = tint.rgb * (0.72 + corona * 2.45 + disc * (1.4 + temperature * 2.18 + granules * 0.5))
        * limb + disc * vec3(1.0, 0.74, 0.46);
    return vec4(radiance, tint.a * min(1.0, disc + corona * 0.60));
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
    } else if (style.x == 6.0) {
        float wave = exp(-46.0 * abs(radius - (1.0 - style.y) * 0.88 - 0.07));
        float nucleus = exp(-44.0 * radius * radius) * style.y;
        output_color = vec4(tint.rgb * (1.45 + 2.6 * nucleus), tint.a * (wave * 0.64 + nucleus));
    } else if (style.x == 7.0) {
        output_color = stellar_light(radius);
    } else if (style.x == 8.0) {
        float differential = max(fwidth(radius), 0.003);
        float orbit = 1.0 - smoothstep(differential * 0.26, differential * 1.01, abs(radius - 0.948));
        float streak = 0.66 + 0.34 * sin(atan(local.y, local.x) * 13.0 + style.y * 21.0);
        output_color = vec4(tint.rgb, tint.a * orbit * streak);
    } else {
        float tilt = smoothstep(-0.014, 0.014, local.y);
        float side = style.x == 9.0 ? 1.0 - tilt : tilt;
        float edges = smoothstep(0.51, 0.54, radius) * (1.0 - smoothstep(0.92, 0.99, radius));
        float gap = 1.0 - exp(-530.0 * (radius - 0.78) * (radius - 0.78));
        float bands = 0.53 + 0.30 * sin(radius * 71.0) + 0.17 * sin(radius * 160.0 + style.y * 3.0);
        vec3 frost = mix(tint.rgb * 0.42, tint.rgb * 1.33, smoothstep(0.0, 0.93, bands));
        bool shadow = local.x > 0.0 && abs(local.y) < 0.50;
        output_color = vec4(frost * (shadow ? 0.42 : 1.0), tint.a * side * edges * gap * bands);
    }
}
