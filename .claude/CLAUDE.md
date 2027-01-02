# japanese-writer

日本語の技術文書を書く・校正する Claude Code の plugin。

この plugin の利用者は usadamasa 本人だけ。
不特定多数の利用者の手元環境 (Go のバージョン、`GOTOOLCHAIN` の設定など) との互換は考慮しない。

文章の指摘 (crit のコメント、言い回しの修正) の扱いで「inbox」と言われたら、
writing-feedback skill が書き込む retrospective の inbox を指す。

依頼文やメモが skill を名指ししていたら、その skill を読んでから依頼の語を解釈する。

## 構成

書くときは `japanese-tech-writing` が構成から推敲まで導き、書き上がったら `/japanese-writer:polish` で推敲する。
論証や漏出の警告まで要るときは `/japanese-writer:proofread` で点検する。
Product Brief は writing-product-briefs から入り、文章は japanese-tech-writing と polish に従う。
各部品の役割は、それぞれの SKILL.md と agent の定義にある。

```text
ユーザー
├─ /japanese-writer:setup ── セットアップをしたいとき
├─ 書く ── japanese-tech-writing (Phase 1 構成 → 2 執筆 → 3 推敲)
│             └─ 外部へ出す文書なら Phase 3 の最後に polish を呼ぶ
├─ Product Brief を書く・点検する ── writing-product-briefs (項目の型と点検の観点)
│    └─ 文章は japanese-tech-writing に従い、共有する前に polish を呼ぶ
├─ /japanese-writer:polish ── ふだんの推敲の入口 (textlint と 1 回の推敲。subagent は使わない)
├─ /japanese-writer:proofread ── 警告まで含めた網羅的な点検の入口
│    ├─ textlint-check (機械点検と autofix)
│    └─ proofreader (subagent、長い文書や外部へ出す文書のとき)
│         ├─ japanese-tech-writing (規範として読む)
│         ├─ sanitize-artifacts (漏出の観点として読む)
│         ├─ style_check で差し込んだ文体 skill (任意)
│         └─ domain_check で差し込んだ用語 skill (任意)
├─ /japanese-writer:writing-feedback ── 言い回しを直されたとき
│    └─ 構成・文脈の指摘は inbox へ書くだけにする
├─ /japanese-writer:writing-retrospective ── 思い出したとき、dream を回すとき
│    └─ inbox・crit の記録・セッションログを棚卸しして japanese-tech-writing の規範へ入れる
├─ /japanese-writer:gate-off, gate-on ── このセッションの間だけ Stop hook の点検を止める・戻す
├─ (自動) SessionStart hook: writing-gate を data ディレクトリへビルド ── セッションを開くとき
└─ (自動) Stop hook: writing-gate ── セッションを閉じるとき
```

writing-gate の設計とルールの置き場は [writing-gate/README.md](../writing-gate/README.md) にある。
準備が失敗したときの直し方は setup skill にある。

## 開発

plugin を使う前提 ([README.md](../README.md) のインストール節) に加えて、次を用意する。

