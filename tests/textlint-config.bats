#!/usr/bin/env bats
# 同梱の textlint config のテスト
# 句読点を全角へ揃える autofix と、その後の lint が文を句点で区切って数えることを見る。
# 半角の句点は textlint のルールが文の区切りとして扱わず、段落全体を 1 文に数える (#37)。
# 2 つの config の組み合わせは mock では確かめられないため、実物の textlint を起動する。
# npx がルールパッケージを取得するのでネットワークが要る。起動は setup_file の 1 回にまとめる。
bats_require_minimum_version 1.5.0

REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"

# prh-prose の語彙ルール: 指摘文に含まれる語|検出する文|検出しない文
# 指摘文は「<一致した文字列> => <expected>\n<prh>」の形で、ルールは prh の先頭の語で見分ける。
# 検出しない文は、比喩でない用法か、prh が示す書き換え後の文を置く。
# バッククォートは inline code の fixture で、展開させない。
# shellcheck disable=SC2016
PROSE_CASES=(
  '「壊れる」|この変更で前提が壊れる。|ディスクが壊れると読み込めない。'
  '「崩す」|互換性を崩す変更は避ける。|体調を崩す。'
  '「破綻する」|この設計は破綻している。|企業の経営破綻が報じられた。'
  '「黙って捨てる」|エラーを黙って捨てる。|一意に決まる修正は黙って直す。'
  '「値を動かす」|閾値を動かして試す。|サーバーを動かして試す。'
  '「から引く」|設定ファイルから引く。|合計から 3 を引く。'
  '「原初」|原初の設計に戻る。|最初の設計に戻る。'
  '「無差別に」|無差別に削除する。|すべての一時ファイルを削除する。'
  '「正典」|この文書を正典とする。|この文書を定義元とする。'
  '「〜に配線する」|hook に配線する。|hook との配線を説明する。'
  '「太る」|コンテキストが太る。|本文が太字になる。'
  '「見張る」|ログを見張る。|進歩に目を見張る。'
  '「原料」|メモを記事の原料にする。|メモを記事の元データにする。'
  '「素通りする」|不正な値が検査を素通りする。|不正な値を検査が検出しない。'
  '「〜という構図」|A が B に依存するという構図だ。|その要素が構図に効く。'
  '「定番」|定番の構成にする。|広く使われている構成にする。'
  '「定番」|定石どおりに書く。|手順どおりに書く。'
  '「走る」|CI でテストが走る。|ロボットが自走する。'
  '「CLI 4 本」|plugin は CLI 4 本を持つ。|plugin は skill と CLI を持つ。'
  '「4 本は」|4 本は対象プロジェクトの go でビルドされる。|同時に走らせるセッションは 2〜3 本を目安にする。'
  '「4 本は」|ほかの 3 本も package のものを使う。|3 本目の引数を読む。'
  '「次の 3 つ」|外部入力は次の 8 経路に限られる。|外部入力は次の経路に限られる。'
  '「購読側は 2 つあり」|購読側は 2 つあり、dead letter はそれぞれの購読側が持つ。|dead letter はそれぞれの購読側が持つ。'
  '「購読側は 2 つあり」|理由は 2 つある。|直近の run が 22 件あり、すべて成功した。'
  '「失敗に数える」|strict で失敗に数える警告を挙げる。|strict で exit 1 になる警告を挙げる。'
  '「失敗に数える」|この差はそのまま違反として数えない。|ファイルの行数を数える。'
  '「出る条件」|出る条件を表にまとめる。|MemoryError が出るときの対処を書く。'
  'しきい値の下限を 「床」|しきい値の床は 10 とする。|しきい値の下限は 10 とする。'
  'しきい値の下限を 「床」|床を 0.8 に置く。|起床は 7 時にする。'
  'しきい値の下限を 「床」|80% を床にする。|床面積は 80 平方メートルある。'
  '「正本」 を主語や|変更は正本へ反映する。|変更は README.md へ反映する。'
  '「正本」 を主語や|まず正本に書く。|まず定義元に書く。'
  '「X が正本」 の|README.md が正本である。|内容は README.md にある。'
  '「X の正本は Y」|設定の正本に書く。|設定の定義元に書く。'
  '範囲を 「窓」|cache が作り直されるまでの窓では処理が長い。|受付までの窓口を案内する。'
  '範囲を 「窓」|半分は窓の外で起きている。|窓の外で雨が降る。'
  '範囲を 「窓」|窓の中の処理は短い。|窓の外の景色を眺める。'
  '範囲を 「窓」|直近の窓で触った commit を数える。|部屋の窓を開けて換気する。'
  '範囲を 「窓」|10 分の窓で再試行を数える。|3 階の窓口で受け付ける。'
  '範囲を 「窓」|窓をまたぐ失敗は別々に数える。|日付をまたぐ失敗は別々に数える。'
  '範囲を 「窓」|履歴の窓を周期より長くする。|HEAD から遡った直近 200 commit を数える。'
  '画面の部品を 「窓」|別の窓で開いたターミナルを閉じる。|別のウィンドウで開いたターミナルを閉じる。'
  '画面の部品を 「窓」|open は窓を閉じるまで戻らない。|open はアプリのウィンドウを閉じるまで戻らない。'
  '画面の部品を 「窓」|窓の題は作業の名前にする。|別の窓口へ問い合わせる。'
  '画面の部品を 「窓」|新しい窓が開く。|部屋の窓を開けて換気する。'
  '「〜で受ける」|最終報告はハーネスが返す経路だけで受ける。|最終報告はハーネスが自動で届ける。'
  '「〜で受ける」|結果は idle 通知の 1 本で受ける。|上司から報告を受ける。'
  '「〜で初めて分かる」|CI の exit 127 で初めて表に出る。|拡張子で絞ると旧パスを見落とす。'
  '「〜で初めて分かる」|PR の CI で初めて分かる。|初めて使うツールを入れる。'
  '名詞の 「直し」|他のセッションが同じ直しを繰り返す。|他のセッションが同じ修正を繰り返す。'
  '名詞の 「直し」|その直しは別の PR にする。|同じ書き直しを繰り返す。'
  '作業を 「流す」|lane を流す。|lane を進める。'
  '作業を 「流す」|流せる issue から選ぶ。|CI を流す。'
  '区分名の 「形」|なぜこの形にするかを書く。|なぜこう進めるかを書く。'
  '区分名の 「形」|同じ形で書く。|同じ形式で書く。'
  'テンプレートを 「枠」|次の枠で書く。|次のテンプレートで書く。'
  'テンプレートを 「枠」|その枠を埋める。|この枠線を消す。'
  '項目を 「欄」|どの欄も省かない。|箇条書きの項目はどれも省かない。'
  '項目を 「欄」|各欄を埋める。|この欄名を使う。'
  'コマンドを 「打つ」|`setup.sh` を打つ。|`setup.sh` を実行する。'
  'コマンドを 「打つ」|`/japanese-writer:gate-on` を打っていれば点検する。|`/japanese-writer:gate-on` を入力していれば点検する。'
  'コマンドを 「打つ」|repo-scan の打ち方を書く。|読点を打つ位置を決める。'
  'コマンドを 「打つ」|同じ引数で打ち直す。|先に手を打つ。'
  'コマンドを 「打つ」|setup を打った後に確かめる。|打ち合わせで決める。'
  'コマンドを 「打つ」|`task sync` を先に打ち、結果を見る。|ここで読点を打ち、文を区切る。'
  'コマンドを 「打つ」|次のコマンドを打ちます。|議論を打ち切る。'
  'コマンドを 「打つ」|setup.sh を打ちながら確かめる。|前の指摘を打ち消す。'
  'コマンドを 「打つ」|`git log` を打ちつつ履歴を追う。|新しい方針を打ち出す。'
  'コマンドを 「打つ」|ターミナルでコマンドを打ちたい。|この機能には値打ちがある。'
  'コマンドを 「打つ」|`git status` を打ちさえすれば分かる。|件数が頭打ちになる。'
  'コマンドを 「打つ」|`git status` を打ちつつ確かめる。|待ち時間を決め打ちにしない。'
  'root を 「根」|git の根で実行する。|git の根拠を示す。'
  'root を 「根」|worktree の根にファイルを置く。|worktree の根本原因を調べる。'
  'root を 「根」|リポジトリの根を探す。|この慣習が worktree の運用に根付く。'
  'root を 「根」|repository の根を返す。|リポジトリの保守には根気が要る。'
  'root を 「根」|このディレクトリを根として扱う。|倉庫の屋根として使う。'
  'root を 「根」|そのディレクトリは根でない。|git の root で実行する。'
  'root を 「根」|ディレクトリの根から探す。|リポジトリの根深い問題を直す。'
  'root を 「根」|プロジェクトの根、つまり最上位を見る。|プロジェクトの根っこにある課題を探す。'
  'root を 「根」|workspace の根へ移る。|ツリーの根から葉へたどる。'
  '許す主体を 「|環境に許されない段階の依存を使わない。|環境が許さない version の依存を使わない。'
  '許す主体を 「|その環境で許されない version を使わない。|その操作はすでに許されていない。'
  '許す主体を 「|stg で許されていない version を使う。|一般に許されない書き方である。'
  '許す主体を 「|prod に許されず失敗する。|本番なので許されない。'
  '行う人を書かない 「自分で」|自分で試せる環境を用意する。|利用者が自分で試せる環境を用意する。'
  '行う人を書かない 「自分で」|レバーは 「自分で確かめられる」 にする。|レバーは 「利用者が確かめられる」 にする。'
  '行う人を書かない 「自分で」|## 自分でやり直せる|## 利用者がやり直せる'
  'スクリプトを 「道具」|迷いを道具が引き受ける。|迷いを CLI が引き受ける。'
  'スクリプトを 「道具」|手で運ぶ手順を道具で消す。|どの道具で潰しているかを図で追う。'
  '時間の範囲を 「内側」|retention の内側のファイルは残す。|retention より新しいファイルは残す。'
  '時間の範囲を 「内側」|保持期間の内側にある snapshot を数える。|ループの内側で変数を宣言する。'
  '「〜に照らす」|決めた基準に、この設計を照らす。|決めた基準で、この設計を評価する。'
  '「〜に照らす」|照らす設定は次のとおり。|ライトで足元を照らす。'
  '「〜に照らす」|形状と照らすと、向きが逆になる。|結果を手元の記録と照らし合わせる。'
  '規定が 「名前を付けている」|既存の規定が名前を付けている分類を挙げる。|既存の規定が定義している分類を挙げる。'
  '規定が 「名前を付けている」|この文書で名前を付けた概念を使う。|変数に分かりやすい名前を付ける。'
  '「とは限らない」|設定を別の端末へ持っていっても、自動で入るとは限らない。|設定を別の端末へ持っていったら、その端末で setup を実行する。'
  '「とは限らない」|このキャッシュが最新とも限りません。|失敗系に限らず、同じ扱いにする。'
  '「とは限らない」|入力が整列済みだとは限らない。|この規則は Go に限らない。'
  '指示に 「(必須)」|手順は peer-sessions skill に従う (必須)。|手順は peer-sessions skill に従う。'
  '指示に 「(必須)」|共有する前に proofread を通す（必須）|- `repo` (必須): 対象のリポジトリ。'
  '指示に 「(必須)」|1 件ずつ確かめてから行う(必須)|| `--config` | (必須) | config のパス |'
  '「〜に伝わる」|接続待ちが起きているが、画面の経路だけに伝わる。|バッチが DB の接続を使い切り、画面からの保存が接続待ちで遅れる。'
  '「〜に伝わる」|負荷は下流のジョブに伝わる。|意図が読み手に伝わる。'
  '「〜に伝わる」|障害が下流のサービスに伝わる。|例外が呼び出し元に伝わる。'
  '「〜に伝わる」|この変更は書き込みの経路だけに伝わる。|影響が読み手に伝わらない。'
  '「〜に伝わる」|遅延が後段の集計ジョブに伝わる。|障害が起きたことが担当者に伝わらない。'
  '「〜に伝わる」|待ちは画面の経路にも伝わる。|遅延が起きる理由が伝わらない。'
  '「〜に伝わる」|劣化が検索の応答に伝わる。|負荷は高いが、設計の意図は読み手に伝わる。'
  '「〜が日常」|トークンは引数に埋め込んで渡すのが日常。|トークンは引数に埋め込むか、環境変数で渡す。'
  '「〜が日常」|埋め込む形が日常に当たるのは、送り先が同じときに限る。|日常的に使うコマンドを表にまとめる。'
  '「〜が日常」|設定の保守は日常だが、確認は要る。|日常の作業で使うタスクを挙げる。'
  '「印の付いた」|閉じるのは、印の付いたタブだけにする。|閉じるのは、ID の記録があるタブだけにする。'
  '「印の付いた」|印の無いタブは拒否する。|目印の付いた行を読む。'
  '「印の付いた」|起動のときに印を付けたタブを閉じる。|読み終えた箇所に印を付ける。'
  '「確かめる箇所」|## 確かめる箇所の一覧|## 検証観点の一覧'
  '「確かめる箇所」|ID と確かめる点を表にする。|ID と確かめることを表にする。'
  '「確かめる箇所」|この節では確かめる項目を並べる。|起動したことを確かめる。'
  '「確かめる箇所」|確かめる観点を先に決める。|確かめ方は付録に書く。'
  '環境名を括弧で並べる|環境 (dev / stg / prod) ごとに上限を変える。|環境ごとに上限を変える。'
  '環境名を括弧で並べる|通知先の ID (dev/stg/prod) を設定する。|検証用の環境 (dev / stg) だけで有効にする。'
  '環境名を括弧で並べる|全環境（dev、stg、prod）へ配る。|dev / stg / prod の順に配る。'
  '環境名を括弧で並べる|各環境 (development, staging, production) の設定を読む。|承認が要る環境 (prod) の設定を読む。'
)

