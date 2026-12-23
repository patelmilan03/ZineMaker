/* The desk: one printed sheet on a cutting mat is creased, cut along a ruler, pushed into a plus,
   wrapped into a zine, then lifted and flipped, all driven by scroll.
   Units: 1 = 10 cm, so every object is at its real size. y is up, z is towards the viewer.
   Scans (all CC0): stapler, pencils, oak, studio light from Poly Haven; paper from ambientCG. */
import * as T from 'three';
import { BEATS, FOV, shot } from './camera.ts';

const PI = Math.PI,
  MAT = 0.03,
  PW = 0.7425,
  PH = 1.05,
  RA = PH / PW,
  TANF = 2 * Math.tan(((FOV / 2) * PI) / 180);
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)),
  lerp = (a, b, t) => a + (b - a) * t;
const ease = (t) => {
    t = clamp(t);
    return t * t * (3 - 2 * t);
  },
  span = (p, a, b) => ease((p - a) / (b - a));
const cr0 = (p, a) => span(p, a - 0.12, a + 0.12); /* a crease appears while its fold is pressed */
const there = (p, a, b, hold = 0.2) => {
  const u = clamp((p - a) / (b - a)),
    k = (1 - hold) / 2;
  return u < k ? ease(u / k) : u > 1 - k ? ease((1 - u) / k) : 1;
};
const canvas = (w, h) => {
  const c = document.createElement('canvas');
  c.width = Math.round(w);
  c.height = Math.round(h);
  return c;
};
const rand = (s) => () => {
  s = (s * 16807) % 2147483647;
  return s / 2147483647;
};

/* ---- the story, in beats ---- */
const CAPS = [
  [0.75, 1.55, 'c', 'One printed sheet of A4'],
  [1.7, 3.45, 'c', 'Creased into eight'],
  [3.65, 5.05, 'c', 'One cut along the ruler'],
  [5.3, 6.95, 'c', 'Push the two ends together'],
  [7.05, 8.3, 'c', 'Eight pages, no staples'],
  [9.0, 9.85, 'l', 'Your photos,'],
  [9.95, 10.75, 'r', 'your words,'],
  [10.85, 11.65, 'l', 'your paper.'],
];
/* ---------------------------------------------------------------- textures made here */
function matTexture(big, fill, onMat) {
  const W = 10.6,
    H = 6.4,
    k = big ? 380 : 230,
    c = canvas(W * k, H * k),
    x = c.getContext('2d'),
    r = rand(7),
    P = 0.3 * k;
  x.fillStyle = fill;
  x.fillRect(0, 0, c.width, c.height);
  for (let i = 0; i < 90; i++) {
    const X = r() * c.width,
      Y = r() * c.height,
      R = (0.4 + r() * 1.4) * k,
      g = x.createRadialGradient(X, Y, 0, X, Y, R);
    g.addColorStop(0, r() > 0.5 ? 'rgba(120,200,170,.035)' : 'rgba(0,20,14,.07)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = g;
    x.fillRect(X - R, Y - R, 2 * R, 2 * R);
  }
  const iw = c.width - 2 * P,
    ih = c.height - 2 * P,
    cm = k / 10,
    nx = Math.round(iw / cm),
    ny = Math.round(ih / cm),
    line = (a, b, d, e) => {
      x.beginPath();
      x.moveTo(a, b);
      x.lineTo(d, e);
      x.stroke();
    };
  const ink = (a) => 'rgba(' + onMat + ',' + a + ')',
    px = k / 440;
  for (let i = 0; i <= nx; i++) {
    const five = i % 5 === 0;
    x.strokeStyle = ink(five ? 0.42 : 0.17);
    x.lineWidth = (five ? 2.2 : 1.4) * px;
    line(P + i * cm, P, P + i * cm, P + ih);
  }
  for (let i = 0; i <= ny; i++) {
    const five = (ny - i) % 5 === 0;
    x.strokeStyle = ink(five ? 0.42 : 0.17);
    x.lineWidth = (five ? 2.2 : 1.4) * px;
    line(P, P + i * cm, P + iw, P + i * cm);
  }
  x.strokeStyle = ink(0.7);
  x.lineWidth = 2 * px;
  const mm = cm / 10;
  for (let i = 0; i <= nx * 10; i++) {
    const l = i % 10 === 0 ? 0.1 : i % 5 === 0 ? 0.07 : 0.045;
    line(P + i * mm, P + ih, P + i * mm, P + ih + l * k);
    line(P + i * mm, P, P + i * mm, P - l * k * 0.7);
  }
  for (let i = 0; i <= ny * 10; i++) {
    const l = i % 10 === 0 ? 0.1 : i % 5 === 0 ? 0.07 : 0.045;
    line(P, P + ih - i * mm, P - l * k, P + ih - i * mm);
    line(P + iw, P + ih - i * mm, P + iw + l * k * 0.7, P + ih - i * mm);
  }
  x.fillStyle = ink(0.9);
  x.font = '600 ' + 0.052 * k + 'px "Anek Latin Variable",sans-serif';
  x.textAlign = 'center';
  x.textBaseline = 'middle';
  for (let i = 0; i < nx; i++) x.fillText(String(i * 10), P + i * cm + (i ? 0 : 0.05 * k), P + ih + 0.145 * k);
  for (let i = 1; i < ny; i++) {
    x.save();
    x.translate(P - 0.145 * k, P + ih - i * cm);
    x.rotate(-PI / 2);
    x.fillText(String(i * 10), 0, 0);
    x.restore();
  }
  /* angle guides */
  x.save();
  x.beginPath();
  x.rect(P, P, iw, ih);
  x.clip();
  x.strokeStyle = ink(0.3);
  x.lineWidth = 2.4 * px;
  const ox = P + 61 * cm,
    oy = P + ih;
  line(ox, oy, ox + ih, oy - ih);
  line(ox, oy, ox + ih / Math.sqrt(3), oy - ih);
  line(ox, oy, ox - ih, oy - ih);
  line(ox, oy, ox - ih / Math.sqrt(3), oy - ih);
  x.restore();
  x.font = '700 ' + 0.15 * k + 'px "Anek Latin Variable",sans-serif';
  x.fillStyle = ink(0.75);
  [
    [45, 1],
    [60, 1],
    [45, -1],
    [60, -1],
  ].forEach(([d, s]) => {
    const a = (d * PI) / 180,
      R = 13.4 * cm;
    x.save();
    x.translate(ox + s * Math.cos(a) * R, oy - Math.sin(a) * R);
    x.rotate(-s * a);
    x.fillStyle = fill;
    x.fillRect(-0.18 * k, -0.09 * k, 0.36 * k, 0.18 * k);
    x.fillStyle = ink(0.85);
    x.fillText(d + '°', 0, 0.01 * k);
    x.restore();
  });
  /* old cuts */
  for (let i = 0; i < 46; i++) {
    const X = r() * c.width,
      Y = r() * c.height,
      a = r() > 0.5 ? (r() - 0.5) * 0.1 : r() * 3,
      L = (0.3 + r() * 1.6) * k;
    x.strokeStyle = r() > 0.4 ? 'rgba(2,34,26,.5)' : 'rgba(190,230,214,.16)';
    x.lineWidth = (0.8 + r()) * px;
    line(X, Y, X + Math.cos(a) * L, Y + Math.sin(a) * L);
  }
  return { c, W, H };
}
function noiseNormal(size, amp, seed) {
  /* fine pebbled plastic */
  const r = rand(seed),
    h = new Float32Array(size * size);
  for (let i = 0; i < h.length; i++) h[i] = r();
  const at = (x, y) => h[((y + size) % size) * size + ((x + size) % size)],
    b = new Float32Array(size * size);
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      let s = 0;
      for (let j = -1; j < 2; j++) for (let i = -1; i < 2; i++) s += at(x + i, y + j);
      b[y * size + x] = s / 9;
    }
  const d = new Uint8Array(size * size * 4),
    bt = (x, y) => b[((y + size) % size) * size + ((x + size) % size)];
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      const i = (y * size + x) * 4,
        u = (bt(x - 1, y) - bt(x + 1, y)) * amp,
        v = (bt(x, y - 1) - bt(x, y + 1)) * amp,
        l = Math.hypot(u, v, 1);
      d[i] = ((u / l) * 0.5 + 0.5) * 255;
      d[i + 1] = ((v / l) * 0.5 + 0.5) * 255;
      d[i + 2] = ((1 / l) * 0.5 + 0.5) * 255;
      d[i + 3] = 255;
    }
  const t = new T.DataTexture(d, size, size);
  t.wrapS = t.wrapT = T.RepeatWrapping;
  t.magFilter = T.LinearFilter;
  t.minFilter = T.LinearMipmapLinearFilter;
  t.generateMipmaps = true;
  t.needsUpdate = true;
  return t;
}
function rulerTexture() {
  const L = 3.3,
    W = 0.3,
    k = 600,
    c = canvas(L * k, W * k),
    x = c.getContext('2d'),
    r = rand(3);
  x.fillStyle = '#c3c7c8';
  x.fillRect(0, 0, c.width, c.height);
  for (let i = 0; i < 900; i++) {
    x.fillStyle = r() > 0.5 ? 'rgba(255,255,255,.09)' : 'rgba(40,50,55,.08)';
    x.fillRect(r() * c.width - 300, r() * c.height, 200 + r() * 900, 1);
  }
  x.fillStyle = '#1d2324';
  x.textAlign = 'center';
  x.font = '600 34px "Anek Latin Variable",sans-serif';
  const mm = k / 100;
  for (let i = 0; i <= 300; i++) {
    const l = i % 10 === 0 ? 62 : i % 5 === 0 ? 46 : 30,
      X = 0.13 * k + i * mm;
    x.fillRect(X - 0.9, c.height - l, 1.8, l);
    if (i % 10 === 0) x.fillText(String(i / 10), X, c.height - 72);
  }
  x.font = '600 24px "Anek Latin Variable",sans-serif';
  x.fillText('cm   stainless steel', 0.5 * c.width, 40);
  x.beginPath();
  x.arc(c.width - 44, c.height / 2 - 20, 17, 0, 7);
  x.fillStyle = '#0c3a30';
  x.fill();
  return c;
}
function tapeTexture(a, b, seed) {
  const c = canvas(512, 128),
    x = c.getContext('2d'),
    r = rand(seed);
  x.beginPath();
  x.moveTo(8, 0);
  for (let y = 0; y <= 128; y += 8) x.lineTo(4 + r() * 12, y);
  for (let X = 20; X < 495; X += 40) x.lineTo(X, 128);
  for (let y = 128; y >= 0; y -= 8) x.lineTo(508 - r() * 12, y);
  x.closePath();
  x.clip();
  x.fillStyle = a;
  x.fillRect(0, 0, 512, 128);
  x.fillStyle = b;
  for (let i = -2; i < 16; i++) {
    x.save();
    x.translate(i * 42, 0);
    x.transform(1, 0, -0.6, 1, 40, 0);
    x.fillRect(0, 0, 17, 128);
    x.restore();
  }
  for (let i = 0; i < 260; i++) {
    x.fillStyle = 'rgba(255,255,255,.1)';
    x.fillRect(r() * 512, r() * 128, 30 + r() * 50, 1);
  }
  return c;
}

