#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 v_TexCoord;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 cornerRadius;
    vec2 blurSize;
    vec2 backgroundSize;
    vec2 screenOrigin;
    vec2 simTexel;
    float time;
    float swell;
    float causticGain;
    float tintMode;
    float streak;
    float fallSpeed;
    float vortexAmount;
    float spin;
    float waveGain;
    float sharpness;
    float materialOpacity;
    float highlightWidth;
    float highlightStrength;
    float darkThreshold;
    float darkStrength;
    float shapeMode;
    vec4 bar;
    float barRadius;
    vec4 bud0;
    vec4 bud1;
    vec4 bud2;
    vec4 bud3;
    vec4 vortex;
};

void main()
{
    v_TexCoord = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
