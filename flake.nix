{
  description = "objc2 — MoonBit Objective-C runtime (no Rust)";

  inputs = {
    # Same nixpkgs rev holt pins via flakehub weekly. GitHub so `nix flake`
    # does not hit FlakeHub (token on this machine is expired).
    nixpkgs.url = "github:NixOS/nixpkgs/ef34387ddd751e1ab8857adf4676492d32eb24ec";
    # Binary MoonBit toolchain (moon / moonc / moonbit-lsp). Same pin as holt.
    # Packages exist for aarch64-darwin + x86_64-linux (see moonbit-overlay README).
    moonbit-overlay.url = "github:moonbit-community/moonbit-overlay/4f969ddebb79b1968167e29518a5a8bd0df57033";
  };

  outputs =
    { nixpkgs, moonbit-overlay, ... }:
    let
      systems = [
        "aarch64-darwin"
        "x86_64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forEachSystem = nixpkgs.lib.genAttrs systems;
    in
    {
      devShells = forEachSystem (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          libclang = pkgs.llvmPackages.libclang;
          # Compiler every mbt-* package is built and checked with.
          # Missing on systems the overlay does not publish.
          moonbitVersion = "v1.0.0-rc2+ca74ebe6d+454d7df";
          moonbitToolchain = moonbit-overlay.packages.${system}.${moonbitVersion} or null;
        in
        {
          default = pkgs.mkShellNoCC {
            packages = [
              pkgs.git
              pkgs.pkg-config
              pkgs.curl
            ]
            ++ pkgs.lib.optionals (moonbitToolchain != null) [
              moonbitToolchain
            ];
            LIBCLANG_PATH = "${libclang.lib}/lib";
            shellHook = ''
              # Apple compiles .m stubs with Xcode clang via `moon`.
              # Do not put Nix clang on PATH: its wrapper adds
              # -mmacos-version-min and that flag cannot mix with an iOS
              # simulator target (same rule as holt).
              echo "objc2: moon=$(command -v moon || echo missing) libclang=$LIBCLANG_PATH"
            '';
          };
        }
      );
    };
}
