# Maintaining maxon.dev

Operational notes for the Maxon website. It lives in the compiler repository, at `website/`, and
this captures the things that aren't obvious from the code — how it deploys, where content comes
from, and the positioning decisions baked into the copy. The [README](README.md) covers local dev and the
project layout; this doc covers running and evolving the site.

## How it's hosted and deployed

- **Host:** Cloudflare Pages, project `maxon-dev`.
- **Deploy = a published release.** `.github/workflows/website.yml` builds this directory and
  deploys it with `wrangler` when `release.yml`'s `publish` job starts it — once every asset is
  built, tested and uploaded. ⭐ **The site describes the released compiler**, so it ships when the
  compiler does: its download links carry the version and its docs teach one build's syntax, and
  deploying `main` continuously would publish instructions for something nobody can download yet.
- **Between releases, nothing deploys automatically**, the publication of a compiler seed (`seed-*`)
  included. Run the workflow by hand (`workflow_dispatch`) for an essay or a typo you don't want to
  sit on.
- **Every change here is still built on push and on pull requests**, without deploying —
  `starlight-links-validator` fails the build on a dead internal link, so a broken site is a red
  pull request rather than a broken deploy.
- ⛔ **The Pages project keeps its git connection, with automatic deployments DISABLED on all
  branches.** A Pages project cannot be converted from Git integration to Direct Upload — Cloudflare:
  *"If you deploy using the Git integration, you cannot switch to Direct Upload later."* Disabling
  branch control is the supported way to stop it building while `wrangler` deploys directly. The
  connection points at the archived `maxon-lang/maxon.dev`, so re-enabling it would deploy a repository
  nobody pushes to.
- **Domain/DNS:** `maxon.dev` registered at Namecheap, **nameservers delegated to Cloudflare**.
  Cloudflare manages the apex + `www` records and TLS automatically. The website is the only
  thing on `maxon.dev`.
- **To verify a deploy:** watch the `website` workflow run, then load https://maxon.dev. The
  Cloudflare Pages dashboard shows what was uploaded.
- ⛔ **`public/install.sh` and `public/install.ps1` are the installers, and a deploy publishes them.**
  They are what `curl … | sh` and `irm … | iex` fetch, and what `maxon upgrade` runs, so a deploy
  with a broken one breaks installing and upgrading for everyone. `install-script.yml` tests every
  change to them; deploy only a commit where it is green. `public/_headers` serves both as
  `text/plain`, so "Read the script" shows them in the browser rather than downloading them.
- **Build output:** static HTML pages plus a Pagefind search index and
  `sitemap-index.xml`. `site: 'https://maxon.dev'` is set in `astro.config.mjs` — keep it
  accurate or canonical URLs / sitemap / OG links break.

## Tech stack quick reference

- **Astro** (static output) + **Starlight** (the `/docs` section) + **Tailwind** (the bespoke
  marketing pages). See [README](README.md) for the file layout.
- **Versions travel together.** `astro`, `@astrojs/starlight` and `starlight-blog` are a single
  locked set — Starlight pins an exact Astro range and `starlight-blog` pins a Starlight range,
  so bumping one alone fails to install. Upgrade all three in one step and re-verify.
- **Tailwind is v4**, wired in as a Vite plugin (`@tailwindcss/vite`) rather than an Astro
  integration — `@astrojs/tailwind` was discontinued after Astro 5. The theme (brand palette,
  fonts) lives in the `@theme` block of `src/styles/global.css`; there is no JS config file.
- **Whitespace in markup is JSX-flavoured.** Astro 7 defaults to `compressHTML: 'jsx'`, which
  drops the newline between an inline element and the text on the next line. Prose that wraps
  across such a boundary needs an explicit `{' '}` or the words render glued together.
- **Starlight plugins:** `starlight-blog` (the `/blog` feed), `starlight-llms-txt` (publishes
  `/llms.txt`, `/llms-small.txt` and `/llms-full.txt`), and `starlight-links-validator`.
- **The build fails on a broken internal link.** That is the point of it — fix the link rather
  than reaching for the plugin's `exclude`. `exclude` is only for routes the validator genuinely
  cannot see, which here means the bespoke marketing pages (`/examples/`, `/blog/`);
  they are real routes but they are not Starlight's, so it reports them as dead ends.
