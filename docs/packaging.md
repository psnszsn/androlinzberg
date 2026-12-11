# Packaging and installation

For planned system-service installation and continued standalone support, see
the [process design plan](process-design.md). The instructions below describe
current packaging.

The repository root is a Nix flake whose default package is the complete
install tree that `zig build` publishes to `zig-out/`: the launcher, the ART
runtime, the hosted framework, resources and the bundled apps. The package
follows the same shape as other Zig projects packaged with Nix: the pinned Zig
from `zig-overlay`, a pre-fetched Zig package store linked to `zig-pkg`, and
`zig build --release=fast -p $out` inside the sandbox.

The launcher resolves its tree relative to its own executable, so the result
is one relocatable store path. Every binary carries a Nix store RUNPATH,
including the patched glibc from `artzig/host-libc.nix`, so a plain copy of
`zig-out/` to another machine does not run; the Nix closure does.

The public `bin/androlinzberg` dispatches to private executables under
`libexec/androlinzberg`: `azk-standalone`, `azk-system-server`, `azk-app-process`,
`azk-desktop-controller`, `azk-metadata`, and `azk-jvm-test`. ART and native library
payloads retain their existing locations during the process migration. Private
entry points resolve the same image and explicitly supply its ART root.

`--standalone` selects the currently supported private session mode. `--system`
is reserved for the shared-system deployment and currently returns an error.
Development runs outside an installed tree must supply an absolute
`ARTZIG_INSTALL_ROOT`; there is no working-directory `zig-out` fallback.
The run/test build steps supply their generated application tree explicitly.

## Requirements

- x86_64 Linux with Nix and flakes enabled. NixOS is not required on the
  target, but the target needs a Wayland session, working EGL (on NixOS through
  `/run/opengl-driver`; elsewhere through `nixGL` or an equivalent) and a
  PipeWire socket.

## Run or install from GitHub

Use a trusted APK with an absolute path. Apps run with your Linux user's
permissions. The first invocation downloads the pinned source archives,
verifies their SHA-256 hashes and compiles the package locally.

```sh
nix run github:psnszsn/androlinzberg -- "$HOME/Downloads/NewPipe.apk"
```

For a persistent installation, use `nix profile add` (`nix profile install`
on older Nix versions). Once the profile is on your PATH, run the launcher
from any directory.

```sh
nix profile add github:psnszsn/androlinzberg
androlinzberg "$HOME/Downloads/NewPipe.apk"
```

## Build

```sh
nix build
```

The sandbox cannot reuse `.zig-cache`, so each package build compiles ART,
Skia, HWUI and the framework from scratch. The build uses at most
`NIX_BUILD_CORES - 2` jobs and targets the `x86_64_v3` CPU baseline instead
of the build host's CPU, so the result runs on other machines.
`./result/bin/androlinzberg` is the launcher.

The package compiles with `nix/zig-sandbox.nix`, a copy of the pinned Zig
whose native-ABI probe reads `/build/e/env` instead of `/usr/bin/env`. The
official compiler falls back to musl when that file is missing, which is the
case inside the sandbox, and every C++ compile then fails on libc++'s musl
headers. The build directory link makes detection produce the same glibc
target, native include paths and runpaths as the development shell.

The package keeps the binaries as Zig produced them, with two exceptions.
Runpath entries that point at the build cache or at build-only tools (Zig,
the JDK, Python, flex, bison) are removed, and remaining string references
to those tools and to the AOSP source packages are mangled with
`remove-references-to`, so they stay out of the runtime closure. The rest of
the runpath is not shrunk because the launcher dlopens EGL, PipeWire, libva
and FFmpeg from it, and symbol tables are kept for ART's stack
symbolization. The launcher is wrapped only to put `bash`, `coreutils` and
`util-linux` on `PATH` for the dexopt adapter script.

Other outputs:

- `nix build .#zig-deps` builds only the Zig package store, which is the
  quickest way to check the downloads and dependency hashes.
- `nix build .#zig-sandbox` builds the sandbox compiler alone.
- `nix run . -- /absolute/path/to/app.apk` builds and launches.
- `nix develop` at the repository root is the same shell as
  `nix develop ./artzig`.

## Install on another computer

Copy the closure with `nix copy`; nothing is rebuilt on the target:

```sh
nix build
nix copy --to ssh://user@target ./result
ssh user@target 'nix profile add /nix/store/<hash>-androlinzberg-0.0.0'
```

`nix path-info ./result` prints the store path to install. Alternatively add
this repository as an input of the target's NixOS configuration and put
`packages.x86_64-linux.default` in `environment.systemPackages`. Import
`nixosModules.hostScheduling` and set `programs.androlinzberg.schedulingUsers`
to enable Android's thread-priority range, as described in
[host setup](host-setup.md).

## Maintaining the dependency list

When updating the [published archives](../aosp/README.md#published-archives),
use the same release tag in `nix/aosp-archives.nix`, `build.zig.zon` and
`artzig/build.zig.zon`. The Nix hashes cover the downloaded tarballs. Convert
each SHA-256 from the release's `SHA256SUMS` to SRI format with
`nix hash convert --hash-algo sha256 --to sri <hex-digest>`.

Zig hashes the unpacked contents. Update the matching names in
`nix/zig-deps.nix` when either Zig manifest changes a package hash.
Run `nix build .#zig-deps` to verify the downloads and unpacking.

The build inputs live in `artzig/nix/host-packages.nix`, shared between the
package and the development shell. Add a library or generator that a build
step needs to its `build` list; tools that only tests or refresh scripts use
go to `development`.
