#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 v_TexCoord;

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

void main()
{
    v_TexCoord = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
