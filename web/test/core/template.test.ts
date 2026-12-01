// Templates (M8): core round trip + the shared valid/invalid documents.
import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { FIXTURES_DIR } from '../../fixtures/files.ts';
import * as M from '../../src/core/model.ts';
import * as TP from '../../src/core/template.ts';
import { validateTemplate } from '../../src/template/validate.ts';

const deps = { now: () => 1000, newId: () => 't_abc123' };
const docs = (kind: 'valid' | 'invalid') => {
  const dir = path.join(FIXTURES_DIR, 'templates', kind);
  return fs.readdirSync(dir).map((f) => [f, JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8'))] as const);
};

describe('templateFromZine / zineFromTemplate', () => {
  const z = M.createZine({ format: 'booklet', pageCount: 8, paper: 'a4', name: 'Trip', background: 'squares' });
  z.pages[1]!.photo = { ...M.newPhoto('img-secret'), mode: 'fit' };
  z.pages[2]!.caption = 'private words';
  z.pages[3]!.background = 'dots';

  it('drops photos and, by default, words; keeps the look', () => {
    const t = TP.templateFromZine(z, {}, deps);
    expect(JSON.stringify(t)).not.toContain('img-secret');
    expect(JSON.stringify(t)).not.toContain('private words');
    expect(t.zine.pages[1]!.photo).toEqual({ mode: 'fit' });
    expect(t.zine.pages[3]!.background).toBe('dots');
    expect(t.zine.background.pattern).toBe('squares');
    expect(validateTemplate(t).ok).toBe(true);
  });

  it('keeps words with keepText and names the new zine from the cover', () => {
    const t = TP.templateFromZine(z, { keepText: true }, deps);
    expect(t.zine.pages[2]!.caption).toBe('private words');
    const n = TP.zineFromTemplate(t, { now: () => 5, newId: () => 'znew' });
    expect([n.id, n.name, n.createdAt, n.pages[2]!.caption, n.pages[1]!.photo]).toEqual(['znew', 'Trip', 5, 'private words', null]);
  });

  it('a template of a template-made zine is the same template', () => {
    const t = TP.templateFromZine(z, {}, deps);
    const again = TP.templateFromZine(TP.zineFromTemplate(t), { name: t.name }, deps);
    // Photo slots come back empty, so only their Fill/Fit choice differs.
    expect({ ...again, zine: { ...again.zine, pages: again.zine.pages.map((p) => ({ ...p, photo: null })) } }).toEqual({
      ...t,
      zine: { ...t.zine, pages: t.zine.pages.map((p) => ({ ...p, photo: null })) },
    });
  });
});

describe('shared template documents', () => {
  it.each(docs('valid'))('accepts valid/%s', (_, doc) => {
    expect(validateTemplate(doc)).toMatchObject({ ok: true });
  });
  it.each(docs('invalid'))('rejects invalid/%s', (_, doc) => {
    expect(validateTemplate(doc).ok).toBe(false);
  });
});
