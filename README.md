# japanese-writer

日本語の技術文書を書く・校正するための Claude Code plugin。
書くときは構成の規範 (japanese-tech-writing) が導き、書き上げた文書は textlint と 1 回の推敲で読みやすくする (polish)。
論証の不足や制作過程の漏出まで警告してほしいときは、subagent が網羅的に点検する (proofread)。
受けた指摘はルールへ移し (writing-feedback)、セッションを閉じるときに Stop hook の writing-gate が点検する。
Product Brief (解決策を決める前に、なぜその問題に取り組むかを書く文書) を書くときは、
構成の規範に Brief の項目の型と点検の観点を足す (writing-product-briefs)。

## インストール

前提は Node.js (`npx`)、`jq`、Go。install の後に利用者が実行するコマンドは無い。

writing-gate は、セッションの開始時に GitHub の Release からビルド済みのバイナリを取る。
取った物は、plugin と一緒に配る `release-binaries.sha256` と sha256 が合うときだけ使う。
取れないとき、合わないとき、配っていない OS と CPU の組み合わせのときは、手元の Go でビルドする。

構成と開発の手順は [.claude/CLAUDE.md](.claude/CLAUDE.md) にある。

## ライセンス

MIT
