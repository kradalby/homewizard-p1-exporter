{
  description = "homewizard-p1-exporter";

  # Inputs are tack pins (.tack/pins.toml); `tack update` moves them. These
  # placeholders only exist so plain flakes can `follows` them.
  inputs = {
    empty = {
      url = "file+https://raw.githubusercontent.com/NixOS/nixpkgs/619c39f6eac5d1ed6b8f073a9414baf7034b2356/nixos/tests/empty-file";
      flake = false;
    };
    nixpkgs.follows = "empty";
    go.follows = "empty";
    flake-utils.follows = "empty";
  };

  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack) {
        overrides = args.tackOverrides or { };
        flakeInputs = args;
      };
      inherit (inputs) nixpkgs flake-utils kranix;
      kn = kranix.lib;
      callApp = pkgs: kn.callGoApp pkgs inputs.go ./package.nix { };
      common = pkgs: {
        inherit pkgs;
        root = ./.;
        pname = "homewizard-p1-exporter";
        vendorHash = "sha256-2q/Az624KXDNY8GkEAkyXD/qlr0gbbhwBRa1DBKSAWc=";
        goSource = inputs.go;
        package = callApp pkgs;
      };
    in
    {
      overlays.default = final: _: { homewizard-p1-exporter = callApp final; };
    }
    # eachDefaultSystem still lists x86_64-darwin, which nixpkgs 26.11 dropped:
    # evaluating any output for it throws.
    // flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        c = common pkgs;
      in
      {
        # `nix develop`
        devShells.default = pkgs.mkShell {
          packages = [
            pkgs.git
            pkgs.prek
            pkgs.entr
          ]
          ++ builtins.attrValues {
            inherit (kn.goDevTools c)
              go
              golangci-lint
              gofumpt
              gopls
              ;
          };
        };

        # `nix build`
        packages.default = c.package;

        formatter = kn.formatter c;

        checks = {
          build = c.package;
          golangci-lint = kn.goLint c;
          formatting = kn.goFormat c;
        };

        # `nix run`
        apps =
          let
            # mkApp drops meta, and `nix flake check` warns on apps without it.
            app = flake-utils.lib.mkApp { drv = c.package; } // {
              meta.description = "Run the Homewizard P1 Prometheus exporter";
            };
          in
          {
            homewizard-p1-exporter = app;
            default = app;
          };
      }
    )
    // {
      nixosModules.default =
        {
          pkgs,
          lib,
          config,
          ...
        }:
        let
          cfg = config.services.homewizard-p1-exporter;
        in
        {
          options = with lib; {
            services.homewizard-p1-exporter = {
              enable = mkEnableOption "homewizard-p1-exporter";

              package = mkOption {
                type = types.package;
                description = ''
                  homewizard-p1-exporter package to use
                '';
                default = callApp pkgs;
                defaultText = literalExpression "homewizard-p1-exporter built with the flake's Go on pkgs";
              };

              listenAddr = mkOption {
                type = types.str;
                default = ":9090";
              };
            };
          };
          config = lib.mkIf cfg.enable {
            systemd.services.homewizard-p1-exporter = {
              enable = true;
              script = ''
                export HOMEWIZARD_EXPORTER_LISTEN_ADDR=${cfg.listenAddr}
                ${cfg.package}/bin/homewizard-p1-exporter
              '';
              wantedBy = [ "multi-user.target" ];
              after = [ "network-online.target" ];
              wants = [ "network-online.target" ];
              serviceConfig = {
                DynamicUser = true;
                Restart = "always";
                RestartSec = "15";
              };
              path = [ cfg.package ];
            };
          };
        };
    };
}
