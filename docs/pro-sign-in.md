# Pro sign-in (issue #47)

Google, on Supabase; the email code is built but switched off. Design: `pro-accounts-payments.md` §5. No payments yet.

## How it behaves

- Free users never sign in; Supabase is not contacted until someone does.
- Email is off (Milan, 2026-12-03) until there is a domain: `EMAIL_SIGN_IN` in `web/src/core/config.ts` and `emailSignInEnabled` in `app/lib/domain/core/config.dart`.
- Entry points: the "Sign in to your Pro account" row in the menu, and on Android an account button on the home screen with a green dot while signed in.
- Pro = a friend-key pass for this device **or** an account pass (`a1` key, renewed daily, trusted offline for 14 days).
- Signing in links this device's friend key to the account (at most 2 accounts per key).
- Sign out keeps zines and friend-key Pro. The account sheet can delete the account.
- Android: Google account picker; session in Keystore-backed storage. Web: Google redirect.

## Code

| | Web | Android |
|---|---|---|
| Logic | `web/src/app/account.ts` | `app/lib/data/services/account_service.dart` |
| Supabase | `web/src/app/supabase.ts` | `app/lib/platform/auth/supabase_gateway.dart` |
| Screens | `web/src/ui/account.ts` | `app/lib/ui/account/widgets/account_sheets.dart` |

## Turning email sign-in on (issue #99)

The code and the email body (`supabase/templates/email-code.html`) are ready. Owner steps:

1. Buy a domain (any registrar).
2. Create a Resend account, add the domain, and copy the DNS records Resend shows into the registrar. Wait for "Verified".
3. In Resend, create an API key with sending access. Do not paste it into chat or commit it.
4. Supabase → Authentication → Emails → SMTP Settings: host `smtp.resend.com`, port `465`, username `resend`, password = the API key, sender `signin@<domain>`, name `ZineMaker`.
5. Supabase → Authentication → Emails → Templates: paste `supabase/templates/email-code.html` into **Confirm signup** and **Magic Link**, subject `Your ZineMaker code`.

Then in code: set `EMAIL_SIGN_IN` and `emailSignInEnabled` to `true`, update the sign-in wording in `web/public/privacy.html`, and release a new APK.

## Dashboard settings it depends on

- Before turning email on, set up custom SMTP (Resend plus a verified domain). Supabase won't let the templates be edited without it.
- Then, Authentication → Emails → Templates: both **Confirm signup** and **Magic Link** must show `{{ .Token }}` (the code).
- Google Cloud **Web** client, Authorised redirect URIs: `https://aajchmdnyeemjgdmjdjf.supabase.co/auth/v1/callback` (without it the website shows `redirect_uri_mismatch`).
- Google Cloud **Android** clients: package `dev.milanpatel.zinemaker`, one client per signing key (debug, release, later Play), since each holds one SHA-1. An unregistered key makes the account picker close with no account.
- Edge Function secrets: `PASS_KID=a1`, `PASS_SIGNING_KEY`, `FRIEND_PASS_KEYS`.
