#version 440

// The katana cut, drawn in one pass from a frozen picture of the island: the
// blade, its light on the glass and the two halves coming apart with hot
// edges (the sparks are in sparks.vert). Everything follows from `clock`, so
// any instant can be drawn on its own. `make shaders` compiles it; see
// qml/DisconnectEffect.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float clock;        // milliseconds since the island was frozen
    float lean;         // blade angle from the horizontal, in radians
    float margin;       // clear border around the island in its picture
    vec4 beats;         // strike, sweep, part, end: milliseconds
    vec4 island;        // x, y, width and height in the area, in pixels
    vec4 tint;
    vec2 area;
};
layout(binding = 1) uniform sampler2D source;

// How much the stroke bows: a swing is an arc, not a ruler line.
const float BOW = 0.00055;
// The blade comes from beyond the top edge and leaves below the island.
const float ENTRY = 150.0;
const float EXIT = 128.0;

vec2 centre, along, across;
float pixel;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
        mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float outCubic(float x) { x = 1.0 - clamp(x, 0.0, 1.0); return 1.0 - x * x * x; }
vec2 turned(vec2 v, float angle) {
    float c = cos(angle), s = sin(angle);
    return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// Distance to the cut: negative on the left half, positive on the right one.
float cutDistance(vec2 p) {
    vec2 r = p - centre;
    float s = dot(r, along);
    return dot(r, across) + BOW * s * s;
}

// Where the point of the blade is along the cut, and where its wake ends.
float bladeHead(float t) { return mix(ENTRY, -EXIT, outCubic((t - beats.x) / beats.y)); }
float bladeTail(float t) {
    float x = clamp((t - beats.x - beats.y * 0.3) / (beats.y * 2.1), 0.0, 1.0);
    return mix(ENTRY, -EXIT, x * x * (3.0 - 2.0 * x));
}

// One half as it is at time `t`: colour premultiplied, light in `glow`.
vec4 shard(vec2 p, float side, float t, inout vec3 glow) {
    // The upper half slides down the blade first. Once it has slipped they
    // come apart, and the lower one falls after it.
    float s = max(0.0, t - beats.z) * 0.001;
    float struck = smoothstep(beats.x + beats.y * 0.3, beats.x + beats.y * 0.6, t);
    float slip = s * s / (s + 0.1);
    float apart = max(0.0, s - 0.075);
    apart = apart * apart / (apart + 0.1);

    vec2 move = across * side * (0.7 * struck + 165.0 * apart)
        + (side < 0.0 ? -along * 150.0 * slip : along * 34.0 * slip * (1.0 - s))
        + vec2(0.0, (side < 0.0 ? 90.0 : 400.0) * apart * apart * 2.0);
    float turn = side * (0.4 * apart + 0.5 * apart * apart);
    float tip = min(1.0, 1.7 * apart);

    vec2 pivot = centre + across * side * island.z * 0.2;
    vec2 q = turned(p - pivot - move, -turn);
    // It also turns about the blade, away from the eye.
    float w = dot(q, across) / cos(tip);
    q = pivot + across * w + along * dot(q, along) * (1.0 + 0.0016 * side * w * sin(tip));

    float edge = cutDistance(q) * side;
    // Whole until the blow: two soft edges together would show a seam.
    float cut = t < beats.x + beats.y * 0.3 ? step(side, 0.0) : smoothstep(-0.5 * pixel, 0.5 * pixel, edge);
    vec2 uv = (q - island.xy + margin) / (island.zw + 2.0 * margin);
    if (cut <= 0.0 || uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0)
        return vec4(0.0);
    vec4 glass = texture(source, uv) * cut;

    // Breaks up from the far end towards the cut, so the bud goes last.
    float gone = clamp((s - 0.12) / 0.42, 0.0, 1.0);
    if (gone > 0.0) {
        float far = clamp(edge / (island.z * 0.5), 0.0, 1.0);
        float grain = 0.55 * noise(q * 0.95) + 0.45 * noise(q * vec2(0.05, 0.09) + 7.0);
        float hold = grain * 0.34 + (1.0 - far) * 0.66 - gone * 1.1 + 0.06;
        float burning = smoothstep(0.045, 0.0, abs(hold - 0.02)) * glass.a;
        glow += burning * (1.0 - gone) * mix(tint.rgb, vec3(1.0), 0.45) * 1.1;
        glass *= smoothstep(0.0, 0.03, hold) * (1.0 - 0.8 * gone * gone);
    }

    // The cut edge, white hot and cooling. It lights up as the blade passes.
    vec2 r = q - centre;
    float lit = smoothstep(bladeHead(t) - 3.0, bladeHead(t) + 8.0, dot(r, along));
    float heat = lit * exp(-max(0.0, t - beats.x - beats.y) / 300.0);
    float d = abs(edge);
    vec3 hot = mix(tint.rgb, vec3(1.0), 0.75);
    glow += glass.a * heat * (hot * exp(-d * d / 1.3) + tint.rgb * (0.55 * exp(-d / 4.0) + 0.3 * exp(-d / 20.0)));
    // A sheen crosses the glass as it tips.
    float sheen = exp(-pow((edge - 330.0 * apart) / 15.0, 2.0)) * sin(tip) * 0.42;
    glow += glass.a * sheen * vec3(1.0);
    return glass;
}

void main() {
    centre = island.xy + island.zw * 0.5;
    along = vec2(cos(lean), -sin(lean));
    across = vec2(sin(lean), cos(lean));
    vec2 p = qt_TexCoord0 * area;
    pixel = max(fwidth(p.x), 0.001);
    float t = clock;
    float strike = beats.x, sweep = beats.y;
    float since = (t - strike - sweep * 0.45) * 0.001;   // seconds since the island was hit

    // The island draws in its breath, then takes the blow.
    float breath = smoothstep(0.0, strike * 0.8, t) * (1.0 - smoothstep(strike, strike + 40.0, t));
    vec2 knock = since > 0.0 ? -along * 3.4 * exp(-since * 15.0) * cos(since * 62.0) : vec2(0.0);
    vec2 still = p - knock;
    still = centre + (still - centre) / (1.0 - breath * vec2(0.022, 0.07));

    // The halves, blurred by their own movement.
    vec3 glow = vec3(0.0);
    vec4 body = vec4(0.0);
    float taps = t < beats.z ? 1.0 : 5.0;
    for (int i = 0; i < 5; i++) {
        if (float(i) >= taps)
            break;
        float at = t - float(i) * 2.6;
        vec4 left = shard(still, -1.0, at, glow);
        vec4 right = shard(still, 1.0, at, glow);
        body += left + right * (1.0 - left.a);
    }
    body /= taps;
    glow /= taps;
    // The light goes out just before the strike.
    body.rgb *= 1.0 - 0.38 * breath;

    vec2 r = p - centre;
    float s = dot(r, along);
    float w = cutDistance(p);

    // Blade: a sliver of light, pointed ahead, with a long wake. Each colour
    // sits a hair apart, as through the edge of a lens.
    if (t > strike && t < strike + sweep * 2.6) {
        float head = bladeHead(t), tail = bladeTail(t);
        float run = max(tail - head, 1.0);
        float v = clamp((s - head) / run, 0.0, 1.0);
        float beyond = max(max(head - s, s - tail), 0.0);
        float thick = 3.6 * pow(v, 0.38) * pow(1.0 - v, 1.15) * smoothstep(0.0, 60.0, run);
        vec3 off = abs(w + vec3(-0.7, 0.0, 0.7));
        vec3 core = smoothstep(vec3(thick + 0.8), vec3(max(thick - 0.8, 0.0)), off) * smoothstep(2.0, 0.0, beyond) * smoothstep(4.0, 45.0, run);
        float out1 = length(vec2(max(abs(w) - thick, 0.0), beyond));
        float strength = smoothstep(0.0, 50.0, run) * (0.35 + 0.65 * (1.0 - v));
        glow += core + tint.rgb * strength * (0.85 * exp(-out1 / 3.4) + 0.4 * exp(-out1 / 15.0));
    }

    // The seam: while nothing moves yet, light shows through the cut.
    float seam = smoothstep(strike + sweep * 0.4, strike + sweep * 0.7, t) * (1.0 - smoothstep(beats.z - 10.0, beats.z + 90.0, t));
    if (seam > 0.0) {
        float within = smoothstep(1.0, -1.0, abs(r.y) - island.w * 0.5);
        glow += seam * within * mix(tint.rgb, vec3(1.0), 0.8) * exp(-w * w / 0.9);
    }

    // Its flash, thrown on the glass on both sides.
    if (since > 0.0) {
        float flash = exp(-since * 13.0);
        glow += body.a * flash * mix(tint.rgb, vec3(1.0), 0.45) * (0.75 * exp(-abs(w) / 17.0) + 0.3 * exp(-abs(w) / 70.0));
    }

    // The gleam of the edge being drawn, where the blade will come in.
    float gleam = (t - strike * 0.3) / (strike * 0.75);
    if (gleam > 0.0 && gleam < 1.0) {
        float size = sin(gleam * 3.14159);
        size *= size;
        vec2 g = turned(p - centre - along * (island.w * 0.5 / sin(lean) - 3.0), 0.35 + gleam * 0.9);
        vec2 a = abs(g);
        float star = exp(-a.x * 2.0 - a.y * 0.15 / max(size, 0.05)) + exp(-a.y * 2.0 - a.x * 0.15 / max(size, 0.05));
        glow += size * (vec3(1.0) * star + mix(tint.rgb, vec3(1.0), 0.3) * 0.5 * exp(-length(g) / 5.0));
    }

    // Light as premultiplied colour: it covers as much as it shines. A grain
    // of noise keeps the long falloffs from banding.
    glow = max(glow, 0.0);
    glow = 1.0 - exp(-glow * 1.35);
    glow += (hash(p + fract(t * 0.013)) - 0.5) / 255.0 * step(0.004, glow.r + glow.g + glow.b);
    float shine = clamp(max(glow.r, max(glow.g, glow.b)), 0.0, 1.0);
    fragColor = vec4(min(body.rgb + glow, 1.0), body.a + shine * (1.0 - body.a)) * qt_Opacity;
}