- flakes を有効にした [Nix](https://nixos.org/)。Go・task・golangci-lint・govulncheck・shellcheck・bats・jq・
  [jv](https://github.com/santhosh-tekuri/jsonschema) は `flake.nix` の devShell で揃える。バージョンは `flake.lock` が固定する
  nixpkgs で決まる。nixpkgs に無い jv は `flake.nix` の中でソースからビルドする。CI も同じ flake を使う
- [direnv](https://direnv.net/) と [nix-direnv](https://github.com/nix-community/nix-direnv)。`.envrc` が
  `use flake` で devShell を読み込むので `direnv allow` する
- Claude Code CLI (`task validate` が `claude plugin validate` を呼ぶ)

`go.mod` の `go` ディレクティブは devShell の Go と系列を揃え、`GOTOOLCHAIN=local` でずれたら失敗させる。
`go` 行は利用者の手元で SessionStart hook がビルドするときの下限も兼ねるので、セキュリティ修正のバージョンに合わせる。
ツールのバージョンを上げるときは `nix flake update` で `flake.lock` を更新する。
Go は nixpkgs のバージョンが修正バージョンに届かない間、input の `patch-go` (usadamasa/gh-manage の `nix/patch-go`) が go.dev の配布バイナリへ差し替える。
差し替えるバージョンを上げるときは gh-manage を直してから `nix flake update patch-go` を実行する。
jv も devShell の Go でビルドする。

CI と同じ確認は task で手元でも通せる。
例外は actions-lock の検証 (CI の `actions-lock` job) で、task は無い。
手元で確かめるときは `github-ops:using-gh-actions-lock` skill に従い `gh actions-lock --verify` を実行する。

| コマンド | 内容 |
| ---- | ---- |
| `task build` | `bin/writing-gate` をビルドする |
| `task test` | ビルドしてから Go のテストと prh のルールのテストと bats を実行する |
| `task test:prh` | prh のルールのテストだけを実行する。1 秒ほどで終わる |
| `task lint` | golangci-lint と shellcheck と govulncheck を実行する |
| `task vulncheck` | 到達する既知の脆弱性を govulncheck で調べる。CI と週次の vulncheck workflow も同じ task で合否を決める |
| `task validate` | `claude plugin validate --strict` と、JSON / YAML が宣言した schema での検証を実行する |
| `task release:checksums` | Release に載せる writing-gate の sha256 を `release-binaries.sha256` へ書く。`task release:checksums:check` は合うかを確かめるだけ |
| `task eval -- COMMAND` | polish と proofread の効果と費用を測る。モデルを呼ぶので CI では回さない。手順と合格の条件は [evals/README.md](../evals/README.md) |

### Release のバイナリ

tagpr がタグを打つと、tagpr workflow の release-assets job が writing-gate を OS と CPU ごとに作り、draft の Release へ載せてから公開する
(usadamasa/gh-manage の `release-go-binaries` action)。利用者の手元では `prepare-data.sh` が plugin の版の Release から取り、
plugin と一緒に配る `release-binaries.sha256` と sha256 が合うときだけ使う。合わなければ go でビルドする。

Go のソースか埋め込みルール (`rules.json`)、`go.mod` の `go` 行を変えたら、同じ PR で `task release:checksums` を実行して
`release-binaries.sha256` を更新する。CI の release-binaries job が同じ action で作り直して突き合わせる。
ビルドは同じ commit から同じ byte 列になるように組んであり、引数は `scripts/release-checksums.sh` と action の `build.sh` で揃える。
配る OS と CPU を変えるときは、`scripts/release-checksums.sh` の `PLATFORMS` と、workflow が action へ渡す `platforms` を揃える。

### テストの置き場

テストは、確かめたいことを見られる一番下の層に足す。上の層には、下の層をつないだときにだけ起きるずれを見るテストを置く。

| 層 | 置き場 | 見るもの |
| ---- | ---- | ---- |
| 単体 | `*_test.go`、`tests/prh-rules.test.mjs` | writing-gate の判定、prh のルールが拾う文と拾わない文 |
| スクリプト | `tests/*.bats` (下の 2 つを除く) | hook・スクリプト・jq フィルタの分岐。go と npx は mock に差し替える |
| 結合 | `tests/textlint-config.bats`、`tests/writing-gate-e2e.bats` | 実物の textlint と config の組み合わせ、実物の writing-gate のビルドから Stop hook の block まで |

prh のルールを足すときは、拾う文と拾わない文の組を `tests/prh-rules.test.mjs` へ足す。`tests/textlint-config.bats` には足さない。
`setup.sh`・`plugin-build.sh`・SessionStart hook は `prepare-data.sh` を呼ぶ入口なので、ビルドの分岐は `prepare-data.bats` で見る。

参考にした・翻案した skill・gist・書籍は [ACKNOWLEDGMENTS.md](../ACKNOWLEDGMENTS.md) に載せる。

## issue と PR のラベル

種類・優先度・epic の付け方は `github-ops:labeling-github-issues` skill に従う。機能の area はこの表から選ぶ。

| area | 含むもの |
| ---- | ---- |
| `area: writing-gate` | Stop hook の writing-gate (Go の CLI、phrase rule、gate-off / gate-on) |
| `area: textlint` | textlint-check と同梱の textlint config、prh のルール |
| `area: proofread` | polish skill、proofread skill、proofreader subagent、sanitize-artifacts |
| `area: tech-writing` | japanese-tech-writing の文章規範、writing-product-briefs |
| `area: feedback` | writing-feedback、writing-retrospective |
| `area: setup` | setup skill、SessionStart hook による writing-gate のビルドと data ディレクトリの準備 |
| `area: dev` | CI、lint、テスト、Taskfile、flake、保守用の skill と docs |

agy-delegation の issue ([#19](https://github.com/usadamasa/japanese-writer/issues/19)) には area を付けない。

- PR の本文に、閉じる issue を `Closes #N` で 1 行ずつ書く。pr-labels workflow (gh-manage の reusable workflow の呼び出し) が issue の種類と area のラベルを PR へ写す。
- issue を閉じない PR は、`gh pr create --label` で種類と area のラベルを付けて作る。選び方は `github-ops:labeling-github-issues` skill。
