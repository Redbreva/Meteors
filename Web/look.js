// What Meteors looks like: its own Metal shaders (Shaders.swift), translated. BBCGameKit/Web/page/render.js has the rest.
export const bloom = { threshold: 1.24, knee: 0.40, gain: 0.85, levels: 4 };
export const onTop = true;            // the lettering goes on the finished picture, clear of the glow and the blur
export const plain = true;            // artwork is smoothed only from the full-size picture, as on the Mac
export const numbers = 18;            // this game's BackdropUniforms
export const room = 0;                // it makes its own echo
export const rate = 44100;            // samples a second
export const volume = 0.34;

export const prefilter = `
uniform sampler2D src;
uniform vec4 p;
void main() {
  vec3 c = drawn(src, uv).rgb;
  float l = max(c.r, max(c.g, c.b)), soft = clamp(l - p.x + p.y, 0.0, 2.0 * p.y);
  soft = soft * soft / (4.0 * p.y + 1e-4);
  colour = vec4(c * max(soft, l - p.x) / max(l, 1e-4), 1.0);
}`;

export const down = `
uniform sampler2D src;
uniform vec4 p;
void main() {
  vec2 t = p.zw;
  vec3 c = drawn(src, uv).rgb * 0.25;
  c += (drawn(src, uv + t * vec2(-1, -1)).rgb + drawn(src, uv + t * vec2(1, -1)).rgb
      + drawn(src, uv + t * vec2(-1, 1)).rgb + drawn(src, uv + t * vec2(1, 1)).rgb) * 0.125;
  c += (drawn(src, uv + t * vec2(-1, 0)).rgb + drawn(src, uv + t * vec2(1, 0)).rgb
      + drawn(src, uv + t * vec2(0, -1)).rgb + drawn(src, uv + t * vec2(0, 1)).rgb) * 0.0625;
  colour = vec4(c, 1.0);
}`;