const COMP = {
  v: 'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}',
  /* lens blur: a 36-point spiral, turned by one of nine angles per pixel; the 3x3 pass in f averages those nine away */
  d: `precision highp float;varying vec2 u;uniform sampler2D tC,tD;uniform vec2 res;uniform float near,far,focus,ap,mx;
float lin(float d){return near*far/(far-d*(far-near));}
float coc(vec2 p){float z=lin(texture2D(tD,p).x);return clamp(abs(z-focus)/z*ap*res.y,0.,mx);}
void main(){vec3 c=min(texture2D(tC,u).rgb,vec3(3.))*.03;float n=.03,all=0.;
float self=coc(u),z0=lin(texture2D(tD,u).x),ro=.26667*(mod(gl_FragCoord.x,3.)*3.+mod(gl_FragCoord.y,3.));
for(int i=1;i<TAPS;i++){float f=float(i);float x=f/float(TAPS),r=x*mx;float a=f*2.39996+ro;vec2 p=u+vec2(cos(a),sin(a))*r/res;float s=coc(p),z=lin(texture2D(tD,p).x);vec2 e=vec2(1.6,1.6)/res;float zn=min(min(lin(texture2D(tD,p+e).x),lin(texture2D(tD,p-e).x)),min(lin(texture2D(tD,p+vec2(e.x,-e.y)).x),lin(texture2D(tD,p+vec2(-e.x,e.y)).x)));if(zn<z-.12&&zn<z0-.12)continue;if(z>z0+.05)s=min(s,self);else if(z<z0-.3)s*=.35;float w=smoothstep(r-.6,r+.6,s)*x;all+=x;c+=min(texture2D(tC,p).rgb,vec3(3.))*w;n+=w;}
gl_FragColor=vec4(c/n,max(self,(n-.03)/max(all,1.)*mx)/mx);}`,
  f: `precision highp float;varying vec2 u;uniform sampler2D tC;uniform vec2 res;uniform float vig,fade,mx;uniform vec3 mat;
void main(){vec4 t=texture2D(tC,u);vec3 c=min(t.rgb,vec3(12.));
#if TAPS > 0
float k=smoothstep(.7,2.2,t.a*mx);if(k>0.){vec3 s=vec3(0.);float n=0.;for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){vec4 a=texture2D(tC,u+vec2(float(i),float(j))/res);float w=smoothstep(.2,1.2,a.a*mx)+1e-4;s+=a.rgb*w;n+=w;}c=mix(c,s/n,k);}
#endif
vec2 q=u-.5;c*=1.-vig*smoothstep(.1,.62,dot(q,q)*1.5);
gl_FragColor=vec4(c,1.);
#include <tonemapping_fragment>
#include <colorspace_fragment>
gl_FragColor.rgb=mix(gl_FragColor.rgb,mat,fade*smoothstep(.34,.0,u.y));
float g=fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233)))*43758.5453);gl_FragColor.rgb+=(g-.5)*.012;}`,
};

const b64 = (s) => {
  const b = atob(s),
    a = new Uint8Array(b.length);
  for (let i = 0; i < b.length; i++) a[i] = b.charCodeAt(i);
  return a.buffer;
};

const rgb01 = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);