- **`starlight-changelogs` is not usable yet.** Its `@ascorbic/loader-utils` dependency still
  peers on Astro 4/5, so npm satisfies it by installing a second, older Astro alongside ours —
  which is where five audit advisories came from. Re-check when that dependency supports Astro 7.
- **Open Graph cards are generated per docs page** by `src/pages/og/[...slug].png.ts`, drawn in
  `src/lib/og-card.ts` and attached by the route middleware in `src/route-data.ts`. Starlight
  emits `twitter:card: summary_large_image` but no `og:image` of its own, so without this every
  shared docs link previews blank. Pages with no content entry (the blog index, tag and author
  listings, 404) fall back to the site-wide `public/og.png`.
- **There is one installation page, `/docs/getting-started/installation/`.** Link to it for anything
  about installing; the marketing pages have no install page of their own.
- **Platform tabs are shared between the docs and the home page.** Starlight's
  `<Tabs syncKey="os">` persists the chosen tab's *label* under `starlight-synced-tabs__os`, and
  `PlatformTabs.astro` reads and writes that same key. **The labels must match exactly** —
  `macOS & Linux`, `Windows` — in `installation.mdx` and `quickstarts` in `index.astro`. Change one
  and the sync silently stops working. A tab's
  `platforms` lists the detected platforms it is preselected for, so one tab can serve two.
- **The docs start in dark mode**, to match the marketing pages, which are dark only. Starlight would
  follow the visitor's system scheme; `src/components/starlight/ThemeProvider.astro` stores `dark` as
  the choice of a visitor who has never made one, before Starlight's own provider reads it. The picker
  still offers light and auto, and a choice made there is kept.
- **Every command shown has a copy button.** On the marketing pages that is `CommandBlock.astro`,
  which `PlatformTabs` renders through: pass commands as `lines` (a `#` line is a
  comment, an empty one a gap) and the button copies exactly the commands, never the prompt, the
  comments or the output. Don't hand-write a command in a `<pre>`. In the docs, Expressive Code puts a
  button on every fenced block and on `<Code>`; a command worth copying belongs in one, not inline in
  prose. zsh does not treat `#` as a comment at an interactive prompt, so a block a reader is meant to
  paste and run (installing, building from source) holds commands only; explain them in prose.
