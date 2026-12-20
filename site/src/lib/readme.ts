// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0
//
// The landing page's facts, read at build time from the repository's README.md and RELEASES.md, so that the page
// says what they say. Each reader throws, failing the build, when the text it looks for is not there.
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { REPO_ROOT, repoLink } from './guide-links.mjs';

const README_PATH = path.join(REPO_ROOT, 'README.md');
// Line endings normalised, so that a checkout with CRLF endings (Git for Windows' core.autocrlf) reads the same.
const read = (file: string) => readFileSync(file, 'utf8').replace(/\r\n?/g, '\n');
const README = read(README_PATH);
const RELEASES = read(path.join(REPO_ROOT, 'RELEASES.md'));

function fail(what: string): never {
  throw new Error(`site/src/lib/readme.ts: ${what}`);
}

/** The text of the README's `## <title>` section, up to the next `## ` heading. */
function section(title: string): string {
  const start = README.indexOf(`\n## ${title}\n`);
  if (start === -1) fail(`README.md has no "## ${title}" section`);
  const body = README.slice(start + title.length + 5);
  const end = body.search(/\n## /);
  return end === -1 ? body : body.slice(0, end);
}

/** The fenced code blocks of a text, in order. */
function fences(text: string, language: string): string[] {
  const re = new RegExp('```' + language + '\\n([\\s\\S]*?)\\n```', 'g');
  return [...text.matchAll(re)].map((m) => m[1]);
}

/** The newest release: the first `## X.Y.Z — YYYY-MM-DD` heading of RELEASES.md, whose entries are newest first. */
export const release = (() => {
  const m = RELEASES.match(/^## (\d+\.\d+\.\d+) — (\d{4}-\d{2}-\d{2})$/m);
  if (!m) fail('RELEASES.md has no "## X.Y.Z — YYYY-MM-DD" heading');
  return { version: m[1], date: m[2] };
})();

/** The README's Maven dependency, which must name the newest release, so the page and the user guide agree. */
export const dependency = (() => {
  const xml = fences(section('Installation'), 'xml')[0] ?? fail('README.md\'s Installation has no xml block');
  if (!xml.includes(`<version>${release.version}</version>`)) {
    fail(`README.md's dependency does not name ${release.version}, the newest release in RELEASES.md`);
  }
  return xml;
})();

/** The README's Quick start: the test class, the command that runs it, and what it prints. */
export const quickStart = (() => {
  const text = section('Quick start');
  const code = fences(text, 'java')[0] ?? fail('README.md\'s Quick start has no java block');
  const output = fences(text, 'text')[0] ?? fail('README.md\'s Quick start has no text block');
  const command = text.match(/Run it with `([^`]+)`/)?.[1] ?? fail('README.md\'s Quick start has no "Run it with"');
  return { code, command, output };
})();

/** The README's opening sentence, its one-line pitch, as Markdown. */
export const pitch = README.match(/^\*\*SolisCode Test\*\* (is .+)$/m)?.[1] ?? fail('README.md has no pitch');

/** The README's three goals: `1. **Title.** Text`. */
export const goals = [...section('Why SolisCode Test?').matchAll(/^\d\. \*\*(.+?)\.\*\* (.+)$/gm)].map((m) => ({
  title: m[1],
  text: m[2],
}));
if (goals.length !== 3) fail(`README.md lists ${goals.length} goals, not 3`);

/** A bullet of the README's "What you get" list, by its bold name (`- **Name**: text`), with its bold name. */
export function whatYouGet(name: string): string {
  const m = section('Why SolisCode Test?').match(new RegExp(`^- (\\*\\*${name}\\*\\*: .+)$`, 'm'));
  return m?.[1] ?? fail(`README.md has no "What you get" bullet "${name}"`);
}

/** The README's list of interfaces with contracts, one group per bullet. */
export const interfaces = (() => {
  const text = section('Why SolisCode Test?');
  const start = text.indexOf('It has contracts for these interfaces:\n');
  if (start === -1) fail('README.md has no "It has contracts for these interfaces:" list');
  const lines = text.slice(start).split('\n').slice(1);
  const items = [];
  for (const line of lines) {
    if (line.trim() === '' && items.length === 0) continue; // a blank line before the list
    if (/^\s+\S/.test(line)) fail(`README.md's interface list has a wrapped bullet the page cannot read: "${line}"`);
    if (!line.startsWith('- ')) break;
    items.push(line.slice(2));
  }
  if (items.length === 0) fail('README.md\'s "It has contracts for these interfaces:" has no list after it');
  return items;
})();

