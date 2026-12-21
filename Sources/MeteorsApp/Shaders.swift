import Foundation

enum Shaders {
    static let source = #"""
#include <metal_stdlib>
using namespace metal;

struct FSOut {
    float4 position [[position]];
    float2 uv;
};

vertex FSOut fullscreenVertex(uint vid [[vertex_id]]) {
    float2 p = float2((vid << 1) & 2, vid & 2);
    FSOut o;
    o.position = float4(p * 2.0 - 1.0, 0.0, 1.0);
    o.uv = float2(p.x, 1.0 - p.y);
    return o;
}

float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float vnoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float a = hash21(i);
    float b = hash21(i + float2(1, 0));
    float c = hash21(i + float2(0, 1));
    float d = hash21(i + float2(1, 1));
    float2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(float2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * vnoise(p);
        p = p * 2.03 + float2(11.7, 6.3);
        a *= 0.5;
    }
    return v;
}

// ---------------------------------------------------------------- 2027 Deep-Space Nebula HDR Backdrop

struct BackdropU {
    float4 params;      // x: time, y: sheetMood (0..3), z: saucerAlert (0=none, 1=large, 2=small), w: lastShip
    float4 res;         // x: picW (1024), y: picH (768), z: bottomBand (24), w: topBand (44)
    float4 lightPos[8]; // xy: picture coords (y up), z: radius, w: active
    float4 lightCol[8]; // rgb linear HDR light color
};

