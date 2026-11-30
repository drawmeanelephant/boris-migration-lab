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
  `<stem>.assets/…` form for the page that contains the reference. Obsidian and
  Notion delegate their mode-specific entry points to the shared reference
  scanner in `page_assets.zig`; scanning and code-protection logic is not
  duplicated in either mode. Covered forms are Obsidian wiki links/embeds,
  Markdown inline links/images, full/collapsed/shortcut reference-style image
  definitions, and HTML `<img src>` references. The scanner recognizes backtick
  and tilde fenced code with variable-length closing fences plus exact-length
  inline code spans. Inline code never crosses a blank-line paragraph
  boundary, so an unclosed backtick in one paragraph cannot swallow supported
  active media in a later paragraph. Protected code forms are evidence but are
  never rewritten or copied; unclosed backtick runs are literal text and
  cannot suppress later active references. Scanning is block-first:
  line/block structure is classified before inline interpretation. HTML
  comment blocks, fenced/indented code, heading/thematic-break boundaries,
  uncertain container lines, and reference-definition blocks therefore cannot
  be swallowed by an unclosed inline-code span from a preceding paragraph.
  Inline code and other inline constructs may span ordinary paragraph lines
  but never cross a block boundary. Valid multiline inline destinations are
  scanned; malformed or more complex inline forms remain raw with precise
  `unsupported_markdown_media_form` evidence rather than disappearing. This
  is deliberate importer lexing, not a claim of full CommonMark coverage.

  Container-aware Markdown is intentionally conservative. Simple
  blockquote/list-prefixed fence-looking lines open an uncertain container
  fence region. Closing fences are recognized only when structurally valid in
  the opener's context: blockquote markers are parsed rather than byte-matched
  (including optional leading space, repeated quote markers, and optional
  space after `>`), and list closers must indent into the same item. Proven
  valid closers end the protected region; unproven variants do not.
  References on explicitly container-prefixed lines are left raw with
  `unsupported_container` human-review evidence rather than copied or
  mislabeled as ordinary fenced code. Lines indented by four spaces or a tab
  are treated as indented code and are never rewritten. The importer does not
  prove complex container continuation semantics; uncertainty always means no
  copy and no rewrite.

  HTML comments are inactive regions from `<!--` through `-->`, including
  multiline comments, but only when the opener occurs in active Markdown:
  fenced, indented, and inline code recognition wins first, so comment markup
  inside code remains literal code text. Commented HTML, Markdown,
  reference-style, and Obsidian wiki media forms are never copied or
  rewritten; they produce precise `html_comment` evidence where scanned. An
  unterminated active comment conservatively protects the rest of the input.
  Container-prefixed reference definitions are recognized as unsupported
  evidence rather than zero-hit holes. When one reference label is used both
  actively and in an unsupported container, active definition resolution is
  order-independent and the container use is separate explicit unsupported
  evidence. Only the effective first valid definition for a label may copy or
  rewrite; later overridden definitions remain raw with
  `duplicate_reference_definition` evidence and never copy dead target bytes.
  Definition lines with trailing garbage, unsupported titles, missing
  destinations, or multiline destinations are not effective definitions; they
  remain raw with `invalid_reference_definition` evidence (or precise
  `unsupported_reference_title` evidence when the destination is otherwise
  valid but the title form is unsupported) and do not suppress a later valid
  definition. Complete reference-style pairs inside protected
  code/comment contexts produce protected-context evidence rather than
  disappearing. Whitespace inside angle-bracket destinations is significant
  filename data rather than disposable syntax whitespace.

  Empty inline/HTML destinations are explicit non-local
  evidence instead of zero-hit pass-through. External, protocol-relative,
  data, fragment, empty, and otherwise non-local forms are never rewritten and
  must leave precise evidence.
- Interpret the user-supplied reference once at the shared boundary before any
  page-relative join or inventory lookup. Percent decoding is path decoding:
  valid `%XX` triplets decode, malformed/truncated percent sequences remain
  literal, and `+` remains plus rather than becoming a space. URI schemes are
  classified generically and case-insensitively by syntax rather than an
  allowlist; protocol-relative URIs and fragments are non-local. One-letter
  schemes are conservatively treated as Windows drive forms because spellings
  such as `C:/…` and `C:…` are drive paths in migration input. Absolute paths,
  drive-prefixed paths, Windows separators, and references that escape the
  source root are refused before resolution and never use basename fallback.
- Normalize accepted local reference paths lexically before lookup. Valid
  internal `.`/`..` segments may normalize to an in-root exact path, and exact
  normalized in-root matches win before any documented basename fallback. Raw
  query or fragment delimiters on local references are unsupported and remain
  raw with explicit evidence; percent-encoded `%3F`/`%23` are filename data,
  not delimiters, and are not reclassified as delimiters after decoding.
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

Copy evidence is source-keyed: repeated A/B/A references to two sources report each reference against the copy for its own resolved source, never against the planner's most recent copy.
