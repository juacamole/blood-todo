{
  description = "todo: small task list written in Blood";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      version = "0.0.23";
      # Hashes come from SHA256SUMS.txt of the matching release.
      releases = {
        x86_64-linux = {
          host = "linux-x86_64";
          sha256 = "22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a";
        };
        aarch64-linux = {
          host = "linux-arm64";
          sha256 = "d91624e00ac7560d213b17b6e0e44bd147710971a15a4fbd6985bf6efb506d7e";
        };
        aarch64-darwin = {
          host = "macos-arm64";
          sha256 = "f211878a859e2c230a952092a10b07979783afc18d68ab321f4ea927c3e34355";
        };
      };
      forAllSystems = f:
        nixpkgs.lib.genAttrs (builtins.attrNames releases)
          (system: f nixpkgs.legacyPackages.${system} releases.${system});
    in {
      packages = forAllSystems (pkgs: release: rec {
        blood = pkgs.stdenv.mkDerivation {
          pname = "blood";
          inherit version;
          src = pkgs.fetchurl {
            url = "https://github.com/anomalyco/blood/releases/download/v${version}/blood-${version}-${release.host}.tar.gz";
            inherit (release) sha256;
          };
          sourceRoot = ".";
          nativeBuildInputs = [ pkgs.makeWrapper ];
          dontConfigure = true;
          dontBuild = true;
          # The binaries must stay byte-identical: after patchelf, blood rejects its
          # own std-store. On NixOS they therefore need programs.nix-ld.enable.
          dontFixup = true;
          # BLOOD_CC: blood otherwise picks the unwrapped clang-NN from PATH, which
          # cannot find libc.
          installPhase = ''
            mkdir -p $out/lib/blood $out/bin
            cp -r blood blood-dev std-store share $out/lib/blood/
            for bin in blood blood-dev; do
              makeWrapper $out/lib/blood/$bin $out/bin/$bin \
                --set-default BLOOD_CC ${pkgs.clang}/bin/clang \
                --prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.lld ]} ${
                  pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux
                    "--set NIX_LD ${pkgs.stdenv.cc.bintools.dynamicLinker} --set NIX_LD_LIBRARY_PATH ${pkgs.lib.makeLibraryPath [ pkgs.glibc ]}"
                }
            done
          '';
          meta.mainProgram = "blood";
        };

        default = pkgs.stdenv.mkDerivation {
          pname = "todo";
          version = "0.1.0";
          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [ ./package.blood ./todo.blood ];
          };
          nativeBuildInputs = [ blood ]
            ++ pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.bubblewrap;
          # The build sandbox has no nix-ld, so bwrap puts glibc at /lib for the
          # unpatched blood binary.
          buildPhase = ''
            export HOME=$TMPDIR
            ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux
              "bwrap --bind /nix /nix --bind /build /build --ro-bind /bin /bin --ro-bind /etc /etc --ro-bind /proc /proc --dev-bind /dev /dev --tmpfs /tmp --ro-bind ${pkgs.glibc}/lib /lib --ro-bind ${pkgs.glibc}/lib /lib64 --chdir $PWD"} \
              blood build -o todo
          '';
          installPhase = "install -Dm755 todo $out/bin/todo";
          meta.mainProgram = "todo";
        };
      });

      devShells = forAllSystems (pkgs: release: {
        default = pkgs.mkShell {
          packages = [ self.packages.${pkgs.stdenv.hostPlatform.system}.blood pkgs.clang pkgs.lld ];
        };
      });
    };
}
