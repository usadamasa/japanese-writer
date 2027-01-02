# Changelog

## [2027.0102.0](https://github.com/usadamasa/japanese-writer/compare/2026.1231.0...2027.0102.0) - 2027-01-02

### Bug Fixes
- fix: prepare-data.sh の比較と stamp の書き込みの間の競合を塞ぐ by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/280
### Documentation
- docs: 出典の『数学文章作法 推敲編』に出版社と年を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/279
- docs: actions-lock の検証は task で通せない例外だと書く by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/281
### Dependencies
- build(deps): Bump patch-go from `e555d0d` to `ecaca13` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/285
- build(deps): Bump nixpkgs from `08188e7` to `c4761e9` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/287
- build(deps): Bump usadamasa/gh-manage from 2026.1228.19 to 2027.0102.0 in the gh-manage group by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/286
### Other
- ci: gh-manage の固定先を v2027.0102.0 へ進める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/282
- ci: Dependabot が gh-manage の更新を毎日見る by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/284

## [2026.1231.0](https://github.com/usadamasa/japanese-writer/compare/2026.1229.0...2026.1231.0) - 2026-12-31

### Bug Fixes
- ci: gh-manage の固定先を v2026.1231.0 へ進める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/278
### Dependencies
- build(deps): Bump nixpkgs from `23bf328` to `08188e7` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/276

## [2026.1229.0](https://github.com/usadamasa/japanese-writer/compare/2026.1228.4...2026.1229.0) - 2026-12-29

### Features
- feat(setup): writing-gate を Release のビルド済みのバイナリから用意する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/267
- ci: 共有の action の固定先を gh-manage v2026.1229.2 へ進める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/269
- ci: gh-manage の固定先を v2026.1229.4 へ進める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/270
- ci: gh-manage の固定先を v2026.1229.6 へ進める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/271

## [2026.1228.4](https://github.com/usadamasa/japanese-writer/compare/2026.1228.3...2026.1228.4) - 2026-12-28

### Features
- ci: main への push でも CI を動かす by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/263
### Bug Fixes
- fix(proofread): proofreader が見つけた誤字と表記を、直して報告する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/266
### Refactoring
- refactor(proofread): 規範と Tier の対応を 1 つの表に集める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/265

## [2026.1228.3](https://github.com/usadamasa/japanese-writer/compare/2026.1228.2...2026.1228.3) - 2026-12-28

### Features
- feat(textlint): 英語の術語の直訳語を、同じ文の語を条件にして検出する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/259
- ci: low の PR の自動マージの workflow を足す (dry-run) by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/261
### Bug Fixes
- fix(textlint): 行き先の分からないリンクテキストを実際に指摘する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/262
### Refactoring
- prh-prose.yml のコメントを削り、ルールを問題の種類ごとの節へまとめ直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/254
- skill の description を引くきっかけだけに縮める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/253
- prh のルールの検査を単体テストへ下ろし、writing-gate を実物で通すテストを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/256
- このリポジトリで plugin-dev を有効にする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/257
### Documentation
- 棚卸しで残した文書の修正 3 件をまとめて直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/258
- docs(tech-writing): 効き目が見えない規範を指示文から外し、一覧に残す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/260

## [2026.1228.2](https://github.com/usadamasa/japanese-writer/compare/2026.1228.1...2026.1228.2) - 2026-12-28

### Features
- feat(evals): proofread の効果と費用を測る仕組みを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/247
- feat(proofread): 通読して読み手が止まる文を直す段を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/248
- feat: ふだんの推敲を軽い polish に替える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/251

## [2026.1228.1](https://github.com/usadamasa/japanese-writer/compare/2026.1228.0...2026.1228.1) - 2026-12-28

### Features
- feat: japanese-writer も同じ入口 scripts/plugin-build.sh でビルドできるようにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/249

## [2026.1228.0](https://github.com/usadamasa/japanese-writer/compare/2026.1224.0...2026.1228.0) - 2026-12-28

