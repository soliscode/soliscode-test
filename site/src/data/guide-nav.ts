// Copyright 2025 Evan Bergstrom
// SPDX-License-Identifier: Apache-2.0

/**
 * The user guide's sidebar: its pages by id (see src/lib/guide-paths.mjs), in the order of the guide's own
 * contents (docs/user-guide/README.md and the concepts and how-to indexes). The build fails on a guide page this
 * list does not name, and on a name with no page (src/pages/guide/[...slug].astro).
 */
export const guideNav: { title: string; items: { id: string; label: string }[] }[] = [
  {
    title: 'Getting started',
    items: [
      { id: 'index', label: 'About this guide' },
      { id: 'getting-started/installation', label: 'Installation' },
      { id: 'getting-started/first-steps', label: 'First steps' },
      { id: 'getting-started/next-steps', label: 'Next steps' },
    ],
  },
  {
    title: 'Concepts',
    items: [
      { id: 'concepts', label: 'Overview' },
      { id: 'concepts/contracts', label: 'Contracts' },
      { id: 'concepts/providers', label: 'Providers' },
      { id: 'concepts/breakables', label: 'Breakables and their breaks' },
      { id: 'concepts/bounded-thread-safety-tests', label: 'Bounded thread-safety tests' },
    ],
  },
  {
    title: 'How-to guides',
    items: [
      { id: 'how-to', label: 'All how-to guides' },
      { id: 'how-to/test-a-collection', label: 'Test a collection or map' },
      { id: 'how-to/supply-instances-and-elements', label: 'Supply instances and elements' },
      { id: 'how-to/check-a-contract-can-fail', label: 'Check that a contract can fail' },
      { id: 'how-to/write-a-thread-safety-test', label: 'Write a thread-safety test' },
      { id: 'how-to/write-a-performance-test', label: 'Write a performance test' },
    ],
  },
  {
    title: 'Reference',
    items: [
      { id: 'reference/configuration', label: 'Configuration' },
      { id: 'reference/api', label: 'API reference' },
      { id: 'reference/errors', label: 'Error messages' },
    ],
  },
  {
    title: 'Help',
    items: [
      { id: 'troubleshooting', label: 'Troubleshooting and FAQ' },
      { id: 'upgrading', label: 'Upgrading' },
      { id: 'glossary', label: 'Glossary' },
    ],
  },
];
