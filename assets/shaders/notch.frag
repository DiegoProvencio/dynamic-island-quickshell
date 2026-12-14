#version 440

// The silhouette of the notch: a body that hangs from the top edge of the
// screen, round at the bottom, joined to that edge by a concave curve at each
// side. Filled, with a line along its outline when it has a colour. See
// qml/NotchSurface.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;       // of the bottom corners
    float ear;          // of the curves that join it to the edge
    float overhang;     // how far it goes on above the edge, in pixels
    float line;         // width of the line
    vec4 fill;          // Qt sends colours premultiplied
    vec4 stroke;
    vec2 area;
    vec2 body;          // size of the body
};

void main() {
    // From the middle of the body's top side.
    vec2 p = qt_TexCoord0 * area - vec2(area.x * 0.5, overhang);
    float side = abs(p.x) - body.x * 0.5;

    float d;
    if (p.y < ear) {
        // Outside the circle that bites into the corner; above the edge it
        // goes straight up from the tip of the curve.
        d = p.y < 0.0 ? side - ear
            : side < ear ? ear - length(vec2(side - ear, p.y - ear))
            : length(vec2(side - ear, p.y));
    } else {
        vec2 q = vec2(side, p.y - body.y) + radius;
        d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    }
    // The distance is in this item's pixels: their size on the screen comes
    // from the place, not from `d`, which jumps where its formula changes.
    float pixel = max(fwidth(p.y), 0.001);
    float inside = clamp(0.5 - d / pixel, 0.0, 1.0);
    float lined = clamp((d + line) / pixel + 0.5, 0.0, 1.0);
    fragColor = mix(fill, stroke + fill * (1.0 - stroke.a), lined) * inside * qt_Opacity;
}