export class Desk {
  constructor(box, o) {
    this.box = box;
    this.o = o;
    this.dead = false;
    this.ready = false;
    this.p = null;
    this.small = box.clientWidth < 861;
    this.lvl = this.small ? 1 : 0;
    this.slow = 0;
    this.watch();
    this.base = '/desk/';
    this.build().catch((e) => {
      console.warn('desk', e);
      if (!this.dead) {
        this.kill();
        o.onFail(e);
      }
    });
  }
  async build() {
    const cv = (this.cv = document.createElement('canvas'));
    cv.className = 'deskcv';
    cv.setAttribute('aria-hidden', 'true');
    const R = (this.R = new T.WebGLRenderer({ canvas: cv, antialias: false, powerPreference: 'high-performance', alpha: false }));
    R.toneMapping = T.NeutralToneMapping;
    R.toneMappingExposure = 1.2;
    R.shadowMap.enabled = true;
    R.shadowMap.type = T.PCFShadowMap;
    R.shadowMap.autoUpdate = false;
    this.an = Math.min(8, R.capabilities.getMaxAnisotropy());
    cv.addEventListener('webglcontextlost', (e) => {
      e.preventDefault();
      if (!this.dead) {
        this.kill();
        this.o.onFail(new Error('context lost'));
      }
    });
    const S = (this.S = new T.Scene());
    S.background = new T.Color('#1a120c');
    this.cam = new T.PerspectiveCamera(FOV, 1, 1, 60);
    this.dimmed = [];
    const L = new T.TextureLoader(),
      tx = async (n, srgb, rep) => {
        const t = await L.loadAsync(this.base + 'tex/' + n + '.webp');
        if (srgb) t.colorSpace = T.SRGBColorSpace;
        t.anisotropy = this.an;
        if (rep) {
          t.wrapS = t.wrapT = T.RepeatWrapping;
          t.repeat.set(rep[0], rep[1]);
        }
        return t;
      };
    const names = [
      ['oak_c', 1, [2.2, 2.2]],
      ['oak_n', 0, [2.2, 2.2]],
      ['oak_a', 0, [2.2, 2.2]],
      ['paper_n', 0, [5, 3.5]],
      ['stapler_c', 1],
      ['stapler_n', 0],
      ['stapler_a', 0],
      ['pens_c', 1],
      ['pens_n', 0],
      ['pens_a', 0],
    ];
    const [M, ...ts] = await Promise.all([
      fetch(this.base + 'models.json').then((r) => {
        if (!r.ok) throw new Error('models ' + r.status);
        return r.json();
      }),
      ...names.map((a) => tx(...a)),
    ]);
    if (this.dead) return;
    const X = (this.X = {});
    names.forEach((a, i) => {
      X[a[0]] = ts[i];
    });
    if (document.fonts && document.fonts.load)
      await Promise.race([Promise.all([document.fonts.load('600 40px "Anek Latin Variable"')]), new Promise((r) => setTimeout(r, 1500))]).catch(() => 0);
    if (this.dead) return;
    await this.rest();
    if (this.dead) return;
    const env = new T.DataTexture(new Uint16Array(b64(M.env)), 128, 64, T.RGBAFormat, T.HalfFloatType);
    env.mapping = T.EquirectangularReflectionMapping;
    env.magFilter = env.minFilter = T.LinearFilter;
    env.needsUpdate = true;
    const pm = new T.PMREMGenerator(R);
    pm.compileEquirectangularShader();
    await this.done();
    await this.rest();
    if (this.dead) return;
    S.environment = pm.fromEquirectangular(env).texture;
    S.environmentIntensity = 0.42;
    pm.dispose();
    env.dispose();
    await this.done();
    await this.rest();
    if (this.dead) return;
    this.lights();
    this.surface();
    await this.rest();
    if (this.dead) return;
    this.sam = this.pick();
    await Promise.race([Promise.all(this.sam.map((z) => this.o.A.ready({ pages: [z.pages[0]] }))), new Promise((r) => setTimeout(r, 4000))]);
    if (this.dead) return;
    this.props(M);
    await this.rest();
    if (this.dead) return;
    this.extras();
    await this.rest();
    if (this.dead) return;
    this.paper();
    this.book();
    await this.art(1);
    if (this.dead) return;
    await this.rest();
    if (this.dead) return;
    this.post();
    this.caps();
    this.night(!!this.o.night);
    let q0 = null;
    try {
      q0 = localStorage.getItem('azq');
    } catch (e) {
      q0 = null;
    }
    this.q0 = q0 = q0 === null ? null : clamp(+q0 || 0, 0, 3);
    this.quality(q0 === null ? 3 : q0);
    this.size();
    await this.rest();
    if (this.dead) return;
    await this.warm();
    if (this.dead) return;
    this.box.appendChild(cv);
    this.ready = true;
    this.o.onReady();
    await this.later();
  }
  draw() {
    const R = this.R,
      q = this.qs.children[0];
    R.setRenderTarget(this.rt);
    R.render(this.S, this.cam);
    if (this.pm.defines.TAPS) {
      q.material = this.dm;
      R.setRenderTarget(this.rt2);
      R.render(this.qs, this.qc);
    }
    this.pm.uniforms.tC.value = this.pm.defines.TAPS ? this.rt2.texture : this.rt.texture;
    q.material = this.pm;
    R.setRenderTarget(null);
    R.render(this.qs, this.qc);
  }
  /* let the browser paint the page before the next piece of work */
  rest() {
    return document.hidden
      ? this.tick()
      : new Promise((r) => {
          const t = setTimeout(r, 120);
          requestAnimationFrame(() =>
            this.tick().then(() => {
              clearTimeout(t);
              r();
            }),
          );
        });
  }
  /* a yield without setTimeout's rounding (4 ms, or a full second in a hidden tab) */
  tick() {
    return new Promise((r) => {
      const c = new MessageChannel();
      c.port1.onmessage = () => {
        c.port1.close();
        r();
      };
      c.port2.postMessage(0);
    });
  }
  /* wait for the graphics card without freezing the page */
  async done() {
    const g = this.R.getContext();
    if (!g.fenceSync) return this.rest();
    const f = g.fenceSync(g.SYNC_GPU_COMMANDS_COMPLETE, 0),
      t = performance.now();
    g.flush();
    while (!this.dead && performance.now() - t < 5000) {
      await this.tick();
      if (g.getSyncParameter(f, g.SYNC_STATUS) === g.SIGNALED) break;
    }
    g.deleteSync(f);
  }
  /* build the shaders for one scene in the background, for the target it will really be drawn to */
  async build1(scene, cam, target) {
    const R = this.R;
    R.setRenderTarget(target);
    const p = R.compileAsync ? R.compileAsync(scene, cam) : (R.compile(scene, cam), null);
    R.setRenderTarget(null);
    await p;
    await this.rest();
  }
  quality(d) {
    /* 0 full, 1 lighter lens, 2 no lens blur and still leaves */
    if (this.lvl) d = Math.max(d, 1);
    this.drop = d;
    const n = this.lvl ? 0 : [36, 16, 0, 0][d];
    if (this.pm.defines.TAPS !== n) {
      [this.pm, this.dm].forEach((m) => {
        m.defines.TAPS = n;
        m.needsUpdate = true;
      });
    }
    const s = d > 1 ? 1024 : 2048,
      m = this.sun.shadow;
    if (d && m.mapSize.x !== s) {
      m.mapSize.set(s, s);
      if (m.map) {
        m.map.dispose();
        m.map = null;
      }
    }
    if (this.rt.samples !== (d > 1 ? 2 : 4)) {
      this.rt.samples = d > 1 ? 2 : 4;
      this.rt.dispose();
    }
    this.sz = '';
    this.size();
  }
  /* behind the first screen, in small steps so the page never freezes: upload every texture, build the shaders,
     draw each stage once at the lowest quality, then climb only as far as the graphics card allows */
  async warm() {
    const R = this.R,
      seen = new Set(),
      list = [],
      q = this.qs.children[0];
    this.S.traverse((o) =>
      [].concat(o.material || []).forEach((m) =>
        ['map', 'normalMap', 'roughnessMap'].forEach((k) => {
          if (m[k] && !seen.has(m[k])) {
            seen.add(m[k]);
            list.push(m[k]);
          }
        }),
      ),
    );
    for (const t of list) {
      R.initTexture(t);
      await this.done();
      await this.rest();
      if (this.dead) return;
    }
    const shaders = async () => {
      if (this.pm.defines.TAPS) {
        q.material = this.dm;
        await this.build1(this.qs, this.qc, this.rt2);
        if (this.dead) return;
      }
      q.material = this.pm;
      await this.build1(this.qs, this.qc, null);
    };
    await this.build1(this.S, this.cam, this.rt);
    if (this.dead) return;
    await shaders();
    if (this.dead) return;
    this.shaders = shaders;
    this.pose(0);
    R.shadowMap.needsUpdate = true;
    this.draw();
    await this.done();
    await this.rest();
    this.p = null;
    this.force = true;
  }
  /* the opening picture needs none of this, so it waits until the scene can already take over: the inside pages,
     one hidden draw of the later stages, then a climb to the best quality this computer can hold (remembered for next time).
     It stops drawing the moment the live desk is on show. */
  async later() {
    const R = this.R,
      shaders = this.shaders;
    await this.art(2);
    if (this.dead) return;
    for (const m of this.leavesM)
      for (const k of ['F', 'B'])
        if (m[k].map) {
          R.initTexture(m[k].map);
          await this.done();
          await this.rest();
          if (this.dead) return;
        }
    for (const p of [4.4, 9.4]) {
      if (this.shown) return;
      this.pose(p);
      R.shadowMap.needsUpdate = true;
      this.draw();
      await this.done();
      await this.rest();
      if (this.dead) return;
    }
    const time = async () => {
        let best = 1e9;
        for (let i = 0; i < 4; i++) {
          if (this.shown) return 1e9;
          this.pose(4.4 + i * 0.01);
          R.shadowMap.needsUpdate = true;
          const t = performance.now();
          this.draw();
          await this.done();
          if (this.dead) return 0;
          if (i) best = Math.min(best, performance.now() - t);
          await this.rest();
        }
        return best;
      },
      cap = (d) => (d < 2 ? 15 : 21);
    let d = this.drop,
      ms = await time();
    if (this.dead) return;
    while (d > 0 && ms < cap(d - 1) && !this.shown) {
      this.quality(d - 1);
      await shaders();
      if (this.dead) return;
      const m = await time();
      if (this.dead) return;
      if (this.shown) return;
      if (m > cap(d - 1)) {
        this.quality(d);
        await shaders();
        if (this.dead) return;
        break;
      }
      ms = m;
      d--;
    }
    this.ms = ms;
    if (!this.shown) this.keep();
    this.p = null;
    this.force = true;
  }
  keep() {
    try {
      localStorage.setItem('azq', this.drop);
    } catch (e) {
      this.q0 = null;
    }
  }
  /* take over from the opening picture at the same view */
  show(p, l) {
    this.shown = true;
    this.p = p;
    this.mx = l.mx;
    this.my = l.my;
    this.tx = l.tx;
    this.ty = l.ty;
    this.force = true;
    this.g0 = performance.now() / 1000;
  }
  night(on) {
    /* after dark: the window goes blue and a desk lamp takes over */
    this.nt = on;
    this.S.environmentIntensity = on ? 0.4 : 0.66;
    this.sun.color.set(on ? '#ffe6cf' : '#ffd7a3');
    this.sun.intensity = on ? 5.2 : 6.1;
    this.sun.map = this.gt;
    this.fillL.color.set(on ? '#8ea9d6' : '#9cc7d8');
    this.fillL.intensity = on ? 0.95 : 0.8;
    this.pm.uniforms.mat.value.set(...rgb01(on ? this.o.mat.night : this.o.mat.day));
    this.gobo(0);
    this.force = true;
  }
  plain() {
    /* 1px stand-ins, so every material shares one compiled shader and the scene starts sooner */
    if (!this.pl) {
      const t = (r, g, b, s) => {
        const x = new T.DataTexture(new Uint8Array([r, g, b, 255]), 1, 1);
        if (s) x.colorSpace = T.SRGBColorSpace;
        x.needsUpdate = true;
        return x;
      };
      this.pl = { map: t(255, 255, 255, 1), normalMap: t(128, 128, 255), roughnessMap: t(255, 255, 255), metalnessMap: t(255, 255, 255) };
    }
    return this.pl;
  }
  std(o, keep) {
    const m = new T.MeshStandardMaterial({ ...this.plain(), ...o });
    if (!keep) this.dimmed.push([m, m.color.clone()]);
    return m;
  }
  mesh(g, m, cast = true) {
    const o = new T.Mesh(g, m);
    o.castShadow = cast;
    o.receiveShadow = true;
    return o;
  }

