#version 440

// The silhouette of the notch: a body that hangs from the top edge of the
// screen, joined to that edge by a concave curve at each side. As it comes off
// (`detach`) its top corners round, the curves shrink and what still holds it
// narrows towards the middle until it lets go. Filled from `fill`, at the top,
// to `base`. Its outside can be lit (`light`): never its inside, where a line
// would eat the margins of what it holds. See qml/NotchSurface.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;       // of the bottom corners
    float ear;          // of the curves that join it to the edge
    float detach;       // 0 part of the edge, 1 on its own
    float edge;         // from the body's top up to that edge, in pixels
    float overhang;     // how far it is drawn above the body
    float reach;        // how far the light gets, in pixels; 0 for none
    vec4 fill;          // Qt sends colours premultiplied
    vec4 base;
    vec4 light;
    vec2 area;
    vec2 body;          // size of the body
};

void main() {
    // From the middle of the body's top side.
    vec2 p = qt_TexCoord0 * area - vec2(area.x * 0.5, overhang);
    float off = clamp(detach, 0.0, 1.0);

    float corner = p.y < body.y * 0.5 ? radius * off : radius;
    vec2 q = abs(p - vec2(0.0, body.y * 0.5)) - body * 0.5 + corner;
    float card = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;

    // The edge is everything above its line. Where the two meet they are
    // joined by an arc of radius `curve`.
    float screen = p.y + edge;
    float side = min(abs(p.x) / (body.x * 0.5), 1.0);
    float curve = ear * (1.0 - off) * (1.0 - 0.7 * off * side * side);
    float d = max(curve, min(card, screen)) - length(max(curve - vec2(card, screen), 0.0));

    // The distance is in this item's pixels: their size on the screen comes
    // from the place, not from `d`, which jumps where its formula changes.
    float pixel = max(fwidth(p.y), 0.001);
    float inside = clamp(0.5 - d / pixel, 0.0, 1.0);
    vec4 matter = mix(fill, base, smoothstep(0.0, 1.0, clamp(p.y / body.y, 0.0, 1.0)));
    // A grain of noise keeps the long gradient from banding.
    float grain = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    matter += step(0.001, distance(fill, base)) * vec4(0.0, 0.0, 0.0, grain / 255.0);
    fragColor = matter * inside;

    // Bright where it touches the outline, then a haze. Beside the notch it
    // goes out along the curves: the edge of the screen is not lit.
    if (reach > 0.0) {
        float away = clamp(d / reach, 0.0, 1.0);
        float haze = 0.9 * exp(-max(d, 0.0) / 1.4) + 0.6 * (1.0 - away) * (1.0 - away);
        float aside = clamp((abs(p.x) - body.x * 0.5) / max(ear + reach * 0.5, 1.0), 0.0, 1.0);
        haze *= mix(1.0 - aside * aside * (3.0 - 2.0 * aside), 1.0, off);
        fragColor += light * min(haze, 1.0) * (1.0 - away) * (1.0 - inside);
    }
    fragColor *= qt_Opacity;
}