### Features
- claude-review のリスクを変更の内容で決める gh-manage v2026.1227.0 へ上げる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/238
- claude-review を上限の回数で止める gh-manage の版へ上げる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/240
- ci: 低リスクの Dependabot PR に auto-merge を予約する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/242
- ci: govulncheck を CI と週次の workflow で回す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/243
- claude-review が 110,000 bytes までの差分を読む gh-manage v2026.1228.2 へ上げる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/245
- 折り返した文の誤検出を直し、「窓」「床」「正本」の拾えていない形を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/246
### Documentation
- writing-product-briefs まわりに残る proofread の指摘を直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/241
### Dependencies
- Bump actions/create-github-app-token from 3.4.0 to 3.5.0 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/236
- Bump Songmu/tagpr from 1.22.0 to 1.22.1 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/234
- Bump nixpkgs from `a349d4b` to `23bf328` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/235
### Other
- refactor(nix): Go の差し替えを gh-manage の patch-go に切り替える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/244

## [2026.1224.0](https://github.com/usadamasa/japanese-writer/compare/2026.1217.0...2026.1224.0) - 2026-12-24

### Features
- proofread の dispatch 失敗時の動作を、回数ではなく失敗の種類で決める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/227
- 「〜が日常」「印の付いた」を textlint で拾い、強調の太字を規範で禁止する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/230
- 検証の観点を「確かめる箇所」で名付ける文を textlint で拾えるようにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/232
- 全環境を指す括弧書きの環境名を textlint で検出できるようにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/237
### Refactoring
- crit の approve 後 prompt を agents-config へ移し、setup の --crit を外す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/228
### Documentation
- self-check と proofread の役割分担を、Phase 3.2 の 1 か所で直せるようにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/229
- 規範の文書自身を「強調のための太字を使わない」に合わせる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/231
### Dependencies
- Bump nixpkgs from `78cc855` to `a349d4b` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/222

## [2026.1217.0](https://github.com/usadamasa/japanese-writer/compare/2026.1216.0...2026.1217.0) - 2026-12-17

### Features
- 影響の広がりを「〜に伝わる」で書く比喩を textlint で拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/224
- gh-manage をタグで呼び、Dependabot で更新できるようにする (claude-review のバッジの新しい配色も入る) by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/223

## [2026.1216.0](https://github.com/usadamasa/japanese-writer/compare/2026.1215.0...2026.1216.0) - 2026-12-16

### Features
- 「リリース列車」を「リリーストレイン」へ autofix する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/220

## [2026.1215.0](https://github.com/usadamasa/japanese-writer/compare/2026.1214.1...2026.1215.0) - 2026-12-15

### Features
- 確定している挙動を「とは限らない」でぼかす文を textlint で拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/213
- ラベル claude-review で Claude のレビューを動かす workflow を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/216
- 指示に添えた「(必須)」で他の指示が任意に読めないよう、textlint で検出する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/218
- 会話採取で利用者の発言だけを出し、壊れた行のある transcript も読む by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/219
### Refactoring
- Unhobbling の点検で残った proofread・self-check・proofreader・crit の所見を直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/215
- bats の所要時間を半分にし、落ちても困らないテストを減らす by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/217

## [2026.1214.1](https://github.com/usadamasa/japanese-writer/compare/2026.1214.0...2026.1214.1) - 2026-12-14

### Features
- 名詞の「確かめ」を検出する prh ルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/207
- 読み書きを分けない「テーブルを使う」と「共用」を検出する prh ルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/209
- 件数を述語で書く文と「次の N 経路」を検出する prh ルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/210
- 「〜に照らす」と規定が「名前を付けている」文を検出する prh ルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/212
### Documentation
- 本文に残る件数の先出しを一覧へ任せる形に直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/211

## [2026.1214.0](https://github.com/usadamasa/japanese-writer/compare/2026.1210.0...2026.1214.0) - 2026-12-14

