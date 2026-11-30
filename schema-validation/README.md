# Migration artifact Draft 2020-12 validation

This is a test-only contract lane. Ajv is not a Boris runtime dependency and is
not used to parse sources or execute plans.

From the repository root:

```sh
npm --prefix schema-validation ci --ignore-scripts
zig build schema-test
```

The matrix compiles the Astro import and migration-artifact schemas with Ajv's
Draft 2020-12 implementation. For Astro it validates committed payloads that
the Zig tests compare with current runtime emission, independently recomputes
policy/source-tree/snapshot/plan digests, and requires every named malformed
mutant in `validate.mjs` to fail for its expected schema keyword. It never
silently skips when Ajv is absent.

The same lane runs the built migration lab against the pinned `mini-obsidian`,
`mini-notion`, and `mini-instagram` fixtures, then validates the actual emitted
`report.json` and media manifest artifacts. It also checks report/manifest
agreement, summary-count agreement, copied-file evidence against the generated
output tree, and fixture coverage for nullable and human-review/page-local-media
evidence so an empty or hand-written example cannot masquerade as contract
coverage.

Cross-record uniqueness, normalized collision grouping, same-path manifest
ownership, and digest equality remain runtime checks because JSON Schema cannot
express them completely.
