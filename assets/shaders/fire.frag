#version 440

// Performance's background: a fire along the bottom of the card, with its
// embers. Cut by the card's rounded outline. See qml/PowerScene.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float time;         // goes faster as it flares
    float force;        // 0 at rest, 1 a flare
    float grown;        // 0 to 1, as it catches
    vec4 tint;          // opaque
    vec2 area;
};

float hash(float n) { return fract(sin(n * 91.3458 + 4.17) * 47453.5453); }
float hash2(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
        mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How much fire there is here: 0 outside, more the further from the outline of
// the tongues. They lean and split as they go up, and end in a point.
float flame(vec2 p, float tall, float wide, float pace, float seed) {
    float h = (area.y - p.y) / tall;
    float rise = time * pace;
    vec2 at = vec2(p.x / wide + seed, p.y / (wide * 2.6) + rise);
    // The hot air twists what is above it.
    at.x += (noise(vec2(p.x / wide * 0.7 + seed * 3.0, p.y / wide * 0.6 + rise * 1.3)) - 0.5) * 1.3 * min(h, 1.2);
    float tongues = 0.68 * noise(at) + 0.32 * noise(at * vec2(2.3, 1.9) + 7.0);
    // Lower and higher places that wander along the bottom.
    float bed = 0.72 + 0.5 * noise(vec2(p.x / (wide * 3.4) - rise * 0.16, rise * 0.22 + seed));
    return smoothstep(0.16, 0.92, tongues) * bed * 1.5 - pow(max(h, 0.0), 0.8);
}

void main() {
    vec2 p = qt_TexCoord0 * area;
    vec2 q = abs(p - area * 0.5) - area * 0.5 + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float inside = clamp(0.5 - d / max(fwidth(p.y), 0.001), 0.0, 1.0);

    vec3 ember = tint.rgb * vec3(0.78, 0.30, 0.35);
    vec3 gold = mix(tint.rgb, vec3(1.0, 0.86, 0.42), 0.68);
    float low = p.y / area.y;
    float size = grown * (1.0 + 0.35 * force);

    // The glow it throws on the card.
    float heat = grown * (0.05 + 0.34 * low * low) * (0.92 + 0.08 * sin(time * 5.0) * sin(time * 3.1));
    vec4 sum = vec4(mix(ember, tint.rgb, low) * heat, heat);

    // Brighter along the outline than inside, for what is written there.
    float back = flame(p, 104.0 * size + 1.0, 34.0, 0.62, 3.0);
    float body = smoothstep(0.0, 0.22, back);
    float a = body * mix(0.42, 0.26, smoothstep(0.1, 0.8, back));
    sum = vec4(mix(ember, tint.rgb, 0.35 * body), 1.0) * a + sum * (1.0 - a);
    float front = flame(p, 56.0 * size + 1.0, 21.0, 0.95, 11.0);
    body = smoothstep(0.0, 0.10, front);
    float core = smoothstep(0.06, 0.55, front);
    a = body * mix(0.74, 0.34, core);
    sum = vec4(mix(gold, tint.rgb, 0.25 + 0.75 * core), 1.0) * a + sum * (1.0 - a);

    // Embers, from the fire up until they go out.
    for (int i = 0; i < 14; i++) {
        float n = float(i);
        float go = time * (0.16 + 0.16 * hash(n + 1.0)) + hash(n + 9.0);
        float turn = floor(go);
        float life = go - turn;
        float own = hash(n * 3.7 + turn * 5.3);
        vec2 at = vec2(area.x * own + 12.0 * sin(life * 7.0 + n) * life,
            area.y * (1.02 - life * (0.65 + 0.45 * hash(n + turn))));
        float far = length(p - at);
        float dim = grown * smoothstep(0.0, 0.1, life) * (1.0 - life) * (0.75 + 0.25 * sin(time * 9.0 + n * 4.0));
        float spot = clamp(1.7 * (1.0 - 0.45 * life) - far, 0.0, 1.0);
        a = min(1.0, spot + 0.3 * exp(-far * far / 14.0)) * dim;
        sum = vec4(gold, 1.0) * a + sum * (1.0 - a);
    }
    fragColor = sum * inside * qt_Opacity;
}
