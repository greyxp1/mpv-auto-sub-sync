{
  callPackage,
  coreutils,
  ffmpeg-headless,
  lib,
  makeBinaryWrapper,
  mpvScripts,
  symlinkJoin,
}: let
  ffsubsync = callPackage ./ffsubsync-bin.nix {};
  runtime = symlinkJoin {
    name = "mpv-auto-sub-sync-runtime";
    paths = [ffsubsync];
    nativeBuildInputs = [makeBinaryWrapper];
    postBuild = ''
      for tool in ffmpeg ffprobe; do
        makeBinaryWrapper ${lib.getBin ffmpeg-headless}/bin/$tool "$out/bin/$tool" --unset LD_LIBRARY_PATH --inherit-argv0
      done
    '';
  };
in
  mpvScripts.buildLua {
    pname = "mpv-auto-sub-sync";
    version = "0-unstable-2026-08-29";
    src = lib.cleanSource ./.;
    scriptPath = "auto-sub-sync.lua";
    runtime-dependencies = [runtime coreutils];

    passthru = {inherit ffsubsync runtime;};

    meta = {
      description = "Automatically synchronize mpv subtitles with ffsubsync";
      homepage = "https://github.com/greyxp1/mpv-auto-sub-sync";
      license = lib.licenses.mit;
      platforms = ffsubsync.meta.platforms;
    };
  }
