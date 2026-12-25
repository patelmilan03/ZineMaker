// Low-poly 3D "How to fold" for mini-zines (three.js, D4a). Ported from the
// demo's ui/foldtutorial.js. The folding maths lives in core/foldmotion.ts.
//
// This module takes ready-made page images, so the same code runs inside the
// web app (foldsheet.ts) and as the standalone bundle Android shows in a
// WebView (standalone.ts, D4c; interface in docs/fold-tutorial-bundle.md).
import * as THREE from 'three';
import { h, fab, segmented, reducedMotion, closestOf } from '../ui/dom.ts';
import { createFoldMotion, ease } from '../core/foldmotion.ts';

const PAPER = '#fbfaf6';
const EDGE = '#e9e4d9';
const CUT_RED = '#c8553d';
const CUT_PAGES = [3, 4, 7, 8]; // pages whose top edge is the slit
const TEXTURE_W = 420;

export type TutorialMode = 'yours' | 'numbers';

export interface FoldTutorialOptions {
  pageWidthMm: number;
  pageHeightMm: number;
  /** Pages 1..8 as images, for each mode (plain renders; the cut line is added here). */
  pages: Record<TutorialMode, CanvasImageSource[]>;
  initialMode: TutorialMode;
  /** Plays the current fold again; made by foldHeader. */
  again: HTMLButtonElement;
  onStep?: (index: number) => void;
  /** The button after the last fold. */
  onDone?: () => void;
  /** 3D can't run here: show the picture steps instead. */
  onFallback?: (reason: string) => void;
  /** The user asked for the picture steps. */
  onPictures?: () => void;
}

export interface FoldTutorial {
  /** One fold on (1) or back (-1), as if its button was pressed. */
  step: (dir: number) => void;
  destroy: () => void;
}

/** The bar on the mat: leave, the title, and the current fold once more. */
export function foldHeader(onClose: () => void, titleId = 'f3-heading'): { el: HTMLElement; again: HTMLButtonElement } {
  const again = h('button', { class: 'pill-btn f3-again', type: 'button', text: 'Play again' });
  return { el: h('header', { class: 'f3-head' }, fab('back', 'Close', onClose, 'icon-btn'), h('h2', { id: titleId, text: 'How to fold' }), again), again };
}

