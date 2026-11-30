# boris-migration-lab

Standalone **migration laboratory** for bringing existing sites into Boris.

| Mode | Input | Output |
|------|--------|--------|
| **astro** | Astro project/export tree | Deterministic archaeology `report.json` + `REPORT.md` |
| **astro-import-plan** | Explicit Astro plain-Markdown content root | Read-only source snapshot + deterministic proposed-action plan |
| **astro-import-apply** | Reviewed Slice A plan + adjacent snapshot | Atomic first publication to a new Boris source tree |
| **wordpress** | WordPress WXR/XML + optional local media | Boris-ready Markdown under `content/` + review reports |
| **instagram** | Unpacked Instagram data-download (Takeout) | Boris Markdown with page-local media + generated theme shell + reports |
| **obsidian** | Local Obsidian vault directory | Boris Markdown + attachments inventory + review reports |
| **tinderbox-inventory** | Tinderbox `.tbx` XML document | Read-only `inventory.json` + `INVENTORY.md` |
| **tinderbox** | Tinderbox `.tbx` XML document | Candidate Boris Markdown + conversion reports |
| **notion** | Official Notion “Markdown & CSV” export (unpacked) | Boris Markdown + media inventory + review reports |
| **filed** | Filed.fyi Astro source root | Bounded changelog/releases Boris tree + provenance/review reports |
| **starlight** | Starlight/Astro docs root (locale-dir or root-locale) | Boris candidate `content/` + route/link/relation/nav/asset/selection/boundary manifests + compile report |
| **asset-filename** | Content tree with sibling `{stem}.assets/` files | Sanitized Boris-safe asset names + rewritten Markdown refs + manifests |
| **theme-archaeology** | Astro/Starlight-shaped theme or project root | Deterministic adaptation ledger + boundary report (read-only) |
| **theme-materialize** | Theme source tree + `adaptation_ledger.json` | Safe Boris theme draft + materialization, manifest, provenance, and review reports |
| **wordpress-theme** | Classic WordPress theme source tree | Deterministic PHP/template inventory + static Boris prototype + manual-review manifest (read-only) |
| **link-audit** | Generated static HTML tree | Missing local routes/fragments report; external links are left out of scope |
| **hugo-inventory** | Hugo project root (`config.toml`/`hugo.toml` + `content/`) | Read-only `inventory.json` + `INVENTORY.md` |
| **hugo** | Hugo project root (`config.toml`/`hugo.toml` + `content/`) | Boris Markdown under `content/` (+ `<stem>.assets/`) + provenance sidecars, redirect and review reports |
| **jekyll-inventory** | Jekyll site source tree | Read-only `inventory.json` + `INVENTORY.md` (posts, drafts, collections, Liquid, `_data` refs) |
| **jekyll** | Jekyll site source tree | Boris Markdown under `content/` (posts/collections as Satellites of generated Trunks) + provenance sidecars + review reports |
| **ghost-inventory** | Unpacked Ghost 5 export root (`ghost-export.json` + `content/images/`) | Read-only `inventory.json` + `INVENTORY.md` |
| **ghost** | Unpacked Ghost 5 export root (same as `ghost-inventory`) | Candidate Boris Markdown under `content/{posts,pages}/` + sibling `.assets/`, `report.json`, `REPORT.md`, `provenance_manifest.json` |
| **mkdocs-inventory** | MkDocs project root (`mkdocs.yml` + `docs/`) | Read-only `inventory.json` + `INVENTORY.md` |
| **mkdocs** | MkDocs project root (`mkdocs.yml` + `docs/`) | Boris Markdown (`nav:` flattened to Trunk/Satellite) + includes/assets + `report.json`, `REPORT.md`, `provenance_manifest.json` |
| **mastodon-inventory** | Unpacked Mastodon archive (`outbox.json`, `actor.json`, `likes.json`, `bookmarks.json`, `media_attachments/`) | Read-only `inventory.json` + `INVENTORY.md` |
| **mastodon** | Unpacked Mastodon archive | Boris Markdown under `content/mastodon/` (+ `{stem}.assets/`) + inventory, `report.json`, `REPORT.md`, `provenance_manifest.json` |
| **atproto** | AT Protocol repo export (`repo.car` + optional `blobs/`) | Boris `content/` + `report.json` + `REPORT.md` + `provenance.json` (posts, self-threads, `site.standard.document`, embed→asset copies) |
| **atproto-inventory** | AT Protocol repo export (`repo.car` + optional `blobs/`) | Read-only `inventory.json` + `INVENTORY.md` (collections, thread shapes, embeds, blob presence) |
| **enex-inventory** | Directory of Evernote `*.enex` notebook exports | Read-only `inventory.json` + `INVENTORY.md` (notes, ENML constructs, MD5 resource matching, OCR/encryption/review counts) |
| **enex** | Directory of Evernote `*.enex` notebook exports | Candidate Boris Markdown under `content/<notebook>.md` + `content/<notebook>/<slug>.md` (+ `<slug>.assets/`) + `inventory.json`, `INVENTORY.md`, `report.json`, `REPORT.md`, `provenance_manifest.json` |
| **substack-inventory** | Unpacked Substack export (`posts.csv` + `posts/*.html`) | Read-only `inventory.json` + `INVENTORY.md` (post counts, reconciliation, HTML constructs, ignored PII file count) |
| **substack** | Unpacked Substack export (`posts.csv` + `posts/*.html`) | Candidate Boris Markdown under `content/posts/` (`parent: posts`) + `<slug>.assets/`, `inventory.json`, `INVENTORY.md`, `report.json`, `REPORT.md`, `provenance_manifest.json` |

All modes are **read-only on inputs**: originals are never rewritten. There is
**no network access**, no zip extraction, and no scraping. Analysis modes do not
depend on the product compiler; reviewed `astro-import-apply` intentionally
imports the Boris parser only as a final gate for generated candidate Markdown
before it is written. All migration logic and fixtures live in this
repository.

| | |
|--|--|
| Source | this repository |
| Binary | `zig-out/bin/boris-migration-lab` (local package install) |
| Build | `zig build` from the repository root |
| Tests | `zig build test` from the repository root |
| Astro format id | `boris-astro-migration-lab` |
| WordPress format id | `boris-wordpress-migration-lab` |
| Instagram format id | `boris-instagram-migration-lab` |
| Obsidian format id | `boris-obsidian-migration-lab` |
| Tinderbox format id | `boris-tinderbox-migration-lab` |
| Notion format id | `boris-notion-migration-lab` |
| Filed format id | `boris-filed-fyi-migration-lab` |
| Starlight format id | `boris-starlight-migration-lab` |
| Asset-filename format id | `boris-asset-filename-lab` |
| Theme-archaeology format id | `boris-theme-archaeology-lab` |
| Hugo format id | `boris-hugo-migration-lab` |
| Jekyll format id | `boris-jekyll-migration-lab` |
| Ghost format id | `boris-ghost-migration-lab` |
| MkDocs format id | `boris-mkdocs-migration-lab` |
| Mastodon format id | `boris-mastodon-migration-lab` |
| Evernote ENEX format id | `boris-enex-migration-lab` |
| Substack format id | `boris-substack-migration-lab` |
| Schema | Instagram **`3`**; Obsidian/Notion **`2`**; Astro/Filed/Starlight/Asset-filename/Theme-archaeology/Theme-materialize/Tinderbox/Hugo/Jekyll/Ghost/MkDocs/Mastodon/ENEX/Substack `1`; WordPress **`3`** |

Companion author guide: [`docs/MIGRATION.md`](docs/MIGRATION.md).

### Ownership boundary

