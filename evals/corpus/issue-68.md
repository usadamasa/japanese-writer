## 背景

claude-config の `updating-own-plugins` skill で自作 plugin の更新と配線の確認を回し、japanese-writer では
`japanese-writer:setup` を呼んだ。setup skill の Step 1 (`scripts/setup.sh`) は、前提コマンドの確認の直後に
data ディレクトリへ `touch .write-probe` を打つので、sandbox 内の Claude Code の Bash では必ず
`へ書き込めません` で止まり、`!` を前置きした 1 行を利用者に渡して終わる。

実際には writing-gate は SessionStart hook が同日にビルド済みで、何も直すものは無かった。
それでも setup は「未完了」としてしか終われず、利用者が sandbox の外で打ち直すまで「配線が済んでいる」と
確かめる手段が無い。`updating-own-plugins` 側では、sandbox に止められた setup を読み取りで代用せず未完了として
扱う方針にした (usadamasa/agents-config#514) ので、この形だと毎回 1 行を打ってもらうことになる。

## 提案

setup.sh に、書き込みを伴わずに現状を点検して終了コードで返す形を足す。

- 例: `--check` で、前提コマンド、`${CLAUDE_PLUGIN_DATA}/bin/writing-gate` の有無とビルド元 (cksum か plugin の版) の一致、
  既知の process-leak パターンを拾えること、crit の prompt のリンク先、を読み取りだけで点検し、全部そろっていれば 0、
  欠けがあれば非 0 と欠けている項目を返す
- setup skill の Step 1 は先に `--check` を打ち、0 ならそのまま Step 3 (crit の提案) か報告へ進む。非 0 のときだけ
  書き込みを伴う今の Step 1 へ進み、sandbox に止められたら今と同じく `!` の行を渡す

これなら、hook の自動準備が済んでいる端末では setup を sandbox の中で完了にでき、`!` の行は本当に直すものがあるときだけ出る。

## 観測

```
$ CLAUDE_PLUGIN_DATA="$HOME/.claude/plugins/data/japanese-writer-usadamasa" ".../japanese-writer/2026.1017.1/scripts/setup.sh"
setup: go: ok (...)
setup: npx: ok (/opt/homebrew/bin/npx)
setup: jq: ok (/opt/homebrew/bin/jq)
touch: cannot touch '/Users/usadamasa/.claude/plugins/data/japanese-writer-usadamasa/bin/.write-probe': Operation not permitted
setup: /Users/usadamasa/.claude/plugins/data/japanese-writer-usadamasa/bin へ書き込めません｡...
$ ls -l ~/.claude/plugins/data/japanese-writer-usadamasa/bin/
-rwxr-xr-x 1 usadamasa staff 4724882 10 18 10:58 writing-gate
```
