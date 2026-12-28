'use strict';
// 行き先が分からないリンクテキストを指摘する textlint のルール。
//
// prh では書けない。textlint-rule-prh はリンクの中を点検せず、`[` や `](` を含まない地の文だけを
// 正規表現へ渡す。checkLink で中を点検させても、見出しや表の「詳細」と区別できない。

// リンクテキストの全体がこの形のときだけ拾う。「料金の詳細」のように行き先を示す語があれば一致しない
const DETAIL = '(?:詳細|詳しく|くわしく)';
const LOOK = '(?:を(?:見る|読む|確認(?:する)?|参照(?:する)?|クリック(?:する)?|ご覧ください))';
const VAGUE_TEXT = new RegExp(
  `^(?:${[
    `(?:${DETAIL}は?、?)?(?:こちら|ここ)(?:から|へ|${LOOK})?`,
    `${DETAIL}(?:は|${LOOK})?`,
    '続き(?:を読む|はこちら)?',
    'もっと(?:見る|読む|詳しく)',
    '(?:click )?here',
    '(?:read|learn) more',
  ].join('|')})[。.]?$`,
  'i',
);

// 強調や code span で囲まれていても、中の文字だけをつなぐ
const textOf = (node) => (node.children ? node.children.map(textOf).join('') : (node.value ?? ''));

const isQuoted = (node) => {
  for (let parent = node.parent; parent; parent = parent.parent) {
    if (parent.type === 'BlockQuote') return true;
  }
  return false;
};

module.exports = (context) => {
  const check = (node) => {
    const text = textOf(node).trim();
    // 引用は書き換えられないので、prh と同じく点検しない
    if (!VAGUE_TEXT.test(text) || isQuoted(node)) return;
    context.report(
      node,
      new context.RuleError(
        `japanese-tech-writing Phase 2.10: リンクテキスト「${text}」は行き先を示す句に置き換える。`,
      ),
    );
  };
  // [text](url) は Link、[text][id] は LinkReference になる
  return { Link: check, LinkReference: check };
};
