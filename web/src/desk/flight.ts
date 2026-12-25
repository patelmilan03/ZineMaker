// Eight loose photos for the front page's opening: they lift off the printed
// sheet, wait scattered over the mat, then land one by one and turn into the
// printed pages. Bending paper on a small WebGL canvas of its own, seen through
// the same lens as the desk.
import { blankLens, blankSize, deskPoint, lensAt, pixelOf, warp, type Lens } from './camera.ts';

const PAGE_W = 0.7425; // one page of the A4 sheet, in units of 10 cm
const PAGE_H = 1.05;
const SHEET_Y = 0.036; // the sheet's height over the desk
const COUNT = 8;
const PHOTOS = Array.from({ length: COUNT }, (_, i) => i);
const LIFT_ORDER = [3, 0, 5, 2, 6, 1, 4, 7];
const TURN = [-0.2, 0.13, -0.09, 0.2, 0.11, -0.15, 0.17, -0.1]; // how crooked each one lies
const LANE = [0.5, -0.55, 0.15, -0.2, -0.5, 0.45, -0.1, 0.6]; // how far each one strays on its way
// Where they wait, as parts of the screen: the space the headline has just left.
const SPOTS_WIDE = [[0.08, 0.24], [0.21, 0.2], [0.34, 0.25], [0.475, 0.19], [0.075, 0.64], [0.205, 0.6], [0.335, 0.66], [0.46, 0.58]] as const;
const SPOTS_PHONE = [[0.17, 0.12], [0.5, 0.1], [0.83, 0.13], [0.84, 0.3], [0.16, 0.31], [0.5, 0.285], [0.33, 0.475], [0.68, 0.47]] as const;

const clamp01 = (v: number): number => Math.min(1, Math.max(0, v));
const ease = (t: number): number => t * t * (3 - 2 * t);
const lerp = (a: number, b: number, t: number): number => a + (b - a) * t;

type V3 = [number, number, number];
const length = Math.hypot(14, 12.5, 4.5);
const SUN: V3 = [-14 / length, 12.5 / length, 4.5 / length]; // the same window as in the scene

const CLIP = 'uniform mat4 M;uniform vec2 S;vec4 seen(vec3 q){vec4 h=M*vec4(q,1.);return vec4(2.*h.x/S.x-h.z,h.z-2.*h.y/S.y,0.,h.z);}';
// A sheet bent round a cylinder: k is the total turn, A the direction it curls in.
const CARD_VS = `in vec2 g;uniform vec3 C,U,V,N;uniform vec2 Z,A;uniform float k;out vec2 t;out vec3 n;${CLIP}
void main(){vec2 a=(g-.5)*Z;float d=dot(a,A),e=dot(a,vec2(-A.y,A.x)),q=abs(k)<.001?.001:k,r=Z.y/q,f=d/r;vec3 D=U*A.x+V*A.y,E=-U*A.y+V*A.x;t=g;n=normalize(N*cos(f)-D*sin(f));gl_Position=seen(C+D*(r*sin(f))+E*e+N*(r*(1.-cos(f))));}`;
const CARD_FS = `in vec2 t;in vec3 n;uniform sampler2D T;uniform vec2 O;uniform float a;uniform vec3 L,W;out vec4 c;
void main(){vec3 q=normalize(n);float s=clamp(.4+.6*max(dot(q,L),0.)/L.y,.35,1.22),g=pow(max(dot(reflect(-L,q),normalize(vec3(.1,.85,.5))),0.),14.)*.16;vec3 p=texture(T,(O+t)*vec2(.25,.5)).rgb;c=vec4(min(p*W*s+g,1.),1.)*a;}`;
const SHADE_VS = `in vec2 g;uniform vec3 C,U,V;uniform vec2 Z;uniform float b;out vec2 q;${CLIP}
void main(){q=(g-.5)*(Z+4.*b);gl_Position=seen(C+U*q.x+V*q.y);}`;
const SHADE_FS = `in vec2 q;uniform vec2 Z;uniform float b,a;out vec4 c;
void main(){vec2 d=abs(q)-Z*.5+b;float s=length(max(d,0.))+min(max(d.x,d.y),0.);float v=1.-smoothstep(-b,2.*b,s);c=vec4(.004,.02,.018,1.)*(v*a);}`;

