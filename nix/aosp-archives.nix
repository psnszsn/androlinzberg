# Keep the release tag in sync with build.zig.zon and artzig/build.zig.zon.
# These hashes cover the downloaded tarballs. Zig pins their unpacked contents.
{ fetchurl }:
let
  tag = "aosp-16.0.0_r1-1023f46a695f";
  archive = name: hash: fetchurl {
    inherit name hash;
    url = "https://github.com/psnszsn/androlinzberg/releases/download/${tag}/${name}";
  };
in {
  androlinzberg = archive "androlinzberg-aosp-android-16.0.0_r1.tar.gz" "sha256-dKzsorKlZ5LrDHDAcBQwGDkPiCrqXy9Vyma7KerKGIc=";
  webview = archive "androlinzberg-webview-140.0.7339.15.tar.gz" "sha256-/3itPGDoUaX/PSF9Oi0WB09FPxgUpMS70QW1SZbpkY0=";
  artzig = archive "artzig-aosp-android-16.0.0_r1.tar.gz" "sha256-wSJ1DzRpNL+b/59LXrMxFZoIMX8FmV1tZZGqe+VoxoQ=";
}
