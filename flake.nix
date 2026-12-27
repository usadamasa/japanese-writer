{
  description = "japanese-writer の開発環境 (Go と lint・テスト・検証のツール)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      # nixos-unstable の go_1_27 は 1.27.4 以前で、net/http と encoding/json の脆弱性
      # (GO-2026-7038、GO-2026-7049、GO-2026-7051、GO-2026-7052) が残る。
      # channel の go_1_27 が 1.27.5 より古いときだけ go.dev の配布バイナリに差し替える (ソースからビルドすると
      # binary cache に無く、flake を変えた初回の CI で devShell の準備に約 4 分かかる)。Dependabot の nix PR が 1.27.5 以上の
      # nixpkgs を取り込んだ時点で channel の go_1_27 に戻り、以後のパッチ更新は flake.lock と一緒に上がる。
      # 戻った後の差し替えの分岐は使われないので、そのとき消す
      devGo =
        pkgs:
        if pkgs.lib.versionOlder pkgs.go_1_27.version "1.27.5" then
          pkgs.stdenvNoCC.mkDerivation rec {
            pname = "go-bin";
            version = "1.27.5";
            src =
              let
                platform = with pkgs.stdenvNoCC.hostPlatform.go; "${GOOS}-${GOARCH}";
              in
              pkgs.fetchurl {
                url = "https://go.dev/dl/go${version}.${platform}.tar.gz";
                # https://go.dev/dl/?mode=json&include=all の sha256
                sha256 =
                  {
                    darwin-arm64 = "fc3e42ad253316ca380b8c79650e5949a2070035240bcba14020400eef19d2b0";
                    linux-amd64 = "174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91";
                    linux-arm64 = "6646f0fca41f88090aef3ebbfc2b93a80b33c329f16f8a140302809eea0ebbdb";
                  }
                  .${platform};
              };
            # strip は darwin の署名を壊す。配布物をそのまま置く
            dontFixup = true;
            installPhase = ''
              mkdir -p $out/share $out/bin
              cp -r . $out/share/go
              ln -s $out/share/go/bin/go $out/share/go/bin/gofmt $out/bin/
            '';
            # buildGoModule (jv) が go の属性を読む
            passthru = { inherit (pkgs.go_1_27) GOOS GOARCH CGO_ENABLED; };
            meta = { inherit (pkgs.go_1_27.meta) platforms; };
          }
        else
          pkgs.go_1_27;
    in
    {
      devShells = forAllSystems (
        pkgs:
        let
          go = devGo pkgs;
          buildGoModule = pkgs.buildGoModule.override { inherit go; };

          # nixpkgs に無い santhosh-tekuri/jsonschema の CLI。cmd/jv は独立した module
          # で、リポジトリ直下の go.work は vendor できないので外す
          # (ライブラリは cmd/jv/go.mod の require の版になる)
          jv = buildGoModule rec {
            pname = "jv";
            version = "6.0.3";
            src = pkgs.fetchFromGitHub {
              owner = "santhosh-tekuri";
              repo = "jsonschema";
              tag = "v${version}";
              hash = "sha256-KohVVD277qn+ZHJgJsn4EBNfxUZnsYX2AT8LA3vI5P4=";
            };
            modRoot = "cmd/jv";
            env.GOWORK = "off";
            vendorHash = "sha256-1vVdVqhUAcATwsPHXcwm4M6+jBuazDbxwYPDTHLOT1Y=";
          };
        in
        {
          default = pkgs.mkShellNoCC {
            packages = with pkgs; [
              # go.mod の go ディレクティブと同じ系列。ずれたら GOTOOLCHAIN=local で即座に失敗させる。
              # jv も同じ go でビルドする
              go
              go-task
              golangci-lint
              govulncheck
              shellcheck
              bats
              jq
              jv
            ];
            env.GOTOOLCHAIN = "local";
          };
        }
      );
    };
}