interface Program {
  program: WebGLProgram;
  at: Record<string, WebGLUniformLocation | null>;
}

function link(gl: WebGL2RenderingContext, vertex: string, fragment: string): Program {
  const program = gl.createProgram();
  for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, `precision highp float;${fragment}`]] as const) {
    const shader = gl.createShader(type)!;
    gl.shaderSource(shader, `#version 300 es\n${source}`);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
  }
  gl.bindAttribLocation(program, 0, 'g');
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program) ?? 'shader');
  const at: Program['at'] = {};
  for (let i = 0, n = gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS) as number; i < n; i++) {
    const { name } = gl.getActiveUniform(program, i)!;
    at[name] = gl.getUniformLocation(program, name);
  }
  return { program, at };
}

/** One grid of points, bent into each photo by the shader. */
function grid(gl: WebGL2RenderingContext): number {
  const X = 14;
  const Y = 20;
  const points: number[] = [];
  const index: number[] = [];
  for (let j = 0; j <= Y; j++) for (let i = 0; i <= X; i++) points.push(i / X, j / Y);
  for (let j = 0; j < Y; j++) {
    for (let i = 0; i < X; i++) {
      const a = j * (X + 1) + i;
      index.push(a, a + 1, a + X + 1, a + 1, a + X + 2, a + X + 1);
    }
  }
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(points), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(index), gl.STATIC_DRAW);
  return index.length;
}

export interface Flight {
  /** The picture of the empty sheet, shown under a page while its photo is away. */
  setSheet(url: string, night: boolean): void;
  /** x: screens scrolled so far. The lens is where the camera is now. */
  draw(x: number, lens: Lens, width: number, height: number, now: number): void;
  destroy(): void;
}

