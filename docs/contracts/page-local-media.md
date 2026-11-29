# Page-local media emission (lab contract)

**Status:** normative for the Obsidian, Notion, and Instagram emitters.

Boris adopts `content/` as a self-contained tree. Media bytes referenced by
page content therefore belong in the referencing page's sibling
`<stem>.assets/` tree, never in a sibling top-level media library. Theme-owned
CSS, layout, and branding assets may remain under `theme/assets/`; post or page
media may not.

## Required behavior

- Copy referenced local media bytes unchanged. Never fetch network media and
  never mutate the source vault, export, or dump.
- Rewrite generated Markdown/HTML references at emission time to the sibling
  `<stem>.assets/…` form for the page that contains the reference. The common
  covered forms are Obsidian wiki embeds, inline Markdown images,
  reference-style image definitions, and HTML `<img src>` references; Notion
  inline Markdown links/images use the existing inline-link pass, while
  reference-style image definitions and HTML `<img src>` use the shared local
  media pass.
- Normalize local reference paths lexically before lookup. Valid internal
  `.`/`..` segments may normalize to an in-root exact path, and exact
  normalized in-root matches win before any documented basename fallback.
  Absolute paths, drive-prefixed paths, Windows separators, and references
  that escape the source root are refused. A traversal-shaped reference never
  uses basename fallback.
- Shape within-tree names with the shared Boris-safe asset filename sanitizer.
  Resolve case-insensitive name collisions and file/directory prefix collisions
  deterministically within each page; collisions are review evidence.
- Refuse traversal-shaped paths and symlinked media components. A refusal is
  review/manifest evidence, never a followed escape.
- When multiple generated pages reference the same source media, copy the bytes
  once per referencing page. This deterministic duplication is required because
  each page owns only its sibling `<stem>.assets/` tree. Do not invent a shared
  content-owned media library.
- Unreferenced inventoried Obsidian/Notion media is evidence-only: report it
  with `referenced: false`, an empty `copies` array, and `copied: false`; do
  not copy it. Instagram inventories media through export records, so bytes
  present in the dump but never referenced by a record are outside that
  inventory and are not copied.
- Media that cannot be represented safely remains visible as a human-review or
  manifest finding. Do not silently discard it and do not invent semantics.

## Manifest shape

Obsidian and Notion media manifests are schema 2. Each inventoried source has
one entry containing `source_path`, `referenced`, `copied`, and a `copies`
array. Every copy records the referencing page output, out-relative copy path,
emitted sibling reference, copy status, and reason. Multiple entries in
`copies` are the explicit shared-media duplication audit.

Instagram report schema is 3 and its media manifest schema is 2. Each record
media item reports its owner-page copy in `content_asset`/`reference` and, when
the generated archive trunk also uses it as a feed cover, the second copy in
`trunk_asset`/`trunk_reference`. Missing, unsafe, symlinked, or otherwise
rejected or copy-failed media keeps null destination/reference fields and review evidence. Instagram destination fields are populated only after the corresponding bytes are actually emitted.
