// Drawn pictures for the front page, the sample zines and the starters: street
// photos as photocopies on coloured paper, a night walk, cut paper shapes and
// pressed plants. Drawn in code, so there is nothing to license or download.
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const lerp = (a, b, t) => a + (b - a) * t;
const GW = 1000,
  GH = 1414;
const rng = (s) => () => {
  s |= 0;
  s = (s + 0x6d2b79f5) | 0;
  let t = Math.imul(s ^ (s >>> 15), 1 | s);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const lin = (c, x0, y0, x1, y1, st) => {
  const g = c.createLinearGradient(x0, y0, x1, y1);
  st.forEach((s, i) => g.addColorStop(i / (st.length - 1), s));
  return g;
};
const rad = (c, x, y, r0, r1, st) => {
  const g = c.createRadialGradient(x, y, r0, x, y, r1);
  st.forEach((s, i) => g.addColorStop(i / (st.length - 1), s));
  return g;
};
const G = (v) => {
  const n = Math.round(v * 255);
  return 'rgb(' + n + ',' + n + ',' + n + ')';
};
const poly = (c, pts, f) => {
  c.beginPath();
  pts.forEach((p, i) => (i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1])));
  c.closePath();
  if (f) {
    c.fillStyle = f;
    c.fill();
  }
};
const disc = (c, x, y, r, f) => {
  c.beginPath();
  c.arc(x, y, r, 0, 7);
  c.fillStyle = f;
  c.fill();
};
const oval = (c, x, y, a, b, r, f) => {
  c.beginPath();
  c.ellipse(x, y, a, b, r, 0, 7);
  c.fillStyle = f;
  c.fill();
};
function grain(c, amt, seed) {
  const d = c.getImageData(0, 0, GW, GH),
    a = d.data;
  let s = seed || 7;
  for (let i = 0; i < a.length; i += 4) {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    const n = (((s >> 8) & 255) / 255 - 0.5) * amt;
    a[i] += n;
    a[i + 1] += n;
    a[i + 2] += n;
  }
  c.putImageData(d, 0, 0);
}
/* photocopier screen: greyscale in, black toner on coloured paper out */
function halftone(c, stock, cell) {
  const d = c.getImageData(0, 0, GW, GH),
    a = d.data,
    f = ((Math.PI * 2) / cell) * 0.7071,
    ca = new Float32Array(GW + GH),
    cb = new Float32Array(GW + GH);
  for (let i = 0; i < GW + GH; i++) {
    ca[i] = Math.cos(i * f);
    cb[i] = Math.cos((i - GH) * f);
  }
  const n = parseInt(stock.slice(1), 16),
    sr = n >> 16,
    sg = (n >> 8) & 255,
    sb = n & 255;
  for (let y = 0, i = 0; y < GH; y++)
    for (let x = 0; x < GW; x++, i += 4) {
      const l = a[i] / 255,
        scr = 0.5 + (ca[x + y] + cb[x - y + GH]) * 0.235;
      const k = l > 0.985 ? 0 : clamp((scr - l) * 5 + 0.5, 0, 1);
      a[i] = sr + (22 - sr) * k;
      a[i + 1] = sg + (24 - sg) * k;
      a[i + 2] = sb + (23 - sb) * k;
    }
  c.putImageData(d, 0, 0);
}
const PINK = '#ff96bb',
  LEMON = '#f7e65a',
  SKY = '#a5d6f3',
  TANG = '#ffb25e',
  WHITE = '#fdfdfb';
