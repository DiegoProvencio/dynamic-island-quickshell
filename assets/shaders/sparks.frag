#version 440

// One spark: a white-hot thread with a little of the blade's colour around it.
// See sparks.vert.

layout(location = 0) in vec2 spot;
layout(location = 1) in vec4 streak;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float clock;
    float lean;
    float margin;
    vec4 beats;
    vec4 island;
    vec4 tint;
    vec2 area;
    float columns;
};

void main() {
    // The quads that only join one spark to the next.
    if (mod(floor(streak.w), 2.0) > 0.5)
        discard;
    float beyond = max(max(-spot.x, spot.x - streak.x), 0.0);
    float d2 = beyond * beyond + spot.y * spot.y;
    float behind = clamp(spot.x / streak.x, 0.0, 1.0);
    float fade = streak.y;
    vec3 heart = mix(tint.rgb, vec3(1.0), streak.z > 0.5 ? 0.3 : 0.3 + 0.7 * fade);
    vec3 glow = fade * (1.0 - 0.75 * behind)
        * (heart * 1.5 * exp(-d2 / 0.42) + tint.rgb * 0.24 * exp(-sqrt(d2) / 2.0));
    glow = 1.0 - exp(-glow * 1.35);
    fragColor = vec4(glow, max(glow.r, max(glow.g, glow.b))) * qt_Opacity;
}
