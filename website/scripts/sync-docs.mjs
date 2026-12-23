// Generate the site's reference pages from the repository's own documentation, and the error-code page from the
// compiler's diagnostic tables (`maxon-bin/diag/codes.tsv` and `messages.tsv`). It writes no compiler source: the MCP
// instructions and the breaking-change data return as generators of `tools/gen/` with the MCP server and the breaking-change report.
// It also writes the release-download policy of `tools/scripts/lib/download.sh` and `download.ps1` into the two installers
// (`public/install.sh`, `public/install.ps1`), which are served on their own and cannot source them.
//
//     node website/scripts/sync-docs.mjs           # rewrite the outputs
//     node website/scripts/sync-docs.mjs --check   # report drift, change nothing (exit 1 if any)
//
// A page keeps its front matter and has its body replaced: `title`/`description`/`sidebar` are written
// for the site and exist nowhere else, while the prose belongs to the source and is never edited here.
//
// Every rule below FAILS CLOSED, and every problem is reported before anything is written. A heading no
// page claims, a link to a heading that does not exist, or a page file no source produces would each
// otherwise publish something wrong without a sound — prose silently dropped, a dead anchor, or a stale
// hand-written page.

import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { basename, dirname, join, relative, resolve } from 'node:path';

const websiteDir = join(dirname(fileURLToPath(import.meta.url)), '..');
const repoRoot = join(websiteDir, '..');
const CONTENT_DIR = 'src/content/docs';
// The docs pages sit one directory down in the content collection, so Starlight serves them under /docs/.
const DOCS_DIR = 'docs';
const docsCollectionDir = `${CONTENT_DIR}/${DOCS_DIR}`;
const contentFromRepo = relative(repoRoot, join(websiteDir, CONTENT_DIR)).replace(/\\/g, '/');
const PAGES_DIR = 'src/pages';
const PUBLIC_DIR = 'public';
// Served by starlight-blog, with no file of its own.
const BLOG_INDEX_ROUTE = '/blog/';
// Starlight gives a page's title this id.
const TITLE_ANCHOR = '_top';
// A route that is not markdown the sync reads (a marketing page, a public file): it exists, and no anchor into it can be checked.
const HEADINGS_UNSEEN = Symbol('headings unseen');
const SOURCES_DIR = 'docs';
const FRONT_MATTER_FENCE = '---\n';

// The text between a source's H1 and its first `## `, claimable like a section.
const PREAMBLE = Symbol('preamble');
// Every part of the source that `notPublished` does not name, in source order, headings kept.
const EVERY_SECTION = Symbol('every section');
// A page path always ends in `.md`, so this owner cannot be mistaken for one.
const NOT_PUBLISHED = 'notPublished';

const AGENT_RULES_SOURCE = 'docs/WRITING_MAXON_CODE.md';

// Page paths are relative to the docs collection. A page listing exactly one `## ` heading omits that
// heading and promotes the headings under it one level: the page title already names the section, and
// Starlight's table of contents starts at `##`.
const SOURCES = [
  {
    source: 'docs/CLI_REFERENCE.md',
    pages: [
      { page: 'cli/index.md', sections: [PREAMBLE, 'Commands'] },
      { page: 'cli/project-structure.md', sections: ['Project Structure'] },
      { page: 'cli/targets.md', sections: ['Targets'] },
    ],
    notPublished: [],
  },
  {
    source: 'docs/LANGUAGE_REFERENCE.md',
    pages: [
      { page: 'language/overview.md', sections: [PREAMBLE, 'Program Structure', 'Lexical Elements'] },
      { page: 'language/types.md', sections: ['Types'] },
      { page: 'language/ranged-typealiases.md', sections: ['Ranged Type Aliases'] },
      { page: 'language/composite-types.md', sections: ['Composite Types', 'Tuples'] },
      { page: 'language/enums-unions.md', sections: ['Enums', 'Raw-Value Enums', 'Unions'] },
      { page: 'language/variables.md', sections: ['Variables'] },
      { page: 'language/functions.md', sections: ['Functions'] },
      { page: 'language/expressions.md', sections: ['Expressions'] },
      { page: 'language/statements.md', sections: ['Statements'] },
      { page: 'language/error-handling.md', sections: ['Error Handling'] },
      { page: 'language/testing.md', sections: ['Testing'] },
      { page: 'language/namespaces.md', sections: ['Namespaces'] },
      { page: 'language/async.md', sections: ['Concurrency'] },
      { page: 'language/build-system.md', sections: ['Build System'] },
      { page: 'language/ownership-and-borrowing.md', sections: ['Ownership and Borrowing'] },
      { page: 'language/memory-model.md', sections: ['Memory Model', 'Code Generation'] },
      {
        page: 'language/patterns-and-errors.md',
        sections: ['Common Patterns', 'Common Errors', 'Best Practices for AI Agents'],
      },
    ],
    notPublished: ['The Runtime Tier'],
  },
  {
    source: 'docs/BUILTINS_gen.md',
    pages: [{ page: 'stdlib/builtins.md', sections: EVERY_SECTION }],
    notPublished: [],
  },
  {
    source: 'docs/STDLIB_REFERENCE.md',
    pages: [
      { page: 'stdlib/index.md', sections: ['Overview', 'Core Functions'] },
      { page: 'stdlib/text.md', sections: ['String', 'Character', 'Ascii', 'Unicode', 'CharacterSet', 'Strconv', 'Markdown'] },
      {
        page: 'stdlib/collections.md',
        sections: ['Array', 'List', 'Map', 'Set', 'Cell', 'Table', 'Option', 'FixedArray', 'Range', 'Iterators', 'Interfaces'],
      },
      {
        page: 'stdlib/io.md',
        sections: ['File', 'FilePath', 'Directory', 'Console', 'Stream', 'CommandLine', 'Log', 'Process', 'Subprocess', 'SharedMemory', 'Pid Space', 'Debuggee', 'Sampler'],
      },
      { page: 'stdlib/process-management.md', sections: ['Process Management'] },
      { page: 'stdlib/interrupts.md', sections: ['Interrupts'] },
      { page: 'stdlib/network.md', sections: ['TcpClient', 'TcpListener', 'TlsClient', 'TlsListener', 'TlsStream', 'TlsError', 'HttpClient', 'HttpServer', 'URL'] },
      { page: 'stdlib/data.md', sections: ['Json', 'Base64', 'Hex', 'Pem', 'Der', 'Key material', 'Sha2', 'Hmac', 'Hkdf', 'Rsa', 'AesGcm', 'ChaCha20Poly1305', 'X25519', 'Ed25519', 'EcdhP256', 'Ecdsa', 'EcdsaP256', 'EcdsaP384', 'X509', 'Hasher'] },
      { page: 'stdlib/runtime.md', sections: ['Clock', 'Scheduler', 'HeapStats', 'Reply', 'Random', 'Math', 'Primitive Extensions'] },
      { page: 'stdlib/testing.md', sections: ['Testing'] },
      { page: 'stdlib/build.md', sections: ['Build'] },
    ],
    notPublished: [],
  },
  {
    source: 'docs/BNF_SYNTAX.md',
    pages: [{ page: 'spec/bnf-syntax.md', sections: EVERY_SECTION }],
    notPublished: [],
  },
  {
    source: AGENT_RULES_SOURCE,
    pages: [{ page: 'best-practices/writing-maxon-code.md', sections: EVERY_SECTION }],
    // It describes this repository's build, which a reader who installed `maxon` does not have.
    notPublished: ['Building and Testing'],
  },
  {
    source: 'docs/BEST_PRACTICES.md',
    pages: [{ page: 'best-practices/best-practices.md', sections: EVERY_SECTION }],
    notPublished: [],
  },
];

