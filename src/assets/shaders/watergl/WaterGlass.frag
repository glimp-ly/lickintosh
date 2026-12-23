#version 440

layout(location = 0) in vec2 v_TexCoord;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D sceneTex;
layout(binding = 2) uniform sampler2D blurTex;
layout(binding = 3) uniform sampler2D heightTex;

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

const float PI = 3.14159265;

float rrDistance(vec2 p, vec2 halfSize, vec4 cr)
{
    float r = p.x > 0.0 ? (p.y > 0.0 ? cr.y : cr.w) : (p.y > 0.0 ? cr.x : cr.z);
    vec2 q = abs(p) - halfSize + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

float rrCoverage(float d)
{
    float w = max(fwidth(d), 1.0);
    return 1.0 - smoothstep(-0.5 * w, 0.5 * w, d);
}

vec2 rrNormal(vec2 p, vec2 halfSize, vec4 cr)
{
    float r = p.x > 0.0 ? (p.y > 0.0 ? cr.y : cr.w) : (p.y > 0.0 ? cr.x : cr.z);
    vec2 q = abs(p) - halfSize + r;
    vec2 qc = max(q, 0.0);
    float ql = length(qc);
    vec2 n = ql > 0.001 ? qc / ql : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    return n * sign(p + 0.0001);
}

vec2 rot(vec2 d, float a)
{
    float c = cos(a);
    float s = sin(a);
    return vec2(c * d.x - s * d.y, s * d.x + c * d.y);
}

float hash21(vec2 p)
{
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float vn(vec2 x)
{
    vec2 i = floor(x);
    vec2 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float curtain(vec2 sp, float t)
{
    float a = vn(vec2(sp.x * 0.11, sp.y * 0.012 - t * 1.0));
    float b = vn(vec2(sp.x * 0.23 + 7.0, sp.y * 0.018 - t * 1.5));
    float c = vn(vec2(sp.x * 0.47 + 3.0, sp.y * 0.03 - t * 2.2));
    return a * 0.5 + b * 0.32 + c * 0.18;
}

float causticNet(vec2 sp, float t)
{
    vec2 p = sp * 0.011;
    vec2 i = p;
    float c = 0.0;
    for (int n = 0; n < 4; n++) {
        float tt = t * 0.45 * (1.0 - 3.5 / float(n + 1));
        i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
        float sx = sin(i.x + tt);
        sx = sx >= 0.0 ? max(sx, 0.005) : min(sx, -0.005);
        float cy = cos(i.y + tt);
        cy = cy >= 0.0 ? max(cy, 0.005) : min(cy, -0.005);
        c += 1.0 / max(length(vec2(p.x / sx, p.y / cy)), 0.005);
    }
    float cb = max(c * 0.25, 0.0);
    c = 1.17 - (cb > 0.0 ? pow(cb, 1.4) : 0.0);
    float ca = clamp(abs(c), 0.0, 1.0);
    return ca > 0.0 ? pow(ca, 8.0) : 0.0;
}

float sdRoundBox(vec2 p, vec2 halfSize, float r)
{
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float smoothUnion(float a, float b, float k)
{
    if (k <= 0.001)
        return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float budField(float d, vec2 p, vec4 bud)
{
    if (bud.z <= 0.01)
        return d;
    return smoothUnion(d, length(p - bud.xy) - bud.z, bud.w);
}

float splitField(vec2 p)
{
    vec2 hs = bar.zw * 0.5;
    float d = sdRoundBox(p - (bar.xy + hs), hs, min(barRadius, min(hs.x, hs.y)));
    d = budField(d, p, bud0);
    d = budField(d, p, bud1);
    d = budField(d, p, bud2);
    d = budField(d, p, bud3);
    return d;
}

vec3 sceneAt(vec2 u)
{
    vec2 c = clamp(u, 0.0, 1.0);
    if (sharpness <= 0.001) return texture(blurTex, c).rgb;
    if (sharpness >= 0.999) return texture(sceneTex, c).rgb;
    return mix(texture(blurTex, c).rgb, texture(sceneTex, c).rgb, sharpness);
}

vec3 dispersed(vec2 u, vec2 off)
{
    return vec3(sceneAt(u + off * 0.92).r, sceneAt(u + off).g, sceneAt(u + off * 1.1).b);
}

void main()
{
    vec2 halfSize = blurSize * 0.5;
    vec2 pos = (v_TexCoord - 0.5) * blurSize;
    vec2 safeBg = max(backgroundSize, vec2(1.0));
    vec2 uv = (screenOrigin + v_TexCoord * blurSize) / safeBg;

    float d;
    vec2 outN;
    if (shapeMode > 0.5) {
        vec2 ip = v_TexCoord * blurSize;
        d = splitField(ip);
        vec2 gr = vec2(splitField(ip + vec2(1.0, 0.0)) - splitField(ip - vec2(1.0, 0.0)),
                       splitField(ip + vec2(0.0, 1.0)) - splitField(ip - vec2(0.0, 1.0)));
        outN = length(gr) > 0.0001 ? normalize(gr) : vec2(0.0, -1.0);
    } else {
        d = rrDistance(pos, halfSize, cornerRadius);
        outN = rrNormal(pos, halfSize, cornerRadius);
    }
    float mask = rrCoverage(d);
    if (!(mask > 0.0))
        discard;

    float aspect = safeBg.x / safeBg.y;
    vec2 px = 1.0 / safeBg;
    vec2 sp = uv * safeBg;

    float h = texture(heightTex, uv).r;
    float hl = texture(heightTex, uv - vec2(simTexel.x, 0.0)).r;
    float hr = texture(heightTex, uv + vec2(simTexel.x, 0.0)).r;
    float hu = texture(heightTex, uv - vec2(0.0, simTexel.y)).r;
    float hd = texture(heightTex, uv + vec2(0.0, simTexel.y)).r;
    vec2 g = vec2(hr - hl, hd - hu) * 0.5;
    float lap = hl + hr + hu + hd - 4.0 * h;

    vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
    vec2 sw = swell * vec2(
        sin(p.x * 7.0 + time * 0.7) * 0.5 + sin(p.y * 11.0 - time * 0.85 + p.x * 3.0) * 0.4,
        cos(p.y * 6.0 - time * 0.65) * 0.5 + cos(p.x * 12.0 + time * 0.9) * 0.35);
    float sizeK = shapeMode > 0.5 ? 0.6 : mix(0.4, 1.0, smoothstep(44.0, 120.0, min(blurSize.x, blurSize.y)));
    vec2 gg = g * 4.6 * waveGain * sizeK + sw * 0.03;

    float fall = time * fallSpeed;
    float foam = 0.0;
    float glint = 0.0;
    float shade = 1.0;
    vec2 extra = vec2(0.0);

    if (streak > 0.0) {
        float fy = v_TexCoord.y;
        float lip = smoothstep(0.0, 0.16, fy);
        float tl = fall * mix(0.45, 1.0, lip);
        float e = 1.6;
        float c0 = curtain(sp, tl);
        float cx = curtain(sp + vec2(e, 0.0), tl) - curtain(sp - vec2(e, 0.0), tl);
        float cy = curtain(sp + vec2(0.0, e * 4.0), tl) - curtain(sp - vec2(0.0, e * 4.0), tl);
        float env = smoothstep(0.12, 0.4, fy) * (1.0 - 0.5 * smoothstep(0.72, 1.0, fy));
        float ae = env;
        extra += vec2(cx * mix(16.0, 9.0, lip), cy * 3.0) * px;
        shade = 0.92 + 0.14 * c0;
        float strandA = smoothstep(0.7 - 0.2 * ae, 0.9 - 0.1 * ae, c0);
        float strandB = smoothstep(0.55, 0.85, vn(vec2(sp.x * 0.36 + 21.0, sp.y * 0.02 - tl * 3.1)) * 0.7 + vn(vec2(sp.x * 0.8, sp.y * 0.05 - tl * 4.0)) * 0.3);
        foam = (strandA * 0.8 + strandB * 0.45) * env;
        glint = max(cx, 0.0) * 9.0 * (0.3 + ae);
        float mist = smoothstep(0.7, 1.0, fy);
        float cloud = vn(vec2(sp.x * 0.035, sp.y * 0.035 + fall * 0.5)) * 0.55 + vn(vec2(sp.x * 0.09 + 5.0, sp.y * 0.08 + fall * 0.9)) * 0.45;
        foam = max(foam, mist * smoothstep(0.3, 0.8, cloud) * 0.75);
    }

    float edge = smoothstep(-26.0, 0.0, d);
    vec2 bevelOff = -outN * edge * 10.0 * px;

    float funnel = 0.0;
    float arms = 0.0;
    float eyeRim = 0.0;
    vec2 off = -gg * 0.5 * vec2(1.0 / aspect, 1.0) + bevelOff + extra;
    vec3 refracted;

    if (vortexAmount > 0.0 && vortex.z > 1.0) {
        vec2 cp = sp - vortex.xy;
        float R = vortex.z;
        float dir = 1.0;
        float r = length(cp);
        float rn = r / R;
        float fade = smoothstep(1.0, 0.7, rn);
        float rate = dir * spin * 1.3 / (0.12 + (rn > 0.0 ? pow(rn, 1.4) : 0.0));
        float period = 5.0;
        float ph0 = fract(time / period);
        float ph1 = fract(time / period + 0.5);
        float w0 = 1.0 - abs(2.0 * ph0 - 1.0);
        vec2 q0 = rot(cp, rate * ph0 * period);
        vec2 q1 = rot(cp, rate * ph1 * period);
        vec2 d0 = q0 - cp;
        vec2 d1 = q1 - cp;
        vec3 c0 = dispersed(uv + d0 * px, off);
        vec3 c1 = dispersed(uv + d1 * px, off);
        refracted = mix(c1, c0, w0);

        float th0 = r > 1e-4 ? atan(q0.y, q0.x) : 0.0;
        float th1 = r > 1e-4 ? atan(q1.y, q1.x) : 0.0;
        float lr = log(rn + 0.04);
        float a0 = 0.5 + 0.5 * sin(5.0 * th0 + 4.0 * sin(3.0 * th0 + lr * 3.0) + lr * 5.0);
        float a1 = 0.5 + 0.5 * sin(5.0 * th1 + 4.0 * sin(3.0 * th1 + lr * 3.0) + lr * 5.0);
        float f0 = 0.5 + 0.5 * sin(13.0 * th0 + lr * 9.0 + 2.0 * sin(7.0 * th0));
        float f1 = 0.5 + 0.5 * sin(13.0 * th1 + lr * 9.0 + 2.0 * sin(7.0 * th1));
        float aa = mix(a1, a0, w0);
        float ff = mix(f1, f0, w0);
        float ap = aa > 0.0 ? pow(aa, 3.0) : 0.0;
        float fp = ff > 0.0 ? pow(ff, 8.0) : 0.0;
        arms = fade * (ap * 0.8 + fp * 0.5) * smoothstep(0.08, 0.3, rn);
        float rf = rn / 0.42;
        funnel = exp(-(rf * rf));
        float re = (rn - 0.17) / 0.05;
        eyeRim = exp(-(re * re)) * fade;
        vec2 radial = r > 0.5 ? cp / r : vec2(0.0);
        float r6 = rn / 0.6;
        gg += radial * (rn * exp(-(r6 * r6))) * 0.9 * fade;
        gg += vec2(-radial.y, radial.x) * dir * 0.12 * fade * (aa - 0.5);
    } else {
        refracted = dispersed(uv, off);
    }

    vec3 col = refracted * shade;
    col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 1.06);
    if (tintMode > 1.5)
        col = col * vec3(0.5, 0.95, 1.05) + vec3(0.0, 0.035, 0.05);
    col *= 1.0 - 0.55 * funnel * vortexAmount;

    vec3 N = normalize(vec3(-gg, 1.0));
    vec3 L = normalize(vec3(0.35, -0.5, 0.8));
    vec3 Rf = reflect(vec3(0.0, 0.0, -1.0), N);
    vec3 sky = mix(vec3(0.82, 0.86, 0.9), vec3(0.97, 0.98, 1.0), 0.5 + 0.5 * Rf.y);
    float fres = max(1.0 - N.z, 0.0);
    float F = 0.03 + 0.97 * fres * fres * fres;
    float rdl = max(dot(Rf, L), 0.0);
    float spec = (rdl > 0.0 ? pow(rdl, 90.0) : 0.0) * 1.3 + (rdl > 0.0 ? pow(rdl, 14.0) : 0.0) * 0.12;
    col = mix(col, sky, clamp(F * 4.0, 0.0, 0.3));
    col += vec3(1.0, 0.98, 0.94) * spec;

    float slope = clamp(dot(g, vec2(-0.55, -0.83)) * 18.0 * waveGain, -1.0, 1.0);
    col = col * (1.0 + 0.3 * slope) + vec3(0.16) * max(slope, 0.0);

    float lapC = clamp(-lap * 45.0, 0.0, 1.0);
    float rings = lapC > 0.0 ? pow(lapC, 1.6) : 0.0;
    col += vec3(1.0) * rings * 0.3 * causticGain * sizeK;
    float crest = smoothstep(0.3, 0.7, abs(h) * 3.0) * min(causticGain, 1.0) * sizeK;
    col = mix(col, vec3(0.96, 0.98, 1.0), crest * 0.28);

    col = mix(col, vec3(0.97, 0.99, 1.0), clamp(foam, 0.0, 1.0) * 0.6 * streak);
    col += vec3(1.0) * glint * 0.1 * streak;
    col = mix(col, vec3(0.95, 0.98, 1.0), clamp(arms, 0.0, 1.0) * 0.55 * vortexAmount);
    col += vec3(1.0) * eyeRim * 0.3 * vortexAmount;

    if (tintMode > 1.5) {
        float net = causticNet(sp, time);
        float depthFade = 0.55 + 0.45 * sin(sp.y * 0.008 - time * 0.3);
        col += vec3(0.55, 1.0, 0.95) * net * 0.55 * depthFade * causticGain * 0.4;
    }

    float inside = max(-d, 0.0);
    if (highlightStrength > 0.0) {
        float band = max(highlightWidth, 1.0);
        float rim = 1.6 * exp(-inside * (2.0 / band));
        float weight = 0.65 + 0.55 * clamp(-outN.y * 0.5 + 0.5, 0.0, 1.0);
        col = mix(col, vec3(0.9, 0.94, 1.0), clamp(rim * highlightStrength * weight, 0.0, 0.95));
    }

    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    float darkK = clamp((luma - darkThreshold) / max(1.0 - darkThreshold, 0.01), 0.0, 1.0);
    col *= 1.0 - darkK * darkStrength;

    col = clamp(col, 0.0, 1.0);
    fragColor = vec4(col, 1.0) * (mask * qt_Opacity * materialOpacity);
}
