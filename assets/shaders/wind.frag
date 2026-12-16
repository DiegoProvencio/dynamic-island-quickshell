#version 440

// Power saver's background: a breeze over a meadow. Grass that bends as each
// gust goes over it, leaves carried along and the air itself, in thin lines.
// Cut by the card's rounded outline. See qml/PowerScene.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float time;         // goes faster in a gust
    float force;        // 0 still, 1 a gust
    float grown;        // 0 to 1, as the meadow comes up
    vec4 tint;          // opaque
    vec2 area;
};

float hash(float n) { return fract(sin(n * 91.3458 + 4.17) * 47453.5453); }

// How far the wind pushes here: waves that cross the meadow.
float wind(float x) {
    return (0.35 + 0.65 * force)
        * (0.55 + 0.45 * sin(x * 0.016 - time * 1.9)) + 0.12 * sin(x * 0.07 - time * 4.3);
}

// One row of grass: how much of this point it covers, and how high up its
// blade it is.
vec2 grass(vec2 p, float cell, float tall, float seed) {
    float h = area.y - p.y;
    float up = clamp(h / tall, 0.0, 1.0);
    // Undoing the bend here leaves straight blades to look for.
    float x = p.x - wind(p.x + seed * 37.0) * tall * 0.62 * up * up;
    float at = floor(x / cell);
    float cover = 0.0;
    for (int i = -1; i <= 1; i++) {
        float n = at + float(i);
        float own = hash(n + seed * 53.0);
        float top = tall * (0.5 + 0.5 * own) * grown;
        float way = h / max(top, 1.0);
        float middle = (n + 0.5 + 0.5 * (hash(n * 1.7 + seed) - 0.5)) * cell + (own - 0.5) * 9.0 * way * way;
        float half_ = 1.9 * (1.0 - way);
        cover = max(cover, clamp(half_ - abs(x - middle) + 0.5, 0.0, 1.0) * step(way, 1.0));
    }
    return vec2(cover, up);
}

void main() {
    vec2 p = qt_TexCoord0 * area;
    vec2 q = abs(p - area * 0.5) - area * 0.5 + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float inside = clamp(0.5 - d / max(fwidth(p.y), 0.001), 0.0, 1.0);

    float low = p.y / area.y;
    vec3 deep = tint.rgb * vec3(0.30, 0.52, 0.42);
    vec3 pale = mix(tint.rgb, vec3(0.93, 1.0, 0.80), 0.55);

    // The air: green light that lies on the ground.
    float air = grown * (0.05 + 0.26 * low * low);
    vec4 sum = vec4(tint.rgb * air, air);

    // Lines of wind: each one draws itself along a path and lets go of it.
    for (int i = 0; i < 5; i++) {
        float n = float(i);
        float span = area.x + 260.0;
        float go = time * (46.0 + 18.0 * hash(n + 2.0)) + n * span * 0.37;
        float turn = floor(go / span);
        float head = mod(go, span) - 20.0;
        float base = area.y * (0.10 + 0.62 * hash(n * 3.1 + turn * 1.3));
        float y = base + 11.0 * sin(p.x * 0.021 + n * 2.0 + turn) + 4.0 * sin(p.x * 0.043 - n);
        float behind = (head - p.x) / (90.0 + 70.0 * hash(n + turn));
        float along = smoothstep(0.0, 0.12, behind) * (1.0 - smoothstep(0.35, 1.0, behind));
        float line = clamp(1.15 - abs(p.y - y), 0.0, 1.0) * along * (0.10 + 0.20 * force) * grown;
        sum = vec4(mix(pale, vec3(1.0), 0.4), 1.0) * line + sum * (1.0 - line);
    }

    // The meadow, from the far row to the near one.
    vec2 far = grass(p, 7.0, 62.0, 1.0);
    float a = far.x * 0.34 * (1.0 - 0.45 * far.y);
    sum = vec4(mix(deep, tint.rgb, 0.35 + 0.4 * far.y), 1.0) * a + sum * (1.0 - a);
    vec2 mid = grass(p, 9.0, 44.0, 2.0);
    a = mid.x * 0.52 * (1.0 - 0.35 * mid.y);
    sum = vec4(mix(deep, tint.rgb, 0.45 + 0.55 * mid.y), 1.0) * a + sum * (1.0 - a);
    vec2 near = grass(p, 11.0, 27.0, 3.0);
    a = near.x * 0.72;
    sum = vec4(mix(deep, mix(tint.rgb, pale, 0.5), 0.3 + 0.7 * near.y), 1.0) * a + sum * (1.0 - a);

    // Leaves, each at its own pace and turning as it goes.
    for (int i = 0; i < 8; i++) {
        float n = float(i);
        float span = area.x + 60.0;
        float go = time * (30.0 + 34.0 * hash(n + 11.0)) + n * span * 0.29;
        float turn = floor(go / span);
        float own = hash(n * 2.3 + turn * 7.1);
        vec2 at = vec2(mod(go, span) - 30.0, 0.0);
        at.y = area.y * (0.08 + 0.72 * own) + 11.0 * sin(at.x * 0.024 + own * 6.0) + 5.0 * sin(time * 1.7 + n);
        float angle = 0.9 * sin(time * (1.1 + own) + n * 2.0) + 0.35;
        vec2 r = p - at;
        r = vec2(cos(angle) * r.x + sin(angle) * r.y, cos(angle) * r.y - sin(angle) * r.x);
        // It shows its edge as it rolls.
        r.y /= 0.45 + 0.55 * abs(cos(time * (0.9 + own) + n));
        float size = 4.6 + 2.6 * hash(n + 5.0);
        // Two circles that cross: pointed at both ends.
        float leaf = length(vec2(r.x, abs(r.y) + size * 0.85)) - size * 1.312;
        float cover = clamp(0.5 - leaf, 0.0, 1.0);
        float vein = clamp(1.0 - abs(r.y) * 1.6, 0.0, 1.0) * 0.35;
        vec3 ink = mix(mix(tint.rgb, pale, hash(n + turn)), deep, vein);
        a = cover * 0.85 * grown;
        sum = vec4(ink, 1.0) * a + sum * (1.0 - a);
    }
    fragColor = sum * inside * qt_Opacity;
}
