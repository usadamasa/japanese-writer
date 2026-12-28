---
name: textlint-check
description: >-
  docs 系リポジトリやノートの .md を編集した後、文面を出力する直前に、textlint で markdown を機械点検するときに使う。
  Slack 短文には適用しない。
---

# textlint-check

markdown を textlint で機械点検し、表記ゆれだけ autofix を適用したうえで残った指摘を返すスキル。

[[japanese-tech-writing]] の規範のうち、 機械検出可能な項目を textlint preset と prh ルールで検出する。

実行には `Bash` が要る。 `Bash` を持たない subagent からは呼べない。
[[proofread]] では親コンテキストが本スキルを実行し、結果 JSON のパスを proofreader subagent へ渡す。

## 入力

呼び出し側から以下を受け取る。

| 入力形態 | 必須 | 説明 |
|---------|------|------|
| `file_path` | A or B | 点検対象の `.md` ファイル絶対パス。autofix も同ファイルに対して行う |
| `text` | A or B | 点検対象のテキスト本体。ファイル化はスキル内で行う |
| `config_root` | 任意 | `.textlintrc.json` を置いてあるディレクトリ。未指定なら同梱の `configs/base.textlintrc.json` |
| `tmp_dir` | 任意 | 結果 JSON と一時ファイルの置き場。未指定なら `${config_root:-.}/tmp` |

文書の種類ごとにルールを切り替えたい場合、どの `.textlintrc.json` を使うかは呼び出し元が
`config_root` で指定する。本スキルは文書の種類 (medium) の語彙を持たない。

## 出力

呼び出し元に以下を返す。

```json
{
  "lint_result_path": "/abs/path/to/tmp/textlint-result.json",
  "applied_fixes": 3,
  "remaining_issues": 2,
  "revised_text": "(text 入力の場合のみ)"
}
```

`lint_result_path` が指す JSON の中身:

```json
{
  "applied_fixes": [
    {
      "filePath": "/abs/path/to/doc.md",
      "ruleId": "prh",
      "line": 3,
      "column": 11,
      "message": "e.g.  => 例えば"
    }
  ],
  "remaining_issues": [
    {
      "filePath": "/abs/path/to/doc.md",
      "ruleId": "ja-technical-writing/sentence-length",
      "severity": 2,
      "line": 12,
      "column": 5,
      "message": "Line 12 sentence length(135) exceeds the maximum sentence length of 120."
    }
  ]
}
```

`applied_fixes` は既にファイルへ書き込み済みの修正。`remaining_issues` は autofix で消えなかった指摘で、
**修正後のファイルに対する行番号**を持つ。呼び出し元はそのまま該当行を参照できる。

呼び出し元へは件数だけを返し、明細は `lint_result_path` から読ませる。指摘が多い md でも
呼び出し元のコンテキストに全文が載らない。

## config の解決

`config_root` を指定したときは `${config_root}/.textlintrc.json` を使う。未指定なら
本スキル同梱の `${CLAUDE_SKILL_DIR}/configs/base.textlintrc.json` を使う。

どちらの場合も、textlint CLI の `--config` に絶対パスで渡す。cwd からの暗黙解決には頼らない。
prh の `rulePaths` は `.textlintrc.json` の置き場所からの相対パスで解決されるため、
`config_root` を持ち出すときは prh ルールセットの相対パスが通ることを確認する。

### autofix と検出で config を分ける

lint config の隣に `fix.textlintrc.json` があれば、`textlint-run.sh` は autofix pass だけを
その config で実行する。同梱の config はこの形になっており、autofix が触るのは表記ゆれだけになる。

語だけを置き換えると、同じ問題が形を変えて残る。英文略号を和訳語に差し替えても読点と
語順は英語のままで、「あなた」を「読者」に替えても主語の立て方は変わらない。そのため意味に
関わる指摘は autofix せず、検出だけして文ごと書き直させる。

`config_root` に `fix.textlintrc.json` を置いていないリポジトリでは、従来どおり lint と
同じ config で autofix する。分けたいリポジトリだけが 2 枚目を置けばよい。

## ワークフロー

### Step 1: 一時ファイルの配置 (text 入力時のみ)

`tmp_dir` (未指定なら `${config_root:-.}/tmp`) に一時ファイルを作る。

```bash
mkdir -p "$tmp_dir"
TMP_MD=$(mktemp "${tmp_dir}/textlint-XXXXXX.md")
```

