#version 440

layout(location = 0) in vec2 v_TexCoord;
layout(location = 0) out vec4 o_Color;

layout(binding = 1) uniform sampler2D u_in;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 u_direction;
    vec2 u_resolution;
    float u_radius;
};

vec4 blur13(sampler2D image, vec2 uv, vec2 resolution, vec2 direction) {
	vec2 res = max(resolution, vec2(1.0));
	vec4 color = vec4(0.0);
	vec2 off1 = vec2(1.411764705882353) * direction;
	vec2 off2 = vec2(3.2941176470588234) * direction;
	vec2 off3 = vec2(5.176470588235294) * direction;
	color += texture(image, clamp(uv, 0.0, 1.0)) * 0.1964825501511404;
	color += texture(image, clamp(uv + (off1 / res), 0.0, 1.0)) * 0.2969069646728344;
	color += texture(image, clamp(uv - (off1 / res), 0.0, 1.0)) * 0.2969069646728344;
	color += texture(image, clamp(uv + (off2 / res), 0.0, 1.0)) * 0.09447039785044732;
	color += texture(image, clamp(uv - (off2 / res), 0.0, 1.0)) * 0.09447039785044732;
	color += texture(image, clamp(uv + (off3 / res), 0.0, 1.0)) * 0.010381362401148057;
	color += texture(image, clamp(uv - (off3 / res), 0.0, 1.0)) * 0.010381362401148057;
	return color;
}

void main() {
	o_Color = blur13(u_in, v_TexCoord, u_resolution, u_direction * u_radius);
	o_Color.a = 1.0;
}
