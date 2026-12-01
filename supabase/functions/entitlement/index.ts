import { realDeps } from '../_shared/deps.ts';
import { handleEntitlement } from './handler.ts';

Deno.serve(async (req) => handleEntitlement(req, await realDeps()));
