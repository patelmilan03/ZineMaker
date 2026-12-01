// Validates a template against shared/schema/template.v1.json (ajv) plus the
// extra checks in core/template.ts. Kept out of src/core so the core stays
// dependency-free and ports to Dart; Dart has a hand-written twin tested
// against the same shared/fixtures/templates files.
import { Ajv } from 'ajv';
import schema from '../../../shared/schema/template.v1.json' with { type: 'json' };
import { templateProblems, type Template } from '../core/template.ts';

const ajv = new Ajv({ allErrors: true, strict: true, strictTypes: false });
const check = ajv.compile<Template>(schema);

export type TemplateCheck = { ok: true; template: Template } | { ok: false; errors: string[] };

export function validateTemplate(value: unknown): TemplateCheck {
  if (!check(value)) {
    return { ok: false, errors: (check.errors ?? []).map((e) => `${e.instancePath || '/'} ${e.message ?? 'is invalid'}`) };
  }
  const problems = templateProblems(value);
  return problems.length ? { ok: false, errors: problems } : { ok: true, template: value };
}
