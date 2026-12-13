#version 440
// The bars of the spectrum, all of them in one draw: capsules whose height is
// their level, quiet ones dimmer, each lighter towards both tips.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float count;        // of bars, 16 at most
    float gap;
    float low;          // height of a silent bar, and of the loudest
    float high;
    float gain;         // height per unit of level
    float rest;         // 1: as the levels say, 0: all silent
    float margin;       // room around the bars for their soft edges
    vec2 area;          // of the bars, without it
    mat4 bars;          // one level each, row by row
    vec4 primary;
    vec4 secondary;
    vec4 tertiary;
};

// QColor::lighter(118): more value and, past white, less saturation.
vec3 lighter(vec3 c) {
    float top = max(c.r, max(c.g, c.b));
    float spread = top - min(c.r, min(c.g, c.b));
    if (spread <= 0.0)
        return vec3(min(1.0, top * 1.18));
    float value = top * 1.18;
    float saturation = max(0.0, spread / top - max(0.0, value - 1.0));
    return min(1.0, value) * (1.0 - saturation * (top - c) / spread);
}

void main() {
    vec2 p = qt_TexCoord0 * (area + 2.0 * margin) - margin;
    float width = max(1.0, (area.x - (count - 1.0) * gap) / count);
    float index = clamp(floor((p.x + 0.5 * gap) / (width + gap)), 0.0, count - 1.0);
    // Without indexing by a variable, which OpenGL ES 2 may refuse.
    float row = floor(index / 4.0);
    vec4 inColumn = vec4(equal(vec4(index - 4.0 * row), vec4(0.0, 1.0, 2.0, 3.0)));
    vec4 inRow = vec4(equal(vec4(row), vec4(0.0, 1.0, 2.0, 3.0)));
    float level = dot(bars * inColumn, inRow);

    float height = low + (max(low, min(high, level * gain)) - low) * rest;
    float energy = clamp((height - low) / max(1.0, high - low), 0.0, 1.0);

    vec2 half_ = 0.5 * vec2(width, height);
    vec2 q = p - vec2(index * (width + gap) + half_.x, 0.5 * area.y);
    float radius = min(half_.x, half_.y);
    vec2 d = abs(q) - half_ + radius;
    float edge = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - radius;
    float cover = clamp(0.5 - edge / fwidth(p.y), 0.0, 1.0);

    float t = count <= 1.0 ? 0.5 : index / (count - 1.0);
    vec4 tone = t < 0.5 ? mix(primary, secondary, t * 2.0) : mix(secondary, tertiary, t * 2.0 - 1.0);
    tone.rgb /= max(tone.a, 0.001);  // Qt sends colours premultiplied
    vec3 ink = mix(tone.rgb, lighter(tone.rgb), clamp(abs(q.y) / half_.y, 0.0, 1.0));
    fragColor = vec4(ink, 1.0) * (tone.a * cover * (0.55 + 0.45 * energy) * qt_Opacity);
}
