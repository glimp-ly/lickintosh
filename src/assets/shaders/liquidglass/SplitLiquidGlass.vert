#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 v_TexCoord;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec4 bar;
    float barRadius;
    vec4 bud0;
    vec4 bud1;
    vec4 bud2;
    vec4 bud3;
    vec2 backgroundSize;
    vec2 screenOrigin;
    vec2 halfpixel;
    float thickness;
    float refractionWidth;
    float rgbDriftStrength;
    float highlightWidth;
    float highlightStrength;
    float saturation;
    float centerOpacity;
    float darkThreshold;
    float darkStrength;
};

void main()
{
    v_TexCoord = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