### Bug Fixes
- crit の置き場を ~/.crit から XDG へ移す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/201
- actions.lock の gh-manage を進めて Nix cache の失敗を直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/203
- Go を 1.27.5 へ上げる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/204
### Documentation
- plugin 自身の md を、PR 197 で足した prh ルールに従わせる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/205
- 文章への指摘を棚卸しし、繰り返す構造の型を規範へ足す (2026-12) by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/206

## [2026.1210.0](https://github.com/usadamasa/japanese-writer/compare/2026.1208.0...2026.1210.0) - 2026-12-10

### Features
- レビューで付いた言い回しの指摘を writing-gate と prh-prose のルールにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/187
- prh-prose に目的の「〜よう」へ目的語を欠いた否定を続ける文を検出するルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/189
- proofreader が他人の発言の行を書き換える提案を出さないようにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/191
- writing-gate の利用者上書き (--rules) を廃止する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/194
- prh-prose に手間の比較・委譲・推量・「手で」・「効く」を検出するルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/197
- prh-prose に権限の挙動を ask / allow / deny に「置いてある」と書く文を検出するルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/199
- prh-prose に「を見込んで」と「ID の順に並べる」を検出するルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/200
### Bug Fixes
- writing-gate が無くても Stop hook で完了を止めない by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/192
- style-mix で依頼文と引用を文体の判定から外す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/195

## [2026.1208.0](https://github.com/usadamasa/japanese-writer/compare/2026.1204.0...2026.1208.0) - 2026-12-08

### Features
- prh-prose に「省けない」と「本物の」を検出するルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/186
### Dependencies
- chore(deps): Bump nixpkgs from `2786a2a` to `78cc855` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/181

## [2026.1204.0](https://github.com/usadamasa/japanese-writer/compare/2026.1202.0...2026.1204.0) - 2026-12-04

### Features
- textlint-run.sh を plugin の bin/ から data の bin/ へ移す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/183
- prh-prose に時間の範囲を「内側」と書く文を検出するルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/182
### Documentation
- 仕様書の規範を「約束」から「仕様が保証する」へ書き換える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/178

## [2026.1202.0](https://github.com/usadamasa/japanese-writer/compare/2026.1128.0...2026.1202.0) - 2026-12-02

### Features
- root を「根」と直訳した文を prh-prose で検出する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/172
- コマンドを「打つ」の連用形も prh-prose で拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/173
- prh-prose に「〜に/で許されない」の受身を検出するルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/175
- prh-prose に行う人を書かない「自分で」と「道具」を検出するルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/180
### Bug Fixes
- lint:shell の対象を git が追跡するファイルに絞る by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/170
### Documentation
- GateOff のコメントで gate-off を「打ち」と書かない by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/174
- writing-feedback: ルールのコミット先を usadamasa/japanese-writer と名前で書く by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/176

## [2026.1128.0](https://github.com/usadamasa/japanese-writer/compare/2026.1122.1...2026.1128.0) - 2026-11-28

### Features
- prh-prose に比喩的な言い回しの検出を 4 件追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/151
- prh-prose に「残す」の継続動詞としての誤用を検出するルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/152
- prh-prose に「約束」「運ぶ」の比喩としての誤用を検出するルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/155
- コマンドを「打つ」と書く文を prh で検出し、既存の箇所を言い換える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/164
- feat: agents-config の writing-product-briefs skill を移す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/165
### Refactoring
- 配る部分から agents-daemon の名指しを外す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/163
### Documentation
- proofreader.md と tier-classification.md の「約束」誤検出を直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/156
- github-ops へ移した skill の参照を名前空間付きにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/158
- README の導入手順を agents-marketplace の README へのリンクにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/160
- README から agents-marketplace へのリンクを外す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/161
### Dependencies
- chore(deps): Bump nixpkgs from `1c89083` to `2786a2a` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/154
- chore(deps): Bump actions/create-github-app-token from 3.3.0 to 3.4.0 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/153
- chore(deps): Bump Songmu/tagpr from 1.21.4 to 1.22.0 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/116
### Other
- writing-gate に参照後の重複言及を検出するルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/149

