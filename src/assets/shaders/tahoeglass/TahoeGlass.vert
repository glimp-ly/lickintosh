#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 v_TexCoord;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    mat4 colorMatrix;
    vec4 cornerRadius;
    vec2 blurSize;
    vec2 backgroundSize;
    vec2 screenOrigin;
    vec2 halfpixel;
    float cornerSquircle;
    float rgbDriftStrength;
    float magnifyGlassStrength;
    float refractionWidth;
    float highlightWidth;
    float highlightStrength;
    float materialOpacity;
    float centerOpacity;
    float darkThreshold;
    float darkStrength;
};

void main()
{
    v_TexCoord = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
