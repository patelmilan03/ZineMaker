#!/usr/bin/env bash
# Starts a Google sign-in the way the website does and fails if Google shows an
# error page, e.g. redirect_uri_mismatch because the Google Cloud "Web" client
# lost Supabase's callback address (docs/pro-sign-in.md). Needs no secrets.
set -euo pipefail

SUPABASE_URL=https://aajchmdnyeemjgdmjdjf.supabase.co
CALLBACK="$SUPABASE_URL/auth/v1/callback"
SITE='https%3A%2F%2Fzinemaker-3q0.pages.dev%2F%3Fauth%3Dcallback'

google=$(curl -sS --retry 3 --retry-delay 10 -o /dev/null -w '%{redirect_url}' \
  "$SUPABASE_URL/auth/v1/authorize?provider=google&redirect_to=$SITE")
case "$google" in
  https://accounts.google.com/*) ;;
  *) echo "Supabase did not send the browser to Google. Is the Google provider on?"; exit 1 ;;
esac

page=$(mktemp)
trap 'rm -f "$page"' EXIT
final=$(curl -sS -L --retry 3 --retry-delay 10 -A 'Mozilla/5.0' -o "$page" -w '%{url_effective}' "$google")
if [[ "$final" == */signin/oauth/error* ]]; then
  reason=$(grep -oiE 'Error [0-9]{3}: [a-z_]+' "$page" | head -n 1 || true)
  echo "Google refused the sign-in. ${reason:-No reason found on the page.}"
  echo "Check Authorised redirect URIs on the Google Cloud Web client has: $CALLBACK"
  exit 1
fi
echo "Google accepts the website's sign-in request."
