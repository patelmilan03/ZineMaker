// Where original photos and their previews live (D14b). M3 uses the
// in-memory store; IndexedDB arrives with the web app in M5 (D5-T1).

export interface ImageRecord {
  id: string;
  zineId: string;
  blob: Blob; // original file, untouched
  preview: Blob; // 1600 px JPEG for editing
  w: number; // original size
  h: number;
  pw: number; // preview size
  ph: number;
  createdAt: number;
}

export interface ImageStore {
  getImage(id: string): Promise<ImageRecord | null>;
  putImage(rec: ImageRecord): Promise<void>;
  deleteImage(id: string): Promise<void>;
}

export class MemoryImageStore implements ImageStore {
  private readonly images = new Map<string, ImageRecord>();

  async getImage(id: string): Promise<ImageRecord | null> {
    return this.images.get(id) ?? null;
  }

  async putImage(rec: ImageRecord): Promise<void> {
    this.images.set(rec.id, rec);
  }

  async deleteImage(id: string): Promise<void> {
    this.images.delete(id);
  }
}
