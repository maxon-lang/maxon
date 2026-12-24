// @ts-check
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import starlightBlog from 'starlight-blog';
import starlightLlmsTxt from 'starlight-llms-txt';
import starlightLinksValidator from 'starlight-links-validator';
import tailwindcss from '@tailwindcss/vite';
import { satteri } from '@astrojs/markdown-satteri';
import { SHARED_DOCS, sharedDocsLinks } from './src/shared-docs.ts';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

// The Maxon TextMate grammar is the compiler repo's VS Code extension's own file
// (vscode-extension/syntaxes/maxon.tmLanguage.json, scope `source.maxon`), read in place.
// Registering it with Expressive Code / Shiki gives ```maxon fenced blocks the exact same
// highlighting as the editor, resolved at build time (zero client JS).
const maxonGrammar = JSON.parse(
  readFileSync(fileURLToPath(new URL('../vscode-extension/syntaxes/maxon.tmLanguage.json', import.meta.url)), 'utf-8'),
);
// Shiki matches fenced-block languages against the grammar's lowercase `name`.
maxonGrammar.name = 'maxon';

export default defineConfig({
  site: 'https://maxon.dev',
  redirects: {
    '/docs/changelog': '/docs/release-notes/',
    '/docs/cli/later-releases': '/docs/cli/',
  },
  markdown: {
    processor: satteri({ mdastPlugins: [sharedDocsLinks(new URL('./', import.meta.url))] }),
  },
  integrations: [
    starlight({
      title: 'Maxon',
      description: 'Maxon is a compiled programming language — written by AI, for AI.',
      logo: {
        src: './src/assets/logo.svg',
        alt: 'Maxon',
        replacesTitle: false,
      },
      social: [
        { icon: 'github', label: 'GitHub', href: 'https://github.com/maxon-lang/maxon' },
      ],
      plugins: [
        // Mixed-feed blog (release notes + essays) served at /blog.
        starlightBlog({
          title: 'Blog',
          postCount: 10,
          recentPostCount: 5,
        }),
        // The docs, flattened into /llms.txt and /llms-full.txt so an agent can read the
        // whole language in one fetch. For a language written by AI for AI, this is the
        // format its actual audience consumes.
        starlightLlmsTxt({
          projectName: 'Maxon',
          description:
            'Maxon is a compiled programming language — written by AI, for AI. One compiler, a from-scratch native backend, and a standard library it reads at build time.',
          optionalLinks: [
            {
              label: 'Source, releases and issues',
              url: 'https://github.com/maxon-lang/maxon',
              description: 'The compiler, standard library and tooling.',
            },
          ],
        }),
        // Fails the build on a broken internal link, including a link to a heading anchor that
        // no longer exists on the page it names.
        starlightLinksValidator({
          errorOnRelativeLinks: false,
          // The bespoke marketing pages are real routes, but they live outside Starlight
          // so the validator cannot see them and reports every link as a dead end.
          exclude: ['/examples/', '/blog/'],
        }),
      ],
      // Per-page Open Graph cards. See src/route-data.ts.
      routeMiddleware: './src/route-data.ts',
      // A visitor who has never chosen a theme starts dark, like the marketing pages.
      components: {
        ThemeProvider: './src/components/starlight/ThemeProvider.astro',
      },
      customCss: ['./src/styles/theme.css'],
      markdown: {
        processedDirs: SHARED_DOCS.map((doc) => doc.dir),
      },
      expressiveCode: {
        themes: ['github-dark', 'github-light'],
        shiki: {
          langs: [maxonGrammar],
          // What a program prints, as the documents and the specs tag it.
          langAlias: { stdout: 'text' },
        },
        styleOverrides: {
          borderColor: 'var(--mx-border)',
          borderRadius: '0.5rem',
        },
      },
      sidebar: [
        {
          label: 'Getting Started',
          items: [{ autogenerate: { directory: 'docs/getting-started' } }],
        },
        {
          // The longest group, long enough to swamp the sidebar. Starlight
          // still opens it automatically for whichever page you are actually on.
          label: 'Language Reference',
          collapsed: true,
          items: [{ autogenerate: { directory: 'docs/language' } }],
        },
        {
          label: 'Standard Library',
          items: [{ autogenerate: { directory: 'docs/stdlib' } }],
        },
        {
          label: 'CLI',
          items: [{ autogenerate: { directory: 'docs/cli' } }],
        },
        {
          label: 'Best Practices',
          items: [{ autogenerate: { directory: 'docs/best-practices' } }],
        },
        {
          label: 'Specification',
          items: [{ autogenerate: { directory: 'docs/spec' } }],
        },
        {
          label: 'Project',
          items: [
            { label: 'Release notes', link: '/docs/release-notes/' },
            { label: 'Contributing', link: '/docs/contributing/' },
            { label: 'Philosophy and policies', link: '/docs/philosophy/' },
            { label: 'About', link: '/docs/about/' },
            { label: 'Inspirations and credits', link: '/docs/inspirations/' },
            { label: 'Source on GitHub', link: 'https://github.com/maxon-lang/maxon' },
          ],
        },
      ],
    }),
  ],
  // Tailwind v4 is a Vite plugin, not an Astro integration. Base styles are pulled in
  // by `@import 'tailwindcss'` in src/styles/global.css, which only the marketing
  // layout loads — Starlight's docs keep their own reset.
  // The example programs are imported from the repository's examples/, outside this
  // project, which the dev server refuses to serve unless the parent is allowed.
  vite: {
    plugins: [tailwindcss()],
    server: { fs: { allow: ['..'] } },
  },
});
