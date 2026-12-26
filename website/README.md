# maxon-web

The website for the [Maxon programming language](https://maxon.dev) — a marketing landing
page plus full documentation, examples, and install instructions.

Built with **Astro** + **Starlight** + **Tailwind**, output as a static site. Maxon code is
syntax-highlighted at build time using the language's own TextMate grammar (`vscode-extension/syntaxes/maxon.tmLanguage.json`, read in place,
generated from the compiler's syntax).

## Local development

```bash
npm install
npm run dev        # dev server at http://localhost:4321
npm run build      # static build to ./dist
npm run preview    # serve the built site locally
```

Requires Node.js 22.12 or later, with npm 10 or 11. CI builds with Node 24.

## Project structure

```text
src/
  pages/                 Bespoke marketing pages (Astro)
    index.astro          Landing — "Written by AI, for AI"
    examples.astro       Curated, highlighted example programs
  layouts/
    MarketingLayout.astro  Shared shell (nav/footer) for the marketing pages
  components/
    MaxonCode.astro      Maxon-highlighted code block for marketing pages, showing a file or a region of one
    TourStep.astro       One step of the tour: a line range of examples/wc.maxon beside its notes
    PlatformTabs.astro   Per-OS command block; shares its selection with the docs
    CommandBlock.astro   Commands with a copy button, inside PlatformTabs
    starlight/           Starlight component overrides (the docs' dark default)
  snippets/              The home page's snippets: whole programs, of which the page shows a region
  lib/
    og-card.ts           Draws the per-page Open Graph card (SVG → PNG via sharp)
  route-data.ts          Starlight route middleware — points each page at its OG card
  content/docs/docs/     Starlight docs collection (served under /docs/*)
    getting-started/     Hand-authored intro / install / first-program / tour
    language/  stdlib/   Generated from ../docs/ by ../tools/sitesync/ — never hand-edited
    cli/  best-practices/  spec/   Generated likewise (cli/error-codes.md from the error-code registry)
  content/docs/blog/     Blog posts (starlight-blog plugin) — served at /blog/
  pages/og/[...slug].png.ts  Build-time OG card per docs page
  assets/
  styles/
    global.css           Tailwind entry + theme (marketing pages)
    theme.css            Starlight brand overrides (docs)
public/                  favicon, og image, the two installers
scripts/
  make-og.mjs            Generates public/og.png
astro.config.mjs         Site config, sidebar, plugins, Shiki/Expressive-Code grammar registration
```

The docs live at `src/content/docs/docs/` (nested one level) so Starlight serves them under
`/docs/…` rather than the site root.

## Content sourcing

The reference pages — `cli/`, `language/`, `stdlib/`, `spec/` and `best-practices/` under
`src/content/docs/docs/`, including the Error Codes page — are **generated** from the repository's
`docs/*.md` and `maxon-bin/diag/codes.tsv` and `messages.tsv` by the sync, the Maxon program `tools/sitesync/`,
and CI fails when they drift. Run it at the repository's root, `./tools/gate.sh site` (`.\tools\gate.ps1 site` on
Windows), which needs no Node. Never edit a generated page's body: edit its source and re-run the sync. Only each
page's front matter is written here (but for the line by which the sync says the page is generated), and the few pages of `cli/` that no document is the source of are
written here whole ([MAINTAINING.md](MAINTAINING.md) names them). The sync also checks the link of every page,
generated or not, against the pages and headings the site has; after `npm run build`,
`./tools/gate.sh site --built website/dist` checks the heading ids of the built pages.

The programs the marketing pages and the tour show are read from the repository's `examples/` and `src/snippets/`, and the `getting-started/`, `contributing` and `about` pages are
written for this site; the `release-notes` page is written from `RELEASE_NOTES.md` by `release announce` (`tools/release`) when a release is cut.

[MAINTAINING.md](MAINTAINING.md#content-sync--the-reference-pages-are-generated) has the source map (what
changed → which file to edit), the sync's rules, and the link forms a source uses.

## Blog

The blog uses the [`starlight-blog`](https://github.com/HiDeoo/starlight-blog) plugin, whose
version moves with Starlight's ([MAINTAINING.md](MAINTAINING.md#tech-stack-quick-reference)). It's a mixed feed — release notes and
essays — served at `/blog/`, with an RSS feed at `/blog/rss.xml`, plus tag pages.

To add a post, drop a Markdown file in `src/content/docs/blog/`:

```markdown
---
title: Maxon v1.1
description: One-line summary for SEO and the post header.
date: 2026-06-15            # YYYY-MM-DD; controls ordering
tags:
  - release                # free-form; tag pages are generated automatically
excerpt: Shown on the blog index and in social/RSS previews.
---

Post body in Markdown. Maxon code fences (```maxon) highlight automatically.
```

## Brand

- Accent: Maxon cyan `#00ADD8` — the Tailwind `brand` scale, defined in the `@theme` block of
  `src/styles/global.css`, and the Starlight accent in `src/styles/theme.css`.
  Tailwind v4 is configured in CSS; there is no `tailwind.config.mjs`.
- The logo/favicon reuse the diamond-"M" mark from the VS Code extension.
- Marketing pages are dark, terminal-inspired; the docs start dark and follow the light/dark toggle.

## Deployment

Static output in `./dist`, deployed to **Cloudflare Pages** (project `maxon-dev`) by
`.github/workflows/website.yml` when a release is published — the site describes the released
compiler, so it ships when the compiler does. `workflow_dispatch` deploys on demand between
releases.

See [MAINTAINING.md](MAINTAINING.md) for the full picture, including why Cloudflare's Pages git
integration must stay disconnected.


## License

Maxon is dual-licensed under MIT and Apache-2.0.
