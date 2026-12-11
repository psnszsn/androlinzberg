# Acceptance testing

`acceptance-test` runs the complete stock-client acceptance suite through the
existing Zig targets. It builds and installs the runtime and fixtures, runs
APK/JVM/system/native/Binder/graphics/Wayland/WebView and resource/recovery tests,
and performs build and source audits. The target list is maintained in
`build.zig`; it does not create a second test runner.

## Run the complete suite

Zig fetches the [published archives](../aosp/README.md#published-archives) automatically.
Provide the pinned NewPipe, F-Droid and ChatGPT packages from `build/ui_tests.zig`, a clean reference checkout
at the pinned Android 16 r1 revision, and the host graphics-driver environment.
On hosts that need explicit Mesa paths, supply `__EGL_VENDOR_LIBRARY_FILENAMES`,
`GBM_BACKENDS_PATH`, `LIBVA_DRIVERS_PATH` and `VK_DRIVER_FILES` as appropriate.

```sh
nix develop ./artzig -c env -u AZK_WINDOW_BACKEND -u AZK_TASK_WINDOWS \
  AZK_APK_NEWPIPE_0_29_1=/absolute/path/to/NewPipe_v0.29.1.apk \
  AZK_APK_FDROID_2_0_1=/absolute/path/to/org.fdroid.fdroid_2000051.apk \
  AZK_APK_CHATGPT_1_2026_279=/absolute/path/to/ChatGPT_1.2026.279.apkm \
  AZK_TEST_REQUIRE_EGL=1 \
  zig build -j10 acceptance-test -Daosp-reference=/absolute/path/to/clean/aosp
```

Use at most `max(1, nproc - 2)` jobs and lower the limit for memory or load.
The acceptance target requires GPU checks, default backend selection and the
complete suite; it rejects test filters. For focused development, run the
individual targets documented in [AGENTS.md](../AGENTS.md), such as
`ui-test -- --class NewPipeUiTest --method launchesHomeWithoutRuntimeIssues`.

UI checks launch real APKs under the existing `tools/shot.sh` Cage/labwc harness
and drive them with UiAutomator tests running on ART. Passing requires expected
UI state and an empty runtime issue journal for each test. Graphics checks also require
rendered pixels, buffer/fence ownership and transaction callbacks.

Artifacts are retained under `zig-out/test-results/`. On APK failures, inspect
the case's `test.log` (JUnit trace and `UiTest: ISSUE` lines) and `app.log`.
Inspect rendering screenshots when changing graphics or UI behavior.

## Source identity

```sh
nix develop ./artzig -c zig build -j10 source-identity-test \
  -Daosp-reference=/absolute/path/to/clean/aosp
```

This invokes `tools/aosp-source-identity.py` with the exact build-owned static
Java/Kotlin/annotation response files, extracted package and live classes jar.
It compares source bytes against the supplied reference, reports server
adaptations separately, and fails for modified clients, missing originals or
owned Android/internal client substitutes. The report includes the jar checksum
and is installed at `zig-out/test-results/source-identity.json` after success.
Unlike a cache-directory search, this cannot select an unrelated older build.
The reference must be the clean pinned checkout; the tool does not download or
select an AOSP revision. Generated sources retain their separate build audits.

This is a JVM source check for the root framework build. It does not compare
JNI implementations, native libraries, the separate Artzig/libcore closure,
ELF dependencies or process placement. Host sources under `dev.artzig` may
implement client operations through JNI callbacks. Passing this check and the
UI suite does not establish a fully stock native client; see the
[native client audit](native-client-audit.md).

## Binder JNI provenance

`binder-jni-source-test -Daosp-reference=/absolute/path/to/clean/aosp` compares
all four build-selected Binder JNI units against the pin, checks the actual
facade header search order and verifies unique registrar ownership in the
native island. It rejects the obsolete Zig JNI and pointer-layout helper.
The report at `zig-out/test-results/binder-jni-source.json` records source and
library hashes. This target and `ndk-abi` also run in `acceptance-test`.
`binder-jni-test` runs the existing Java/NDK conversion and lifetime checks alone.

## Native client provenance

`native-client-source-test -Daosp-reference=/absolute/path/to/clean/aosp` records
native-island sources, objects and exact compiler arguments. It guards restored
client source identity, preprocesses sensitive boundaries to inspect their
actual macros and headers, and verifies platform/NDK JNI registrar ownership.
It also rejects FFmpeg/VAAPI dependencies in the client platform ELF. The report
is installed at `zig-out/test-results/native-client-source.json`; the target is
part of `acceptance-test`. Linked C/C++ libraries contribute their actual compiler
records. Rust crates contribute actual compiler arguments, effective target/cfg,
compiler-generated dependencies, declared environment, pinned sysroot inventory,
and original bridge exports in the final platform library. Build tools and compiler
plugins are distinguished from runtime crates. ART and runtime loader resolution
remain outside this check's scope.

Runtime assembly separately generates `zig-out/bin/art/runtime-inventory.json`
from the ART/libcore/Bionic build graph. It records declared source hashes,
compiler flags, exported/imported symbols and staged ELF dependencies. Loader
checks run outside the repository and reject missing dependencies or a packaged
SONAME resolving outside the installation. This inventories the runtime exception;
it does not establish exhaustive preprocessor or dynamic `dlsym` provenance.

`surfaceflinger-service-test` includes two service-lifetime checks: original
composer clients reconnect to a replacement service while the broker lives, and
return dead Binder identities for cleanup after the whole session is retired.
The normal APK/session-loss suite separately verifies supervised shutdown.

## Native codec service

The acceptance target includes original Codec2 transport, client, allocator,
bufferpool and resource-service tests, FFmpeg component/work tests, direct
VAAPI allocator output and `codec2-service-test`. The last test runs original
MediaCodecList and public NDK decoding across an AIDL component service, with
real SurfaceFlinger and pixel checks. `stock-video-test` exercises the Java
MediaCodec lifecycle, Surface migration and rendered callbacks through an APK.
These complement the full APK integration suite.

## Verify a fresh worktree

Create a new detached worktree at the revision being verified. Before building,
confirm that `.zig-cache`, `zig-pkg` and `zig-out` do not exist there. Copy only
the current framework, ART and WebView archives into its `aosp/` directory,
verify their checksums against the source copies, and run the same command above
from that worktree. Normal Zig dependency resolution verifies package pins.

Record the revision, command, environment requirements, archive checksums, exit
status and source-identity report alongside the retained test artifacts. Check
that every APK case produced fresh results and inspect the rendering screenshots.
The acceptance target does not remove caches or create worktrees automatically.

`camera-client-test` checks original CameraBase disabled discovery and native
Binder queries, attribution, connection failures and typed service lookup. The
framework module checks public Camera and metadata contracts; `system-test`
checks vendor descriptor/cache discovery using a privileged fixture.

`vintf-test` runs 252 original libvintf parser, manifest, matrix and compatibility
tests using the production native object files. `framework-module-test` also
checks the original JNI with an instrumentation shell fixture and real host
runtime information. Missing Android manifests must produce the original
compatibility failure.

`performance-hint-test` runs the original native session, work-duration, FMQ and
capability tests using the production client object. The default selection has
16 tests. The pinned seventeenth test, `TestSessionCreationWithNullLayers`,
crashes in the unchanged client's null-SurfaceControl handling; reproduce it with
`zig build -j10 performance-hint-test -Dperformance-hint-all-tests=true`.
This target is separate from aggregate acceptance while that failure remains.
Framework-module tests also exercise the real system HintManagerService without
a Power HAL.
