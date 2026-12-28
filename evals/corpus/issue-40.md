## 背景

この plugin の機能は skill・agent・hook・writing-gate・textlint の設定・scripts に分かれて置かれている｡
機能ごとの説明は各 skill の SKILL.md や `writing-gate/README.md` にあるが、plugin 全体で何ができて、
それぞれがどのファイルで実装されているかを一度に見渡せる文書が無い｡

## やること

writing-gate に限らず、plugin の機能一覧と実装箇所を網羅した文書を作る｡

- 対象: `skills/` の各 skill、`agents/`、`hooks/` (SessionStart / Stop)、`writing-gate/`、
  `skills/textlint-check/configs/` (prh のルール群)、`bin/`・`scripts/`、`crit/`
- 機能ごとに、何をするか・起動の経路 (ユーザーが呼ぶ / hook が呼ぶ / skill から呼ばれる)・実装しているファイル・説明の文書へのリンクを書く
- writing-gate の `rules.json` のルールは 1 件ずつ機能として並べない｡writing-gate を 1 つの機能として書き、
  ルールの中身は `rules.json` と `writing-gate/docs/rules/` へのリンクで示す
- 機能どうしの呼び出し関係 (例: proofread → proofreader agent → textlint-check、Stop hook → writing-gate) が追えるようにする

## 決めること

- 置き場 (`docs/FEATURES.md` やトップの README の節など)
- prh のルール群の粒度｡ルール単位まで降りるか、設定ファイルへのリンクで止めるか
- 機能を足したときに一覧の更新が漏れないようにする仕組み (`writing-feedback` などの手順へ入れる、CI で突き合わせる等)
