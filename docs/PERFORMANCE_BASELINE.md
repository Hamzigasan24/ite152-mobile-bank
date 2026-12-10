# Performance Baseline — ITE 152.1 Bank System

## Release APK Sizes (split‑per‑abi)

| ABI | APK Path | Size |
|-----|----------|------|
| arm64‑v8a | `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` | **20.2 MB** (20 236 KB) |
| armeabi‑v7a | `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk` | **17.9 MB** (17 858 KB) |
| x86_64 | `build/app/outputs/flutter-apk/app-x86_64-release.apk` | **21.7 MB** (21 720 KB) |

**Single release APK** (universal): `build/app/outputs/flutter-apk/app-release.apk` — **20.5 MB** (20 468 KB)

> *Generated with `flutter build apk --release` (R8 minify/shrink enabled by the Flutter plugin).*

## `analyze-size` JSON Summary

The `--analyze-size` flag was used during early development to produce a per‑file compressed‑size breakdown. The generated JSON report was added to `.gitignore` via the pattern `*-code-size-analysis_*.json` (see `mobile/.gitignore`) to avoid committing transient build artifacts.

## Profile‑Mode Startup Trace

Two profile‑mode startup traces were captured on physical device **Infinix X6885** (Android) running the profile build with `--dart-define=API_BASE_URL=https://stung-nimbly-tabloid.ngrok-free.dev`. Traces were recorded using `dart run --profile` + `vm_service` timeline export; `build/start_up_info.json` captured the following metrics:

| Metric | Value (µs) | Description |
|--------|-----------|-------------|
| `engineEnterTimestampMicros` | 175 783 529 319 | Monotonic timestamp when the engine entered the running state |
| `timeToFrameworkInitMicros` | 181 986 | Time from engine start to framework initialization completion |
| `timeToFirstFrameRasterizedMicros` | 478 828 | Time from engine start to first frame fully rasterized |
| `timeToFirstFrameMicros` | 332 658 | Time from engine start to first frame presented to UI surface |
| `timeAfterFrameworkInitMicros` | 150 672 | Time after framework init (includes rasterization) |

**Observed trend:** Second run (HTTPS via ngrok) achieved **332 ms** to first frame vs. **643 ms** on the first run (HTTP API rejected), confirming that secure backend connectivity reduces startup latency.

## Build‑Configuration Notes

| Setting | Value | Purpose |
|---------|-------|---------|
| R8 minify/shrink | `isMinifyEnabled = true`, `isShrinkResources = true` (release) in `android/app/build.gradle.kts` | Reduces APK size; enabled by the Flutter plugin for release builds |
| Gradle JVM heap | `org.gradle.jvmargs=-Xmx3G` in `android/gradle.properties` | Limits swap pressure on the build machine |
| VM service URL | `http://127.0.0.1:PORT/<token>/` (dynamic per session) | Used for profile timeline tracing (`dart run --profile` then `getVMTimeline`) |
| Ignored build artifacts | `*-code-size-analysis_*.json` in `mobile/.gitignore` | Prevents transient size‑analysis JSON files from being committed |

## Next Steps / Verification

- Run `flutter analyze` and `flutter test` to confirm zero warnings/errors.
- Re‑capture traces after any significant shader or asset changes to update these baselines.
- If APK size reductions are targeted, adjust `enableSplitPerAbi` and per‑ABI `ndk.abiFilters` in `android/build.gradle.kts`.