const street = {
  auto(c) {
    c.translate(0, 170);
    disc(c, 540, 720, 330, lin(c, 0, 390, 0, 1050, [G(0.96), G(0.55)]));
    oval(c, 500, 1128, 430, 34, 0, G(0.34));
    c.fillStyle = G(0.86);
    poly(
      c,
      [
        [250, 600],
        [745, 600],
        [815, 830],
        [250, 830],
      ],
      G(0.9),
    );
    poly(
      c,
      [
        [250, 690],
        [330, 690],
        [350, 830],
        [250, 830],
      ],
      G(0.25),
    );
    c.fillStyle = G(0.3);
    c.fillRect(250, 780, 330, 50);
    oval(c, 640, 700, 34, 42, 0, G(0.1));
    poly(
      c,
      [
        [585, 830],
        [600, 745],
        [690, 745],
        [705, 830],
      ],
      G(0.16),
    );
    c.beginPath();
    c.moveTo(168, 830);
    c.lineTo(178, 590);
    c.quadraticCurveTo(190, 440, 330, 428);
    c.lineTo(640, 428);
    c.quadraticCurveTo(720, 432, 752, 520);
    c.lineTo(842, 830);
    c.lineTo(796, 830);
    c.lineTo(728, 588);
    c.lineTo(268, 588);
    c.lineTo(262, 830);
    c.closePath();
    c.fillStyle = lin(c, 0, 428, 0, 830, [G(0.03), G(0.22)]);
    c.fill();
    c.strokeStyle = G(0.6);
    c.lineWidth = 7;
    c.beginPath();
    c.moveTo(215, 540);
    c.quadraticCurveTo(250, 470, 340, 462);
    c.lineTo(600, 462);
    c.stroke();
    c.fillStyle = G(0.05);
    c.fillRect(570, 588, 18, 250);
    c.beginPath();
    c.moveTo(150, 822);
    c.lineTo(832, 822);
    c.quadraticCurveTo(915, 880, 908, 985);
    c.lineTo(880, 1040);
    c.lineTo(160, 1040);
    c.quadraticCurveTo(128, 930, 150, 822);
    c.fillStyle = lin(c, 0, 822, 0, 1040, [G(0.74), G(0.3)]);
    c.fill();
    c.fillStyle = G(1);
    c.fillRect(150, 880, 690, 26);
    c.fillStyle = G(0.05);
    c.fillRect(146, 906, 740, 8);
    [
      [298, 1050, 92],
      [768, 1050, 86],
    ].forEach(([x, y, r]) => {
      disc(c, x, y, r + 16, G(0.12));
      disc(c, x, y, r, G(0.02));
      disc(c, x, y, r * 0.56, G(0.75));
      disc(c, x, y, r * 0.22, G(0.05));
    });
    disc(c, 876, 908, 42, G(0.05));
    disc(c, 882, 906, 30, G(1));
    c.strokeStyle = G(0.05);
    c.lineWidth = 12;
    c.beginPath();
    c.moveTo(780, 700);
    c.lineTo(846, 672);
    c.stroke();
    oval(c, 858, 664, 22, 30, 0.3, G(0.05));
  },
  chai(c) {
    oval(c, 520, 1120, 330, 46, 0, G(0.5));
    const L = (y) => 300 + (y - 500) * 0.085,
      R2 = (y) => 700 - (y - 500) * 0.085;
    const N = 12;
    for (let k = 0; k < N; k++) {
      const a = k / N,
        b = (k + 1) / N,
        X = (y, u) => {
          const e = 0.5 - Math.cos(u * Math.PI) / 2;
          return lerp(L(y), R2(y), e);
        };
      poly(
        c,
        [
          [X(500, a), 500],
          [X(500, b), 500],
          [X(1110, b), 1110],
          [X(1110, a), 1110],
        ],
        G(k % 2 ? 0.94 : 0.8),
      );
      const s = 0.22 + 0.34 * Math.abs(Math.sin(k * 1.35));
      poly(
        c,
        [
          [X(620, a), 620],
          [X(620, b), 620],
          [X(1060, b), 1060],
          [X(1060, a), 1060],
        ],
        lin(c, 0, 620, 0, 1060, [G(s + 0.16), G(s * 0.7)]),
      );
    }
    oval(c, 500, 620, 190, 26, 0, G(0.72));
    c.strokeStyle = G(0.05);
    c.lineWidth = 9;
    c.beginPath();
    c.ellipse(500, 500, 200, 28, 0, 0, 7);
    c.stroke();
    c.beginPath();
    c.moveTo(300, 502);
    c.lineTo(L(1110), 1100);
    c.quadraticCurveTo(500, 1150, R2(1110), 1100);
    c.lineTo(700, 502);
    c.stroke();
    c.lineCap = 'round';
    [
      [430, 0],
      [540, 1.2],
      [610, 2.3],
    ].forEach(([x, ph], i) => {
      c.strokeStyle = lin(c, 0, 440, 0, 270, [G(0.35), G(0.96)]);
      c.lineWidth = 26 - i * 5;
      c.beginPath();
      for (let y = 440; y > 285; y -= 8) {
        const X = x + Math.sin((440 - y) / 52 + ph) * 26;
        y === 440 ? c.moveTo(X, y) : c.lineTo(X, y);
      }
      c.stroke();
    });
  },
  crow(c) {
    disc(c, 720, 330, 170, lin(c, 0, 160, 0, 500, [G(0.98), G(0.55)]));
    c.strokeStyle = G(0.03);
    c.lineWidth = 9;
    [
      [930, 60],
      [1040, 80],
      [1150, 40],
    ].forEach(([y, s]) => {
      c.beginPath();
      c.moveTo(-10, y - s);
      c.quadraticCurveTo(500, y + s, 1010, y - s * 0.6);
      c.stroke();
    });
    poly(
      c,
      [
        [330, 800],
        [90, 985],
        [130, 1030],
        [200, 1000],
        [230, 1040],
        [430, 890],
      ],
      G(0.05),
    );
    c.beginPath();
    c.moveTo(250, 860);
    c.quadraticCurveTo(330, 600, 560, 560);
    c.quadraticCurveTo(600, 440, 700, 452);
    c.quadraticCurveTo(790, 470, 780, 560);
    c.quadraticCurveTo(790, 800, 560, 900);
    c.quadraticCurveTo(400, 960, 250, 860);
    c.fillStyle = lin(c, 300, 500, 700, 950, [G(0.28), G(0.02)]);
    c.fill();
    c.beginPath();
    c.moveTo(330, 820);
    c.quadraticCurveTo(440, 640, 610, 660);
    c.quadraticCurveTo(620, 800, 440, 880);
    c.closePath();
    c.fillStyle = lin(c, 330, 640, 600, 880, [G(0.5), G(0.05)]);
    c.fill();
    poly(
      c,
      [
        [768, 500],
        [905, 548],
        [772, 566],
      ],
      G(0.03),
    );
    disc(c, 716, 512, 17, G(1));
    disc(c, 720, 512, 8, G(0));
    c.lineWidth = 12;
    c.beginPath();
    c.moveTo(520, 900);
    c.lineTo(505, 988);
    c.moveTo(585, 885);
    c.lineTo(590, 986);
    c.stroke();
  },
  umbrella(c) {
    const r = rng(4);
    c.lineCap = 'round';
    c.strokeStyle = G(0.4);
    c.lineWidth = 6;
    for (let i = 0; i < 90; i++) {
      const x = r() * 1050,
        y = 290 + r() * 1124;
      c.beginPath();
      c.moveTo(x, y);
      c.lineTo(x - 16, y + 58);
      c.stroke();
    }
    c.strokeStyle = G(0.03);
    c.lineWidth = 20;
    c.beginPath();
    c.moveTo(500, 330);
    c.lineTo(500, 1090);
    c.bezierCurveTo(500, 1200, 350, 1200, 356, 1080);
    c.stroke();
    const xs = [90, 230, 385, 615, 770, 910];
    for (let i = 0; i < 5; i++) {
      c.beginPath();
      c.moveTo(500, 370);
      c.quadraticCurveTo(lerp(500, xs[i], 0.86), 430, xs[i], 760);
      c.quadraticCurveTo((xs[i] + xs[i + 1]) / 2, 690, xs[i + 1], 760);
      c.quadraticCurveTo(lerp(500, xs[i + 1], 0.86), 430, 500, 370);
      c.fillStyle = i % 2 ? lin(c, 0, 370, 0, 760, [G(0.95), G(0.62)]) : lin(c, 0, 370, 0, 760, [G(0.3), G(0.02)]);
      c.fill();
      c.strokeStyle = G(0.03);
      c.lineWidth = 7;
      c.stroke();
    }
    c.lineWidth = 16;
    c.beginPath();
    c.moveTo(500, 370);
    c.lineTo(500, 310);
    c.stroke();
  },
  chappal(c) {
    const one = (x, y, a, m) => {
      c.save();
      c.translate(x, y);
      c.rotate(a);
      c.scale(m, 1);
      const sole = () => {
        c.beginPath();
        c.moveTo(-20, -330);
        c.bezierCurveTo(150, -350, 175, -120, 120, 60);
        c.bezierCurveTo(100, 160, 130, 330, 10, 345);
        c.bezierCurveTo(-120, 345, -100, 180, -115, 60);
        c.bezierCurveTo(-160, -130, -150, -320, -20, -330);
        c.closePath();
      };
      c.save();
      c.translate(22 * m, 26);
      sole();
      c.fillStyle = G(0.05);
      c.fill();
      c.restore();
      sole();
      c.fillStyle = lin(c, 0, -330, 0, 345, [G(0.86), G(0.5)]);
      c.fill();
      c.lineWidth = 7;
      c.strokeStyle = G(0.05);
      c.stroke();
      c.save();
      sole();
      c.clip();
      c.fillStyle = G(0.2);
      for (let yy = -300; yy < 330; yy += 40)
        for (let xx = -140; xx < 150; xx += 40) {
          c.beginPath();
          c.arc(xx + ((yy / 40) & 1) * 20, yy, 5, 0, 7);
          c.fill();
        }
      c.restore();
      c.lineCap = 'round';
      c.lineJoin = 'round';
      c.strokeStyle = G(0.03);
      c.lineWidth = 52;
      c.beginPath();
      c.moveTo(-128, 40);
      c.quadraticCurveTo(-90, -120, -14, -190);
      c.quadraticCurveTo(80, -120, 124, 40);
      c.stroke();
      c.strokeStyle = G(0.55);
      c.lineWidth = 9;
      c.beginPath();
      c.moveTo(-118, 20);
      c.quadraticCurveTo(-80, -112, -14, -180);
      c.stroke();
      disc(c, -14, -206, 24, G(0.03));
      c.restore();
    };
    one(320, 700, -0.16, 1);
    one(690, 780, 0.3, -1);
  },
  kite(c) {
    const r = rng(9);
    for (let i = 0; i < 5; i++) {
      const x = r() * 900,
        y = 330 + i * 230;
      for (let k = 0; k < 5; k++) disc(c, x + k * 62, y + Math.sin(k * 2) * 18, 46 + 18 * Math.sin(k * 0.8), G(0.8));
    }
    c.save();
    c.translate(540, 560);
    c.rotate(0.24);
    const a = 330,
      b = 280;
    poly(
      c,
      [
        [0, -a],
        [b, 0],
        [0, 0],
      ],
      G(0.04),
    );
    poly(
      c,
      [
        [0, -a],
        [-b, 0],
        [0, 0],
      ],
      lin(c, -b, 0, 0, 0, [G(0.7), G(0.4)]),
    );
    poly(
      c,
      [
        [0, a],
        [b, 0],
        [0, 0],
      ],
      lin(c, 0, 0, b, 0, [G(0.4), G(0.72)]),
    );
    poly(
      c,
      [
        [0, a],
        [-b, 0],
        [0, 0],
      ],
      G(0.04),
    );
    disc(c, 0, 0, 96, G(1));
    disc(c, 0, 0, 60, G(0.04));
    c.strokeStyle = G(0.03);
    c.lineWidth = 9;
    c.beginPath();
    c.moveTo(-b, 0);
    c.quadraticCurveTo(0, -150, b, 0);
    c.stroke();
    poly(
      c,
      [
        [0, a - 20],
        [-60, a + 90],
        [60, a + 90],
      ],
      G(0.04),
    );
    c.restore();
    c.strokeStyle = G(0.03);
    c.lineWidth = 5;
    c.beginPath();
    c.moveTo(540, 590);
    c.quadraticCurveTo(480, 1050, 60, 1414);
    c.stroke();
  },
  cat(c) {
    oval(c, 500, 1080, 460, 70, 0, G(0.45));
    c.beginPath();
    c.roundRect(70, 985, 860, 120, 60);
    c.fillStyle = lin(c, 0, 985, 0, 1105, [G(0.7), G(0.25)]);
    c.fill();
    c.beginPath();
    c.moveTo(150, 1000);
    c.quadraticCurveTo(140, 640, 460, 640);
    c.quadraticCurveTo(850, 650, 860, 1000);
    c.closePath();
    c.fillStyle = lin(c, 200, 640, 700, 1010, [G(0.3), G(0.02)]);
    c.fill();
    c.lineCap = 'round';
    c.strokeStyle = G(0.05);
    c.lineWidth = 62;
    c.beginPath();
    c.moveTo(820, 965);
    c.quadraticCurveTo(640, 1030, 500, 975);
    c.stroke();
    c.strokeStyle = G(0.6);
    c.lineWidth = 6;
    c.beginPath();
    c.moveTo(800, 938);
    c.quadraticCurveTo(640, 1000, 510, 945);
    c.stroke();
    poly(
      c,
      [
        [170, 660],
        [180, 470],
        [300, 575],
      ],
      G(0.03),
    );
    poly(
      c,
      [
        [370, 570],
        [480, 470],
        [490, 660],
      ],
      G(0.03),
    );
    oval(c, 330, 700, 178, 152, 0, lin(c, 0, 550, 0, 850, [G(0.24), G(0.02)]));
    c.strokeStyle = G(1);
    c.lineWidth = 9;
    [
      [262, 700],
      [398, 700],
    ].forEach(([x, y]) => {
      c.beginPath();
      c.arc(x, y - 14, 30, 0.35, 2.8);
      c.stroke();
    });
    poly(
      c,
      [
        [314, 752],
        [346, 752],
        [330, 772],
      ],
      G(1),
    );
    c.lineWidth = 4;
    [
      [-1, 0],
      [1, 0],
    ].forEach(([s]) => {
      for (let k = -1; k < 2; k++) {
        c.beginPath();
        c.moveTo(330 + s * 60, 770 + k * 12);
        c.lineTo(330 + s * 230, 760 + k * 40);
        c.stroke();
      }
    });
    c.strokeStyle = G(0.05);
    c.lineWidth = 10;
    [
      [620, 520, 34],
      [700, 420, 46],
      [800, 300, 60],
    ].forEach(([x, y, s]) => {
      c.beginPath();
      c.moveTo(x, y);
      c.lineTo(x + s, y);
      c.lineTo(x, y + s);
      c.lineTo(x + s, y + s);
      c.stroke();
    });
  },
};
/* night: sodium light on wet streets */
const N0 = '#0a0d1c',
  AM = '255,176,74';
