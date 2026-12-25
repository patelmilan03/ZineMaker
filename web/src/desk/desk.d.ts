import type { Zine } from '../core/model.ts';

/** How the scene gets its printed paper. Pages are counted from 0. */
export interface DeskArt {
  version: number;
  drawPage(ctx: CanvasRenderingContext2D, zine: Zine, index: number, x: number, y: number, w: number, h: number): void;
  drawSide(ctx: CanvasRenderingContext2D, zine: Zine, side: unknown, w: number, h: number): void;
  sides(zine: Zine): unknown[];
  samples(): Zine[];
  ready(zine: Pick<Zine, 'pages'>): Promise<void>;
  generate(name: string): HTMLCanvasElement;
}

export interface DeskOptions {
  A: DeskArt;
  zine: Zine;
  /** The mat's flat colour by day and by night for the fade at the end, its printed colour (the green when left out) and its lines as "r,g,b". */
  mat: { day: string; night: string; fill?: string; ink?: string };
  /** The visitor's zines, newest first. Up to four lie on the desk at the end, topped up with samples to three. */
  mine: Zine[];
  /** One of those covers was clicked. */
  open: (id: string) => void;
  night: boolean;
  caps: HTMLElement;
  end: HTMLElement;
  wake: () => void;
  pause: () => Promise<void>;
  onReady: () => void;
  onFail: (error: unknown) => void;
}

export class Desk {
  constructor(box: HTMLElement, options: DeskOptions);
  ready: boolean;
  /** False until show(), and while the opening pictures are back. */
  shown: boolean;
  /** The camera's beat and its lean towards the pointer. */
  p: number | null;
  mx: number;
  my: number;
  /** When it last drew. */
  last?: number;
  /** Takes over from the opening pictures at the same view. */
  show(beat: number, view: { mx: number; my: number; tx: number; ty: number }): void;
  /** Draws the scene at a beat. Returns true while it wants another frame. */
  frame(dt: number, beat: number, still: boolean, now: number): boolean;
  night(on: boolean): void;
  kill(): void;
}
