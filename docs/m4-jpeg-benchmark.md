# M4: JPEG encoder benchmark (D3a)

`dart:ui` can't encode JPEG, so print pages need a separate encoder. Two candidates:

| Name in the app | What it is |
|---|---|
| `android-bitmap` | Android's `Bitmap.compress` (libjpeg-turbo) through the `zinemaker/jpeg` method channel in `MainActivity.kt`, on a native background thread |
| `dart-image-420` | Pure Dart (`package:image` 4.13.1), 4:2:0 chroma like Android and browsers, in a background isolate |

Both encode the same 20 pages of an A3 stapled booklet: A4-size pages at 300 DPI (2480 × 3508 px), quality 92 (`printSettings.jpegQuality`). Each page is drawn through `dart:ui` the way the print path will draw it: a synthetic photo with sensor grain (so it compresses like a real photo), a caption and a frame.

## What it measures (per encoder)

- **Time:** per page wall time from the `encode()` call to JPEG bytes in Dart (includes copying pixels into the isolate or over the channel), time inside the encoder alone, total over 20 pages, median and slowest page. Page drawing is timed separately and is the same for both.
- **Peak memory:** process RSS sampled every 20 ms during the run, and the rise over the reading at the start.
- **File size:** bytes per page and total.
- **Quality:** PSNR (dB) of the decoded JPEG against the source pixels, decoded by the same platform decoder for both.

Timings must come from a real phone in profile mode. Emulator and debug-mode numbers are not used.

## Running it

1. On the phone, turn on USB debugging and plug it in. `adb devices` must list it.
2. Install the benchmark build (it replaces any installed ZineMaker build, same app ID):
   ```powershell
   cd "C:\Milan\Code\solo projects\ZineMaker-m4\app"; flutter run --profile -t lib/bench/jpeg_bench_main.dart
   ```
3. Wait for "Ready" (making the source photos takes about 10 to 30 seconds).
4. Tap **Run android-bitmap**. Wait for "Done".
5. Close the app fully (swipe it away), open it again, wait for "Ready", tap **Run dart-image-420**. A fresh launch per encoder keeps the memory reading clean; the card says if a run was not the first after launch.
6. Tap **Copy results** after each run and paste the JSON into the M4 thread.

The `flutter run` console also prints one `JPEGBENCH {...}` summary line per run.

## Not covered

- Source photos are synthetic, not camera photos. File sizes on real photos will differ; the time and memory comparison between encoders should hold.
- The 4:4:4 variant of the Dart encoder (`DartJpegEncoder(chroma: JpegChroma.yuv444)`) exists in code but is not on the screen, to keep runs short.

## Results (2026-11-30, OnePlus CPH2707, Android 16 / API 36, 8 cores, profile build)

Each encoder ran on a fresh app launch (`runIndexSinceLaunch` 0).

| | android-bitmap | dart-image-420 |
|---|---|---|
| Encode, 20 pages | **4.3 s** | 16.4 s |
| Median / slowest page | 212 / 303 ms | 822 / 896 ms |
| Whole run incl. drawing and checks | 10.9 s | 23.2 s |
| Peak RSS | 368 MB | 389 MB |
| RSS at start → rise | 122 → +245 MB | 238 → +151 MB |
| Size, 20 pages | 46.2 MB (2.25 MB/page) | 46.9 MB (2.29 MB/page) |
| PSNR mean / min | 39.72 / 38.36 dB | 39.72 / 38.36 dB |

Android is about 3.8× faster at the same quality and about 1.7% smaller output. The starting RSS differed between the two launches, so compare peak RSS rather than the rise; the peaks are within 21 MB.

Decision (Milan, 2026-11-30): the Android encoder, recorded in D3a.