const glow = (c, x, y, r, a, col) => {
  c.globalCompositeOperation = 'lighter';
  c.fillStyle = rad(c, x, y, 0, r, ['rgba(' + (col || AM) + ',' + a + ')', 'rgba(' + (col || AM) + ',' + a * 0.25 + ')', 'rgba(' + (col || AM) + ',0)']);
  c.fillRect(x - r, y - r, r * 2, r * 2);
  c.globalCompositeOperation = 'source-over';
};
const night = {
  lamp(c, s) {
    const r = rng(s);
    c.fillStyle = lin(c, 0, 0, 0, GH, ['#0b1230', '#151a35', '#3a2a35']);
    c.fillRect(0, 0, GW, GH);
    for (let i = 0; i < 9; i++) {
      const w = 90 + r() * 130,
        h = 260 + r() * 420,
        x = i * 120 - 40;
      c.fillStyle = i % 2 ? '#0a0e20' : '#0d1228';
      c.fillRect(x, 1010 - h, w, h);
      for (let k = 0; k < 7; k++)
        if (r() > 0.55) {
          c.fillStyle = r() > 0.5 ? '#e79a3e' : '#5d5a56';
          c.fillRect(x + 14 + r() * (w - 40), 1010 - h + 20 + r() * (h - 60), 15, 22);
        }
    }
    c.fillStyle = lin(c, 0, 1000, 0, GH, ['#1a1722', '#090a12']);
    c.fillRect(0, 1000, GW, 414);
    const X = 330 + r() * 340;
    c.globalCompositeOperation = 'lighter';
    c.beginPath();
    c.moveTo(X + 60, 372);
    c.lineTo(X - 230, 1090);
    c.lineTo(X + 390, 1090);
    c.closePath();
    c.fillStyle = lin(c, 0, 370, 0, 1100, ['rgba(' + AM + ',.55)', 'rgba(' + AM + ',.05)']);
    c.fill();
    c.globalCompositeOperation = 'source-over';
    c.save();
    c.translate(X + 80, 1090);
    c.scale(1, 0.22);
    glow(c, 0, 0, 420, 0.85);
    c.restore();
    glow(c, X + 60, 372, 300, 0.95);
    for (let k = 0; k < 26; k++) {
      c.fillStyle = 'rgba(' + AM + ',' + (0.28 - k * 0.009) + ')';
      const w = 120 - k * 2 + r() * 60;
      c.fillRect(X + 70 - w / 2 + r() * 30, 1130 + k * 11, w, 4);
    }
    c.strokeStyle = '#05060c';
    c.lineWidth = 15;
    c.beginPath();
    c.moveTo(X - 40, 1100);
    c.lineTo(X - 40, 400);
    c.quadraticCurveTo(X - 40, 340, X + 40, 345);
    c.stroke();
    poly(
      c,
      [
        [X + 14, 330],
        [X + 112, 344],
        [X + 100, 372],
        [X + 20, 366],
      ],
      '#05060c',
    );
    oval(c, X + 62, 372, 40, 9, 0.1, '#fff1cf');
    c.lineWidth = 3;
    for (let k = 0; k < 4; k++) {
      c.beginPath();
      c.moveTo(0, 180 + k * 44);
      c.quadraticCurveTo(500, 300 + k * 50, 1000, 130 + k * 40);
      c.stroke();
    }
  },
  windows(c, s) {
    const r = rng(s);
    c.fillStyle = '#0c1126';
    c.fillRect(0, 0, GW, GH);
    c.fillStyle = lin(c, 0, 0, GW, 0, ['#171c36', '#0d1124']);
    c.fillRect(70, 90, 860, GH);
    for (let y = 0; y < 8; y++)
      for (let x = 0; x < 5; x++) {
        const X = 110 + x * 162,
          Y = 140 + y * 164,
          on = r(),
          w = 122,
          h = 108;
        c.fillStyle = '#070a17';
        c.fillRect(X - 8, Y - 8, w + 16, h + 16);
        if (on > 0.62) {
          const col = on > 0.9 ? ['#ffd48a', '#e98f35'] : ['#f2b35c', '#a3581f'];
          c.fillStyle = lin(c, X, Y, X, Y + h, col);
          c.fillRect(X, Y, w, h);
          if (r() > 0.45) {
            c.fillStyle = 'rgba(60,24,10,.75)';
            const cx = X + 20 + r() * 80;
            c.beginPath();
            c.arc(cx, Y + 56, 14, 0, 7);
            c.fill();
            c.beginPath();
            c.roundRect(cx - 25, Y + 70, 50, 40, 14);
            c.fill();
          }
          if (r() > 0.4) {
            c.fillStyle = 'rgba(120,52,20,.5)';
            c.fillRect(X, Y, 26 + r() * 30, h);
          }
          glow(c, X + w / 2, Y + h / 2, 170, 0.16);
        } else {
          c.fillStyle = on > 0.3 ? '#141a33' : '#1b2444';
          c.fillRect(X, Y, w, h);
        }
        c.fillStyle = '#070a17';
        c.fillRect(X + w / 2 - 3, Y, 6, h);
        c.fillStyle = '#20284a';
        c.fillRect(X - 12, Y + h + 8, w + 24, 9);
      }
  },
  road(c, s) {
    const r = rng(s);
    c.fillStyle = lin(c, 0, 0, 0, GH, ['#0a0f26', '#241d33', '#0b0a12']);
    c.fillRect(0, 0, GW, GH);
    poly(
      c,
      [
        [430, 640],
        [570, 640],
        [1300, GH],
        [-300, GH],
      ],
      '#14121c',
    );
    poly(
      c,
      [
        [492, 660],
        [508, 660],
        [560, GH],
        [440, GH],
      ],
      'rgba(255,190,100,.16)',
    );
    for (let i = 0; i < 46; i++) {
      const d = Math.pow(r(), 1.7),
        side = r() > 0.5 ? 1 : -1,
        x = 500 + side * (50 + d * 520) + (r() - 0.5) * 40,
        y = 620 - d * 330 * r() + d * 40,
        R = 7 + d * 58,
        col = ['255,176,74', '255,120,60', '255,214,140', '120,170,255', '255,70,60'][(r() * 5) | 0];
      c.globalCompositeOperation = 'lighter';
      c.fillStyle = 'rgba(' + col + ',' + (0.6 - d * 0.32) + ')';
      c.beginPath();
      c.arc(x, y, R, 0, 7);
      c.fill();
      const g = lin(c, 0, 700, 0, 1350, ['rgba(' + col + ',.22)', 'rgba(' + col + ',0)']);
      c.fillStyle = g;
      c.fillRect(x - R * 0.5, 700, R, 650 * d + 60);
      c.globalCompositeOperation = 'source-over';
    }
    [
      [455, 700],
      [545, 700],
    ].forEach(([x, y]) => {
      glow(c, x, y, 130, 0.9, '255,230,180');
      disc(c, x, y, 13, '#fff6df');
    });
  },
  moon(c, s) {
    const r = rng(s);
    c.fillStyle = lin(c, 0, 0, 0, GH, ['#0b1433', '#26345f', '#6a5668']);
    c.fillRect(0, 0, GW, GH);
    for (let i = 0; i < 70; i++) disc(c, r() * GW, r() * 800, 1 + r() * 1.8, 'rgba(255,240,220,.7)');
    glow(c, 640, 400, 420, 0.5, '255,226,170');
    disc(c, 640, 400, 122, '#ffe9bd');
    oval(c, 610, 370, 26, 20, 0, 'rgba(210,170,110,.4)');
    oval(c, 680, 430, 36, 26, 0.4, 'rgba(210,170,110,.35)');
    c.fillStyle = '#080a14';
    c.beginPath();
    c.moveTo(0, GH);
    let x = 0;
    while (x < GW) {
      const w = 90 + r() * 140,
        y = 980 + r() * 170;
      c.lineTo(x, y);
      c.lineTo(x + w, y);
      x += w;
    }
    c.lineTo(GW, GH);
    c.fill();
    c.fillRect(170, 800, 150, 120);
    oval(c, 245, 800, 75, 16, 0, '#080a14');
    c.fillRect(185, 910, 12, 160);
    c.fillRect(292, 910, 12, 160);
    c.strokeStyle = '#080a14';
    c.lineWidth = 7;
    c.beginPath();
    c.moveTo(780, 1100);
    c.lineTo(780, 760);
    c.moveTo(720, 790);
    c.lineTo(840, 790);
    c.moveTo(735, 830);
    c.lineTo(825, 830);
    c.moveTo(750, 870);
    c.lineTo(810, 870);
    c.stroke();
    c.lineWidth = 4;
    for (let k = 0; k < 5; k++) {
      c.beginPath();
      c.moveTo(0, 620 + k * 30);
      c.quadraticCurveTo(520, 800 + k * 26, 1000, 560 + k * 44);
      c.stroke();
    }
    [
      [0.18, 9],
      [0.23, 9],
      [0.4, 9],
    ].forEach(([u]) => {
      const X = u * 1000,
        Y = (1 - u) * (1 - u) * 620 + 2 * u * (1 - u) * 800 + u * u * 560;
      oval(c, X, Y - 13, 20, 12, -0.3, '#080a14');
    });
  },
  shutter(c, s) {
    const r = rng(s);
    c.fillStyle = '#0a0d1a';
    c.fillRect(0, 0, GW, GH);
    for (let y = 330; y < 1130; y += 26) {
      const k = 1 - (y - 330) / 900;
      c.fillStyle = lin(c, 0, y, 0, y + 26, [
        'rgb(' + [90 * k + 20, 150 * k + 20, 160 * k + 26].map(Math.round) + ')',
        'rgb(' + [36 * k + 8, 70 * k + 10, 84 * k + 14].map(Math.round) + ')',
      ]);
      c.fillRect(120, y, 760, 25);
    }
    c.fillStyle = '#c8452c';
    c.fillRect(90, 150, 820, 150);
    c.fillStyle = 'rgba(0,0,0,.25)';
    c.fillRect(90, 270, 820, 30);
    c.fillStyle = '#ffe7b0';
    for (let i = 0; i < 7; i++) c.fillRect(170 + i * 96, 190, 56, 70);
    glow(c, 500, 320, 560, 0.35, '190,240,255');
    c.fillStyle = '#f1ffff';
    c.fillRect(230, 312, 540, 13);
    c.fillStyle = lin(c, 0, 1130, 0, GH, ['#23303a', '#07090f']);
    c.fillRect(0, 1130, GW, 300);
    c.fillStyle = '#0d1420';
    c.fillRect(640, 1000, 170, 170);
    c.fillRect(655, 960, 140, 50);
    for (let k = 0; k < 20; k++) {
      c.fillStyle = 'rgba(150,210,220,' + (0.2 - k * 0.009) + ')';
      c.fillRect(260 + r() * 80, 1160 + k * 12, 400 + r() * 60, 3);
    }
  },
  lane(c, s) {
    c.fillStyle = '#07080f';
    c.fillRect(0, 0, GW, GH);
    const q = [
      [0, 0, 1000, 1414],
      [180, 250, 820, 1200],
      [300, 420, 700, 1060],
      [370, 520, 630, 975],
    ];
    for (let i = 0; i < 3; i++) {
      const a = q[i],
        b = q[i + 1],
        k = i / 2,
        m = (x, y) => 'rgb(' + [x[0], x[1], x[2]].map((v, j) => Math.round(lerp(v, y[j], k))) + ')';
      poly(
        c,
        [
          [a[0], a[1]],
          [b[0], b[1]],
          [b[0], b[3]],
          [a[0], a[3]],
        ],
        m([16, 18, 34], [120, 70, 40]),
      );
      poly(
        c,
        [
          [a[2], a[1]],
          [b[2], b[1]],
          [b[2], b[3]],
          [a[2], a[3]],
        ],
        m([11, 13, 26], [86, 48, 34]),
      );
      poly(
        c,
        [
          [a[0], a[3]],
          [b[0], b[3]],
          [b[2], b[3]],
          [a[2], a[3]],
        ],
        m([20, 16, 22], [190, 112, 52]),
      );
      poly(
        c,
        [
          [a[0], a[1]],
          [b[0], b[1]],
          [b[2], b[1]],
          [a[2], a[1]],
        ],
        m([8, 10, 24], [20, 22, 44]),
      );
    }
    c.fillStyle = lin(c, 0, 520, 0, 975, ['#ffcf83', '#f08e36']);
    c.fillRect(370, 520, 260, 455);
    glow(c, 500, 760, 620, 0.5);
    c.fillStyle = '#120b10';
    disc(c, 520, 730, 26, '#120b10');
    c.beginPath();
    c.roundRect(488, 756, 64, 120, 24);
    c.fill();
    c.fillRect(494, 860, 20, 116);
    c.fillRect(526, 860, 20, 116);
    poly(
      c,
      [
        [490, 975],
        [552, 975],
        [640, 1300],
        [430, 1300],
      ],
      'rgba(10,6,10,.55)',
    );
    poly(
      c,
      [
        [90, 520],
        [150, 540],
        [150, 800],
        [90, 850],
      ],
      'rgba(255,170,80,.55)',
    );
    poly(
      c,
      [
        [860, 560],
        [800, 575],
        [800, 780],
        [860, 810],
      ],
      'rgba(255,170,80,.22)',
    );
  },
};
/* soft geometry: cut shapes in soft light */
const soft = {
  go(c, k) {
    const pal = [
      ['#f2d6cb', '#d9694f', '#234a63', '#f0b64e'],
      ['#cfe0e6', '#2b6d86', '#ee8f6d', '#f5ead8'],
      ['#efc75e', '#e8603c', '#2f3f6b', '#f8efdc'],
      ['#e5dcec', '#7b5ea7', '#ef8a73', '#2f3c62'],
      ['#f6e9dd', '#ea7f5b', '#7fb0a8', '#29465b'],
      ['#b9d3c6', '#1f5e59', '#f1a24a', '#f7eee2'],
      ['#f3c4c0', '#b83b4b', '#f4e3cf', '#34507a'],
      ['#dfe5ea', '#3d5a80', '#ee6c4d', '#f3c969'],
    ][k];
    c.fillStyle = lin(c, 0, 0, GW, GH, [pal[0], pal[0]]);
    c.fillRect(0, 0, GW, GH);
    const L = c.createLinearGradient(0, 0, GW, GH);
    L.addColorStop(0, 'rgba(255,255,255,.4)');
    L.addColorStop(1, 'rgba(0,0,0,.14)');
    c.fillStyle = L;
    c.fillRect(0, 0, GW, GH);
    const sh = (b, x, y, a) => {
        c.shadowColor = 'rgba(30,20,40,' + (a || 0.34) + ')';
        c.shadowBlur = b;
        c.shadowOffsetX = x;
        c.shadowOffsetY = y;
      },
      no = () => {
        c.shadowColor = 'transparent';
      };
    const lit = (col, x0, y0, x1, y1) => {
      const g = c.createLinearGradient(x0, y0, x1, y1),
        n = parseInt(col.slice(1), 16),
        m = (f) => 'rgb(' + [n >> 16, (n >> 8) & 255, n & 255].map((v) => Math.round(clamp(f > 0 ? v + (255 - v) * f : v * (1 + f), 0, 255))) + ')';
      g.addColorStop(0, m(0.2));
      g.addColorStop(0.5, m(0));
      g.addColorStop(1, m(-0.24));
      return g;
    };
    const ball = (x, y, r, col) => {
      sh(70, 40, 60, 0.4);
      disc(c, x, y, r, col);
      no();
      const n = parseInt(col.slice(1), 16),
        m = (f) => 'rgb(' + [n >> 16, (n >> 8) & 255, n & 255].map((v) => Math.round(f > 0 ? v + (255 - v) * f : v * (1 + f))) + ')',
        g = c.createRadialGradient(x - r * 0.36, y - r * 0.4, r * 0.05, x, y, r);
      g.addColorStop(0, m(0.5));
      g.addColorStop(0.45, m(0.05));
      g.addColorStop(1, m(-0.38));
      disc(c, x, y, r, g);
    };
    if (k === 0) {
      [420, 320, 220, 120].forEach((r, i) => {
        sh(50, 18, 26);
        c.beginPath();
        c.moveTo(500 - r, 1180);
        c.lineTo(500 - r, 640);
        c.arc(500, 640, r, Math.PI, 0);
        c.lineTo(500 + r, 1180);
        c.closePath();
        c.fillStyle = lit(pal[[1, 3, 2, 0][i]], 500 - r, 300, 500 + r, 1180);
        c.fill();
      });
      no();
      ball(690, 1090, 96, pal[3]);
    }
    if (k === 1) {
      for (let i = 0; i < 6; i++) {
        sh(40, -8, -14, 0.22);
        c.fillStyle = lit(pal[i % 2 ? 1 : 3], 0, 500 + i * 150, 1000, 700 + i * 150);
        c.fillRect(i * 118, 620 + i * 134, 1000, 900);
      }
      no();
      ball(250, 505, 120, pal[2]);
      ball(720, 1000 - 0, 0.1, pal[2]);
    }
    if (k === 2) {
      [
        [380, 520, 300, 1],
        [640, 700, 260, 3],
        [420, 940, 240, 2],
      ].forEach(([x, y, r, i]) => {
        sh(60, 22, 34);
        disc(c, x, y, r, lit(pal[i], x - r, y - r, x + r, y + r));
      });
      no();
    }
    if (k === 3) {
      for (let i = 0; i < 9; i++) {
        sh(46, 0, -16, 0.26);
        c.beginPath();
        c.moveTo(-20, GH);
        for (let x = -20; x <= 1020; x += 20) c.lineTo(x, 220 + i * 134 + Math.sin(x / 190 + i * 0.75) * 88);
        c.lineTo(1020, GH);
        c.closePath();
        c.fillStyle = lit(pal[[0, 1, 2, 3][i % 4]], 0, 200 + i * 130, 1000, 520 + i * 130);
        c.fill();
      }
      no();
    }
    if (k === 4) {
      const s = 250;
      for (let y = 0; y < 6; y++)
        for (let x = 0; x < 4; x++) {
          const q = (x * 3 + y * 5) % 4,
            X = x * s,
            Y = y * s - 40,
            cx = q % 3 ? X + s : X,
            cy = q > 1 ? Y + s : Y;
          c.save();
          c.beginPath();
          c.rect(X, Y, s, s);
          c.clip();
          c.fillStyle = lit(pal[(x + y) % 2 ? 0 : 2], X, Y, X + s, Y + s);
          c.fillRect(X, Y, s, s);
          sh(34, 8, 12);
          disc(c, cx, cy, s, lit(pal[(x + 2 * y) % 3 ? 1 : 3], X, Y, X + s, Y + s));
          disc(c, cx, cy, s * 0.52, lit(pal[0], X, Y, X + s, Y + s));
          no();
          c.restore();
        }
    }
    if (k === 5) {
      sh(60, 20, 30);
      c.save();
      c.translate(500, 700);
      c.rotate(-0.5);
      c.fillStyle = lit(pal[1], -300, -400, 300, 400);
      c.fillRect(-190, -520, 380, 1040);
      c.rotate(1.05);
      c.fillStyle = lit(pal[3], -300, -400, 300, 400);
      c.fillRect(-130, -470, 260, 940);
      c.restore();
      no();
      ball(500, 700, 170, pal[2]);
    }
    if (k === 6) {
      for (let i = 9; i > 0; i--) {
        sh(30, 8, 14, 0.24);
        disc(c, 500 + i * 9, 700 - i * 22, i * 62, lit(pal[[1, 2, 0, 3][i % 4]], 100, 200, 900, 1200));
      }
      no();
    }
    if (k === 7) {
      sh(60, 24, 34);
      c.beginPath();
      c.moveTo(150, 1000);
      c.arc(500, 1000, 350, Math.PI, 0);
      c.closePath();
      c.fillStyle = lit(pal[2], 150, 650, 850, 1000);
      c.fill();
      no();
      ball(500, 480, 130, pal[3]);
    }
    grain(c, 12, k + 3);
  },
};
/* field notes: cyanotype plants */
const field = {
  go(c, k) {
    const r = rng(k * 77 + 5);
    c.fillStyle = '#e9efee';
    c.fillRect(0, 0, GW, GH);
    c.fillStyle = '#123f78';
    c.fillRect(52, 52, 896, 1310);
    for (let i = 0; i < 260; i++) {
      c.fillStyle = r() > 0.4 ? 'rgba(18,63,120,.55)' : 'rgba(10,36,84,.5)';
      const e = i % 4,
        l = 60 + r() * 190;
      if (e === 0) c.fillRect(60 + r() * 860, 34 + r() * 22, 12 + r() * 20, l);
      else if (e === 1) c.fillRect(60 + r() * 860, 1370 - l + r() * 12, 12 + r() * 20, l);
      else if (e === 2) c.fillRect(34 + r() * 22, 60 + r() * 1270, l, 10 + r() * 14);
      else c.fillRect(966 - l - r() * 22, 60 + r() * 1270, l, 10 + r() * 14);
    }
    c.fillStyle = rad(c, 480, 700, 100, 900, ['rgba(60,130,190,.4)', 'rgba(8,26,70,.5)']);
    c.fillRect(52, 52, 896, 1310);
    const ink = 'rgba(232,243,246,.94)',
      thin = 'rgba(205,228,238,.6)';
    const leaf = (x, y, a, l, w, f) => {
      c.save();
      c.translate(x, y);
      c.rotate(a);
      c.beginPath();
      c.moveTo(0, 0);
      c.quadraticCurveTo(l * 0.4, -w, l, 0);
      c.quadraticCurveTo(l * 0.4, w, 0, 0);
      c.fillStyle = f || ink;
      c.fill();
      c.strokeStyle = 'rgba(40,96,150,.5)';
      c.lineWidth = 2;
      c.beginPath();
      c.moveTo(l * 0.05, 0);
      c.lineTo(l * 0.92, 0);
      c.stroke();
      c.restore();
    };
    const stem = (pts, w) => {
      c.strokeStyle = ink;
      c.lineWidth = w;
      c.lineCap = 'round';
      c.beginPath();
      c.moveTo(pts[0], pts[1]);
      c.quadraticCurveTo(pts[2], pts[3], pts[4], pts[5]);
      c.stroke();
    };
    if (k === 0 || k === 5) {
      const f = k === 5 ? -1 : 1,
        B = (t) => [500 + f * (-90 + 220 * t * t), 1250 - 1080 * t];
      stem([500 - 90 * f, 1250, 500 - 90 * f, 710, 500 + 130 * f, 170], 9);
      for (let i = 2; i < 21; i++) {
        const t = i / 21,
          [x, y] = B(t),
          L = 330 * Math.sin(Math.PI * Math.pow(1 - t, 0.75)) + 24;
        [-1, 1].forEach((s) => {
          const a = -Math.PI / 2 + s * 1.12 + f * 0.25 * t;
          c.save();
          c.translate(x, y);
          c.rotate(a);
          c.strokeStyle = ink;
          c.lineWidth = 3;
          c.beginPath();
          c.moveTo(0, 0);
          c.lineTo(L, 0);
          c.stroke();
          for (let q = 1; q < 11; q++) {
            const u = q / 11;
            [1.05, -1.05].forEach((w) => leaf(L * u, 0, w, 40 * (1 - u * 0.7) * (L / 330 + 0.3), 13, ink));
          }
          c.restore();
        });
      }
    }
    if (k === 1) {
      stem([470, 1270, 560, 760, 480, 230], 10);
      for (let i = 0; i < 11; i++) {
        const t = i / 11,
          x = lerp(lerp(470, 560, t), lerp(560, 480, t), t),
          y = 1180 - 900 * t,
          s = i % 2 ? 1 : -1;
        leaf(x, y, s > 0 ? -0.55 : Math.PI + 0.55, 330 - 170 * t, 74 - 30 * t, i % 3 ? ink : 'rgba(190,220,234,.75)');
      }
      leaf(482, 260, -1.6, 130, 34);
    }
    if (k === 2) {
      [
        [500, 520, 430],
        [270, 720, 250],
        [740, 700, 270],
      ].forEach(([x, y, R], q) => {
        stem([500, 1290, 500 + (x - 500) * 0.3, 980, x, y], 7);
        for (let i = 0; i < 25; i++) {
          const a = -Math.PI * (0.04 + (0.92 * i) / 24),
            rr = R * (0.72 + 0.28 * Math.sin((i / 24) * Math.PI)),
            X = x + Math.cos(a) * rr * 0.8,
            Y = y + Math.sin(a) * rr * 0.72;
          c.strokeStyle = thin;
          c.lineWidth = 3;
          c.beginPath();
          c.moveTo(x, y);
          c.lineTo(X, Y);
          c.stroke();
          for (let m = 0; m < 9; m++) disc(c, X + (r() - 0.5) * 56, Y + (r() - 0.5) * 48, 5 + r() * 7, ink);
        }
      });
    }
    if (k === 3) {
      for (let i = 0; i < 15; i++) {
        const x0 = 330 + r() * 340,
          x1 = 110 + r() * 780,
          y1 = 190 + r() * 420;
        stem([x0, 1290, x0 + (r() - 0.5) * 90, 800, x1, y1], 3 + r() * 4);
        const a = Math.atan2(y1 - 800, x1 - x0);
        for (let q = 0; q < 15; q++) {
          const X = x1 - Math.cos(a) * q * 15,
            Y = y1 - Math.sin(a) * q * 15;
          leaf(X, Y, a + 0.42, 46, 8);
          leaf(X, Y, a - 0.42, 46, 8);
        }
      }
    }
    if (k === 4) {
      stem([500, 1290, 470, 980, 510, 640], 12);
      for (let ring = 0; ring < 3; ring++)
        for (let i = 0; i < 20 - ring * 4; i++) {
          const a = (i / (20 - ring * 4)) * 6.283 + ring * 0.2;
          leaf(510, 520, a, 350 - ring * 95, 40 - ring * 7, ['rgba(180,214,232,.62)', 'rgba(212,232,240,.8)', ink][ring]);
        }
      disc(c, 510, 520, 66, '#1a4f8c');
      for (let i = 0; i < 60; i++) {
        const a = i * 2.4,
          q = Math.sqrt(i) * 8;
        disc(c, 510 + Math.cos(a) * q, 520 + Math.sin(a) * q, 4.4, ink);
      }
      leaf(495, 1060, -0.5, 300, 60);
      leaf(488, 1120, Math.PI + 0.45, 280, 56);
    }
    grain(c, 20, k + 11);
  },
};
const STOCK = { pink: PINK, lemon: LEMON, sky: SKY, tang: TANG, white: WHITE };

export function drawArt(name) {
  const canvas = document.createElement('canvas');
  canvas.width = GW;
  canvas.height = GH;
  const c = canvas.getContext('2d', { willReadFrequently: true });
  const [set, a, b] = name.split('.');
  if (set === 'street') {
    c.fillStyle = '#fff';
    c.fillRect(0, 0, GW, GH);
    if (street[a]) street[a](c);
    halftone(c, STOCK[b] || WHITE, 11);
  } else if (set === 'night') {
    night[a](c, Number(b) || 3);
    grain(c, 26, 5);
  } else if (set === 'soft') soft.go(c, Number(a));
  else if (set === 'field') field.go(c, Number(a));
  c.setTransform(1, 0, 0, 1, 0, 0);
  return canvas;
}
