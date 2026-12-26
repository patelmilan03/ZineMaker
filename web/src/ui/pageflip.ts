// A book whose pages bend and follow the pointer. Hold a page and it stays
// where it is, even halfway; let go and it finishes the turn or falls back.
// Drawn with WebGL 2; the curve is in pagebend.ts.
import { h, reducedMotion } from './dom.ts';
import { spring, springTo } from './spring.ts';
import { bookShift, dragEnd, dragRange, leafAngle, leafGrid, openness, NX, NY, REACH, TILT } from './pagebend.ts';
import { zinePageSize, type Zine } from '../core/model.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { peekPreview } from '../images/images.ts';

export interface PageFlip {
  /** Goes behind the bars of the screen: a lifted page rises higher than the stage. */
  canvas: HTMLCanvasElement;
  layout(): void;
  /** Turns one leaf on (1) or back (-1). */
  turn(dir: number): void;
  /** Opens there without turning the leaves between. */
  jump(to: number): void;
  destroy(): void;
}

const VIEW = `
uniform vec2 uView; uniform vec2 uCentre; uniform float uScale, uShift, uFar;
const float co = ${Math.cos(TILT).toFixed(6)}, si = ${Math.sin(TILT).toFixed(6)};
vec4 project(vec3 p) {
  vec3 q = vec3(p.x + uShift, p.y, p.z) * uScale;
  float dist = uFar - (q.y * si + q.z * co);
  vec2 at = vec2(q.x, q.y * co - q.z * si) * uFar + uCentre * dist;
  float n = uFar * 0.3, f = uFar * 3.0;
  return vec4(at / (uView * 0.5), (f + n) / (f - n) * dist - 2.0 * f * n / (f - n), dist);
}`;

const LEAF_VS = `#version 300 es
in vec3 aPos; in float aAngle; in float aS;
uniform float uAspect;
out vec2 vUv; out float vAngle;
${VIEW}
void main() {
  gl_Position = project(aPos);
  vUv = vec2(aS, 0.5 - aPos.y * uAspect);
  vAngle = aAngle;
}`;

const LEAF_FS = `#version 300 es
precision highp float;
in vec2 vUv; in float vAngle;
uniform sampler2D uFront, uBack; uniform float uOpen;
out vec4 colour;
void main() {
  bool front = gl_FrontFacing;
  vec4 page = front ? texture(uFront, vUv) : texture(uBack, vec2(1.0 - vUv.x, vUv.y));
  float side = front ? 1.0 : -1.0;
  // Light from the upper left, in front; darker in the fold.
  float nx = -sin(vAngle) * side, nz = cos(vAngle) * side;
  float lit = max(0.0, (nx * -0.35 + ${(-Math.sin(TILT) * 0.5 + Math.cos(TILT) * 0.8).toFixed(6)} * nz) / 1.0062);
  colour = vec4(page.rgb * clamp((0.62 + 0.44 * lit) * (1.0 - uOpen * 0.34 * exp(-vUv.x * 15.0)), 0.0, 1.0), 1.0);
}`;

/** A flat box on the mat or the pages, with soft edges. */
const SHADE_VS = `#version 300 es
in vec2 aAt;
uniform vec4 uQuad;
out vec2 vAt;
${VIEW}
void main() {
  vAt = mix(uQuad.xy, uQuad.zw, aAt);
  gl_Position = project(vec3(vAt, 0.0));
}`;

const SHADE_FS = `#version 300 es
precision highp float;
in vec2 vAt;
uniform vec4 uBox; uniform float uSoft, uAlpha; uniform vec3 uTint;
out vec4 colour;
void main() {
  vec2 e = smoothstep(uBox.xy - uSoft, uBox.xy + uSoft, vAt) * (1.0 - smoothstep(uBox.zw - uSoft, uBox.zw + uSoft, vAt));
  float a = e.x * e.y * uAlpha;
  colour = vec4(uTint * a, a);
}`;

type Uniforms = (name: string) => WebGLUniformLocation | null;

function program(gl: WebGL2RenderingContext, vs: string, fs: string, attributes: string[]): { use: WebGLProgram; at: Uniforms } {
  const use = gl.createProgram();
  for (const [type, source] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]] as const) {
    const shader = gl.createShader(type)!;
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(use, shader);
  }
  attributes.forEach((name, i) => gl.bindAttribLocation(use, i, name));
  gl.linkProgram(use);
  if (!gl.getProgramParameter(use, gl.LINK_STATUS) && !gl.isContextLost()) throw new Error(gl.getProgramInfoLog(use) || 'Page shader failed');
  const known = new Map<string, WebGLUniformLocation | null>();
  return {
    use,
    at: (name) => {
      if (!known.has(name)) known.set(name, gl.getUniformLocation(use, name));
      return known.get(name)!;
    },
  };
}