/** The README paragraph that follows the interface list (the work-in-progress note). */
export const interfacesNote =
  section('Why SolisCode Test?').match(/^The library is a work in progress.+$/m)?.[0] ?? '';

/** The README's "**Not a good fit if** ..." paragraph, without its bold lead. */
export const notAGoodFit =
  README.match(/^\*\*Not a good fit if\*\* (.+)$/m)?.[1] ?? fail('README.md has no "Not a good fit if" paragraph');

/** The JUnit requirement, from "Not a good fit if": the sentence "SolisCode Test works only with JUnit 6, ...". */
export const junitRequirement =
  notAGoodFit.match(/SolisCode Test works only with JUnit \d+.*$/)?.[0] ??
  fail('README.md\'s "Not a good fit if" does not say "SolisCode Test works only with JUnit N"');

/** The README's "**You need:** ..." line. */
export const requirements =
  README.match(/^\*\*You need:\*\* (.+)$/m)?.[1] ?? fail('README.md has no "You need:" line');

/** The paragraphs and bullets of a README section, as Markdown lines (no headings, no blank lines). */
export function sectionLines(title: string): string[] {
  return section(title)
    .split('\n')
    .map((l) => l.trim())
    .filter((l) => l !== '');
}

const escape = (s: string) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

/**
 * One line of the README's inline Markdown (code spans, bold, italics, links) as HTML. A relative link becomes
 * the site's guide URL or its GitHub URL on main, as in the guide.
 */
export function inline(md: string): string {
  const re = /`([^`]+)`|\*\*(.+?)\*\*|\[([^\]]+)\]\(([^)\s]+)\)|\*([^*\s][^*]*)\*/g;
  let out = '';
  let at = 0;
  const text = (s: string) => {
    // Markdown this renderer does not know (an autolink, HTML, an entity, a backslash escape, _emphasis_, a link
    // with a title or a reference link) fails the build rather than show its raw syntax on the page.
    if (/[\\<&_]|\]\(|\]\[/.test(s)) fail(`README.md text the landing page cannot render: "${s}" in "${md}"`);
    return escape(s);
  };
  for (const m of md.matchAll(re)) {
    out += text(md.slice(at, m.index));
    if (m[1] !== undefined) out += `<code>${escape(m[1])}</code>`;
    else if (m[2] !== undefined) out += `<strong>${inline(m[2])}</strong>`;
    else if (m[3] !== undefined) out += `<a href="${escape(repoLink(m[4], README_PATH))}">${inline(m[3])}</a>`;
    else out += `<em>${inline(m[5])}</em>`;
    at = m.index + m[0].length;
  }
  return out + text(md.slice(at));
}

/** Inline Markdown as plain text, for a meta description. */
export function plain(md: string): string {
  return md.replace(/`([^`]+)`/g, '$1').replace(/\*\*(.+?)\*\*/g, '$1').replace(/\[([^\]]+)\]\([^)]+\)/g, '$1');
}

/** The README's opening example (its first java block) and the paragraph after it. */
export const openingExample = (() => {
  const m = README.match(/```java\n([\s\S]*?)\n```\n\n(.+)\n/);
  if (!m) fail('README.md has no opening java example');
  return { code: m[1], note: m[2] };
})();

/** The README paragraph (or bullet) that starts with the given text, as Markdown. */
export function paragraph(startsWith: string): string {
  const line = README.split('\n').find((l) => l.startsWith(startsWith));
  return line ?? fail(`README.md has no paragraph starting "${startsWith}"`);
}

// The pitch reaches the page through plain(), which checks nothing: render it once so that Markdown inline() does
// not know fails the build here too.
inline(pitch);
