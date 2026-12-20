# 失敗時挙動マトリクス

proofreader subagent や周辺ツールが失敗した時の挙動を定義する。

## F1: textlint を実行できない

検出: 親が Step 0 で `textlint-check` を invoke したとき、 `textlint-run.sh` が非 0 で終了。
npx / jq の不在、 config の不在、 config が参照する rule の解決失敗などが該当する。

親動作: proofread skill 全体を error 返却で終了。 subagent は dispatch しない。 md ファイルは無変更。

表示: `✗ proofread 動作不能 (textlint を実行できない)。 md ファイルは無変更。 原因: {stderr の要約}`

ユーザー指示: `textlint-check` の 「失敗時」 節の表に従って前提条件を直してから再実行する。

機械点検を欠いたまま添削を完了扱いにしない。 「textlint が動かないのに添削が通った」 状態は、
規範チェックだけ通った md を clean と誤認させる。

subagent 側: 親が先に落ちるので通常は届かない。 `lint_result_path` を渡されたのに `Read` が失敗した
場合だけ、 `failures` に `{"skill": "textlint-check", "reason": "lint_result_path を読めなかった"}` を
追加して続行する。

## F2: Skill 読み込み失敗

検出: subagent が `Skill` ツールで `japanese-tech-writing` 等を読めなかった (symlink 切れ等)。

subagent 動作: 該当 step を skip し `failures` に記録して続行。

親動作: F1 と同様に Stage 1 の報告冒頭で警告。

ユーザー指示: 該当 skill が読める状態に戻す (plugin なら再インストール、`style_check` / `domain_check` で
差し込んだ skill なら、その skill のデプロイ先を確かめる)。

## F3: subagent dispatch 失敗

検出: 親が Agent ツールで proofreader dispatch 時に transient エラー、 quota 制限。

親動作: 失敗の種類で決める。

| 失敗の種類 | 次の動作 |
| ---- | ---- |
| transient エラー (接続の切断、サーバー側の一時的な障害) | 同じ引数で dispatch し直す。それも失敗したら、エラーの種類によらず下の行に従う |
| quota 制限、待たずに dispatch し直しても解消しないエラー | dispatch し直さず、proofread skill 全体を error 返却で終了 |

表示: `✗ proofread 動作不能 (subagent dispatch 失敗: {エラーの要約})。 この dispatch による md ファイルの変更は無く、適用済みの修正は残っている。 再実行するか skip するか指示してください`

ユーザー指示: 再実行 or skip。

## F4: Edit 失敗 (Tier 1 apply 中)

検出: subagent が Step 6 で Edit 呼び出し時に失敗 (ファイル変更済み、 権限エラー等)。

subagent 動作: 失敗位置以降の Tier 1 を停止。 return JSON に以下追加:

```json
{
  "tier1_applied_count": N-1,
  "tier1_failed_at": {"id": "1-N", "reason": "..."},
  "tier1_pending": [
    {"id": "1-N", "rule": "...", "lines": [...]},
    {"id": "1-N+1", "rule": "...", "lines": [...]}
  ]
}
```

親動作: Stage 1 の報告に `⚠ Tier 1 の {N-1} 件まで apply 済 。 以降は停止 (理由: ...)。 未適用分は Tier 2 として扱う` と表示し、 `tier1_pending` を Tier 2 リストに編入 (ID は `2-X` として振り直し) して親が適用する。 親でも Edit が失敗した ID は「Tier 2 未適用」に理由付きで載せる。

## 横断ルール

- subagent の Edit は Step 6 でだけ呼ぶ (`agents/proofreader.md` の「制約」節)
- 前提条件の不足 (F1) は dispatch 前にエラー終了する。 対象の md へ触る前に止めるので、 部分的に添削された状態を作らない
- dispatch 後の失敗 (F2) は該当 step を skip し、subagent は他の step を続けて実行する。 既にファイルへ手を入れた後なので、 途中で止めるより結果を返すほうが復旧しやすい
- F4 で部分 apply 済みになった場合、 「未 apply 分を Tier 2 化して親が適用する」 がデフォルトリカバリ