テキスト本体は `Write` ツールで `$TMP_MD` へ書く。シェル引数に通すと、markdown 中の
バッククォートや `$` が展開されて壊れる。

### Step 2: textlint を実行する

```bash
~/.claude/plugins/data/japanese-writer-usadamasa/bin/textlint-run.sh \
  --config "$config" \
  --output "${tmp_dir}/textlint-result.json" \
  "$target_file"
```

`textlint-run.sh` は SessionStart hook が data の `bin/` へ置く。sandbox の `excludedCommands` と字面を
合わせるため、`~/.claude/plugins/data/japanese-writer-usadamasa/bin/textlint-run.sh` をこのまま書く。
クォート・`$HOME` への展開・`&&` での連結は付けない。

`$config` は「config の解決」節のとおり決める。`$target_file` は `file_path` 入力ならそのパス、
`text` 入力なら Step 1 の `$TMP_MD`。いずれも絶対パスで渡す。

スクリプトは autofix を適用してから再 lint し、両方の結果を `--output` の JSON にまとめる。
stdout には `applied_fixes=N remaining_issues=M output=PATH` のサマリ 1 行だけが出る。

このスクリプトは textlint を `npx` 経由で起動し、ルールパッケージも `--package` で明示的に渡す。
対象リポジトリに textlint が入っていなくても同じルールで点検できる。

### Step 3: 結果を呼び出し元に返す

stdout のサマリから件数を読み、`lint_result_path` とあわせて返す。

`text` 入力の場合は `Read` で `$TMP_MD` を読んで `revised_text` に載せ、読み終えたら
`rm "$TMP_MD"` で削除する (Step 1 で本スキルが作ったファイルだけを消す)。`lint_result_path` の JSON は
呼び出し元が読み終えるまで残す。

## 失敗時

`textlint-run.sh` が非 0 で終了したら、呼び出し元はそこで**エラー終了する**。
機械点検を欠いたまま添削を完了扱いにしない。

スクリプトが非 0 を返すのは次のときで、いずれも textlint の指摘とは無関係な前提条件の不足である。
指摘が残っただけなら終了コードは 0 になる。

| 終了理由 | 直し方 |
|---------|--------|
| `npx` / `jq` が無い | Node.js と jq を入れる |
| config が無い / 絶対パスでない | `config_root` を見直す |
| 点検対象が無い / 絶対パスでない | `file_path` を見直す |
| 出力先ディレクトリが無い | `tmp_dir` を作ってから呼ぶ |
| textlint が JSON を返さない | stderr に textlint の出力がそのまま出る。多くは config の rule 解決失敗 |
| stdout が空 (EACCES など) | `textlint-run.sh` の呼び出しがクォート・`$HOME` への展開・`&&` 連結のいずれかで sandbox の `excludedCommands` に当たらず、sandbox 内で動いた。呼び出しを Step 2 の字面に戻す |
| `textlint-run.sh` が無い (exit 127, `No such file or directory`) | SessionStart hook が data の `bin/` へ置けていない。setup skill で準備し直す |

## 同梱する config

| ファイル | 用途 |
|---------|------|
| `configs/base.textlintrc.json` | lint pass の config。ai-writing preset + ja-technical-writing preset + prh 両方 |
| `configs/fix.textlintrc.json` | autofix pass の config。表記ゆれのルールと `prh-notation.yml` だけ |
| `configs/prh-notation.yml` | 表記ゆれ ([[japanese-tech-writing]] Phase 2.7)。autofix する |
| `configs/prh-prose.yml` | 語・句レベルの NG 表現。検出のみ |
| `configs/rules/` | markdown の構造を見る自作の textlint ルール (行き先の分からないリンクテキスト)。検出のみ |

`base.textlintrc.json` の prh `rulePaths` は同じディレクトリの 2 つの yml を指す。
テンプレートをリポジトリへ持ち出すときは、prh ルールセットも一緒に置くか、`rulePaths` を
実体への相対パスへ書き換える。

`textlint-run.sh` は、lint config の隣に `rules/` があれば lint pass へ `--rulesdir` で渡す。
この中のルールは config に書かなくても有効になる。自作のルールも使うなら、`rules/` ごと持ち出す。

