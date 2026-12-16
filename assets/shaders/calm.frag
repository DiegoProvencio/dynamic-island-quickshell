#version 440

// Balanced, in its round button: still water, in three slow waves with the
// light lying on them. `phase` only goes in whole multiples, so a turn of it
// closes. See qml/ModeDisc.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;        // 0 to 2 pi
    float force;        // 0 at rest, 1 stirred
    float grown;        // 0 to 1: how much of the button it fills
    float over;         // how far past the button it is drawn, for a smooth edge
    vec4 tint;          // opaque
};

void main() {
    // The button is a circle of radius 1, with up above.
    vec2 p = vec2(qt_TexCoord0.x * 2.0 - 1.0, 1.0 - qt_TexCoord0.y * 2.0) * over;
    float px = max(fwidth(p.y), 0.001);
    float r = length(p);

    vec3 pale = mix(tint.rgb, vec3(0.88, 1.0, 1.0), 0.72);
    vec3 rgb = tint.rgb * mix(0.60, 0.52, smoothstep(0.1, 0.9, p.y));

    // From the far wave to the near one, each lighter than the last.
    for (int i = 0; i < 3; i++) {
        float n = float(i);
        float way = 1.0 - 2.0 * mod(n, 2.0);
        float top = 0.30 - 0.45 * n
            + (0.055 + 0.07 * force) * sin(p.x * (3.4 - 0.5 * n) + way * phase * (3.0 + n) + n * 2.1);
        float deep = top - p.y;
        float under = clamp(deep / px + 0.5, 0.0, 1.0);
        rgb = mix(rgb, tint.rgb * (0.70 + 0.16 * n), under);
        // The light: a line along the crest, brighter where it reflects.
        float off = p.x - 0.45 * way * cos(phase * (1.0 + n) + n);
        float glint = 0.20 + 0.58 * exp(-7.0 * off * off);
        rgb = mix(rgb, pale, under * glint * (1.0 - smoothstep(0.05, 0.14, deep)));
    }

    // Darker behind the icon.
    rgb *= mix(0.70, 1.0, smoothstep(0.28, 0.72, r));
    fragColor = vec4(rgb, 1.0) * (clamp((grown - r) / px + 0.5, 0.0, 1.0) * qt_Opacity);
}
