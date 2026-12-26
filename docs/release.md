# Android releases

Signed APKs are built by `.github/workflows/release.yml` **only when a version
tag is pushed**. Ordinary pushes and PRs run `ci.yml` (tests) and never make a
release. Each release is a GitHub Release with the APK attached, plus a Discord
ping.

## Tag scheme

`v<version>` where `<version>` is `version:` in `app/pubspec.yaml` without the
`+build` part (D12: pre-1.0 SemVer, minor bump per milestone, web and app equal).

- Milestone release: `v0.6.0` (M6), `v0.7.0` (M7), ...
- Fixes between milestones: patch bump, `v0.6.1`, `v0.6.2`.
- Test build of a release candidate: `v0.6.0-rc.1` (marked as a pre-release).

The workflow fails if the tag doesn't match pubspec, so bump pubspec first.
The APK's versionCode is the workflow's run number, so every release installs
over the previous one; the `+N` in pubspec is only used for local builds.

## Cutting a release

1. Bump `version:` in `app/pubspec.yaml` and `app/lib/version.dart` in a PR (the website's menu picks it up by itself), merge it.
2. On an up-to-date `main`:
   ```
   git tag v0.6.0
   git push origin v0.6.0
   ```
3. Watch **Actions → Release APK**. When it's green, the APK is on the
   **Releases** page as `zinemaker-v0.6.0.apk`, and Discord gets a ping.

**Don't create the release by hand** (GitHub UI, `gh release create`): just push
the tag and the workflow creates it, with the APK attached. If a release for the
tag already exists, the workflow attaches the APK to it instead (`gh release
upload --clobber`), but let the workflow do it.

GitHub always adds "Source code (zip)" and "Source code (tar.gz)" to every
release; that can't be turned off. The APK is the separate `zinemaker-<tag>.apk`
asset above them.

You can also start the workflow by hand (Actions → Release APK → Run workflow)
to get a signed APK as a run artifact without creating a release. The run page
then has the bare `zinemaker-<tag>.apk` (downloads as an APK, not a zip; for a
manual run on `main` the file is `zinemaker-main.apk`) and a separate
`…-symbols` artifact, which stays a zip.

## One-time setup

### 1. Create the keystore (once, keep it forever)

Losing this file or its passwords means existing installs can't be updated.
Back up the `.jks` file and both passwords to a password manager. Never commit
it (`*.jks` is gitignored).

In PowerShell, outside the repo folder (`keytool` ships with Android Studio's
JDK: `"C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe"`):

```
keytool -genkeypair -v -keystore zinemaker-release.jks -storetype JKS `
  -keyalg RSA -keysize 2048 -validity 10000 -alias zinemaker
```

It asks for a keystore password, your name etc., then a key password (press
Enter to reuse the keystore password).

Base64 it for GitHub:

```
[Convert]::ToBase64String([IO.File]::ReadAllBytes("zinemaker-release.jks")) | Set-Clipboard
```

### 2. Add the repo secrets

GitHub → ZineMaker → **Settings → Secrets and variables → Actions → New
repository secret**:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | the base64 text from the clipboard |
| `KEYSTORE_PASSWORD` | the keystore password |
| `KEY_PASSWORD` | the key password (same as above if you pressed Enter) |
| `KEY_ALIAS` | `zinemaker` |
| `SENTRY_DSN_APP` | the DSN of the Android Sentry project. Optional: without it crash reports are off (docs/deploy.md). |
| `DISCORD_WEBHOOK_URL` | a Discord webhook URL (channel → Edit Channel → Integrations → Webhooks → New Webhook → Copy URL). Optional: without it the ping is skipped. |

### 3. Check it

Actions → Release APK → Run workflow on `main`. It should end green with a
`zinemaker-main.apk` artifact (plus a `…-symbols` one). Then push the first real tag.

## Installing on a phone

Download the APK from the release on the phone, open it and allow installs
from the browser/Files app when Android asks. A phone that has a debug build
from `flutter run` installed under the old `dev.placeholder.zinemaker` ID keeps
that as a separate app; uninstall it by hand.

Builds are arm64 only, which covers every Android phone from the last
several years.