- **Syntax highlighting:** the Maxon TextMate grammar (`vscode-extension/syntaxes/maxon.tmLanguage.json`, read in place) is
  the VS Code extension's own and registered with Shiki / Expressive
  Code. ` ```maxon ` fenced blocks highlight at build time, matching the editor exactly.

## Content sync — the reference pages are generated

⛔ **The reference pages are GENERATED. Never edit a generated page's body** — edit its source and
re-run the sync. The sync is the Maxon program `tools/sitesync/`: `./tools/gate.sh site`
(`.\tools\gate.ps1 site` on Windows), run at the repository's root, builds it with the seed and writes every
page under `cli/`, `language/`, `stdlib/`, `spec/` and `best-practices/`, and the pages `philosophy.md` and
`inspirations.md`, from `docs/*.md` and from the error-code registry:

- `docs/CLI_REFERENCE.md`, `docs/LANGUAGE_REFERENCE.md` and `docs/STDLIB_REFERENCE.md` are **split at
  their `## ` headings** by the section map (`syncedSources` in `tools/sitesync/sources.maxon`), several pages each.
- `docs/BNF_SYNTAX.md`, `docs/WRITING_MAXON_CODE.md`, `docs/BEST_PRACTICES.md`, `docs/CANRA_SPECS.md`, `docs/PHILOSOPHY.md` and `docs/INSPIRATIONS.md` are one page each.
- `docs/BUILTINS_gen.md` supplies `stdlib/builtins.md`. Edit the function rows in `maxon-bin/ast/builtins_*.tsv`
  and run `gate generate` before syncing the pages.
- `cli/error-codes.md` is built from `maxon-bin/diag/codes.tsv` and `messages.tsv`, grouped under the stage bands the header of
  `codes.tsv` names.
- No document is the source of the pages `handWrittenPages` lists (in `tools/sitesync/sources.maxon`), which are written
  by hand: `compiler-development`, `debugging`, `editor` and `mcp-server` of `cli/`, and `index.md`, `about.md`,
  `contributing.md` and `release-notes.md` at the root. A source is never configured over one. The sync writes no
  compiler source.

**What makes a page generated.** A source may be configured to make a page at the root of `docs/` or in one of the
directories above. A page in one of those directories is generated unless `handWrittenPages` lists it; a page at the root
is generated when its front matter holds the generated line. The sync refuses a generated page that no source produces.

A page's front matter (`title`, `description`, `sidebar.order`) is the one part written by hand. **Quote any
`description` containing a colon** — an unquoted `key: value` colon is a YAML parse error that fails the whole
build. The sync adds one line to it, the comment `# generated by tools/sitesync`, which says the
page is generated: the gate's step `samples` skips a page that holds it, so the sync refuses it in every other page.

**CI fails on drift.** The `website` workflow runs `./tools/gate.sh site --check` on every push and pull request
that touches `docs/`, `RELEASE_NOTES.md`, the registry, the sync or the site, so a source that moved on without its pages
is a red build. Run `./tools/gate.sh site` and commit the regenerated pages with the source change.

**A heading's id is worked out from its line.** The sync does not run the site's Markdown processor, so a heading, in a
source or a page, is written in the subset whose id the line alone gives, and the sync refuses the rest. After the site
is built, the workflow runs `./tools/gate.sh site --built website/dist`, which holds the ids of the headings of every
generated and hand-written page, as Astro wrote them, to the ids the sync works out.

**The sync fails closed** and writes nothing while any problem stands, naming each one:

- a `## ` heading in a split source that no page claims and `notPublished` does not list, a heading two
  pages claim, or a listed heading the source does not have — **renaming, adding or removing a `## `
  section means updating `syncedSources`**, and a new page needs its file created with front matter first;
- a heading that is not a plain ATX heading at the start of a line, outside a fenced block: one indented, in a block
  quote or a list item, or underlined (setext); also a fence of tildes, and a comment left open on its line;
- in a heading's text outside code spans: any of `\ [ ] < > & { } ~`, `://`, `www.`, `--`, `...`, a `:` before a letter,
  or a `*` or `_` that closes emphasis; and anywhere in it, a character outside ASCII other than `—` and `…`;
- a link, in a generated page or in any hand-written page of `src/content/docs/`, to a route no page of
  the site serves, to an anchor no heading of that page produces (an anchor into a marketing page or a
  public file, whose headings the sync does not read, among them), into a section that is not published, to a
  document that is not synced, to a relative path with no route, or to an error code the registry does not
  declare; and, in a source, to a `/docs/…` route of a generated page;
- a row of `codes.tsv` or `messages.tsv` that lacks a column, a code declared twice, or a code whose leading digit
  no stage band of the header of `codes.tsv` names;
- a file under a generated directory, or a page at the root that holds the generated line, that no source produces;
- a page the sync does not write whose front matter holds the generated line;
- a backtick in `docs/**/*.md` that no other of its paragraph, list item or table row closes;
- a citation of a missing repository path or a link to a `Design-*` page of the Maxon wiki. Cite an issue
  or a page in `docs/` for a design decision so a checkout can verify repository paths offline.

The check for wiki design links covers every tracked Markdown and MDX page except the historical pages
listed below. The repository path check reads Markdown and MDX prose under `docs/`, `specs/` and
`.claude/skills/`, every `AGENTS.md`,
comments in `.maxtest` files and test sources under `tests/`, and code spans in `maxon-bin/diag/messages.tsv`.
It leaves out fenced examples, test directives, expected output and string literals in test programs.
Historical citations in `docs/optimization-log.md`, `docs/aes-benchmark-log.md`, `docs/self-compile-times.md`, `RELEASE_NOTES.md` and
blog posts are outside this check.

Write repository paths with their tracked spelling, including case. The check uses `git ls-files` and
accepts a directory if it contains a tracked file. It checks paths in plain text and backticks, including
command arguments and sibling spec names, and resolves relative Markdown links from the file that cites them.
Use an explicit placeholder such as `tests/run/<case>.maxon` for an example path. Globs, local build
outputs and protocol names such as `tools/list` are outside the check.

**Links in a source are written for a reader of the repository**, and the sync turns each into the route
of the page that holds its target:

| Link to | Write |
| --- | --- |
| A heading in the same file | `[text](#anchor)` |
| A heading in another synced file | `[text](CLI_REFERENCE.md#anchor)` |
| An error code on the Error Codes page | `[E3014](../maxon-bin/diag/codes.tsv#e3014)` (the code in lower case; no anchor links the page) |
| A page written for the site alone (`/docs/getting-started/…`, `/docs/contributing/`, `/docs/about/`, `/docs/release-notes/`, `/examples/`, `/blog/`) | its route, e.g. `[Contributing](/docs/contributing/)` |

⛔ A route to a generated page (`/docs/cli/…`, `/docs/language/…`, `/docs/stdlib/…`, `/docs/spec/…`,
`/docs/best-practices/…`, `/docs/philosophy/`, `/docs/inspirations/`) is refused in a source: it is a dead link in the
repository.

**A hand-written page is served as written**, so it links every page by its route and a heading of its own by
`#anchor`; a relative link on it is refused. A section of a split source is on the page the section map gives
it, under the heading's anchor there: `Project Structure` of `CLI_REFERENCE.md` is `/docs/cli/project-structure/`,
not `/docs/cli/#project-structure`. The sync checks each of these links as it checks a source's, so a dead one fails
`--check` and the gate's `site pages` step, not only the site build.

### What changed → which source to edit

This is the one map of where the site's documentation comes from.

| What changed | Edit |
| --- | --- |
| A CLI command, option or `maxon help` text | `docs/CLI_REFERENCE.md` (Commands) |
| A diagnostic | `maxon-bin/diag/codes.tsv` and `messages.tsv` — the Error Codes page regenerates |
| Syntax or semantics | `docs/LANGUAGE_REFERENCE.md`, and `docs/BNF_SYNTAX.md` for the grammar |
| A `public` standard-library API | `docs/STDLIB_REFERENCE.md` |
| A runtime environment variable | `docs/CLI_REFERENCE.md`, Commands › Environment Variables |
| A reason the interpreter halts (a `reason` row of `maxon-bin/ir/runtime_entries.tsv`, the word of a `// native-only: <word>` marker) | the table under "Reasons the interpreter halts:" in `docs/COMPILER.md` (The interpreter › What it does not run); `./tools/gate.sh site --check` holds its names to the rows |
| Target support | `docs/CLI_REFERENCE.md`, Targets |
| A principle of the language's design, or a policy a user may count on | `docs/PHILOSOPHY.md`, whose wording the maintainer approves |
| What Maxon took from another language, project or paper | `docs/INSPIRATIONS.md` |
| Language server behaviour | `docs/CLI_REFERENCE.md`, Commands › The language server (the requests and messages), and `website/src/content/docs/docs/cli/editor.md`, which is written by hand (how a file's project is found and a project file run) |
| VS Code behaviour | `website/src/content/docs/docs/cli/editor.md` (the extension's page), and `vscode-extension/README.md` and `vscode-extension/CHANGELOG.md` |
| MCP server behaviour (a tool, an argument, an answer, the framing) | `docs/CLI_REFERENCE.md`, Commands › The MCP server, and `website/src/content/docs/docs/cli/mcp-server.md`, which is written by hand |
| A change after which Maxon source that the latest release compiled fails to compile or runs differently | `RELEASE_NOTES.md`: an entry under `## Unreleased` › `### Breaking changes`, with the `Fix:` line that follows it. `release announce` (`tools/release`) writes the site's release notes page from the same file when a release is cut |
| The install scripts | `public/install.sh` / `public/install.ps1`, and the pages listed under [Install and build instructions](#install-and-build-instructions-follow-the-scripts-and-the-repository) |
| The syntax grammar | `vscode-extension/syntaxes/maxon.tmLanguage.json`, which the site reads in place and which is generated from the syntax in `maxon-bin/syntax/` (the site has no copy) |
| How the compiler is built, gated and landed | `website/src/content/docs/docs/cli/compiler-development.md`, from `docs/COMPILER.md`, `docs/RELEASING.md` and `CONTRIBUTING.md` |
| An example program | `examples/*.maxon`, which the Examples page, the home page's hero and the tour read directly — re-range the tour's `TourStep`s when `examples/wc.maxon`'s lines move |
| A snippet of the home page | `website/src/snippets/*.maxon` |

The `getting-started/`, `contributing` and `about` pages are written for this site
and have no upstream source. The `release-notes` page is written from `RELEASE_NOTES.md` by `release announce` (`tools/release`) when a release is cut.

When writing a source:

- Tag Maxon code fences ` ```maxon ` so they highlight; leave shell fences ` ```bash `.
- Keep the agent-facing "how to write Maxon" framing — it's intentional and on-brand. Sections that
  describe this repository rather than the language belong in `notPublished`.

## The programs the pages show are held by the gate

**A marketing page shows a file, never a program of its own text.** `MaxonCode.astro` takes `file`, a program below
`examples/` or `website/src/snippets/`, and an optional `region`: the lines between `// region: <name>` and
`// end region: <name>`, without their common indent. A display of a whole file leaves those marker lines out. The
build fails on a file or a region that is not there. A snippet is a whole program, which the gate's step
`examples and benchmarks` compiles; a region is how a page shows a part of one.

**The tour quotes `examples/wc.maxon` by line range.** Each `TourStep` also gives `starts`, the text its first line
begins with, and the build fails when the line says something else, so an edit that moves the lines is caught. It holds a
range's first line alone: an edit inside a range moves its end with nothing failing, so re-range the tour with the edit.
The program carries no comments, because the tour says so.

**The documents' blocks are checked by the step `samples`** (`tools/gate/suites/samples.maxon`), in every tracked `.md`
and `.mdx` file but those it excludes: the specs and test corpora, the blog's posts, which are dated records, and the
generated pages, whose sources are checked. What a block claims is in its fence:

| Fence | What the block is |
| --- | --- |
| ` ```maxon ` | a whole program, a file of declarations or a file of tests |
| ` ```maxon fragment ` | a part of a program, whose rest is in a `<!-- within:` comment directly above it |
| ` ```maxon error ` | code the compiler refuses, each refusal stated in the block by a comment that begins with its code |
| ` ```stdout ` | what the program of the Maxon block before it prints |

The sync leaves the `<!-- within:` comments out of the generated pages. A marked block is for a `.md` file: a
`.mdx` page holds whole programs. The grammar is in [docs/COMPILER.md](../docs/COMPILER.md), "The samples of the
documents".

## Shared pages

No directory is shared on the site at the moment; `docs/internals/` stays in the repository only. The mechanism stays for the day one is. A shared directory is not synced: **each file in `docs/internals/` is the page itself**, read in
place by the site. There is no copy to regenerate and nothing to drift. `src/shared-docs.ts` does the
sharing, and `SHARED_DOCS` there lists each shared directory and the route it is served under:

- `repositoryDocsLoader` loads the directory into the docs collection alongside `src/content/docs/`, and
  fails the build if a directory under `src/content/docs/` would shadow it.
- `sharedDocsLinks` rewrites the links in a shared page and records the page's route as its `slug`, which
  is how `starlight-links-validator` checks links into and out of it. Starlight's own Markdown transforms
  (heading anchors, asides) reach the directory through `markdown.processedDirs`.

A shared page is one lower-case, hyphenated `.md` file directly in the directory; `index.md` is the
section's front page. It carries its own front matter (`title`, `description`, `sidebar.order`) and no `#`
title, because Starlight renders the title. Its links are written for a reader of the repository:

| Link to | Write | On the site it becomes |
| --- | --- | --- |
| A heading on the same page | `[text](#anchor)` | unchanged |
| Another shared page | `[text](register-allocation.md#anchor)` | that page's route |
| Any other file in the repository | a relative path, e.g. `[text](../CLI_REFERENCE.md#commands)` | its GitHub URL |

A site route (`/docs/…`) is refused, because it is a dead link in the repository, and so is a relative link
to a page or file that does not exist.

## Install and build instructions follow the scripts and the repository

The install commands and paths on this site are the ones `public/install.sh` and
`public/install.ps1` implement: `~/.maxon/bin` and `~/.maxon/stdlib`, `MAXON_INSTALL`, and the
options each script's usage lists. The build-from-source steps are the repository's own
(`README.md`, `CONTRIBUTING.md`): `maxon run build` in a clone, with the latest release installed.

⛔ **Each script holds one GENERATED block, the policy of a release download** (the attempts, the backoff, the answers that are
retried), between the `# >>> generated` and `# <<< generated` lines. The scripts are served on their own and cannot source
`tools/scripts/lib/download.sh` and `download.ps1`, so `tools/sitesync/` copies those libraries' bodies into them and `site --check`
fails on drift. Edit the library and run `./tools/gate.sh site`; never edit the block. The libraries stay in what both can carry: POSIX
`sh` with no `local` for `install.sh`, and ASCII for `install.ps1`.

When either changes, the pages to update are `src/install.ts` (the install commands, which the home
page and `installation.mdx` both render from), `getting-started/installation.mdx`,
`getting-started/first-program.md`, `contributing.md`, and the quickstart in `index.astro`.

⛔ **Release posts and GitHub release notes link to the installation page and carry no install
commands.** Both are published once and never revised, and the commands change between releases.
`release announce` and `release publish` (`tools/release`) write them that way.

⚠ **The compiler prints the install commands too.** `maxon upgrade` gives this host's one-liner when it
refuses an install it does not manage, from `maxon-bin/Upgrade/UpgradeCommand.maxon`. Change it on the
site and change it there as well. `tests/cli/upgrade-refuses-an-unrecognised-layout.maxtest` reads the
one-liner out of `src/install.ts` and fails until the two agree.

## Positioning & copy decisions (keep these consistent)

These are deliberate and easy to undo by accident — preserve them:

- **Motto:** **"*You* Aren't Going To Write It."** (single line), everywhere — hero, page
  `<title>`, OG image, blog post and docs intro blockquotes. **The "You" carries a light
  emphasis** — italic and `text-brand` in the hero and the OG image, italic inside the bold in
  Markdown (`***You* aren't going to write it.**`). It is the contrast the line turns on; a
  plain-weight "You" loses the joke. Plain text where markup is impossible (`<title>`, the blog
  frontmatter `title`). ⛔ **The site does not claim the
  reader will read the code.** No "...You Are Going To Read It.", no "optimized for the
  *reader*", no "designed to be read": the promise is that the code *is reviewable when you
  check it*, not that you will be reading it.
- **Core thesis:** written by AI, for AI — the AI writes the code, so the code has to answer
  for itself, and the language optimizes for *review, not keystrokes*. Whatever a reviewer
  goes looking for is on the page rather than reconstructed.
  Verbosity/explicitness is the product, not a cost. This is the answer to "but it's less
  concise."
- **Maturity:** the project is **early** (pre-1.0). The site must
  **not** imply production-readiness:
  - The header badge reads **"v<latest release> · early preview"**.
  - An **"early preview / breaking changes expected before 1.0"** banner shows on every page.
    On marketing pages it's in `MarketingLayout.astro`; on docs it's a **default `banner`** set
    in `src/content.config.ts` (Starlight's `banner` is per-page frontmatter, so it's defaulted
    in the content schema, not in `astro.config.mjs`).
  - Avoid unverified claims like "fast" or "production".
- **Don't publish invented stats.** No "built in N days" / "N commits" figures. An early
  exploration guessed "~18 days / 224 commits" and it was wrong. The About page's timeline is
  qualitative and traced to real git history (C++ → Zig → C# bootstrap compilers →
  self-hosted); keep it that way.
- **"Free and open source"** is a featured selling point (a feature card and the footer). Keep
  GitHub and clone links pointed at `https://github.com/maxon-lang/maxon`.

## Generated assets

- **OG image** (`public/og.png`) is generated, not hand-edited. Edit `scripts/make-og.mjs` and
  run `node scripts/make-og.mjs` to regenerate, then commit the PNG. It carries the motto and
  must stay in sync with the hero copy.
- **Favicon / logo** reuse the diamond-"M" mark from the compiler's VS Code extension.

## Gotchas worth remembering

- **Editor errors from `node_modules`:** if VS Code's Problems panel shows TypeScript errors
  inside dependencies, that's the TS server walking `node_modules`. `tsconfig.json` already
  sets `skipLibCheck` and scopes `include` to `src/**`. The real check is `npx astro check`
  (and `npm run build`), not the editor panel.
- **Local preview + the Docker browser:** the Playwright MCP browser runs in a container and
  can't reach host `localhost`. To screenshot a local preview, run
  `npx astro preview --host 0.0.0.0` and navigate via the host's LAN IP, not `localhost`.
  Simpler: just open `localhost:4321` in your own browser.
- **Always `npm run build` before pushing.** A push only builds, but a red build on `main` is a
  release that cannot deploy: the site ships from the release tag (or a manual `workflow_dispatch`), and
  it ships whatever builds there. `npx astro check` should report 0 errors too.