export const backdrop = `
#undef lightPos
#undef lightCol
#define res u[1]
#define lightPos(i) u[2 + (i)]
#define lightCol(i) u[10 + (i)]
#undef params
#undef edge
#define params u[0]
float fbm4(vec2 p) {
  float v = 0.0, a = 0.5;
  for (int i = 0; i < 4; i++) { v += a * vnoise(p); p = p * 2.03 + vec2(11.7, 6.3); a *= 0.5; }
  return v;
}
void main() {
  vec2 sp = vec2(uv.x * res.x, (1.0 - uv.y) * res.y), at = sp / res.xy;
  float t = params.x, saucerAlert = params.z, lastShip = params.w;
  int mood = int(params.y + 0.5) % 4;

  // Deep dramatic cosmic void so foreground ships, asteroids & plasma POP
  vec3 deepCol = vec3(0.003, 0.005, 0.015);
  vec3 nebA, nebB, nebCore;
  if (mood == 1) {
    nebA = vec3(0.025, 0.052, 0.16);
    nebB = vec3(0.13, 0.022, 0.10);
    nebCore = vec3(0.16, 0.068, 0.036);
  } else if (mood == 2) {
    nebA = vec3(0.012, 0.072, 0.15);
    nebB = vec3(0.075, 0.020, 0.14);
    nebCore = vec3(0.038, 0.14, 0.18);
  } else if (mood == 3) {
    nebA = vec3(0.052, 0.028, 0.13);
    nebB = vec3(0.16, 0.030, 0.055);
    nebCore = vec3(0.20, 0.080, 0.028);
  } else {
    nebA = vec3(0.016, 0.048, 0.15);
    nebB = vec3(0.085, 0.020, 0.13);
    nebCore = vec3(0.030, 0.11, 0.18);
  }

  // Drifting multi-octave cosmic nebula dust lanes
  vec2 np = vec2(at.x * 3.1 + t * 0.006, at.y * 2.3 - t * 0.004);
  float w1 = fbm4(np);
  float w2 = fbm4(np * 1.45 + vec2(w1 * 1.6, -w1 * 1.1) + t * 0.003);
  float dust = smoothstep(0.22, 0.85, w1);
  float wisps = smoothstep(0.36, 0.90, w2);

  vec3 col = deepCol;
  col += nebA * dust * 0.72;
  col += nebB * wisps * 0.56;

  // Diagonal galactic rift glowing softly across the upper-left to lower-right
  float diag = abs((at.y - 0.52) + (at.x - 0.48) * 0.42);
  float band = exp(-diag * diag * 11.5);
  col += nebCore * band * (0.28 + 0.55 * w2);

  // Distant ringed gas giant silhouette (subtle depth anchor in upper-right quadrant)
  vec2 planetC = vec2(802.0, 560.0);
  float pRad = 92.0;
  vec2 pr = sp - planetC;
  float pDist = length(pr);
  // Back ring half
  vec2 rp = vec2(pr.x * 0.94 + pr.y * 0.34, -pr.x * 0.34 + pr.y * 0.94);
  float ringEllipse = length(vec2(rp.x / 188.0, rp.y / 38.0));
  float ringMask = smoothstep(0.58, 0.62, ringEllipse) * mstep(1.02, 0.96, ringEllipse);
  float ringTex = 0.55 + 0.45 * sin(ringEllipse * 48.0);
  vec3 ringCol = mix(vec3(0.18, 0.28, 0.46), vec3(0.42, 0.36, 0.28), 0.35) * ringTex * 0.42;
  bool behindPlanet = rp.y > 0.0;
  if (behindPlanet && ringMask > 0.01) {
    col = mix(col, col + ringCol, ringMask * 0.85);
  }
  if (pDist < pRad) {
    float z = sqrt(max(0.0, 1.0 - (pDist * pDist) / (pRad * pRad)));
    vec3 n = normalize(vec3(pr / pRad, z));
    vec3 ldir = normalize(vec3(-0.72, 0.52, 0.46));
    float diff = max(0.0, dot(n, ldir));
    float bandNoise = fbm4(vec2(n.x * 3.0 + n.z * 0.8, n.y * 9.5 + t * 0.004));
    vec3 surf = mix(vec3(0.06, 0.14, 0.26), vec3(0.18, 0.32, 0.48), bandNoise);
    float rim = pow(1.0 - z, 3.2) * max(0.0, dot(normalize(vec3(pr / pRad, 0.2)), ldir) + 0.2);
    vec3 pCol = surf * (0.06 + 0.72 * diff) + vec3(0.22, 0.58, 0.92) * rim * 0.55;
    float edge = mstep(pRad, pRad - 2.0, pDist);
    col = mix(col, pCol, edge * 0.92);
  }
  if (!behindPlanet && ringMask > 0.01) {
    // Shadow across planet's far-right side of ring
    float shadow = smoothstep(40.0, 130.0, pr.x);
    col = mix(col, col + ringCol * (1.0 - shadow * 0.55), ringMask * 0.78);
  }

  // Two-layer crisp twinkling starfield
  vec2 sg1 = floor(sp / 48.0);
  vec2 sf1 = fract(sp / 48.0) - 0.5;
  float sRnd1 = hash21(sg1);
  if (sRnd1 > 0.42) {
    vec2 offset = vec2(hash21(sg1 + 7.1) - 0.5, hash21(sg1 + 19.3) - 0.5) * 0.65;
    float d = length(sf1 - offset) * 48.0;
    float tw = 0.72 + 0.28 * sin(t * (1.4 + sRnd1 * 2.5) + sRnd1 * 40.0);
    float bright = exp(-d * d * 0.75) * tw * (0.45 + 0.55 * sRnd1);
    vec3 sCol = mix(vec3(0.68, 0.84, 1.0), vec3(1.0, 0.88, 0.72), fract(sRnd1 * 7.3));
    col += sCol * bright * 0.95;
  }
  vec2 sg2 = floor(sp / 22.0);
  vec2 sf2 = fract(sp / 22.0) - 0.5;
  float sRnd2 = hash21(sg2 + 91.7);
  if (sRnd2 > 0.74) {
    vec2 offset = vec2(hash21(sg2 + 3.3) - 0.5, hash21(sg2 + 41.2) - 0.5) * 0.6;
    float d = length(sf2 - offset) * 22.0;
    float bright = exp(-d * d * 1.15) * 0.55;
    col += vec3(0.76, 0.86, 1.0) * bright;
  }

  // Dynamic HDR radial point lights (subtle local bounce — never washes out dark space)
  vec3 lit = vec3(0.0);
  for (int i = 0; i < 8; i++) {
    if (lightPos(i).w > 0.5) {
      vec2 lp = lightPos(i).xy;
      float rad = max(12.0, lightPos(i).z);
      float d = length(sp - lp);
      lit += lightCol(i).rgb * exp(-(d * d) / (rad * rad * 0.26));
    }
  }
  col += lit * 0.15;

  // Subtle rim alert glow when saucer active or on last ship
  if (saucerAlert > 0.5 || lastShip > 0.5) {
    float rimDist = min(min(sp.x, res.x - sp.x), min(sp.y, res.y - sp.y));
    float pulse = 0.5 + 0.5 * sin(t * 4.8);
    vec3 alertCol = (saucerAlert > 1.5) ? vec3(0.85, 0.12, 0.68) : vec3(0.75, 0.12, 0.10);
    col += alertCol * exp(-rimDist / 110.0) * (0.14 + 0.16 * pulse);
  }

  // Subtle sci-fi framing edge fade near HUD bands
  float topFade = mstep(res.y - res.w, res.y - res.w - 30.0, sp.y);
  float botFade = smoothstep(res.z, res.z + 24.0, sp.y);
  col *= (0.72 + 0.28 * topFade * botFade);

  colour = vec4(max(col, vec3(0.0)), 1.0);
}`;

export const composite = `void main() {
  if (int(a.x + 0.5) == 2) {          // BBC Micro: straight from the sprites
    colour = vec4(drawn(scene, uv).rgb, 1.0);
    return;
  }
  vec2 at = clamp(uv + twist.xy, vec2(0.0), vec2(1.0)), d = uv - 0.5;
  vec3 c = aces((drawn(scene, at).rgb + drawn(bloom, at).rgb * twist.z) * 1.10);
  c *= clamp(1.0 - dot(d, d) * twist.w, 0.62, 1.0);
  colour = vec4(mix(c, flash.rgb, clamp(flash.w, 0.0, 0.85)), 1.0);
}`;
