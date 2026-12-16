#version 440

// Performance, in its round button: a fire that comes up from below, higher at
// the sides than under the icon, and a few sparks. `phase` only goes in whole
// multiples, so a turn of it closes. See qml/ModeDisc.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;        // 0 to 2 pi
    float force;        // 0 at rest, 1 a flare
    float grown;        // 0 to 1: how much of the button it fills
    float over;         // how far past the button it is drawn, for a smooth edge
    vec4 tint;          // opaque
};

// A row of tongues, one to a cell: full below and ending in a point.
float flames(vec2 p, float cell, float tall, float pace, float seed, float px) {
    float at = p.x / cell + seed;
    float n = floor(at);
    float own = 0.80 + 0.20 * sin(phase * pace + n * 2.4 + seed);
    float way = max(p.y + 1.0, 0.0) / (tall * own);
    float wide = 0.54 * cell * (1.0 - way * way);
    return clamp((wide - abs(at - n - 0.5) * cell) / px + 0.5, 0.0, 1.0);
}

void main() {
    // The button is a circle of radius 1, with up above.
    vec2 p = vec2(qt_TexCoord0.x * 2.0 - 1.0, 1.0 - qt_TexCoord0.y * 2.0) * over;
    float px = max(fwidth(p.y), 0.001);
    float r = length(p);

    vec3 gold = mix(tint.rgb, vec3(1.0, 0.90, 0.40), 0.80);
    vec3 rgb = tint.rgb * mix(vec3(0.84, 0.62, 0.6), vec3(0.58, 0.34, 0.5), smoothstep(-0.6, 0.8, p.y));

    // The hot air twists them, more the higher they are.
    float up = p.y + 1.0;
    vec2 q = vec2(p.x + 0.11 * up * sin(p.y * 4.5 - phase * 23.0), p.y);
    float tall = (0.78 + 0.55 * p.x * p.x) * (1.0 + 0.45 * force);
    rgb = mix(rgb, mix(tint.rgb, gold, 0.28), flames(q, 0.60, 1.45 * tall, 29.0, 0.5, px));
    rgb = mix(rgb, gold, flames(q, 0.46, 0.80 * tall, 37.0, 0.0, px));

    for (int i = 0; i < 3; i++) {
        float n = float(i);
        float go = fract(phase * (11.0 + 2.0 * n) * 0.1591549 + n * 0.37);
        vec2 at = vec2(0.62 * (n - 1.0) + 0.12 * sin(go * 8.0 + n), 1.9 * go - 0.8);
        float spot = 0.085 * (1.0 - 0.5 * go) - length(p - at);
        rgb = mix(rgb, gold, clamp(spot / px + 0.5, 0.0, 1.0) * (1.0 - go * go));
    }

    // Darker behind the icon.
    rgb *= mix(0.68, 1.0, smoothstep(0.28, 0.72, r));
    fragColor = vec4(rgb, 1.0) * (clamp((grown - r) / px + 0.5, 0.0, 1.0) * qt_Opacity);
}
