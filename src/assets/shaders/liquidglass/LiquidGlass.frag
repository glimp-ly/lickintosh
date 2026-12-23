#version 440

layout(location = 0) in vec2 v_TexCoord;
layout(location = 0) out vec4 o_Color;

layout(binding = 1) uniform sampler2D u_Slots5;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 v_MidPoint;
    vec2 v_QuadNDC2ScreenNDCScale;
    float u_powerFactor;
    float u_a;
    float u_b;
    float u_c;
    float u_d;
    float u_fPower;
    float u_noise;
    float u_glowWeight;
    float u_glowBias;
    float u_glowEdge0;
    float u_glowEdge1;
};

float safePow(float b, float e) {
    return b > 0.0 ? pow(b, e) : 0.0;
}

float sdSuperellipse(vec2 p, float n, float r) {
    vec2 p_abs = abs(p);

    float numerator = safePow(p_abs.x, n) + safePow(p_abs.y, n) - safePow(r, n);

    float den_x = safePow(p_abs.x, 2.0 * n - 2.0);
    float den_y = safePow(p_abs.y, 2.0 * n - 2.0);

    float denominator = n * sqrt(den_x + den_y) + 0.00001;

    return numerator / denominator;
}

const float M_E = 2.718281828459045;

float f(float x) {
    float base = max(u_c * M_E, 0.0);
    return 1.0 - u_b * safePow(base, -u_d * x - u_a);
}

float rand(vec2 co) {
    return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

float Glow() {
    vec2 g = v_TexCoord * 2.0 - 1.0;
    float ang = (abs(g.x) > 1e-4 || abs(g.y) > 1e-4) ? atan(g.y, g.x) : 0.0;
    return sin(ang - 0.5);
}

float GlowEdge(float x) {
    if (u_glowEdge0 <= u_glowEdge1)
        return smoothstep(u_glowEdge0, u_glowEdge1, x);
    return 1.0 - smoothstep(u_glowEdge1, u_glowEdge0, x);
}

vec4 LiquidGlass() {
    vec2 center = vec2(0.5);
    vec2 p = (v_TexCoord - center) * 2.0;
    float r = 1.0;
    float d = sdSuperellipse(p, u_powerFactor, r);

    if (d > 0.0)
        discard;

    float dist = -d;
    vec2 sampleP = p * safePow(max(f(dist), 0.0), u_fPower);

    vec2 targetNDC = sampleP * v_QuadNDC2ScreenNDCScale + v_MidPoint.xy;
    vec2 coord = targetNDC * 0.5 + vec2(0.5);

    if (max(coord.x, coord.y) > 1.0 || min(coord.x, coord.y) < 0.0)
        return vec4(1.0, 0.0, 1.0, 1.0);

    vec4 noise = vec4(vec3(rand(gl_FragCoord.xy * 1e-3) - 0.5), 0.0);

    vec4 color = texture(u_Slots5, vec2(coord.x, 1.0 - coord.y)) + noise * u_noise;
    float mul = Glow() * u_glowWeight * GlowEdge(dist) + 1.0 + u_glowBias;
    vec3 col = clamp(color.rgb * mul, 0.0, 1.0);
    return vec4(col, clamp(color.a, 0.0, 1.0));
}

void main()
{
    o_Color = LiquidGlass() * qt_Opacity;
}