`no-ai-list-formatting` は `disableBoldListItems: true` で太字リストアイテムの検査だけを切って
ある。このルールはリストアイテムの「強調 + コロン」(`- **用語**: 説明`) を機械的な印象として
指摘するが、この形は [[japanese-tech-writing]] Phase 2.1 が用語定義の書き方として
指示している。絵文字リストアイテムなど同ルールの他の検査は残す。

`prh-prose.yml` へのルール追加は [[writing-feedback]] が行う。NG パターンと良い書き換え例を
対で登録する。禁止だけを並べると、回りくどい言い換えを生む。

`textlint-run.sh` が `npx --package` で渡すルールパッケージと、config が参照する rule は
対応している必要がある。config に別の rule を足すときはスクリプトの `TEXTLINT_PACKAGES` にも足す。

## 句読点は全角

句読点は常に全角の「。、」を使う。半角の `｡` `､` は `prh-notation.yml` が全角へ autofix する。
`ja-no-mixed-period` の `periodMark` も `"。"` で、文末が句点以外で終わる文を検出する。

半角の句点は、文を単位に数えるルールが文の区切りとして扱わない。
`sentence-length` は区切り文字を option で受けず、段落の終わりまでを 1 文として長さを測る。
`no-doubled-joshi` も既定では句点をまたいだ助詞を重複に数える。
autofix が先に全角へ揃えるため、lint pass は文ごとに数える。
この組み合わせは `tests/textlint-config.bats` が実物の textlint で確かめる。

新しい prh ルールは、置換先が文脈によらず一意に決まるなら `prh-notation.yml`、そうでなければ
`prh-prose.yml` へ足す。

## 注意事項

- `config_root` の `.textlintrc.json` を編集すると、その配下の全 `.md` の lint に影響する。変更前に影響範囲を確認する。
- autofix は対象ファイルをその場で書き換える。未コミットの変更を失いたくないなら、呼ぶ前に commit するか `git stash` する。
- Slack 短文は textlint の対象外。呼び出し自体を行わない。

## 出典

- `configs/prh-prose.yml` の比喩動詞・前置きのフィラー・文末のラベル・定型の結びの検出は、
  nanaism の yomiyasu <https://github.com/nanaism/yomiyasu> の `scripts/yomiyasu_lint.py` と
  `references/slop-catalog.md` から一部を採り入れた。検出する表現の選び方と、喩えの形を作る語を伴うものだけを
  拾う絞り方は原典に従う。パターンは全角・半角どちらの句読点も受ける形と、である体に合わせて書き直し、指摘の文面は検出語の置換ではなく
  文ごとの書き直しを求める形にした。原典の語彙リスト・減点スコア・太字と箇条書きの比率は採っていない。
  英語の術語の直訳語 (枝・版・罫・台本・根因・背景実行・基準線・飛行中・偽緑・PR の題) は、v3.0.0 の
  calque の型 4・5 から選んだ。同じ文に git や CSS の語があるときだけ拾う絞り方も原典に従う。
  型 4・5 のうち段・門・印・頭・生成器・検査器・時間窓は採っていない。
  - Copyright (c) 2026 nanaism。MIT License <https://github.com/nanaism/yomiyasu/blob/main/LICENSE>
- 直訳語のルールの語は、heguro の gist「Claude の日本語の直訳語と yomiyasu」
  <https://gist.github.com/heguro/8fa8e1d2658f514ecb61015f2c53fce7> の案 1 が挙げた語を、yomiyasu を経て採り入れた。
  語の選び方だけを参考にし、本文は転記していない。
  - ライセンスの表記なし
- `configs/prh-prose.yml` の語彙ルールの一部は、p1ass の
  textlint-rule-preset-ai-words-ja <https://github.com/p1ass/textlint-rule-preset-ai-words-ja> の
  内蔵辞書 (v1.2.1) を候補リストとして選んだ。比喩の用法だけを拾うために語の前後を絞る方針は原典に従う。
  形態素解析による照合と「別の表現に言い換えられないか検討してください」という指摘の文面は採らず、
  語ごとに正規表現で比喩の形を絞り、書き換えの方向を示す文面にした。技術用語として普通に使う語は
  採っていない。解説記事は
  <https://blog.p1ass.com/posts/textlint-rule-preset-ai-words-ja/> にある。
  - MIT License <https://github.com/p1ass/textlint-rule-preset-ai-words-ja/blob/main/LICENSE>
