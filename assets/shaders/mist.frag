#version 440

// The mist that a scene of the power mode's button leaves in: a few wide, soft
// wisps that drift and open as they thin out, never so thick that the scene
// is not seen going back. See qml/ModeDisc.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;         // 0 to 1: how far it is in its turn
    float over;         // how far past the button it is drawn, for a smooth edge
    vec4 tint;          // opaque
};

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
        mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void main() {
    // The button is a circle of radius 1, with up above.
    vec2 p = vec2(qt_TexCoord0.x * 2.0 - 1.0, 1.0 - qt_TexCoord0.y * 2.0) * over;
    float px = max(fwidth(p.y), 0.001);
    float r = length(p);

    // Longer than tall, and from where they are well spread over the button. The
    // small ones go faster, so the shapes change too.
    vec2 q = p * vec2(1.9, 3.0) / (1.0 + 0.35 * time);
    float cloud = 0.64 * noise(q + vec2(20.9, 1.4) - vec2(0.70, 0.25) * time)
        + 0.36 * noise(q * 2.0 + vec2(10.5, 8.5) - vec2(1.70, 0.60) * time);
    float thick = mix(0.10, 0.58, smoothstep(0.30, 0.72, cloud));
    // Thinner in the middle, where the scene shrinks.
    thick *= mix(0.70, 1.0, smoothstep(0.15, 0.80, r));
    // It comes soon and goes slowly.
    thick *= smoothstep(0.0, 0.35, time) * (1.0 - smoothstep(0.35, 1.0, time));

    vec3 rgb = mix(tint.rgb, vec3(1.0), 0.75);
    fragColor = vec4(rgb, 1.0) * (thick * clamp((1.0 - r) / px + 0.5, 0.0, 1.0) * qt_Opacity);
}