const ERROR_CODES_PAGE = 'cli/error-codes.md';
const ERROR_CODE_REGISTRY = 'maxon-bin/diag/codes.tsv';
const ERROR_CODE_REGISTRY_LINK = '../' + ERROR_CODE_REGISTRY;
const ERROR_MESSAGES_SOURCE = 'maxon-bin/diag/messages.tsv';
// Top-level repository directories whose backticked paths in `docs/**/*.md` and `messages.tsv` must exist in the tree.
const REPO_PATH_PREFIXES = ['maxon-bin/', 'runtime/', 'stdlib/', 'docs/', 'tools/', 'specs/', 'tests/', 'website/', 'vscode-extension/'];
// Build-output directory under a tracked tree: skipped by prefix rule so clean checkouts and built trees agree.
const BUILD_OUTPUT_PREFIX = 'maxon-bin/.maxon';
// Append-only historical measurement logs whose rows record paths as they existed on the date each row was taken.
const HISTORICAL_DOCS = new Set(['docs/optimization-log.md', 'docs/emitted-code-roadmap.md']);
// The stage bands are the ones the header of codes.tsv names ("the stage digit is 1 lexer, 2 parser, ...").
const STAGE_BANDS_SOURCE = ERROR_CODE_REGISTRY;

// Every file in these directories must be a page this script produces; anything else is hand-written
// content that no sync would ever correct.
const GENERATED_DIRS = ['cli', 'language', 'stdlib', 'spec', 'best-practices'];

// The pages of a generated directory that are written by hand, because no document of the repository is their source.
const HAND_WRITTEN_PAGES = new Set([
  'cli/compiler-development.md',
  'cli/debugging.md',
  'cli/editor.md',
  'cli/mcp-server.md',
]);

// Documents with no page of their own. A link into one of them with an anchor has nowhere true to point.
const UNPUBLISHED_DOC_ROUTES = {
  'QUICK_REFERENCE.md': '/docs/language/overview/',
  'STYLE_GUIDE.md': '/docs/best-practices/writing-maxon-code/',
};

