// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0
//
// Remark plugin for the user guide, read in place from ../docs/user-guide. It rewrites each relative link:
// - to a guide page (a .md file but _template.md, or a folder with a README.md, under docs/user-guide), to its URL
//   on this site;
// - to anything else in the repository, to its GitHub URL on main (blob for a file, tree for a folder).
// The anchor is kept. A relative link whose target does not exist fails the build. Images are left alone.
import { existsSync, statSync } from 'node:fs';
import path from 'node:path';
import { GITHUB_MAIN, guideUrl, isGuidePage, pageId } from './guide-paths.mjs';

// The npm scripts run in site/, so the repository is its parent. Not import.meta.url: the build bundles this module
// into dist/ chunks, where that URL no longer points into src/.
const REPO_ROOT = path.resolve(process.cwd(), '..');
if (!existsSync(path.join(REPO_ROOT, 'docs', 'user-guide')) || !existsSync(path.join(REPO_ROOT, 'site'))) {
  throw new Error(`Run the site's commands in site/: ${REPO_ROOT} is not the soliscode-test repository`);
}
const GUIDE_ROOT = path.join(REPO_ROOT, 'docs', 'user-guide');

/** A link with a scheme (https:, mailto:), a fragment alone or a site-absolute path is not rewritten. */
function isRelative(url) {
  return !/^[a-z][a-z0-9+.-]*:/i.test(url) && !url.startsWith('#') && !url.startsWith('/') && url !== '';
}

/**
 * A relative link in one of the repository's Markdown files, as this site links to it: a guide page's site URL,
 * or the GitHub URL on main of anything else. Throws if the target does not exist.
 * @param {string} url
 * @param {string} sourceFile the absolute path of the file the link is in
 * @returns {string}
 */
export function repoLink(url, sourceFile) {
  return isRelative(url) ? rewrite(url, sourceFile) : url;
}

export { REPO_ROOT };

function rewrite(url, sourceFile) {
  const hashAt = url.indexOf('#');
  const target = hashAt === -1 ? url : url.slice(0, hashAt);
  const hash = hashAt === -1 ? '' : url.slice(hashAt);
  const resolved = path.resolve(path.dirname(sourceFile), decodeURIComponent(target));
  const relToRepo = path.relative(REPO_ROOT, resolved);
  if (relToRepo.startsWith('..') || path.isAbsolute(relToRepo)) {
    throw new Error(`${sourceFile}: the link ${url} points outside the repository`);
  }
  if (!existsSync(resolved)) {
    throw new Error(`${sourceFile}: the link ${url} points at ${relToRepo}, which does not exist`);
  }
  const isDir = statSync(resolved).isDirectory();
  const relToGuide = path.relative(GUIDE_ROOT, resolved);
  const inGuide = !relToGuide.startsWith('..') && !path.isAbsolute(relToGuide);
  if (inGuide && !isDir && isGuidePage(relToGuide)) {
    return guideUrl(pageId(relToGuide)) + hash;
  }
  if (inGuide && isDir && existsSync(path.join(resolved, 'README.md'))) {
    return guideUrl(pageId(path.join(relToGuide, 'README.md'))) + hash;
  }
  const kind = isDir ? 'tree' : 'blob';
  return `${GITHUB_MAIN(kind)}/${relToRepo.split(path.sep).join('/')}${isDir ? '/' : ''}${hash}`;
}

function walk(node, visit) {
  visit(node);
  if (node.children) for (const child of node.children) walk(child, visit);
}

/** @returns {(tree: any, file: any) => void} */
export function guideLinks() {
  return (tree, file) => {
    const source = file.path ?? file.history?.[0];
    if (!source || !path.resolve(source).startsWith(GUIDE_ROOT + path.sep)) return;
    walk(tree, (node) => {
      if ((node.type === 'link' || node.type === 'definition') && isRelative(node.url)) {
        node.url = rewrite(node.url, path.resolve(source));
      }
    });
  };
}
