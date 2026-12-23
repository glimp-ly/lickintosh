#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D rect;
layout(binding = 2) uniform sampler2D content;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 backgroundColor;
};

vec4 overlay(vec4 base, vec4 top)
{
    if (top.a == 0.0) {
        return base;
    }
    if (base.a == 0.0) {
        return top;
    }
    vec3 rgb = top.rgb + base.rgb * (1.0 - top.a);
    float a = top.a + base.a * (1.0 - top.a);
    return vec4(rgb, a);
}

void main()
{
    vec4 contentColor = texture(content, qt_TexCoord0);
    vec4 rectColor = texture(rect, qt_TexCoord0);
    float contentAlpha = rectColor.r;
    vec4 bgPre = vec4(backgroundColor.rgb * backgroundColor.a, backgroundColor.a);
    vec4 outColor = overlay(bgPre, contentColor) * (contentAlpha * qt_Opacity);
    outColor.a = clamp(outColor.a, 0.0, 1.0);
    outColor.rgb = clamp(outColor.rgb, 0.0, outColor.a);
    fragColor = outColor;
}
