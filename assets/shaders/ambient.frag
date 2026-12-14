#version 440

// Light from the cover's accent, pooled around the artwork: an elliptical
// gradient cut by the card's rounded outline, in a single pass. See
// qml/AmbientGlow.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float fade;         // from the edge to full light, in pixels: 0, up to it
    vec4 tint;          // opaque
    vec2 area;
    vec2 pool;          // half axes of the light
    vec2 source;        // where it comes from
};

void main() {
    vec2 at = qt_TexCoord0 * area;
    float far = length((at - source) / pool);
    float light = far < 0.55 ? mix(0.26, 0.08, far / 0.55) : mix(0.08, 0.0, min((far - 0.55) / 0.45, 1.0));

    vec2 q = abs(at - area * 0.5) - area * 0.5 + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float inside = clamp(0.5 - d / max(fwidth(d), 0.001), 0.0, 1.0);
    if (fade > 0.0)
        inside *= smoothstep(0.0, fade, -d);
    fragColor = vec4(tint.rgb, 1.0) * light * inside * qt_Opacity;
}
