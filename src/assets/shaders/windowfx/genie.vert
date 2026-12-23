out vec2 v_uv;
out float v_shade;

void main() {
    vec2 origin = u_window.xy;
    vec2 size = u_window.zw;

    vec4 icon = u_params[0];
    vec2 ic = (icon.xy + icon.zw * 0.5) * u_canvas.z - u_canvas.xy;
    float iw = max(icon.z * u_canvas.z, 8.0);

    float m = 1.0 - u_progress;
    float pinch = smoothstep(0.0, 0.4, m);
    float slide = clamp((m - 0.3) / 0.7, 0.0, 1.0);
    slide *= slide;

    float top = mix(origin.y, ic.y, slide);
    float bottom = mix(origin.y + size.y, ic.y, pinch);
    float y = mix(top, bottom, a_uv.y);

    float k = smoothstep(0.0, 1.0, (y - origin.y) / max(ic.y - origin.y, 1.0));
    float left = mix(origin.x, mix(origin.x, ic.x - iw * 0.5, k), pinch);
    float right = mix(origin.x + size.x, mix(origin.x + size.x, ic.x + iw * 0.5, k), pinch);

    v_uv = lk_texuv(a_uv);
    v_shade = 1.0 - 0.2 * pinch * k;
    gl_Position = lk_clip(vec2(mix(left, right, a_uv.x), y));
}
