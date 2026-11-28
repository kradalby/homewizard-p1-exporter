# callPackage-style, so `.override { buildGoModule = …; }` swaps the Go.
{ lib, buildGoModule }:
buildGoModule {
  pname = "homewizard-p1-exporter";
  version = "0-unstable-2026-12-01";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./go.mod
      ./go.sum
      (lib.fileset.fileFilter (f: f.hasExt "go") ./cmd)
    ];
  };
  vendorHash = "sha256-2q/Az624KXDNY8GkEAkyXD/qlr0gbbhwBRa1DBKSAWc=";
  subPackages = [ "cmd/homewizard-p1-exporter" ];
  meta = {
    description = "Prometheus exporter for the HomeWizard P1 meter";
    mainProgram = "homewizard-p1-exporter";
  };
}