## [2026.1122.1](https://github.com/usadamasa/japanese-writer/compare/2026.1122.0...2026.1122.1) - 2026-11-22

### Features
- writing-retrospective が PR 本文の「残した課題」に頼らず棚卸しする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/148
### Other
- AGENTS.md と README を .claude/CLAUDE.md へまとめる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/145

## [2026.1122.0](https://github.com/usadamasa/japanese-writer/compare/2026.1120.0...2026.1122.0) - 2026-11-22

### Features
- prh-prose で名詞の「直し」、作業を「流す」、区分名の「形」「枠」「欄」を拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/142
- prh-prose で画面の部品を指す「窓」を拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/144

## [2026.1120.0](https://github.com/usadamasa/japanese-writer/compare/2026.1119.0...2026.1120.0) - 2026-11-20

### Other
- prh-prose に範囲の限界を否定節だけで定義する言い回しのルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/139
- prh-prose に観測対象への「頼る」の曖昧な用法を検出するルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/141

## [2026.1119.0](https://github.com/usadamasa/japanese-writer/compare/2026.1115.0...2026.1119.0) - 2026-11-19

### Other
- prh-prose に「段」の曖昧な区切りルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/135
- prh-prose の『段』『前景』ルールへ言い回しの検出形を追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/138

## [2026.1115.0](https://github.com/usadamasa/japanese-writer/compare/2026.1114.0...2026.1115.0) - 2026-11-15

### Features
- closing issue のラベルを PR へ写し、release note を種類別の節に分ける by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/129
- in-progress-note が移行元の無い移行中の注記を拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/131
- 欠陥と目的を一意に読める述語で書く規範を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/132

## [2026.1114.0](https://github.com/usadamasa/japanese-writer/compare/2026.1107.0...2026.1114.0) - 2026-11-14

- chore(deps): Bump nixpkgs from `3ec6363` to `1c89083` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/108
- Go を 1.27.4 に上げる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/115
- devGo を go.dev の配布バイナリの derivation へ替える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/125
- CI の nix store の cache を main で作る by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/126
- prh-prose に「葉」の直訳語ルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/127
- SessionStart の writing-gate ビルドに GOTOOLCHAIN=auto を渡し、失敗時に建て直すコマンドを出す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/128

## [2026.1107.0](https://github.com/usadamasa/japanese-writer/compare/2026.1103.0...2026.1107.0) - 2026-11-07

- writing-gate: in-progress-note に進行状況注記の別表層形を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/106
- fix(crit): on_finish_approved.md の廃止済み skill 参照を直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/110
- writing-retrospective: 構成・文脈の指摘を棚卸しして規範へ入れる skill を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/111
- 文章規範: crit レビューで繰り返し受けた構成・文脈の指摘を反映する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/112

## [2026.1103.0](https://github.com/usadamasa/japanese-writer/compare/2026.1031.0...2026.1103.0) - 2026-11-03

- ci: pull_request の types から edited を外す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/102
- ci: actions-lock の検証を gh-manage の共有 composite へ置き換える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/104
- prh-prose: 「〜で受ける」と「〜で初めて分かる」を検出する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/105

## [2026.1031.0](https://github.com/usadamasa/japanese-writer/compare/2026.1030.4...2026.1031.0) - 2026-10-31

- member-name-list で「と」でつないだ識別子の列挙を拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/100

## [2026.1030.4](https://github.com/usadamasa/japanese-writer/compare/2026.1030.3...2026.1030.4) - 2026-10-30

- 内部用語と主語の無い動詞を拾うルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/98

