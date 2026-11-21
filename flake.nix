{
  description = "objc2 — MoonBit Objective-C runtime (no Rust)";

  inputs = {
    # Same nixpkgs rev holt pins via flakehub weekly. GitHub so `nix flake`
    # does not hit FlakeHub (token on this machine is expired).
    nixpkgs.url = "github:NixOS/nixpkgs/ef34387ddd751e1ab8857adf4676492d32eb24ec";
    # Binary MoonBit toolchain (moon / moonc / moonbit-lsp). Same pin as holt.
    # Packages exist for aarch64-darwin + x86_64-linux (see moonbit-overlay README).
    moonbit-overlay.url = "github:moonbit-community/moonbit-overlay/0cf20613878554f111c5b2867ed9902d13ce59d4";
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
          # Missing on platforms without a mirrored binary (e.g. x86_64-darwin).
          moonbitToolchain = moonbit-overlay.packages.${system}.latest or null;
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
