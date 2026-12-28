# Prebuilt binaries only: the app writes mhgurecomp.ini/log.txt next to its own
# executable, so this derivation just provides a patched, read-only copy of the
# release tree. The `mhgurecomp` home module copies it into a writable directory
# at activation time and symlinks in the user's own game dump.
{
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  vulkan-loader,
  zlib,
  gcc-unwrapped,
  libglvnd,
  alsa-lib,
  pipewire,
  libpulseaudio,
  libx11,
  libxext,
  libxcursor,
  libxi,
  libxfixes,
  libxrandr,
  libxscrnsaver,
  libxtst,
  libdrm,
  wayland,
  libxkbcommon,
  libdecor,
  fribidi,
  libthai,
  dbus,
  systemd,
  liburing,
  libusb1,
  lib,
}:

stdenvNoCC.mkDerivation rec {
  pname = "mhgurecomp";
  version = "0.24.1";

  src = fetchurl {
    url = "https://github.com/morerokk/MHGURecomp/releases/download/${version}/Linux-MHGURecomp.${version}.tar.gz";
    hash = "sha256-k9UBit6PCENct0XqxPiKt00rOeND0nwdzJ56dbfTzkk=";
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    vulkan-loader
    zlib
    gcc-unwrapped.lib
    libglvnd
    alsa-lib
    pipewire
    libpulseaudio
    libx11
    libxext
    libxcursor
    libxi
    libxfixes
    libxrandr
    libxscrnsaver
    libxtst
    libdrm
    wayland
    libxkbcommon
    libdecor
    fribidi
    libthai
    dbus
    systemd
    liburing
    libusb1
  ];

  # SDL3 dlopen's its optional backends at runtime rather than hard-requiring them,
  # so these never need to resolve: Steamworks isn't packaged (and isn't wanted here),
  # and jack/sndio/GLES1-CM are backends nothing on this system provides.
  autoPatchelfIgnoreMissingDeps = [
    "libsteam_api.so"
    "libjack.so.0"
    "libsndio.so.7"
    "libGLES_CM.so.1"
    "libGLESv1_CM.so.1"
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/mhgurecomp
    cp -r . $out/share/mhgurecomp/
    runHook postInstall
  '';

  meta = {
    description = "Native PC port of Monster Hunter Generations Ultimate, recompiled from the Switch binary";
    homepage = "https://github.com/morerokk/MHGURecomp";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "mhgurecomp";
  };
}
