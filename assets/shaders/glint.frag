#version 440

// A band of light on the glass, slanted like the katana's blade. It sweeps
// over the earbuds' card as they connect, and the island is born out of it
// after the cut. See qml/Glint.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float fade;         // from the edge to full light, in pixels: 0, up to it
    float middle;       // pixels from the left edge, at mid height
    float spread;       // how far the light reaches, in pixels
    float tail;         // how much further it reaches to the left
    float strength;
    float lean;         // radians
    vec4 tint;
    vec2 area;
};

void main() {
    vec2 p = qt_TexCoord0 * area;
    vec2 q = abs(p - area * 0.5) - area * 0.5 + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float inside = clamp(0.5 - d / max(fwidth(d), 0.001), 0.0, 1.0);
    if (fade > 0.0)
        inside *= smoothstep(0.0, fade, -d);

    float s = dot(p - vec2(middle, area.y * 0.5), vec2(sin(lean), cos(lean)));
    s = abs(s < 0.0 ? s / tail : s) / spread;
    float core = exp(-s * s * 9.0);
    float halo = exp(-s * 2.2);
    vec3 rgb = (tint.rgb * halo * 0.55 + mix(tint.rgb, vec3(1.0), 0.75) * core * 0.75) * strength * inside;
    // Light: as opaque as it is bright.
    fragColor = vec4(min(rgb, 1.0), min(max(rgb.r, max(rgb.g, rgb.b)), 1.0)) * qt_Opacity;
}