/** Everything that has to be made again when the graphics chip drops the canvas. */
function setUp(gl: WebGL2RenderingContext) {
  const leaf = program(gl, LEAF_VS, LEAF_FS, ['aPos', 'aAngle', 'aS']);
  const shade = program(gl, SHADE_VS, SHADE_FS, ['aAt']);

  const index = new Uint16Array(NX * NY * 6);
  for (let c = 0; c < NX * NY; c++) {
    const a = Math.floor(c / NX) * (NX + 1) + (c % NX);
    const d = a + NX + 1;
    index.set([a, a + 1, d + 1, a, d + 1, d], c * 6);
  }
  const leafShape = gl.createVertexArray();
  gl.bindVertexArray(leafShape);
  const points = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, points);
  gl.bufferData(gl.ARRAY_BUFFER, (NX + 1) * (NY + 1) * 20, gl.DYNAMIC_DRAW);
  for (const [i, size, from] of [[0, 3, 0], [1, 1, 12], [2, 1, 16]] as const) {
    gl.enableVertexAttribArray(i);
    gl.vertexAttribPointer(i, size, gl.FLOAT, false, 20, from);
  }
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, index, gl.STATIC_DRAW);

  const quadShape = gl.createVertexArray();
  gl.bindVertexArray(quadShape);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);

  gl.enable(gl.BLEND);
  gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
  gl.depthFunc(gl.LEQUAL);
  return { leaf, shade, leafShape, points, quadShape, anisotropy: gl.getExtension('EXT_texture_filter_anisotropic') };
}

/**
 * The book for a zine, listening for the pointer on `stage`. Null where the
 * browser has no WebGL 2. `onTurned` is called as soon as a turn is decided.
 */