/** Builds the tutorial into `host`. Returns null if it fell back (onFallback was called). */
export function mountFoldTutorial(host: HTMLElement, opts: FoldTutorialOptions): FoldTutorial | null {
  // ------------------------------------------------------------ DOM
  const canvasHost = h('div', { class: 'f3-canvas', role: 'img', 'aria-label': 'Animated 3D folding steps' });
  const resetBtn = fab('rotL', 'Reset camera', () => resetView(), 'icon-btn f3-reset');
  const hint = h('span', { class: 'f3-hint', text: 'Drag to look around' });
  const stage = h('div', { class: 'f3-stage' }, canvasHost, resetBtn, hint);

  const pips = h('div', { class: 'f3-pips', role: 'group', 'aria-label': 'Steps' });
  const stepChip = h('p', { class: 'f3-chip' });
  const stepTitle = h('h3', { class: 'f3-title' });
  const stepText = h('p', { class: 'f3-text' });
  const caption = h('div', { class: 'f3-caption', 'aria-live': 'polite' }, stepChip, stepTitle, stepText);

  const backBtn = h('button', { class: 'btn secondary', type: 'button', text: 'Back' });
  const nextBtn = h('button', { class: 'btn primary f3-next', type: 'button', autofocus: true, text: 'Next fold' });
  const modeSeg = segmented({
    label: 'Printed on the sheet',
    small: true,
    options: [
      { value: 'yours', label: 'Your pages' },
      { value: 'numbers', label: 'Page numbers' },
    ],
    value: opts.initialMode,
    onChange: (v) => setMode(v as TutorialMode),
  });
  const pictures = h('button', { class: 'link-btn', type: 'button', text: 'See the steps as pictures instead' });
  pictures.addEventListener('click', () => opts.onPictures?.());
  const paper = h('div', { class: 'f3-paper' }, pips, caption, h('div', { class: 'f3-nav' }, backBtn, nextBtn), h('div', { class: 'f3-more' }, modeSeg, pictures));

  let renderer: THREE.WebGLRenderer;
  try {
    renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, powerPreference: 'low-power' });
  } catch {
    opts.onFallback?.('This device can’t show 3D right now.');
    return null;
  }
  host.append(stage, paper);

  // ------------------------------------------------------------ scene
  const pw = opts.pageWidthMm / 10;
  const ph = opts.pageHeightMm / 10;
  const t = 0.045;
  const m = createFoldMotion(THREE, { pw, ph, t });

  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  renderer.setClearColor(0x000000, 0);
  canvasHost.appendChild(renderer.domElement);
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(36, 1, 0.5, 400);
  const disposables: Array<{ dispose: () => void }> = [];
  const track = <T extends { dispose: () => void }>(x: T): T => (disposables.push(x), x);
  const mat = (color: THREE.ColorRepresentation, extra: THREE.MeshStandardMaterialParameters = {}) =>
    track(new THREE.MeshStandardMaterial({ color, flatShading: true, roughness: 0.9, metalness: 0, ...extra }));

  scene.add(new THREE.HemisphereLight(0xffffff, 0xb7b0d4, 1.25));
  const sun = new THREE.DirectionalLight(0xffffff, 2.1);
  sun.position.set(-14, 32, 20);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  Object.assign(sun.shadow.camera, { left: -28, right: 28, top: 28, bottom: -28, near: 1, far: 90 });
  sun.shadow.bias = -0.0004;
  sun.shadow.normalBias = 0.02;
  scene.add(sun);

  // The mat is the page's own colour behind the canvas. The scene adds its
  // printed lines, which fade out before the horizon, and the shadows on it.
  const floor = track(new THREE.PlaneGeometry(MAT_SIZE, MAT_SIZE));
  const shade = new THREE.Mesh(floor, track(new THREE.ShadowMaterial({ opacity: 0.32 })));
  shade.receiveShadow = true;
  const lines = new THREE.Mesh(
    floor,
    track(
      new THREE.MeshBasicMaterial({
        color: getComputedStyle(host).getPropertyValue('--on-mat').trim() || '#ffffff',
        map: track(matLines(renderer.capabilities.getMaxAnisotropy())),
        alphaMap: track(matFade()),
        transparent: true,
        depthWrite: false,
      }),
    ),
  );
  shade.rotation.x = lines.rotation.x = -Math.PI / 2;
  shade.position.y = -0.02;
  lines.position.y = -0.01;
  scene.add(shade, lines);

  // Paper panels: thin boxes, printed face on +z.
  const panelGeo = track(new THREE.BoxGeometry(pw, ph, t));
  const edgeMat = mat(EDGE, { flatShading: false });
  const backMat = mat(PAPER, { flatShading: false, roughness: 1 });
  const panels: Record<number, { mesh: THREE.Mesh; front: THREE.MeshStandardMaterial }> = {};
  for (const p of m.pages) {
    const front = track(new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 1 }));
    const mesh = new THREE.Mesh(panelGeo, [edgeMat, edgeMat, edgeMat, edgeMat, front, backMat]);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    mesh.matrixAutoUpdate = false;
    scene.add(mesh);
    panels[p] = { mesh, front };
  }
  // The slit: a dark line along the cut edge, growing as the scissors move.
  const slitMat = mat('#3b3548', { flatShading: false });
  const slits = [7, 8].map((p) => {
    const g = track(new THREE.BoxGeometry(pw, 0.13, t * 1.8));
    g.translate(p === 7 ? -pw / 2 : pw / 2, 0, 0);
    const s = new THREE.Mesh(g, slitMat);
    s.position.set(p === 7 ? pw / 2 : -pw / 2, ph / 2 - 0.065, 0);
    s.visible = false;
    panels[p]!.mesh.add(s);
    return s;
  });
  const scissors = buildScissors(mat, track);
  scissors.root.matrixAutoUpdate = false;
  scene.add(scissors.root);

  // ------------------------------------------------------------ textures
  const textures: Partial<Record<TutorialMode, Record<number, THREE.CanvasTexture>>> = {};
  function makeTextures(mode: TutorialMode): Record<number, THREE.CanvasTexture> {
    const known = textures[mode];
    if (known) return known;
    const out: Record<number, THREE.CanvasTexture> = {};
    const maxAniso = renderer.capabilities.getMaxAnisotropy();
    const th = Math.round((TEXTURE_W * opts.pageHeightMm) / opts.pageWidthMm);
    for (const p of m.pages) {
      const canvas = document.createElement('canvas');
      canvas.width = TEXTURE_W;
      canvas.height = th;
      const ctx = canvas.getContext('2d')!;
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(0, 0, TEXTURE_W, th);
      const img = opts.pages[mode][p - 1];
      if (img) ctx.drawImage(img, 0, 0, TEXTURE_W, th);
      if (CUT_PAGES.includes(p)) {
        ctx.save();
        ctx.strokeStyle = CUT_RED;
        ctx.lineWidth = 4;
        ctx.setLineDash([14, 10]);
        ctx.beginPath();
        ctx.moveTo(0, 2);
        ctx.lineTo(canvas.width, 2);
        ctx.stroke();
        ctx.restore();
      }
      const tex = new THREE.CanvasTexture(canvas);
      tex.colorSpace = THREE.SRGBColorSpace;
      tex.anisotropy = Math.min(8, maxAniso);
      out[p] = track(tex);
    }
    textures[mode] = out;
    return out;
  }
  function setMode(mode: TutorialMode): void {
    modeSeg.setValue(mode);
    const tex = makeTextures(mode);
    for (const p of m.pages) {
      panels[p]!.front.map = tex[p]!;
      panels[p]!.front.needsUpdate = true;
    }
    requestRender();
  }

  // ------------------------------------------------------------ camera
  // Each step frames the paper; R is the radius to keep in view.
  const W = pw * 4;
  const presets = [
    { target: [0, 0, 0.6], az: 0, el: 64, R: W * 0.56 },
    { target: [0, 0, 0], az: -16, el: 50, R: W * 0.55 },
    { target: [0, 0, 0], az: 14, el: 54, R: W * 0.55 },
    { target: [-pw * 0.55, 1.6, 0], az: 26, el: 40, R: W * 0.36 },
    { target: [0, ph * 0.8 + 0.8, 0], az: -6, el: 16, R: W * 0.56 },
    { target: [0, ph / 2 + 0.8, 0], az: 32, el: 38, R: W * 0.36 },
    { target: [0, ph / 2 + 0.8, 0], az: 12, el: 14, R: W * 0.3 },
  ];
  const user = { az: 0, el: 0, zoom: 1 };
  const lerp = (a: number, b: number, k: number) => a + (b - a) * k;
  function placeCamera(time: number): void {
    const i = m.stepIndexAt(time);
    const st = m.steps[i]!;
    const u = Math.min(1, Math.max(0, (time - st.start) / st.dur));
    const from = presets[Math.max(0, i - 1)]!;
    const to = presets[i]!;
    const k = i === 0 ? 1 : ease(Math.min(1, u / 0.4));
    const tgt = [0, 1, 2].map((j) => lerp(from.target[j]!, to.target[j]!, k)) as [number, number, number];
    const az = ((lerp(from.az, to.az, k) + user.az) * Math.PI) / 180;
    const el = (Math.min(86, Math.max(5, lerp(from.el, to.el, k) + user.el)) * Math.PI) / 180;
    const vfov = (camera.fov * Math.PI) / 180;
    const hfov = 2 * Math.atan(Math.tan(vfov / 2) * camera.aspect);
    const dist = (lerp(from.R, to.R, k) * user.zoom) / Math.sin(Math.min(vfov, hfov) / 2);
    camera.position.set(tgt[0] + dist * Math.sin(az) * Math.cos(el), tgt[1] + dist * Math.sin(el), tgt[2] + dist * Math.cos(az) * Math.cos(el));
    camera.lookAt(tgt[0], tgt[1], tgt[2]);
  }
  function resetView(): void {
    user.az = 0;
    user.el = 0;
    user.zoom = 1;
    requestRender();
  }

  // ------------------------------------------------------------ pose + render
  let T = 0;
  function applyPose() {
    const pose = m.poseAt(T);
    for (const p of m.pages) panels[p]!.mesh.matrix.copy(pose.world[p] as THREE.Matrix4);
    slits.forEach((s) => {
      s.visible = pose.cut > 0.001;
      s.scale.x = Math.max(0.001, pose.cut);
    });
    scissors.root.visible = Boolean(pose.scissors.visible);
    if (pose.scissors.visible) {
      scissors.root.matrix.copy(pose.scissors.matrix as THREE.Matrix4);
      scissors.setOpen(pose.scissors.open ?? 0);
    }
    return pose;
  }

  let shownStep = -1;
  let playing = false;
  function updateUi(step: number): void {
    if (step !== shownStep) {
      shownStep = step;
      const st = m.steps[step]!;
      stepChip.textContent = `Step ${step + 1} of ${m.steps.length}`;
      stepTitle.textContent = st.title;
      stepText.textContent = st.caption;
      canvasHost.setAttribute('aria-label', `3D animation, step ${step + 1}: ${st.title}`);
      pipBtns.forEach((b, i) => {
        b.classList.toggle('on', i <= step);
        if (i === step) b.setAttribute('aria-current', 'step');
        else b.removeAttribute('aria-current');
      });
      if (step > 0) hint.classList.add('gone');
      backBtn.disabled = step === 0;
      nextBtn.textContent = step === m.steps.length - 1 ? 'That was the last one' : 'Next fold';
      opts.onStep?.(step);
    }
  }

  function resize(): void {
    const r = canvasHost.getBoundingClientRect();
    if (!r.width || !r.height) return;
    renderer.setSize(r.width, r.height, false);
    camera.aspect = r.width / r.height;
    camera.updateProjectionMatrix();
    requestRender();
  }

  // ------------------------------------------------------------ playback
  let stopAt = 0;
  let raf = 0;
  let last = 0;
  function requestRender(): void {
    if (!raf) raf = requestAnimationFrame(frame);
  }
  function frame(now: number): void {
    raf = 0;
    const dt = last ? Math.min(0.1, (now - last) / 1000) : 0;
    last = now;
    if (playing) {
      T = Math.min(stopAt, T + dt);
      if (T >= stopAt) playing = false;
    }
    const pose = applyPose();
    placeCamera(T);
    renderer.render(scene, camera);
    updateUi(pose.step);
    if (playing) raf = requestAnimationFrame(frame);
    else last = 0;
  }
  function playTo(from: number, to: number): void {
    T = from;
    if (reducedMotion()) {
      T = to;
      playing = false;
    } else {
      stopAt = to;
      playing = true;
    }
    last = 0;
    requestRender();
  }
  const EPS = 0.0005;
  const stepAt = (time: number) => m.stepIndexAt(Math.min(m.total - EPS, time));
  /** Plays fold [i] from its start. */
  function goTo(i: number): void {
    const st = m.steps[Math.min(m.steps.length - 1, Math.max(0, i))]!;
    playTo(st.start, st.end - EPS);
  }
  const goBack = () => goTo(stepAt(T) - 1);
  const goNext = () => goTo(stepAt(T) + 1);
  const pipBtns = m.steps.map((st, i) => {
    const b = h('button', { type: 'button', 'aria-label': `Step ${i + 1}: ${st.title}` });
    b.addEventListener('click', () => goTo(i));
    pips.appendChild(b);
    return b;
  });
  backBtn.addEventListener('click', goBack);
  const next = () => {
    if (stepAt(T) === m.steps.length - 1) opts.onDone?.();
    else goNext();
  };
  nextBtn.addEventListener('click', next);
  const again = () => goTo(stepAt(T));
  opts.again.addEventListener('click', again);

  // ------------------------------------------------------------ orbit
  const pointers = new Map<number, { x: number; y: number }>();
  let pinch0 = 0;
  let zoom0 = 1;
  const el = renderer.domElement;
  el.addEventListener('pointerdown', (e) => {
    el.setPointerCapture?.(e.pointerId);
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pointers.size === 2) {
      const [a, b] = [...pointers.values()];
      pinch0 = Math.hypot(a!.x - b!.x, a!.y - b!.y) || 1;
      zoom0 = user.zoom;
    }
    hint.classList.add('gone');
  });
  el.addEventListener('pointermove', (e) => {
    const prev = pointers.get(e.pointerId);
    if (!prev) return;
    const cur = { x: e.clientX, y: e.clientY };
    pointers.set(e.pointerId, cur);
    if (pointers.size === 1) {
      user.az -= (cur.x - prev.x) * 0.35;
      user.el += (cur.y - prev.y) * 0.25;
      user.el = Math.max(-60, Math.min(60, user.el));
    } else if (pointers.size === 2) {
      const [a, b] = [...pointers.values()];
      user.zoom = Math.min(1.8, Math.max(0.55, (zoom0 * pinch0) / (Math.hypot(a!.x - b!.x, a!.y - b!.y) || 1)));
    }
    requestRender();
  });
  const up = (e: PointerEvent) => pointers.delete(e.pointerId);
  el.addEventListener('pointerup', up);
  el.addEventListener('pointercancel', up);
  el.addEventListener(
    'wheel',
    (e) => {
      e.preventDefault();
      user.zoom = Math.min(1.8, Math.max(0.55, user.zoom * Math.exp(e.deltaY * 0.0012)));
      requestRender();
    },
    { passive: false },
  );

  // keyboard: left/right arrows step (pickers keep their own arrows)
  const onKey = (e: KeyboardEvent) => {
    if (closestOf(e.target, 'input, textarea, .seg')) return;
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      if (stepAt(T) < m.steps.length - 1) goNext();
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault();
      if (stepAt(T) > 0) goBack();
    }
  };
  const keyTarget = host.closest<HTMLElement>('.sheet') || document.body;
  keyTarget.addEventListener('keydown', onKey);

  const ro = new ResizeObserver(() => resize());
  ro.observe(canvasHost);

  // ------------------------------------------------------------ start
  setMode(opts.initialMode);
  resize();
  goTo(0);

  return {
    step: (dir) => (dir > 0 ? next() : goBack()),
    destroy() {
      playing = false;
      cancelAnimationFrame(raf);
      ro.disconnect();
      keyTarget.removeEventListener('keydown', onKey);
      opts.again.removeEventListener('click', again);
      disposables.forEach((d) => d.dispose?.());
      renderer.dispose();
      renderer.forceContextLoss?.();
    },
  };
}

