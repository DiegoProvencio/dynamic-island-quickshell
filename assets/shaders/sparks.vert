#version 440

// Sparks torn off by the katana and, later, embers from the falling halves.
// The mesh is a strip of columns: each pair is one spark, stretched here from
// where it is to where it was an instant ago. The quads between two sparks
// are dropped in sparks.frag.

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 spot;     // along and across the streak, in pixels
layout(location = 1) out vec4 streak;   // length, brightness, ember, mesh column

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

const float EMBERS_FROM = 64.0;
// Room around a streak for its halo.
const float HALO = 7.0;

float hash(float n) {
    n = fract(n * 0.1031);
    n *= n + 33.33;
    n *= n + n;
    return fract(n);
}

void main() {
    float column = floor(qt_MultiTexCoord0.x * columns + 0.5);
    float k = floor(column * 0.5);
    float a = hash(k + 1.0), b = hash(k + 41.0), c = hash(k + 83.0), e = hash(k + 127.0);
    bool ember = k >= EMBERS_FROM;

    vec2 centre = island.xy + island.zw * 0.5;
    vec2 along = vec2(cos(lean), -sin(lean));
    vec2 across = vec2(sin(lean), cos(lean));
    float side = b < 0.5 ? -1.0 : 1.0;

    float born = ember ? beats.z + 90.0 + 260.0 * a : beats.x + beats.y * (0.3 + 0.35 * a);
    float life = ember ? 0.34 + 0.42 * b : 0.12 + 0.5 * c * c;
    float age = (clock - born) * 0.001;
    bool alive = age > 0.0 && age < life;

    vec2 from, speed;
    float drag, fall;
    if (ember) {
        from = centre + vec2(side * (island.z * (0.16 + 0.3 * e) + 18.0), (a - 0.3) * island.w + 26.0);
        speed = vec2(side * (20.0 + 70.0 * b), -46.0 + 76.0 * e);
        drag = 2.0;
        fall = 36.0;
    } else {
        from = centre + along * mix(0.55, -0.6, a) * island.w;
        speed = -along * (120.0 + 950.0 * e * e) + across * side * (30.0 + 440.0 * abs(b - 0.5) * 2.0 * c);
        drag = 5.5;
        fall = 620.0;
    }
    float before = max(age - (ember ? 0.012 : 0.026), 0.0);
    vec2 now = from + speed * (1.0 - exp(-drag * age)) / drag + vec2(0.0, 0.5 * fall * age * age);
    vec2 was = from + speed * (1.0 - exp(-drag * before)) / drag + vec2(0.0, 0.5 * fall * before * before);

    vec2 trail = was - now;
    float reach = max(length(trail), 0.001);
    vec2 axis = trail / reach;
    // Even columns are the head of their spark, odd ones its tail.
    float head = 1.0 - mod(column, 2.0);
    spot = vec2(head > 0.5 ? -HALO : reach + HALO, (qt_MultiTexCoord0.y * 2.0 - 1.0) * HALO);
    float fade = alive ? 1.0 - age / life : 0.0;
    // An ember flickers.
    streak = vec4(reach, fade * fade * (ember ? 0.75 + 0.25 * sin(clock * 0.06 + k * 2.4) : 1.0), ember ? 1.0 : 0.0, qt_MultiTexCoord0.x * columns);

    vec2 place = now + axis * spot.x + vec2(-axis.y, axis.x) * spot.y;
    // A spark not there takes no room at all.
    gl_Position = qt_Matrix * vec4(alive ? place : vec2(0.0), 0.0, 1.0);
}
