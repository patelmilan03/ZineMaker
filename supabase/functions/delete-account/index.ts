import { realDeps } from '../_shared/deps.ts';
import { handleDeleteAccount } from './handler.ts';

Deno.serve(async (req) => handleDeleteAccount(req, await realDeps()));