The lab emits migration provenance and proposed Boris source. Its source paths,
source-system fields and values, normalization decisions, confidence,
unsupported constructs, dropped/preserved metadata, and reviewer decisions
belong in lab reports, ledgers, manifests, review records, or importer-owned
sidecars. They must not silently become Boris frontmatter, publication settings,
or graph semantics. Generated candidate Markdown remains subject to the
closed [frontmatter.md](https://github.com/drawmeanelephant/boris/blob/2eb2c915b37ff0eecd7ea0778d6e481a8aea60c7/docs/contracts/frontmatter.md)
and graph contracts. A provenance comment in a candidate body is a lab annotation, not a
product metadata field.

The complete fact/projection/verification boundary is the canonical
[publication model contract](https://github.com/drawmeanelephant/boris/blob/2eb2c915b37ff0eecd7ea0778d6e481a8aea60c7/docs/contracts/publication-model.md)
(product-owned; pinned to the same Boris revision as the parser package).

Future Facebook, Instagram, and Google Takeout dogfooding starts with the
provider-neutral [takeout intake contract](docs/contracts/takeout-lab-intake.md)
and its synthetic fixture lane under `fixtures/takeout-intake/`. This is an
intake convention, not another migration mode or a claim of provider support.

---

## Boris pins

The laboratory has exactly two couplings to the Boris product, both pinned:

1. **Parser package (build-time).** `astro-import-apply` links Boris's
   frontmatter parser in-process as its final gate for generated candidate
   Markdown. The parser is consumed as a `build.zig.zon` dependency pinned   by URL + hash in [`build.zig.zon`](build.zig.zon) — never by a relative
   product-source path. The pin tracks Boris main commit **`2eb2c915`** —
   the Zig 0.17 toolchain migration
   ([drawmeanelephant/boris#1026](https://github.com/drawmeanelephant/boris/pull/1026)),
   which also repins the transitive Oliver dependency to its 0.17-compatible
   revision. Return to a released-tag pin at the next Boris release.
2. **Product binary (black-box compile tests).** Some tests and the Starlight
   `--boris=PATH` compile verification spawn a `boris` binary. It is an
   external prerequisite, like `zig` itself: `zig build test` reads `BORIS_BIN`
   (a path to a `boris` executable) or falls back to `boris` on PATH. A missing
   binary is a loud failure in the live black-box tests, never a silent skip.
   CI builds the binary from the pinned Boris commit and exports `BORIS_BIN`.

   ```bash
   # Local: point at a Boris checkout's binary (any revision that accepts the
   # lab's emitted closed frontmatter; the same revision as the pin is best).
   BORIS_BIN=/path/to/boris/zig-out/bin/boris zig build test
   ```

Update both pins together so the parser gate and the compile checks witness the
same Boris revision.

---

## Quick start

From the repository root (Zig **0.17+**):

```bash
zig build
zig build test

# Only tests whose names contain a substring (repeatable):
zig build test -Dtest-filter=obsidian
zig build test -Dtest-filter=obsidian -Dtest-filter=tinderbox

# Real Draft 2020-12 contract matrix (test-only Ajv; no Boris runtime dependency)
npm --prefix schema-validation ci --ignore-scripts
zig build schema-test

# Astro archaeology
zig build run -- --mode=astro --root=./fixtures/mini-astro --out=./.migration-report

# Astro import planning — no source or destination content is written
zig build run -- --mode=astro-import-plan --root=./fixtures/astro-import-plan \
  --content-root=src/content/docs --project-id=fixture-docs --out=/tmp/astro-import-plan

# Astro initial-create apply — destination must not exist
zig build run -- --mode=astro-import-apply --root=./fixtures/astro-import-plan \
  --content-root=src/content/docs --project-id=fixture-docs \
  --plan=.tmp/astro-import-plan/import_plan.json --destination=.tmp/astro-boris-source

# WordPress WXR → Boris Markdown + reports
zig build run -- --mode=wordpress \
  --wxr=./fixtures/mini-wxr/export.xml \
  --media=./fixtures/mini-wxr/media \
  --out=./.wp-report

# Instagram Takeout → Boris Markdown + theme assets + reports
zig build run -- --mode=instagram \
  --dump=./fixtures/mini-instagram \
  --out=./.ig-report

# Obsidian vault → Boris Markdown + attachments + reports
zig build run -- --mode=obsidian \
  --vault=./fixtures/mini-obsidian \
  --out=./.obs-report

# Tinderbox .tbx → inventory (no Markdown yet)
zig build run -- --mode=tinderbox-inventory \
  --tbx=./fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx \
  --out=./.tbx-inventory

# Tinderbox .tbx → candidate Boris Markdown + reports
zig build run -- --mode=tinderbox \
  --tbx=./fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx \
  --out=./.tbx-emit

# Notion Markdown & CSV export → Boris Markdown + media + reports
zig build run -- --mode=notion \
  --export=./fixtures/mini-notion \
  --out=./.notion-report

# Filed.fyi first reversible slice
zig build run -- --mode=filed \
  --filed-root=/path/to/filed-fyi \
  --out=/tmp/filed-boris-content

# Starlight dogfood — synthetic ~60-page fixture (committed)
zig build run -- --mode=starlight \
  --root=./fixtures/dogfood-starlight \
  --out=./.dogfood-sl-out \
  --locale=en \
  --max-pages=80

# Optional real-site smoke — withastro/starlight docs (root-locale; clone to /tmp only)
zig build run -- --mode=starlight \
  --root=/tmp/starlight/docs \
  --out=/tmp/starlight-boris-out \
  --locale=en \
  --max-pages=50

# Content-local asset filename compatibility (spaces / Unicode / %20 → Boris-safe)
zig build run -- --mode=asset-filename \
  --root=./fixtures/hostile-asset-filenames \
  --out=./.asset-filename-out

# Theme archaeology (read-only inventory → adaptation ledger + boundary)
zig build run -- --mode=theme-archaeology \
  --root=./fixtures/mini-theme-astro \
  --out=./.theme-arch-out

# Hostile theme signals (runtime scripts, remote CSS, duplicates, traversal)
zig build run -- --mode=theme-archaeology \
  --root=./fixtures/hostile-theme-astro \
  --out=./.theme-arch-hostile-out

# Classic WordPress/Kubrick-shaped theme archaeology (synthetic fixture)
zig build run -- --mode=wordpress-theme \
  --root=./fixtures/mini-wordpress-kubrick \
  --out=./.wp-theme-report

# Audit an already-generated static site for missing local routes/fragments
zig build run -- --mode=link-audit \
  --root=./dist \
  --out=./.link-audit-report

# Inventory a Hugo project (read-only)
zig build run -- --mode=hugo-inventory \
  --root=./fixtures/mini-hugo \
  --out=./.hugo-inventory-report

# Convert a Hugo project to candidate Boris Markdown
zig build run -- --mode=hugo \
  --root=./fixtures/mini-hugo \
  --out=./.hugo-emit

# Read-only Jekyll site inventory (no Markdown emit)
zig build run -- --mode=jekyll-inventory \
  --root=./fixtures/mini-jekyll \
  --out=./.jekyll-inventory

# Jekyll site → Boris Markdown + provenance sidecars + review reports
zig build run -- --mode=jekyll \
  --root=./fixtures/mini-jekyll \
  --out=./.jekyll-emit

# Ghost 5 export → read-only inventory (no Markdown emit)
zig build run -- --mode=ghost-inventory \
  --root=./fixtures/mini-ghost \
  --out=./.ghost-inventory

# Ghost 5 export → candidate Boris Markdown (posts, pages, media, reports)
zig build run -- --mode=ghost \
  --root=./fixtures/mini-ghost \
  --out=./.ghost-out

# MkDocs project → read-only nav/link/extension inventory
zig build run -- --mode=mkdocs-inventory \
  --root=./fixtures/mini-mkdocs \
  --out=./.mkdocs-inventory

# MkDocs project → proposed Boris Markdown + review reports
zig build run -- --mode=mkdocs \
  --root=./fixtures/mini-mkdocs \
  --out=./.mkdocs-emit

# Mastodon archive → Boris Markdown (inventory + emit; no network)
zig build run -- --mode=mastodon \
  --root=./fixtures/mini-mastodon \
  --out=./.masto-report

# Evernote ENEX exports → read-only inventory (no Markdown emit; offline)
zig build run -- --mode=enex-inventory \
  --root=./fixtures/mini-enex \
  --out=./.enex-inventory

# Evernote ENEX exports → candidate Boris Markdown + decoded assets + reports
zig build run -- --mode=enex \
  --root=./fixtures/mini-enex \
  --out=./.enex-emit

# Substack export → read-only inventory (no Markdown emit; ignores subscriber CSVs)
zig build run -- --mode=substack-inventory \
  --root=./fixtures/mini-substack \
  --out=./.substack-inventory

# Substack export → candidate Boris Markdown + inventory, reports, provenance
zig build run -- --mode=substack \
  --root=./fixtures/mini-substack \
  --out=./.substack-out
```

This repository **is** the laboratory root, so `zig build` and `zig build test`
run directly here:

```bash
zig build
zig build test   # with BORIS_BIN exported or `boris` on PATH (see Boris pins)
```

### Flags

| Flag | Default | Meaning |
|------|---------|---------|
| `-h`, `--help` | | Print usage; exit 0 |
| `-q`, `--quiet` | off | Suppress progress lines |
| `--list-modes --json` | off | Print the deterministic mode catalog as JSON on stdout and exit 0 |
| `--progress-json` | off | Print machine-readable NDJSON progress records on stderr and suppress human progress lines |
| `--mode=MODE` | `astro` | `astro`, `astro-import-plan`, `astro-import-apply`, `wordpress` (`wp` / `wxr`), `wordpress-theme` (`wp-theme` / `kubrick-theme`), `instagram` (`ig` / `takeout`), `obsidian` (`obs` / `vault`), `tinderbox-inventory` (`tbx-inventory` / `tinderbox-inv`), `tinderbox` (`tinderbox-emit` / `tbx`), `notion` (`md-csv` / `notion-export`), `filed` (`filed-fyi`), `filed-scan`, `starlight` (`sl` / `evcc`), `asset-filename` (`assets` / `asset-compat` / `filename-compat`), `theme-archaeology` (`theme` / `theme-arch` / `theme-inventory`), `theme-materialize` (`materialize` / `theme-materialise`), `link-audit` (`links` / `output-audit`), `frontmatter-review` (`fm-review` / `fmreview`), `hugo-inventory` (`hugo-inv`), `hugo` (`hugo-emit`), `jekyll-inventory` (`jekyll-inv` / `jekyll-archaeology`), `jekyll` (`jekyll-emit`), `ghost-inventory` (`ghost-inv`), `ghost`, `mkdocs-inventory` (`mkdocs-inv`), `mkdocs` (`mkdocs-emit`), `mastodon-inventory` (`mastodon-inv` / `masto-inventory`), `mastodon` (`masto` / `mastodon-emit`), `atproto-inventory` (`atproto-inv`), `atproto` (`atproto-emit`), `enex-inventory` (`enex-inv`), `enex` (`enex-emit`), `substack-inventory` (`substack-inv`), or `substack` (`substack-emit`) |
| `--out=DIR` | `migration-report` | Output directory (**must differ from inputs**); must be explicit for `astro-import-plan` |
| `--root=DIR` | `.` | Astro archaeology root, Starlight project root, asset-filename content tree, theme scan root, Hugo project root for `hugo` / `hugo-inventory`, Jekyll site source root, generated HTML tree for `link-audit`, MkDocs project root for `mkdocs-inventory` / `mkdocs`, unpacked Ghost export root for `ghost-inventory` / `ghost`, unpacked Mastodon archive for `mastodon` / `mastodon-inventory`, AT Protocol export root for `atproto-inventory` / `atproto`, Evernote `*.enex` directory for `enex-inventory` / `enex`, or unpacked Substack export root for `substack-inventory` / `substack`; must be explicit for `astro-import-plan` |
| `--content-root=RELATIVE_DIR` | | Required by `astro-import-plan` and `astro-import-apply`; approved plain-Markdown root relative to `--root` |
| `--project-id=ID` | | Required by `astro-import-plan` and `astro-import-apply`; stable importer identity namespace |
| `--plan=FILE` | | Required by `astro-import-apply`; reviewed `import_plan.json` with adjacent `source_snapshot.json` |
| `--destination=DIR` | | Required by `astro-import-apply`; a previously nonexistent Boris source root |
| `--previous-manifest=FILE` | | Optional valid completed-apply evidence; preserves same-path import-record IDs only |
| `--ledger=FILE` | | Required by `theme-materialize`; adaptation ledger emitted by `theme-archaeology` |
| `--wxr=FILE` | | WordPress WXR/XML path (implies `--mode=wordpress`) |
| `--media=DIR` | | Optional offline local media/uploads tree (WordPress); never modified; no network |
| `--dump=DIR` | | Unpacked Instagram data-download root (implies `--mode=instagram`) |
| `--vault=DIR` | | Obsidian vault root (implies `--mode=obsidian`) |
| `--tbx=FILE` | | Tinderbox `.tbx` XML path (implies `--mode=tinderbox-inventory` unless `--mode=tinderbox`) |
| `--gate` | off | Tinderbox emit: run the pinned Boris parser on generated Markdown |
| `--relation-kinds=a,b` | | Tinderbox emit: allowlisted link type names → `relations:` (kind = type name) |
| `--relation-map=a=relates_to` | | Tinderbox emit: map Tinderbox type names onto closed Boris kinds |
| `--export=DIR` | | Unpacked Notion Markdown & CSV export root (implies `--mode=notion`) |
| `--filed-root=DIR` | | Filed.fyi Astro source root (implies `--mode=filed`) |
| `--locale=en` | `en` | Starlight discovery key (**en only**). Uses `src/content/docs/en/` when present; else root-locale files under `src/content/docs/` |
| `--max-pages=N` | `40` | Starlight converted-page cap (dogfood often 40–80) |
| `--boris=PATH` | `BORIS_BIN` / PATH | Product `boris` binary for Starlight compile verification; falls back to `BORIS_BIN` then `boris` on PATH |

| Exit code | Meaning |
|-----------|---------|
| 0 | Success |
| 2 | Usage error or invocation refusal: unknown or invalid flags, missing required flags, input/output overlap, a symlink in an input or output path, or an unowned non-empty `--out` |
| 3 | I/O or conversion failure after the invocation is accepted |

#### Machine-readable output

`--list-modes --json` writes one JSON document to stdout. Its `schema_version` is 1. Each entry in `modes` comes from the registry in `modes.zig` and includes the canonical `name`, `aliases`, `kind`, `family`, optional `inventory_mode`, `format_id`, `format_schema`, mode-specific `flags`, and `writes`. A flag row uses `input` or `output` for path arguments, `file` or `dir` for the path kind, and `extension` for a required file extension. The output is byte-stable across runs.

`--progress-json` writes one NDJSON record per line to stderr and suppresses human progress lines. The first record is `{"event":"hello","tool":"boris-migration-lab/<version>","progress_schema":1}`. A migration run then emits `phase-started` and `phase-finished` records for validation and for the mode kind, followed by one final record. Success ends in a `done` record with `exit` and `outputs`. Failure ends in an `error` record with `code`, `message`, and optional `path`. Records contain paths and diagnostic text, never file contents.

If argument parsing fails before a mode starts, `--progress-json` still emits the `hello` record and a final `error` record.

---

## Safety rules

1. **Preserve originals** — only writes under `--out`; WordPress and theme
   modes refuse any source/output overlap (including an output ancestor) before
   creating a stage.
2. **No network** — no fetches, no package installs, no oEmbed expansion.
3. **No destructive source ops** — no delete/rename of WXR, media, vault, or scan-root files.
4. **No product coupling** — imports no product compiler modules except the
   pinned `parser` package used as the astro-import-apply final gate and the
   optional Tinderbox `--gate`; the
   product binary is an explicit pinned prerequisite, never a build step.
5. **Deterministic** — sorted ids/paths; fixed field order; no host timestamps in report bodies.
6. **Never silently discard** — unsupported items are preserved under `content/_preserved/` (WordPress) or left raw in-place (Obsidian links) and listed in the report.
7. **Instagram** — no zip extraction; dump must already be unpacked. DMs, logins,
   followers, and ads trees are not read.
8. **Obsidian** — never ingest or commit a private vault; use a local path only.
   `.obsidian/`, `.git/`, `node_modules/`, and generated/output dirs are skipped.
9. **Tinderbox** — never mutate the source `.tbx`. Inventory and emit are
   one-way XML reads. Lab provenance never becomes Boris frontmatter keys.
   See [`docs/contracts/tinderbox-disposition.md`](docs/contracts/tinderbox-disposition.md).
10. **Notion** — official **Markdown & CSV** export only (already unpacked). No
   Notion API, OAuth, remote fetch, or private workspace data in the repo.
   Hidden/tooling dirs (`.git/`, `node_modules/`, `dist/`, …) are skipped.
11. **Asset-filename** — never relaxes Boris core path grammar; only rewrites
    under `--out`. Symlinks and destination collisions are rejected (no silent
    overwrite). No remote asset fetch and no source-site JavaScript execution.
12. **Theme-archaeology** — inventory only (writes under `--out`). Never
    executes JS/MDX, never fetches remotes, never follows embedded directives,
    never mutates the source theme. Ambiguous mappings are **review**, never
    guesses.
13. **WordPress-theme** — source-line inventory only (writes under `--out`).
    Never executes PHP/JS, loads WordPress, resolves plugin/database state,
    fetches remote assets, or claims universal WordPress compatibility. Every
    dynamic finding is retained in `manual_review.json`.
14. **WordPress and theme publication** — `wordpress`, `wordpress-theme`,
    `theme-archaeology`, and `theme-materialize` write a complete sibling stage
    and replace only an output carrying their exact
    `.boris-migration-lab-output` ownership marker. A non-empty unmarked
    `--out`, source/output symlink, or stale unowned stage is refused without
    mutation. Successful reruns replace the complete owned tree, so stale
    generated files cannot survive.
15. **Astro import plan** — never applies a plan, writes content, copies an
   asset, executes project code, or treats an inferred route as observed. Its
   exact supported profile and digest algorithm are in
   [`astro-import-plan.md`](docs/contracts/astro-import-plan.md). Every
   selected content-root component is opened without following symlinks.
16. **Astro import schemas** — Ajv is a test-only locked dependency under
   `schema-validation/`; it is not linked into Boris, shipped in product
   artifacts, or required by ordinary compiler execution.
17. **Hugo** — never mutates the project root, never executes templates or
   shortcode bodies (they are scanned as text), never fetches themes or the
   network. Front matter and `config.toml` are read by bounded scanners;
   anything unclassifiable is reported, never guessed. Shortcodes inside
   fenced code blocks are not counted. `--mode=hugo` writes a staged,
   ownership-marked `--out` (refusing source/output overlap), rewrites only
   `figure`, `ref`, `relref`, page-resource images, and links that name an
   emitted page; every other shortcode stays as text and is reported
   `human_review`. Hugo-only fields (`slug`, `weight`, `aliases`, `layout`,
   `type`, `url`) land in `provenance/<entity-id>.json` and
   `redirects.json`, never frontmatter. See
   [`docs/contracts/hugo.md`](docs/contracts/hugo.md).
18. **Jekyll** — never mutates the site source (inventory and emit write only under `--out`). Never
    executes Liquid, Ruby, `_plugins/*.rb`, or `jekyll build`; Liquid inside
    `{% raw %}…{% endraw %}` and fenced code blocks is inert text, and
    `_config.yml` is read only for `collections:`, `baseurl`,
    `permalink`, and `title` via a bounded line scanner (no YAML parser).
    Emit keeps every unresolved or unsupported Liquid call site verbatim and
    lists it in `report.json`; `permalink`, `categories`, and `layout` go to
    `provenance/<entity-id>.json`, never to frontmatter. See
    [`jekyll.md`](docs/contracts/jekyll.md).
19. **Ghost** — read-only inventory of an unpacked Ghost 5 Admin export. Never
    mutates `ghost-export.json` or `content/images/`, never calls the Ghost API
    or the network, and never copies `users` emails, password hashes, or tokens
    into the inventory. `--mode=ghost` emits candidate Boris Markdown from the
    same export: `members`/`paid`/`tiers` and `scheduled` rows land as
    `status: draft` (never `published`), `__GHOST_URL__` links resolve to
    `[[entity-id|label]]` or are reported, and local images are copied into
    sibling `<stem>.assets/` trees. See [`docs/contracts/ghost.md`](docs/contracts/ghost.md).
20. **MkDocs** — `mkdocs.yml` is inventory only. The `nav:` block is parsed
    by a bounded indentation parser; `!!python/...` YAML tags are recorded as
    `unsupported` and never evaluated. No plugin, macro, hook, theme, or
    Python runtime is executed. `mkdocs-inventory` emits no Markdown;
    `mkdocs` writes proposed Boris Markdown only under `--out` (nested
    `nav:` flattened to Trunk + Satellite pages, never Satellite-of-Satellite)
    and reports every transformed or reviewed construct. See
    [`docs/contracts/mkdocs.md`](docs/contracts/mkdocs.md).
21. **Mastodon** — reads an unpacked archive export only; never fetches remote
    statuses or media. Followers-only and direct posts are never written to
    `content/` (not even as drafts) and appear in reports as counts only, with
    no body text. Unlisted posts, polls, and anything else classed
    `human_review` are emitted as `status: draft`. Self-reply threads become
    one Trunk (the first post) with every later reply as a flat Satellite of
    it. `actor.json` key material is never copied. See
    [`docs/contracts/mastodon.md`](docs/contracts/mastodon.md).
22. **Evernote ENEX** — read-only, offline scanning and emit of `*.enex`
    notebook exports under `--root` (symlinked roots and `.enex` files are
    refused). All `DOCTYPE` declarations (`evernote-export3.dtd`, `enml2.dtd`,
    `recoIndex.dtd`) are ignored without fetching external DTDs or expanding
    external entities. `<en-crypt>` blocks are never decrypted and unsafe HTML
    is withheld (`human_review`), `<resource>` base64 decoding is bounded in
    memory with path-traversal rejection, notes emit as `status: draft` flat
    Satellites under one Trunk per `.enex` file, and raw `author`/email/GPS
    values are excluded from emitted pages and inventory output. See
    [`docs/contracts/enex.md`](docs/contracts/enex.md).
23. **Substack** — reads an unpacked Substack export (`posts.csv` + `posts/*.html`)
    only; originals are never mutated and no network requests are made.
    Subscriber PII files (`subscribers.csv`, `email_list*.csv`) are ignored and
    never opened or read. `post_id` and local image hrefs reject traversal,
    absolute paths, NUL bytes, and symlinks. `--mode=substack` emits flat
    Satellites (`parent: posts`) with closed frontmatter: restricted audiences
    (`only_paid`, `founding`, `only_free`) and `type=thread` always emit as
    `status: draft` (never `published`), remote images and `podcast_url` are
    never fetched, unsafe HTML is withheld to `report.json`, and literal Boris
    syntax is entity-escaped outside fenced code blocks. See
    [`docs/contracts/substack.md`](docs/contracts/substack.md).

---

## Theme archaeology (Astro / Starlight-shaped)

Read-only inventory of theme-shaped trees so a future converter (and humans)
can see what can be preserved versus what needs design work. This mode does
**not** generate a Boris theme; it emits a deterministic **adaptation ledger**
and a **boundary report**.

```bash
zig build run -- --mode=theme-archaeology \
  --root=./fixtures/mini-theme-astro \
  --out=/tmp/theme-arch-out
```

### What is inventoried

| Category | Typical sources |
|----------|-----------------|
| Layouts / templates | `src/layouts/**`, page `.astro` shells |
| CSS + imports | `*.css`, `@import`, `url(...)`, `<link rel=stylesheet>` |
| Fonts / images | `public/`, `src/assets/`, font/image extensions |
| Navigation / sidebar | text-scan of `astro.config.*` (`sidebar`, `slug`, `autogenerate`) |
| Components + MDX tags | `src/components/**`, PascalCase tags in MDX/Astro |
| Scripts / analytics / runtime | `<script>`, `client:*`, `import.meta.env`, analytics hosts |
| Licenses / provenance | `LICENSE` / `NOTICE` / `package.json` `license` field |

### Adaptation ledger fields

Each row in `adaptation_ledger.json` has:

| Field | Meaning |
|-------|---------|
| `source_path` | Scan-root-relative path (`/` separators) |
| `category` | `layout`, `css`, `font`, `image`, `navigation`, `component`, `mdx_tag`, `script`, `analytics`, … |
| `sha256` | File content hash when applicable; `null` for extracted evidence rows |
| `proposed_boris_equivalent` | Closed suggestion only (theme path, native Aside/Details, or `(none …)`) |
| `decision` | `preserve` · `adapt` · `review` · `drop` |
| `reason` / `evidence` | Deterministic classification code + line/path evidence |
| `unsupported_runtime` | `true` when the signal depends on JS/MDX/remote/env runtime |

### Outputs

| Output | Role |
|--------|------|
| `adaptation_ledger.json` | Full sorted ledger |
| `report.json` / `REPORT.md` | Counts + policy + human summary |
| `BOUNDARY.md` | What a future converter could safely generate vs human design work |

### Decision policy (closed)

| Decision | When |
|----------|------|
| **preserve** | Static CSS/fonts/images/license bytes transferable without reinterpretation |
| **adapt** | Closed mapping exists (layout → `theme/layouts/*.html` slots; Aside/Details tags) |
| **review** | Ambiguous or multi-valid (sidebar, unknown components, analytics placement) |

## Theme materialization (safe draft)

`theme-materialize` is the deliberately narrow second step after theme
archaeology. It consumes the archaeology ledger and emits a reviewable Boris
theme draft under `--out/theme/`. It copies only static assets whose ledger
decision is `preserve` **and** whose source file has no companion dropped
remote or traversal evidence, preserves recorded license files, and emits a
closed static layout shell for approved `adapt` layout rows. It does not execute
Astro, PHP, JavaScript, MDX, or template expressions, and it never modifies
the source tree.

```bash
zig build run -- --mode=theme-materialize \
  --root=./fixtures/mini-theme-astro \
  --ledger=/tmp/theme-arch-out/adaptation_ledger.json \
  --out=/tmp/theme-materialize-out
```

The output includes `materialize-manifest.json`, `MATERIALIZE-REPORT.md`, and
`PROVENANCE.md` when provenance rows are present. Treat the generated theme as
a starting point for human review, not as a promise that a source framework's
runtime behavior has been converted.
| **drop** | Out of scope or refused (remote fetch, traversal, islands, inline runtime scripts) |

Hostile fixture: [`fixtures/hostile-theme-astro/`](fixtures/hostile-theme-astro/)
(runtime scripts, remote CSS, duplicate assets, unsupported components, path
traversal, embedded directives). Friendly fixture:
[`fixtures/mini-theme-astro/`](fixtures/mini-theme-astro/).

**Why this stays in the lab:** theme conversion is a design problem (nav graph,
component vocabulary, trusted layout HTML). The product compiler copies
declared theme assets and slots only; it must not invent layout semantics from
Astro/MDX source.

## WordPress theme archaeology (classic/Kubrick-shaped)

`wordpress-theme` is a report-first benchmark for classic WordPress theme
source. It is intentionally separate from WXR content import: WXR describes
posts and pages, while this mode inventories PHP templates, static assets,
template relationships, hook calls, menu locations, and widget regions.

For block themes/FSE, it additionally inventories root `theme.json` and direct
`templates/*.html` as bytes-and-hashes evidence only. It does not parse block
JSON, render block markup, execute PHP or JavaScript, or claim WordPress parity.

The lab emits:

| Output | Role |
|---|---|
| `inventory.json` | Sorted file inventory plus line-level PHP/menu/widget/hook evidence |
| `slot_mapping.json` | Line-evidenced Boris slot candidates, all requiring human review; absent evidence produces no candidate |
| `manual_review.json` | Every detected unsupported or dynamic behavior with source path, line, evidence, and decision |
| `prototype/main.html` | Minimal no-runtime Boris layout contract smoke input (one `{{title}}`, one `{{content}}`, no asset claim) |
| `report.json` / `REPORT.md` | Counts, preserve/adapt/review/drop decisions, and evidence boundary |

The checked-in fixture at
[`fixtures/mini-wordpress-kubrick/`](fixtures/mini-wordpress-kubrick/) is
synthetic because no Kubrick source was supplied locally and this lab does not
retrieve external themes. It models classic file names and behaviors; it must
not be read as authentic Kubrick code or universal WordPress coverage.

The prototype is deliberately not a theme converter: source assets remain
inventory evidence and are not copied or referenced. Candidate slots require
an exact scanned source line and remain review items; missing evidence is not
filled from WordPress conventions or template filenames.

---

## Asset filename compatibility (content-local)

Boris core content-local assets accept only ASCII path segments
`[A-Za-z0-9._-]+` under sibling `{page-stem}.assets/` trees (normative:
[docs/contracts/content-local-assets.md](https://github.com/drawmeanelephant/boris/blob/2eb2c915b37ff0eecd7ea0778d6e481a8aea60c7/docs/contracts/content-local-assets.md)).
Astro/Starlight archives frequently use **spaces**, **Unicode**, or **literal
`%20`-style** names that the product compiler rejects by design.

`--mode=asset-filename` is the lab adapter for that gap:

1. Discover Markdown pages and sibling `{stem}.assets/**` trees under `--root`
   (or `--root/content` when present).
2. Detect within-tree paths Boris would reject; leave already-safe names
   unchanged.
3. Deterministically sanitize unsafe segments (URL-decode `%XX` first; spaces /
   non-ASCII / other punctuation → `-`; preserve nested directories).
4. Copy accepted assets into `--out/content/` under sanitized destinations.
5. Rewrite Markdown image and link destinations (fence-aware) to the sanitized
   paths, including `%20` reference forms of original names.
6. Record every asset with **original path**, **destination path**, **action**,
   **reason**, and **SHA-256** in `asset_filename_manifest.json`.
7. Record Markdown rewrites in `rewrite_manifest.json`.
8. Reject **destination collisions** and **case collisions** (ASCII
   case-fold); first source path wins; never silent overwrite.
9. Reject **symlinks** and **traversal** within-tree forms; leave hostile
   `../` Markdown destinations unre-written for human review.
10. Keep the source tree byte-identical; repeated runs are byte-identical.

```bash
zig build run -- --mode=asset-filename \
  --root=./fixtures/hostile-asset-filenames \
  --out=/tmp/asset-filename-out
```

| Output | Role |
|--------|------|
| `content/**` | Sanitized pages + `.assets/` trees |
| `asset_filename_manifest.json` | Source → dest inventory (reason + SHA-256) |
| `rewrite_manifest.json` | Markdown destination rewrites |
| `report.json` / `REPORT.md` | Counts + policy + human summary |

Hostile fixture: [`fixtures/hostile-asset-filenames/`](fixtures/hostile-asset-filenames/)
(spaces, Unicode, `%20` names, nested dirs, case collision, sanitized-name
collision, traversal refs, symlink).

**Why this stays in the lab (not Boris core):** product path validation is a
deliberate fail-closed safety boundary for publish correctness, incremental
cleanup, and portable URLs. Migration archives are dirty by nature; sanitizing
them is a one-way import concern with provenance, not a reason to widen the
runtime contract.

---

## Filed.fyi first slice

This developer-only proof accepts a **read-only clone or checkout** of Filed.fyi
and only reads these observed Astro collection directories:

```text
src/content/docs/changelog/   # exactly one .md or .mdx record
src/content/docs/releases/    # exactly three .md or .mdx records
```

Run it from this directory with an output directory outside the Filed.fyi
checkout:

```bash
zig build run -- --mode=filed \
  --filed-root=/absolute/path/to/filed-fyi \
  --out=/tmp/filed-boris-content
```

It creates `content/changelog/index.md` and `content/releases/index.md` as
Trunks, plus one changelog and three release Satellites with closed Boris `id`,
`title`, `parent`, `status`, and `tags` frontmatter. Source trees are never
rewritten. The run fails if the source does not have the expected one-plus-three
record cardinality.

### Parent key normalization (Filed adapter only)

Filed archives commonly use legacy structural parent keys that product Boris
**rejects** as unknown (`EFRONTMATTER`). The lab rewrites them **only under
`--out`**:

| Source key | Result |
|------------|--------|
| `parentEntry: <id>` | → emitted `parent: <id>` (`normalized`) |
| `parent_entry: <id>` | → emitted `parent: <id>` (`normalized`) |
| `parent: <id>` only | → emitted `parent: <id>` (`identity`) |
| legacy + canonical, **same** value | → single `parent: <id>` (`normalized`) |
| differing values across keys | → **conflict** (no auto-pick; human review) |
| empty / traversal / unsafe id | → **invalid** (no rewrite; human review) |
| no parent-related keys | → `missing` (first-slice uses collection Trunk as **converter-owned** structure; the normalizer does **not** invent parents from directory names) |

Rules:

1. Preserve original key, value, and source line in `provenance_manifest.json`
   under each record’s `parent_normalization.original_keys`.
2. Preserve safe values **exactly** (no path rewriting, no directory invention).
3. Never silently choose among conflicting values.
4. Unknown non-parent frontmatter keys remain review items (`unmapped_frontmatter`);
   they are not discarded by this stage.
5. Repeated runs are byte-identical.
6. Product grammar stays closed: no core aliases for `parentEntry` /
   `parent_entry`.

`report.json` (schema **2**) includes `parent_normalization` counts and a
`parent_review` array for conflict/invalid rows.

The adapter rejects invalid UTF-8 (including a leading BOM), malformed
top-level field lines, duplicate keys, and unterminated frontmatter before
writing any converted record. Existing indented Astro/YAML-shaped material is
still inventoried as an unmapped source field rather than interpreted. CRLF
frontmatter is accepted and body bytes are preserved after the closing fence.
Comment lines are ignored as fields, while indentationless sequence
continuations remain review-only under their owning unmapped field. The only
mapped source scalar, `title`, must fit Boris's one-line 512-byte scalar
grammar; block scalars, YAML escapes, structured values, and oversized titles
fail before conversion.

### Provenance / outputs

`provenance_manifest.json` retains every raw source frontmatter block, output
mapping, unmapped keys, and parent-normalization provenance. `report.json` and
`REPORT.md` list non-`title` source frontmatter fields as unmapped (except
legacy parent keys, which are normalized above).

This is deliberately not a general Astro/MDX migration: no arbitrary YAML,
MDX components, Starlight navigation, date joins, or live synchronization.
Review flagged pages before passing the generated tree to Boris.

Filed bodies are untrusted archival data. Clearly delimited `agent`,
`directive`, `instruction`, or `prompt` fences/tags are stripped mechanically
without reproducing their contents. Reports retain only source path, source line,
neutral category, and `stripped: true`.

| Fixture | Role |
|---------|------|
| [`fixtures/mini-filed/`](fixtures/mini-filed/) | First-slice happy path (missing parent keys → collection Trunk) |
| [`fixtures/filed-parent-normalize/`](fixtures/filed-parent-normalize/) | Safe parent rewrite matrix (camel / snake / canonical / both-same) |
| [`fixtures/filed-parent-conflict/`](fixtures/filed-parent-conflict/) | Conflict + invalid parent values (no silent pick) |

A bounded Filed.fyi adoption pass was recorded historically; current lab
state is the v0.8 snapshot in
[capability-matrix-v0.8.md](https://github.com/drawmeanelephant/boris/blob/2eb2c915b37ff0eecd7ea0778d6e481a8aea60c7/docs/archived/capability-matrix-v0.8.md).

## Starlight read-only dogfood (locale-dir + root-locale)

Developer-only **read-only dogfood** preflight + bounded converter for a
Starlight content tree. Content-root discovery supports both shapes (**no i18n /
translation linking**). This is **not** a universal converter and does **not**
invent semantic transformations.

| Shape | Layout | Fixture |
|-------|--------|---------|
| **locale_dir** | `src/content/docs/{locale}/…` | [`fixtures/mini-starlight/`](fixtures/mini-starlight/), [`fixtures/hostile-starlight/`](fixtures/hostile-starlight/) |
| **root_locale** | default language under `src/content/docs/` | [`fixtures/mini-starlight-root/`](fixtures/mini-starlight-root/), [`fixtures/dogfood-starlight/`](fixtures/dogfood-starlight/) (~67 pages) |

When `--locale=en` and `src/content/docs/en/` exists with markdown, that directory
is used. Otherwise the lab uses the docs root and skips sibling first-level dirs
that look like locale codes (`de`, `zh-cn`, …). Routes are `/en/…` for locale-dir
and `/…` for root-locale.

### What it does

1. **Discovers** the content root (locale-dir vs root-locale) and inventories
   markdown, route-style and relative links, frontmatter keys (line-oriented, not
   full YAML), MDX imports/components, sidebar evidence from `astro.config.*`
   (text scan only), and local/public assets.
2. **Selects candidates deterministically**: lexicographic path order, drop
   underscore partials (`_foo.mdx`), apply `--max-pages` (default 40). **No**
   preferred-section allowlist.
3. **Detects entity collisions** (same route/entity from multiple sources): first
   source path wins; others get deterministic `-2`, `-3`, … suffixes; all rows are
   listed for human review (no silent overwrite).
4. **Emits** a Boris candidate tree under `--out/content/` with closed frontmatter
   only: `id`, `title`, `parent`, `status`, `tags`.
5. **Rewrites** internal markdown routes/relative links to `[[entity-id]]` **only**
   when the target exists in the converted entity map; otherwise writes an explicit
   `link_review.json` row (unresolved routes, fragments, attribute links, assets,
   external URLs).
6. **Migrates proven Markdown images** into Boris page-sibling `{stem}.assets/`
   trees under `--out` when the source file resolves relative to the document
   directory or under `public/` (site-absolute `/…`). Missing, escape, and
   non–Boris-safe paths are left unchanged with explicit review reasons — never
   invented. Query strings on image URLs are dropped (same as link targets);
   `#fragments` are reattached when present.
7. **Sidecar manifests** (deterministic; repeated runs byte-identical):

   | Manifest | Contents |
   |----------|----------|
   | `selection_manifest.json` | Selected source files + exclusion reasons |
   | `route_map.json` | Route / entity / output mapping |
   | `link_review.json` | Internal links, unresolved, external, assets |
| `relationship_target_inventory.json` / `RELATIONSHIP_TARGET_INVENTORY.md` | Site-wide deterministic exact-key target discovery, including selection/exclusion and duplicate-key evidence |
| `relationship_candidate_classification.json` / `RELATIONSHIP_CANDIDATE_CLASSIFICATION.md` | Exact eligible-key review join: `selected`, `inventoried`, `ambiguous`, `absent`, or `invalid`; no relation emission |
   | `relation_candidates.json` | Review-first Filed-shaped relationship values + converted-entity resolution |
   | `heading_fragments.json` | Fragment inventory (headings **not** verified) |
   | `assets_manifest.json` | Inventory + migrated page assets (exists + SHA-256 when proven) |
   | `nav_flatten.json` | Sidebar/nav evidence (text scan only) |
   | `unsupported_manifest.json` | Unmapped FM + MDX + entity collisions |
   | `boundary_manifest.json` | **preserved** / **stripped** / **manual_review** |
   | `provenance_manifest.json` | Raw frontmatter + source provenance |
   | `compile_report.json` | Optional Boris compile attempt |
   | `report.json` / `REPORT.md` | Machine + human summaries |

8. **Preserves source read-only** and proves immutability + repeated-run byte
   determinism in fixture tests (including dogfood-scale and hostile fixtures).
9. **Attempts a Boris compile** of the candidate (when `boris` +
   `layouts/main.html` are findable) and records the result in `compile_report.json`.
10. **Does not** couple product `boris` into the lab binary; image copies stay
    under `--out/content/**` only.

### Relationship candidate sidecar

### Relationship target inventory

Every Starlight run also writes `relationship_target_inventory.json` and a
short Markdown summary. The inventory follows the migration mode's normal
Markdown discovery and selection rules, preserving one path-derived exact key
per discovered source page. Version 2 records `source_slug_state`: a safe
explicit `frontmatter.slug` becomes the exact key; missing, empty, and invalid
slug values retain a deterministic path-derived fallback and their state. Files
under the discovered content root that are not Markdown/MDX are explicit
`unsupported_source_file_type` rows rather than pages. It records source
provenance, the original and normalized key, converted-page evidence when the
page was selected, and an explicit eligibility or exclusion reason. Duplicate
exact keys are retained as separate rows with `duplicate_exact_key`; no first
match is selected. Draft frontmatter remains conversion evidence under the
existing migration rules, but is explicitly excluded from relationship-target
eligibility with `draft_frontmatter`.

This is a versioned discovery artifact for the exact-key review join below. It
performs no fuzzy matching, semantic-relation emission, or source/converted-page
mutation. The lab's source format remains
Markdown/MDX only; files outside its established discovery rules are not
silently treated as relationship targets.

### Relationship candidate classification

Every relationship candidate receives one deterministic classification in
`relationship_candidate_classification.json`: `selected` requires an existing
explicit mapping rule (none is inferred), `inventoried` means one eligible
exact-key target exists, `ambiguous` means multiple eligible exact-key targets
exist, `absent` means none exists, and `invalid` means the source value is not a
supported target scalar. Matching is case-sensitive and exact; the report never
guesses from titles, paths, or fuzzy text, emits no Boris relations, and mutates
neither source nor converted pages.

`relation_candidates.json` inventories only these known Filed-shaped source
fields: `relatedEntries`, `relatedHaiku`, `relatedLimerick`, `relatedLorelog`,
`mascotRef`, `concepts`, and `escalationPath`. Each deterministic row retains
the source path, generated output path, source entity, source field and line,
raw value, safe normalized target when available, converted-entity resolution,
optional proposed kind, the product relation ordinal/bound evidence, and an
explicit review reason.

The lab recognizes the proven `{slug: ...}` object shape for `relatedHaiku`
and `relatedLimerick`; other object shapes and fields remain review-only. It
accepts only a single string `slug` member: empty values, unquoted numeric,
boolean, or null values, extra members, nested values, and arrays stay as
source-located review rows with their original value intact.
It proposes `relates_to` only for target-like values from the five
`related*` / `mascotRef` fields that resolve against the converted entity map.
`concepts` and `escalationPath` are always review-only. Malformed values,
non-scalar mappings, ambiguous or unresolved targets, self-targets, and
candidates beyond Boris's 16-relations-per-page product bound remain in the
sidecar; none are silently truncated. The sidecar never writes `relations:` to
generated Markdown and does not change Boris core grammar or IR.

Duplicate resolved `(proposed_kind, resolved_entity)` tuples are compared in
source order. The first tuple retains its ordinary ordinal and limit status.
Every later duplicate remains visible with `proposed_kind: "relates_to"`,
`review_reason: "duplicate_product_relation"`, and null ordinal/limit fields;
it does not consume another product-limit slot. Here `proposed_kind` records a
defensible semantic mapping, not eligibility for automatic emission.

Bounded real-site relationship-candidate results are summarized in the v0.8
snapshot [capability-matrix-v0.8.md](https://github.com/drawmeanelephant/boris/blob/2eb2c915b37ff0eecd7ea0778d6e481a8aea60c7/docs/archived/capability-matrix-v0.8.md).

### Boundary classes

| Class | Meaning |
|-------|---------|
| **preserved** | Body text or asset inventory retained without invented semantics |
| **stripped** | Untrusted agent/directive/instruction/prompt fences removed; payload never replayed |
| **manual_review** | Human migration work still required (MDX, FM, links, fragments, collisions, assets, deep paths, …) |

### Supported / unsupported matrix

| Area | Status | Notes |
|------|--------|-------|
| Content root `docs/{locale}/` | **Supported** | Locale-directory shape |
| Content root `docs/` (default locale) | **Supported** | Root-locale shape; sibling locale dirs skipped |
| Frontmatter `title` | **Supported** | Mapped into Boris `title` |
| Frontmatter `id` / `parent` / `status` / `tags` | **Emitted by converter** | Source values of those keys (if any) are listed unmapped; converter owns the closed grammar |
| Other YAML keys (`sidebar`, nested maps, sequences, …) | **Unsupported** | Retained raw in provenance; never interpreted |
| Known Filed relationship fields | **Review evidence** | `relation_candidates.json`; no product relation emission or invented semantics |
| Full YAML / JS config evaluation | **Unsupported** | `astro.config.*` text-scanned for sidebar evidence only |
| Markdown body | **Supported** | Passed through after MDX import strip + untrusted-fence strip |
| MDX imports / components | **Unsupported** | Inventoried; tags neutralized; not executed |
| Internal markdown route / relative links | **Conditional** | Wiki rewrite only when target entity is in the converted entity map |
| Fragments (`#heading`) | **Review** | `heading_fragments.json`; heading not verified |
| Attribute `href` / `to` routes | **Review only** | Never auto-rewritten |
| External links | **Left as-is** | Inventoried as external |
| Local / public Markdown images | **Conditional** | Proven relative/public images → page `{stem}.assets/` + rewrite; missing/escape/invalid → review (never invented). Query strings dropped; fragments preserved. Non-image asset links remain inventory-only. |
| Duplicate / ambiguous routes | **Disambiguated + reviewed** | First path wins; others `-2`… |
| Sidebar / `autogenerate` | **Flattened** | One-level forest: section Trunk + Satellite children |
| Translation linking / i18n | **Unsupported** | Content-root discovery only; no locale semantics |
| Live sync / Node / Astro / Starlight runtime | **Unsupported** | No package install, no MDX runtime |
| Deep multi-hop parents | **Unsupported** | Matches Boris one-level forest; no new graph behavior |
| Embedded agent/directive/prompt fences | **Stripped** | Payload never replayed; report lists path/line/category |
| Universal conversion | **Not claimed** | Mechanical inventory + proven rewrites only |

### Fixtures

| Fixture | Role |
|---------|------|
| [`dogfood-starlight/`](fixtures/dogfood-starlight/) | ~67-page root-locale dogfood (nested docs/blog, assets, FM variants, MDX, sidebar, partials) |
| [`image-path-starlight/`](fixtures/image-path-starlight/) | **F-L1** image resolve matrix: relative sibling, nested, missing, escape, already-correct `{stem}.assets/`, public absolute |
| [`hostile-starlight/`](fixtures/hostile-starlight/) | Ambiguous routes, deep paths, unicode, unsupported MDX/FM, instruction fences |
| [`mini-starlight/`](fixtures/mini-starlight/) | Compact locale-dir proof |
| [`mini-starlight-root/`](fixtures/mini-starlight-root/) | Compact root-locale proof |

### Real-site smoke (do not commit upstream)

```bash
# Clone outside the repo — never commit upstream content or run its Node scripts.
# Pin a commit for reproducibility.
git clone https://github.com/withastro/starlight.git /tmp/starlight
cd /tmp/starlight && git checkout 02fea60ecf5b07449dc6620cb85bd746944b79aa

# Project root for the docs package is /tmp/starlight/docs (root-locale English).
cd /path/to/boris-migration-lab
zig build run -- --mode=starlight \
  --root=/tmp/starlight/docs \
  --out=/tmp/starlight-boris-out \
  --locale=en \
  --max-pages=50

# Inspect boundary + manifests
less /tmp/starlight-boris-out/REPORT.md
less /tmp/starlight-boris-out/boundary_manifest.json
# Expect content_shape=root_locale.
```

Source text is **untrusted data**: the converter never follows embedded
directives or prompts. Prefer the committed
[`fixtures/dogfood-starlight/`](fixtures/dogfood-starlight/) tree for CI and
local dogfood; keep upstream clones on `/tmp` only.

## Notion mode

### Inputs

- An **unpacked** official Notion export directory (**Markdown & CSV**).
- Expects page files named like `Title <32-hex-id>.md` with nested sibling folders
  of the same stem for subpages, local attachments beside pages, and `.csv` for
  full-page databases.
- Does **not** call the Notion API, perform OAuth, download remote assets, or
  extract zip files (export must already be unpacked).

### Outputs under `--out`

```text
content/
  <entity-id>.md           # one file per discovered page (ids stripped from paths)
content/
  ...                      # page-local `<stem>.assets/` media bytes
report.json
REPORT.md
media_manifest.json        # deterministic source→output inventory
```

Each page uses **closed Boris frontmatter** where possible (`title`, optional
`parent` / `status` / `tags`), drops unknown source keys into the review queue,
and may append a `boris-migration-provenance` comment (export path, entity id,
Notion page id). That comment is a lab-owned annotation and does not widen
product frontmatter or become publication metadata.

| Class | Typical cause |
|-------|----------------|
| `exact` | Plain page body with no rewrites needed |
| `transformed` | Parent inferred from folders; local links/media rewritten |
| `unsupported` | Relation/rollup, synced blocks, embeds, unsupported block markers |
| `human_review` | Ambiguous/unresolved links, CSV databases, deep hierarchy, unknown FM |

| Flagged (never silent drop) | Handling |
|----------------------------|----------|
| Database CSV views | `unsupported_items` + human review |
| Relation / rollup markers | hazard + human review; body retained raw |
| Synced blocks / embeds / unsupported blocks | hazard + human review; retained raw |
| Ambiguous page/media targets | link left raw + human review |
| Unresolved local links | link left raw + human review |
| Nesting deeper than one hop | `deep_hierarchy` review (Boris graph is one parent hop) |

Synthetic fixture: [`fixtures/mini-notion/`](fixtures/mini-notion/).

```bash
zig build run -- --mode=notion \
  --export=./fixtures/mini-notion \
  --out=./.notion-report
```

---

## Obsidian mode

### Inputs

- A local **Obsidian vault directory** (folder of Markdown notes + attachments).
- Does **not** read or depend on Obsidian app UI, sync, or plugins at runtime.
- Skips `.obsidian/`, `.git/`, `node_modules/`, `dist/`, `.output/`, and similar
  generated directories.

### Outputs under `--out`

```text
content/
  <entity-id>.md           # one file per vault note (path-mapped id)
content/
  ...                      # page-local `<stem>.assets/` attachment bytes
report.json
REPORT.md
attachments_manifest.json
```

### What phase-1 does

| Step | Behavior |
|------|----------|
| Discover | Deterministic walk of vault Markdown (`.md` only as pages) |
| Frontmatter | Keep closed Boris keys (`id`, `title`, `parent`, `status`, `tags`); drop/report unknown keys |
| Entity ids | Vault-relative path → wiki-safe id (spaces → `-`; case preserved) |
| Wiki links | Rewrite `[[Note]]` / `[[Note\|alias]]` only when the target resolves **unambiguously** |
| Embeds | Rewrite unambiguous `![[asset]]` to Markdown image/link; flatten unambiguous note embeds to `[[entity-id]]` |
| Attachments | Copy referenced bytes page-locally (duplicating shared sources per page); unreferenced inventory is evidence-only in schema 2 `attachments_manifest.json` |
| Review report | Unresolved, ambiguous, heading/block refs, Canvas, Dataview, plugin syntax, unsupported embeds |

### What phase-1 does **not** do

- Dataview / DataviewJS evaluation or live queries
- Canvas conversion
- Plugin behavior (Tasks, Templater, etc.)
- Heading or block-reference rewrite (`[[Note#Heading]]`, `[[Note#^block]]`)
- Silent drop of unresolved/ambiguous links (left raw + reported)
- Product compiler / contract changes

### Link resolution rules

1. Exact vault path / stem (`Notes/Beta`, `Notes/Beta.md`)
2. Exact mapped entity id (`Notes/Beta`)
3. Sanitized target equals entity id (`Q1 Plan` → `Q1-Plan` when unique)
4. Unique **path-suffix** on vault stem (`Concept Board/X` → `Vault/Concept Board/X`)
5. Unique path-suffix on sanitized entity id
6. Unique basename (`Beta` → single note named `Beta.md`)
7. Unique last-segment basename when the target contains `/`
8. Multiple matches → **ambiguous** (raw retained)
9. No match → **unresolved** (raw retained)
10. Templater / `${…}` / `<%…%>` wiki targets → **plugin_template** (raw + plugin hazard; not unresolved)
11. Inside fenced code → left unchanged

Entity ids that collide after sanitization (e.g. `Hello World.md` vs
`Hello-World.md`) are **disambiguated** deterministically (`…-2`, `…-3`, …) so
output paths never clobber; collisions are listed under `unsupported_items`.

### Fixture

[`fixtures/mini-obsidian/`](fixtures/mini-obsidian/) — public synthetic vault
(collisions, path-suffix links, Templater placeholders, spaces, embeds,
Dataview, Canvas, ignored `.obsidian` / `node_modules`). Coverage notes:
[`fixtures/mini-obsidian-README.md`](fixtures/mini-obsidian-README.md).

### Compile generated content with product Boris

```bash
# after a successful migration-lab run
./zig-out/bin/boris \
  --input /tmp/obs-mig-report/content \
  --html-dir /tmp/obs-site \
  --quiet
```

Parent graph and wiki targets may still need author follow-up (one-level Trunk /
Satellite rules). See [`docs/MIGRATION.md`](docs/MIGRATION.md).

---

## Tinderbox modes

Read-only `.tbx` XML archaeology, then optional one-way Markdown emit. The
source document is never mutated. Lab provenance never becomes Boris
frontmatter keys. Contracts:

- [`docs/contracts/tinderbox-disposition.md`](docs/contracts/tinderbox-disposition.md)
- [`docs/contracts/tinderbox-named-links.md`](docs/contracts/tinderbox-named-links.md)
- [`docs/contracts/tinderbox-rich-text.md`](docs/contracts/tinderbox-rich-text.md)

### Inventory (`--mode=tinderbox-inventory`)

Parses outline notes, attribute bags (system vs user), links (including text-link
offsets), aliases, and prototypes. Writes:

```text
inventory.json
INVENTORY.md
```

`--tbx=FILE` selects the document and implies this mode unless `--mode=tinderbox`.

### Emit (`--mode=tinderbox`)

Writes candidate `content/` plus `report.json` / `REPORT.md`.

| Source | Landing |
|--------|---------|
| `$BorisId` if wiki-safe, else name slug | `id:` |
| `$BorisParent` else outline parent | `parent:` |
| `$Tags` | `tags: []` |
| `$BorisStatus` when `draft`/`published`/`archived` | `status:` |
| Untitled basic links (`*untitled` / `note` / `related`) | `[[entity-id]]` |
| Named types via `--relation-map=agree=relates_to` | `relations: [relates_to=target]` |
| Allowlisted named types (`--relation-kinds`) | `relations: [kind=target]` using the Tinderbox type name |
| HTML `<p>` / `<b>` / `<i>` companions | Markdown body (`**` / `*`); other tags stay `$Text` |
| Prototypes, agents, adornments, aliases | skipped as pages; listed in the report |
| Prototypes container (`Prototypes` + prototype children) | skipped as a page unless stamped (`$BorisId` / `$ExportClass`); listed in the report |
| Unknown user attrs | dropped + listed |

Optional `--gate` runs the pinned Boris parser on generated pages.

```bash
zig build run -- --mode=tinderbox \
  --tbx=./fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx \
  --out=./.tbx-emit \
  --relation-map=agree=relates_to,disagree=relates_to,example=relates_to,clarify=relates_to \
  --gate
```

An optional Mac-only AppleScript seeder lives at
[`scripts/seed-tinderbox-corpus.sh`](scripts/seed-tinderbox-corpus.sh). It
creates a **new** document and will only save inside this repository. It
refuses Desktop / playground paths and will not overwrite the golden
`Grok-Bot-Feature-Corpus.tbx`.

### Fixture

[`fixtures/mini-tinderbox/`](fixtures/mini-tinderbox/) — Tinderbox 11 Feature
Corpus (hierarchy, named links, one text link, one alias, prototypes, `$URL`).

```bash
zig build run -- --mode=tinderbox-inventory \
  --tbx=./fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx \
  --out=./.tbx-inventory

zig build run -- --mode=tinderbox \
  --tbx=./fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx \
  --out=./.tbx-emit
```

---

## Instagram mode

### Inputs

- **Unpacked Instagram data-download** root (Meta “Download your information”).
- Expects `your_instagram_activity/content/` (or a top-level `content/`) with
  `posts_*.json` / `posts_*.html`, optional `reels*`, `stories*`, `other_content*`.
- Local `media/` tree referenced by export URIs.

### Outputs under `--out`

```text
content/
  instagram.md                 # Trunk
  instagram/posts/YYYY/MM/YYYY-MM-DD-caption-slug.md
  instagram/reels/YYYY/MM/YYYY-MM-DD-caption-slug.md
  instagram/stories/YYYY/MM/YYYY-MM-DD-caption-slug.md
  instagram/other/YYYY/MM/YYYY-MM-DD-caption-slug.md
  instagram/tags/<tag-slug>.md # generated hashtag indexes
theme/
  layouts/main.html
  footer.html
  assets/css/site.css
report.json
REPORT.md
media_manifest.json            # clean provenance for a later enrichment pass (no OCR)
```

Each page uses **closed Boris frontmatter only**: `id`, `title`, `parent`,
`status`, `tags`. Public routes use UTC dates plus a caption-derived slug;
durable export ids and fallback hashes remain in reports and final hidden
provenance. Captions render as safe natural paragraphs: raw HTML and Markdown
control syntax are escaped, while validated `@mentions` and generated hashtag
links are the only links injected by the transformer. Dates, media, and archive
feed cards are human-readable; source paths and conversion evidence stay out of
the visible page body.
Present media is copied unchanged into the owning page's `<stem>.assets/` tree
with a deterministic human destination derived from the final record identity:
`YYYY-MM-DD-caption-slug-01.jpg`, `-02`, and so on in source carousel order.
Archive-trunk feed covers are deterministic second copies under
`content/instagram.assets/`; post media is never theme-owned.
Only lowercase `jpg`, `jpeg`, `png`, `gif`, `webp`, `mp4`, and `mov` extensions
are accepted for public destinations. The original Instagram URI is retained in
the manifest and hidden page provenance as audit evidence; it is never used as
a public filename or rendered media reference.
JSON captions using Meta's escaped Latin-1/UTF-8 form are repaired only when
the resulting bytes validate as UTF-8; repaired pages are marked
`meta-latin1-repaired` in provenance and classified as `transformed`. Ordinary
UTF-8 captions remain unchanged. A caption that still carries a mojibake
signature after the attempt — mixed escaped and genuine Unicode, or text encoded
more than once — is marked `suspected-mojibake-unrepaired` and classed
`human_review`; the lab never reports such a caption as clean `utf-8`.

The dump is untrusted input. Media URIs that would escape the dump on read or
the output root on write — a `..` component, an absolute path, a Windows
separator, or a drive prefix — are rejected before any filesystem access, class
the record `human_review`, and appear in the report as
`unsafe media uri rejected`. Symlink/reparse-point media path components are
also refused before copying. Caption text is escaped into ordinary paragraphs,
so it cannot become live Markdown or HTML. See `fixtures/hostile-instagram/`.

| Class | Typical cause |
|-------|----------------|
| `exact` | Simple photo record with durable id |
| `transformed` | Carousel, video, reel/story, HTML-source parse |
| `unsupported` | other/unknown archive kinds, malformed JSON placeholder |
| `human_review` | Missing media, unsafe/symlink media path, encoding concern |

Synthetic fixture: [`fixtures/mini-instagram/`](fixtures/mini-instagram/).

Compile the generated site with product Boris:

```bash
# from repo root after a successful migration-lab run
./zig-out/bin/boris \
  --input /tmp/ig-mig-report/content \
  --theme /tmp/ig-mig-report/theme \
  --html-dir /tmp/ig-site \
  --quiet
```

---

## WordPress mode

### Inputs

- **WXR/XML export** from Tools → Export in WordPress (or a synthetic fixture).
- **Optional `--media=DIR`** — offline local mirror of `wp-content/uploads/`
  (relative paths like `2024/01/hero.png`). Optional: without it, media refs are
  inventoried as unverified / missing and never invented. **No network fetch**,
  scraping, or WordPress API.

### Outputs under `--out`

```text
content/
  posts.md              # synthetic trunk stub (when posts exist)
  pages.md              # synthetic trunk stub (when pages exist)
  posts/<slug>.md       # migrated posts
  posts/<slug>.assets/… # verified local media copied page-local (when --media matches)
  pages/<slug>.md       # migrated pages
  pages/<slug>.assets/… # same for pages
  _preserved/<type>-<id>.md   # attachments, custom post types, etc.
report.json             # machine-readable (schema_version 3)
REPORT.md               # human-readable twin
media_manifest.json     # deterministic media materialization audit
```

### Local media materialization (`--media`)

When `--media=DIR` contains a **verified** local match for a WordPress upload URL:

1. Copy bytes into the output page’s sibling asset tree
   (`content/posts/example.md` → `content/posts/example.assets/…`).
2. Preserve a deterministic, collision-safe within-tree path (prefer the uploads
   key `YYYY/MM/file.ext` when Boris-safe).
3. Rewrite matching Markdown and retained raw HTML media references to the
   page-local path (`example.assets/YYYY/MM/file.ext`).
4. Record the outcome in `media_manifest.json` and summarize in `REPORT.md`.

### Supported reference forms

| Form | Behaviour |
|------|-----------|
| Full `…/wp-content/uploads/YYYY/MM/file.ext` | Exact inventory match |
| Relative `uploads/YYYY/MM/file.ext` | Exact inventory match |
| Site-absolute `/wp-content/uploads/…` | Exact inventory match |
| Percent-encoded path segments (`my%20photo.png`) | Lookup decodes then matches disk name; reason `percent_decoded_lookup` |
| HTML `src` / `href` / `poster` / media attrs | Harvested from body (Markdown or retained HTML) |
| `data-src` / `data-lazy-src` | Harvested; `<img>` with these attrs is **kept as raw HTML** (not collapsed to Markdown) so rewrite can apply |
| `srcset` / `data-srcset` | Each URL token harvested and rewritten; same raw-HTML preservation as lazy attrs |
| Basename-only (`hero.png`) | Unique basename only; else `ambiguous` |
| Query / fragment on matched URL | Dropped on rewrite (`query_string_dropped` / `fragment_dropped`) |

When media is **unresolved** (missing, ambiguous basename, traversal/symlink/
absolute escape, or no `--media`):

- Do **not** invent a path or silently remove the reference.
- Leave the original reference visible in the page body.
- Keep the human-review finding and `missing_media` / manifest entry.
- WordPress intermediate sizes (`name-300x200.ext`) when only `name.ext` exists
  stay **missing** with reason `likely_wp_resized_derivative` (no silent remap).

| Status | Meaning |
|--------|---------|
| `copied` | Verified local file written under `{stem}.assets/` + reference rewritten |
| `missing` | No safe local match (or `--media` omitted) |
| `ambiguous` | Multiple local files share the basename; no automatic choice |
| `rejected` | Traversal, absolute/`file:` escape, symlink, collision, or attachment-inventory-only |

Security: rejects path traversal (including after percent-decode), absolute
escapes, and symlink escapes from the media source tree; never overwrites
colliding destinations with different bytes. Re-running into the same `--out`
**wipes lab-owned** `content/` plus `report.json` / `REPORT.md` /
`media_manifest.json` so stale assets cannot linger (inputs are never touched).
The same source file used by two pages is **copied per page** (Boris-native
page-local ownership).

`media_manifest.json` fields (per entry): `source_output`, `original_reference`,
`upload_key`, `matched_source`, `emitted_asset_path`, `status`, `reason`.

This is **developer migration tooling**, not Boris runtime functionality. The
product compiler only publishes sibling `{stem}.assets/` trees that already
satisfy the Boris
[`content-local-assets.md`](https://github.com/drawmeanelephant/boris/blob/2eb2c915b37ff0eecd7ea0778d6e481a8aea60c7/docs/contracts/content-local-assets.md)
contract.

Every generated Markdown file includes:

- **Boris closed frontmatter** (`title`, optional `parent`, `status`, `tags`)
- A **`boris-migration-provenance`** HTML comment (source export path, post_id,
  type, guid, author, dates, conversion class)
- **WordPress excerpt** (when present) as a labeled blockquote before the body —
  not a closed frontmatter field
- Converted body (HTML → Markdown where possible; raw HTML/shortcodes retained as
  unsupported artifacts — never silently expanded offline)

### Conversion classes

| Class | Meaning |
|-------|---------|
| `exact` | No material transform (empty/plain body or synthetic stubs) |
| `transformed` | Known HTML/block mappings applied (including excerpt preservation) |
| `unsupported` | Shortcodes, embeds, comments, menus, post formats, widgets, or non post/page types preserved raw — **not** silent meaning-preserving Markdown |
| `human_review` | Author judgment needed (statuses, sticky, missing media, deep hierarchy, empty/long titles, empty slugs, slug conflicts, unresolved links) |

Overall page class is the **worst** feature rank. Features are also listed
individually under `features` in `report.json`.

### WordPress statuses

| `wp:status` / flag | Boris `status` | Feature code |
|--------------------|----------------|--------------|
| `publish` | `published` | _(none)_ |
| `draft` / `auto-draft` | `draft` | `status_draft` |
| `future` (scheduled) | `draft` | `status_future` |
| `private` | `draft` | `status_private` |
| `pending` | `draft` | `status_pending` |
| non-empty `wp:post_password` | `draft` (even if publish) | `status_password_protected` |

### Field preservation (schema 3)

| WXR field | Output | If missing / special |
|-----------|--------|----------------------|
| `title` | Frontmatter `title` | Empty → slug fallback + `empty_title` |
| `wp:post_name` | Entity slug + report `source_slug` | Empty → synthesize from title + `empty_slug` |
| `wp:post_date` / `_gmt` | Provenance + report | Always recorded when present |
| `excerpt:encoded` | Body blockquote + report `excerpt` | Empty → omitted; never invented |
| body (`content:encoded`) | Markdown/HTML body | Empty → `empty_body` |
| categories / tags | Report lists; merged into closed `tags` | Post formats **excluded** from tags |
| `wp:is_sticky` | Report `is_sticky` | Sticky → `sticky_post` human review |

### Explicit unsupported / review artifacts

These must **not** be folded into ordinary page Markdown as if converted:

| Artifact | Treatment |
|----------|-----------|
| Comments / trackbacks / pingbacks | `comments[]` + `content/_preserved/comments-<post_id>.md`; page body untouched |
| `nav_menu_item` | `_preserved/` + feature `wp_menu` |
| Post formats (`domain="post_format"`) | Feature `post_format`; **not** added to Boris `tags` |
| Widgets | Feature `wp_widget`; raw shortcode/HTML kept |
| Shortcodes (`[gallery]`, `[audio]`, `[video]`, …) | Left raw; classification `unsupported` |
| Empty title / empty body / long title | `empty_title`, `empty_body`, `long_title` |
| Empty / missing slug | `empty_slug` (synthesized path still emitted) |
| Sticky flag | `sticky_post` (no Boris sticky frontmatter) |
| Excerpt | Preserved in body + report (`excerpt_preserved`); not closed FM |

### Report sections (WordPress)

| Section | Contents |
|---------|----------|
| `authors` | WXR authors |
| `taxonomies` | Categories, tags, and non-duplicate `wp:term` rows (e.g. `nav_menu`) |
| `taxonomy_stats` | Counts + `high_cardinality` vs threshold (schema 2) |
| `pages` | Posts/pages (+ trunk stubs): dates, authors, slugs, categories, tags, proposed frontmatter, conversion |
| `parent_relationships` | `wp:post_parent` → proposed Boris `parent` (one-hop graph notes) |
| `links` | Internal (and site-local) hrefs with resolution status |
| `media_references` / `missing_media` | Image/audio/video/attachment refs vs optional `--media` tree |
| `media_manifest.json` (sidecar) | Materialization audit: copied / missing / ambiguous / rejected |
| `features` | Raw HTML, shortcodes, embeds, galleries, comments, formats, statuses |
| `slug_conflicts` | Duplicate `post_name` values |
| `unsupported_items` | Custom types/attachments/comments preserved under `_preserved/` |
| `comments` | Comment/trackback/pingback index (schema 2); not page bodies |
| `human_review` | Aggregated review queue |
| `provenance` | One record per generated file |

### Proposed entity ids

| Source | Rule |
|--------|------|
| `post` | `posts/<post_name>` |
| `page` | `pages/<post_name>` |
| Trunk stubs | `posts`, `pages` |

Boris only allows **one** parent hop (Trunk ← Satellite). Deep WordPress page
trees are flattened with `human_review` notes.

### Fixtures

| Fixture | Role |
|---------|------|
| [`fixtures/unit-wxr/`](fixtures/unit-wxr/) | **Unit matrix** — one item per high-value preserve/report behavior (posts/pages, dates, excerpt, sticky, empty slug/title, statuses, shortcodes, comments/trackbacks/pingbacks, hierarchy, duplicates, media, attachments, menus) |
| [`fixtures/mini-wxr/`](fixtures/mini-wxr/) | Small happy-path + shortcode/media/draft matrix |
| [`fixtures/media-wxr/`](fixtures/media-wxr/) | **Media materialization** — full/relative uploads match, shared asset across pages, nested page assets, missing, ambiguous basename, traversal/absolute escapes, query/fragment drop |
| [`fixtures/adversarial-wxr/`](fixtures/adversarial-wxr/) | Unicode, slug collisions, deep pages, duplicate media basenames |
| [`fixtures/wptt-derived/`](fixtures/wptt-derived/) | Hostile WPTT-class gaps (taxonomy cardinality, long titles, widgets, empty body). **Does not** vendor the full upstream WXR |

Hostile offline dogfood (operator machine, not CI):

```bash
# Download WPTT outside the repo — do not commit
curl -fsSL -o /tmp/themeunittestdata.wordpress.xml \
  https://raw.githubusercontent.com/WPTT/theme-unit-test/master/themeunittestdata.wordpress.xml
zig build run -- --mode=wordpress \
  --wxr=/tmp/themeunittestdata.wordpress.xml --out=/tmp/wp-wptt-out
```

```bash
# Unit matrix (CI-friendly)
zig build run -- --wxr=./fixtures/unit-wxr/export.xml \
  --media=./fixtures/unit-wxr/media --out=./.wp-unit-report
```

---

## Astro mode

Read-only archaeology over an Astro project/export tree. Emits `report.json` +
`REPORT.md` only — **no** Markdown rewrite, **no** network, **no** Astro config
evaluation.

### Content-root selection

Markdown/MDX content pages are discovered **only** under well-known Astro
content-collection directories. Arbitrary repository Markdown (`README.md`,
`docs/`, notes trees, …) is never treated as content.

| Priority | Root (scan-root relative) | Role |
|----------|---------------------------|------|
| 1 | `src/content/` | Canonical Astro content collections |
| 2 | `content/` | Root-level collections used by some Astro layouts |

Rules:

1. Each candidate is used **only if it exists as a directory** under `--root`.
2. `.md` / `.mdx` files under every existing candidate are inventoried as
   `content_page` (entity id = path under that root with extension stripped).
3. When **both** roots exist, pages under each are inventoried and a high
   severity `ambiguous_content_roots` hazard is emitted for human review.
4. Config markers such as `src/content/config.ts` and `content/config.ts` are
   classified as `config`, not content pages.

Other inventory classes (unchanged): `src/pages/**/*.astro` → `page_route`,
`src/layouts/` → `layout`, `src/components/` → `component`, `public/` →
`public_asset`, `src/assets/` → `src_asset`.

### Absolute link classification

Site-root absolute targets (`/…`) are **not** blindly mapped to `public/`.

| Kind | Absolute target | Resolution |
|------|-----------------|------------|
| `markdown_image` / `html_src` | `/images/hero.png` | `public/images/hero.png` — missing → `missing_assets` |
| `markdown_link` / `html_href` | existing file under `public/` | treated as present asset |
| `markdown_link` / `html_href` | `/`, `/about`, `/docs/…` | evaluated as route/page (content roots + `src/pages/`) |
| `markdown_link` / `html_href` | missing route e.g. `/no-such-page` | **`broken_links`**, not `missing_assets` |

Relative image/src handling is unchanged (resolved against the source file path).

### Documented limitations (human review / future work)

These are **out of scope** for the archaeology lab and must not be mistaken for
silent success:

- **tsconfig / import-alias resolution** (`@/`, `~/`, package subpath imports)
- **Dynamic-route stitch disambiguation** beyond “zero or one matching dynamic
  route” (multiple `[slug]` / `[...slug]` owners → incomplete stitch note)
- **General Astro config evaluation** (`astro.config.*` content collections
  overrides, custom `srcDir`, i18n path prefixes, middleware rewrites)
- **Runtime / SSR-only routes** and endpoint handlers (`.ts` API routes)

### Fixtures

| Fixture | Role |
|---------|------|
| [`fixtures/mini-astro/`](fixtures/mini-astro/) | Happy-path collections under `src/content/`, stitches, hazards |
| [`fixtures/root-content-astro/`](fixtures/root-content-astro/) | Root-level `content/` discovery (no `src/content/`) |
| [`fixtures/absolute-links-astro/`](fixtures/absolute-links-astro/) | `/`, `/about`, missing route vs public image assets |
| [`fixtures/dual-content-roots-astro/`](fixtures/dual-content-roots-astro/) | Both content roots + free-form `NOTES.md` ignored |
| [`fixtures/adversarial-astro/`](fixtures/adversarial-astro/) | Unicode paths, route ambiguity, JSX hazards |

```bash
zig build run -- --mode=astro --root=./fixtures/root-content-astro --out=./.migration-report-root
zig build run -- --mode=astro --root=./fixtures/absolute-links-astro --out=./.migration-report-abs
```

---

## Relationship to Boris product rules

- Implemented in **Zig only** (no Node/Python migration stage).
- This standalone repository's root `build.zig` builds the migration lab;
  Boris's product compiler is separate.
- Generated frontmatter targets the closed author grammar (`id`, `title`,
  `parent`, `status`, `tags`) from Boris's
  [`frontmatter.md`](https://github.com/drawmeanelephant/boris/blob/2eb2c915b37ff0eecd7ea0778d6e481a8aea60c7/docs/contracts/frontmatter.md)
  contract.
- Conversion still follows this repository's [`docs/MIGRATION.md`](docs/MIGRATION.md) for
  author follow-up (wiki links, includes, theme).

## Schema note

WordPress `report.json` top-level fields (stable order, **schema 3**):

```text
format, schema_version, tool_version, source_export, media_dir,
site_title, base_site_url, base_blog_url, summary, authors, taxonomies,
taxonomy_stats, pages, parent_relationships, links, media_references,
missing_media, features, slug_conflicts, unsupported_items, comments,
human_review, provenance
```

Per-page fields (schema 3) include `source_slug`, `post_date_gmt`, `excerpt`,
and `is_sticky` in addition to title/slug/status/taxonomy/conversion fields.

Obsidian `report.json` top-level fields (stable order):

```text
format, schema_version, tool_version, source_vault, summary,
pages, links, hazards, attachments, unsupported_items, human_review
```

Notion `report.json` top-level fields (stable order):

```text
format, schema_version, tool_version, source_export, summary,
pages, links, hazards, media, unsupported_items, human_review
```

Obsidian and Notion media manifests are schema 2; Instagram report/manifest
schemas are 3/2 for the page-local media contract in
[`docs/contracts/page-local-media.md`](docs/contracts/page-local-media.md).
Machine-readable JSON Schemas live in
[`docs/contracts/schemas/`](docs/contracts/schemas/):
`obsidian-report-2.schema.json`, `obsidian-attachments-manifest-2.schema.json`,
`notion-report-2.schema.json`, `notion-media-manifest-2.schema.json`,
`instagram-report-3.schema.json`, `instagram-media-manifest-2.schema.json`, and
shared evidence definitions in `migration-lab-evidence-1.schema.json`.

Bump `schema_version` if field meaning or required shape changes.