fragment float4 space_backdrop_frag(FSOut in [[stage_in]], constant BackdropU& u [[buffer(0)]]) {
    float2 sp = float2(in.uv.x * u.res.x, (1.0 - in.uv.y) * u.res.y);
    float2 uv = sp / u.res.xy;
    float t = u.params.x;
    int mood = int(u.params.y + 0.5) % 4;
    float saucerAlert = u.params.z;
    float lastShip = u.params.w;

    // Deep dramatic cosmic void so foreground ships, asteroids & plasma POP
    float3 deepCol = float3(0.003, 0.005, 0.015);
    float3 nebA, nebB, nebCore;
    if (mood == 1) {
        nebA = float3(0.025, 0.052, 0.16);
        nebB = float3(0.13, 0.022, 0.10);
        nebCore = float3(0.16, 0.068, 0.036);
    } else if (mood == 2) {
        nebA = float3(0.012, 0.072, 0.15);
        nebB = float3(0.075, 0.020, 0.14);
        nebCore = float3(0.038, 0.14, 0.18);
    } else if (mood == 3) {
        nebA = float3(0.052, 0.028, 0.13);
        nebB = float3(0.16, 0.030, 0.055);
        nebCore = float3(0.20, 0.080, 0.028);
    } else {
        nebA = float3(0.016, 0.048, 0.15);
        nebB = float3(0.085, 0.020, 0.13);
        nebCore = float3(0.030, 0.11, 0.18);
    }

    // Drifting multi-octave cosmic nebula dust lanes
    float2 np = float2(uv.x * 3.1 + t * 0.006, uv.y * 2.3 - t * 0.004);
    float w1 = fbm(np);
    float w2 = fbm(np * 1.45 + float2(w1 * 1.6, -w1 * 1.1) + t * 0.003);
    float dust = smoothstep(0.22, 0.85, w1);
    float wisps = smoothstep(0.36, 0.90, w2);

    float3 col = deepCol;
    col += nebA * dust * 0.72;
    col += nebB * wisps * 0.56;

    // Diagonal galactic rift glowing softly across the upper-left to lower-right
    float diag = abs((uv.y - 0.52) + (uv.x - 0.48) * 0.42);
    float band = exp(-diag * diag * 11.5);
    col += nebCore * band * (0.28 + 0.55 * w2);

    // Distant ringed gas giant silhouette (subtle depth anchor in upper-right quadrant)
    float2 planetC = float2(802.0, 560.0);
    float pRad = 92.0;
    float2 pr = sp - planetC;
    float pDist = length(pr);
    // Back ring half
    float2 rp = float2(pr.x * 0.94 + pr.y * 0.34, -pr.x * 0.34 + pr.y * 0.94);
    float ringEllipse = length(float2(rp.x / 188.0, rp.y / 38.0));
    float ringMask = smoothstep(0.58, 0.62, ringEllipse) * smoothstep(1.02, 0.96, ringEllipse);
    float ringTex = 0.55 + 0.45 * sin(ringEllipse * 48.0);
    float3 ringCol = mix(float3(0.18, 0.28, 0.46), float3(0.42, 0.36, 0.28), 0.35) * ringTex * 0.42;
    bool behindPlanet = rp.y > 0.0;
    if (behindPlanet && ringMask > 0.01) {
        col = mix(col, col + ringCol, ringMask * 0.85);
    }
    if (pDist < pRad) {
        float z = sqrt(max(0.0, 1.0 - (pDist * pDist) / (pRad * pRad)));
        float3 n = normalize(float3(pr / pRad, z));
        float3 ldir = normalize(float3(-0.72, 0.52, 0.46));
        float diff = max(0.0, dot(n, ldir));
        float bandNoise = fbm(float2(n.x * 3.0 + n.z * 0.8, n.y * 9.5 + t * 0.004));
        float3 surf = mix(float3(0.06, 0.14, 0.26), float3(0.18, 0.32, 0.48), bandNoise);
        float rim = pow(1.0 - z, 3.2) * max(0.0, dot(normalize(float3(pr / pRad, 0.2)), ldir) + 0.2);
        float3 pCol = surf * (0.06 + 0.72 * diff) + float3(0.22, 0.58, 0.92) * rim * 0.55;
        float edge = smoothstep(pRad, pRad - 2.0, pDist);
        col = mix(col, pCol, edge * 0.92);
    }
    if (!behindPlanet && ringMask > 0.01) {
        // Shadow across planet's far-right side of ring
        float shadow = smoothstep(40.0, 130.0, pr.x);
        col = mix(col, col + ringCol * (1.0 - shadow * 0.55), ringMask * 0.78);
    }

    // Two-layer crisp twinkling starfield
    float2 sg1 = floor(sp / 48.0);
    float2 sf1 = fract(sp / 48.0) - 0.5;
    float sRnd1 = hash21(sg1);
    if (sRnd1 > 0.42) {
        float2 offset = float2(hash21(sg1 + 7.1) - 0.5, hash21(sg1 + 19.3) - 0.5) * 0.65;
        float d = length(sf1 - offset) * 48.0;
        float tw = 0.72 + 0.28 * sin(t * (1.4 + sRnd1 * 2.5) + sRnd1 * 40.0);
        float bright = exp(-d * d * 0.75) * tw * (0.45 + 0.55 * sRnd1);
        float3 sCol = mix(float3(0.68, 0.84, 1.0), float3(1.0, 0.88, 0.72), fract(sRnd1 * 7.3));
        col += sCol * bright * 0.95;
    }
    float2 sg2 = floor(sp / 22.0);
    float2 sf2 = fract(sp / 22.0) - 0.5;
    float sRnd2 = hash21(sg2 + 91.7);
    if (sRnd2 > 0.74) {
        float2 offset = float2(hash21(sg2 + 3.3) - 0.5, hash21(sg2 + 41.2) - 0.5) * 0.6;
        float d = length(sf2 - offset) * 22.0;
        float bright = exp(-d * d * 1.15) * 0.55;
        col += float3(0.76, 0.86, 1.0) * bright;
    }

    // Dynamic HDR radial point lights (subtle local bounce — never washes out dark space)
    float3 lit = float3(0.0);
    for (int i = 0; i < 8; i++) {
        if (u.lightPos[i].w > 0.5) {
            float2 lp = u.lightPos[i].xy;
            float rad = max(12.0, u.lightPos[i].z);
            float d = length(sp - lp);
            lit += u.lightCol[i].rgb * exp(-(d * d) / (rad * rad * 0.26));
        }
    }
    col += lit * 0.15;

    // Subtle rim alert glow when saucer active or on last ship
    if (saucerAlert > 0.5 || lastShip > 0.5) {
        float rimDist = min(min(sp.x, u.res.x - sp.x), min(sp.y, u.res.y - sp.y));
        float pulse = 0.5 + 0.5 * sin(t * 4.8);
        float3 alertCol = (saucerAlert > 1.5) ? float3(0.85, 0.12, 0.68) : float3(0.75, 0.12, 0.10);
        col += alertCol * exp(-rimDist / 110.0) * (0.14 + 0.16 * pulse);
    }

    // Subtle sci-fi framing edge fade near HUD bands
    float topFade = smoothstep(u.res.y - u.res.w, u.res.y - u.res.w - 30.0, sp.y);
    float botFade = smoothstep(u.res.z, u.res.z + 24.0, sp.y);
    col *= (0.72 + 0.28 * topFade * botFade);

    return float4(max(col, float3(0.0)), 1.0);
}

// ---------------------------------------------------------------- sprites

struct SpriteInstance {
    float4 posSize;  // center xy, width/height
    float4 uv;       // u0, v0, u1, v1
    float4 color;    // premultiplied linear HDR RGBA
    float4 extra;    // x: rotation rad
};

struct SpriteOut {
    float4 position [[position]];
    float2 uv;
    float4 color;
};

vertex SpriteOut sprite_vert(uint vid [[vertex_id]],
                             uint iid [[instance_id]],
                             constant SpriteInstance *inst [[buffer(0)]],
                             constant float4 &xform [[buffer(1)]]) {
    const float2 corners[6] = {
        float2(-0.5, -0.5), float2( 0.5, -0.5), float2( 0.5,  0.5),
        float2(-0.5, -0.5), float2( 0.5,  0.5), float2(-0.5,  0.5)
    };
    SpriteInstance s = inst[iid];
    float2 local = corners[vid] * s.posSize.zw;
    float rot = s.extra.x;
    if (rot != 0.0) {
        float cs = cos(rot), sn = sin(rot);
        local = float2(local.x * cs - local.y * sn, local.x * sn + local.y * cs);
    }
    float2 p = s.posSize.xy + local;
    float2 ndc = (p - xform.xy) * xform.zw * 2.0 - 1.0;

    SpriteOut out;
    out.position = float4(ndc, 0.0, 1.0);
    float2 t = corners[vid] + 0.5;
    out.uv = mix(s.uv.xy, s.uv.zw, float2(t.x, 1.0 - t.y));
    out.color = s.color;
    return out;
}