export function createPageFlip(zine: Zine, stage: HTMLElement, initial: number, onTurned: (turned: number) => void): PageFlip | null {
  const canvas = h('canvas', { class: 'flip-canvas', 'aria-hidden': 'true' });
  const context = canvas.getContext('webgl2', { alpha: true, antialias: true, premultipliedAlpha: true });
  if (!context) return null;
  const gl = context;
  let kit: ReturnType<typeof setUp>;
  try {
    kit = setUp(gl);
  } catch {
    return null;
  }

  const leaves = zine.pageCount / 2;
  const { widthMm, heightMm } = zinePageSize(zine);
  const aspect = widthMm / heightMm;
  const grid = new Float32Array((NX + 1) * (NY + 1) * 5);
  const t = spring(initial); // how many leaves are turned: 2.5 is the third one halfway
  let target = initial; // the resting place it is heading for
  let resting = true;
  let raf = 0;
  let last = 0;
  let destroyed = false;

  // ------------------------------------------------------------ size
  let viewW = 1;
  let viewH = 1;
  let stageH = 1;
  let centreX = 0; // the middle of the stage, from the middle of the canvas, y up
  let centreY = 0;
  let pageW = 1;
  let closedScale = 1;
  let dpr = 1;
  function layout(): void {
    const s = stage.getBoundingClientRect();
    const c = canvas.getBoundingClientRect();
    if (!s.width || !c.width) return;
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    viewW = c.width;
    viewH = c.height;
    stageH = s.height;
    centreX = s.left + s.width / 2 - c.left - c.width / 2;
    centreY = c.top + c.height / 2 - s.top - s.height / 2;
    pageW = Math.max(1, Math.min(s.width * 0.45, s.height * 0.78 * aspect, 420));
    closedScale = Math.max(1, Math.min(1.6, (s.width * 0.78) / pageW, (s.height * 0.8 * aspect) / pageW));
    canvas.width = Math.round(viewW * dpr);
    canvas.height = Math.round(viewH * dpr);
    wake();
  }

  // ------------------------------------------------------------ page pictures
  const pictures = new Map<number, { texture: WebGLTexture; width: number }>();
  const paper = document.createElement('canvas');
  /** Pages needed around `v`: the open spread and the ones a turn either way uncovers. Six at most. */
  function keepPictures(v: number): void {
    const at = Math.floor(v) * 2;
    for (const [p, { texture }] of pictures)
      if (p < at - 2 || p > at + 3) {
        gl.deleteTexture(texture);
        pictures.delete(p);
      }
    for (let p = Math.max(1, at - 2); p <= Math.min(zine.pageCount, at + 3); p++) picture(p);
  }
  function picture(p: number): WebGLTexture {
    const width = Math.round(pageW * closedScale * dpr);
    const known = pictures.get(p);
    if (known?.width === width) return known.texture;
    renderPageToCanvas(zine, p, width, { target: 'thumb', getImage: peekPreview }, paper);
    const texture = known?.texture ?? gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, texture);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, paper);
    gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    if (kit.anisotropy) gl.texParameteri(gl.TEXTURE_2D, kit.anisotropy.TEXTURE_MAX_ANISOTROPY_EXT, 4);
    pictures.set(p, { texture, width });
    return texture;
  }

  // ------------------------------------------------------------ drawing
  function draw(): void {
    if (gl.isContextLost()) return;
    const v = Math.max(0, Math.min(leaves, t.x));
    keepPictures(v);
    const open = openness(v, leaves);
    const turning = Number.isInteger(v) ? null : Math.floor(v);
    const left = Math.floor(v) - 1; // top of the turned pile
    const right = turning === null ? Math.floor(v) : turning + 1; // top of the other pile
    const scale = pageW * (closedScale + (1 - closedScale) * open);

    const place = (p: typeof kit.leaf): void => {
      gl.useProgram(p.use);
      gl.uniform2f(p.at('uView'), viewW, viewH);
      gl.uniform2f(p.at('uCentre'), centreX, centreY);
      gl.uniform1f(p.at('uScale'), scale);
      gl.uniform1f(p.at('uShift'), bookShift(v, leaves));
      gl.uniform1f(p.at('uFar'), stageH * 2.1);
    };
    const leaf = (i: number): void => {
      leafGrid(i, v, leaves, aspect, grid);
      place(kit.leaf);
      gl.uniform1f(kit.leaf.at('uAspect'), aspect);
      gl.uniform1f(kit.leaf.at('uOpen'), open);
      gl.uniform1i(kit.leaf.at('uFront'), 0);
      gl.uniform1i(kit.leaf.at('uBack'), 1);
      const [front, back] = [picture(2 * i + 1), picture(2 * i + 2)];
      gl.activeTexture(gl.TEXTURE1);
      gl.bindTexture(gl.TEXTURE_2D, back);
      gl.activeTexture(gl.TEXTURE0);
      gl.bindTexture(gl.TEXTURE_2D, front);
      gl.bindVertexArray(kit.leafShape);
      gl.bindBuffer(gl.ARRAY_BUFFER, kit.points);
      gl.bufferSubData(gl.ARRAY_BUFFER, 0, grid);
      gl.enable(gl.DEPTH_TEST);
      gl.drawElements(gl.TRIANGLES, NX * NY * 6, gl.UNSIGNED_SHORT, 0);
    };
    /** A soft box, drawn only inside `quad`. Both as left, bottom, right, top in page widths. */
    const shadow = (box: number[], quad: number[], soft: number, alpha: number): void => {
      place(kit.shade);
      gl.uniform4fv(kit.shade.at('uBox'), box);
      gl.uniform4fv(kit.shade.at('uQuad'), quad);
      gl.uniform1f(kit.shade.at('uSoft'), soft);
      gl.uniform1f(kit.shade.at('uAlpha'), alpha);
      gl.uniform3f(kit.shade.at('uTint'), 0.01, 0.09, 0.07);
      gl.bindVertexArray(kit.quadShape);
      gl.disable(gl.DEPTH_TEST);
      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    };

    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    const tall = 0.5 / aspect;
    // The book's own shadow on the mat, down and to the right.
    const [x0, x1] = [left >= 0 ? -1 : 0, right < leaves ? 1 : 0];
    if (x1 > x0) {
      const [dx, dy, soft] = [10 / scale, 16 / scale, 24 / scale];
      const box = [x0 + dx, -tall - dy, x1 + dx, tall - dy];
      shadow(box, [box[0]! - soft, box[1]! - soft, box[2]! + soft, box[3]! + soft], soft, 0.5);
    }
    if (left >= 0) leaf(left);
    if (right < leaves) leaf(right);
    if (turning !== null) {
      // The lifted leaf's soft shadow on the pages under it: to the right, away from the light, and further than the leaf.
      const p = v - turning;
      let x = 0;
      for (let k = 1; k <= NX; k++) x += Math.cos(leafAngle(turning, v, open, k / NX, 0.5)) / NX;
      const edge = Math.max(-1, Math.min(1, x + 0.22 * Math.sin(Math.PI * p)));
      const soft = 20 / scale;
      if (Math.abs(edge) > 0.02 && x1 > x0) shadow([Math.min(0, edge), -tall - soft, Math.max(0, edge), tall + soft], [x0, -tall, x1, tall], soft, 0.32 * Math.sin(Math.PI * p));
      gl.clear(gl.DEPTH_BUFFER_BIT); // it always lies on top of both piles
      leaf(turning);
    }
    canvas.dataset.turned = t.x.toFixed(2); // for the tests
  }

  function wake(): void {
    if (raf || destroyed) return;
    last = performance.now();
    raf = requestAnimationFrame(frame);
  }
  function frame(now: number): void {
    raf = 0;
    const dt = Math.max(0.001, Math.min(0.05, (now - last) / 1000));
    last = now;
    if (!resting) resting = !springTo(t, target, 7.75, dt); // lands without a bounce
    draw();
    if (!resting) raf = requestAnimationFrame(frame);
  }

  // ------------------------------------------------------------ turning
  function decide(to: number): void {
    const next = Math.max(0, Math.min(leaves, to));
    if (next === target) return;
    target = next;
    onTurned(next);
  }
  function go(to: number, speed = t.v): void {
    decide(to);
    if (reducedMotion()) {
      t.x = target;
      t.v = 0;
      resting = true;
    } else {
      t.v = Math.max(-6, Math.min(6, speed));
      resting = false;
    }
    wake();
  }
  function jump(to: number): void {
    decide(to);
    t.x = target;
    t.v = 0;
    resting = true;
    wake();
  }

  // ------------------------------------------------------------ pointer
  let hold: { id: number; x: number; y: number; at: number; from: number; caught: number | null; dragX: number | null; range: [number, number]; lastX: number; moved: number; trail: { x: number; at: number }[] } | null = null;

  const down = (e: PointerEvent): void => {
    if (hold || e.button) return;
    // A pointer on a turning page stops it.
    hold = { id: e.pointerId, x: e.clientX, y: e.clientY, at: performance.now(), from: t.x, caught: resting ? null : t.v, dragX: null, range: [0, 0], lastX: e.clientX, moved: 0, trail: [] };
    resting = true;
    t.v = 0;
  };
  const move = (e: PointerEvent): void => {
    if (!hold || e.pointerId !== hold.id) return;
    if (hold.dragX === null) {
      const dx = e.clientX - hold.x;
      if (Math.abs(dx) < 6 || Math.abs(dx) < Math.abs(e.clientY - hold.y)) return;
      hold.dragX = e.clientX;
      hold.range = dragRange(hold.from, leaves);
      stage.setPointerCapture(e.pointerId);
      stage.classList.add('dragging');
    }
    if (e.clientX !== hold.lastX) hold.moved = e.clientX - hold.lastX;
    hold.lastX = e.clientX;
    const now = performance.now();
    hold.trail.push({ x: e.clientX, at: now });
    while (hold.trail.length > 2 && now - hold.trail[0]!.at > 90) hold.trail.shift();
    if (reducedMotion()) return;
    t.x = Math.max(hold.range[0], Math.min(hold.range[1], hold.from - (e.clientX - hold.dragX) / (pageW * REACH)));
    wake();
  };
  const up = (e: PointerEvent): void => {
    if (!hold || e.pointerId !== hold.id) return;
    const g = hold;
    hold = null;
    stage.classList.remove('dragging');
    const now = performance.now();
    if (g.dragX === null) {
      const r = stage.getBoundingClientRect();
      // Not a tap, or a page held for a while: it goes on where it was going.
      if (e.type === 'pointercancel' || Math.hypot(e.clientX - g.x, e.clientY - g.y) > 8 || (g.caught !== null && now - g.at > 250)) go(target, g.caught ?? 0);
      else go(target + (e.clientX > r.left + r.width / 2 ? 1 : -1), g.caught ?? 0);
      return;
    }
    if (reducedMotion()) {
      const dx = g.lastX - g.x;
      if (e.type !== 'pointercancel' && Math.abs(dx) > 24) go(target + (dx < 0 ? 1 : -1));
      return;
    }
    if (e.type === 'pointercancel') return go(Math.round(t.x), 0);
    const [a, b] = [g.trail[0]!, g.trail.at(-1)!];
    // Held still before letting go: no speed left.
    const speed = now - b.at > 60 || b.at <= a.at ? 0 : -((b.x - a.x) / ((b.at - a.at) / 1000)) / (pageW * REACH);
    go(dragEnd(g.from, t.x, speed, g.moved, leaves), speed);
  };
  stage.addEventListener('pointerdown', down);
  stage.addEventListener('pointermove', move);
  stage.addEventListener('pointerup', up);
  stage.addEventListener('pointercancel', up);

  canvas.addEventListener('webglcontextlost', (e) => e.preventDefault());
  canvas.addEventListener('webglcontextrestored', () => {
    pictures.clear();
    kit = setUp(gl);
    wake();
  });

  return {
    canvas,
    layout,
    turn: (dir) => go(target + dir),
    jump,
    destroy() {
      destroyed = true;
      cancelAnimationFrame(raf);
      gl.getExtension('WEBGL_lose_context')?.loseContext();
    },
  };
}
