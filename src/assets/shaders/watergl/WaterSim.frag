#version 440

layout(location = 0) in vec2 v_TexCoord;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D prevState;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 drop0;
    vec4 drop1;
    vec4 drop2;
    vec4 drop3;
    vec2 texel;
    vec2 flow;
    float aspect;
    float damping;
    float advance;
};

float safeVal(float x)
{
    return (x == x && abs(x) <= 10.0) ? x : 0.0;
}

float splat(vec4 d)
{
    float r = max(d.z, 0.0001);
    vec2 q = (v_TexCoord - d.xy) * vec2(aspect, 1.0);
    return d.w * exp(-dot(q, q) / (r * r));
}

void main()
{
    if (advance < 0.5) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }
    vec2 u = v_TexCoord - flow * texel;
    vec4 s = texture(prevState, clamp(u, 0.0, 1.0));
    float cur = safeVal(s.r);
    float prev = safeVal(s.g);
    float sum = safeVal(texture(prevState, clamp(u + vec2(texel.x, 0.0), 0.0, 1.0)).r)
              + safeVal(texture(prevState, clamp(u - vec2(texel.x, 0.0), 0.0, 1.0)).r)
              + safeVal(texture(prevState, clamp(u + vec2(0.0, texel.y), 0.0, 1.0)).r)
              + safeVal(texture(prevState, clamp(u - vec2(0.0, texel.y), 0.0, 1.0)).r);
    float next = (2.0 * cur + 0.14 * (sum - 4.0 * cur) - prev) * damping;
    next += splat(drop0) + splat(drop1) + splat(drop2) + splat(drop3);
    next = clamp(safeVal(next), -2.0, 2.0);
    fragColor = vec4(next, cur, 0.0, 1.0) * qt_Opacity;
}
