# medium × 統合 skill 適用マトリクス

| medium | 通読 | textlint-check | japanese-tech-writing | style_check (指定時) | sanitize-artifacts |
|--------|:--:|:--:|:--:|:--:|:--:|
| `wiki` | ✓ | ✓ | ✓ | ✓ | ✓ |
| `note` | ✓ | ✓ | △ (緩め)<sup>1</sup> | ✓ | ✓ |
| `docs` | ✓ | ✓ | ✓ | ✗ | ✓ |
| `short-draft` | ✓ | ✓ | ✗ <sup>2</sup> | ✗ | ✓ <sup>3</sup> |

通読は、本文を 1 文ずつ推敲して読み手が止まる文を直す観点で、手順は `agents/proofreader.md` の Step 1 にある。文を単位に見るので、
構造の規範を緩める `note` と、文章規範を読み込まない `short-draft` でも行い、Tier 2 も出す。

`style_check` 列は `proofread` の `style_check` 引数で文体 skill が差し込まれたときだけ適用する。未指定なら
全 medium で skip し、 `skipped` に記録する。

<sup>1</sup> note では japanese-tech-writing の Tier 2 提案 (段落分割等の構造変更提案) を抑制し、 Tier 3 警告のみ出力。 「思考のスケッチ段階」 を尊重するため。 誤字と表記の直しは構造に触れないので Tier 2 で出す。

<sup>2</sup> short-draft は短文中心 (タスク本文・チケット説明) 。 パラグラフライティング規範は適用対象外。

<sup>3</sup> sanitize-artifacts は全 medium で適用する。 制作過程の漏出は文書の長さや格式ではなく制作の経緯で決まり、 短い下書きにも起こるため。 議事録・対話ログは会話の記録そのものが成果物なので、 本文がそれと判断できるときは skip して `skipped` に記録する。

## domain_check の適用判定

`domain_check` が指定されていれば適用し、未指定なら skip して `skipped` に記録する。

「本文にどの語が出たらそのドメインのチェックを適用するか」 という内容ベースの判定条件は
`domain_check.tiering_ref` が持つ。本マトリクスは medium では on/off しない。

## textlint-check への引き渡し

textlint-check を呼ぶのは親コンテキストで、proofreader subagent ではない (subagent は `Bash` を持たない)。
親は `config_root` / `tmp_dir` をそのまま textlint-check へ渡し、返ってきた `lint_result_path` だけを
subagent へ引き渡す。

textlint-check は medium の語彙を持たず、どの `.textlintrc.json` を使うかは `config_root` だけで決まる。
`config_root` 未指定のときは textlint-check 同梱の `configs/base.textlintrc.json` が使われる。

上の表の textlint-check 列は、親が Step 0 で機械点検を実行するかどうかを示す。どの medium でも実行する。
