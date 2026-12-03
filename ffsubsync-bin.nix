{
  autoPatchelfHook,
  fetchurl,
  lib,
  stdenv,
  zlib,
}: let
  version = "0.5.1";
  archive = arch: hash: fetchurl {
    url = "https://github.com/smacke/ffsubsync/releases/download/${version}/linux-${arch}.tar.gz";
    inherit hash;
  };
  sources = {
    x86_64-linux = archive "x86_64" "sha256-uopvuV4fnGPIIdwwY2hNT7tlXGY2qLwrCtxAgmmCFJA=";
    aarch64-linux = archive "arm64" "sha256-irBjei7a/Q9jHQC6NhAmBuneuwSpAtj7PpqEFtRiPiA=";
  };
in
  stdenv.mkDerivation {
    pname = "ffsubsync-bin";
    inherit version;

    src = sources.${stdenv.hostPlatform.system};
    dontUnpack = true;
    nativeBuildInputs = [autoPatchelfHook];
    buildInputs = [zlib];

    installPhase = ''
      mkdir -p $out/bin
      tar -xzf $src -C $out/bin
    '';

    meta = {
      description = "Standalone ffsubsync binary";
      homepage = "https://github.com/smacke/ffsubsync";
      license = [lib.licenses.mit lib.licenses.gpl3Only];
      mainProgram = "ffsubsync";
      platforms = builtins.attrNames sources;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
