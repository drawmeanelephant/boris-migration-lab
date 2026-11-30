import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { lstat, mkdir, readFile, rm } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import Ajv2020 from "ajv/dist/2020.js";

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(here, "..");
const contracts = join(here, "../docs/contracts/schemas");
const validDir = join(here, "fixtures/valid");
const generatedRelRoot = ".zig-cache/schema-validation-artifacts";
const generatedRoot = join(repoRoot, generatedRelRoot);
const migrationLabBinary = join(
  repoRoot,
  "zig-out/bin",
  process.platform === "win32" ? "boris-migration-lab.exe" : "boris-migration-lab",
);

async function json(path) {
  return JSON.parse(await readFile(path, "utf8"));
}

async function assertOutputFile(mode, relativePath, label) {
  const path = join(generatedRoot, mode, relativePath);
  let info;
  try {
    info = await lstat(path);
  } catch {
    assert.fail(`${label} is missing at ${mode}/${relativePath}`);
  }
  assert.ok(info.isFile(), `${label} is not a regular file at ${mode}/${relativePath}`);
}

function runMigrationMode(label, args) {
  const result = spawnSync(migrationLabBinary, args, {
    cwd: repoRoot,
    encoding: "utf8",
  });
  if (result.error) {
    if (result.error.code === "ENOENT") {
      throw new Error(`migration-lab binary missing at ${migrationLabBinary}; run zig build schema-test so the binary is built first`);
    }
    throw result.error;
  }
  assert.equal(
    result.status,
    0,
    `${label} artifact generation failed\nstdout:\n${result.stdout}\nstderr:\n${result.stderr}`,
  );
}

await rm(generatedRoot, { recursive: true, force: true });
await mkdir(generatedRoot, { recursive: true });
runMigrationMode("obsidian", [
  "--mode=obsidian",
  "--vault=fixtures/mini-obsidian",
  `--out=${join(generatedRelRoot, "obsidian")}`,
  "--quiet",
]);
runMigrationMode("notion", [
  "--mode=notion",
  "--export=fixtures/mini-notion",
  `--out=${join(generatedRelRoot, "notion")}`,
  "--quiet",
]);
runMigrationMode("instagram", [
  "--mode=instagram",
  "--dump=fixtures/mini-instagram",
  `--out=${join(generatedRelRoot, "instagram")}`,
  "--quiet",
]);

const schemaFiles = {
  snapshot: join(contracts, "astro-source-snapshot-1.schema.json"),
  plan: join(contracts, "astro-import-plan-1.schema.json"),
  manifest: join(contracts, "astro-import-manifest-1.schema.json"),
  obsidianReport: join(contracts, "obsidian-report-2.schema.json"),
  obsidianManifest: join(contracts, "obsidian-attachments-manifest-2.schema.json"),
  notionReport: join(contracts, "notion-report-2.schema.json"),
  notionManifest: join(contracts, "notion-media-manifest-2.schema.json"),
  instagramReport: join(contracts, "instagram-report-3.schema.json"),
  instagramManifest: join(contracts, "instagram-media-manifest-2.schema.json"),
};
const artifactFiles = {
  snapshot: join(validDir, "source_snapshot.json"),
  plan: join(validDir, "import_plan.json"),
  manifest: join(validDir, "previous_manifest.json"),
  obsidianReport: join(generatedRoot, "obsidian/report.json"),
  obsidianManifest: join(generatedRoot, "obsidian/attachments_manifest.json"),
  notionReport: join(generatedRoot, "notion/report.json"),
  notionManifest: join(generatedRoot, "notion/media_manifest.json"),
  instagramReport: join(generatedRoot, "instagram/report.json"),
  instagramManifest: join(generatedRoot, "instagram/media_manifest.json"),
};
const policyFile = join(contracts, "../astro-import-plan-policy-v1.json");

