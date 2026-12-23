out vec2 v_uv;
out float v_shade;

void main() {
    vec2 origin = u_window.xy;
    vec2 size = u_window.zw;

    vec4 icon = u_params[0];
    vec2 ic = (icon.xy + icon.zw * 0.5) * u_canvas.z - u_canvas.xy;
    float iw = max(icon.z * u_canvas.z, 8.0);

    float m = smoothstep(0.0, 1.0, 1.0 - u_progress);
    vec2 center = mix(origin + size * 0.5, ic, m);
    vec2 extent = mix(size, vec2(iw, iw * size.y / max(size.x, 1.0)), m);

    v_uv = lk_texuv(a_uv);
    v_shade = 1.0;
    gl_Position = lk_clip(center + (a_uv - 0.5) * extent);
}
