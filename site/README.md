# The SolisCode Test website

The website of SolisCode Test, served at <https://soliscode.com/test>: a landing page and the user guide.

Built with [Astro](https://astro.build) and the shared
[SolisCode web kit](https://github.com/soliscode/soliscode-webkit), and deployed to Cloudflare Workers as static
assets, as the [Sunbeam site](https://github.com/soliscode/sunbeam/tree/main/site) is. It is a standalone npm project:
it has its own `package.json` and `node_modules`, and the library's Maven build, its gates and the git hooks never read
it (#84). The API reference is not here: it is the Javadoc on GitHub Pages,
<https://soliscode.github.io/soliscode-test/latest/>, which the site links to.

## Requirements

- Node 22.23.4 or later (Astro 7.5.2's minimum; see `.nvmrc`)
- A Cloudflare login for deploying (`npx wrangler login`, once per machine)

## Commands

Run these in `site/`, not the repository's root: the site reads `../README.md`, `../RELEASES.md` and
`../docs/user-guide/` from there.

| Command           | What it does                                                     |
| ----------------- | ---------------------------------------------------------------- |
| `npm ci`          | Install the dependencies the lockfile names                      |
| `npm run dev`     | Local dev server at <http://localhost:4321/test/>                |
| `npm run build`   | Build the site into `dist/test/`                                 |
| `npm run preview` | Serve the built site at <http://localhost:4321/test/>            |
| `npm run deploy`  | Build, then upload to Cloudflare and serve on soliscode.com/test |

`npx wrangler deploy --dry-run` checks `wrangler.jsonc` and the built files without uploading. After `npm run build`,
`npx wrangler dev` serves `dist/` with Cloudflare's own asset handling (trailing-slash redirects, the 404 page), so it
is the closest local check of the deployed site.

## Where the text comes from

Nothing on the site is written only here: the repository's Markdown is the one source.

- **Read at build time, so it follows the repository:**
  - the user guide, every page of `docs/user-guide/` but the `_template.md` files, read in place by the content
    collection in `src/content.config.ts`;
  - on the landing page (`src/lib/readme.ts`): the pitch, the three goals, "Contracts" and "Contracts that can fail",
    the opening example, the quick start, its output and its "Next" paragraph, the Maven dependency, the requirements, the list of
    interfaces, "Not a good fit if", and the licence, contributing and getting-help text, from `README.md`; the
    newest release and its date, from the first `## X.Y.Z — YYYY-MM-DD` heading of `RELEASES.md`.
- **Written here:** the headings and the hero's title, the guide's sidebar labels and order (`src/data/guide-nav.ts`),
  the links' labels, and the 404 page.

The build fails, rather than publish something wrong, when:
- `README.md` lacks a section or paragraph the landing page reads, or its Maven dependency names a version other than
  the newest in `RELEASES.md`;
- the text it reads from `README.md` has Markdown the landing page's small renderer does not know (it knows code spans,
  `**bold**`, `*emphasis*` and `[text](url)`; an autolink, HTML, an entity, a backslash escape, `_emphasis_`, a link
  title or a reference link fails the build rather than show its raw syntax);
- a relative link in the guide points at a file that does not exist (`src/lib/guide-links.mjs`);
- a guide page is missing from the sidebar's list, or the list names a page that does not exist.

## The user guide

Each `docs/user-guide/<path>.md` is the page `/test/guide/<path>/`, and a folder's `README.md` is the folder's page
(`docs/user-guide/README.md` is `/test/guide/`). Relative links are rewritten: to a guide page, to its URL here,
anchor kept; to anything else in the repository, to its GitHub URL on `main`. Images are left as they are.

- **Code blocks** have the web kit's `CodeBlock` look and copy button (`src/lib/guide-code.mjs`). Syntax highlighting
  is off: Astro's highlighter writes colours inline.
- **Mermaid diagrams** are drawn in the browser (`src/components/Mermaid.astro`), in the kit's colours, and drawn again
  when the theme changes.
- **A new guide page** needs a line in `src/data/guide-nav.ts`, or the build fails.

## Layout

- `src/pages/index.astro`: the landing page
- `src/pages/guide/[...slug].astro`: every user-guide page
- `src/pages/404.astro`: the not-found page
- `src/layouts/GuideLayout.astro`: header, the guide's sidebar (`DocsNav`), the page and footer
- `src/components/`: the site's header and footer, and the Mermaid renderer
- `src/data/links.ts`: shared URLs and `url()`, which adds the `/test` base to internal links
- `src/lib/`: the README reader, the guide's link and code-block plugins, and the guide's paths
- `astro.config.mjs`: `site`, `base: '/test'`, `outDir: './dist/test'` and the Markdown plugins
- `wrangler.jsonc`: the Cloudflare Worker `soliscode-test-site` and its routes

The hand-written `.astro`, `.ts`, `.mjs` and `.jsonc` files carry the repository's copyright header, as its scripts do.

## When to deploy

The deployed site is a snapshot of `main` when it was built. Deploy it by hand, as the Javadoc is published by hand:
- **after each release**, once the release is on Maven Central: the landing page names the newest release in
  `RELEASES.md`, so check first that
  `https://repo1.maven.org/maven2/com/soliscode/soliscode-test/<version>/` exists, or a release whose deploy failed
  is advertised;
- **after a change to the user guide or `README.md`** that users should see.

The user guide describes `main`, as its own first page says, so a deploy between releases can show what is not
released yet.

## How deploying works

`npm run deploy` builds the site and runs `wrangler deploy`, which uploads `dist/` as the static assets of the Worker
`soliscode-test-site`. The Worker has no code.

- **Routes, not a custom domain.** The homepage Worker owns `soliscode.com` as a custom domain. This Worker claims
  `soliscode.com/test` and `soliscode.com/test/*` with routes, which take precedence, so the homepage repository
  needs no changes.
- **Paths.** Cloudflare looks up an asset by the full request path. Astro builds into `dist/test/` and Wrangler
  serves `dist/`, so `/test/guide/` finds `dist/test/guide/index.html`. `wrangler deploy` prints a warning that the
  routes "will attempt to serve Assets on a configured path"; that is this mapping, and expected.
- **Trailing slashes.** `/test` and `/test/guide` redirect (307) to `/test/` and `/test/guide/` (`html_handling`
  default, `auto-trailing-slash`).
- **Not found.** `not_found_handling: "404-page"` serves the nearest `404.html` with status 404, which for any path
  under `/test/` is `dist/test/404.html`.

After a deploy, check <https://soliscode.com/test>, <https://soliscode.com/test/>, a guide page, a missing page (the
SolisCode Test 404), <https://soliscode.com/sunbeam> and <https://soliscode.com/> (both unaffected).

## Updating the dependencies

Astro, `@astrojs/markdown-remark` (the Markdown pipeline the plugins run on; Astro 7's default is another) and
`mermaid` are pinned exactly, the web kit by tag, Wrangler as `^4`, and `package-lock.json` is committed. To move the
web kit to a new version:

```sh
npm install github:soliscode/soliscode-webkit#vX.Y.Z
```
