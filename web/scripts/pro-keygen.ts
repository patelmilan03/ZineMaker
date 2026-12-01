// One-off: make the Pro pass signing keypair.
//   node scripts/pro-keygen.ts <key id, e.g. k1>
// Prints the public key line for src/core/config.ts and (to stdout only) the
// private key to store with `wrangler pages secret put PRO_SIGNING_KEY`.
import { base64UrlEncode } from '../src/core/pro.ts';

const kid = process.argv[2];
if (!kid) {
  console.error('usage: node scripts/pro-keygen.ts <key id, e.g. k1>');
  process.exit(1);
}
const kp = (await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify'])) as CryptoKeyPair;
const pub = base64UrlEncode(new Uint8Array(await crypto.subtle.exportKey('raw', kp.publicKey)));
const priv = base64UrlEncode(new Uint8Array(await crypto.subtle.exportKey('pkcs8', kp.privateKey)));
console.log(`Public (put in web/src/core/config.ts PRO_PASS_KEYS, and in app/lib/domain/core/config.dart):\n  ${kid}: '${pub}'\n`);
console.log(`PRO_KID = ${kid}`);
console.log(`PRO_SIGNING_KEY (SECRET, never commit, never paste in chat):\n${priv}`);
