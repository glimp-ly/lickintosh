#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D source;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 iResolution;
    vec2 boxSize;
    vec4 cornerRadii;
    vec4 glowColor;
    float glowEdgeBand;
    vec4 baseColor;
    vec2 lightDir;
};

vec3 sdgBox(vec2 p, vec2 b, vec4 ra)
{
    vec2 rx = p.x > 0.0 ? ra.xy : ra.zw;
    float r = p.y > 0.0 ? rx.x : rx.y;
    vec2 w = abs(p) - (b - vec2(r));
    vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    float g = max(w.x, w.y);
    vec2 q = max(w, vec2(0.0));
    float l = length(q);
    float d = g > 0.0 ? l - r : g - r;
    vec2 grad = g > 0.0
        ? (l > 0.0001 ? q / l : vec2(0.0, 1.0))
        : (w.x > w.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    return vec3(d, s * grad);
}

void main()
{
    vec2 res = max(iResolution, vec2(1.0));
    vec2 fragCoord = qt_TexCoord0 * res;
    vec2 p = fragCoord - res * 0.5;
    vec3 sd = sdgBox(p, boxSize, cornerRadii);
    float dist = sd.x;
    float shapeMask = 1.0 - smoothstep(0.0, 1.0, dist);

    float edgeBand = smoothstep(max(glowEdgeBand * 100.0, 0.001), 0.0, abs(dist));
    float cosEdge = 1.0 - cos(edgeBand * 3.14159265 * 0.5);

    float gLen = length(sd.yz);
    vec2 gNorm = gLen > 0.0001 ? sd.yz / gLen : vec2(0.0, 1.0);
    float lLen = length(lightDir);
    vec2 lNorm = lLen > 0.0001 ? lightDir / lLen : vec2(0.70710678, 0.70710678);
    float rimLightIntensity = abs(dot(gNorm, lNorm));

    float baseA = clamp(baseColor.a, 0.0, 1.0);
    float rimA = clamp(glowColor.a * rimLightIntensity * cosEdge, 0.0, 1.0);
    float outA = rimA + baseA * (1.0 - rimA);
    vec3 outRgb = glowColor.rgb * rimA + baseColor.rgb * baseA * (1.0 - rimA);
    fragColor = vec4(clamp(outRgb, 0.0, outA), outA) * (shapeMask * qt_Opacity);
}
