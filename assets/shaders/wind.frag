#version 440

// Power saver, in its round button: grass that bends as each gust goes over it
// and leaves carried along. The button is some 50 pixels: few shapes and big.
// `phase` only goes in whole multiples, so a turn of it closes. See
// qml/ModeDisc.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;        // 0 to 2 pi
    float force;        // 0 at rest, 1 a gust
    float grown;        // 0 to 1: how much of the button it fills
    float over;         // how far past the button it is drawn, for a smooth edge
    vec4 tint;          // opaque
};

// A row of grass, one blade to a cell: undoing the bend leaves them straight.
float grass(vec2 p, float cell, float tall, float bend, float seed, float px) {
    float h = p.y + 1.0;
    float up = h / tall;
    float at = (p.x - bend * up * up) / cell + seed;
    float own = fract(floor(at) * 0.618 + seed);
    float way = h / (tall * (0.66 + 0.34 * own));
    float wide = 0.46 * cell * (1.0 - way);
    return clamp((wide - abs(fract(at) - 0.5) * cell) / px + 0.5, 0.0, 1.0);
}

void main() {
    // The button is a circle of radius 1, with up above.
    vec2 p = vec2(qt_TexCoord0.x * 2.0 - 1.0, 1.0 - qt_TexCoord0.y * 2.0) * over;
    float px = max(fwidth(p.y), 0.001);
    float r = length(p);

    vec3 pale = mix(tint.rgb, vec3(0.96, 1.0, 0.62), 0.62);
    vec3 rgb = tint.rgb * mix(0.68, 0.54, smoothstep(-0.5, 0.9, p.y));

    // The gusts cross from left to right.
    float bend = 0.14 + 0.13 * sin(phase * 7.0 - p.x * 2.2) + 0.03 * sin(phase * 19.0 - p.x * 5.0) + 0.34 * force;
    float far = grass(p, 0.30, 1.02, bend * 1.1, 0.35, px);
    rgb = mix(rgb, tint.rgb * 0.86, far);

    for (int i = 0; i < 3; i++) {
        float n = float(i);
        float go = fract(phase * (4.0 + n) * 0.1591549 + n * 0.37);
        vec2 q = p - vec2(3.6 * go - 1.8, 0.66 - 0.42 * n + 0.10 * sin(go * 12.0 + n));
        float angle = 0.9 * sin(go * 15.0 + n * 2.0) - 0.3;
        float c = cos(angle);
        float s = sin(angle);
        q = vec2(c * q.x + s * q.y, c * q.y - s * q.x);
        // Two circles that cross: pointed at both ends.
        float leaf = 0.29 - length(vec2(q.x, abs(q.y) + 0.18));
        rgb = mix(rgb, pale, clamp(leaf / px + 0.5, 0.0, 1.0));
    }

    float near = grass(p, 0.37, 0.70, bend * 0.8, 0.10, px);
    rgb = mix(rgb, mix(tint.rgb, pale, 0.75 * clamp(p.y + 1.0, 0.0, 1.0)), near);

    // Darker behind the icon.
    rgb *= mix(0.64, 1.0, smoothstep(0.28, 0.72, r));
    fragColor = vec4(rgb, 1.0) * (clamp((grown - r) / px + 0.5, 0.0, 1.0) * qt_Opacity);
}