// ---------------------------------------------------------------- models
type MatFn = (color: THREE.ColorRepresentation, extra?: THREE.MeshStandardMaterialParameters) => THREE.MeshStandardMaterial;
type TrackFn = <T extends { dispose: () => void }>(x: T) => T;

function buildScissors(mat: MatFn, track: TrackFn): { root: THREE.Group; setOpen: (a: number) => void } {
  const root = new THREE.Group();
  const steel = mat('#c9ccd6', { metalness: 0.55, roughness: 0.35 });
  const handleMat = mat('#ee8a5c');
  const L = 7;
  const makeHalf = (sign: number) => {
    const g = new THREE.Group();
    // Flat blade: straight cutting edge facing the paper, curved back.
    const shape = new THREE.Shape();
    const pts: Array<[number, number]> = [
      [0.7, 0],
      [-L, 0],
      [-L * 0.72, 0.38],
      [-L * 0.32, 0.72],
      [0.7, 0.8],
    ];
    shape.moveTo(pts[0]![0], 0);
    pts.slice(1).forEach(([x, y]) => shape.lineTo(x, -y * sign));
    const bladeGeo = track(new THREE.ExtrudeGeometry(shape, { depth: 0.1, bevelEnabled: false }));
    bladeGeo.rotateX(-Math.PI / 2); // shape width -> blade plane, thickness -> y
    bladeGeo.translate(0, -0.05, 0);
    const blade = new THREE.Mesh(bladeGeo, steel);
    blade.position.y = 0.07 * sign;
    blade.castShadow = true;
    const ring = new THREE.Mesh(track(new THREE.TorusGeometry(1.15, 0.3, 4, 8)), handleMat);
    ring.rotation.x = Math.PI / 2;
    ring.position.set(2.9, 0.07 * sign, -1.15 * sign);
    ring.castShadow = true;
    const neck = new THREE.Mesh(track(new THREE.BoxGeometry(1.9, 0.26, 0.42)), handleMat);
    neck.position.set(1.15, 0.07 * sign, -0.42 * sign);
    neck.rotation.y = 0.42 * sign;
    g.add(blade, ring, neck);
    return g;
  };
  const upper = makeHalf(1);
  const lower = makeHalf(-1);
  const screw = new THREE.Mesh(track(new THREE.CylinderGeometry(0.22, 0.22, 0.5, 6)), mat('#8d90a0'));
  root.add(upper, lower, screw);
  return {
    root,
    setOpen(a: number) {
      upper.rotation.y = a / 2;
      lower.rotation.y = -a / 2;
    },
  };
}

// ---------------------------------------------------------------- the mat
const MAT_SIZE = 120; // cm
const MAT_CELL = 3;

/** Five cells of the mat's grid, the outer line a little stronger; repeats. */
function matLines(anisotropy: number): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  const size = (canvas.width = canvas.height = 640);
  const ctx = canvas.getContext('2d')!;
  for (let i = 0; i < 5; i++) {
    ctx.fillStyle = `rgba(255, 255, 255, ${i ? 0.13 : 0.26})`;
    ctx.fillRect((i * size) / 5, 0, 3, size);
    ctx.fillRect(0, (i * size) / 5, size, 3);
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.setScalar(MAT_SIZE / (MAT_CELL * 5));
  tex.anisotropy = Math.min(8, anisotropy);
  return tex;
}

function matFade(): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 256;
  const ctx = canvas.getContext('2d')!;
  const g = ctx.createRadialGradient(128, 128, 40, 128, 128, 128);
  g.addColorStop(0, '#fff');
  g.addColorStop(1, '#000');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 256, 256);
  return new THREE.CanvasTexture(canvas);
}