const ajv = new Ajv2020({ allErrors: true, strict: false });
ajv.addSchema(await json(join(contracts, "migration-lab-evidence-1.schema.json")));
const validators = {};
const validArtifacts = {};
for (const kind of Object.keys(schemaFiles)) {
  const schema = await json(schemaFiles[kind]);
  validators[kind] = ajv.compile(schema);
  validArtifacts[kind] = await json(artifactFiles[kind]);
  assert.equal(
    validators[kind](validArtifacts[kind]),
    true,
    `${kind} valid artifact failed: ${ajv.errorsText(validators[kind].errors)}`,
  );
}

const sha256 = (value) => createHash("sha256").update(value).digest("hex");
const compactSnapshot = JSON.stringify(validArtifacts.snapshot);
const compactDigestInput = JSON.stringify(validArtifacts.plan.digest_input);
const policyBytes = await readFile(policyFile);
assert.equal(validArtifacts.snapshot.policy_hash, sha256(policyBytes), "policy digest mismatch");
assert.equal(validArtifacts.plan.digest_input.importer_policy_digest, sha256(policyBytes), "plan policy digest mismatch");
assert.equal(validArtifacts.plan.digest_input.source_snapshot_digest, sha256(compactSnapshot), "snapshot digest mismatch");
assert.equal(validArtifacts.plan.plan_digest, sha256(compactDigestInput), "plan digest mismatch");
assert.equal(validArtifacts.plan.digest_input.previous_manifest_digest, null, "fixture unexpectedly carries a previous manifest digest");

let treeStream = "boris-astro-source-tree-v1\n";
for (const record of validArtifacts.snapshot.records) {
  const pathBytes = Buffer.byteLength(record.source_path, "utf8");
  const kindBytes = Buffer.byteLength(record.source_kind, "utf8");
  treeStream += `path:${pathBytes}:${record.source_path}\n`;
  treeStream += `kind:${kindBytes}:${record.source_kind}\n`;
  treeStream += `sha256:${record.exact_byte_hash ?? "null"}\n`;
  treeStream += record.symlink_target === null
    ? "symlink_target:null\n"
    : `symlink_target:${Buffer.byteLength(record.symlink_target, "utf8")}:${record.symlink_target}\n`;
}
assert.equal(validArtifacts.snapshot.source_tree_fingerprint, sha256(treeStream), "source-tree fingerprint mismatch");

const obsidianReport = validArtifacts.obsidianReport;
assert.equal(obsidianReport.summary.pages, obsidianReport.pages.length, "Obsidian page summary mismatch");
assert.equal(obsidianReport.summary.attachments, obsidianReport.attachments.length, "Obsidian attachment summary mismatch");
assert.equal(obsidianReport.summary.links_resolved, obsidianReport.links.filter((link) => link.status === "resolved").length, "Obsidian resolved-link summary mismatch");
assert.equal(obsidianReport.summary.links_unresolved, obsidianReport.links.filter((link) => link.status === "unresolved").length, "Obsidian unresolved-link summary mismatch");
assert.equal(obsidianReport.summary.links_ambiguous, obsidianReport.links.filter((link) => link.status === "ambiguous").length, "Obsidian ambiguous-link summary mismatch");
assert.equal(obsidianReport.summary.heading_or_block_refs, obsidianReport.links.filter((link) => link.status === "heading_or_block").length, "Obsidian heading/block summary mismatch");
assert.deepEqual(validArtifacts.obsidianManifest.entries, obsidianReport.attachments, "Obsidian report/manifest attachment entries diverged");
assert.ok(obsidianReport.human_review.length > 0, "Obsidian fixture does not exercise human_review evidence");
assert.ok(obsidianReport.links.some((link) => link.resolved_to !== null), "Obsidian fixture does not exercise resolved link evidence");
assert.ok(obsidianReport.links.some((link) => link.resolved_to === null), "Obsidian fixture does not exercise null link resolution evidence");
assert.ok(obsidianReport.attachments.some((entry) => entry.copies.length > 0), "Obsidian fixture does not exercise page-local copy evidence");
for (const page of obsidianReport.pages) {
  await assertOutputFile("obsidian", page.output_path, "Obsidian page output");
}
for (const entry of obsidianReport.attachments) {
  assert.equal(entry.referenced, entry.copies.length > 0, `Obsidian referenced/copy evidence diverged for ${entry.source_path}`);
  assert.equal(entry.copied, entry.copies.some((copy) => copy.copied), `Obsidian copied status diverged for ${entry.source_path}`);
  for (const copy of entry.copies) {
    if (copy.copied) await assertOutputFile("obsidian", copy.output_path, "Obsidian copied attachment");
  }
}

