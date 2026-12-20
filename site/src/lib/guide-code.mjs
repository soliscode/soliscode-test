// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0
//
// Rehype plugin for Markdown code blocks. Each ```lang block becomes the web kit's CodeBlock markup
// (figure.sc-code with its file-name bar and copy button), so it looks like the kit's own; the kit's copy script,
// loaded by the hidden CodeBlock in GuideLayout.astro, binds every [data-sc-code] on the page. A ```mermaid block
// becomes a div.guide-mermaid holding its source, which src/components/Mermaid.astro draws in the browser. A table
// is wrapped in div.table-wrap.

// The kit's "copy" icon (Icon.astro), 16px, decorative.
const COPY_ICON = {
  type: 'element',
  tagName: 'svg',
  properties: {
    className: ['sc-icon'],
    width: 16, height: 16, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', strokeWidth: 2,
    strokeLinecap: 'round', strokeLinejoin: 'round', ariaHidden: 'true', focusable: 'false',
  },
  children: [
    { type: 'element', tagName: 'rect', properties: { x: 9, y: 9, width: 13, height: 13, rx: 2 }, children: [] },
    {
      type: 'element', tagName: 'path',
      properties: { d: 'M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1' }, children: [],
    },
  ],
};

const el = (tagName, properties, children) => ({ type: 'element', tagName, properties, children });
const text = (value) => ({ type: 'text', value });

function textOf(node) {
  if (node.type === 'text') return node.value;
  return (node.children ?? []).map(textOf).join('');
}

function languageOf(code) {
  const classes = code.properties?.className ?? [];
  const lang = classes.find((c) => String(c).startsWith('language-'));
  return lang ? String(lang).slice('language-'.length) : undefined;
}

function replacement(pre) {
  const code = pre.children.find((c) => c.type === 'element' && c.tagName === 'code');
  if (!code) return undefined;
  const language = languageOf(code);
  const source = textOf(code);
  if (language === 'mermaid') {
    return el('div', { className: ['guide-mermaid'], dataMermaid: '' }, [
      el('pre', { className: ['guide-mermaid__source'] }, [text(source)]),
    ]);
  }
  return el('figure', { className: ['sc-code'], dataScCode: '' }, [
    el('figcaption', { className: ['sc-code__bar'] }, [
      el('span', { className: ['sc-code__name'] }, [text(language ?? '')]),
      el('button', { type: 'button', className: ['sc-code__copy'], ariaLabel: 'Copy code', dataScCodeCopy: '' }, [
        COPY_ICON,
        el('span', { dataScCodeCopyLabel: '' }, [text('Copy')]),
      ]),
    ]),
    el('pre', { className: ['sc-code__pre'], tabIndex: 0 }, [
      el('code', language ? { className: [`language-${language}`] } : {}, [text(source.replace(/\n$/, ''))]),
    ]),
  ]);
}

function walk(node) {
  if (!node.children) return;
  node.children = node.children.map((child) => {
    if (child.type === 'element' && child.tagName === 'pre') return replacement(child) ?? child;
    // A table scrolls sideways in its own box on a narrow screen.
    if (child.type === 'element' && child.tagName === 'table') return el('div', { className: ['table-wrap'] }, [child]);
    walk(child);
    return child;
  });
}

/** @returns {(tree: any) => void} */
export function guideCode() {
  return (tree) => walk(tree);
}
