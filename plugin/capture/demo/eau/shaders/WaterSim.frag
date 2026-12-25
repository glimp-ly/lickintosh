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

float splat(vec4 d)
{
    vec2 q = (v_TexCoord - d.xy) * vec2(aspect, 1.0);
    return d.w * exp(-dot(q, q) / (d.z * d.z));
}

void main()
{
    vec4 keep = texture(prevState, v_TexCoord);
    if (advance < 0.5) {
        fragColor = keep * qt_Opacity;
        return;
    }
    vec2 u = v_TexCoord - flow * texel;
    vec4 s = texture(prevState, u);
    float cur = s.r;
    float prev = s.g;
    float sum = texture(prevState, u + vec2(texel.x, 0.0)).r
              + texture(prevState, u - vec2(texel.x, 0.0)).r
              + texture(prevState, u + vec2(0.0, texel.y)).r
              + texture(prevState, u - vec2(0.0, texel.y)).r;
    float next = (2.0 * cur + 0.14 * (sum - 4.0 * cur) - prev) * damping;
    next += splat(drop0) + splat(drop1) + splat(drop2) + splat(drop3);
    fragColor = vec4(next, cur, 0.0, 1.0) * qt_Opacity;
}
