# Friend Pro keys: setup and handing out keys

2026-11-30 · decision D18. Everything below runs on Milan's PC with his Cloudflare account. Nothing here is set up yet.

## How it works

1. Milan makes keys with a script. Each looks like `ZM-7HNP-DFZN-ZEWE-5AGS` and unlocks Pro on **2 devices** (phone + browser, or two phones).
2. A friend opens **Menu → Enter a Pro key** (or **I have a Pro key** on the Pro sheet), on the website or in the Android app.
3. The app sends the key and a random id for that device to `https://zinemaker-3q0.pages.dev/api/v1/redeem`. That's a Cloudflare Pages Function in `web/functions/`, deployed with the website.
4. The function looks the key up in a D1 database, takes one of its 2 seats for this device, and returns a **Pro pass**: a small token signed with Milan's Ed25519 private key.
5. The app checks the signature with the public key built into it, stores the pass, and unlocks Pro. From then on no network is needed.

What's stored where:

| Where | What |
|---|---|
| D1 `keys` | SHA-256 hash of each key (never the key itself), a public key id, a label, seats (2), revoked date |
| D1 `redemptions` | Which device ids used which key |
| D1 `attempts` | Hourly attempt counters per caller (hashed IP), for rate limiting: 10 tries per hour |
| Cloudflare secret | The private signing key |
| The apps | The public key (`PRO_PASS_KEYS` in `web/src/core/config.ts`, `proPassKeys` in `app/lib/domain/core/config.dart`) |
| Your PC only | The list of keys (`keys.txt`) |

Limits to know:
- The same device can redeem its key again (after a reinstall it gets a new device id, so that uses the second seat).
- Revoking a key stops new redemptions. Devices that already have a pass keep Pro (passes don't expire yet).
- Clearing the browser's site data or reinstalling the app removes the pass and the device id.
- Every pass carries the key's public id, so when accounts arrive (M8) a friend can claim their key-Pro onto their account.

## One-time setup (about 10 minutes)

Run these in `web/` in a terminal.

1. **Sign in to Cloudflare from the terminal**
   `npx wrangler login`
2. **Create the database**
   `npx wrangler d1 create zinemaker-keys`
   It prints a `database_id`. Paste it into `web/wrangler.toml` in place of the `00000000-…` placeholder. (The id is not a secret.)
3. **Create the tables**
   `npx wrangler d1 migrations apply zinemaker-keys --remote`
4. **Make the signing key**
   `node scripts/pro-keygen.ts k1`
   It prints two things:
   - a **public** line like `k1: 'XjR-…'`. Put it in `PRO_PASS_KEYS` in `web/src/core/config.ts` and in `proPassKeys` in `app/lib/domain/core/config.dart` (Dart: `'k1': 'XjR-…'`).
   - a **private** key. This is the only secret. Store it in Cloudflare and nowhere else:
     `npx wrangler pages secret put PRO_SIGNING_KEY --project-name zinemaker`
     and paste it when asked. Also keep a copy in your password manager. Never commit it or paste it into a chat.
5. **Ship it**: commit the `database_id` and the two public-key lines, push to `main`. Cloudflare Pages builds the site and the function. A new APK is needed for the Android app to know the public key.
6. **Check it**:
   `curl -X POST https://zinemaker-3q0.pages.dev/api/v1/redeem -H "content-type: application/json" -d "{\"key\":\"ZM-AAAA-AAAA-AAAA-AAAA\",\"deviceId\":\"d_00000000-0000-0000-0000-000000000000\"}"`
   should answer `{"error":"invalid-key"}`. An answer of `{"error":"server"}` means a step above is missing.

If the Pages project isn't called `zinemaker` in the dashboard, use its real name in `--project-name` and in `name` in `wrangler.toml`.

## Making and handing out friend keys

Run these in PowerShell from the repo's `web` folder (`cd "C:\Milan\Code\solo projects\ZineMaker\web"`). Sign in to Cloudflare once first: `npx wrangler login`.

1. **Make the keys.** For 3 keys labelled for Asha:
   `node scripts/make-keys.ts 3 "Asha" > keys-asha.txt`
   This writes the keys to `keys-asha.txt` and prints a line like `Wrote keys-1796077209.sql`. Up to 200 keys per run; the label is only for you.
2. **Upload them** (only their hashes go to Cloudflare), using the .sql name it printed:
   `npx wrangler d1 execute zinemaker-keys --remote --file keys-1796077209.sql`
   Until this runs, the keys don't work.
3. **Keep `keys-asha.txt`** somewhere safe (password manager or a private note). It's the only copy of the keys; Cloudflare can't show them again. You can delete the `.sql` file. Both are gitignored.
4. **Send each friend one key**, e.g.: "Here's a ZineMaker Pro key: ZM-7HNP-DFZN-ZEWE-5AGS. On https://zinemaker-3q0.pages.dev or in the Android app, open Menu → Enter a Pro key. It works on 2 of your devices."
5. **Check it** (optional): "Looking things up" below shows how many devices each key is on.

Each line in the keys file looks like `ZM-7HNP-DFZN-ZEWE-5AGS  # Asha 1  (id 1b5831eb97)`. The id is what you use to revoke a key; it's safe to share, the key is not.

## Looking things up

- Which keys have been used, and on how many devices:
  `npx wrangler d1 execute zinemaker-keys --remote --command "SELECT k.key_id, k.label, COUNT(r.device_id) AS devices FROM keys k LEFT JOIN redemptions r ON r.key_hash = k.key_hash GROUP BY k.key_hash"`
- Revoke a key by its id (shown next to each key in `keys.txt`):
  `npx wrangler d1 execute zinemaker-keys --remote --command "UPDATE keys SET revoked_at = unixepoch() WHERE key_id = '1b5831eb97'"`
- Give a key a third seat:
  `... --command "UPDATE keys SET max_devices = 3 WHERE key_id = '…'"`

## Rotating the signing key

Only if the private key leaks. Make `k2` with the keygen script, add its public line next to `k1` in both apps, ship both apps, then set `PRO_KID = "k2"` in `wrangler.toml` and put the new private key in `PRO_SIGNING_KEY`. Remove `k1` from the apps to cancel every pass it signed (friends then redeem their keys again).

## Trying it locally

```
cd web
npx wrangler d1 migrations apply zinemaker-keys --local
node scripts/pro-keygen.ts k1          # put the private key in web/.dev.vars as PRO_SIGNING_KEY=...
node scripts/make-keys.ts 2 test       # then: npx wrangler d1 execute zinemaker-keys --local --file keys-<n>.sql
npm run build && npx wrangler pages dev dist
```
Put the public key in `config.ts` for the local build only.