const notionReport = validArtifacts.notionReport;
assert.equal(notionReport.summary.pages, notionReport.pages.length, "Notion page summary mismatch");
assert.equal(notionReport.summary.media, notionReport.media.length, "Notion media summary mismatch");
assert.equal(notionReport.summary.links_resolved, notionReport.links.filter((link) => link.status === "resolved").length, "Notion resolved-link summary mismatch");
assert.equal(notionReport.summary.links_unresolved, notionReport.links.filter((link) => link.status === "unresolved").length, "Notion unresolved-link summary mismatch");
assert.equal(notionReport.summary.links_ambiguous, notionReport.links.filter((link) => link.status === "ambiguous").length, "Notion ambiguous-link summary mismatch");
assert.equal(notionReport.summary.databases, notionReport.unsupported_items.filter((item) => item.kind === "database_csv").length, "Notion database summary mismatch");
assert.deepEqual(validArtifacts.notionManifest.entries, notionReport.media, "Notion report/manifest media entries diverged");
assert.ok(notionReport.human_review.length > 0, "Notion fixture does not exercise human_review evidence");
assert.ok(notionReport.links.some((link) => link.resolved_to !== null), "Notion fixture does not exercise resolved link evidence");
assert.ok(notionReport.links.some((link) => link.resolved_to === null), "Notion fixture does not exercise null link resolution evidence");
assert.ok(notionReport.media.some((entry) => entry.copies.length > 0), "Notion fixture does not exercise page-local copy evidence");
for (const page of notionReport.pages) {
  await assertOutputFile("notion", page.output_path, "Notion page output");
}
for (const entry of notionReport.media) {
  assert.equal(entry.referenced, entry.copies.length > 0, `Notion referenced/copy evidence diverged for ${entry.source_path}`);
  assert.equal(entry.copied, entry.copies.some((copy) => copy.copied), `Notion copied status diverged for ${entry.source_path}`);
  for (const copy of entry.copies) {
    if (copy.copied) await assertOutputFile("notion", copy.output_path, "Notion copied media");
  }
}

const instagramReport = validArtifacts.instagramReport;
const instagramKindCount = (kind) => instagramReport.pages.filter((page) => page.kind === kind).length;
assert.equal(instagramReport.summary.pages, instagramReport.pages.length, "Instagram page summary mismatch");
assert.equal(instagramReport.summary.posts, instagramKindCount("post"), "Instagram post summary mismatch");
assert.equal(instagramReport.summary.reels, instagramKindCount("reel"), "Instagram reel summary mismatch");
assert.equal(instagramReport.summary.stories, instagramKindCount("story"), "Instagram story summary mismatch");
assert.equal(instagramReport.summary.other, instagramKindCount("other") + instagramKindCount("unknown"), "Instagram other summary mismatch");
assert.equal(instagramReport.summary.media_manifest, instagramReport.media_manifest.length, "Instagram media-manifest summary mismatch");
assert.equal(instagramReport.summary.missing_media, instagramReport.missing_media.length, "Instagram missing-media summary mismatch");
assert.equal(instagramReport.summary.human_review, instagramReport.pages.filter((page) => page.conversion === "human_review").length, "Instagram human-review summary mismatch");
assert.equal(instagramReport.summary.unsupported, instagramReport.pages.filter((page) => page.conversion === "unsupported").length, "Instagram unsupported summary mismatch");

