// Pro templates (M8, docs/pro-accounts-payments.md §7.1): a zine with the
// personal parts removed. Photos are never kept, only each slot's Fill/Fit
// choice; words are kept only with "keep my text".
// The JSON Schema is shared/schema/template.v1.json; the checks it can't
// express live in templateProblems() below. Pure, ported line for line to Dart.

import { BACKGROUND, type BackgroundSettings, type FormatKey, type PaperKey } from './config.ts';
import { cleanTextStyle, type TextStyle } from './richtext.ts';
import { uid, zineBackground, type BackMode, type ModelDeps, type Page, type PageBackground, type TextMode, type Zine, type ZineLayout } from './model.ts';

export const TEMPLATE_KIND = 'zinemaker.template';
export const TEMPLATE_FORMAT_VERSION = 1;
export const TEMPLATE_NAME_MAX = 60;

export interface TemplatePage {
  photo: { mode: 'fill' | 'fit' } | null;
  title: string;
  textMode: TextMode;
  caption: string;
  body: string;
  backMode: BackMode;
  backText: string;
  background: PageBackground;
  textStyle?: TextStyle; // alignment and font always; bold/italic/underline only with keepText
}

export interface Template {
  kind: typeof TEMPLATE_KIND;
  formatVersion: typeof TEMPLATE_FORMAT_VERSION;
  id: string;
  name: string;
  keepText: boolean;
  zine: {
    format: FormatKey;
    pageCount: number;
    paper: PaperKey;
    layout: ZineLayout;
    background: BackgroundSettings;
    pages: TemplatePage[];
  };
}

export interface TemplateOptions {
  keepText?: boolean;
  name?: string;
}

const styleField = (s: TextStyle | undefined): { textStyle?: TextStyle } => (s ? { textStyle: s } : {});

const nowOf = (deps: ModelDeps) => (deps.now ?? Date.now)();

function templateName(zine: Zine, name: string | undefined): string {
  const n = (name ?? zine.name).trim().slice(0, TEMPLATE_NAME_MAX);
  return n || 'My template';
}

export function templateFromZine(zine: Zine, { keepText = false, name }: TemplateOptions = {}, deps: ModelDeps = {}): Template {
  const pages = zine.pages.map(
    (p): TemplatePage => ({
      photo: p.photo ? { mode: p.photo.mode } : null,
      title: keepText ? p.title : '',
      textMode: p.textMode,
      caption: keepText ? p.caption : '',
      body: keepText ? p.body : '',
      backMode: p.backMode,
      backText: keepText ? p.backText : '',
      background: p.background ?? 'inherit',
      ...styleField(cleanTextStyle(keepText ? p.textStyle : { align: p.textStyle?.align, font: p.textStyle?.font })),
    }),
  );
  return {
    kind: TEMPLATE_KIND,
    formatVersion: TEMPLATE_FORMAT_VERSION,
    id: (deps.newId ?? (() => uid('t_')))(),
    name: templateName(zine, name),
    keepText,
    zine: {
      format: zine.format,
      pageCount: zine.pageCount,
      paper: zine.paper,
      layout: zine.layout,
      background: zineBackground(zine),
      pages,
    },
  };
}

/**
 * A new zine from a template (T3: templates apply to new zines only).
 * Photo slots come back empty: the zine model has no place for a Fill/Fit
 * choice without a photo yet.
 */
export function zineFromTemplate(t: Template, deps: ModelDeps = {}): Zine {
  const now = nowOf(deps);
  const pages = t.zine.pages.map(
    (p): Page => ({
      photo: null,
      title: p.title,
      textMode: p.textMode,
      caption: p.caption,
      body: p.body,
      backMode: p.backMode,
      backText: p.backText,
      background: p.background,
      ...styleField(cleanTextStyle(p.textStyle)),
    }),
  );
  const title = pages[0]?.title.trim() ?? '';
  return {
    id: (deps.newId ?? (() => uid('z')))(),
    name: title || 'Untitled zine',
    nameLinked: true,
    format: t.zine.format,
    pageCount: t.zine.pageCount,
    paper: t.zine.paper,
    layout: t.zine.layout,
    background: { ...BACKGROUND.defaults, ...t.zine.background },
    pages,
    createdAt: now,
    updatedAt: now,
  };
}

/**
 * Checks JSON Schema can't express, for a value that already passed the
 * schema. Empty when the template is fine.
 */
export function templateProblems(t: Template): string[] {
  const problems: string[] = [];
  if (t.zine.pages.length !== t.zine.pageCount) {
    problems.push(`zine.pages has ${t.zine.pages.length} pages, pageCount is ${t.zine.pageCount}`);
  }
  if (!t.keepText) {
    t.zine.pages.forEach((p, i) => {
      for (const k of ['title', 'caption', 'body', 'backText'] as const) {
        if (p[k] !== '') problems.push(`zine.pages[${i}].${k} must be empty when keepText is false`);
      }
      if (p.textStyle?.marks) problems.push(`zine.pages[${i}].textStyle.marks must be missing when keepText is false`);
    });
  }
  return problems;
}