# 書き換え例を確かめる prh-prose のルール: PROSE_CASES の指摘文に含まれる語|一致した文字列 => expected
REWRITE_CASES=(
  'root を 「根」|根 => root'
)

setup_file() {
  local dir="$BATS_FILE_TMPDIR"
  export FIXTURES="$dir"
  export RESULT="$dir/result.json"

  # どちらの文も 120 字に収まるが、段落全体では 120 字を超える。句読点は半角で書いてある
  printf '# doc\n\n%s%s\n' \
    '設定ファイルは起動時に一度だけ読み込み､以後はメモリ上の値を参照する構成にしてあるため､変更を反映するにはプロセスを再起動する｡' \
    '再読み込みの最中に届いた要求は古い値のまま処理されるため､反映の完了は応答の本文に含まれる世代番号を見て確かめる必要がある｡' \
    >"$dir/two-sentences.md"

  # 1 文で 120 字を超える
  printf '# doc\n\n%s%s\n' \
    '設定ファイルは起動時に一度だけ読み込み､以後はメモリ上の値を参照する構成にしてあるため､変更を反映するにはプロセスを再起動するか､' \
    '管理用のエンドポイントへ再読み込みの要求を送ったうえで､反映の完了を応答の本文に含まれる世代番号と照らし合わせて確かめる必要がある｡' \
    >"$dir/one-sentence.md"

  # 文をまたいで同じ助詞が並ぶ。文ごとに見れば重複は無い
  printf '# doc\n\n朝に起きる｡夜に寝る｡\n' >"$dir/joshi-across.md"

  # 文体の混在。揃った文書はどちらの文体でも指摘しない
  printf '# doc\n\n設定を直します。次に、ジョブを動かします。\n\n- 結果を確かめます\n' >"$dir/desumasu.md"
  printf '# doc\n\n設定を直します。次に、ジョブを動かします。見るのは結果である。\n' >"$dir/mixed-style.md"

  # release train の直訳
  printf '# doc\n\nリリース列車に載せて出す。\n' >"$dir/release-train.md"

  local i rest
  for i in "${!PROSE_CASES[@]}"; do
    rest="${PROSE_CASES[$i]#*|}"
    printf '# doc\n\n%s\n' "${rest%%|*}" >"$dir/prose-pos-$i.md"
    printf '# doc\n\n%s\n' "${rest#*|}" >"$dir/prose-neg-$i.md"
  done

  "$REPO_ROOT/scripts/textlint-run.sh" \
    --config "$REPO_ROOT/skills/textlint-check/configs/base.textlintrc.json" \
    --output "$RESULT" \
    "$dir"/*.md
}

# count_issues FILE RULE_ID -> FILE に残った RULE_ID の指摘の件数
count_issues() {
  jq --arg file "$1" --arg rule "$2" \
    '[.remaining_issues[] | select((.filePath | endswith("/" + $file)) and .ruleId == $rule)] | length' \
    "$RESULT"
}

# count_prh FILE KEY -> FILE に残った prh の指摘のうち、prh の文面に KEY を含むものの件数
count_prh() {
  jq --arg file "$1" --arg key "$2" \
    '[.remaining_issues[] | select((.filePath | endswith("/" + $file)) and .ruleId == "prh"
      and (.message | split("\n")[1:] | join("\n") | contains($key)))] | length' \
    "$RESULT"
}

# check_prose_cases KIND WANT -> KIND (pos / neg) の fixture で、件数が WANT でないケースを列挙して失敗する
check_prose_cases() {
  local kind="$1" want="$2" i key got failed=0
  for i in "${!PROSE_CASES[@]}"; do
    key="${PROSE_CASES[$i]%%|*}"
    got=$(count_prh "prose-$kind-$i.md" "$key")
    if [ "$got" != "$want" ]; then
      printf '%s: %s の件数が %s (期待は %s)\n' "$key" "$kind" "$got" "$want"
      failed=1
    fi
  done
  return "$failed"
}

# check_rewrite_cases -> REWRITE_CASES の語を持つ PROSE_CASES の検出する文で、
#   指摘文の 1 行目が書き換え例と違うケースを列挙して失敗する
check_rewrite_cases() {
  local c key head i got failed=0
  for c in "${REWRITE_CASES[@]}"; do
    key="${c%%|*}"
    head="${c#*|}"
    for i in "${!PROSE_CASES[@]}"; do
      [ "${PROSE_CASES[$i]%%|*}" = "$key" ] || continue
      got=$(jq -r --arg file "prose-pos-$i.md" --arg key "$key" \
        '[.remaining_issues[] | select((.filePath | endswith("/" + $file)) and .ruleId == "prh"
          and (.message | contains($key))) | .message | split("\n")[0]] | join(",")' \
        "$RESULT")
      if [ "$got" != "$head" ]; then
        printf '%s: prose-pos-%s の書き換え例が「%s」(期待は「%s」)\n' "$key" "$i" "$got" "$head"
        failed=1
      fi
    done
  done
  return "$failed"
}

@test "autofix は半角の句読点を全角へ揃える" {
  # 文字クラスにまとめると、C ロケールでは漢字のバイト列にも一致する
  run grep -cF '｡' "$FIXTURES/two-sentences.md"
  [ "$output" = "0" ]
  run grep -cF '､' "$FIXTURES/two-sentences.md"
  [ "$output" = "0" ]
  run grep -cF '。' "$FIXTURES/two-sentences.md"
  [ "$output" = "1" ]
  run grep -cF '、' "$FIXTURES/two-sentences.md"
  [ "$output" = "1" ]
}

@test "autofix はリリース列車をリリーストレインへ直す" {
  run grep -cF '列車' "$FIXTURES/release-train.md"
  [ "$output" = "0" ]
  run grep -cF 'リリーストレインに載せて出す。' "$FIXTURES/release-train.md"
  [ "$output" = "1" ]
}

@test "sentence-length は 2 文の段落を 1 文として数えない" {
  run count_issues two-sentences.md ja-technical-writing/sentence-length
  [ "$status" -eq 0 ]
  [ "$output" = "0" ]
}

@test "no-doubled-joshi は句点をまたいだ助詞を重複に数えない" {
  run count_issues joshi-across.md ja-technical-writing/no-doubled-joshi
  [ "$status" -eq 0 ]
  [ "$output" = "0" ]
}

@test "sentence-length は 120 字を超える 1 文を検出する" {
  run count_issues one-sentence.md ja-technical-writing/sentence-length
  [ "$status" -eq 0 ]
  [ "$output" = "1" ]
}

@test "no-mix-dearu-desumasu は、ですます体で揃った文書を指摘せず、混在を指摘する" {
  run count_issues desumasu.md ja-technical-writing/no-mix-dearu-desumasu
  [ "$status" -eq 0 ]
  [ "$output" = "0" ]
  run count_issues mixed-style.md ja-technical-writing/no-mix-dearu-desumasu
  [ "$status" -eq 0 ]
  [ "$output" = "1" ]
}

@test "prh-prose の語彙ルールは比喩の用法を 1 件として検出する" {
  check_prose_cases pos 1
}

@test "prh-prose の語彙ルールは比喩でない用法と書き換え後の文を検出しない" {
  check_prose_cases neg 0
}

@test "prh-prose の直訳語ルールは書き換え例に原語を示す" {
  check_rewrite_cases
}