const withoutCreationTimestamp = (entry) => {
  const { creation_timestamp: _creationTimestamp, ...rest } = entry;
  return rest;
};
assert.deepEqual(
  instagramReport.media_manifest.map(withoutCreationTimestamp),
  validArtifacts.instagramManifest.entries,
  "Instagram report/manifest media entries diverged",
);
const missingProjection = instagramReport.media_manifest
  .filter((entry) => entry.status === "missing")
  .map((entry) => ({ entity_id: entry.entity_id, source_uri: entry.source_uri, status: entry.status }));
const sortRows = (rows) => [...rows].sort((a, b) => JSON.stringify(a).localeCompare(JSON.stringify(b)));
assert.deepEqual(sortRows(instagramReport.missing_media), sortRows(missingProjection), "Instagram missing-media rows diverge from media manifest");
assert.ok(instagramReport.pages.some((page) => page.cover_asset !== null), "Instagram fixture does not exercise cover media evidence");
assert.ok(instagramReport.pages.some((page) => page.cover_asset === null), "Instagram fixture does not exercise nullable cover evidence");
assert.ok(instagramReport.media_manifest.some((entry) => entry.content_asset !== null), "Instagram fixture does not exercise copied media evidence");
assert.ok(instagramReport.media_manifest.some((entry) => entry.content_asset === null), "Instagram fixture does not exercise nullable media evidence");
assert.ok(instagramReport.media_manifest.some((entry) => entry.reference !== null), "Instagram fixture does not exercise media reference evidence");
assert.ok(instagramReport.media_manifest.some((entry) => entry.reference === null), "Instagram fixture does not exercise nullable media reference evidence");
assert.ok(instagramReport.media_manifest.some((entry) => entry.trunk_asset !== null), "Instagram fixture does not exercise trunk media evidence");
assert.ok(instagramReport.media_manifest.some((entry) => entry.trunk_asset === null), "Instagram fixture does not exercise nullable trunk media evidence");
assert.ok(instagramReport.missing_media.length > 0, "Instagram fixture does not exercise missing-media evidence");
for (const page of instagramReport.pages) {
  await assertOutputFile("instagram", page.output_path, "Instagram page output");
}
for (const entry of instagramReport.media_manifest) {
  assert.equal(entry.content_asset !== null, entry.reference !== null, `Instagram owner asset/reference nullability diverged for ${entry.source_uri}`);
  assert.equal(entry.trunk_asset !== null, entry.trunk_reference !== null, `Instagram trunk asset/reference nullability diverged for ${entry.source_uri}`);
  assert.equal(entry.content_asset !== null, entry.status === "present" || entry.status === "video", `Instagram media status/destination evidence diverged for ${entry.source_uri}`);
  if (entry.content_asset !== null) await assertOutputFile("instagram", entry.content_asset, "Instagram content media");
  if (entry.trunk_asset !== null) await assertOutputFile("instagram", entry.trunk_asset, "Instagram trunk media");
}

const clone = (value) => structuredClone(value);
const backslashSourceArtifact = clone(validArtifacts.obsidianReport);
backslashSourceArtifact.pages[0].source_path = "Back\\slash.md";
assert.equal(
  validators.obsidianReport(backslashSourceArtifact),
  true,
  "Obsidian source evidence rejected a literal POSIX backslash filename",
);

