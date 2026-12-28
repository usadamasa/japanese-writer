## 背景

GitHub Actions の workflow lockfile が public preview になった (https://github.blog/changelog/2026-10-14-github-actions-workflow-lockfiles-in-public-preview/)｡
action の固定を pinact の SHA pin から `gh actions-lock` (`.github/workflows/actions.lock`) へ移す｡
手順は agents-config の skill `using-gh-actions-lock` にあり､agents-config は移行済み (dabb06f)｡

## やること

- [ ] `.github/workflows/*.yaml` の `uses: owner/repo@<sha>  # vX` を `uses: owner/repo@vX` に戻す (ci.yaml / tagpr.yaml)
- [ ] `gh actions-lock` を実行して `actions.lock` を生成し､lockfile の `commit` が消した SHA と一致することを確かめる
- [ ] ci.yaml の `pinact` job を `actions-lock` job (`gh extension install github/gh-actions-lock --pin <tag>` + `gh actions-lock --verify`) に置き換え､`ci-status-check` の `needs` も直す
- [ ] `aqua.yaml` から `suzuki-shunsuke/pinact` を外し､`.pinact.yaml` を削除する
- [ ] README.md の「aqua」の行 (task・golangci-lint・shellcheck・pinact・jv) から pinact を外す
- [ ] `pinact` を grep して残りが無いことを確かめる
- [ ] `gh actions-lock --no-fix --json=valid,findings` で findings が空になることを確かめる

## 補足

- pinact の `min_age: 7` に相当する機能は gh-actions-lock に無い｡必要なら Dependabot の `cooldown` で代替する
- 拡張の最新リリースは v0.2.0 (agents-config の CI は v0.1.6 を pin している)

## 経緯

Claude Code のクラウドセッションで着手したが､sandbox から GitHub API (公開 action リポジトリの参照) に届かず `gh actions-lock` で lockfile を生成できなかったため､issue として残す｡
