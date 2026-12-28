# proofread の測定

proofread の効果と費用を測り、素の Claude と数行の指示を相手に比べる ([#119](https://github.com/usadamasa/japanese-writer/issues/119))。
結果は、規範を削る [#124](https://github.com/usadamasa/japanese-writer/issues/124) の判断に使う。
モデルを呼ぶので CI では動かさず、手元の Mac で実行する。

## 比べる 3 つ

依頼文は `prompts/revise.txt` で揃える。モデルは Opus 5.6、effort は high。

| 呼び名 | 足すもの |
| ---- | ---- |
| A: 素の Claude | なし |
| B: 数行の指示 | `prompts/brief.txt` |
| C: proofread | この作業ツリーの plugin と `prompts/proofread.txt` |

3 つとも、個人の設定・グローバルの CLAUDE.md・MCP・入れてある plugin は読ませない。
C の出力は、Tier 2 まで適用したファイルにする。Tier 3 は件数だけを残す。

## 測る値

| 値 | 測り方 |
| ---- | ---- |
| 意味の変化 | 判定役が原文と出力を見比べ、変わった箇所を挙げる |
| 読みやすさ | 判定役が A と C、B と C を 1 対 1 で比べる。並び順を入れ替えて 2 回聞き、答えが割れたら引き分けにする |
| 費用とターン数 | `claude -p` の `total_cost_usd` と `num_turns` |
| 直した量 | 原文の行のうち、変わった行の割合。合否には使わず、意味の指摘が少ないのが直していないためかを見る |
| 残った禁止語 | textlint の prh ルールの指摘を数える。`manifest.json` の `keep_words` は、引用のように直さないのが正しい数で、下書きごとに引く |
| 規範ごとの検出数 | proofreader が返す JSON の分類ごとに数える |

判定役は Fable 5.2 (`claude-fable-5-2`)。推敲する Opus 5.6 とは別のモデルだが、同じ Claude なので、Claude らしい文を好む偏りは残りうる。
判定役には道具と個人の設定を使わせず、空のディレクトリで動かす。
判定役に渡す前に、半角の句読点を全角へ揃える。textlint の autofix が全角へ直すので、揃えないと字種だけで C だと見分けがつく。

## 合格の条件

測り始めたら変えない。2 回の合計で判定し、届かなかった条件も結果に残す。

| 項目 | 条件 | 届かなかったとき |
| ---- | ---- | ---- |
| 判定役 | 意味を変えた 15 組のうち 12 組以上を見つけ、変えていない 5 組での誤検出が 1 組以下 | `prompts/judge-meaning.txt` を直してから測る |
| 意味の変化 | C の指摘が A の半分以下で、重い指摘が 1 件以下 | 規範を削る前に、意味を変えた修正の原因を直す |
| 読みやすさ | A にも B にも、引き分けを 0.5 勝として勝率 5 割以上 | #124 で、読みやすさに結び付かない規範を削る |
| 費用 | C が A の 3 倍以下 | #124 で、読み込む指示文を減らす |
| 残った禁止語 | `keep_words` を引いた数が、原文の 2 割以下 | 残った語を見て、ルールか直し方を直す |

重い指摘は、うさださんが確かめて意味の変化と認めたものを数える。`report.md` の合否は確かめる前の件数による。

## 下書き

`corpus/` に置いた文書を使う。一覧と medium は `corpus/manifest.json` にある。

- `issue-*`: このリポジトリの issue 本文のうち、textlint の指摘が残っていた 6 本。生成元を示す署名の行だけを除いた
- `gen-*`: `memos/` のメモから、plugin を読ませない Claude に書かせた 6 本。メモの中身は架空
- `words-*`: 「正本」などの禁止語を、ふだんの書き方で混ぜて書いた 3 本。中身は架空。直してはいけない引用と、本来の意味の「床」も混ぜた

リポジトリは公開なので、公開してよい文章だけを置く。

## 実行

前提は、claude にログインしていることと、入れてある japanese-writer がこの作業ツリーと同じ `textlint-run.sh` を持つこと。
proofread を直しながら試すときは、直すのに使った下書きを避けて `--drafts issue-32,gen-adr pilot` のように選び、`--out` で置き場を分ける。
結果は `tmp/proofread-eval/` に残り、途中で止めても続きから再開する。

```sh
task eval -- draft   # gen-* の下書きを書かせる。できたファイルはコミットする
task eval -- check   # 判定役を確かめる
task eval -- pilot   # 2 本で試し、全体の費用を見積もる
task eval -- run     # 全部の下書きを 2 回ずつ測り、集計する
```

軽い版の polish は `--skill polish` で C に置く。推敲の済んだ 2 つの出力は、`compare` で直接比べる。

```sh
task eval -- --skill polish --out tmp/light pilot
task eval -- --out tmp/light-vs-now compare tmp/light:C tmp/now:C
task eval -- --out tmp/light words   # 残った禁止語を数える
```

推敲と判定は、`--only revise` と `--only judge` で分けて動かせる。

費用の合計が 80 ドルに達すると、新しい呼び出しを始めない。上限は `--limit` で変える (`task eval -- --limit 100 run`)。
途中で plugin・下書き・プロンプトが変わると、違う版の結果が混ざるので止まる。

終わったら、次を人が確かめる。

- `report.md` の「C の重い指摘」が、本当に意味の変化か
- `blind/` の 6 組のうち、どちらが読みやすいか。どちらが proofread かは `blind/answers.txt` にある
