#version 440

// The charge of the battery, as water: the tide comes in from the left up to
// the level, and its edge never stands still. Charging, currents of light run
// to the shore, slanted like the katana's blade. See qml/BatteryTide.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float level;        // where the shore is, in pixels from the left
    float phase;        // 0 to 2 pi; only whole multiples of it, so it closes
    float swell;        // height of the waves, in pixels
    float flow;         // 0, or 1 while it charges
    vec4 tint;
    vec2 area;
};

// How far in the water is at this height.
float shore(float y, float turn) {
    return level
        + swell * (0.62 * sin(y * 0.085 + phase * 5.0 + turn) + 0.38 * sin(y * 0.15 - phase * 8.0 + turn * 2.0));
}

void main() {
    vec2 p = qt_TexCoord0 * area;
    vec2 q = abs(p - area * 0.5) - area * 0.5 + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float inside = clamp(0.5 - d, 0.0, 1.0);

    float front = shore(p.y, 0.0);
    float behind = shore(p.y, 2.4) + swell * 1.3;
    float water = clamp(front - p.x + 0.5, 0.0, 1.0);
    float wash = clamp(behind - p.x + 0.5, 0.0, 1.0);

    // Deeper towards the shore, with slow lights under the surface.
    float way = clamp(p.x / max(level, 1.0), 0.0, 1.0);
    float light = sin(p.x * 0.031 + p.y * 0.05 - phase * 4.0) * sin(p.x * 0.017 - p.y * 0.06 + phase * 3.0);
    float body = mix(0.34, 0.74, way * way) + 0.07 * light;
    float crest = exp(-max(front - p.x, 0.0) / 2.4) * 0.34;

    // 61 degrees, the blade's.
    float along = p.x * 0.875 + p.y * 0.485;
    float band = pow(0.5 + 0.5 * cos(along * 0.052 - phase * 14.0), 7.0);
    float current = flow * band * mix(0.1, 0.42, way);

    float alpha = max(wash * 0.2, water * min(body + crest + current, 0.95));
    vec3 rgb = mix(tint.rgb, vec3(1.0), water * min(crest * 0.9 + current * 0.45, 0.6));
    fragColor = vec4(rgb, 1.0) * (alpha * inside * qt_Opacity);
}
