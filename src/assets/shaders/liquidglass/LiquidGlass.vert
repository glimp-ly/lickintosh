#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 v_TexCoord;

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

void main()
{
    v_TexCoord = vec2(qt_MultiTexCoord0.x, 1.0 - qt_MultiTexCoord0.y);
    gl_Position = qt_Matrix * qt_Vertex;
}
