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
  /** The mat: its colour by day and by night, and its print as "r,g,b". */
  mat: { day: string; night: string; ink: string };
  night: boolean;
  caps: HTMLElement;
  end: HTMLElement;
  wake: () => void;
  pause: () => Promise<void>;
  onReady: () => void;
  onFail: (error: unknown) => void;
}

/** Length of the story, in beats. */
export const BEATS: number;

export class Desk {
  constructor(box: HTMLElement, options: DeskOptions);
  ready: boolean;
  /** Draws the scene at a beat. Returns true while it wants another frame. */
  frame(dt: number, beat: number, still: boolean, now: number): boolean;
  night(on: boolean): void;
  kill(): void;
}
