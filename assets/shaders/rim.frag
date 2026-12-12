#version 440

// The edge of the glass. Light comes from above, so the rim is bright along
// the top, fades down the sides and picks up a little of the desktop again at
// the bottom; just inside it a second, softer line gives the glass its
// thickness. See qml/GlassRim.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float bevel;        // how deep the inner line fades, in pixels
    vec4 light;         // at its brightest; Qt sends colours premultiplied
    vec4 bounce;        // the light coming back from below
    vec2 area;
};

void main() {
    vec2 p = qt_TexCoord0 * area - area * 0.5;
    // Distance to the rounded outline (negative inside) and where it faces.
    vec2 q = abs(p) - area * 0.5 + radius;
    float outside = length(max(q, 0.0));
    float d = outside + min(max(q.x, q.y), 0.0) - radius;
    vec2 facing = (outside > 0.0 ? max(q, 0.0) / max(outside, 0.0001) : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0))) * sign(p);
    float pixel = max(fwidth(d), 0.001);

    float up = max(-facing.y, 0.0);
    float down = max(facing.y, 0.0);
    // The lamp hangs a little to the left.
    float lean = 1.0 - 0.28 * clamp(p.x / (area.x * 0.5), -1.0, 1.0);
    float top = (0.28 + 0.72 * up * up) * lean * (1.0 - down);
    float bottom = down * down * down * (1.0 - 0.55 * abs(p.x) / (area.x * 0.5));

    // The outermost pixel, and the glow it leaves in the glass behind it.
    float line = clamp(0.5 - d / pixel, 0.0, 1.0) * clamp((d + 1.0) / pixel + 0.5, 0.0, 1.0);
    float inner = exp(min(d + 1.0, 0.0) / bevel) * clamp(0.5 - d / pixel, 0.0, 1.0);
    fragColor = (light * top * (line + 0.13 * inner * up) + bounce * bottom * (line + 0.2 * inner)) * qt_Opacity;
}
