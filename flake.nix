{
  description = "japanese-writer の開発環境 (Go と lint・テスト・検証のツール)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Go を脆弱性の修正版へ差し替える関数。差し替える版と sha256 は gh-manage に書いてある
    patch-go.url = "github:usadamasa/gh-manage?dir=nix/patch-go";
  };

  outputs =
    { nixpkgs, patch-go, ... }:
    let
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      # nixpkgs の go_1_27 が修正版より古い間は patch-go が go.dev の配布バイナリに差し替える。
      # 追いつけば go_1_27 がそのまま使われる
      devGo = pkgs: patch-go.lib.patchGo pkgs pkgs.go_1_27;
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