## [2026.1030.3](https://github.com/usadamasa/japanese-writer/compare/2026.1030.2...2026.1030.3) - 2026-10-30

- 名前の列挙と本数を拾うルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/96

## [2026.1030.2](https://github.com/usadamasa/japanese-writer/compare/2026.1030.1...2026.1030.2) - 2026-10-30

- ai-words-ja の辞書から選んだ語彙を prh-prose へ取り込む by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/94

## [2026.1030.1](https://github.com/usadamasa/japanese-writer/compare/2026.1030.0...2026.1030.1) - 2026-10-30

- prh-prose に検査を主語にした「効く」と「効き目」を登録する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/92

## [2026.1030.0](https://github.com/usadamasa/japanese-writer/compare/2026.1026.0...2026.1030.0) - 2026-10-30

- chore(deps): Bump Songmu/tagpr from 1.21.3 to 1.21.4 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/88
- chore(deps): Bump nixpkgs from `02c087f` to `3ec6363` by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/89

## [2026.1026.0](https://github.com/usadamasa/japanese-writer/compare/2026.1021.0...2026.1026.0) - 2026-10-26

- chore(deps): Bump actions/create-github-app-token from 3.2.0 to 3.3.0 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/79
- chore(deps): Bump actions/checkout from 6.0.3 to 7.0.1 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/76
- chore(deps): Bump actions/upload-artifact from 7.0.1 to 7.0.2 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/77
- chore(deps): Bump Songmu/tagpr from 1.20.3 to 1.21.3 by @dependabot[bot] in https://github.com/usadamasa/japanese-writer/pull/78
- go.mod に toolchain go1.26.10 を足し、hook のビルドを修正版の Go にする (GO-2026-6809) by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/81
- writing-gate: 作業の進行状況の注記を拾う in-progress-note を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/82
- setup-nix を gh-manage の共有 action へ移行する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/84
- ci: pull_request の types に edited を足し、base の付け替えで走り直すようにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/85
- crit レビューの言い回し指摘を prh / writing-gate のルールへ登録 by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/86

## [2026.1021.0](https://github.com/usadamasa/japanese-writer/compare/2026.1018.1...2026.1021.0) - 2026-10-21

- devShell の Go を 1.26.10 に上げる (GO-2026-6809) by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/73
- Dependabot の設定を足す (gomod・github-actions・nix) by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/74

## [2026.1018.1](https://github.com/usadamasa/japanese-writer/compare/2026.1018.0...2026.1018.1) - 2026-10-18

- fix(setup): 今の版と同じ内容を指す crit のリンクをリンク済みとする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/71

## [2026.1018.0](https://github.com/usadamasa/japanese-writer/compare/2026.1017.1...2026.1018.0) - 2026-10-18

- setup.sh に書き込みを伴わない点検モード --check を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/69

## [2026.1017.1](https://github.com/usadamasa/japanese-writer/compare/2026.1017.0...2026.1017.1) - 2026-10-17

- feat(textlint): 他 skill の節名を指す参照を prh-prose で拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/62
- fix(writing-gate): gate の指摘をセッション中に書いた行へ絞る by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/64
- fix(writing-gate): 同じ指摘を 1 回だけ出し、gate-off でセッション単位に止める by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/66

## [2026.1017.0](https://github.com/usadamasa/japanese-writer/compare/2026.1011.0...2026.1017.0) - 2026-10-17

- writing-gate: 本文に書いた実測日の注記を検出する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/51
- ci: GitHub Actions の固定を pinact から gh-actions-lock へ移行する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/56
- ci: gh-actions-lock を v0.2.0 へ上げ、ci-status-check の形を揃える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/57
- Crit レビューの言い回し指摘を prh / writing-gate のルールへ登録する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/58
- 開発ツールの管理を aqua から nix の devShell へ移す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/60
- feat(textlint): foreground の直訳「前景」を prh-prose で拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/61

