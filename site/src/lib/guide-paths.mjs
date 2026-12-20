// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0
//
// How a user-guide file maps to its page: shared by the content collection (src/content.config.ts), the link
// plugin (guide-links.mjs) and the pages, so that a link and the page it points at always agree.

/** The site's base path, as astro.config.mjs sets it. */
export const BASE = '/test';

/** The repository's files on GitHub, on main: GITHUB_MAIN('blob') or GITHUB_MAIN('tree'). */
export const GITHUB_MAIN = (kind) => `https://github.com/soliscode/soliscode-test/${kind}/main`;

/**
 * A guide file's page id, from its path under docs/user-guide: getting-started/installation.md becomes
 * getting-started/installation, and a folder's README.md becomes the folder (the guide's own README.md, index).
 */
export function pageId(relativePath) {
  const withoutExt = relativePath.split('\\').join('/').replace(/\.md$/, '');
  if (withoutExt === 'README') return 'index';
  return withoutExt.replace(/\/README$/, '');
}

/**
 * Whether a file under docs/user-guide is a page of the guide: a .md file but the templates' _template.md, which the
 * content collection (src/content.config.ts) leaves out too.
 */
export function isGuidePage(relativePath) {
  const name = relativePath.split(/[\\/]/).pop() ?? '';
  return name.endsWith('.md') && name !== '_template.md';
}

/** A page id's URL on this site: index is /test/guide/, concepts/contracts is /test/guide/concepts/contracts/. */
export function guideUrl(id) {
  return id === 'index' ? `${BASE}/guide/` : `${BASE}/guide/${id}/`;
}