const cases = [
  ["snapshot", "unknown top-level field", "additionalProperties", (v) => { v.extra = true; }],
  ["snapshot", "uppercase hash", "pattern", (v) => { v.policy_hash = "A".repeat(64); }],
  ["snapshot", "backslash source path", "pattern", (v) => { v.records[0].source_path = "bad\\path.md"; }],
  ["snapshot", "empty source path", "minLength", (v) => { v.records[0].source_path = ""; }],
  ["snapshot", "regular file without exact hash", "type", (v) => { v.records[0].exact_byte_hash = null; }],
  ["snapshot", "symlink carrying regular hashes", "type", (v) => {
    v.records[0].source_kind = "symlink";
    v.records[0].symlink_target = "../target";
  }],
  ["snapshot", "unsupported classification", "enum", (v) => { v.records[0].classification = "apply"; }],
  ["snapshot", "malformed reference classification", "enum", (v) => { v.records[0].references[0].classification = "remote"; }],
  ["snapshot", "unknown asset field", "additionalProperties", (v) => { v.records[0].potential_asset_references[0].copied = true; }],

  ["plan", "unknown top-level field", "additionalProperties", (v) => { v.extra = true; }],
  ["plan", "uppercase digest", "pattern", (v) => { v.plan_digest = "F".repeat(64); }],
  ["plan", "unknown action field", "additionalProperties", (v) => { v.digest_input.proposed_actions[0].apply = true; }],
  ["plan", "unsupported action class", "enum", (v) => { v.digest_input.proposed_actions[0].class = "delete"; }],
  ["plan", "escaping proposed source path", "pattern", (v) => { v.digest_input.proposed_actions[0].proposed_boris_source_path = "content/../escape.md"; }],
  ["plan", "backslash source path", "pattern", (v) => { v.digest_input.proposed_actions[0].source_path = "bad\\path.md"; }],
  ["plan", "empty proposed entity", "minLength", (v) => { v.digest_input.proposed_actions[0].proposed_entity_id = ""; }],
  ["plan", "empty route", "minLength", (v) => { v.digest_input.proposed_actions[0].proposed_boris_route = ""; }],
  ["plan", "create without source hash", "type", (v) => { v.digest_input.proposed_actions[0].source_hash = null; }],
  ["plan", "create with invalid loss classification", "const", (v) => { v.digest_input.proposed_actions[0].loss_classification = "not_convertible"; }],
  ["plan", "create without preconditions", "minItems", (v) => { v.digest_input.proposed_actions[0].preconditions = []; }],
  ["plan", "closed frontmatter unknown field", "additionalProperties", (v) => { v.digest_input.proposed_actions[0].proposed_closed_frontmatter.parent = "root"; }],
  ["plan", "empty finding reason", "minLength", (v) => {
    v.digest_input.findings = [{ class: "conflict", reason: "", source_paths: ["a.md", "b.md"] }];
  }],
  ["plan", "conflict finding with one path", "minItems", (v) => {
    v.digest_input.findings = [{ class: "conflict", reason: "duplicate_proposed_entity_id", source_paths: ["a.md"] }];
  }],

  ["manifest", "unknown top-level field", "additionalProperties", (v) => { v.extra = true; }],
  ["manifest", "backslash source path", "pattern", (v) => { v.records[0].source_path = "bad\\path.md"; }],
  ["manifest", "malformed import record id", "pattern", (v) => { v.records[0].import_record_id = "air_BAD"; }],
  ["manifest", "unknown record field", "additionalProperties", (v) => { v.records[0].extra = true; }],

  ["obsidianReport", "wrong schema version", "const", (v) => { v.schema_version = 3; }],
  ["obsidianReport", "missing human-review reason", "required", (v) => { delete v.human_review[0].reason; }],
  ["obsidianReport", "link resolution wrong nullability", "type", (v) => { v.links[0].resolved_to = false; }],
  ["obsidianReport", "resolved link without target", "type", (v) => { v.links.find((link) => link.status === "resolved").resolved_to = null; }],
  ["obsidianReport", "unresolved link with target", "type", (v) => { v.links.find((link) => link.status === "unresolved").resolved_to = "content/escape.md"; }],
  ["obsidianReport", "unknown attachment-copy field", "additionalProperties", (v) => { v.attachments[0].copies[0].source_path = "diagram.png"; }],
  ["obsidianReport", "invalid link status", "enum", (v) => { v.links[0].status = "copied"; }],
  ["obsidianReport", "invalid unsupported-item kind", "enum", (v) => { v.unsupported_items[0].kind = "frontmatter"; }],
  ["obsidianManifest", "wrong schema version", "const", (v) => { v.schema_version = 1; }],
  ["obsidianManifest", "invalid copy status", "enum", (v) => { v.entries[0].copies[0].status = "unknown"; }],
  ["obsidianManifest", "transient planned copy status in emitted artifact", "enum", (v) => { v.entries[0].copies[0].status = "planned"; }],
  ["obsidianManifest", "copied flag inconsistent with copied status", "const", (v) => { v.entries[0].copies[0].copied = false; }],
  ["obsidianManifest", "failed copy without reason", "minLength", (v) => {
    v.entries[0].copies[0].status = "copy_failed";
    v.entries[0].copies[0].copied = false;
    v.entries[0].copies[0].reason = "";
  }],

  ["notionReport", "wrong tool version", "const", (v) => { v.tool_version = "0.2.1"; }],
  ["notionReport", "missing media copies", "required", (v) => { delete v.media[0].copies; }],
  ["notionReport", "link resolution wrong nullability", "type", (v) => { v.links[0].resolved_to = false; }],
  ["notionReport", "resolved link without target", "type", (v) => { v.links.find((link) => link.status === "resolved").resolved_to = null; }],
  ["notionReport", "unresolved link with target", "type", (v) => { v.links.find((link) => link.status === "unresolved").resolved_to = "content/escape.md"; }],
  ["notionReport", "invalid hazard kind", "enum", (v) => { v.hazards[0].kind = "media"; }],
  ["notionReport", "invalid human-review reason", "enum", (v) => { v.human_review[0].reason = "template"; }],
  ["notionManifest", "wrong schema version", "const", (v) => { v.schema_version = 3; }],
  ["notionManifest", "missing copy status", "required", (v) => { delete v.entries[0].copies[0].status; }],

  ["instagramReport", "wrong schema version", "const", (v) => { v.schema_version = 2; }],
  ["instagramReport", "missing nullable cover field", "required", (v) => { delete v.pages[0].cover_asset; }],
  ["instagramReport", "cover asset wrong nullability", "type", (v) => { v.pages[0].cover_asset = false; }],
  ["instagramReport", "null timestamp with ISO evidence", "type", (v) => {
    v.pages[0].timestamp = null;
    v.pages[0].iso_timestamp = "2024-01-01T00:00:00Z";
  }],
  ["instagramReport", "timestamp without ISO evidence", "type", (v) => { v.pages[0].iso_timestamp = null; }],
  ["instagramReport", "media asset wrong nullability", "type", (v) => { v.media_manifest[0].content_asset = false; }],
  ["instagramReport", "invalid media status", "enum", (v) => { v.media_manifest[0].status = "copied"; }],
  ["instagramReport", "missing-media status drift", "const", (v) => { v.missing_media[0].status = "present"; }],
  ["instagramManifest", "wrong schema version", "const", (v) => { v.schema_version = 3; }],
  ["instagramManifest", "report-only creation timestamp in standalone manifest", "additionalProperties", (v) => { v.entries[0].creation_timestamp = null; }],
  ["instagramManifest", "reference wrong nullability", "type", (v) => { v.entries[0].reference = false; }],
];

for (const [kind, name, keyword, mutate] of cases) {
  const mutant = clone(validArtifacts[kind]);
  mutate(mutant);
  const accepted = validators[kind](mutant);
  assert.equal(accepted, false, `${kind}/${name} was unexpectedly accepted`);
  assert(
    validators[kind].errors.some((error) => error.keyword === keyword),
    `${kind}/${name} failed without expected ${keyword}: ${ajv.errorsText(validators[kind].errors)}`,
  );
}

console.log(`schema-validation: 3 checked-in Astro artifacts passed; 6 generated migration artifacts passed; ${cases.length} malformed mutants rejected`);
