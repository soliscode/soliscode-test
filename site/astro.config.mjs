// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0
// @ts-check
import { rmSync } from 'node:fs';
import { defineConfig } from 'astro/config';
import { unified } from '@astrojs/markdown-remark';
import { guideLinks } from './src/lib/guide-links.mjs';
import { guideCode } from './src/lib/guide-code.mjs';
import { BASE } from './src/lib/guide-paths.mjs';

// The guide's link plugin builds URLs from BASE, so the two must agree.
if (BASE !== '/test') throw new Error(`guide-paths.mjs BASE is ${BASE}, not /test`);

export default defineConfig({
  site: 'https://soliscode.com',
  base: '/test',
  // Build into dist/test/ so the files sit at the same path Cloudflare receives (/test/...).
  // wrangler.jsonc serves ./dist, so /test redirects to /test/ and a miss gets dist/test/404.html.
  outDir: './dist/test',
  integrations: [
    {
      // The glob loader renders only the guide pages whose Markdown changed since the last build, so a page whose
      // link target was deleted would keep its cached rendering, and the link check (guide-links.mjs) would not run
      // on it. Dropping Astro's content cache before each build renders, and checks, every page every time.
      name: 'soliscode-test:fresh-content',
      hooks: {
        'astro:config:setup': ({ command, config }) => {
          if (command === 'build') rmSync(new URL('data-store.json', config.cacheDir), { force: true });
        },
      },
    },
  ],
  markdown: {
    // Off: Shiki writes inline colours. Code blocks take the kit's CodeBlock look instead (guide-code.mjs).
    syntaxHighlight: false,
    // The remark pipeline, not Astro 7's default (Sätteri), because the guide's plugins are remark and rehype ones.
    processor: unified({ remarkPlugins: [guideLinks], rehypePlugins: [guideCode] }),
  },
  vite: {
    // The user guide is read in place from ../docs/user-guide, and the landing page reads ../README.md and
    // ../RELEASES.md, so the dev server may read the repository's files.
    server: { fs: { allow: ['.', '..'] } },
  },
});