// Prose that still names this checkout. A reader installed `maxon` and runs it by name.
const REWRITES = [
  [/`\.\/maxon-bin\/\.maxon\/maxon(\.exe)?`/g, '`maxon`'],
  [/`AGENTS\.md` and `docs\/STYLE_GUIDE\.md#comments`/g, "the compiler repository's own style guide"],
  [/See \[STYLE_GUIDE\.md\]\(STYLE_GUIDE\.md#comments\)\./g, "See the compiler repository's style guide."],
  [/the `documenter` skill/g, 'a dedicated documentation step'],
];

const applyRewrites = (text) => REWRITES.reduce((result, [pattern, replacement]) => result.replace(pattern, replacement), text);

const problems = [];
const fail = (message) => problems.push(message);

// Heading ids come from the markdown processor the site builds with, configured as Starlight configures
// it: smart punctuation and directives both change a heading's text, and so its slug. Anchors written in
// a source file follow GitHub's rendering, which has neither.
async function loadRenderers() {
  const astroEntry = fileURLToPath(import.meta.resolve('astro'));
  const satteriEntry = createRequire(astroEntry).resolve('@astrojs/markdown-satteri');
  const { createSatteriMarkdownProcessor } = await import(pathToFileURL(satteriEntry).href);
  const starlightSatteri = new URL('./integrations/satteri.js', import.meta.resolve('@astrojs/starlight'));
  const { satteriDirectivesRestoration } = await import(starlightSatteri.href);

  const site = await createSatteriMarkdownProcessor({
    syntaxHighlight: false,
    features: { directive: true },
    mdastPlugins: [satteriDirectivesRestoration()],
  });
  const github = await createSatteriMarkdownProcessor({
    syntaxHighlight: false,
    features: { smartPunctuation: false },
  });

  return {
    siteHeadings: async (text) => (await site.render(text)).metadata.headings,
    githubHeadings: async (text) => (await github.render(text)).metadata.headings,
  };
}

const readText = (path) => readFileSync(path, 'utf-8').replace(/\r\n/g, '\n');
const readRepoText = (rel) => readText(join(repoRoot, rel));

// ATX headings and fenced-code membership per line. The result is checked against the markdown parser
// wherever it matters, so a construct this scanner misreads is reported rather than mis-split.
function scanMarkdown(lines) {
  const headings = [];
  const fenced = [];
  let fence = null;

  lines.forEach((line, index) => {
    const fenceMatch = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line);

    if (fence) {
      fenced.push(true);
      const closes = fenceMatch && fenceMatch[1][0] === fence[0] && fenceMatch[1].length >= fence.length && fenceMatch[2].trim() === '';
      if (closes) fence = null;
      return;
    }

    if (fenceMatch && !(fenceMatch[1][0] === '`' && fenceMatch[2].includes('`'))) {
      fenced.push(true);
      fence = fenceMatch[1];
      return;
    }

    fenced.push(false);
    const heading = /^ {0,3}(#{1,6})(?:[ \t]+(.*?))?(?:[ \t]+#+)?[ \t]*$/.exec(line);
    if (heading) headings.push({ index, depth: heading[1].length, text: (heading[2] ?? '').trim() });
  });

  return { headings, fenced };
}

// Each scanned heading is rendered on its own to learn the text the parser gives it, so a heading the
// scanner missed cannot be hidden by one it invented at the same depth.
async function firstDisagreement(scanned, parsed, renderHeadings) {
  const count = Math.max(scanned.length, parsed.length);
  for (let i = 0; i < count; i += 1) {
    const alone = scanned[i] ? (await renderHeadings(`${'#'.repeat(scanned[i].depth)} ${scanned[i].text}`))[0] : undefined;
    if (scanned[i]?.depth !== parsed[i]?.depth || alone?.text !== parsed[i]?.text) {
      const ours = scanned[i] ? `line ${scanned[i].index + 1} "${'#'.repeat(scanned[i].depth)} ${scanned[i].text}"` : 'nothing';
      const theirs = parsed[i] ? `h${parsed[i].depth} "${parsed[i].text}"` : 'nothing';
      return `heading #${i + 1}: the scanner sees ${ours}, the markdown parser sees ${theirs}`;
    }
  }
  return null;
}

// Backtick code-span ranges, paired as CommonMark pairs them: a run closes only on a run of equal length.
function codeSpanRanges(line) {
  const ranges = [];
  let i = 0;

  while (i < line.length) {
    if (line[i] !== '`') {
      i += 1;
      continue;
    }

    let runEnd = i;
    while (line[runEnd] === '`') runEnd += 1;
    const run = runEnd - i;

    let search = runEnd;
    let closed = false;
    while (search < line.length) {
      if (line[search] !== '`') {
        search += 1;
        continue;
      }
      let closeEnd = search;
      while (line[closeEnd] === '`') closeEnd += 1;
      if (closeEnd - search === run) {
        ranges.push([i, closeEnd]);
        i = closeEnd;
        closed = true;
        break;
      }
      search = closeEnd;
    }

    if (!closed) i = runEnd;
  }

  return ranges;
}

const insideRanges = (ranges, offset) => ranges.some(([start, end]) => offset >= start && offset < end);

const isBlank = (lines) => lines.every((line) => line.trim() === '');

// Leading/trailing blank lines and a closing thematic break go: the break separates sections in the
// source, and at the end of a page or between two parts it separates nothing.
function trimPart(lines, fenced, start, end) {
  let first = start;
  let last = end;

  for (;;) {
    while (first < last && lines[first].trim() === '') first += 1;
    while (last > first && lines[last - 1].trim() === '') last -= 1;

    const closesWithBreak =
      last > first && !fenced[last - 1] && /^ {0,3}([-*_])( *\1){2,} *$/.test(lines[last - 1]) && (last - 1 === first || lines[last - 2].trim() === '');
    if (!closesWithBreak) break;
    last -= 1;
  }

  return { first, last };
}

const describePart = (key) => (key === PREAMBLE ? 'the preamble (the text between the H1 and the first ## heading)' : `"## ${key}"`);

// `rel` is relative to the content collection or to the pages directory, which both serve from the site's root.
function routeOf(rel) {
  const withoutExtension = rel.replace(/\.(mdx?|astro)$/, '');
  if (withoutExtension === 'index') return '/';
  return '/' + (withoutExtension.endsWith('/index') ? withoutExtension.slice(0, -'index'.length) : withoutExtension + '/');
}

const routeOfDocsPage = (pageRel, slug) => routeOf(`${DOCS_DIR}/${pageRel}`) + (slug === null ? '' : '#' + slug);

// Every file under `dir` of the website, as a `/`-separated path relative to it.
function filesUnder(dir) {
  return readdirSync(join(websiteDir, dir), { withFileTypes: true }).flatMap((entry) =>
    entry.isDirectory() ? filesUnder(`${dir}/${entry.name}`).map((rel) => `${entry.name}/${rel}`) : [entry.name],
  );
}

async function modelSource(spec, renderers) {
  const text = readRepoText(spec.source);
  const lines = text.split('\n');
  const { headings, fenced } = scanMarkdown(lines);

  const parsed = await renderers.githubHeadings(text);
  const disagreement = await firstDisagreement(headings, parsed, renderers.githubHeadings);
  if (disagreement) {
    fail(`${spec.source}: ${disagreement}. Write the heading as a plain ATX heading outside any block.`);
    return null;
  }
  headings.forEach((heading, i) => (heading.sourceSlug = parsed[i].slug));

  const titles = headings.filter((heading) => heading.depth === 1);
  if (titles.length !== 1 || headings[0] !== titles[0] || !isBlank(lines.slice(0, titles[0].index))) {
    fail(`${spec.source}: must open with its one "# " title, which becomes the page title (found ${titles.length} H1 heading(s))`);
    return null;
  }

  const sectionHeadings = headings.filter((heading) => heading.depth === 2);
  const parts = [{ key: PREAMBLE, start: titles[0].index + 1, end: sectionHeadings[0]?.index ?? lines.length }];
  sectionHeadings.forEach((heading, i) => {
    parts.push({ key: heading.text, start: heading.index, end: sectionHeadings[i + 1]?.index ?? lines.length });
  });

  const partsByKey = new Map();
  for (const part of parts) {
    if (partsByKey.has(part.key)) {
      fail(`${spec.source}: ${describePart(part.key)} appears more than once, so a page cannot claim it by name`);
      return null;
    }
    const { first, last } = trimPart(lines, fenced, part.start, part.end);
    part.first = first;
    part.last = last;
    part.blank = first === last;
    part.headings = headings.filter((heading) => heading.depth > 1 && heading.index >= first && heading.index < last);
    partsByKey.set(part.key, part);
  }

  const owner = new Map();
  const claim = (key, claimant) => {
    const part = partsByKey.get(key);
    if (!part || part.blank) {
      fail(`${spec.source}: ${claimant} lists ${describePart(key)}, which the source does not have`);
      return;
    }
    if (owner.has(key)) {
      fail(`${spec.source}: ${describePart(key)} is claimed by both ${owner.get(key)} and ${claimant}`);
      return;
    }
    owner.set(key, claimant);
  };

  for (const key of spec.notPublished) claim(key, NOT_PUBLISHED);

  const everySectionPages = spec.pages.filter((page) => page.sections === EVERY_SECTION);
  if (everySectionPages.length > 0 && spec.pages.length > 1) {
    fail(`${spec.source}: a page taking EVERY_SECTION must be the source's only page`);
    return null;
  }

  for (const page of spec.pages) {
    if (page.sections !== EVERY_SECTION) for (const key of page.sections) claim(key, page.page);
  }

  for (const part of parts) {
    if (owner.has(part.key) || part.blank) continue;
    if (everySectionPages.length === 1) {
      owner.set(part.key, everySectionPages[0].page);
    } else {
      fail(`${spec.source}: ${describePart(part.key)} is not claimed by any page and is not listed in notPublished`);
    }
  }

  return { spec, lines, headings, parts, partsByKey, owner };
}

const anchorsOf = (headings) => new Set([TITLE_ANCHOR, ...headings.map((heading) => heading.slug)]);

// Builds each page's body with its headings, indexes every source heading's anchor to where it lands, and enters each
// page's route in `site.routes` with the anchors its headings produce.
async function assemblePages(model, renderers, site) {
  const { spec, lines, headings, parts, partsByKey, owner } = model;
  model.anchors = new Map();
  model.pages = [];

  for (const page of spec.pages) {
    const keys = page.sections === EVERY_SECTION ? parts.filter((part) => owner.get(part.key) === page.page).map((part) => part.key) : page.sections;
    const headingKeys = page.sections === EVERY_SECTION ? [] : keys.filter((key) => key !== PREAMBLE);
    const titleSection = headingKeys.length === 1 ? headingKeys[0] : null;
    const route = routeOfDocsPage(page.page, null);

    // Each body line with the source line it came from, so a problem in the page is reported where the source says it.
    const bodyLines = [];
    const expected = [];

    for (const key of keys) {
      const part = partsByKey.get(key);
      if (!part || owner.get(key) !== page.page) continue;

      const block = [];
      for (let index = part.first; index < part.last; index += 1) {
        const heading = part.headings.find((candidate) => candidate.index === index);

        if (heading && key === titleSection && heading.depth === 2) {
          model.anchors.set(heading.sourceSlug, { page: page.page, slug: null });
          continue;
        }

        if (heading && key === titleSection) {
          block.push({ text: lines[index].replace(/^( {0,3})#/, '$1'), line: index + 1 });
          expected.push({ heading, depth: heading.depth - 1 });
          continue;
        }

        if (heading) expected.push({ heading, depth: heading.depth });
        block.push({ text: lines[index], line: index + 1 });
      }

      while (block.length > 0 && block[0].text.trim() === '') block.shift();
      while (block.length > 0 && block[block.length - 1].text.trim() === '') block.pop();
      if (block.length === 0) continue;

      block[0] = { ...block[0], text: block[0].text.trimStart() };
      block[block.length - 1] = { ...block[block.length - 1], text: block[block.length - 1].text.trimEnd() };
      if (bodyLines.length > 0) bodyLines.push({ text: '', line: null });
      bodyLines.push(...block);
    }

    const body = applyRewrites(bodyLines.map((bodyLine) => bodyLine.text).join('\n'));
    if (body.split('\n').length !== bodyLines.length) throw new Error(`${page.page}: a rewrite changed the number of lines, so the page's lines no longer name their source lines`);

    const rendered = await renderers.siteHeadings(body);
    const disagreement = await firstDisagreement(
      expected.map(({ heading, depth }) => ({ index: heading.index, depth, text: applyRewrites(heading.text) })),
      rendered,
      renderers.siteHeadings,
    );
    if (disagreement) {
      fail(`${page.page} (from ${spec.source}): assembling the page changed its headings — ${disagreement} (line numbers are the source's)`);
      expected.forEach(({ heading }) => model.anchors.set(heading.sourceSlug, { page: page.page, slug: null, failed: true }));
      site.routes.set(route, null);
      continue;
    }

    expected.forEach(({ heading }, i) => model.anchors.set(heading.sourceSlug, { page: page.page, slug: rendered[i].slug }));
    site.routes.set(route, anchorsOf(rendered));
    model.pages.push({ page: page.page, route, body, sourceLines: bodyLines.map((bodyLine) => bodyLine.line) });
  }

  headings.filter((heading) => heading.depth === 1).forEach((heading) => model.anchors.set(heading.sourceSlug, { page: spec.pages[0].page, slug: null }));

  for (const part of parts) {
    if (owner.get(part.key) !== NOT_PUBLISHED) continue;
    for (const heading of part.headings) model.anchors.set(heading.sourceSlug, { page: null, slug: null, unpublished: part.key });
  }
}

const splitAnchor = (target) => {
  const hashAt = target.indexOf('#');
  return hashAt === -1 ? [target, null] : [target.slice(0, hashAt), target.slice(hashAt + 1)];
};

const EXTERNAL_LINK = /^[a-z][a-z0-9+.-]*:/i;

// The Error Codes page is linked through the file it is generated from, which is also where a reader of
// the repository finds the codes; the anchor is the lower-cased code.
function errorCodeRoute(target, anchor, where, site) {
  if (anchor === null) return routeOfDocsPage(ERROR_CODES_PAGE, null);

  const slug = site.errorCodeSlugs.get(anchor);
  if (slug === undefined) {
    fail(`${where}: "${target}" names no code the registry declares (write the code in lower case, e.g. #e3014)`);
    return null;
  }
  return routeOfDocsPage(ERROR_CODES_PAGE, slug);
}

// The route of a section of a source: the page the section map puts the heading on, and the anchor the heading has there.
function sourceRoute(target, from, where, site) {
  const [file, anchor] = splitAnchor(target);

  if (file === ERROR_CODE_REGISTRY_LINK) return errorCodeRoute(target, anchor, where, site);

  if (file !== '' && !/^[A-Za-z0-9_-]+\.md$/.test(file)) {
    fail(`${where}: the relative link "${target}" has no route on the site`);
    return null;
  }

  // A source that already failed maps to null, and its problem is reported.
  const targetModel = file === '' ? from.model : site.modelsByFile.get(file);
  if (targetModel === null) return null;

  if (targetModel === undefined) {
    const route = UNPUBLISHED_DOC_ROUTES[file];
    if (!route) {
      fail(`${where}: "${target}" links ${file}, which is not a synced source and has no route mapped`);
      return null;
    }
    if (anchor !== null) {
      fail(`${where}: "${target}" links into ${file}, which has no page of its own to hold that anchor`);
      return null;
    }
    return route;
  }

  if (anchor === null) return routeOfDocsPage(targetModel.spec.pages[0].page, null);

  const landing = targetModel.anchors.get(anchor);
  if (!landing) {
    fail(`${where}: "${target}" names an anchor no heading in ${targetModel.spec.source} produces`);
    return null;
  }
  if (landing.failed) return null;
  if (landing.unpublished !== undefined) {
    fail(`${where}: "${target}" links into ${describePart(landing.unpublished)}, which is not published`);
    return null;
  }
  return routeOfDocsPage(landing.page, landing.slug);
}

// The route a link leads to, or null once its problem is reported. A source is read in the repository too, where a site
// route is a dead link, so it links a generated page through its source; a hand-written page is served as written, so it
// links every page by its route.
function routeOfLink(target, from, where, site) {
  if (target.startsWith('/')) {
    if (from.model !== undefined && GENERATED_DIRS.some((dir) => target.startsWith(`/${DOCS_DIR}/${dir}/`))) {
      fail(`${where}: "${target}" is a route to a generated page — link its source instead (#anchor, FILE.md#anchor, or ${ERROR_CODE_REGISTRY_LINK}#eXXXX)`);
      return null;
    }
    return target;
  }

  if (from.model !== undefined) return sourceRoute(target, from, where, site);
  if (target.startsWith('#')) return from.route + target;

  fail(`${where}: "${target}" is a relative link on a hand-written page, which the sync does not rewrite — link a page by its route (/docs/…/) and a heading of this page by #anchor`);
  return null;
}

// Where a heading with this anchor is, for a link that names it on the wrong page.
function routesHolding(anchor, site) {
  const holders = new Set();
  for (const [route, anchors] of site.routes) {
    if (anchors instanceof Set && anchors.has(anchor)) holders.add(`${route}#${anchor}`);
  }
  for (const model of site.modelsByFile.values()) {
    const landing = model?.anchors.get(anchor);
    if (landing?.page) holders.add(routeOfDocsPage(landing.page, landing.slug));
  }
  return [...holders];
}

function checkRoute(route, target, where, site) {
  const [path, anchor] = splitAnchor(route);
  const anchors = site.routes.get(path);

  if (anchors === undefined) {
    fail(`${where}: "${target}" leads to ${path}, which no page of the site serves`);
    return;
  }
  // A page whose headings failed is reported already.
  if (anchor === null || anchors === null) return;

  if (anchors === HEADINGS_UNSEEN) {
    fail(`${where}: "${target}" names an anchor on ${path}, whose headings the sync cannot read — link the page without one`);
    return;
  }
  if (!anchors.has(anchor)) {
    const holders = routesHolding(anchor, site);
    fail(`${where}: "${target}" names #${anchor}, which no heading of ${path} produces${holders.length > 0 ? ` — the heading is at ${holders.join(', ')}` : ''}`);
  }
}

// The one place a link of a page is decided: every link of a generated page and of a hand-written page comes here, and
// fails the sync unless the page it leads to exists and has the heading it names. A generated page is written with the
// result; a hand-written page is checked, and must already say it.
function resolveLink(target, from, where, site) {
  if (EXTERNAL_LINK.test(target)) return target;

  site.linksResolved += 1;
  const route = routeOfLink(target, from, where, site);
  if (route === null) return target;

  checkRoute(route, target, where, site);
  const [path, anchor] = splitAnchor(route);
  return path === from.route ? '#' + (anchor ?? TITLE_ANCHOR) : route;
}

// `from` is the page the body is: its route, and the model of its source, `undefined` for a hand-written page.
// `whereOf` names the line of a body line for a problem.
function resolveLinks(body, from, whereOf, site) {
  const lines = body.split('\n');
  const { fenced } = scanMarkdown(lines);

  return lines
    .map((line, index) => {
      if (fenced[index]) return line;

      const definition = /^( {0,3}\[[^\]]+\]:[ \t]*)(\S+)(.*)$/.exec(line);
      if (definition) return definition[1] + resolveLink(definition[2], from, whereOf(index), site) + definition[3];

      const spans = codeSpanRanges(line);
      return line.replace(/\]\(([^()\s]+)((?:\s+"[^"]*")?)\)/g, (whole, target, title, offset) =>
        insideRanges(spans, offset) ? whole : '](' + resolveLink(target, from, whereOf(index), site) + title + ')',
      );
    })
    .join('\n');
}

function readStageBands() {
  const bands = new Map();
  const header = readRepoText(STAGE_BANDS_SOURCE).split('\n').find((line) => line.startsWith('#') && line.includes('the stage digit is '));
  if (!header) {
    fail(`${STAGE_BANDS_SOURCE}: no header line naming the stage digits ("the stage digit is 1 lexer, ...")`);
    return bands;
  }
  for (const band of header.slice(header.indexOf('the stage digit is ') + 'the stage digit is '.length).split(',')) {
    const named = /^\s*(\d) (.+?)\s*$/.exec(band);
    if (!named) {
      fail(`${STAGE_BANDS_SOURCE}: "${band.trim()}" is not a stage band ("<digit> <stage>")`);
      continue;
    }
    bands.set(named[1], { name: named[2][0].toUpperCase() + named[2].slice(1), scope: null });
  }
  if (bands.size === 0) fail(`${STAGE_BANDS_SOURCE}: the header names no stage band`);
  return bands;
}

const tsvRows = (rel) =>
  readRepoText(rel)
    .split('\n')
    .map((line, index) => ({ fields: line.split('\t'), line: index + 1, text: line }))
    .filter((row) => row.text !== '' && !row.text.startsWith('#'));

// TIER_NOTES is what the error codes' page says of a code of each tier of codes.tsv: every compile checks a build code.
const TIER_NOTES = {
  build: '',
  lint: 'A lint rule: `maxon lint`, `maxon spec-test` and the language server report it, and `build`, `check` and `fix` leave it out.',
};

// A code's documentation is its meaning in codes.tsv, then what its tier says of the compiles that check it, then the
// messages messages.tsv gives it, as the compiler words them.
function readRegistry() {
  const messages = new Map();
  for (const row of tsvRows(ERROR_MESSAGES_SOURCE)) {
    if (row.fields.length < 3) {
      fail(`${ERROR_MESSAGES_SOURCE}:${row.line}: not a row of function, constant and template`);
      continue;
    }
    if (!messages.has(row.fields[1])) messages.set(row.fields[1], []);
    messages.get(row.fields[1]).push(row.fields[2]);
  }

  const cases = [];
  for (const row of tsvRows(ERROR_CODE_REGISTRY)) {
    const [constant, code, maxonCase, , meaning, tier] = row.fields;
    if (row.fields.length < 6 || !/^E\d{4}$/.test(code ?? '') || !Object.hasOwn(TIER_NOTES, tier ?? '')) {
      fail(`${ERROR_CODE_REGISTRY}:${row.line}: not a row of constant, code, maxon, halts, meaning and tier (build or lint)`);
      continue;
    }
    const name = maxonCase !== '-' ? maxonCase : constant.replace(/^Err/, '').replace(/^./, (c) => c.toLowerCase());
    const doc = [meaning];
    if (TIER_NOTES[tier] !== '') doc.push('', TIER_NOTES[tier]);
    const worded = messages.get(constant) ?? [];
    if (worded.length > 0) {
      doc.push('', 'The compiler reports it as:', '');
      for (const text of worded) doc.push('- `' + text.replace(/`/g, "'") + '`');
    }
    cases.push({ name, code, doc, line: row.line });
  }

  const seen = new Map();
  for (const entry of cases) {
    if (seen.has(entry.code)) fail(`${ERROR_CODE_REGISTRY}: ${entry.code} is declared on lines ${seen.get(entry.code)} and ${entry.line}`);
    else seen.set(entry.code, entry.line);
  }
  return cases;
}

// Registry comments are plain prose with backtick code, not markdown: everything outside a code span is
// escaped so it renders as written.
function escapeProse(text) {
  const spans = codeSpanRanges(text);
  let out = '';

  for (let i = 0; i < text.length; i += 1) {
    const span = spans.find(([start]) => start === i);
    if (span) {
      out += text.slice(span[0], span[1]);
      i = span[1] - 1;
      continue;
    }
    // `:` before a letter opens a directive, which Starlight's markdown enables.
    const special = /[\\`*_[\]<>#|~&]/.test(text[i]) || (text[i] === ':' && /[A-Za-z]/.test(text[i + 1] ?? ''));
    out += special ? '\\' + text[i] : text[i];
  }

  // A block opening like a list marker would become a list.
  return out.replace(/^[-+=]/, '\\$&').replace(/^(\d+)([.)])/, '$1\\$2');
}

// A `//` line with no text separates paragraphs; a line opening with `- ` or `* ` starts a list item,
// and the lines after it continue that item until the next item or paragraph break.
function docToMarkdown(docLines) {
  const blocks = [];
  let paragraph = null;
  let list = null;

  const flush = () => {
    if (paragraph) blocks.push(escapeProse(paragraph.join(' ')));
    if (list) blocks.push(list.map((item) => '- ' + escapeProse(item.join(' '))).join('\n'));
    paragraph = null;
    list = null;
  };

  for (const raw of docLines) {
    const line = raw.trim();

    if (line === '') {
      flush();
      continue;
    }

    const item = /^[-*]\s+(.*)$/.exec(line);
    if (item) {
      if (paragraph) flush();
      list ??= [];
      list.push([item[1]]);
      continue;
    }

    if (list) list[list.length - 1].push(line);
    else (paragraph ??= []).push(line);
  }

  flush();
  return blocks.join('\n\n');
}

function errorCodesBody() {
  const bands = readStageBands();
  const cases = readRegistry().sort((a, b) => a.code.localeCompare(b.code));

  const sections = [
    'Every diagnostic the compiler reports carries a code, as in `error E3014: path:line:column: message`. ' +
      'The leading digit names the compilation stage that raised it. This page lists every code the compiler ' +
      'defines, grouped by stage, with what it refuses and the messages it reports it with (maxon-bin/diag/codes.tsv and messages.tsv).',
  ];

  for (const [digit, band] of [...bands].sort(([a], [b]) => a.localeCompare(b))) {
    const members = cases.filter((entry) => entry.code[1] === digit);
    if (members.length === 0) continue;

    const scope = band.scope === null ? [] : [band.scope[0].toUpperCase() + band.scope.slice(1) + '.'];
    sections.push([`## ${band.name} (E${digit}xxx)`, ...scope].join('\n\n'));

    for (const entry of members) sections.push(`### ${entry.code} — \`${entry.name}\`\n\n${docToMarkdown(entry.doc)}`);
  }

  for (const entry of cases) {
    if (!bands.has(entry.code[1])) fail(`${ERROR_CODE_REGISTRY}:${entry.line}: ${entry.code} has a leading digit no stage band in ${STAGE_BANDS_SOURCE} names`);
  }

  return sections.join('\n\n');
}

// `contentRel` is relative to the content collection.
function frontMatterOf(contentRel) {
  let page;
  try {
    page = readText(join(websiteDir, CONTENT_DIR, contentRel));
  } catch {
    fail(`${contentRel}: the page does not exist — create it with front matter (title, description, sidebar.order)`);
    return null;
  }

  const fenceAt = page.startsWith(FRONT_MATTER_FENCE) ? page.indexOf('\n' + FRONT_MATTER_FENCE, FRONT_MATTER_FENCE.length) : -1;
  if (fenceAt === -1) {
    fail(`${contentRel}: no front matter — this script replaces bodies and never writes a page's title`);
    return null;
  }
  return { current: page, frontMatter: page.slice(0, fenceAt + 1 + FRONT_MATTER_FENCE.length) };
}

// Every page of the content collection the sync does not produce, with its route entered in `site.routes`.
async function readHandWrittenPages(produced, renderers, site) {
  const pages = [];

  for (const contentRel of filesUnder(CONTENT_DIR)) {
    if (produced.has(contentRel)) continue;
    if (!/^([a-z0-9]+(-[a-z0-9]+)*\/)*[a-z0-9]+(-[a-z0-9]+)*\.mdx?$/.test(contentRel)) {
      fail(`${CONTENT_DIR}/${contentRel}: not a lower-case, hyphenated .md or .mdx page, so the sync cannot tell the route Starlight serves it at`);
      continue;
    }

    const page = frontMatterOf(contentRel);
    if (!page) continue;

    const route = routeOf(contentRel);
    const body = page.current.slice(page.frontMatter.length);
    const rendered = await renderers.siteHeadings(body);

    // The MDX pipeline builds an .mdx page, not the processor that reads it here; a plain ATX heading outside any block is
    // read alike by both.
    const disagreement = contentRel.endsWith('.mdx') ? await firstDisagreement(scanMarkdown(body.split('\n')).headings, rendered, renderers.siteHeadings) : null;
    if (disagreement) {
      fail(`${CONTENT_DIR}/${contentRel}: ${disagreement} (line numbers are the body's). Write the heading as a plain ATX heading outside any block.`);
      site.routes.set(route, null);
      continue;
    }

    site.routes.set(route, anchorsOf(rendered));
    pages.push({ contentRel, route, body, firstLine: page.frontMatter.split('\n').length });
  }

  return pages;
}

// The routes the site serves from outside the content collection.
function addServedRoutes(site) {
  site.routes.set(BLOG_INDEX_ROUTE, HEADINGS_UNSEEN);

  for (const rel of filesUnder(PAGES_DIR)) {
    // A dynamic route's pages are not files.
    if (rel.includes('[')) continue;
    if (!rel.endsWith('.astro')) {
      fail(`${PAGES_DIR}/${rel}: not an .astro page, so the sync cannot tell the route it serves`);
      continue;
    }
    site.routes.set(routeOf(rel), HEADINGS_UNSEEN);
  }

  // Cloudflare Pages reads a `_`-prefixed file of the output as its configuration and does not serve it.
  for (const rel of filesUnder(PUBLIC_DIR)) {
    if (!rel.startsWith('_')) site.routes.set('/' + rel, HEADINGS_UNSEEN);
  }
}

// Tracked file and directory sets under `root`: `git ls-files` when `.git` is present (case-sensitive and
// independent of untracked build outputs), or a recursive walk when running on an extracted archive or test fixture.
export function trackedRepoPaths(root) {
  const files = new Set();
  if (existsSync(join(root, '.git'))) {
    const raw = execFileSync('git', ['ls-files', '-z'], { cwd: root, encoding: 'utf-8', maxBuffer: 64 * 1024 * 1024 });
    for (const entry of raw.split('\0')) {
      if (entry) files.add(entry.replace(/\\/g, '/'));
    }
  } else {
    const walk = (dir) => {
      for (const entry of readdirSync(join(root, dir), { withFileTypes: true })) {
        if (entry.name === '.git' || entry.name === 'node_modules') continue;
        const next = dir ? `${dir}/${entry.name}` : entry.name;
        if (entry.isDirectory()) walk(next);
        else files.add(next);
      }
    };
    walk('');
  }

  const dirs = new Set();
  for (const file of files) {
    let dir = dirname(file);
    while (dir !== '.' && dir !== '' && !dirs.has(dir)) {
      dirs.add(dir);
      dir = dirname(dir);
    }
  }
  return { files, dirs };
}

// Extract the candidate repository path from a backticked code span, or null when the span is not a
// single repository path (multi-word code, glob, placeholder, build output, or non-path identifier).
export function citedRepoPathOf(rawSpan) {
  let token = rawSpan.trim();
  if (!token || /\s/.test(token)) return null;
  // Strip a trailing #anchor or :line / :line-line suffix.
  token = token.replace(/#[^#]*$/, '').replace(/:\d+(?:-\d+)?$/, '');
  if (!token) return null;
  // Skip globs and placeholders.
  if (/[*?<>[\]{}…]|\.\.\./.test(token)) return null;
  // Normalize Windows separators and strip leading ./
  token = token.replace(/\\/g, '/').replace(/^\.\//, '');
  if (REPO_PATH_PREFIXES.some((prefix) => token.startsWith(prefix))) {
    const hasTrailingSlash = token.endsWith('/');
    const clean = token.replace(/\/+$/, '');
    if (clean === BUILD_OUTPUT_PREFIX || clean.startsWith(`${BUILD_OUTPUT_PREFIX}/`)) return null;
    // A single-slash `dir/word` with no trailing slash and no dot-extension is ambiguous with protocol
    // method names such as MCP's `tools/list` and `tools/call`; require a dot-extension, a trailing `/`,
    // or a nested path (`dir/sub/...`).
    const parts = clean.split('/');
    const last = parts[parts.length - 1];
    if (!hasTrailingSlash && parts.length === 2 && !last.includes('.')) return null;
    return clean;
  }
  // Root-level or sibling markdown documents (e.g. `README.md`, `RELEASE_NOTES.md`, `COMPILER.md`).
  if (/^[A-Z][A-Z0-9_-]*\.md$/.test(token)) return token;
  return null;
}

// Check every backticked repository path in `docs/**/*.md` (outside fenced code blocks and historical logs)
// and in `maxon-bin/diag/messages.tsv` under `root`, returning a list of problem messages.
export function checkCitedRepoPathsIn(root) {
  const { files, dirs } = trackedRepoPaths(root);
  const found = [];

  const checkFile = (relPath, isMarkdown) => {
    const full = join(root, relPath);
    if (!existsSync(full)) return;
    const lines = readText(full).split('\n');
    const fenced = isMarkdown ? scanMarkdown(lines).fenced : null;
    const relDir = dirname(relPath);

    lines.forEach((line, index) => {
      if (fenced && fenced[index]) return;
      if (!isMarkdown && (line.trim() === '' || line.startsWith('#'))) return;
      for (const [start, end] of codeSpanRanges(line)) {
        let open = start;
        while (open < end && line[open] === '`') open += 1;
        const inner = line.slice(open, end - (open - start));
        const candidate = citedRepoPathOf(inner);
        if (!candidate) continue;
        const exists =
          files.has(candidate) ||
          dirs.has(candidate) ||
          (!candidate.includes('/') && files.has(`${relDir}/${candidate}`));
        if (!exists) {
          found.push(`${relPath}:${index + 1}: cited repository path \`${candidate}\` does not exist`);
        }
      }
    });
  };

  for (const relPath of [...files].sort()) {
    if (relPath.startsWith(`${SOURCES_DIR}/`) && relPath.endsWith('.md') && !HISTORICAL_DOCS.has(relPath)) {
      checkFile(relPath, true);
    }
  }
  checkFile(ERROR_MESSAGES_SOURCE, false);
  return found;
}

function checkCitedRepoPaths() {
  for (const problem of checkCitedRepoPathsIn(repoRoot)) fail(problem);
}

const RUNTIME_VARIABLES_TABLE = 'maxon-bin/backend/abi.tsv';
const RUNTIME_VARIABLES_DOC = 'docs/CLI_REFERENCE.md';
const RUNTIME_VARIABLES_HEADING = '**Read by a compiled program at run time:**';
const RUNTIME_VARIABLES_FILE = 'runtime';

// The variables a compiled program reads: the texts of the `variable` rows of the ABI table that go to the runtime, with their lines.
function runtimeVariableRows(root) {
  const rows = new Map();
  readText(join(root, RUNTIME_VARIABLES_TABLE)).split('\n').forEach((line, index) => {
    const cells = line.split('\t');
    if (cells[0] === 'variable' && cells[3].split(' ').includes(RUNTIME_VARIABLES_FILE)) rows.set(cells[2], index + 1);
  });
  return rows;
}

// The names in the first column of the table of the variables a compiled program reads, with their lines, or null where the document has no such table.
function documentedRuntimeVariables(root) {
  const lines = readText(join(root, RUNTIME_VARIABLES_DOC)).split('\n');
  const heading = lines.indexOf(RUNTIME_VARIABLES_HEADING);
  if (heading < 0) return null;
  const names = new Map();
  let at = heading + 1;
  while (at < lines.length && !lines[at].startsWith('|')) at += 1;
  // The header row and the rule under it.
  for (at += 2; at < lines.length && lines[at].startsWith('|'); at += 1) {
    const firstCell = lines[at].split('|')[1];
    for (const [, name] of firstCell.matchAll(/`(MAXON_[A-Z0-9_]+)`/g)) names.set(name, at + 1);
  }
  return names;
}

// Hold the table of the variables a compiled program reads in `docs/CLI_REFERENCE.md` to the `variable` rows of the ABI table that
// go to the runtime, as Go's godebugs_test holds doc/godebug.md to internal/godebugs: the prose stays hand-written, and the set of
// names cannot drift. Returns a list of problem messages.
export function checkRuntimeVariablesIn(root) {
  const rows = runtimeVariableRows(root);
  const documented = documentedRuntimeVariables(root);
  if (documented === null) return [`${RUNTIME_VARIABLES_DOC}: has no table headed "${RUNTIME_VARIABLES_HEADING}"`];
  const found = [];
  for (const [name, line] of documented) {
    if (!rows.has(name)) {
      found.push(`${RUNTIME_VARIABLES_DOC}:${line}: \`${name}\` is in the table of the variables a compiled program reads at run time, and no variable row of ${RUNTIME_VARIABLES_TABLE} that goes to the ${RUNTIME_VARIABLES_FILE} has that name`);
    }
  }
  for (const [name, line] of rows) {
    if (!documented.has(name)) {
      found.push(`${RUNTIME_VARIABLES_TABLE}:${line}: the variable row \`${name}\` goes to the ${RUNTIME_VARIABLES_FILE} and is not in the table of the variables a compiled program reads at run time, ${RUNTIME_VARIABLES_DOC}`);
    }
  }
  return found;
}

function checkRuntimeVariables() {
  for (const problem of checkRuntimeVariablesIn(repoRoot)) fail(problem);
}

const HALT_REASONS_TABLE = 'maxon-bin/ir/runtime_entries.tsv';
const HALT_REASONS_DOC = 'docs/COMPILER.md';
const HALT_REASONS_HEADING = '**Reasons the interpreter halts:**';

// The halt reasons of the interpreter: the names of the `reason` rows of the runtime's entry table, with their lines.
function haltReasonRows(root) {
  const rows = new Map();
  readText(join(root, HALT_REASONS_TABLE)).split('\n').forEach((line, index) => {
    const cells = line.split('\t');
    if (cells[0] === 'reason') rows.set(cells[1], index + 1);
  });
  return rows;
}

// The names in the first column of the table of the halt reasons, with their lines, or null where the document has no such table.
function documentedHaltReasons(root) {
  const lines = readText(join(root, HALT_REASONS_DOC)).split('\n');
  const heading = lines.indexOf(HALT_REASONS_HEADING);
  if (heading < 0) return null;
  const names = new Map();
  let at = heading + 1;
  while (at < lines.length && !lines[at].startsWith('|')) at += 1;
  // The header row and the rule under it.
  for (at += 2; at < lines.length && lines[at].startsWith('|'); at += 1) {
    const firstCell = lines[at].split('|')[1];
    for (const [, name] of firstCell.matchAll(/`([A-Za-z][A-Za-z0-9]*)`/g)) names.set(name, at + 1);
  }
  return names;
}

// Hold the table of the interpreter's halt reasons in `docs/COMPILER.md` to the `reason` rows of the runtime's entry table, which
// generate the interpreter's `HaltReason` and the words a `// native-only: <word>` marker may carry: the prose stays hand-written,
// and the set of names cannot drift. Returns a list of problem messages.
export function checkHaltReasonsIn(root) {
  const rows = haltReasonRows(root);
  const documented = documentedHaltReasons(root);
  if (documented === null) return [`${HALT_REASONS_DOC}: has no table headed "${HALT_REASONS_HEADING}"`];
  const found = [];
  for (const [name, line] of documented) {
    if (!rows.has(name)) {
      found.push(`${HALT_REASONS_DOC}:${line}: \`${name}\` is in the table of the interpreter's halt reasons, and no reason row of ${HALT_REASONS_TABLE} has that name: remove the row from ${HALT_REASONS_DOC} or add the reason row to ${HALT_REASONS_TABLE}`);
    }
  }
  for (const [name, line] of rows) {
    if (!documented.has(name)) {
      found.push(`${HALT_REASONS_TABLE}:${line}: the reason row \`${name}\` is not in the table of the interpreter's halt reasons, ${HALT_REASONS_DOC}: add its row under "${HALT_REASONS_HEADING}"`);
    }
  }
  return found;
}

function checkHaltReasons() {
  for (const problem of checkHaltReasonsIn(repoRoot)) fail(problem);
}

// The policy of a release download (attempts, backoff, the answers that are retried) is written once, in the two libraries of the
// scripts. The installers are served on their own and cannot source them, so each holds a copy between a pair of marker lines,
// which this script writes and --check holds to the library: a constant or a set changed in one place alone is a drifted output.
const INSTALLER_POLICY_SOURCES = [
  { source: 'tools/scripts/lib/download.sh', target: 'website/public/install.sh', restyle: (line) => line, asciiOnly: false },
  // install.ps1 indents by four spaces and holds the policy inside Install-Maxon, so nothing it defines lands in the session `iex` runs in.
  { source: 'tools/scripts/lib/download.ps1', target: 'website/public/install.ps1', restyle: (line) => line.replace(/^\t+/, (tabs) => '    '.repeat(tabs.length)), asciiOnly: true },
];
const EMBED_BEGIN_MARKER = '# >>> generated from ';
const EMBED_END_MARKER = '# <<< generated';

// A library's body is what follows its header, the comment that opens the file and ends at its first blank line.
function libraryBody(text) {
  const lines = text.split('\n');
  while (lines.length > 0 && lines.at(-1) === '') lines.pop();
  const headerEnd = lines.findIndex((line) => line.trim() === '');
  if (headerEnd < 0) return [];
  const body = lines.slice(headerEnd + 1);
  while (body.length > 0 && body[0].trim() === '') body.shift();
  return body;
}

// `text` with the lines from its begin marker to its end marker replaced by the generated block, indented as the begin marker is.
// Returns null, after reporting why, when the markers are not there once each and in order.
export function embedGeneratedBlock(text, target, source, bodyLines, report) {
  const lines = text.split('\n');
  const begins = lines.flatMap((line, index) => (line.trimStart().startsWith(EMBED_BEGIN_MARKER) ? [index] : []));
  const ends = lines.flatMap((line, index) => (line.trim() === EMBED_END_MARKER ? [index] : []));
  if (begins.length !== 1 || ends.length !== 1 || ends[0] < begins[0]) {
    report(`${target}: must hold one "${EMBED_BEGIN_MARKER}${source} ..." line followed by one "${EMBED_END_MARKER}" line, between which the policy of ${source} is written`);
    return null;
  }

  const indent = /^\s*/.exec(lines[begins[0]])[0];
  const begin = `${indent}${EMBED_BEGIN_MARKER}${source} by website/scripts/sync-docs.mjs: edit that file, never this block`;
  const block = bodyLines.map((line) => (line === '' ? '' : indent + line));
  return [...lines.slice(0, begins[0]), begin, ...block, `${indent}${EMBED_END_MARKER}`, ...lines.slice(ends[0] + 1)].join('\n');
}

function installerPolicyWrites() {
  const writes = [];
  for (const { source, target, restyle, asciiOnly } of INSTALLER_POLICY_SOURCES) {
    const body = libraryBody(readRepoText(source)).map(restyle);
    if (asciiOnly && body.some((line) => /[^\x00-\x7f]/.test(line))) {
      fail(`${source}: holds a non-ASCII character, which ${target} cannot carry (Windows PowerShell 5.1 decodes it as ISO-8859-1)`);
      continue;
    }

    const path = join(repoRoot, target);
    const current = readText(path);
    const next = embedGeneratedBlock(current, target, source, body, fail);
    if (next !== null) writes.push({ label: relative(websiteDir, path).replace(/\\/g, '/'), from: source, path, current, next });
  }
  return writes;
}

async function main() {
  const check = process.argv.includes('--check');
  const renderers = await loadRenderers();

  // A source that already failed maps to null, so links into it are not reported a second time. `routes` holds every route
  // the site serves, with the anchors of its page's headings: a Set, HEADINGS_UNSEEN, or null for a page whose headings
  // failed and were reported.
  const site = { modelsByFile: new Map(), errorCodeSlugs: new Map(), routes: new Map(), linksResolved: 0 };
  const models = [];

  for (const spec of SOURCES) {
    if (dirname(spec.source) !== SOURCES_DIR) throw new Error(`${spec.source}: sources live in ${SOURCES_DIR}/, which ${ERROR_CODE_REGISTRY_LINK} is relative to`);

    const model = await modelSource(spec, renderers);
    site.modelsByFile.set(basename(spec.source), model);
    if (model) models.push(model);
  }

  for (const model of models) await assemblePages(model, renderers, site);

  const errorCodes = errorCodesBody();
  const errorCodeHeadings = await renderers.siteHeadings(errorCodes);
  for (const heading of errorCodeHeadings) {
    const code = /^(E\d{4}) /.exec(heading.text);
    if (code) site.errorCodeSlugs.set(code[1].toLowerCase(), heading.slug);
  }
  site.routes.set(routeOfDocsPage(ERROR_CODES_PAGE, null), anchorsOf(errorCodeHeadings));

  const produced = new Set();
  for (const page of [ERROR_CODES_PAGE, ...models.flatMap((model) => model.pages.map((modelPage) => modelPage.page))]) {
    if (produced.has(page)) fail(`${page}: produced by more than one source`);
    produced.add(page);
  }
  for (const spec of SOURCES) {
    for (const page of spec.pages) produced.add(page.page);
  }

  for (const dir of GENERATED_DIRS) {
    for (const entry of readdirSync(join(websiteDir, docsCollectionDir, dir))) {
      if (!produced.has(`${dir}/${entry}`) && !HAND_WRITTEN_PAGES.has(`${dir}/${entry}`)) fail(`${dir}/${entry}: no source produces this page — map it in SOURCES or move it out of ${dir}/`);
    }
  }

  const handWritten = await readHandWrittenPages(new Set([...produced].map((page) => `${DOCS_DIR}/${page}`)), renderers, site);
  addServedRoutes(site);

  // Every route is entered before the first link is resolved.
  const outputs = [{ page: ERROR_CODES_PAGE, from: ERROR_CODE_REGISTRY, body: errorCodes }];
  for (const model of models) {
    for (const page of model.pages) {
      const whereOf = (index) => `${model.spec.source}:${page.sourceLines[index]} (on ${page.page})`;
      outputs.push({ page: page.page, from: model.spec.source, body: resolveLinks(page.body, { route: page.route, model }, whereOf, site) });
    }
  }
  for (const page of handWritten) {
    resolveLinks(page.body, { route: page.route, model: undefined }, (index) => `${contentFromRepo}/${page.contentRel}:${page.firstLine + index}`, site);
  }

  checkCitedRepoPaths();
  checkRuntimeVariables();
  checkHaltReasons();

  const writes = [];
  for (const output of outputs) {
    const page = frontMatterOf(`${DOCS_DIR}/${output.page}`);
    if (page) {
      writes.push({
        label: output.page,
        from: output.from,
        path: join(websiteDir, docsCollectionDir, output.page),
        current: page.current,
        next: page.frontMatter + '\n' + output.body.trimEnd() + '\n',
      });
    }
  }

  writes.push(...installerPolicyWrites());

  if (problems.length > 0) {
    console.error(`sync-docs: ${problems.length} problem(s); nothing was written.\n`);
    for (const problem of problems) console.error('  ' + problem);
    process.exit(1);
  }

  let drifted = 0;
  for (const { label, from, path, current, next } of writes) {
    if (current === next) {
      console.log(`  up to date   ${label}`);
      continue;
    }

    drifted += 1;
    if (check) {
      console.log(`  DRIFTED      ${label}  (source: ${from})`);
    } else {
      writeFileSync(path, next);
      console.log(`  rewrote      ${label}  (from ${from})`);
    }
  }

  if (check && drifted > 0) {
    console.error(`\nsync-docs: ${drifted} output(s) no longer match their sources. Run without --check to regenerate them.`);
    process.exit(1);
  }
  console.log(`\nsync-docs: ${drifted === 0 ? 'everything matches' : drifted + ' output(s) rewritten'}; ${site.linksResolved} link(s) resolve`);
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  await main();
}
