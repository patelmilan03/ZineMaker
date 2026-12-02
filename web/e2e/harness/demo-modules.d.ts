/* eslint-disable @typescript-eslint/no-explicit-any */
// The frozen demo is untyped JavaScript.
export const storage: { putImage(rec: unknown): Promise<void> };
export const images: { imageInfo(id: string): Promise<{ w: number; h: number } | null> };
export const pdf: { buildPdf(zine: unknown, opts: { test?: boolean }): Promise<{ blob: Blob }> };
export const config: { TYPE: { full: Record<string, number> } };
