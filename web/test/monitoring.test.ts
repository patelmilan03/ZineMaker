import { describe, expect, it } from 'vitest';
import type { ErrorEvent } from '@sentry/browser';
import { scrubEvent } from '../src/core/monitoring.ts';

describe('scrubEvent', () => {
  it('removes identity, request data, breadcrumbs and image data', () => {
    const event = {
      type: undefined,
      user: { id: 'u1', email: 'a@example.test', ip_address: '1.2.3.4' },
      request: { url: 'https://x.test/', cookies: { a: 'b' }, headers: { h: 'v' }, data: 'secret', query_string: 'q=1' },
      breadcrumbs: [{ message: 'typed my diary' }],
      message: 'bad image data:image/png;base64,AAAAAAAAAAAAAAAAAAAAAAAAAAAA end',
      exception: { values: [{ type: 'Error', value: 'oops data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD end' }] },
    } as ErrorEvent;
    const out = scrubEvent(event);
    expect(out.user).toBeUndefined();
    expect(out.request?.cookies).toBeUndefined();
    expect(out.request?.headers).toBeUndefined();
    expect(out.request?.data).toBeUndefined();
    expect(out.request?.query_string).toBeUndefined();
    expect(out.breadcrumbs).toBeUndefined();
    expect(out.message).toBe('bad image [image data removed] end');
    expect(out.exception?.values?.[0]?.value).toBe('oops [image data removed] end');
  });
});