## [2026.1011.0](https://github.com/usadamasa/japanese-writer/compare/2026.1010.1...2026.1011.0) - 2026-10-11

- writing-gate: inline-enumeration で括弧内の読点区切りの列挙を拾う by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/49

## [2026.1010.1](https://github.com/usadamasa/japanese-writer/compare/2026.1010.0...2026.1010.1) - 2026-10-10

- chore(aqua): golangci-lint を v2.14.0 に上げる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/46
- proofread: Tier 2 の適用条件に意味の保持と情報の不増補を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/45
- docs: md の句読点を全角に揃える by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/48

## [2026.1010.0](https://github.com/usadamasa/japanese-writer/compare/2026.1004.0...2026.1010.0) - 2026-10-10

- prh: 「正本」禁止ルールの助詞カバレッジを広げる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/42
- 文書の立場 (勧め・決まり・説明) で文末を揃える規範を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/44

## [2026.1004.0](https://github.com/usadamasa/japanese-writer/compare/2026.0930.0...2026.1004.0) - 2026-10-04

- proofread の textlint を毎回実行し、Tier 1 を報告から外す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/27
- docs: 参考にした外部の資料を ACKNOWLEDGMENTS.md にまとめる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/29
- prh-prose に比喩動詞と前置きのフィラーの検出を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/36
- writing-gate: 太字として表示されない ** を bold-not-rendered で検出する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/38
- fix(textlint-check)!: 句読点を全角へ揃え、文長の誤検出を直す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/41

## [2026.0930.0](https://github.com/usadamasa/japanese-writer/compare/2026.0929.0...2026.0930.0) - 2026-09-30

- prh-prose.yml に「射程」の検出ルールを追加 by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/25

## [2026.0929.0](https://github.com/usadamasa/japanese-writer/compare/2026.0928.0...2026.0929.0) - 2026-09-29

- prh: crit レビューで直された言い回しをルール化する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/23

## [2026.0928.0](https://github.com/usadamasa/japanese-writer/compare/2026.0927.0...2026.0928.0) - 2026-09-28

- 見出しの動詞終止形を検出する writing-gate ルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/20
- docs(japanese-tech-writing): 技術的識別子は原語のまま書く規範を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/22

## [2026.0927.0](https://github.com/usadamasa/japanese-writer/compare/2026.0926.07...2026.0927.0) - 2026-09-27

- feat(release): 版の更新を tagpr に任せる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/17

## [2026.0926.07](https://github.com/usadamasa/japanese-writer/commits/2026.0926.07) - 2026-09-26

- 名前の解決を「届く」で書く文を検出する prh ルールを足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/2
- 日本語の執筆・校正を支援する Claude Code plugin を収録する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/1
- ci: GitHub Actions で Go・plugin・schema・シェルの検証を回す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/3
- prh: 動く/動かないの曖昧さを検出し、別セッション引き継ぎを案内する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/4
- crit approve 後 prompt を writing-feedback skill の規範に合わせる by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/5
- fix(proofread): Tier 2 を問い合わせずに適用して報告する流れにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/7
- feat(setup): 利用者向けの setup skill を追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/8
- marketplace の定義を agents-marketplace へ移す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/9
- prh: 「焼く」をイメージ・バイナリへの格納の比喩に使わないルールを追加する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/6
- 版を calver にし、writing-gate を data ディレクトリへ自動ビルドする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/11
- 曖昧な動詞のprhルールに「引かれる」「起きているか」を足す by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/13
- claude-config crit の言い回し指摘を writing-feedback ルールへ登録する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/14
- feat(prepare-data): textlint-run.sh を CLAUDE_PLUGIN_DATA へ複製する by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/15
- fix(textlint-run): fix パスの空 stdout を JSON 妥当と誤判定しないようにする by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/12
- feat(textlint-run): plugin の bin/ へ移して bare name で呼ぶ by @usadamasa in https://github.com/usadamasa/japanese-writer/pull/16
