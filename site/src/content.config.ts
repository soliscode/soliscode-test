// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0
//
// The user guide, read in place from ../docs/user-guide (never copied), so the repository's Markdown is the one source.
// The _template.md files are the documentation templates' guidance, not pages.
import { defineCollection } from 'astro:content';
import { glob } from 'astro/loaders';
import { pageId } from './lib/guide-paths.mjs';

const guide = defineCollection({
  loader: glob({
    pattern: ['**/*.md', '!**/_template.md'],
    base: '../docs/user-guide',
    generateId: ({ entry }) => pageId(entry),
  }),
});

export const collections = { guide };