fragment float4 sprite_frag(SpriteOut in [[stage_in]],
                            texture2d<float> tex [[texture(0)]],
                            sampler samp [[sampler(0)]]) {
    return tex.sample(samp, in.uv) * in.color;
}

// ---------------------------------------------------------------- bloom pyramid + ACES filmic composite

fragment float4 bloom_prefilter_frag(FSOut in [[stage_in]],
                                     texture2d<float> src [[texture(0)]],
                                     sampler s [[sampler(0)]]) {
    float3 c = src.sample(s, in.uv).rgb;
    float l = max(c.r, max(c.g, c.b));
    float threshold = 1.24;
    float knee = 0.40;
    float soft = clamp(l - threshold + knee, 0.0, 2.0 * knee);
    soft = soft * soft / (4.0 * knee + 1e-4);
    float contrib = max(soft, l - threshold) / max(l, 1e-4);
    return float4(c * contrib, 1.0);
}

fragment float4 bloom_down_frag(FSOut in [[stage_in]],
                                texture2d<float> src [[texture(0)]],
                                sampler s [[sampler(0)]]) {
    float2 texel = 1.0 / float2(src.get_width(), src.get_height());
    float3 c = src.sample(s, in.uv).rgb * 0.25;
    c += src.sample(s, in.uv + texel * float2(-1, -1)).rgb * 0.125;
    c += src.sample(s, in.uv + texel * float2( 1, -1)).rgb * 0.125;
    c += src.sample(s, in.uv + texel * float2(-1,  1)).rgb * 0.125;
    c += src.sample(s, in.uv + texel * float2( 1,  1)).rgb * 0.125;
    c += src.sample(s, in.uv + texel * float2(-1,  0)).rgb * 0.0625;
    c += src.sample(s, in.uv + texel * float2( 1,  0)).rgb * 0.0625;
    c += src.sample(s, in.uv + texel * float2( 0, -1)).rgb * 0.0625;
    c += src.sample(s, in.uv + texel * float2( 0,  1)).rgb * 0.0625;
    return float4(c, 1.0);
}

fragment float4 bloom_up_frag(FSOut in [[stage_in]],
                              texture2d<float> baseTex [[texture(0)]],
                              texture2d<float> blurTex [[texture(1)]],
                              sampler s [[sampler(0)]]) {
    float2 texel = 1.0 / float2(blurTex.get_width(), blurTex.get_height());
    float3 b = blurTex.sample(s, in.uv).rgb * 0.25;
    b += blurTex.sample(s, in.uv + texel * float2(-1, 0)).rgb * 0.125;
    b += blurTex.sample(s, in.uv + texel * float2( 1, 0)).rgb * 0.125;
    b += blurTex.sample(s, in.uv + texel * float2( 0,-1)).rgb * 0.125;
    b += blurTex.sample(s, in.uv + texel * float2( 0, 1)).rgb * 0.125;
    b += blurTex.sample(s, in.uv + texel * float2(-1,-1)).rgb * 0.0625;
    b += blurTex.sample(s, in.uv + texel * float2( 1,-1)).rgb * 0.0625;
    b += blurTex.sample(s, in.uv + texel * float2(-1, 1)).rgb * 0.0625;
    b += blurTex.sample(s, in.uv + texel * float2( 1, 1)).rgb * 0.0625;
    return float4(baseTex.sample(s, in.uv).rgb + b * 0.85, 1.0);
}

struct CompositeU {
    float4 flash; // rgb flash tint, w strength
    float4 shake; // xy uv shake offset, z bloom strength, w vignette strength
};

float3 acesToneMap(float3 x) {
    const float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

fragment float4 composite_frag(FSOut in [[stage_in]],
                               texture2d<float> sceneTex [[texture(0)]],
                               texture2d<float> bloomTex [[texture(1)]],
                               constant CompositeU& u [[buffer(0)]],
                               sampler s [[sampler(0)]]) {
    float2 uv = clamp(in.uv + u.shake.xy, float2(0.0), float2(1.0));
    float3 hdr = sceneTex.sample(s, uv).rgb + bloomTex.sample(s, uv).rgb * u.shake.z;
    float3 mapped = acesToneMap(hdr * 1.10);
    float2 d = in.uv - 0.5;
    float vig = 1.0 - dot(d, d) * u.shake.w;
    mapped *= clamp(vig, 0.62, 1.0);
    mapped = mix(mapped, u.flash.rgb, clamp(u.flash.w, 0.0, 0.85));
    return float4(mapped, 1.0);
}
"""#
}
