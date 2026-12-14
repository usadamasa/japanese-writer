{{if eq .total_count 0}}Review approved with no comments — no changes requested.{{else}}Review approved. All comments are resolved.{{end}}
{{if gt .total_count 0}}
## 言い回しの指摘をルールへ移す

このレビューで付いたコメントの全件 (返信を含む):

{{.comments_json}}

まず `writing-feedback` skill が指すルールファイル (prh のルールセットと writing-gate の
`rules.json`) を置いているリポジトリを確認する。

- 今の cwd と同じリポジトリなら、この節の作業を自分で行うか subagent に任せるかを選ぶ。
  subagent に任せると、ルール化の結果を待たずに次節の commit と PR へ進め、コメント全件と
  ルールファイルの読み込みでこのセッションのコンテキストを使わずに済む。コメントが少なく
  該当がすぐ判断できるなら、自分で行う方が早い。自分で行うときは、ルールの編集がレビュー対象の
  commit に混ざらないよう、次節を終えてからこの節の作業に戻る。
- 今の cwd と違うリポジトリなら、そのリポジトリを cwd にした別セッションへこの節の作業を
  引き継ぐ (別のセッションへ作業を引き継ぐ手順の skill に従う)。送信後は結果を待たずに
  次節へ進む。worktree での代用と `git -C` / `cd` での代用はしない。

誰が行う場合も、作業の中身は次のとおり。subagent や別セッションへ渡すときは、これを指示に含める。

- 上のコメント全件を対象にする。渡すときは加工せずにそのまま渡す。
- 人間が読む文 (文書、コードコメント、ログやエラーのメッセージなど) への指摘を拾う。
  語や句の言い回しへの指摘と、文書の構成・論証・読み手の前提への指摘の両方が対象。
  コードの命名・設計・事実誤りへの指摘は対象外。該当が無ければ何もせずに終える。
- 該当があれば `japanese-writer:writing-feedback` skill を invoke して、指摘ごとに登録の要否と置き場を判定する。
  crit のコメントは「言い回しを直された」に当たるので、その文書に固有の言い換え
  (固有名やその場の文脈に依存するもの) を除いて登録する。
  NG パターンと書き換え例の対は、コメント本文 (`body`) と返信 (`replies[].body`) から取る。
  構成・論証・文脈の指摘はルールにせず、同 skill の手順で inbox へ書く。
- ルールを編集したときだけ、ブランチを切って commit し、Draft PR まで作る。inbox へ書いただけなら commit しない。
{{end}}
## Approve 後の手順

レビューが通ったので、変更を commit して Draft PR まで用意する。以下を順に実行する。

Draft 解除とマージはここでは行わない。ユーザーの明示的な指示があるときだけ実行する。

ブランチ名・commit メッセージ・PR のタイトルと本文の書式は、そのリポジトリとユーザーの指示ファイル
(CLAUDE.md、AGENTS.md など) に決まりがあればそれに従う。以下の書式は、決まりが無いときの既定になる。

### 1. 作業ブランチの用意

```bash
git status --short
git rev-parse --abbrev-ref HEAD
```

現在地と変更の有無で次の行動を振り分ける。

| 現在地 | 変更 | 対応 |
| --- | --- | --- |
| `main` / `master` | 未コミットの変更あり | ブランチを切って commit する |
| `main` / `master` | 変更なし | 「統合対象なし」と報告して終了する |
| フィーチャーブランチ | 未コミットの変更あり | そのまま commit する |
| フィーチャーブランチ | 変更なし かつ base との差分が 0 commit | 「統合対象なし」と報告して終了する |

```bash
git switch -c '<type>/<summary>'   # main / master に居るときだけ
git add -A
git commit -m '<type>(<scope>): <summary>'
```

- ブランチ名と commit メッセージは diff から生成する。ユーザーに確認しない
- 既定のブランチ名は `<type>/<kebab-case-summary>`、commit メッセージは Conventional Commits 形式で、どちらも type を揃える
- `git add -A` はレビュー対象外の変更まで拾う。`git status --short` の内容が意図した差分だけか確認してから実行する

### 2. PR の有無を確認

```bash
gh pr view --json number,state,isDraft,mergeable,mergeStateStatus,url
```

PR が無ければ 3、あれば 4 へ。

### 3. PR が無い場合: Draft PR を作る

```bash
git push -u origin HEAD
gh pr create --draft --assignee @me --title '<title>' --body '<body>'
```

既定の title は 70 文字未満、body は Summary と Test plan の 2 節。
作成した URL を報告して終了する。

### 4. PR がある場合: push して状態を報告する

```bash
git push
gh pr checks
```

PR の URL と checks の結果を報告して終了する。

| 状態 | 報告内容 |
| --- | --- |
| checks 全 pass (`no checks reported` も pass 扱い) | マージ可能であることを伝える |
| checks が pending | 残っている check 名 |
| checks が失敗 | 失敗した check のログ要約 |
| `mergeable: CONFLICTING` | コンフリクトしているファイル |

Draft 解除 (`gh pr ready`) とマージ (`gh pr merge`) は、ユーザーがそう指示したときだけ実行する。