  lights() {
    const s = (this.sun = new T.SpotLight('#ffd7a3', 5.4, 0, 0.36, 0.5, 0));
    s.position.set(-14, 12.5, 4.5);
    s.target.position.set(-0.6, 0, 0);
    s.castShadow = true;
    const n = this.lvl ? 1024 : 2048;
    s.shadow.mapSize.set(n, n);
    s.shadow.camera.near = 8;
    s.shadow.camera.far = 34;
    s.shadow.bias = -0.0006;
    s.shadow.normalBias = 0.012;
    s.shadow.radius = 3.2;
    this.gob = canvas(256, 256);
    this.gt = new T.CanvasTexture(this.gob);
    this.gt.colorSpace = T.NoColorSpace;
    s.map = this.gt;
    this.S.add(s, s.target);
    const lf = canvas(64, 64),
      x = lf.getContext('2d');
    for (let i = 5; i > 0; i--) {
      x.fillStyle = 'rgba(0,0,0,.24)';
      x.beginPath();
      x.ellipse(32, 32, 9 + i * 4, 3 + i * 2.6, 0, 0, 7);
      x.fill();
    }
    this.leaf = lf;
    const r = rand(11);
    this.leaves = [];
    for (let i = 0; i < 64; i++) {
      const b = i % 4;
      this.leaves.push([[40, 95, 190, 235][b] + (r() - 0.5) * 78, r() * 256, r() * 3.1, 22 + r() * 26, r() * 6.28, 0.35 + r() * 0.5]);
    }
    this.gobo(0);
    const f = new T.DirectionalLight('#9cc7d8', 0.34);
    f.position.set(6, 7, 8);
    this.S.add(f);
    this.fillL = f;
    const k = (this.key = new T.DirectionalLight('#fff1dc', 0.25));
    k.position.set(-3, 7, 9);
    this.S.add(k);
  }
  gobo(t) {
    const x = this.gob.getContext('2d');
    if (this.nt) {
      x.fillStyle = '#2c2c2c';
      x.fillRect(0, 0, 256, 256);
      const g = x.createRadialGradient(140, 128, 10, 140, 128, 122);
      g.addColorStop(0, '#fff');
      g.addColorStop(0.45, '#bdbdbd');
      g.addColorStop(1, 'rgba(44,44,44,0)');
      x.fillStyle = g;
      x.fillRect(0, 0, 256, 256);
      this.gt.needsUpdate = true;
      return;
    }
    x.fillStyle = '#686868';
    x.fillRect(0, 0, 256, 256);
    x.fillStyle = '#fff';
    x.shadowColor = '#fff';
    x.shadowBlur = 13;
    for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) x.fillRect(16 + i * 78, 14 + j * 80, 66, 68);
    x.shadowBlur = 0;
    for (const [X, Y, a, s, ph, sp] of this.leaves) {
      const w = Math.sin(t * sp + ph),
        v = Math.sin(t * 0.31 + ph * 0.2);
      x.save();
      x.translate(X + w * 3 + v * 5, Y + w * 2);
      x.rotate(a + w * 0.12);
      x.drawImage(this.leaf, -s, -s * 0.8, 2 * s, 1.6 * s);
      x.restore();
    }
    this.gt.needsUpdate = true;
  }
  tex(c, srgb = true) {
    const t = new T.CanvasTexture(c);
    if (srgb) t.colorSpace = T.SRGBColorSpace;
    t.anisotropy = this.an;
    return t;
  }
  surface() {
    const X = this.X,
      S = this.S,
      d = this.mesh(new T.PlaneGeometry(40, 40), this.std({ map: X.oak_c, normalMap: X.oak_n, roughnessMap: X.oak_a, roughness: 0.95, color: '#d6ab84' }), false);
    d.rotation.x = -PI / 2;
    d.rotation.z = 0.05;
    S.add(d);
    const { c, W, H } = matTexture(!this.lvl, this.o.mat.fill || '#0c5142', this.o.mat.ink || '206,244,226'),
      r = 0.17,
      w = W / 2,
      h = H / 2,
      sh = new T.Shape();
    sh.moveTo(-w + r, -h);
    sh.lineTo(w - r, -h);
    sh.quadraticCurveTo(w, -h, w, -h + r);
    sh.lineTo(w, h - r);
    sh.quadraticCurveTo(w, h, w - r, h);
    sh.lineTo(-w + r, h);
    sh.quadraticCurveTo(-w, h, -w, h - r);
    sh.lineTo(-w, -h + r);
    sh.quadraticCurveTo(-w, -h, -w + r, -h);
    const b = 0.008,
      g = new T.ExtrudeGeometry(sh, { depth: MAT - 2 * b, bevelThickness: b, bevelSize: b, bevelOffset: -b, bevelSegments: 2, curveSegments: 10 }),
      p = g.attributes.position,
      uv = g.attributes.uv;
    for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / W + 0.5, p.getY(i) / H + 0.5);
    const nn = noiseNormal(128, 1.5, 5);
    nn.repeat.set(26, 18);
    nn.anisotropy = this.an;
    const m = this.mesh(g, this.std({ map: this.tex(c), normalMap: nn, normalScale: new T.Vector2(0.4, 0.4), roughness: 0.72 }), true);
    m.rotation.x = -PI / 2;
    m.position.set(-1.55, b, -0.15);
    S.add(m);
    this.mat = m;
  }
  model(o) {
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.BufferAttribute(new Float32Array(b64(o.p)), 3));
    g.setAttribute('normal', new T.BufferAttribute(new Int8Array(b64(o.n)), 3, true));
    g.setAttribute('uv', new T.BufferAttribute(new Float32Array(b64(o.u)), 2));
    g.setIndex(new T.BufferAttribute(new Uint16Array(b64(o.i)), 1));
    return g;
  }
  props(M) {
    const S = this.S,
      X = this.X,
      A = this.o.A;
    ['stapler_c', 'stapler_n', 'stapler_a', 'pens_c', 'pens_n', 'pens_a'].forEach((k) => {
      X[k].flipY = false;
      X[k].needsUpdate = true;
    });
    const sm = this.std({ map: X.stapler_c, normalMap: X.stapler_n, roughnessMap: X.stapler_a, metalnessMap: X.stapler_a, metalness: 1, roughness: 0.9, side: T.DoubleSide }),
      pmt = this.std({ map: X.pens_c, normalMap: X.pens_n, roughnessMap: X.pens_a, metalnessMap: X.pens_a, metalness: 1, side: T.DoubleSide });
    const put = (o, x, y, z, ry, rx = 0, rz = 0) => {
      o.position.set(x, y, z);
      o.rotation.set(rx, ry, rz, 'YXZ');
      S.add(o);
      return o;
    };
    const st = new T.Group();
    ['base', 'top'].forEach((k) => {
      const m = this.mesh(this.model(M.stapler[k]), sm);
      m.position.fromArray(M.stapler[k].t);
      st.add(m);
    });
    st.scale.setScalar(10);
    put(st, 2.35, MAT + 0.13, -1.62, 2.62);
    const strip = this.mesh(this.model(M.stapler.staples), sm);
    strip.scale.setScalar(10);
    put(strip, 1.42, MAT + 0.021, -1.32, 0.5);
    const sg = this.model(M.stapler.staple_single);
    [
      [1.05, -1.42, 0.3],
      [1.22, -1.55, 1.4],
      [0.9, -1.6, 2.3],
      [1.7, -1.13, 0.9],
      [2.02, 1.0, 1.9],
    ].forEach(([x, z, a]) => {
      const m = this.mesh(sg, sm);
      m.scale.setScalar(11);
      put(m, x, MAT + 0.006, z, a, 0, PI / 2);
    });
    const pen = (k, x, z, ry, y = 0.042) => {
      const m = this.mesh(this.model(M.pens[k]), pmt);
      m.scale.setScalar(10);
      return put(m, x, MAT + y, z, ry);
    };
    pen('pencil_new_a', -2.1, 2.55, 0.62);
    pen('pencil_used', 0.1, -1.95, -0.22);
    pen('eraser', -0.35, 2.0, -0.5, 0.05);
    pen('pen_fancy', 3.05, 0.1, 1.35, 0.05);
    /* paper clips */
    const cp = (s) => {
      const a = [],
        arc = (cx, cy, r, f, t) => {
          for (let i = 0; i <= 10; i++) {
            const q = lerp(f, t, i / 10);
            a.push(new T.Vector3((cx + Math.cos(q) * r) * s, a.length * 0.00005, (cy + Math.sin(q) * r) * s));
          }
        };
      a.push(new T.Vector3(-0.045 * s, 0, 0.08 * s));
      arc(0, -0.1, 0.045, PI, 2 * PI);
      arc(-0.0075, 0.13, 0.0525, 0, PI);
      arc(0.0, -0.13, 0.06, PI, 2 * PI);
      a.push(new T.Vector3(0.06 * s, 0.001, 0.1 * s));
      return new T.TubeGeometry(new T.CatmullRomCurve3(a, false, 'catmullrom', 0.1), 120, 0.0052 * s, 8);
    };
    const wire = this.std({ color: '#d5d8da', metalness: 1, roughness: 0.44 }),
      pinkwire = this.std({ color: '#f0669c', metalness: 0.35, roughness: 0.35 }),
      cg = cp(1.05);
    [
      [-1.95, 1.62, 0.7, wire],
      [1.95, 1.22, 2.2, pinkwire],
      [2.3, 1.34, 0.4, wire],
    ].forEach(([x, z, a, m]) => put(this.mesh(cg, m), x, MAT + 0.007, z, a));
    /* ruler */
    const rm = this.std({ map: this.tex(rulerTexture()), metalness: 0.9, roughness: 0.34 }),
      re = this.std({ color: '#b9bec0', metalness: 1, roughness: 0.3 }),
      ru = (this.ruler = this.mesh(new T.BoxGeometry(3.3, 0.012, 0.3), [re, re, rm, re, re, re]));
    S.add(ru);
    /* craft knife: tip of the blade at the origin, handle along +x */
    const K = (this.knife = new T.Group()),
      steel = this.std({ color: '#dfe3e4', metalness: 1, roughness: 0.2 }),
      alu = this.std({ color: '#c9ced0', metalness: 1, roughness: 0.34 }),
      grip = this.std({ color: '#ee6a9d', roughness: 0.5 }),
      knurl = noiseNormal(64, 5, 9);
    knurl.repeat.set(5, 9);
    const kn = this.std({ color: '#a6acae', metalness: 1, roughness: 0.42, normalMap: knurl });
    const bs = new T.Shape();
    bs.moveTo(0, 0);
    bs.lineTo(0.27, 0.0);
    bs.lineTo(0.31, 0.075);
    bs.lineTo(0.15, 0.075);
    bs.closePath();
    const bl = this.mesh(new T.ExtrudeGeometry(bs, { depth: 0.004, bevelEnabled: false }), steel);
    bl.position.set(0, -0.004, -0.002);
    K.add(bl);
    const lathe = (pts, m) => {
      const q = this.mesh(
        new T.LatheGeometry(
          pts.map(([x, r]) => new T.Vector2(r, x)),
          32,
        ),
        m,
      );
      q.rotation.z = -PI / 2;
      q.position.y = 0.034;
      K.add(q);
    };
    lathe(
      [
        [0.2, 0.018],
        [0.22, 0.03],
        [0.34, 0.04],
        [0.36, 0.046],
      ],
      alu,
    );
    lathe(
      [
        [0.36, 0.046],
        [0.365, 0.05],
        [0.62, 0.05],
        [0.625, 0.046],
      ],
      kn,
    );
    lathe(
      [
        [0.625, 0.044],
        [0.64, 0.049],
        [1.0, 0.052],
        [1.34, 0.046],
        [1.36, 0.04],
      ],
      grip,
    );
    lathe(
      [
        [1.36, 0.042],
        [1.38, 0.046],
        [1.44, 0.044],
        [1.47, 0.03],
        [1.475, 0],
      ],
      alu,
    );
    S.add(K);
    /* photo prints and washi tape */
    const print = (name, x, z, a, y) => {
      const src = A.generate(name),
        c = canvas(720, 1040),
        q = c.getContext('2d');
      q.fillStyle = '#fbfaf6';
      q.fillRect(0, 0, 720, 1040);
      const s = Math.max(648 / src.width, 860 / src.height);
      q.save();
      q.beginPath();
      q.rect(36, 36, 648, 860);
      q.clip();
      q.drawImage(src, 360 - (src.width * s) / 2, 466 - (src.height * s) / 2, src.width * s, src.height * s);
      q.restore();
      const g = new T.PlaneGeometry(0.9, 1.3, 12, 16),
        p = g.attributes.position;
      for (let i = 0; i < p.count; i++) {
        const u = p.getX(i) / 0.45,
          v = p.getY(i) / 0.65;
        p.setZ(i, 0.022 * u * u * (0.5 - 0.5 * v) + 0.002);
      }
      g.computeVertexNormals();
      const m = this.mesh(g, this.std({ map: this.tex(c), roughness: 0.16 }));
      const h = new T.Group();
      m.rotation.x = -PI / 2;
      h.add(m);
      return put(h, x, MAT + y, z, a);
    };
    print('field.4', 1.34, 2.42, 0.16, 0.002);
    print('soft.4', 2.27, 2.36, -0.12, 0.007);
    const tape = (a, b, x, z, r, s, y) => {
      const m = this.std({ map: this.tex(tapeTexture(a, b, s)), transparent: true, opacity: 0.9, roughness: 0.62, polygonOffset: true, polygonOffsetFactor: -2 }),
        q = new T.Mesh(new T.PlaneGeometry(0.6, 0.15), m);
      q.receiveShadow = true;
      put(q, x, MAT + y, z, r);
      q.rotation.set(-PI / 2, 0, r);
      return q;
    };
    tape('#ff96bb', '#ffd3e2', 1.22, 1.8, 0.24, 21, 0.012);
    tape('#f7e65a', '#fff7b8', 2.35, 1.73, -0.2, 22, 0.016);
    /* roll of tape */
    const roll = new T.Group(),
      rg = new T.LatheGeometry(
        [
          [0.17, 0],
          [0.26, 0],
          [0.265, 0.005],
          [0.265, 0.145],
          [0.26, 0.15],
          [0.17, 0.15],
          [0.17, 0],
        ].map((v) => new T.Vector2(v[0], v[1])),
        48,
      ),
      rt = this.mesh(rg, this.std({ color: '#f3dd4c', roughness: 0.55 })),
      core = this.mesh(
        new T.LatheGeometry(
          [
            [0.15, 0.002],
            [0.171, 0.002],
            [0.171, 0.151],
            [0.15, 0.151],
            [0.15, 0.002],
          ].map((v) => new T.Vector2(v[0], v[1])),
          48,
        ),
        this.std({ color: '#b98f64', roughness: 0.9 }),
      );
    roll.add(rt, core);
    put(roll, 3.15, MAT, 1.75, 0);
  }
  /* finished zines, offcuts, pencil shavings and a mug of chai */
  extras() {
    const S = this.S,
      A = this.o.A,
      flat = (g, m, x, y, z, a) => {
        const h = new T.Group(),
          q = this.mesh(g, m);
        q.rotation.x = -PI / 2;
        h.add(q);
        h.position.set(x, MAT + y, z);
        h.rotation.y = a;
        S.add(h);
        return h;
      },
      white = this.std({ color: '#f4f1ea', roughness: 0.92 });
    const zine = (z, w, x, y, a, n) => {
      const G = new T.Group();
      S.add(G);
      const h = w * 1.414,
        c = canvas(520, 736);
      A.drawPage(c.getContext('2d'), z, 0, 0, 0, 520, 736, { ph: true });
      const cover = this.std({ map: this.tex(c), roughness: 0.55 });
      for (let i = 0; i <= n; i++) {
        const top = i === n,
          g = new T.PlaneGeometry(w, h, 10, 4),
          p = g.attributes.position,
          open = 0.035 + 0.05 * (i / n);
        for (let k = 0; k < p.count; k++) {
          const u = p.getX(k) / w + 0.5;
          p.setZ(k, 0.003 + i * 0.006 + open * u * u * (i / n) * w * 1.3);
        }
        g.computeVertexNormals();
        const m = this.mesh(g, top ? cover : white);
        m.rotation.x = -PI / 2;
        m.position.x = (n - i) * 0.0035;
        G.add(m);
      }
      G.position.set(x, MAT, y);
      G.rotation.y = a;
      return G;
    };
    /* the visitor's zines, all one size: where each rests on the desk and where it slides to for the last view */
    const rest = [
        [-3.35, 2.3, 0.2],
        [2.75, 0.55, -0.24],
        [-2.75, -3.05, 0.16],
        [3.75, -0.95, 0.3],
      ],
      n = this.sam.length,
      end =
        n > 3
          ? [
              [-1.14, -0.02, 0.2],
              [1.14, 0.12, -0.2],
              [-0.52, -1.3, -0.08],
              [0.6, -1.24, 0.13],
            ]
          : [
              [-1.14, -0.12, 0.22],
              [1.14, 0.12, -0.2],
              [0.42, -1.26, 0.1],
            ];
    const smp = A.samples();
    this.covers = [];
    this.friends = this.sam.map((z, i) => {
      const g = zine(z, PW * 1.08, ...rest[i], Math.min(6, Math.max(3, Math.round(z.pages.length / 3))));
      g.userData.id = z.id;
      const top = g.children[g.children.length - 1].material,
        s0 = smp[i];
      if (s0) {
        const c = canvas(520, 736);
        A.drawPage(c.getContext('2d'), s0, 0, 0, 0, 520, 736, { ph: true });
        this.covers.push([top, this.tex(c), top.map]);
        top.map = this.covers[i][1];
      }
      return [g, rest[i], end[i]];
    });
    this.lift = this.sam.map(() => 0);
    const r = rand(77),
      pinkp = this.std({ color: '#ff9fc0', roughness: 0.9 }),
      lem = this.std({ color: '#f3df62', roughness: 0.9 });
    [
      [2.2, -0.62, 0.9, 0.62, 0.05, white],
      [2.42, -0.5, 2.1, 0.4, 0.045, pinkp],
      [-1.9, -1.35, 0.35, 0.7, 0.04, white],
      [-2.05, -1.2, 1.2, 0.3, 0.06, lem],
      [1.75, 1.55, -0.5, 0.5, 0.035, white],
      [-1.25, 1.95, 2.6, 0.34, 0.05, pinkp],
    ].forEach(([x, z, a, l, w, m]) => {
      const g = new T.PlaneGeometry(l, w, 14, 1),
        p = g.attributes.position,
        b = 0.05 + r() * 0.09;
      for (let k = 0; k < p.count; k++) {
        const u = (p.getX(k) / l) * 2;
        p.setZ(k, 0.004 + b * Math.max(0, u - 0.1) ** 2);
        p.setY(k, p.getY(k) * (1 - 0.3 * Math.abs(u)) + 0.03 * u * u * l);
      }
      g.computeVertexNormals();
      m.side = T.DoubleSide;
      flat(g, m, x, 0.001, z, a);
    });
    const tri = new T.Shape();
    tri.moveTo(0, 0);
    tri.lineTo(0.17, 0.02);
    tri.lineTo(0.03, 0.14);
    const tg = new T.ShapeGeometry(tri);
    [
      [-1.72, -1.5, 1],
      [2.5, -0.8, 3],
      [0.62, 1.62, 5],
    ].forEach(([x, z, a], i) => flat(tg, [white, lem, white][i], x, 0.004, z, a));
    const wood = this.std({ color: '#d9ab78', roughness: 0.85, side: T.DoubleSide }),
      rim = this.std({ color: '#c8323f', roughness: 0.6, side: T.DoubleSide });
    [
      [0.95, -1.98, 1],
      [1.12, -1.84, 2.4],
      [0.82, -2.12, 4.1],
      [1.3, -2.06, 5.2],
    ].forEach(([x, z, a], i) => {
      const g = new T.CylinderGeometry(0.022, 0.1, 0.05, 26, 3, true, 0, 3.4 + i * 0.7),
        p = g.attributes.position;
      for (let k = 0; k < p.count; k++) {
        const t = Math.atan2(p.getZ(k), p.getX(k)),
          e = (0.025 - p.getY(k)) / 0.05;
        p.setY(k, p.getY(k) + 0.012 * Math.sin(t * 9) * e + (0.02 * t) / 3);
      }
      g.computeVertexNormals();
      const q = this.mesh(g, wood),
        h = new T.Group(),
        rg = new T.CylinderGeometry(0.1, 0.104, 0.006, 26, 1, true, 0, 3.4 + i * 0.7),
        rp = rg.attributes.position;
      for (let k = 0; k < rp.count; k++) {
        const t = Math.atan2(rp.getZ(k), rp.getX(k));
        rp.setY(k, rp.getY(k) - 0.025 + 0.012 * Math.sin(t * 9) + (0.02 * t) / 3);
      }
      h.add(q, this.mesh(rg, rim));
      h.position.set(x, MAT + 0.05, z);
      h.rotation.set(0.25, a, 0.2);
      S.add(h);
    });
    const lead = this.std({ color: '#2b2b2e', roughness: 0.6 }),
      lg = new T.TetrahedronGeometry(0.009);
    for (let i = 0; i < 26; i++) {
      const m = this.mesh(lg, i % 3 ? wood : lead);
      m.position.set(0.95 + (r() - 0.5) * 0.7, MAT + 0.004, -1.96 + (r() - 0.5) * 0.4);
      m.rotation.set(r() * 3, r() * 3, 0);
      S.add(m);
    }
    const mug = new T.Group(),
      en = this.std({ color: '#ff96bb', roughness: 0.22, side: T.DoubleSide }),
      v = (l) => l.map(([a, b]) => new T.Vector2(a, b)),
      chai = this.std({ color: '#a9683a', roughness: 0.12 });
    mug.add(
      this.mesh(
        new T.LatheGeometry(
          v([
            [0, 0],
            [0.34, 0],
            [0.39, 0.03],
            [0.41, 0.1],
            [0.42, 0.86],
            [0.425, 0.9],
            [0.405, 0.905],
            [0.39, 0.88],
            [0.38, 0.12],
            [0, 0.09],
          ]),
          56,
        ),
        en,
      ),
    );
    const liq = this.mesh(new T.CircleGeometry(0.388, 48), chai, false);
    liq.rotation.x = -PI / 2;
    liq.position.y = 0.76;
    mug.add(liq);
    const hd = this.mesh(new T.TorusGeometry(0.23, 0.05, 14, 30, PI * 1.05), en);
    hd.rotation.z = -PI / 2 - 0.08;
    hd.position.set(0.41, 0.46, 0);
    mug.add(hd);
    mug.position.set(-4.95, MAT, 2.3);
    mug.rotation.y = -0.6;
    S.add(mug);
  }

  /* ---------------------------------------------------------------- the sheet */
  paper() {
    const n = (this.n = 8),
      v = [],
      uv = [],
      ix = [];
    this.vx = [];
    for (let c = 0; c < 4; c++)
      for (let r = 0; r < 2; r++) {
        const o = this.vx.length;
        for (let j = 0; j <= n; j++)
          for (let i = 0; i <= n; i++) {
            this.vx.push([c, r, i / n, j / n]);
            v.push(0, 0, 0);
            uv.push((c + i / n) / 4, (r + j / n) / 2);
          }
        for (let j = 0; j < n; j++)
          for (let i = 0; i < n; i++) {
            const k = o + j * (n + 1) + i;
            ix.push(k, k + 1, k + n + 2, k, k + n + 2, k + n + 1);
          }
      }
    const g = (this.sg = new T.BufferGeometry());
    g.setAttribute('position', new T.Float32BufferAttribute(v, 3));
    g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2));
    g.setIndex(ix);
    const nm = this.X.paper_n,
      ns = new T.Vector2(0.3, 0.3);
    this.front = new T.MeshStandardMaterial({ ...this.plain(), roughness: 0.82, normalMap: nm, normalScale: ns, envMapIntensity: 1.1 });
    this.creases = { value: new T.Vector3() };
    const back = (this.back = new T.MeshStandardMaterial({ ...this.plain(), color: '#f1eee6', roughness: 0.9, normalMap: nm, normalScale: ns }));
    this.real(this.front, true);
    this.real(back, true);
    this.front.shadowSide = T.DoubleSide;
    const a = this.mesh(g, this.front),
      b = this.mesh(this.flip(g), back, false);
    a.frustumCulled = b.frustumCulled = false;
    this.sheet = new T.Group();
    this.sheet.add(a, b);
    this.sheet.position.y = MAT + 0.004;
    this.S.add(this.sheet);
  }
  fold(be, ga, de, cu, flat) {
    /* be long way, ga short way, de both ends, all as tents standing on the mat */
    const p = this.sg.attributes.position,
      a = RA,
      h2 = be / 2,
      g2 = ga / 2,
      cg = Math.cos(g2),
      sg = Math.sin(g2),
      ce = Math.cos(de + g2),
      se = Math.sin(de + g2),
      cb = Math.cos(h2),
      sb = Math.sin(h2),
      low = Math.min(-sg - se, -sg) - a * sb,
      th = 0.003;
    this.vx.forEach(([c, r, s, t], i) => {
      const u = c === 3 || c === 2 ? s : 1 - s,
        sx = c > 1 ? 1 : -1,
        end = c === 0 || c === 3;
      let x = end ? cg + ce * u : cg * u,
        h = end ? -sg - se * u : -sg * u;
      const d = r ? a * t : a * (1 - t);
      let z = d * cb;
      h -= d * sb;
      h -= low;
      const X = (end ? 1 + u : u) * sx;
      if (d < 1e-6 && X > -1.0001 && X < -1 + 2 * cu) z += 0.0085;
      else if (d < a / 5 && X > -1 && X < -1 + 2 * cu) h += 0.012 * (1 - d / (a / 5)) * Math.min(1, cu * 3);
      if (flat) {
        const e = clamp((Math.abs(X) - 1.25) / 0.75),
          f = clamp((d / a - 0.35) / 0.65);
        h += flat * (0.075 * e * e * f * f * (r === 0 && sx > 0 ? 1.5 : 0.8) + 0.012 * e * e);
      }
      p.setXYZ(i, x * sx * PW, (h + 0.0) * PW, ((r ? -z : z) + (r ? -th : th) * sb) * PW);
    });
    p.needsUpdate = true;
    this.normals(this.sg);
  }
  /* paper that behaves like paper: pressed crease lines, a pale cut edge, and light coming faintly through from behind */
  real(m, sheet) {
    m.customProgramCacheKey = () => 'paper';
    const on = { value: sheet ? 1 : 0 },
      none = { value: new T.Vector3() };
    m.onBeforeCompile = (s) => {
      s.uniforms.uCr = sheet ? this.creases : none;
      s.uniforms.uSh = on;
      s.fragmentShader = s.fragmentShader
        .replace(
          '#include <common>',
          `#include <common>
uniform vec3 uCr;uniform float uSh;
float ln(float d,float w){return 1.-smoothstep(w*.35,w,abs(d));}`,
        )
        .replace(
          '#include <map_fragment>',
          `#include <map_fragment>
vec2 pu=vMapUv;float px=max(fwidth(pu.x),1e-5),py=max(fwidth(pu.y),1e-5),wx=max(.0011,px),wy=max(.0016,py);
float wear=.55+.45*sin(pu.x*910.+pu.y*37.)*sin(pu.y*740.);
float cL=ln(pu.y-.5,wy)*uCr.x,cS=ln(pu.x-.5,wx)*uCr.y,cE=max(ln(pu.x-.25,wx),ln(pu.x-.75,wx))*uCr.z,cA=max(cL,max(cS,cE));
diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.93,.91,.87),cA*wear*.62);
float ed=min(min(pu.x,1.-pu.x)/mix(.0028,.0010,uSh),min(pu.y,1.-pu.y)/mix(.0020,.0014,uSh));
diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.95,.94,.91),(1.-smoothstep(.6,1.1,ed))*.8);`,
        )
        .replace(
          '#include <normal_fragment_maps>',
          `#include <normal_fragment_maps>
{vec3 ax=normalize(dFdx(-vViewPosition)*dFdy(vMapUv.y)-dFdy(-vViewPosition)*dFdx(vMapUv.y)+vec3(1e-6)),ay=normalize(cross(normal,ax)+vec3(1e-6));
float bx=.0075,by=.0105;vec2 q=vMapUv;float gx=(exp(-pow((q.x-.5)/bx,2.))*sign(q.x-.5)*uCr.y)+(exp(-pow((q.x-.25)/bx,2.))*sign(q.x-.25)+exp(-pow((q.x-.75)/bx,2.))*sign(q.x-.75))*uCr.z,gy=exp(-pow((q.y-.5)/by,2.))*sign(q.y-.5)*uCr.x;
normal=normalize(normal+(ax*gx*sign(dot(ax,dFdx(-vViewPosition)*dFdx(q.x)+dFdy(-vViewPosition)*dFdy(q.x)))+ay*gy*sign(dot(ay,dFdx(-vViewPosition)*dFdx(q.y)+dFdy(-vViewPosition)*dFdy(q.y))))*.16);}`,
        )
        .replace(
          '#include <lights_fragment_end>',
          `#include <lights_fragment_end>
#if NUM_SPOT_LIGHTS > 0
{vec3 gl=normalize(spotLights[0].position+vViewPosition);float bk=max(0.,dot(-normal,gl));reflectedLight.directDiffuse+=pow(diffuseColor.rgb,vec3(1.25))*spotLights[0].color*RECIPROCAL_PI*bk*.26;}
#endif`,
        );
    };
    return m;
  }
  /* the back of a page: same points, wound the other way, with normals pointing out of the back */
  flip(g) {
    const b = new T.BufferGeometry(),
      i = Array.from(g.index.array);
    for (let k = 0; k < i.length; k += 3) {
      const t = i[k + 1];
      i[k + 1] = i[k + 2];
      i[k + 2] = t;
    }
    b.setIndex(i);
    b.setAttribute('position', g.attributes.position);
    b.setAttribute('uv', g.attributes.uv);
    b.setAttribute('normal', new T.BufferAttribute(new Float32Array(g.attributes.position.count * 3), 3));
    g.userData.back = b;
    return b;
  }
  normals(g) {
    g.computeVertexNormals();
    const a = g.attributes.normal.array,
      n = g.userData.back.attributes.normal;
    for (let i = 0; i < a.length; i++) n.array[i] = -a[i];
    n.needsUpdate = true;
  }
  stand(al, g) {
    /* the ends pushed together (al), then the arms wrapped into a zine (g) */
    const p = this.sg.attributes.position,
      a = RA,
      e = 0.006,
      c0 = Math.cos(al),
      s0 = Math.sin(al),
      W = [];
    let bow = 0.05 * Math.sin(2 * al);
    if (g <= 0) {
      const Lp = [-c0, 0],
        Rp = [c0, 0],
        F = [0, s0],
        K = [0, -s0],
        E0 = [-c0 - 1, 0],
        E1 = [c0 + 1, 0];
      W.push([E0, Lp, 0, 0], [E0, Lp, 0, 0], [Lp, F, 0, 1], [Lp, K, 0, -1], [F, Rp, 0, 1], [K, Rp, 0, -1], [Rp, E1, 0, 0], [Rp, E1, 0, 0]);
    } else {
      bow = 0.13 * Math.sin(PI * g);
      const arm = (d) => {
          const r = ((d * PI) / 180) * (1 - g);
          return [Math.cos(r), Math.sin(r)];
        },
        O = [0, 0],
        F = arm(90),
        K = arm(-90),
        Lf = arm(-180),
        Rt = [1, 0],
        q = g * e * 2.4;
      W.push([Lf, O, -3 * q, 1], [Lf, O, -3 * q, 1], [O, F, 3 * q, 1], [O, K, -q, -1], [F, O, 3 * q, -1], [K, O, -q, 1], [O, Rt, q, 0], [O, Rt, q, 0]);
    }
    this.vx.forEach(([c, r, s, t], i) => {
      const [A, B, oz, bw] = W[c * 2 + r],
        dx = B[0] - A[0],
        dz = B[1] - A[1],
        l = Math.hypot(dx, dz) || 1,
        k = (r ? -e : e) * 0.5,
        b = bow * bw * Math.sin(PI * s) * (0.6 + 0.4 * (r ? 1 - t : t)),
        nx = -dz / l,
        nz = dx / l;
      p.setXYZ(i, (lerp(A[0], B[0], s) + nx * (k + b)) * PW, a * (r ? 1 - t : t) * PW, (lerp(A[1], B[1], s) + nz * (k + b) + oz) * PW);
    });
    p.needsUpdate = true;
    this.normals(this.sg);
  }
  /* ---------------------------------------------------------------- the finished zine */
  book() {
    const nx = (this.bx = 28),
      ny = (this.by = 10),
      ix = [];
    for (let j = 0; j < ny; j++)
      for (let i = 0; i < nx; i++) {
        const k = j * (nx + 1) + i;
        ix.push(k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1);
      }
    this.zine = new T.Group();
    this.leavesM = [];
    for (let i = 0; i < 4; i++) {
      const g = new T.BufferGeometry(),
        uv = [];
      for (let j = 0; j <= ny; j++) for (let k = 0; k <= nx; k++) uv.push(k / nx, j / ny);
      g.setAttribute('position', new T.BufferAttribute(new Float32Array((nx + 1) * (ny + 1) * 3), 3));
      g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2));
      g.setIndex(ix);
      const mk = () => {
        const m = new T.MeshStandardMaterial({ ...this.plain(), roughness: 0.92, normalMap: this.X.paper_n, normalScale: new T.Vector2(0.18, 0.18), envMapIntensity: 1.15 });
        m.shadowSide = T.DoubleSide;
        return this.real(m, false);
      };
      const F = mk(),
        B = mk(),
        a = this.mesh(g, F),
        b = this.mesh(this.flip(g), B, false);
      a.frustumCulled = b.frustumCulled = false;
      this.zine.add(a, b);
      this.leavesM.push({ g, F, B });
    }
    this.S.add(this.zine);
  }
  turn(t) {
    const L = 4,
      eps = 0.0055,
      NX = this.bx,
      NY = this.by,
      open = ease(Math.min(1, t, L - t));
    this.leavesM.forEach(({ g }, i) => {
      const v = g.attributes.position.array,
        p = clamp(t - i);
      let q = 0;
      const under = Math.max(0, i - Math.floor(t)),
        rest = 0.4 * open * (1 - Math.min(0.5, under * 0.07));
      for (let j = 0; j <= NY; j++) {
        const yy = j / NY,
          pj = clamp(p * 1.18 - 0.18 * yy * Math.sin(PI * p)),
          pp = p >= 1 ? 1 : p <= 0 ? 0 : ease(pj) * 0.35 + pj * 0.65,
          b = Math.sin(PI * pp) * 1.35;
        let x = 0,
          z = 0;
        const off = lerp(-i * eps, -(L - 1 - i) * eps, pp);
        for (let k = 0; k <= NX; k++) {
          const s = k / NX,
            r0 = rest * Math.exp(-s * 6),
            f = clamp(r0 + (PI - 2 * r0) * pp + b * (s - 0.42), 0, PI);
          if (k) {
            x += Math.cos(f) / NX;
            z += Math.sin(f) / NX;
          }
          v[q++] = x * PW;
          v[q++] = (yy - 0.5) * PH;
          v[q++] = (z + off) * PW;
        }
      }
      g.attributes.position.needsUpdate = true;
      this.normals(g);
    });
  }
  async art(part) {
    /* print the artwork: called again when the photos and fonts have finished loading */
    const A = this.o.A,
      z = this.o.zine;
    if (!this.ready) await Promise.race([A.ready(z), new Promise((r) => setTimeout(r, 4000))]);
    if (this.dead) return;
    this.ver = A.version;
    const big = !this.lvl,
      run = (this.run = (this.run || 0) + 1),
      W = big ? 2600 : 1500,
      c = canvas(W, W / Math.SQRT2),
      x = c.getContext('2d');
    A.drawSide(x, z, A.sides(z)[0], c.width, c.height, { ph: true });
    const set = (m, k) => {
      const o = m.map;
      m.map = this.tex(k);
      if (o && o !== this.pl.map) o.dispose();
    };
    if (part !== 2) set(this.front, c);
    if (part === 1) return;
    for (let i = 0; i < 8; i++) {
      if (i % 3 === 2) await this.o.pause();
      if (this.dead || run !== this.run) return;
      const w = big ? 1000 : 640,
        k = canvas(w, w * RA),
        y = k.getContext('2d');
      if (i % 2) {
        y.translate(w, 0);
        y.scale(-1, 1);
        const s = canvas(w, w * RA);
        A.drawPage(s.getContext('2d'), z, i, 0, 0, s.width, s.height, { ph: true });
        y.drawImage(s, 0, 0);
      } else A.drawPage(y, z, i, 0, 0, k.width, k.height, { ph: true });
      set(this.leavesM[i >> 1][i % 2 ? 'B' : 'F'], k);
    }
    this.force = true;
    if (this.ready) this.o.wake();
  }

  /* ---------------------------------------------------------------- lens and captions */
  post() {
    this.rt = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, samples: 4 });
    this.rt.depthTexture = new T.DepthTexture(4, 4);
    this.rt.depthTexture.type = T.UnsignedIntType;
    this.pm = new T.ShaderMaterial({
      vertexShader: COMP.v,
      fragmentShader: COMP.f,
      defines: { TAPS: this.lvl ? 0 : 36 },
      uniforms: {
        tC: { value: this.rt.texture },
        tD: { value: this.rt.depthTexture },
        res: { value: new T.Vector2() },
        near: { value: 1 },
        far: { value: 60 },
        focus: { value: 9 },
        ap: { value: 0.02 },
        mx: { value: 12 },
        vig: { value: 0.5 },
        fade: { value: 0 },
        mat: { value: new T.Vector3(...rgb01(this.o.mat.day)) },
      },
      depthTest: false,
      depthWrite: false,
    });
    this.pm.toneMapped = true;
    this.rt2 = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, depthBuffer: false });
    this.dm = new T.ShaderMaterial({
      vertexShader: COMP.v,
      fragmentShader: COMP.d,
      defines: { TAPS: this.lvl ? 0 : 36 },
      uniforms: { ...this.pm.uniforms, tC: { value: this.rt.texture } },
      depthTest: false,
      depthWrite: false,
      toneMapped: false,
    });
    this.qs = new T.Scene();
    this.qs.add(new T.Mesh(new T.PlaneGeometry(2, 2), this.pm));
    this.qs.children[0].frustumCulled = false;
    this.qc = new T.Camera();
  }
  caps() {
    this.cel = CAPS.map(([a, b, at, t]) => {
      const d = document.createElement('div');
      d.className = 'dcap ' + at;
      t.split(' ').forEach((w, i) => {
        const s = document.createElement('span');
        s.textContent = w;
        s.style.setProperty('--i', i);
        d.append(s, ' ');
      });
      this.o.caps.appendChild(d);
      return d;
    });
  }
  size() {
    const W = this.box.clientWidth,
      H = this.box.clientHeight,
      dpr = Math.min(window.devicePixelRatio || 1, [1.75, 1.35, 1, 0.78][this.drop || 0]),
      k = W + 'x' + H + 'x' + dpr;
    if (k === this.sz || !W) return;
    this.sz = k;
    this.small = W < 861;
    this.W = W;
    this.H = H;
    this.R.setPixelRatio(dpr);
    this.R.setSize(W, H, false);
    [this.rt, this.rt2].forEach((t) => t.setSize(Math.round(W * dpr), Math.round(H * dpr)));
    this.pm.uniforms.res.value.set(W * dpr, H * dpr);
    this.pm.uniforms.mx.value = 0.013 * H * dpr;
    this.cam.aspect = W / H;
    this.force = true;
  }
  pose(p) {
    /* camera */
    const s = shot(p, this.small),
      asp = this.W / this.H,
      look = lerp(1, 0.55, span(p, 7.9, 8.8));
    s[4] += this.mx * 3.4 * look;
    s[3] = clamp(s[3] + this.my * 2.2 * look, 12, 80);
    const dist = Math.max(s[2] / TANF, (s[1] * (this.small ? 0.93 : 1)) / (TANF * asp)),
      pi = (s[3] * PI) / 180,
      ya = (s[4] * PI) / 180,
      t = new T.Vector3(s[5], s[6] + MAT, s[7]),
      c = this.cam;
    c.position.set(t.x + Math.sin(ya) * Math.cos(pi) * dist, t.y + Math.sin(pi) * dist, t.z + Math.cos(ya) * Math.cos(pi) * dist);
    c.near = Math.max(0.5, dist - 9);
    c.far = dist + 24;
    c.lookAt(t);
    c.setViewOffset(this.W, this.H, -s[8] * this.W, -s[9] * this.H - (this.small && p > 0.8 ? 0 : 0), this.W, this.H);
    c.updateProjectionMatrix();
    const U = this.pm.uniforms;
    U.near.value = c.near;
    U.far.value = c.far;
    U.focus.value = dist;
    U.ap.value = lerp(0.035, 0.05, span(p, 1, 4)) - 0.026 * span(p, 5.2, 6);
    this.key.intensity = 1.35 * span(p, 7.95, 8.8) * (1 - span(p, 12.4, 13.25)) + 0.25;
    this.dist = dist;
    /* sheet */
    const inBook = p >= 7.9,
      up = span(p, 5.3, 6.1),
      done = 1 - up;
    this.sheet.visible = !inBook;
    this.zine.visible = inBook;
    if (p < 6.1) {
      const L = there(p, 1.6, 2.35, 0.1),
        Sh = there(p, 2.35, 2.95, 0.1),
        E = there(p, 2.95, 3.5, 0.1),
        cr = (a) => (p > a ? 1 : 0);
      this.fold(
        Math.max(L * PI * 0.66, cr(2) * 0.075 * (1 - 0.85 * span(p, 3.4, 3.8)), up * PI),
        Math.max(Sh * PI * 0.62, cr(2.65) * 0.05 * done * (1 - 0.85 * span(p, 3.4, 3.8))),
        Math.max(E * PI * 0.5, cr(3.2) * 0.07 * done * (1 - 0.85 * span(p, 3.4, 3.8))),
        clamp((p - 3.95) / 0.95),
        1 - span(p, 1.55, 1.9),
      );
    } else if (!inBook) this.stand((span(p, 6.1, 7) * PI) / 2, span(p, 7.02, 7.88));
    if (inBook) {
      const f = clamp((p - 8.85) / 3.5) * 4,
        i = Math.floor(f),
        t4 = Math.min(4, i + ease(clamp((f - i - 0.1) / 0.74))),
        rise = span(p, 7.95, 8.8),
        down = span(p, 12.4, 13.3);
      this.turn(t4);
      const sh = t4 < 1 ? -0.5 * (1 - ease(t4)) : t4 > 3 ? 0.5 * ease(t4 - 3) : 0,
        zz = this.zine;
      zz.position.set(sh * PW * (t4 < 1 ? rise : 1), lerp(lerp(MAT + PH / 2, 0.98, rise), MAT + 0.02, down), 0);
      zz.rotation.set(lerp(lerp(0, -0.66, rise), -PI / 2, down), 0, lerp(0.0, 0.16, down) + (1 - down) * 0.025 * Math.sin(f * 1.6) * rise);
    }
    const own = p > 9.6;
    if (own !== this.own) {
      this.own = own;
      this.covers.forEach(([m, a, b]) => {
        m.map = own ? b : a;
      });
      if (this.friends[3]) this.friends[3][0].visible = own;
    }
    this.friends.forEach(([g, a, b], i) => {
      const u = span(p, 12.35 + i * 0.12, 13.15 + i * 0.12);
      g.position.set(lerp(a[0], b[0], u), MAT + Math.sin(PI * u) * 0.22 + 0.001 * u, lerp(a[1], b[1], u));
      g.rotation.y = lerp(a[2], b[2], u);
      const f = this.lift[i];
      if (f) {
        g.position.y += f * 0.16;
        g.rotation.y *= 1 - f * 0.75;
      }
    });
    if (this.o.end) {
      const on = this.shown && p > 13.05;
      if (this.endOn !== on) {
        this.endOn = on;
        this.o.end.classList.toggle('on', on);
      }
    }
    this.creases.value.set(cr0(p, 2), cr0(p, 2.65), cr0(p, 3.2));
    /* ruler and knife */
    const ri = span(p, 3.3, 3.85) * (1 - span(p, 4.95, 5.4)),
      arcR = Math.sin(PI * ri) * 0.35;
    this.ruler.position.set(lerp(-0.7, 0, ri), MAT + 0.007 + arcR + ri * 0.034, lerp(-2.42, -0.166, ri));
    this.ruler.rotation.y = lerp(0.045, 0, ri);
    const ki = span(p, 3.4, 3.92) * (1 - span(p, 4.93, 5.4)),
      cut = clamp((p - 3.95) / 0.95),
      K = this.knife,
      ark = Math.sin(PI * ki) * 0.55;
    const back = p > 4.9;
    K.position.set(lerp(back ? 1.35 : -1.5, lerp(-1, 1, cut) * PW, ki), lerp(MAT + 0.018, MAT + 0.008, ki) + ark, lerp(back ? 1.5 : 1.36, 0.006, ki));
    K.rotation.set(lerp(-PI / 2, 0, ki), lerp(back ? -0.3 : 0.06, -0.62, ki), lerp(0, 0.72, ki), 'YZX');
    /* mood */
    const dim = span(p, 7.95, 8.8) * (1 - span(p, 12.4, 13.25)),
      k = lerp(1, 0.085, dim);
    if (k !== this.dk) {
      this.dk = k;
      this.dimmed.forEach(([m, col]) => {
        m.color.copy(col).multiplyScalar(k);
        m.envMapIntensity = lerp(1, 0.12, dim);
      });
    }
    U.vig.value = lerp(0.14, 0.75, dim);
    U.fade.value = span(p, 13.0, 13.7);
    this.cel.forEach((el, i) => {
      const on = this.shown && p > CAPS[i][0] && p < CAPS[i][1];
      if (el.__on !== on) {
        el.__on = on;
        el.classList.toggle('on', on);
        el.classList.toggle('past', p >= CAPS[i][1]);
      }
    });
  }
  /* up to four covers from the visitor's own library, topped up with the samples */
  pick() {
    const own = (this.o.mine || []).slice(0, 4),
      have = new Set(own.map((z) => z.id));
    return own.length >= 3 ? own : [...own, ...this.o.A.samples().filter((z) => !have.has(z.id))].slice(0, 3);
  }
  /* which of those covers is under the pointer, once they have gathered */
  over(e) {
    if (!this.ready || this.p < 13.05 || !this.friends) return -1;
    const r = this.cv.getBoundingClientRect(),
      v = new T.Vector2(((e.clientX - r.left) / r.width) * 2 - 1, 1 - ((e.clientY - r.top) / r.height) * 2),
      c = this.ray || (this.ray = new T.Raycaster());
    c.setFromCamera(v, this.cam);
    let best = -1,
      d = 1e9;
    this.friends.forEach(([g], i) => {
      const h = c.intersectObjects(g.children, false)[0];
      if (h && h.distance < d) {
        d = h.distance;
        best = i;
      }
    });
    return best;
  }
  /* the pointer moves the camera a few degrees around the paper */
  watch() {
    this.mx = this.my = this.tx = this.ty = 0;
    const el = this.box.closest('.scroll') || this.box;
    this.onPt = (e) => {
      if (e.pointerType !== 'mouse' || !this.ready) return;
      const r = this.box.getBoundingClientRect();
      if (r.bottom < 0) return;
      this.tx = clamp((e.clientX - r.left) / r.width) * 2 - 1;
      this.ty = clamp((e.clientY - r.top) / r.height) * 2 - 1;
      const h = this.over(e);
      if (h !== this.hot) {
        this.hot = h;
        this.box.style.cursor = h < 0 ? '' : 'pointer';
      }
      this.o.wake();
    };
    this.onTap = (e) => {
      const h = this.over(e);
      if (h >= 0 && this.o.open) this.o.open(this.friends[h][0].userData.id);
    };
    this.box.addEventListener('click', this.onTap);
    this.offPt = () => {
      this.tx = this.ty = 0;
      this.hot = -1;
      if (this.ready) this.o.wake();
    };
    this.ptEl = el;
    el.addEventListener('pointermove', this.onPt, { passive: true });
    el.addEventListener('pointerleave', this.offPt);
  }
  /* returns true while it wants another frame */
  frame(dt, target, still, now) {
    if (!this.ready || this.dead || !this.shown) return false;
    this.size();
    if (!this.W) return false;
    target = clamp(target, 0, BEATS);
    if (still) target = target < 6 ? 1.2 : 10.55;
    const was = this.p;
    if (this.p == null || still) this.p = target;
    else {
      const d = target - this.p;
      this.p = Math.abs(d) < 0.0008 ? target : this.p + d * (1 - Math.exp(-dt * 7));
    }
    const story = this.p !== was || this.force;
    let near = false;
    if (!still) {
      const k = 1 - Math.exp(-dt * 5),
        ax = this.tx - this.mx,
        ay = this.ty - this.my;
      if (Math.abs(ax) + Math.abs(ay) > 0.002) {
        this.mx += ax * k;
        this.my += ay * k;
        near = true;
      }
    } else this.mx = this.my = 0;
    if (this.lift)
      this.lift.forEach((v, i) => {
        const to = this.hot === i && this.p > 13.05 ? 1 : 0,
          d = to - v;
        if (Math.abs(d) > 0.004) {
          this.lift[i] = still ? to : v + d * (1 - Math.exp(-dt * 11));
          near = true;
          this.R.shadowMap.needsUpdate = true;
        } else this.lift[i] = to;
      });
    const moved = story || near;
    if (moved) {
      this.pose(this.p);
      if (story) this.R.shadowMap.needsUpdate = true;
    }
    if (!moved && (still || this.nt || this.drop > 1 || now - (this.last || 0) < 32)) return !still && !this.nt && !(this.drop > 1);
    if ((!still && !moved) || !this.gt0) {
      this.gobo(now / 1000 - this.g0);
      this.gt0 = 1;
    } else if (!still && (this.gc = (this.gc || 0) + 1) % 2) this.gobo(now / 1000 - this.g0);
    this.last = now;
    this.force = false;
    this.draw();
    /* slow computer: lower the resolution, then drop the lens blur */
    if (moved && !still && dt < 0.09) {
      this.slow = this.slow * 0.94 + dt * 0.06;
      this.cnt = (this.cnt || 0) + 1;
      if (this.cnt > 60 && this.slow > 0.028 && (this.drop || 0) < 3) {
        this.cnt = 0;
        this.slow = 0;
        this.quality((this.drop || 0) + 1);
        this.keep();
      }
    }
    return !still && (moved || !(this.nt || this.drop > 1));
  }
  kill() {
    if (this.dead) return;
    this.dead = true;
    if (this.onTap) this.box.removeEventListener('click', this.onTap);
    this.box.style.cursor = '';
    if (this.ptEl) {
      this.ptEl.removeEventListener('pointermove', this.onPt);
      this.ptEl.removeEventListener('pointerleave', this.offPt);
    }
    if (this.o.end) this.o.end.classList.remove('on');
    if (this.cv) this.cv.remove();
    (this.cel || []).forEach((e) => e.remove());
    if (this.S)
      this.S.traverse((o) => {
        if (o.geometry) o.geometry.dispose();
        [].concat(o.material || []).forEach((m) => {
          ['map', 'normalMap'].forEach((k) => m[k] && m[k].dispose());
          m.dispose();
        });
      });
    if (this.rt) {
      this.rt.dispose();
      this.rt2.dispose();
    }
    if (this.R) {
      this.R.dispose();
      this.R.forceContextLoss();
    }
  }
}