/** Fills `box` with the empty pages and the photos. Without WebGL the printed sheet simply stays as it is. */
export function createFlight(box: HTMLElement, onReady: () => void): Flight {
  const blanks = PHOTOS.map(() => {
    const el = document.createElement('div');
    el.className = 'lp-blank';
    return el;
  });
  const canvas = document.createElement('canvas');
  canvas.style.display = 'none';
  box.append(...blanks, canvas);

  let ok = false;
  let dead = false;
  let night = false;
  let card: Program;
  let shade: Program;
  let triangles = 0;
  const gl = canvas.getContext('webgl2', { alpha: true, antialias: true, premultipliedAlpha: true });
  if (gl) {
    try {
      card = link(gl, CARD_VS, CARD_FS);
      shade = link(gl, SHADE_VS, SHADE_FS);
      triangles = grid(gl);
      gl.enable(gl.BLEND);
      gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
      const photos = new Image();
      photos.onload = () => {
        if (dead || gl.isContextLost()) return;
        gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, photos);
        gl.generateMipmap(gl.TEXTURE_2D);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        const sharp = gl.getExtension('EXT_texture_filter_anisotropic');
        if (sharp) gl.texParameterf(gl.TEXTURE_2D, sharp.TEXTURE_MAX_ANISOTROPY_EXT, 8);
        ok = true;
        onReady();
      };
      photos.src = '/lay/prints.webp';
      canvas.addEventListener('webglcontextlost', () => (ok = false));
    } catch (e) {
      console.warn('[photos]', e);
    }
  }

  let cutFor: boolean | null = null; // which set of pictures the blanks are cut for
  let spotsFor = '';
  let spots: [number, number][] = [];

  /** Cuts one page out of the picture of the empty sheet, for each photo. */
  function cut(small: boolean): void {
    if (cutFor === small) return;
    cutFor = small;
    const lens = blankLens(small);
    const [w, h] = blankSize(small);
    // A little past the sheet's own edge, and a hair past the next page, so none of the print shows.
    const past = (v: number, edge: number, out: number): number => v + (Math.abs(v) > edge - 0.01 ? Math.sign(v) * 0.03 : out * 0.004);
    blanks.forEach((el, i) => {
      const x0 = ((i % 4) - 2) * PAGE_W;
      const z0 = ((i >> 2) - 1) * PAGE_H;
      const [l, r] = [past(x0, 2 * PAGE_W, -1), past(x0 + PAGE_W, 2 * PAGE_W, 1)];
      const [t, b] = [past(z0, PAGE_H, -1), past(z0 + PAGE_H, PAGE_H, 1)];
      const corner = (x: number, z: number): string => pixelOf(lens, x, SHEET_Y, z).map((v) => `${v.toFixed(1)}px`).join(' ');
      el.style.width = `${w}px`;
      el.style.height = `${h}px`;
      el.style.clipPath = `polygon(${corner(l, t)},${corner(r, t)},${corner(r, b)},${corner(l, b)})`;
    });
  }

  /** One photo at this moment. up: how far it has left the sheet, down: how far it is on its way back. */
  function place(n: number, up: number, down: number, big: number, now: number) {
    const out = clamp01((up - 0.12) / 0.88);
    const back = clamp01(down / 0.72);
    const a = ease(out) * (1 - ease(back)); // 0 on the sheet, 1 at its waiting spot
    const v = back > 0 ? back : out;
    const mid = Math.sin(Math.PI * ease(v));
    const side = n % 2 ? 1 : -1;
    const row = n >> 2;
    const [sx, sz] = spots[n]!;
    const settle = out > 0.72 && !back ? (out - 0.72) / 0.28 : 1;
    const hop = settle < 1 ? Math.abs(Math.sin(settle * Math.PI * 2)) * (1 - settle) * 0.16 : 0;
    const breath = Math.sin(now * 0.0011 + n * 1.7) * 0.05 * a;
    const flutter = Math.sin(v * 15 + n) * mid;
    // The top row is printed upside down, so those photos turn round on the way.
    const yaw = (row ? 0 : Math.PI * (1 - a)) + TURN[n]! * a + mid * 0.3 * side;
    const roll = mid * 0.36 * side + flutter * 0.12;
    const tip = mid * 0.3 * (back > 0 ? 1 : -1) + flutter * 0.08;
    const [cr, sr, ct, st, cy, sy] = [Math.cos(roll), Math.sin(roll), Math.cos(tip), Math.sin(tip), Math.cos(yaw), Math.sin(yaw)];
    // Its axes: turned on the desk, then tipped, then rolled.
    const u: V3 = [cy, 0, -sy];
    const n0: V3 = [sy * st, ct, cy * st];
    const along: V3 = [sy * ct, -st, cy * ct];
    const across = u.map((q, i) => q * cr + n0[i]! * sr) as V3;
    const normal = n0.map((q, i) => q * cr - u[i]! * sr) as V3;
    return {
      n,
      row,
      a,
      yaw,
      across,
      along,
      normal,
      x: lerp(((n % 4) - 1.5) * PAGE_W, sx, a) + mid * LANE[n]! * 0.25,
      y: SHEET_Y + 0.001 + a * (0.01 + n * 0.003) + mid * (0.7 + 0.16 * (n % 3)) + hop,
      z: lerp((row - 0.5) * PAGE_H, sz, a) + mid * LANE[n]!,
      size: lerp(1, big, a),
      bend: 0.2 * a + mid * 1.05 + flutter * 0.45 + breath + hop * 1.6,
      curl: 0.55 * side + 0.9,
      alpha: up < 0.12 ? up / 0.12 : down > 0.72 ? 1 - (down - 0.72) / 0.28 : 1,
    };
  }

  return {
    setSheet(url, dark) {
      night = dark;
      for (const el of blanks) el.style.backgroundImage = `url(${url})`;
    },
    draw(x, lens, W, H, now) {
      const small = W < 861;
      const up = LIFT_ORDER.map((order) => clamp01((x - 0.08 - 0.06 * order) / 0.72));
      const down = PHOTOS.map((n) => clamp01((x - 1.52 - 0.105 * n) / 0.56));
      const on = ok && up.some((v) => v > 0) && down.some((v) => v < 1);
      canvas.style.display = on ? '' : 'none';
      cut(small);
      const at = warp(blankLens(small), lens, SHEET_Y);
      blanks.forEach((el, n) => {
        el.style.transform = at;
        el.style.opacity = on && up[n]! > 0.12 && down[n]! < 0.74 ? '1' : '0';
      });
      if (!on || !gl) return;

      if (spotsFor !== `${W}x${H}`) {
        spotsFor = `${W}x${H}`;
        const start = lensAt(0, W, H);
        spots = (small ? SPOTS_PHONE : SPOTS_WIDE).map(([fx, fy]) => deskPoint(start, fx * W, fy * H, 0.04));
      }
      const dpr = Math.min(window.devicePixelRatio || 1, 1.6);
      const [cw, ch] = [Math.round(W * dpr), Math.round(H * dpr)];
      if (canvas.width !== cw || canvas.height !== ch) {
        canvas.width = cw;
        canvas.height = ch;
      }
      gl.viewport(0, 0, cw, ch);
      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT);
      const m = new Float32Array(16);
      lens.forEach((c, i) => m.set(c, i * 4));
      const photos = PHOTOS.map((n) => place(n, up[n]!, down[n]!, small ? 1.1 : 1.2, now));

      let uni = shade.at;
      gl.useProgram(shade.program);
      gl.uniformMatrix4fv(uni.M!, false, m);
      gl.uniform2f(uni.S!, W, H);
      for (const q of photos) {
        const high = Math.max(0, q.y - SHEET_Y - 0.001);
        const [c, s] = [Math.cos(q.yaw), Math.sin(q.yaw)];
        gl.uniform3f(uni.C!, q.x + high * 1.05 + 0.02 * q.a, 0.034, q.z - high * 0.34 + 0.015 * q.a);
        gl.uniform3f(uni.U!, c, 0, -s);
        gl.uniform3f(uni.V!, s, 0, c);
        gl.uniform2f(uni.Z!, PAGE_W * q.size * (1 - 0.1 * Math.min(1, high)), PAGE_H * q.size * (1 - 0.12 * Math.min(1, high)));
        gl.uniform1f(uni.b!, 0.035 + high * 0.16);
        gl.uniform1f(uni.a!, q.alpha * Math.min(1, q.a * 8) * (0.62 - 0.26 * Math.min(1, high)));
        gl.drawElements(gl.TRIANGLES, triangles, gl.UNSIGNED_SHORT, 0);
      }

      uni = card.at;
      gl.useProgram(card.program);
      gl.uniformMatrix4fv(uni.M!, false, m);
      gl.uniform2f(uni.S!, W, H);
      gl.uniform3f(uni.L!, ...SUN);
      gl.uniform3f(uni.W!, ...((night ? [0.98, 0.91, 0.82] : [1, 0.955, 0.88]) as V3));
      for (const q of photos.sort((p, r) => p.y - r.y)) {
        gl.uniform3f(uni.C!, q.x, q.y, q.z);
        gl.uniform3f(uni.U!, ...q.across);
        gl.uniform3f(uni.V!, ...q.along);
        gl.uniform3f(uni.N!, ...q.normal);
        gl.uniform2f(uni.Z!, PAGE_W * q.size, PAGE_H * q.size);
        gl.uniform2f(uni.A!, Math.cos(q.curl), Math.sin(q.curl));
        gl.uniform1f(uni.k!, q.bend);
        gl.uniform2f(uni.O!, q.n % 4, q.row);
        gl.uniform1f(uni.a!, q.alpha);
        gl.drawElements(gl.TRIANGLES, triangles, gl.UNSIGNED_SHORT, 0);
      }
    },
    destroy() {
      dead = true;
      gl?.getExtension('WEBGL_lose_context')?.loseContext();
      box.replaceChildren();
    },
  };
}
