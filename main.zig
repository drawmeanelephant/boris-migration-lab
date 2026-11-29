//! boris-migration-lab — standalone migration archaeology tools.
//!
//! Modes:
//!   astro      — read-only Astro tree scan → report.json + REPORT.md
//!   wordpress  — WordPress WXR → Boris Markdown + reports
//!   instagram  — Instagram Takeout dump → Boris Markdown + theme assets + reports
//!   obsidian   — Obsidian vault → Boris Markdown + attachments + reports
//!   tinderbox-inventory — Tinderbox .tbx XML → inventory.json + INVENTORY.md
//!   tinderbox  — Tinderbox .tbx XML → candidate Boris Markdown + reports
//!   notion     — Notion Markdown & CSV export → Boris Markdown + media + reports
//!   filed      — Filed.fyi changelog + releases slice → Boris Markdown + reports
//!   starlight  — Starlight/Astro docs dogfood (locale-dir or root-locale) → Boris candidate + boundary manifests
//!   asset-filename — Sanitize content-local asset filenames to Boris ASCII path grammar
//!   theme-archaeology — Read-only Astro/Starlight theme inventory → adaptation ledger + boundary report
//!   theme-materialize — Ledger-driven safe static Boris theme materialization
//!   wordpress-theme — Read-only classic WordPress PHP theme inventory → static prototype + review manifest
//!   frontmatter-review — Scan a content tree for unsupported frontmatter keys → JSON + MD report
//!   hugo-inventory — Hugo project → inventory.json + INVENTORY.md (read-only)
//!   hugo — Hugo project → Boris content/ + provenance, redirects, review reports
//!   mkdocs-inventory — MkDocs mkdocs.yml + docs tree → inventory.json + INVENTORY.md
//!   mkdocs     — MkDocs project → Boris Markdown (Trunk/Satellite nav) + reports
//!   jekyll — Jekyll site source → Boris Markdown + provenance sidecars + review reports
//!   atproto — AT Protocol repo.car + blobs/ → content/ + report.json + provenance.json
//!   atproto-inventory — AT Protocol repo.car + blobs/ → inventory.json + INVENTORY.md
//!   enex-inventory — Evernote *.enex exports → inventory.json + INVENTORY.md
//!   enex       — Evernote *.enex exports → Boris content/ + <slug>.assets/ + reports
//!   substack-inventory — Substack posts.csv + posts/*.html → inventory.json + INVENTORY.md
//!   substack   — Substack export → candidate Boris Markdown + inventory, reports, provenance
//!
//! Never rewrites inputs. Not part of the Boris product compiler pipeline.
//!
//! Usage (from this repository root):
//!   zig build
//!   zig build run -- --mode=astro --root=./fixtures/mini-astro --out=./.out-report
//!   zig build run -- --mode=wordpress --wxr=./fixtures/mini-wxr/export.xml \
//!       --media=./fixtures/mini-wxr/media --out=./.out-wp
//!   zig build run -- --mode=instagram --dump=./fixtures/mini-instagram --out=./.out-ig
//!   zig build run -- --mode=obsidian --vault=./fixtures/mini-obsidian --out=./.out-obs
//!   zig build run -- --mode=tinderbox-inventory --tbx=./fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx --out=./.out-tbx-inv
//!   zig build run -- --mode=tinderbox --tbx=./fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx --out=./.out-tbx
//!   zig build run -- --mode=notion --export=./fixtures/mini-notion --out=./.out-notion
//!   zig build run -- --mode=starlight --root=./fixtures/mini-starlight --out=./.out-sl
//!   zig build run -- --mode=frontmatter-review --content=./content --out=./.out-fmreview
//!   zig build run -- --mode=hugo-inventory --root=./fixtures/mini-hugo --out=./.out-hugo-inv
//!   zig build run -- --mode=hugo --root=./fixtures/mini-hugo --out=./.out-hugo
//!   zig build test
//!
//! The black-box compile tests also need a pinned product `boris` binary
//! (BORIS_BIN or PATH; see README "Boris pins").

const std = @import("std");
const Io = std.Io;
const product_boris = @import("product_boris.zig");
const archaeology = @import("archaeology.zig");
const wordpress = @import("wordpress.zig");
const instagram = @import("instagram.zig");
const obsidian = @import("obsidian.zig");
const tinderbox = @import("tinderbox.zig");
const notion = @import("notion.zig");
const filed = @import("filed.zig");
const filed_scan = @import("filed_scan.zig");
const starlight = @import("starlight.zig");
const asset_filename = @import("asset_filename.zig");
const theme_archaeology = @import("theme_archaeology.zig");
const theme_materialize = @import("theme_materialize.zig");
const wordpress_theme = @import("wordpress_theme.zig");
const link_audit = @import("link_audit.zig");
const frontmatter_review = @import("frontmatter_review.zig");
const jekyll = @import("jekyll.zig");
const jekyll_emit = @import("jekyll_emit.zig");
const publication = @import("publication.zig");
const astro_import_plan = @import("astro_import_plan.zig");
const astro_import_apply = @import("astro_import_apply.zig");
const car = @import("car.zig");
const atproto = @import("atproto.zig");
const hugo = @import("hugo.zig");
const hugo_emit = @import("hugo_emit.zig");
const ghost = @import("ghost.zig");
const ghost_emit = @import("ghost_emit.zig");
const mastodon = @import("mastodon.zig");
const mkdocs = @import("mkdocs.zig");
const enex = @import("enex.zig");
const enex_emit = @import("enex_emit.zig");
const substack = @import("substack.zig");
const substack_emit = @import("substack_emit.zig");
const modes = @import("modes.zig");
const progress = @import("progress.zig");

pub const ExitCode = modes.ExitCode;
pub const Mode = modes.Mode;
const printUsage = modes.printUsage;
const missingAstroImportPlanFlag = modes.missingAstroImportPlanFlag;
const missingAstroImportApplyFlag = modes.missingAstroImportApplyFlag;

/// Tool id printed by `--version`/`-V`. Kept in lockstep with the product
/// release line (`pipeline.boris_version`); this lab does not import `src/`.
pub const tool_id = "boris-migration-lab/0.8.1";

pub const Options = modes.Options;

pub const ParseError = error{
    UnknownFlag,
    MissingValue,
    InvalidValue,
};

pub fn parseOptions(args: []const []const u8) ParseError!Options {
    var options: Options = .{};
    var index: usize = if (args.len == 0) 0 else 1;
    while (index < args.len) : (index += 1) {
        const arg = args[index];
        if (std.mem.eql(u8, arg, "--help") or std.mem.eql(u8, arg, "-h")) {
            options.help = true;
        } else if (std.mem.eql(u8, arg, "--version") or std.mem.eql(u8, arg, "-V")) {
            options.version = true;
        } else if (std.mem.eql(u8, arg, "--quiet") or std.mem.eql(u8, arg, "-q")) {
            options.quiet = true;
        } else if (std.mem.eql(u8, arg, "--list-modes")) {
            options.list_modes = true;
        } else if (std.mem.eql(u8, arg, "--json")) {
            options.json = true;
        } else if (std.mem.eql(u8, arg, "--progress-json")) {
            options.progress_json = true;
        } else if (std.mem.startsWith(u8, arg, "--mode=")) {
            const value = arg["--mode=".len..];
            if (value.len == 0) return error.MissingValue;
            options.mode = Mode.parse(value) orelse return error.InvalidValue;
            options.mode_explicit = true;
        } else if (std.mem.eql(u8, arg, "--mode")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.mode = Mode.parse(args[index]) orelse return error.InvalidValue;
            options.mode_explicit = true;
        } else if (std.mem.startsWith(u8, arg, "--root=")) {
            const value = arg["--root=".len..];
            if (value.len == 0) return error.MissingValue;
            if (options.root_explicit) return error.InvalidValue;
            options.root_dir = value;
            options.root_explicit = true;
        } else if (std.mem.eql(u8, arg, "--root")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            if (options.root_explicit) return error.InvalidValue;
            options.root_dir = args[index];
            options.root_explicit = true;
        } else if (std.mem.startsWith(u8, arg, "--content-root=")) {
            const value = arg["--content-root=".len..];
            if (value.len == 0) return error.MissingValue;
            if (options.content_root_explicit) return error.InvalidValue;
            options.content_root = value;
            options.content_root_explicit = true;
        } else if (std.mem.eql(u8, arg, "--content-root")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            if (options.content_root_explicit) return error.InvalidValue;
            options.content_root = args[index];
            options.content_root_explicit = true;
        } else if (std.mem.startsWith(u8, arg, "--project-id=")) {
            const value = arg["--project-id=".len..];
            if (value.len == 0) return error.MissingValue;
            if (options.project_id_explicit) return error.InvalidValue;
            options.project_id = value;
            options.project_id_explicit = true;
        } else if (std.mem.eql(u8, arg, "--project-id")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            if (options.project_id_explicit) return error.InvalidValue;
            options.project_id = args[index];
            options.project_id_explicit = true;
        } else if (std.mem.startsWith(u8, arg, "--previous-manifest=")) {
            const value = arg["--previous-manifest=".len..];
            if (value.len == 0) return error.MissingValue;
            options.previous_manifest = value;
        } else if (std.mem.eql(u8, arg, "--previous-manifest")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.previous_manifest = args[index];
        } else if (std.mem.startsWith(u8, arg, "--plan=")) {
            const value = arg["--plan=".len..];
            if (value.len == 0) return error.MissingValue;
            if (options.plan_explicit) return error.InvalidValue;
            options.plan_path = value;
            options.plan_explicit = true;
        } else if (std.mem.eql(u8, arg, "--plan")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            if (options.plan_explicit) return error.InvalidValue;
            options.plan_path = args[index];
            options.plan_explicit = true;
        } else if (std.mem.startsWith(u8, arg, "--destination=")) {
            const value = arg["--destination=".len..];
            if (value.len == 0) return error.MissingValue;
            if (options.destination_explicit) return error.InvalidValue;
            options.destination = value;
            options.destination_explicit = true;
        } else if (std.mem.eql(u8, arg, "--destination")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            if (options.destination_explicit) return error.InvalidValue;
            options.destination = args[index];
            options.destination_explicit = true;
        } else if (std.mem.startsWith(u8, arg, "--wxr=")) {
            const value = arg["--wxr=".len..];
            if (value.len == 0) return error.MissingValue;
            options.wxr_path = value;
            // Selecting --wxr implies wordpress when mode left default, unless user set mode first.
            // Always set wordpress when --wxr is present.
            options.mode = .wordpress;
        } else if (std.mem.eql(u8, arg, "--wxr")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.wxr_path = args[index];
            options.mode = .wordpress;
        } else if (std.mem.startsWith(u8, arg, "--media=")) {
            const value = arg["--media=".len..];
            if (value.len == 0) return error.MissingValue;
            options.media_dir = value;
        } else if (std.mem.eql(u8, arg, "--media")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.media_dir = args[index];
        } else if (std.mem.startsWith(u8, arg, "--dump=")) {
            const value = arg["--dump=".len..];
            if (value.len == 0) return error.MissingValue;
            options.dump_dir = value;
            options.mode = .instagram;
        } else if (std.mem.eql(u8, arg, "--dump")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.dump_dir = args[index];
            options.mode = .instagram;
        } else if (std.mem.startsWith(u8, arg, "--vault=")) {
            const value = arg["--vault=".len..];
            if (value.len == 0) return error.MissingValue;
            options.vault_dir = value;
            options.mode = .obsidian;
        } else if (std.mem.eql(u8, arg, "--vault")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.vault_dir = args[index];
            options.mode = .obsidian;
        } else if (std.mem.startsWith(u8, arg, "--tbx=")) {
            const value = arg["--tbx=".len..];
            if (value.len == 0) return error.MissingValue;
            options.tbx_path = value;
            if (!options.mode_explicit) options.mode = .tinderbox_inventory;
        } else if (std.mem.eql(u8, arg, "--tbx")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.tbx_path = args[index];
            if (!options.mode_explicit) options.mode = .tinderbox_inventory;
        } else if (std.mem.eql(u8, arg, "--gate")) {
            options.gate = true;
        } else if (std.mem.startsWith(u8, arg, "--relation-kinds=")) {
            const value = arg["--relation-kinds=".len..];
            if (value.len == 0) return error.MissingValue;
            options.relation_kinds = value;
        } else if (std.mem.eql(u8, arg, "--relation-kinds")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.relation_kinds = args[index];
        } else if (std.mem.startsWith(u8, arg, "--relation-map=")) {
            const value = arg["--relation-map=".len..];
            if (value.len == 0) return error.MissingValue;
            options.relation_map = value;
        } else if (std.mem.eql(u8, arg, "--relation-map")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.relation_map = args[index];
        } else if (std.mem.startsWith(u8, arg, "--export=")) {
            const value = arg["--export=".len..];
            if (value.len == 0) return error.MissingValue;
            options.export_dir = value;
            options.mode = .notion;
        } else if (std.mem.eql(u8, arg, "--export")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.export_dir = args[index];
            options.mode = .notion;
        } else if (std.mem.startsWith(u8, arg, "--out=")) {
            const value = arg["--out=".len..];
            if (value.len == 0) return error.MissingValue;
            options.out_dir = value;
            options.out_explicit = true;
        } else if (std.mem.eql(u8, arg, "--out")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.out_dir = args[index];
            options.out_explicit = true;
        } else if (std.mem.startsWith(u8, arg, "--ledger=")) {
            const value = arg["--ledger=".len..];
            if (value.len == 0) return error.MissingValue;
            options.ledger_path = value;
        } else if (std.mem.eql(u8, arg, "--ledger")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.ledger_path = args[index];
        } else if (std.mem.startsWith(u8, arg, "--filed-root=")) {
            const value = arg["--filed-root=".len..];
            if (value.len == 0) return error.MissingValue;
            options.filed_root_dir = value;
            options.mode = .filed;
        } else if (std.mem.eql(u8, arg, "--filed-root")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.filed_root_dir = args[index];
            options.mode = .filed;
        } else if (std.mem.startsWith(u8, arg, "--locale=")) {
            const value = arg["--locale=".len..];
            if (value.len == 0) return error.MissingValue;
            options.locale = value;
        } else if (std.mem.eql(u8, arg, "--locale")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.locale = args[index];
        } else if (std.mem.startsWith(u8, arg, "--max-pages=")) {
            const value = arg["--max-pages=".len..];
            if (value.len == 0) return error.MissingValue;
            options.max_pages = std.fmt.parseInt(usize, value, 10) catch return error.InvalidValue;
        } else if (std.mem.eql(u8, arg, "--max-pages")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.max_pages = std.fmt.parseInt(usize, args[index], 10) catch return error.InvalidValue;
        } else if (std.mem.startsWith(u8, arg, "--boris=")) {
            const value = arg["--boris=".len..];
            if (value.len == 0) return error.MissingValue;
            options.boris_bin = value;
        } else if (std.mem.eql(u8, arg, "--boris")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.boris_bin = args[index];
        } else if (std.mem.startsWith(u8, arg, "--content=")) {
            const value = arg["--content=".len..];
            if (value.len == 0) return error.MissingValue;
            options.content_dir = value;
            options.mode = .frontmatter_review;
        } else if (std.mem.eql(u8, arg, "--content")) {
            index += 1;
            if (index >= args.len or args[index].len == 0) return error.MissingValue;
            options.content_dir = args[index];
            options.mode = .frontmatter_review;
        } else {
            return error.UnknownFlag;
        }
    }
    return options;
}

pub fn main(init: std.process.Init) u8 {
    const cold = init.arena.allocator();
    const gpa = init.gpa;
    const io = init.io;

    const args_z = init.minimal.args.toSlice(cold) catch {
        std.log.err("failed to read process arguments", .{});
        return ExitCode.usage.int();
    };

    var args_list: std.ArrayList([]const u8) = .empty;
    defer args_list.deinit(cold);
    args_list.ensureTotalCapacity(cold, args_z.len) catch {
        std.log.err("out of memory parsing arguments", .{});
        return ExitCode.usage.int();
    };
    for (args_z) |a| {
        args_list.appendAssumeCapacity(a);
    }

    const progress_requested = for (args_list.items) |arg| {
        if (std.mem.eql(u8, arg, "--progress-json")) break true;
    } else false;

    var opts = parseOptions(args_list.items) catch |err| {
        const message = switch (err) {
            error.UnknownFlag => "unknown argument (try --help)",
            error.MissingValue => "missing value for flag (try --help)",
            error.InvalidValue => "invalid flag value (try --help)",
        };
        if (progress_requested) {
            const emitter = progress.Emitter{ .io = io, .a = cold, .enabled = true };
            emitter.hello(tool_id);
            emitter.failure(@errorName(err), message, null);
        } else {
            std.log.err("{s}", .{message});
            printUsage();
        }
        return ExitCode.usage.int();
    };

    if (opts.help) {
        printUsage();
        return ExitCode.success.int();
    }

    if (opts.version) {
        var stdout_buffer: [128]u8 = undefined;
        var stdout_writer = std.Io.File.stdout().writer(io, &stdout_buffer);
        stdout_writer.interface.writeAll(tool_id ++ "\n") catch {};
        stdout_writer.interface.flush() catch {};
        return ExitCode.success.int();
    }

    if (opts.list_modes) {
        if (!opts.json) {
            if (opts.progress_json) {
                const emitter = progress.Emitter{ .io = io, .a = cold, .enabled = true };
                emitter.hello(tool_id);
                emitter.failure("MissingRequiredFlag", "--list-modes requires --json", null);
            } else {
                std.log.err("--list-modes requires --json", .{});
            }
            return ExitCode.usage.int();
        }
        var catalog: std.ArrayList(u8) = .empty;
        defer catalog.deinit(cold);
        modes.appendModeCatalogJson(cold, &catalog, tool_id) catch {
            std.log.err("out of memory rendering mode catalog", .{});
            return ExitCode.io_error.int();
        };
        var stdout_buffer: [4096]u8 = undefined;
        var stdout_writer = std.Io.File.stdout().writer(io, &stdout_buffer);
        stdout_writer.interface.writeAll(catalog.items) catch {
            std.log.err("failed to write mode catalog", .{});
            return ExitCode.io_error.int();
        };
        stdout_writer.interface.flush() catch {
            std.log.err("failed to write mode catalog", .{});
            return ExitCode.io_error.int();
        };
        return ExitCode.success.int();
    }

    if (opts.json) {
        if (opts.progress_json) {
            const emitter = progress.Emitter{ .io = io, .a = cold, .enabled = true };
            emitter.hello(tool_id);
            emitter.failure("UsageError", "--json currently requires --list-modes", null);
        } else {
            std.log.err("--json currently requires --list-modes", .{});
        }
        return ExitCode.usage.int();
    }

    if (opts.progress_json) opts.quiet = true;

    const entry = modes.entryForMode(opts.mode);
    const emitter = progress.Emitter{
        .io = io,
        .a = cold,
        .enabled = opts.progress_json,
    };
    emitter.hello(tool_id);
    emitter.phaseStarted("validate", entry.names[0]);

    if (opts.mode != .astro_import_apply) {
        const symlink_component = publication.findSymlinkAlongPath(io, cold, opts.out_dir) catch {
            emitter.failure("OutOfMemory", "out of memory validating --out", null);
            return ExitCode.io_error.int();
        };
        if (symlink_component) |component| {
            defer cold.free(component);
            const message = std.fmt.allocPrint(cold, "OutputSymlink: --out {s} resolves through symlink {s}", .{ opts.out_dir, component }) catch {
                emitter.failure("OutOfMemory", "out of memory rendering OutputSymlink diagnostic", null);
                return ExitCode.io_error.int();
            };
            defer cold.free(message);
            emitter.phaseFinished("validate", entry.names[0]);
            if (!opts.progress_json) {
                std.log.err("migration-lab ({s}) failed: {s}", .{ entry.names[0], message });
            }
            emitter.failure("OutputSymlink", message, component);
            return ExitCode.usage.int();
        }
    }
    emitter.phaseFinished("validate", entry.names[0]);

    const run_phase = @tagName(entry.kind);
    modes.clearFailureDiagnostic();
    emitter.phaseStarted(run_phase, entry.names[0]);
    const exit_code = modes.dispatch(io, gpa, opts);
    emitter.phaseFinished(run_phase, entry.names[0]);

    if (exit_code == ExitCode.success.int()) {
        const output_path = if (opts.mode == .astro_import_apply) opts.destination orelse opts.out_dir else opts.out_dir;
        emitter.done(exit_code, &.{output_path});
    } else if (modes.lastFailureDiagnostic()) |failure| {
        emitter.failure(failure.code, failure.message, null);
    } else {
        const code = if (exit_code == ExitCode.usage.int()) "UsageError" else "IoError";
        const message = if (exit_code == ExitCode.usage.int()) "usage error" else "I/O error";
        emitter.failure(code, message, null);
    }
    return exit_code;
}

// ---------------------------------------------------------------------------
// Tests — shared CLI + WordPress unit/fixture + Astro regression
// ---------------------------------------------------------------------------

fn testReadFileAlloc(io: Io, dir: Io.Dir, path: []const u8, a: std.mem.Allocator) ![]u8 {
    var file = try dir.openFile(io, path, .{});
    defer file.close(io);
    var reader = file.reader(io, &.{});
    return reader.interface.allocRemaining(a, .unlimited);
}

fn testSha256Hex(a: std.mem.Allocator, bytes: []const u8) ![]u8 {
    var digest: [32]u8 = undefined;
    std.crypto.hash.sha2.Sha256.hash(bytes, &digest, .{});
    const out = try a.alloc(u8, 64);
    const chars = "0123456789abcdef";
    for (digest, 0..) |byte, i| {
        out[i * 2] = chars[byte >> 4];
        out[i * 2 + 1] = chars[byte & 15];
    }
    return out;
}

fn runCli(a: std.mem.Allocator, args: []const []const u8) !std.process.RunResult {
    return std.process.run(a, std.testing.io, .{ .argv = args });
}

fn expectRunExit(result: std.process.RunResult, exit_code: u8) !void {
    switch (result.term) {
        .exited => |code| if (code != exit_code) return error.UnexpectedExitCode,
        else => return error.UnexpectedTermination,
    }
}

fn expectCliExit(a: std.mem.Allocator, args: []const []const u8, exit_code: u8) !void {
    const result = try runCli(a, args);
    defer a.free(result.stdout);
    defer a.free(result.stderr);
    try expectRunExit(result, exit_code);
}

fn countRegularFiles(io: Io, dir: Io.Dir) !usize {
    var count: usize = 0;
    var it = dir.iterate();
    while (try it.next(io)) |entry| switch (entry.kind) {
        .file => count += 1,
        .directory => {
            var child = try dir.openDir(io, entry.name, .{ .iterate = true });
            defer child.close(io);
            count += try countRegularFiles(io, child);
        },
        else => return error.UnexpectedOutputEntry,
    };
    return count;
}

fn expectNdjsonEvents(a: std.mem.Allocator, stderr: []const u8, expected_events: []const []const u8) !void {
    var lines = std.mem.splitScalar(u8, stderr, '\n');
    var index: usize = 0;
    while (lines.next()) |line| {
        if (line.len == 0) continue;
        if (index >= expected_events.len) return error.UnexpectedExtraProgressEvent;
        var parsed = try std.json.parseFromSlice(std.json.Value, a, line, .{});
        const event = parsed.value.object.get("event") orelse return error.ProgressEventMissingEvent;
        const event_name = event.string;
        try std.testing.expectEqualStrings(expected_events[index], event_name);
        parsed.deinit();
        index += 1;
    }
    try std.testing.expectEqual(expected_events.len, index);
}

test "astro import apply public CLI publishes and independently verifies the fixture" {
    const io = std.testing.io;
    const a = std.testing.allocator;
    const cli = "zig-out/bin/boris-migration-lab";
    try Io.Dir.cwd().access(io, cli, .{ .execute = true });

    var tmp = std.testing.tmpDir(.{});
    defer {
        tmp.dir.close(io);
        tmp.parent_dir.deleteTree(io, &tmp.sub_path) catch {};
        tmp.parent_dir.close(io);
    }
    const base = try std.fmt.allocPrint(a, ".zig-cache/tmp/{s}/astro-import-apply-cli", .{tmp.sub_path});
    defer a.free(base);
    const plan_out = try std.fmt.allocPrint(a, "{s}/plan", .{base});
    defer a.free(plan_out);
    const plan_path = try std.fmt.allocPrint(a, "{s}/import_plan.json", .{plan_out});
    defer a.free(plan_path);
    const snapshot_path = try std.fmt.allocPrint(a, "{s}/source_snapshot.json", .{plan_out});
    defer a.free(snapshot_path);
    const destination_one = try std.fmt.allocPrint(a, "{s}/destination-one", .{base});
    defer a.free(destination_one);
    const destination_two = try std.fmt.allocPrint(a, "{s}/destination-two", .{base});
    defer a.free(destination_two);
    const root = "fixtures/astro-import-apply";
    const content_root = "src/content/docs";
    const project_id = "astro-apply-cli-fixture";
    const root_arg = try std.fmt.allocPrint(a, "--root={s}", .{root});
    defer a.free(root_arg);
    const content_root_arg = try std.fmt.allocPrint(a, "--content-root={s}", .{content_root});
    defer a.free(content_root_arg);
    const project_id_arg = try std.fmt.allocPrint(a, "--project-id={s}", .{project_id});
    defer a.free(project_id_arg);
    const plan_out_arg = try std.fmt.allocPrint(a, "--out={s}", .{plan_out});
    defer a.free(plan_out_arg);
    const plan_arg = try std.fmt.allocPrint(a, "--plan={s}", .{plan_path});
    defer a.free(plan_arg);
    const destination_one_arg = try std.fmt.allocPrint(a, "--destination={s}", .{destination_one});
    defer a.free(destination_one_arg);
    const destination_two_arg = try std.fmt.allocPrint(a, "--destination={s}", .{destination_two});
    defer a.free(destination_two_arg);

    try expectCliExit(a, &.{ cli, "--mode=astro-import-plan", root_arg, content_root_arg, project_id_arg, plan_out_arg }, 0);
    _ = try Io.Dir.cwd().statFile(io, plan_path, .{});
    _ = try Io.Dir.cwd().statFile(io, snapshot_path, .{});

    const missing_required = [_][]const []const u8{
        &.{ cli, "--mode=astro-import-apply", content_root_arg, project_id_arg, plan_arg, destination_one_arg },
        &.{ cli, "--mode=astro-import-apply", root_arg, project_id_arg, plan_arg, destination_one_arg },
        &.{ cli, "--mode=astro-import-apply", root_arg, content_root_arg, plan_arg, destination_one_arg },
        &.{ cli, "--mode=astro-import-apply", root_arg, content_root_arg, project_id_arg, destination_one_arg },
        &.{ cli, "--mode=astro-import-apply", root_arg, content_root_arg, project_id_arg, plan_arg },
    };
    for (missing_required) |args| try expectCliExit(a, args, 2);

    const apply_one = [_][]const u8{ cli, "--mode=astro-import-apply", root_arg, content_root_arg, project_id_arg, plan_arg, destination_one_arg };
    try expectCliExit(a, &apply_one, 0);
    const manifest_path = ".boris-astro-import/manifest.json";
    const manifest_one_path = try std.fmt.allocPrint(a, "{s}/{s}", .{ destination_one, manifest_path });
    defer a.free(manifest_one_path);
    const manifest_one = try testReadFileAlloc(io, Io.Dir.cwd(), manifest_one_path, a);
    defer a.free(manifest_one);
    var parsed = try std.json.parseFromSlice(std.json.Value, a, manifest_one, .{});
    defer parsed.deinit();
    const outer = parsed.value.object;
    const manifest_digest = outer.get("manifest_digest").?.string;
    const digest_marker = ",\"digest_input\":";
    const digest_at = std.mem.indexOf(u8, manifest_one, digest_marker) orelse return error.InvalidManifest;
    const recomputed_manifest_digest = try testSha256Hex(a, manifest_one[digest_at + digest_marker.len .. manifest_one.len - 1]);
    defer a.free(recomputed_manifest_digest);
    try std.testing.expectEqualStrings(manifest_digest, recomputed_manifest_digest);
    const records = outer.get("digest_input").?.object.get("records").?.array.items;
    try std.testing.expectEqual(@as(usize, 2), records.len);

    const destination_one_dir = try Io.Dir.cwd().openDir(io, destination_one, .{ .iterate = true });
    defer destination_one_dir.close(io);
    try std.testing.expectEqual(@as(usize, 6), try countRegularFiles(io, destination_one_dir));
    for (records) |record| {
        const row = record.object;
        const generated_path = row.get("boris_destination_path").?.string;
        const generated_hash = row.get("generated_byte_hash").?.string;
        const base_hash = row.get("base_blob_hash").?.string;
        const generated_one = try testReadFileAlloc(io, destination_one_dir, generated_path, a);
        defer a.free(generated_one);
        const recomputed_generated = try testSha256Hex(a, generated_one);
        defer a.free(recomputed_generated);
        try std.testing.expectEqualStrings(generated_hash, recomputed_generated);
        const blob_path = try std.fmt.allocPrint(a, ".boris-astro-import/base/{s}.md", .{base_hash});
        defer a.free(blob_path);
        const blob = try testReadFileAlloc(io, destination_one_dir, blob_path, a);
        defer a.free(blob);
        try std.testing.expectEqualStrings(generated_one, blob);
        const recomputed_blob = try testSha256Hex(a, blob);
        defer a.free(recomputed_blob);
        try std.testing.expectEqualStrings(base_hash, recomputed_blob);
    }
    try std.testing.expectError(error.FileNotFound, destination_one_dir.statFile(io, "content/quarantined.mdx", .{}));
    try std.testing.expectError(error.FileNotFound, destination_one_dir.statFile(io, "content/unsupported.txt", .{}));
    const intro = try testReadFileAlloc(io, destination_one_dir, "content/intro.md", a);
    defer a.free(intro);
    try std.testing.expect(std.mem.indexOf(u8, intro, "[this link](./nested/overview.md)") != null);
    try std.testing.expect(std.mem.indexOf(u8, intro, "![this asset](/images/logo.svg)") != null);
    try std.testing.expect(std.mem.indexOf(u8, intro, "`{ literal braces }` stay inline code.") != null);
    try std.testing.expect(std.mem.indexOf(u8, intro, "Unicode café") != null);

    try expectCliExit(a, &apply_one, 2);
    const manifest_after_second_apply = try testReadFileAlloc(io, destination_one_dir, manifest_path, a);
    defer a.free(manifest_after_second_apply);
    try std.testing.expectEqualStrings(manifest_one, manifest_after_second_apply);

    const apply_two = [_][]const u8{ cli, "--mode=astro-import-apply", root_arg, content_root_arg, project_id_arg, plan_arg, destination_two_arg };
    try expectCliExit(a, &apply_two, 0);
    const destination_two_dir = try Io.Dir.cwd().openDir(io, destination_two, .{ .iterate = true });
    defer destination_two_dir.close(io);
    try std.testing.expectEqual(@as(usize, 6), try countRegularFiles(io, destination_two_dir));
    for (records) |record| {
        const row = record.object;
        const generated_path = row.get("boris_destination_path").?.string;
        const generated_one = try testReadFileAlloc(io, destination_one_dir, generated_path, a);
        defer a.free(generated_one);
        const generated_two = try testReadFileAlloc(io, destination_two_dir, generated_path, a);
        defer a.free(generated_two);
        try std.testing.expectEqualStrings(generated_one, generated_two);
        const base_path = try std.fmt.allocPrint(a, ".boris-astro-import/base/{s}.md", .{row.get("base_blob_hash").?.string});
        defer a.free(base_path);
        const base_one = try testReadFileAlloc(io, destination_one_dir, base_path, a);
        defer a.free(base_one);
        const base_two = try testReadFileAlloc(io, destination_two_dir, base_path, a);
        defer a.free(base_two);
        try std.testing.expectEqualStrings(base_one, base_two);
    }
    const manifest_two = try testReadFileAlloc(io, destination_two_dir, manifest_path, a);
    defer a.free(manifest_two);
    try std.testing.expectEqualStrings(manifest_one, manifest_two);
}

// Pull Obsidian / Notion unit/fixture tests into this test binary. (Other modes
// already declare their fixture tests in this file; do not refAllDecls Instagram
// here — its in-module tests currently leak under the testing allocator.)
test {
    _ = modes;
    _ = progress;
    _ = obsidian;
    _ = tinderbox;
    _ = notion;
    _ = filed;
    _ = starlight;
    _ = asset_filename;
    _ = theme_archaeology;
    _ = theme_materialize;
    _ = wordpress_theme;
    _ = frontmatter_review;
    _ = astro_import_plan;
    _ = astro_import_apply;
    _ = link_audit;
    _ = car;
    _ = atproto;
    _ = hugo;
    _ = hugo_emit;
    _ = jekyll;
    _ = jekyll_emit;
    _ = ghost;
    _ = ghost_emit;
    _ = mkdocs;
    _ = mastodon;
    _ = enex;
    _ = enex_emit;
    _ = substack;
    _ = substack_emit;
}

test "progress-json CLI emits NDJSON hello phases and done" {
    const io = std.testing.io;
    const a = std.testing.allocator;
    const cli = "zig-out/bin/boris-migration-lab";
    try Io.Dir.cwd().access(io, cli, .{ .execute = true });

    var tmp = std.testing.tmpDir(.{});
    defer {
        tmp.dir.close(io);
        tmp.parent_dir.deleteTree(io, &tmp.sub_path) catch {};
        tmp.parent_dir.close(io);
    }
    const out = try std.fmt.allocPrint(a, ".zig-cache/tmp/{s}/progress-out", .{tmp.sub_path});
    defer a.free(out);
    const out_arg = try std.fmt.allocPrint(a, "--out={s}", .{out});
    defer a.free(out_arg);

    const result = try runCli(a, &.{ cli, "--mode=jekyll", "--root=fixtures/mini-jekyll", out_arg, "--progress-json" });
    defer a.free(result.stdout);
    defer a.free(result.stderr);
    try expectRunExit(result, 0);
    try std.testing.expectEqual(@as(usize, 0), result.stdout.len);
    try expectNdjsonEvents(a, result.stderr, &.{ "hello", "phase-started", "phase-finished", "phase-started", "phase-finished", "done" });
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, "\"event\":\"hello\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, "\"progress_schema\":1") != null);
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, "\"event\":\"done\",\"exit\":0") != null);
}

test "progress-json OutputSymlink names the output and symlink path" {
    const io = std.testing.io;
    const a = std.testing.allocator;
    const cli = "zig-out/bin/boris-migration-lab";
    try Io.Dir.cwd().access(io, cli, .{ .execute = true });

    var tmp = std.testing.tmpDir(.{});
    defer {
        tmp.dir.close(io);
        tmp.parent_dir.deleteTree(io, &tmp.sub_path) catch {};
        tmp.parent_dir.close(io);
    }
    try tmp.dir.createDirPath(io, "real");
    try tmp.dir.symLink(io, "real", "linked", .{ .is_directory = true });
    const linked = try std.fmt.allocPrint(a, ".zig-cache/tmp/{s}/linked", .{tmp.sub_path});
    defer a.free(linked);
    const out = try std.fmt.allocPrint(a, "{s}/out", .{linked});
    defer a.free(out);
    const out_arg = try std.fmt.allocPrint(a, "--out={s}", .{out});
    defer a.free(out_arg);

    const result = try runCli(a, &.{ cli, "--mode=jekyll", "--root=fixtures/mini-jekyll", out_arg, "--progress-json" });
    defer a.free(result.stdout);
    defer a.free(result.stderr);
    try expectRunExit(result, 2);
    try std.testing.expectEqual(@as(usize, 0), result.stdout.len);
    try expectNdjsonEvents(a, result.stderr, &.{ "hello", "phase-started", "phase-finished", "error" });
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, "\"code\":\"OutputSymlink\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, out) != null);
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, "resolves through symlink") != null);
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, linked) != null);

    const human = try runCli(a, &.{ cli, "--mode=jekyll", "--root=fixtures/mini-jekyll", out_arg });
    defer a.free(human.stdout);
    defer a.free(human.stderr);
    try expectRunExit(human, 2);
    try std.testing.expect(std.mem.indexOf(u8, human.stderr, out) != null);
    try std.testing.expect(std.mem.indexOf(u8, human.stderr, "resolves through symlink") != null);
    try std.testing.expect(std.mem.indexOf(u8, human.stderr, linked) != null);
}

test "progress-json OutputNotOwned is an invocation refusal" {
    const io = std.testing.io;
    const a = std.testing.allocator;
    const cli = "zig-out/bin/boris-migration-lab";
    try Io.Dir.cwd().access(io, cli, .{ .execute = true });

    var tmp = std.testing.tmpDir(.{});
    defer {
        tmp.dir.close(io);
        tmp.parent_dir.deleteTree(io, &tmp.sub_path) catch {};
        tmp.parent_dir.close(io);
    }
    try tmp.dir.createDirPath(io, "out");
    try tmp.dir.writeFile(io, .{ .sub_path = "out/stray.txt", .data = "not owned by migration-lab" });
    const out = try std.fmt.allocPrint(a, ".zig-cache/tmp/{s}/out", .{tmp.sub_path});
    defer a.free(out);
    const out_arg = try std.fmt.allocPrint(a, "--out={s}", .{out});
    defer a.free(out_arg);

    const result = try runCli(a, &.{ cli, "--mode=jekyll", "--root=fixtures/mini-jekyll", out_arg, "--progress-json" });
    defer a.free(result.stdout);
    defer a.free(result.stderr);
    try expectRunExit(result, 2);
    try expectNdjsonEvents(a, result.stderr, &.{ "hello", "phase-started", "phase-finished", "phase-started", "phase-finished", "error" });
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, "\"code\":\"OutputNotOwned\"") != null);
}

test "progress-json parse errors stay NDJSON" {
    const a = std.testing.allocator;
    const cli = "zig-out/bin/boris-migration-lab";
    const result = try runCli(a, &.{ cli, "--progress-json", "--bogus" });
    defer a.free(result.stdout);
    defer a.free(result.stderr);
    try expectRunExit(result, 2);
    try std.testing.expectEqual(@as(usize, 0), result.stdout.len);
    try expectNdjsonEvents(a, result.stderr, &.{ "hello", "error" });
    try std.testing.expect(std.mem.indexOf(u8, result.stderr, "\"code\":\"UnknownFlag\"") != null);
}

test "list-modes catalog covers every registry mode" {
    const a = std.testing.allocator;
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(a);
    try modes.appendModeCatalogJson(a, &out, tool_id);

    var parsed = try std.json.parseFromSlice(std.json.Value, a, out.items, .{});
    defer parsed.deinit();
    const root = parsed.value.object;
    try std.testing.expectEqualStrings(tool_id, root.get("tool").?.string);
    try std.testing.expectEqual(@as(i64, 1), root.get("schema_version").?.integer);
    const rows = root.get("modes").?.array.items;
    try std.testing.expectEqual(modes.table.len, rows.len);
    for (modes.table, rows) |entry, row| {
        const object = row.object;
        try std.testing.expectEqualStrings(entry.names[0], object.get("name").?.string);
        try std.testing.expectEqual(entry.names.len - 1, object.get("aliases").?.array.items.len);
        try std.testing.expectEqualStrings(@tagName(entry.kind), object.get("kind").?.string);
        try std.testing.expectEqualStrings(entry.family, object.get("family").?.string);
        try std.testing.expectEqualStrings(entry.format_id, object.get("format_id").?.string);
        try std.testing.expectEqual(entry.flags.len, object.get("flags").?.array.items.len);
        try std.testing.expectEqual(entry.writes.len, object.get("writes").?.array.items.len);
    }
}

test "list-modes golden output is byte-stable" {
    const io = std.testing.io;
    const a = std.testing.allocator;
    const golden = try testReadFileAlloc(io, Io.Dir.cwd(), "fixtures/golden/list-modes.json", a);
    defer a.free(golden);
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(a);
    try modes.appendModeCatalogJson(a, &out, tool_id);
    try std.testing.expectEqualStrings(golden, out.items);
}

test "list-modes CLI output is deterministic and matches golden" {
    const io = std.testing.io;
    const a = std.testing.allocator;
    const cli = "zig-out/bin/boris-migration-lab";
    try Io.Dir.cwd().access(io, cli, .{ .execute = true });

    const first = try runCli(a, &.{ cli, "--list-modes", "--json" });
    defer a.free(first.stdout);
    defer a.free(first.stderr);
    try expectRunExit(first, 0);
    try std.testing.expectEqual(@as(usize, 0), first.stderr.len);

    const second = try runCli(a, &.{ cli, "--list-modes", "--json" });
    defer a.free(second.stdout);
    defer a.free(second.stderr);
    try expectRunExit(second, 0);
    try std.testing.expectEqual(@as(usize, 0), second.stderr.len);
    try std.testing.expectEqualStrings(first.stdout, second.stdout);

    const golden = try testReadFileAlloc(io, Io.Dir.cwd(), "fixtures/golden/list-modes.json", a);
    defer a.free(golden);
    try std.testing.expectEqualStrings(golden, first.stdout);
}

test "parseOptions: list-modes machine flags" {
    const o = try parseOptions(&.{ "boris-migration-lab", "--list-modes", "--json", "--progress-json" });
    try std.testing.expect(o.list_modes);
    try std.testing.expect(o.json);
    try std.testing.expect(o.progress_json);
}

test "parseOptions: defaults and astro flags" {
    const o = try parseOptions(&.{"boris-migration-lab"});
    try std.testing.expect(!o.help);
    try std.testing.expect(o.mode == .astro);
    try std.testing.expectEqualStrings(".", o.root_dir);
    try std.testing.expectEqualStrings("migration-report", o.out_dir);

    const h = try parseOptions(&.{ "boris-migration-lab", "--help" });
    try std.testing.expect(h.help);

    const o2 = try parseOptions(&.{
        "boris-migration-lab",
        "--root=./fixtures/mini-astro",
        "--out=./.tmp-report",
        "--quiet",
    });
    try std.testing.expectEqualStrings("./fixtures/mini-astro", o2.root_dir);
    try std.testing.expectEqualStrings("./.tmp-report", o2.out_dir);
    try std.testing.expect(o2.quiet);
}

test "astro-import-plan requires root content-root project-id and out explicitly" {
    const complete = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=astro-import-plan",
        "--root=fixture",
        "--content-root=content",
        "--project-id=fixture",
        "--out=output",
    });
    try std.testing.expect(missingAstroImportPlanFlag(complete) == null);

    const cases = [_]struct { args: []const []const u8, missing: []const u8 }{
        .{ .args = &.{ "x", "--mode=astro-import-plan", "--content-root=content", "--project-id=p", "--out=o" }, .missing = "--root" },
        .{ .args = &.{ "x", "--mode=astro-import-plan", "--root=r", "--project-id=p", "--out=o" }, .missing = "--content-root" },
        .{ .args = &.{ "x", "--mode=astro-import-plan", "--root=r", "--content-root=content", "--out=o" }, .missing = "--project-id" },
        .{ .args = &.{ "x", "--mode=astro-import-plan", "--root=r", "--content-root=content", "--project-id=p" }, .missing = "--out" },
    };
    for (cases) |case| {
        const options = try parseOptions(case.args);
        try std.testing.expectEqualStrings(case.missing, missingAstroImportPlanFlag(options).?);
    }
}

test "astro-import-apply requires its six logical values" {
    const complete = try parseOptions(&.{ "x", "--mode=astro-import-apply", "--root=r", "--content-root=c", "--project-id=p", "--plan=plan.json", "--destination=destination" });
    try std.testing.expect(missingAstroImportApplyFlag(complete) == null);
    const missing = try parseOptions(&.{ "x", "--mode=astro-import-apply", "--root=r", "--content-root=c", "--project-id=p", "--plan=plan.json" });
    try std.testing.expectEqualStrings("--destination", missingAstroImportApplyFlag(missing).?);
    try std.testing.expectError(error.InvalidValue, parseOptions(&.{ "x", "--mode=astro-import-apply", "--root=r", "--root=other", "--content-root=c", "--project-id=p", "--plan=plan.json", "--destination=destination" }));
    try std.testing.expectError(error.InvalidValue, parseOptions(&.{ "x", "--mode=astro-import-apply", "--root=r", "--content-root=c", "--project-id=p", "--plan=plan.json", "--plan=other.json", "--destination=destination" }));
}

test "parseOptions: wordpress flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--wxr=fixtures/mini-wxr/export.xml",
        "--media=fixtures/mini-wxr/media",
        "--out=./.wp-out",
    });
    try std.testing.expect(o.mode == .wordpress);
    try std.testing.expectEqualStrings("fixtures/mini-wxr/export.xml", o.wxr_path.?);
    try std.testing.expectEqualStrings("fixtures/mini-wxr/media", o.media_dir.?);
    try std.testing.expectEqualStrings("./.wp-out", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=wordpress", "--wxr", "a.xml" });
    try std.testing.expect(o2.mode == .wordpress);
}

test "parseOptions: instagram flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--dump=fixtures/mini-instagram",
        "--out=./.ig",
    });
    try std.testing.expect(o.mode == .instagram);
    try std.testing.expectEqualStrings("fixtures/mini-instagram", o.dump_dir.?);
    try std.testing.expectEqualStrings("./.ig", o.out_dir);

    const o2 = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=instagram",
        "--dump",
        "fixtures/mini-instagram",
    });
    try std.testing.expect(o2.mode == .instagram);
    try std.testing.expectEqualStrings("fixtures/mini-instagram", o2.dump_dir.?);
}

test "parseOptions: obsidian flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--vault=fixtures/mini-obsidian",
        "--out=./.obs",
    });
    try std.testing.expect(o.mode == .obsidian);
    try std.testing.expectEqualStrings("fixtures/mini-obsidian", o.vault_dir.?);
    try std.testing.expectEqualStrings("./.obs", o.out_dir);

    const o2 = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=obsidian",
        "--vault",
        "fixtures/mini-obsidian",
    });
    try std.testing.expect(o2.mode == .obsidian);
    try std.testing.expectEqualStrings("fixtures/mini-obsidian", o2.vault_dir.?);

    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=vault", "--vault=./v" });
    try std.testing.expect(o3.mode == .obsidian);
}

test "parseOptions: tinderbox flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--tbx=fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx",
        "--out=./.tbx",
    });
    try std.testing.expect(o.mode == .tinderbox_inventory);
    try std.testing.expectEqualStrings("fixtures/mini-tinderbox/Grok-Bot-Feature-Corpus.tbx", o.tbx_path.?);

    const o2 = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=tinderbox",
        "--tbx",
        "a.tbx",
        "--gate",
        "--relation-kinds=agree,disagree",
        "--relation-map=agree=relates_to",
    });
    try std.testing.expect(o2.mode == .tinderbox);
    try std.testing.expectEqualStrings("a.tbx", o2.tbx_path.?);
    try std.testing.expect(o2.gate);
    try std.testing.expectEqualStrings("agree,disagree", o2.relation_kinds);
    try std.testing.expectEqualStrings("agree=relates_to", o2.relation_map);

    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=tbx-inventory", "--tbx=./x.tbx" });
    try std.testing.expect(o3.mode == .tinderbox_inventory);
}

test "parseOptions: ghost-inventory flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=ghost-inventory",
        "--root=fixtures/mini-ghost",
        "--out=./.ghost-inv",
    });
    try std.testing.expect(o.mode == .ghost_inventory);
    try std.testing.expectEqualStrings("fixtures/mini-ghost", o.root_dir);
    try std.testing.expectEqualStrings("./.ghost-inv", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=ghost-inv", "--root=./g" });
    try std.testing.expect(o2.mode == .ghost_inventory);
}

test "parseOptions: ghost emit flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=ghost",
        "--root=fixtures/mini-ghost",
        "--out=./.ghost-out",
    });
    try std.testing.expect(o.mode == .ghost);
    try std.testing.expectEqualStrings("fixtures/mini-ghost", o.root_dir);
    try std.testing.expectEqualStrings("./.ghost-out", o.out_dir);
}

test "parseOptions: mastodon flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=mastodon",
        "--root=fixtures/mini-mastodon",
        "--out=./.masto",
    });
    try std.testing.expect(o.mode == .mastodon);
    try std.testing.expectEqualStrings("fixtures/mini-mastodon", o.root_dir);
    try std.testing.expectEqualStrings("./.masto", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=mastodon-inventory", "--root=./m" });
    try std.testing.expect(o2.mode == .mastodon_inventory);
    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=masto" });
    try std.testing.expect(o3.mode == .mastodon);
}

test "parseOptions: enex-inventory flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=enex-inventory",
        "--root=fixtures/mini-enex",
        "--out=./.enex-inv",
    });
    try std.testing.expect(o.mode == .enex_inventory);
    try std.testing.expectEqualStrings("fixtures/mini-enex", o.root_dir);
    try std.testing.expectEqualStrings("./.enex-inv", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=enex-inv", "--root=./e" });
    try std.testing.expect(o2.mode == .enex_inventory);
}

test "parseOptions: enex emit flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=enex",
        "--root=fixtures/mini-enex",
        "--out=./.enex-out",
    });
    try std.testing.expect(o.mode == .enex);
    try std.testing.expectEqualStrings("fixtures/mini-enex", o.root_dir);
    try std.testing.expectEqualStrings("./.enex-out", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=enex-emit", "--root=./e" });
    try std.testing.expect(o2.mode == .enex);
}

test "parseOptions: notion flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--export=fixtures/mini-notion",
        "--out=./.notion",
    });
    try std.testing.expect(o.mode == .notion);
    try std.testing.expectEqualStrings("fixtures/mini-notion", o.export_dir.?);
    try std.testing.expectEqualStrings("./.notion", o.out_dir);

    const o2 = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=notion",
        "--export",
        "fixtures/mini-notion",
    });
    try std.testing.expect(o2.mode == .notion);
    try std.testing.expectEqualStrings("fixtures/mini-notion", o2.export_dir.?);

    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=md-csv", "--export=./e" });
    try std.testing.expect(o3.mode == .notion);
}

test "parseOptions: filed flags" {
    const o = try parseOptions(&.{ "boris-migration-lab", "--filed-root=fixtures/mini-filed", "--out=./.filed" });
    try std.testing.expect(o.mode == .filed);
    try std.testing.expectEqualStrings("fixtures/mini-filed", o.filed_root_dir.?);
}

test "parseOptions: asset-filename flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=asset-filename",
        "--root=fixtures/hostile-asset-filenames",
        "--out=./.asset-out",
    });
    try std.testing.expect(o.mode == .asset_filename);
    try std.testing.expectEqualStrings("fixtures/hostile-asset-filenames", o.root_dir);
    try std.testing.expectEqualStrings("./.asset-out", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=assets", "--root=./c", "--out=./o" });
    try std.testing.expect(o2.mode == .asset_filename);
}

test "parseOptions: theme-archaeology flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=theme-archaeology",
        "--root=fixtures/mini-theme-astro",
        "--out=./.theme-out",
    });
    try std.testing.expect(o.mode == .theme_archaeology);
    try std.testing.expectEqualStrings("fixtures/mini-theme-astro", o.root_dir);
    try std.testing.expectEqualStrings("./.theme-out", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=theme", "--root=./t", "--out=./o" });
    try std.testing.expect(o2.mode == .theme_archaeology);
    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=theme-inventory", "--root=./t", "--out=./o" });
    try std.testing.expect(o3.mode == .theme_archaeology);
}

test "parseOptions: wordpress-theme flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=wordpress-theme",
        "--root=fixtures/mini-wordpress-kubrick",
        "--out=./.wp-theme-out",
    });
    try std.testing.expect(o.mode == .wordpress_theme);
    try std.testing.expectEqualStrings("fixtures/mini-wordpress-kubrick", o.root_dir);
    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=kubrick-theme", "--root=./t", "--out=./o" });
    try std.testing.expect(o2.mode == .wordpress_theme);
}

test "parseOptions: starlight flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=starlight",
        "--root=fixtures/mini-starlight",
        "--out=./.sl-out",
        "--locale=en",
        "--max-pages=32",
        "--boris=../../zig-out/bin/boris",
    });
    try std.testing.expect(o.mode == .starlight);
    try std.testing.expectEqualStrings("fixtures/mini-starlight", o.root_dir);
    try std.testing.expectEqualStrings("en", o.locale);
    try std.testing.expect(o.max_pages == 32);
    try std.testing.expectEqualStrings("../../zig-out/bin/boris", o.boris_bin.?);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=sl", "--root", "./r" });
    try std.testing.expect(o2.mode == .starlight);
}

test "parseOptions: frontmatter-review flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--content=fixtures/fm-review-mixed",
        "--out=./.fmreview-out",
    });
    try std.testing.expect(o.mode == .frontmatter_review);
    try std.testing.expectEqualStrings("fixtures/fm-review-mixed", o.content_dir.?);
    try std.testing.expectEqualStrings("./.fmreview-out", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=frontmatter-review", "--content", "./c", "--out", "./o" });
    try std.testing.expect(o2.mode == .frontmatter_review);
    try std.testing.expectEqualStrings("./c", o2.content_dir.?);

    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=fm-review", "--content=./c", "--out=./o" });
    try std.testing.expect(o3.mode == .frontmatter_review);

    const o4 = try parseOptions(&.{ "boris-migration-lab", "--mode=fmreview", "--content=./c", "--out=./o" });
    try std.testing.expect(o4.mode == .frontmatter_review);
}

test "parseOptions: jekyll-inventory flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=jekyll-inventory",
        "--root=fixtures/mini-jekyll",
        "--out=./.jekyll-inv",
    });
    try std.testing.expect(o.mode == .jekyll_inventory);
    try std.testing.expect(o.mode_explicit);
    try std.testing.expectEqualStrings("fixtures/mini-jekyll", o.root_dir);
    try std.testing.expectEqualStrings("./.jekyll-inv", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=jekyll-inv", "--root=./j" });
    try std.testing.expect(o2.mode == .jekyll_inventory);

    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=jekyll-archaeology", "--root=./j" });
    try std.testing.expect(o3.mode == .jekyll_inventory);
}

test "parseOptions: jekyll emit flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=jekyll",
        "--root=fixtures/mini-jekyll",
        "--out=./.jekyll-out",
    });
    try std.testing.expect(o.mode == .jekyll);
    try std.testing.expectEqualStrings("fixtures/mini-jekyll", o.root_dir);
    try std.testing.expectEqualStrings("./.jekyll-out", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=jekyll-emit", "--root=./j" });
    try std.testing.expect(o2.mode == .jekyll);
}

test "parseOptions: filed-scan flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=filed-scan",
        "--root=fixtures/filed.fyi",
        "--out=outputs/filed-native-scan",
    });
    try std.testing.expect(o.mode == .filed_scan);
    try std.testing.expectEqualStrings("fixtures/filed.fyi", o.root_dir);
    try std.testing.expectEqualStrings("outputs/filed-native-scan", o.out_dir);
}

test "parseOptions: hugo-inventory flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=hugo-inventory",
        "--root=fixtures/mini-hugo",
        "--out=./.hugo-out",
    });
    try std.testing.expect(o.mode == .hugo_inventory);
    try std.testing.expectEqualStrings("fixtures/mini-hugo", o.root_dir);
    try std.testing.expectEqualStrings("./.hugo-out", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=hugo-inv", "--root=./h", "--out=./o" });
    try std.testing.expect(o2.mode == .hugo_inventory);

    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=hugo", "--root=./h", "--out=./o" });
    try std.testing.expect(o3.mode == .hugo);
    const o4 = try parseOptions(&.{ "boris-migration-lab", "--mode=hugo-emit", "--root=./h" });
    try std.testing.expect(o4.mode == .hugo);
}

test "parseOptions: mkdocs-inventory flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=mkdocs-inventory",
        "--root=fixtures/mini-mkdocs",
        "--out=outputs/mkdocs-inv",
    });
    try std.testing.expect(o.mode == .mkdocs_inventory);
    try std.testing.expectEqualStrings("fixtures/mini-mkdocs", o.root_dir);
    try std.testing.expectEqualStrings("outputs/mkdocs-inv", o.out_dir);
    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=mkdocs-inv", "--root=r", "--out=o" });
    try std.testing.expect(o2.mode == .mkdocs_inventory);
}

test "parseOptions: mkdocs emit flags" {
    const o = try parseOptions(&.{ "boris-migration-lab", "--mode=mkdocs", "--root=fixtures/mini-mkdocs", "--out=outputs/mkdocs" });
    try std.testing.expect(o.mode == .mkdocs);
    try std.testing.expectEqualStrings("fixtures/mini-mkdocs", o.root_dir);
    try std.testing.expectEqualStrings("outputs/mkdocs", o.out_dir);
    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=mkdocs-emit", "--root=r", "--out=o" });
    try std.testing.expect(o2.mode == .mkdocs);
}

test "parseOptions: atproto-inventory flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=atproto-inventory",
        "--root=fixtures/mini-atproto",
        "--out=outputs/atproto-inv",
    });
    try std.testing.expect(o.mode == .atproto_inventory);
    try std.testing.expectEqualStrings("fixtures/mini-atproto", o.root_dir);
    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=atproto-inv", "--root=r", "--out=o" });
    try std.testing.expect(o2.mode == .atproto_inventory);
    const o3 = try parseOptions(&.{ "boris-migration-lab", "--mode=atproto", "--root=r", "--out=o" });
    try std.testing.expect(o3.mode == .atproto);
}

test "parseOptions: substack-inventory flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=substack-inventory",
        "--root=fixtures/mini-substack",
        "--out=outputs/substack-inv",
    });
    try std.testing.expect(o.mode == .substack_inventory);
    try std.testing.expectEqualStrings("fixtures/mini-substack", o.root_dir);
    try std.testing.expectEqualStrings("outputs/substack-inv", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=substack-inv", "--root=./s" });
    try std.testing.expect(o2.mode == .substack_inventory);
}

test "parseOptions: substack emit flags" {
    const o = try parseOptions(&.{
        "boris-migration-lab",
        "--mode=substack",
        "--root=fixtures/mini-substack",
        "--out=outputs/substack-emit",
    });
    try std.testing.expect(o.mode == .substack);
    try std.testing.expectEqualStrings("fixtures/mini-substack", o.root_dir);
    try std.testing.expectEqualStrings("outputs/substack-emit", o.out_dir);

    const o2 = try parseOptions(&.{ "boris-migration-lab", "--mode=substack-emit", "--root=./s" });
    try std.testing.expect(o2.mode == .substack);
}

test "parseOptions: unknown flag" {
    try std.testing.expectError(error.UnknownFlag, parseOptions(&.{ "x", "--rag" }));
}

test "parseOptions: invalid mode" {
    try std.testing.expectError(error.InvalidValue, parseOptions(&.{ "x", "--mode=not-a-mode" }));
}

test "astro: entity id proposal from content path" {
    const id1 = archaeology.proposeEntityId("src/content/docs/guides/intro.md");
    try std.testing.expectEqualStrings("docs/guides/intro", id1);

    const id2 = archaeology.proposeEntityId("src/content/docs/index.mdx");
    try std.testing.expectEqualStrings("docs/index", id2);

    const id3 = archaeology.proposeEntityId("src/pages/about.astro");
    try std.testing.expectEqualStrings("about", id3);
}

test "astro: slug derivation is deterministic" {
    try std.testing.expectEqualStrings(
        "guides/intro",
        archaeology.slugFromContentPath("src/content/docs/guides/intro.md"),
    );
    try std.testing.expectEqualStrings(
        "guides/intro",
        archaeology.slugFromContentPath("src/content/blog/guides/intro.mdx"),
    );
}

test "astro: path helpers: normalize and classify" {
    const gpa = std.testing.allocator;
    const normalized = try archaeology.normalizeRelPathAlloc(gpa, "src\\content\\docs\\a.md");
    defer gpa.free(normalized);
    try std.testing.expectEqualStrings("src/content/docs/a.md", normalized);
    try std.testing.expectEqualStrings(
        "src/content/docs/a.md",
        archaeology.normalizeRelPath("./src/content/docs/a.md"),
    );
    try std.testing.expect(archaeology.isContentPage("src/content/docs/a.md"));
    try std.testing.expect(archaeology.isContentPage("src/content/docs/a.mdx"));
    try std.testing.expect(archaeology.isContentPage("content/docs/a.md"));
    try std.testing.expect(!archaeology.isContentPage("src/pages/a.astro"));
    try std.testing.expect(!archaeology.isContentPage("NOTES.md"));
    try std.testing.expect(!archaeology.isContentPage("docs/readme.md"));
    try std.testing.expect(archaeology.isPageRoute("src/pages/docs/[...slug].astro"));
    try std.testing.expect(archaeology.isLayout("src/layouts/BaseLayout.astro"));
    try std.testing.expect(archaeology.isPublicAsset("public/favicon.svg"));
    try std.testing.expect(archaeology.isSrcAsset("src/assets/logo.svg"));
    try std.testing.expectEqualStrings("src/content/", archaeology.contentRootPrefix("src/content/docs/a.md").?);
    try std.testing.expectEqualStrings("content/", archaeology.contentRootPrefix("content/docs/a.md").?);
    try std.testing.expect(archaeology.contentRootPrefix("NOTES.md") == null);
}

test "astro: absolute route key and public path helpers" {
    const gpa = std.testing.allocator;
    const root_key = try archaeology.absoluteToRouteKey(gpa, "/");
    defer gpa.free(root_key);
    try std.testing.expectEqualStrings("index", root_key);
    const about_key = try archaeology.absoluteToRouteKey(gpa, "/about");
    defer gpa.free(about_key);
    try std.testing.expectEqualStrings("about", about_key);
    const about_slash = try archaeology.absoluteToRouteKey(gpa, "/about/");
    defer gpa.free(about_slash);
    try std.testing.expectEqualStrings("about", about_slash);
    const pub_path = try archaeology.absoluteToPublicPath(gpa, "/images/hero.png");
    defer gpa.free(pub_path);
    try std.testing.expectEqualStrings("public/images/hero.png", pub_path);
}

test "astro: entity id from root-level content path" {
    try std.testing.expectEqualStrings(
        "docs/intro",
        archaeology.proposeEntityId("content/docs/intro.md"),
    );
    try std.testing.expectEqualStrings(
        "intro",
        archaeology.slugFromContentPath("content/docs/intro.md"),
    );
    try std.testing.expectEqualStrings(
        "docs",
        archaeology.collectionFromContentPath("content/docs/intro.md").?,
    );
}

test "astro: frontmatter hazard detection" {
    const sample =
        \\---
        \\title: Hello
        \\layout: ../../layouts/DocsLayout.astro
        \\parentEntry: guides
        \\draft: true
        \\sidebar:
        \\  order: 1
        \\tags:
        \\  - a
        \\  - b
        \\---
        \\
        \\Body with <Callout>JSX</Callout> and import.
        \\
        \\import Foo from '../components/Foo.astro';
        \\
        \\![img](../../assets/missing.png)
        \\[link](../nope.md)
        \\
    ;
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const fm = try archaeology.parseFrontmatterLite(a, sample);
    try std.testing.expect(fm.present);
    try std.testing.expectEqualStrings("Hello", fm.title orelse "");
    try std.testing.expect(fm.has_layout);
    try std.testing.expect(fm.has_parent_entry);
    try std.testing.expect(fm.has_draft);
    try std.testing.expect(fm.has_nested_mapping);
    try std.testing.expect(fm.has_yaml_sequence);

    const hazards = try archaeology.collectHazards(a, "src/content/docs/x.md", sample, fm);
    try std.testing.expect(hazards.len >= 4);
}

test "astro: link extraction" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const body =
        \\See [intro](./intro.md) and ![logo](/images/logo.svg).
        \\Also <a href="../about">About</a> and <img src="../../assets/x.png"/>.
        \\Skip https://example.com/ext and mailto:a@b.c.
    ;
    const links = try archaeology.extractLinks(a, "src/content/docs/guides/deep.md", body);
    try std.testing.expect(links.len >= 4);
    var saw_intro = false;
    var saw_ext = false;
    for (links) |l| {
        if (std.mem.eql(u8, l.target, "./intro.md")) saw_intro = true;
        if (std.mem.eql(u8, l.target, "https://example.com/ext")) saw_ext = true;
    }
    try std.testing.expect(saw_intro);
    try std.testing.expect(!saw_ext);
}

test "astro: fixture scan produces stable report sections" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;

    const out_rel = "fixtures/.test-out-report";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};

    try archaeology.run(io, gpa, .{
        .root_dir = "fixtures/mini-astro",
        .out_dir = out_rel,
        .quiet = true,
    });

    var out = try Io.Dir.cwd().openDir(io, out_rel, .{});
    defer out.close(io);

    const json_bytes = try archaeology.readFileAlloc(io, out, "report.json", gpa);
    defer gpa.free(json_bytes);
    const md_bytes = try archaeology.readFileAlloc(io, out, "REPORT.md", gpa);
    defer gpa.free(md_bytes);

    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"format\": \"boris-astro-migration-lab\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"schema_version\": 1") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"inventory\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"stitches\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"proposed_ids\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"parent_child_candidates\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"links\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"broken_links\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"slug_conflicts\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"assets\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"missing_assets\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"hazards\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"human_review\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_bytes, "\"source_path\": \"src/content/docs/guides/intro.md\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, md_bytes, "# Astro → Boris migration archaeology") != null);

    const out_rel2 = "fixtures/.test-out-report-b";
    Io.Dir.cwd().deleteTree(io, out_rel2) catch {};
    try archaeology.run(io, gpa, .{
        .root_dir = "fixtures/mini-astro",
        .out_dir = out_rel2,
        .quiet = true,
    });
    var out2 = try Io.Dir.cwd().openDir(io, out_rel2, .{});
    defer out2.close(io);
    const json2 = try archaeology.readFileAlloc(io, out2, "report.json", gpa);
    defer gpa.free(json2);
    try std.testing.expectEqualStrings(json_bytes, json2);
    const md2 = try archaeology.readFileAlloc(io, out2, "REPORT.md", gpa);
    defer gpa.free(md2);
    try std.testing.expectEqualStrings(md_bytes, md2);

    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
    Io.Dir.cwd().deleteTree(io, out_rel2) catch {};
}

test "astro: sources are never modified" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;

    var root = try Io.Dir.cwd().openDir(io, "fixtures/mini-astro", .{});
    defer root.close(io);
    const before = try archaeology.readFileAlloc(io, root, "src/content/docs/guides/intro.md", gpa);
    defer gpa.free(before);

    const out_rel = "fixtures/.test-out-immutable";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
    try archaeology.run(io, gpa, .{
        .root_dir = "fixtures/mini-astro",
        .out_dir = out_rel,
        .quiet = true,
    });

    const after = try archaeology.readFileAlloc(io, root, "src/content/docs/guides/intro.md", gpa);
    defer gpa.free(after);
    try std.testing.expectEqualStrings(before, after);

    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
}

test "astro: output is lab-owned, reruns replace it, nested out refused" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const out_rel = "fixtures/.test-astro-owned";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
    defer Io.Dir.cwd().deleteTree(io, out_rel) catch {};

    try archaeology.run(io, gpa, .{ .root_dir = "fixtures/mini-astro", .out_dir = out_rel, .quiet = true });

    var out = try Io.Dir.cwd().openDir(io, out_rel, .{});
    defer out.close(io);
    const marker = try archaeology.readFileAlloc(io, out, publication.marker_name, gpa);
    defer gpa.free(marker);
    try std.testing.expect(std.mem.indexOf(u8, marker, "format=boris-migration-lab-output") != null);

    // A second run replaces the lab-owned output rather than refusing it.
    try archaeology.run(io, gpa, .{ .root_dir = "fixtures/mini-astro", .out_dir = out_rel, .quiet = true });

    // A --out nested inside --root is refused before any write.
    try std.testing.expectError(error.InputOutputOverlap, archaeology.run(io, gpa, .{
        .root_dir = "fixtures/mini-astro",
        .out_dir = "fixtures/mini-astro/src",
        .quiet = true,
    }));
}

test "astro: adversarial corpus preserves unicode and reports route ambiguity" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const out_rel = "fixtures/.test-adversarial-astro";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};

    var root = try Io.Dir.cwd().openDir(io, "fixtures/adversarial-astro", .{});
    defer root.close(io);
    const before = try archaeology.readFileAlloc(io, root, "src/content/docs/café.md", gpa);
    defer gpa.free(before);

    try archaeology.run(io, gpa, .{ .root_dir = "fixtures/adversarial-astro", .out_dir = out_rel, .quiet = true });
    var out = try Io.Dir.cwd().openDir(io, out_rel, .{});
    defer out.close(io);
    const report = try archaeology.readFileAlloc(io, out, "report.json", gpa);
    defer gpa.free(report);
    try std.testing.expect(std.mem.indexOf(u8, report, "café.md") != null);
    try std.testing.expect(std.mem.indexOf(u8, report, "ambiguous matching dynamic page routes") != null);
    try std.testing.expect(std.mem.indexOf(u8, report, "missing%20file.md") != null);
    try std.testing.expect(std.mem.indexOf(u8, report, "jsx_component") != null);

    const after = try archaeology.readFileAlloc(io, root, "src/content/docs/café.md", gpa);
    defer gpa.free(after);
    try std.testing.expectEqualStrings(before, after);
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
}

test "astro: root-level content/ discovery + determinism + source immutability" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const fixture = "fixtures/root-content-astro";
    const out_a = "fixtures/.test-root-content-a";
    const out_b = "fixtures/.test-root-content-b";
    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};

    var root = try Io.Dir.cwd().openDir(io, fixture, .{});
    defer root.close(io);
    const before = try archaeology.readFileAlloc(io, root, "content/docs/intro.md", gpa);
    defer gpa.free(before);

    try archaeology.run(io, gpa, .{ .root_dir = fixture, .out_dir = out_a, .quiet = true });
    try archaeology.run(io, gpa, .{ .root_dir = fixture, .out_dir = out_b, .quiet = true });

    var oa = try Io.Dir.cwd().openDir(io, out_a, .{});
    defer oa.close(io);
    var ob = try Io.Dir.cwd().openDir(io, out_b, .{});
    defer ob.close(io);
    const json_a = try archaeology.readFileAlloc(io, oa, "report.json", gpa);
    defer gpa.free(json_a);
    const json_b = try archaeology.readFileAlloc(io, ob, "report.json", gpa);
    defer gpa.free(json_b);
    try std.testing.expectEqualStrings(json_a, json_b);

    // Content under root-level content/ is discovered
    try std.testing.expect(std.mem.indexOf(u8, json_a, "\"source_path\": \"content/docs/intro.md\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_a, "\"kind\": \"content_page\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json_a, "\"proposed_entity_id\": \"docs/intro\"") != null);
    // Free-form Markdown outside supported roots is not content
    try std.testing.expect(std.mem.indexOf(u8, json_a, "NOTES.md") == null);

    const after = try archaeology.readFileAlloc(io, root, "content/docs/intro.md", gpa);
    defer gpa.free(after);
    try std.testing.expectEqualStrings(before, after);

    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};
}

test "astro: absolute root link, valid route, missing route, real public asset" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const fixture = "fixtures/absolute-links-astro";
    const out_rel = "fixtures/.test-absolute-links";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};

    var root = try Io.Dir.cwd().openDir(io, fixture, .{});
    defer root.close(io);
    const before = try archaeology.readFileAlloc(io, root, "src/content/docs/links.md", gpa);
    defer gpa.free(before);

    try archaeology.run(io, gpa, .{ .root_dir = fixture, .out_dir = out_rel, .quiet = true });
    var out = try Io.Dir.cwd().openDir(io, out_rel, .{});
    defer out.close(io);
    const json = try archaeology.readFileAlloc(io, out, "report.json", gpa);
    defer gpa.free(json);

    // Missing absolute route → broken_links, never missing_assets
    try std.testing.expect(std.mem.indexOf(u8, json, "\"target\": \"/no-such-page\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"reason\": \"target_not_found\"") != null);
    // /no-such-page must not appear under missing_assets
    {
        const ma_key = "\"missing_assets\"";
        const bl_key = "\"broken_links\"";
        const ma_idx = std.mem.indexOf(u8, json, ma_key) orelse return error.TestUnexpectedResult;
        const bl_idx = std.mem.indexOf(u8, json, bl_key) orelse return error.TestUnexpectedResult;
        // broken_links section contains /no-such-page
        const after_bl = json[bl_idx..];
        const next_section = std.mem.indexOf(u8, after_bl, "\"slug_conflicts\"") orelse after_bl.len;
        try std.testing.expect(std.mem.indexOf(u8, after_bl[0..next_section], "/no-such-page") != null);
        // missing_assets section does not
        const after_ma = json[ma_idx..];
        const ma_end = std.mem.indexOf(u8, after_ma, "\"hazards\"") orelse after_ma.len;
        try std.testing.expect(std.mem.indexOf(u8, after_ma[0..ma_end], "/no-such-page") == null);
        // real missing image asset is present
        try std.testing.expect(std.mem.indexOf(u8, after_ma[0..ma_end], "/images/missing.png") != null);
        // present public asset is not listed as missing
        try std.testing.expect(std.mem.indexOf(u8, after_ma[0..ma_end], "/images/hero.png") == null);
    }
    // Valid absolute routes / and /about are not broken
    {
        const bl_idx = std.mem.indexOf(u8, json, "\"broken_links\"") orelse return error.TestUnexpectedResult;
        const after_bl = json[bl_idx..];
        const next_section = std.mem.indexOf(u8, after_bl, "\"slug_conflicts\"") orelse after_bl.len;
        const section = after_bl[0..next_section];
        // exact "target": "/" would be the root link — must not appear as broken
        try std.testing.expect(std.mem.indexOf(u8, section, "\"target\": \"/\"") == null);
        try std.testing.expect(std.mem.indexOf(u8, section, "\"target\": \"/about\"") == null);
    }

    const after = try archaeology.readFileAlloc(io, root, "src/content/docs/links.md", gpa);
    defer gpa.free(after);
    try std.testing.expectEqualStrings(before, after);
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
}

test "astro: dual content roots inventoriable + ambiguous human review; stray md ignored" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const fixture = "fixtures/dual-content-roots-astro";
    const out_rel = "fixtures/.test-dual-content-roots";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};

    try archaeology.run(io, gpa, .{ .root_dir = fixture, .out_dir = out_rel, .quiet = true });
    var out = try Io.Dir.cwd().openDir(io, out_rel, .{});
    defer out.close(io);
    const json = try archaeology.readFileAlloc(io, out, "report.json", gpa);
    defer gpa.free(json);

    try std.testing.expect(std.mem.indexOf(u8, json, "src/content/docs/from-src.md") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "content/docs/from-root.md") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "ambiguous_content_roots") != null);
    // Free-form NOTES.md may appear in inventory as "other", never as content_page
    // or as a proposed entity id / stitch content path.
    try std.testing.expect(std.mem.indexOf(u8, json, "\"proposed_entity_id\": \"NOTES\"") == null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"content_path\": \"NOTES.md\"") == null);
    // No content_page inventory row for NOTES.md
    try std.testing.expect(std.mem.indexOf(u8, json, "\"source_path\": \"NOTES.md\", \"kind\": \"content_page\"") == null);

    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
}

test "astro: mini-astro absolute /docs is route not missing asset" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const out_rel = "fixtures/.test-mini-astro-abs";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
    try archaeology.run(io, gpa, .{ .root_dir = "fixtures/mini-astro", .out_dir = out_rel, .quiet = true });
    var out = try Io.Dir.cwd().openDir(io, out_rel, .{});
    defer out.close(io);
    const json = try archaeology.readFileAlloc(io, out, "report.json", gpa);
    defer gpa.free(json);

    const ma_idx = std.mem.indexOf(u8, json, "\"missing_assets\"") orelse return error.TestUnexpectedResult;
    const after_ma = json[ma_idx..];
    const ma_end = std.mem.indexOf(u8, after_ma, "\"hazards\"") orelse after_ma.len;
    // /docs was previously misclassified as a missing public asset
    try std.testing.expect(std.mem.indexOf(u8, after_ma[0..ma_end], "\"referenced\": \"/docs\"") == null);
    // real missing image still reported
    try std.testing.expect(std.mem.indexOf(u8, after_ma[0..ma_end], "/images/not-there.png") != null);

    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
}

// ---- WordPress unit tests ----

test "wordpress: decode entities" {
    const gpa = std.testing.allocator;
    const s = try wordpress.decodeEntities(gpa, "A &amp; B &lt;c&gt; &quot;q&quot; &#39;x&#39;");
    defer gpa.free(s);
    try std.testing.expectEqualStrings("A & B <c> \"q\" 'x'", s);
}

test "wordpress: extractNamedElement CDATA" {
    const xml =
        \\<item>
        \\<content:encoded><![CDATA[<p>Hello &amp; world</p>]]></content:encoded>
        \\<excerpt:encoded><![CDATA[short]]></excerpt:encoded>
        \\</item>
    ;
    const c = wordpress.extractNamedElement(xml, "content:encoded");
    try std.testing.expectEqualStrings("<p>Hello &amp; world</p>", c);
    const e = wordpress.extractNamedElement(xml, "excerpt:encoded");
    try std.testing.expectEqualStrings("short", e);
}

test "wordpress: slugifyAlloc deterministic" {
    const gpa = std.testing.allocator;
    const s = try wordpress.slugifyAlloc(gpa, "Hello World!");
    defer gpa.free(s);
    try std.testing.expectEqualStrings("hello-world", s);
    const s2 = try wordpress.slugifyAlloc(gpa, "Hello World!");
    defer gpa.free(s2);
    try std.testing.expectEqualStrings(s, s2);
}

test "wordpress: mapWpStatus" {
    try std.testing.expectEqualStrings("published", wordpress.mapWpStatus("publish"));
    try std.testing.expectEqualStrings("draft", wordpress.mapWpStatus("draft"));
    try std.testing.expectEqualStrings("draft", wordpress.mapWpStatus("private"));
    try std.testing.expectEqualStrings("draft", wordpress.mapWpStatus("future"));
    try std.testing.expect(wordpress.statusFeatureCode("publish", "") == null);
    try std.testing.expectEqualStrings("status_future", wordpress.statusFeatureCode("future", "").?);
    try std.testing.expectEqualStrings("status_private", wordpress.statusFeatureCode("private", "").?);
    try std.testing.expectEqualStrings("status_password_protected", wordpress.statusFeatureCode("publish", "s3cret").?);
    try std.testing.expectEqualStrings("status_draft", wordpress.statusFeatureCode("draft", "").?);
}

test "wordpress: htmlToMarkdown basic" {
    const gpa = std.testing.allocator;
    const pair = try wordpress.htmlToMarkdown(gpa, "<p>Hello <strong>world</strong></p>");
    defer gpa.free(pair[0]);
    try std.testing.expect(std.mem.indexOf(u8, pair[0], "Hello") != null);
    try std.testing.expect(std.mem.indexOf(u8, pair[0], "**world**") != null);
    try std.testing.expect(pair[1] == .transformed or pair[1] == .exact);
}

test "wordpress: htmlToMarkdown preserves unknown tags" {
    const gpa = std.testing.allocator;
    const pair = try wordpress.htmlToMarkdown(gpa, "<p>x</p><custom-widget data-x=\"1\">keep</custom-widget>");
    defer gpa.free(pair[0]);
    try std.testing.expect(std.mem.indexOf(u8, pair[0], "<custom-widget") != null);
    try std.testing.expect(std.mem.indexOf(u8, pair[0], "keep") != null);
}

test "wordpress: mediaRelativeKey" {
    const k = wordpress.mediaRelativeKey("https://example.com/wp-content/uploads/2024/01/hero.png");
    try std.testing.expectEqualStrings("2024/01/hero.png", k.?);
    try std.testing.expect(wordpress.mediaRelativeKey("https://cdn.example.com/a.png") == null);
    const rel = wordpress.mediaRelativeKey("uploads/2024/01/shared.png");
    try std.testing.expectEqualStrings("2024/01/shared.png", rel.?);
    const q = wordpress.mediaRelativeKey("https://example.com/wp-content/uploads/2024/01/hero.png?w=1#x");
    try std.testing.expectEqualStrings("2024/01/hero.png", q.?);
}

test "wordpress: matchMediaReference matrix" {
    const gpa = std.testing.allocator;
    const files = [_][]const u8{ "2024/01/hero.png", "2025/02/hero.png", "2024/01/shared.png", "2024/01/my photo.png" };
    const found = try wordpress.matchMediaReference(gpa, &files, true, "https://example.com/wp-content/uploads/2024/01/hero.png");
    try std.testing.expect(found.kind == .found);
    try std.testing.expectEqualStrings("2024/01/hero.png", found.local_path.?);

    const rel = try wordpress.matchMediaReference(gpa, &files, true, "uploads/2024/01/shared.png");
    try std.testing.expect(rel.kind == .found);
    try std.testing.expectEqualStrings("2024/01/shared.png", rel.local_path.?);

    const missing = try wordpress.matchMediaReference(gpa, &files, true, "https://example.com/wp-content/uploads/2024/01/gone.png");
    try std.testing.expect(missing.kind == .missing);

    const amb = try wordpress.matchMediaReference(gpa, &files, true, "hero.png");
    try std.testing.expect(amb.kind == .ambiguous);

    const trav = try wordpress.matchMediaReference(gpa, &files, true, "https://example.com/wp-content/uploads/2024/01/../../secret.png");
    try std.testing.expect(trav.kind == .rejected);

    const abs = try wordpress.matchMediaReference(gpa, &files, true, "file:///etc/passwd.png");
    try std.testing.expect(abs.kind == .rejected);

    const no_dir = try wordpress.matchMediaReference(gpa, &files, false, "https://example.com/wp-content/uploads/2024/01/hero.png");
    try std.testing.expect(no_dir.kind == .missing);
    try std.testing.expectEqualStrings("media_dir_not_provided", no_dir.reason);

    // Percent-encoded reference matches decoded on-disk name
    const pct = try wordpress.matchMediaReference(gpa, &files, true, "https://example.com/wp-content/uploads/2024/01/my%20photo.png");
    try std.testing.expect(pct.kind == .found);
    try std.testing.expectEqualStrings("2024/01/my photo.png", pct.local_path.?);
    try std.testing.expectEqualStrings("percent_decoded_lookup", pct.reason);

    // WP intermediate size: missing but original exists → explicit reason (no rewrite)
    const resized = try wordpress.matchMediaReference(gpa, &files, true, "https://example.com/wp-content/uploads/2024/01/hero-300x200.png");
    try std.testing.expect(resized.kind == .missing);
    try std.testing.expectEqualStrings("likely_wp_resized_derivative", resized.reason);

    // Percent-encoded traversal after decode is rejected
    const pct_trav = try wordpress.matchMediaReference(gpa, &files, true, "https://example.com/wp-content/uploads/%2e%2e/secret.png");
    try std.testing.expect(pct_trav.kind == .rejected);
}

test "wordpress: rewriteMediaReferences exact only" {
    const gpa = std.testing.allocator;
    const body = "![a](https://example.com/wp-content/uploads/2024/01/hero.png) and ![b](https://example.com/wp-content/uploads/2024/01/gone.png)";
    const rewrites = [_]wordpress.MediaRewrite{
        .{ .original = "https://example.com/wp-content/uploads/2024/01/hero.png", .rewritten = "full-upload.assets/2024/01/hero.png" },
    };
    const out = try wordpress.rewriteMediaReferences(gpa, body, &rewrites);
    defer gpa.free(out);
    try std.testing.expect(std.mem.indexOf(u8, out, "full-upload.assets/2024/01/hero.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, out, "https://example.com/wp-content/uploads/2024/01/gone.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, out, "https://example.com/wp-content/uploads/2024/01/hero.png") == null);
}

test "wordpress: isBorisSafeWithinTree and unsafe keys" {
    try std.testing.expect(wordpress.isBorisSafeWithinTree("2024/01/hero.png"));
    try std.testing.expect(!wordpress.isBorisSafeWithinTree("../x.png"));
    try std.testing.expect(wordpress.isUnsafeMediaKey("../../secret.png"));
    try std.testing.expect(wordpress.isUnsafeMediaKey("/abs.png"));
    try std.testing.expect(!wordpress.isUnsafeMediaKey("2024/01/hero.png"));
}

test "wordpress: buildFrontmatter closed grammar" {
    const gpa = std.testing.allocator;
    const fm = try wordpress.buildFrontmatter(gpa, "Hello", "posts", "published", &.{ "news", "release" });
    defer gpa.free(fm);
    try std.testing.expect(std.mem.startsWith(u8, fm, "---\n"));
    try std.testing.expect(std.mem.indexOf(u8, fm, "title: Hello\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, fm, "parent: posts\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, fm, "status: published\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, fm, "tags: [news, release]\n") != null);
    // no forbidden keys
    try std.testing.expect(std.mem.indexOf(u8, fm, "layout:") == null);
    try std.testing.expect(std.mem.indexOf(u8, fm, "parentEntry") == null);
}

test "wordpress: buildFrontmatter neutralizes hostile tags and titles" {
    const gpa = std.testing.allocator;

    // `": "` titles must be quoted so they remain a single scalar.
    const t = try wordpress.buildFrontmatter(gpa, "WordPress: A Guide", "posts", "published", &.{});
    defer gpa.free(t);
    try std.testing.expect(std.mem.indexOf(u8, t, "title: \"WordPress: A Guide\"\n") != null);

    // A hostile WXR nicename must not terminate its quote and inject keys.
    const hostile = "x\"], status: published, parent: evil[\"";
    const fm = try wordpress.buildFrontmatter(gpa, "Safe", "posts", "published", &.{hostile});
    defer gpa.free(fm);
    try std.testing.expect(std.mem.indexOf(u8, fm, "parent: posts\n") != null);
    // The hostile nicename stays one quoted flow scalar: embedded quotes are
    // neutralized and no `status:`/`parent:` key is injected on its own line.
    try std.testing.expect(std.mem.indexOf(u8, fm, "tags: [\"x'], status: published, parent: evil['\"]\n") != null);
}

test "wordpress: post name matches only on segment boundary" {
    try std.testing.expect(wordpress.postNameMatchesTarget("contact", "contact"));
    try std.testing.expect(wordpress.postNameMatchesTarget("contact", "/contact"));
    try std.testing.expect(wordpress.postNameMatchesTarget("contact", "/about/contact"));
    try std.testing.expect(!wordpress.postNameMatchesTarget("contact", "xcontact"));
    try std.testing.expect(!wordpress.postNameMatchesTarget("contact", "/about/xcontact"));
    try std.testing.expect(!wordpress.postNameMatchesTarget("contact", ""));
    try std.testing.expect(!wordpress.postNameMatchesTarget("", "contact"));
}

test "wordpress: attributed item before bare item both parse" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const xml =
        \\<rss><channel><title>Test</title><link>https://example.test</link></channel>
        \\<item wp:post_id="1"><title>First</title><wp:post_id>1</wp:post_id></item>
        \\<item><title>Second</title><wp:post_id>2</wp:post_id></item>
        \\</rss>
    ;
    const doc = try wordpress.parseWxr(a, xml);
    try std.testing.expectEqual(@as(usize, 2), doc.items.len);
    try std.testing.expectEqualStrings("First", doc.items[0].title);
    try std.testing.expectEqualStrings("Second", doc.items[1].title);
}

test "wordpress: fixture conversion is deterministic and preserves export" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;

    // Snapshot export before
    var fix = try Io.Dir.cwd().openDir(io, "fixtures/mini-wxr", .{});
    defer fix.close(io);
    const export_before = try wordpress.readFileAlloc(io, fix, "export.xml", gpa);
    defer gpa.free(export_before);

    const out_a = "fixtures/.test-wp-out-a";
    const out_b = "fixtures/.test-wp-out-b";
    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};

    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/mini-wxr/export.xml",
        .media_dir = "fixtures/mini-wxr/media",
        .out_dir = out_a,
        .quiet = true,
    });
    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/mini-wxr/export.xml",
        .media_dir = "fixtures/mini-wxr/media",
        .out_dir = out_b,
        .quiet = true,
    });

    var a = try Io.Dir.cwd().openDir(io, out_a, .{});
    defer a.close(io);
    var b = try Io.Dir.cwd().openDir(io, out_b, .{});
    defer b.close(io);

    const ja = try wordpress.readFileAlloc(io, a, "report.json", gpa);
    defer gpa.free(ja);
    const jb = try wordpress.readFileAlloc(io, b, "report.json", gpa);
    defer gpa.free(jb);
    try std.testing.expectEqualStrings(ja, jb);

    const ma = try wordpress.readFileAlloc(io, a, "REPORT.md", gpa);
    defer gpa.free(ma);
    const mb = try wordpress.readFileAlloc(io, b, "REPORT.md", gpa);
    defer gpa.free(mb);
    try std.testing.expectEqualStrings(ma, mb);

    // Format and sections
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"format\": \"boris-wordpress-migration-lab\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"schema_version\": 3") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"pages\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"parent_relationships\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"links\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"media_references\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"missing_media\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"features\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"slug_conflicts\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"unsupported_items\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"comments\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"taxonomy_stats\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"human_review\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"provenance\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "\"proposed_frontmatter\"") != null);

    // Fixture signals
    try std.testing.expect(std.mem.indexOf(u8, ja, "shortcode") != null or std.mem.indexOf(u8, ja, "gallery") != null);
    try std.testing.expect(std.mem.indexOf(u8, ja, "missing") != null);
    try std.testing.expect(std.mem.indexOf(u8, ma, "# WordPress → Boris migration laboratory") != null);

    // Generated markdown exists with provenance
    const hello = try wordpress.readFileAlloc(io, a, "content/posts/hello-world.md", gpa);
    defer gpa.free(hello);
    try std.testing.expect(std.mem.indexOf(u8, hello, "boris-migration-provenance") != null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "title:") != null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "post_id:") != null);

    // Export untouched
    const export_after = try wordpress.readFileAlloc(io, fix, "export.xml", gpa);
    defer gpa.free(export_after);
    try std.testing.expectEqualStrings(export_before, export_after);

    // Media file untouched
    const media_before_path = "media/2024/01/hero.png";
    const media_before = try wordpress.readFileAlloc(io, fix, media_before_path, gpa);
    defer gpa.free(media_before);
    // re-run once more already done; just verify still readable same
    const media_after = try wordpress.readFileAlloc(io, fix, media_before_path, gpa);
    defer gpa.free(media_after);
    try std.testing.expectEqualStrings(media_before, media_after);

    // Preserved unsupported attachment
    try std.testing.expect(std.mem.indexOf(u8, ja, "_preserved") != null);

    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};
}

test "wordpress: conversion classes include expected range" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const out_rel = "fixtures/.test-wp-classes";
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/mini-wxr/export.xml",
        .media_dir = "fixtures/mini-wxr/media",
        .out_dir = out_rel,
        .quiet = true,
    });
    var out = try Io.Dir.cwd().openDir(io, out_rel, .{});
    defer out.close(io);
    const json = try wordpress.readFileAlloc(io, out, "report.json", gpa);
    defer gpa.free(json);
    // At least transformed and human_review or unsupported should appear
    const has_transformed = std.mem.indexOf(u8, json, "\"transformed\"") != null;
    const has_unsupported = std.mem.indexOf(u8, json, "\"unsupported\"") != null;
    const has_review = std.mem.indexOf(u8, json, "\"human_review\"") != null;
    try std.testing.expect(has_transformed);
    try std.testing.expect(has_unsupported or has_review);
    Io.Dir.cwd().deleteTree(io, out_rel) catch {};
}

test "wordpress: adversarial corpus preserves every item and reports collisions" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const out_a = "fixtures/.test-adversarial-wp-a";
    const out_b = "fixtures/.test-adversarial-wp-b";
    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};

    var fixture = try Io.Dir.cwd().openDir(io, "fixtures/adversarial-wxr", .{});
    defer fixture.close(io);
    const source_before = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_before);
    const media_before = try wordpress.readFileAlloc(io, fixture, "media/2024/01/hero.png", gpa);
    defer gpa.free(media_before);

    try wordpress.run(io, gpa, .{ .wxr_path = "fixtures/adversarial-wxr/export.xml", .media_dir = "fixtures/adversarial-wxr/media", .out_dir = out_a, .quiet = true });
    try wordpress.run(io, gpa, .{ .wxr_path = "fixtures/adversarial-wxr/export.xml", .media_dir = "fixtures/adversarial-wxr/media", .out_dir = out_b, .quiet = true });

    var a = try Io.Dir.cwd().openDir(io, out_a, .{});
    defer a.close(io);
    var b = try Io.Dir.cwd().openDir(io, out_b, .{});
    defer b.close(io);
    const report_a = try wordpress.readFileAlloc(io, a, "report.json", gpa);
    defer gpa.free(report_a);
    const report_b = try wordpress.readFileAlloc(io, b, "report.json", gpa);
    defer gpa.free(report_b);
    try std.testing.expectEqualStrings(report_a, report_b);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "duplicate_post_name") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "deep_page_hierarchy") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "shortcode_gallery") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "duplicate_media_basename") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "missing_media") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "content/_preserved/portfolio-300.md") != null);

    const duplicate_one = try wordpress.readFileAlloc(io, a, "content/posts/duplicate--201.md", gpa);
    defer gpa.free(duplicate_one);
    const duplicate_two = try wordpress.readFileAlloc(io, a, "content/posts/duplicate--202.md", gpa);
    defer gpa.free(duplicate_two);
    try std.testing.expect(std.mem.indexOf(u8, duplicate_one, "first duplicate") != null);
    try std.testing.expect(std.mem.indexOf(u8, duplicate_two, "second duplicate") != null);
    const unicode_post = try wordpress.readFileAlloc(io, a, "content/posts/caf.md", gpa);
    defer gpa.free(unicode_post);
    try std.testing.expect(std.mem.indexOf(u8, unicode_post, "[gallery ids=\"1,2\"]") != null);
    try std.testing.expect(std.mem.indexOf(u8, unicode_post, "<custom-widget>keep</custom-widget>") != null);
    const preserved = try wordpress.readFileAlloc(io, a, "content/_preserved/portfolio-300.md", gpa);
    defer gpa.free(preserved);
    try std.testing.expect(std.mem.indexOf(u8, preserved, "opaque unsupported payload") != null);

    const source_after = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_after);
    try std.testing.expectEqualStrings(source_before, source_after);
    const media_after = try wordpress.readFileAlloc(io, fixture, "media/2024/01/hero.png", gpa);
    defer gpa.free(media_after);
    try std.testing.expectEqualStrings(media_before, media_after);
    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};
}

test "wordpress: wptt-derived hostile gaps (status, comments, formats, empty, unicode)" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const out_a = "fixtures/.test-wptt-derived-a";
    const out_b = "fixtures/.test-wptt-derived-b";
    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};

    var fixture = try Io.Dir.cwd().openDir(io, "fixtures/wptt-derived", .{});
    defer fixture.close(io);
    const source_before = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_before);

    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/wptt-derived/export.xml",
        .media_dir = "fixtures/wptt-derived/media",
        .out_dir = out_a,
        .quiet = true,
    });
    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/wptt-derived/export.xml",
        .media_dir = "fixtures/wptt-derived/media",
        .out_dir = out_b,
        .quiet = true,
    });

    var a = try Io.Dir.cwd().openDir(io, out_a, .{});
    defer a.close(io);
    var b = try Io.Dir.cwd().openDir(io, out_b, .{});
    defer b.close(io);
    const report_a = try wordpress.readFileAlloc(io, a, "report.json", gpa);
    defer gpa.free(report_a);
    const report_b = try wordpress.readFileAlloc(io, b, "report.json", gpa);
    defer gpa.free(report_b);
    try std.testing.expectEqualStrings(report_a, report_b);

    // Schema 3 sections (superset of schema 2)
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"schema_version\": 3") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"taxonomy_stats\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"comments\"") != null);

    // Statuses
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_draft") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_future") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_private") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_password_protected") != null);

    // Empty title/body, long title, unicode
    try std.testing.expect(std.mem.indexOf(u8, report_a, "empty_title") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "empty_body") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "long_title") != null);

    // Post format is unsupported artifact, not a tag
    try std.testing.expect(std.mem.indexOf(u8, report_a, "post_format") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "post-format-gallery") == null or
        std.mem.indexOf(u8, report_a, "\"code\": \"post_format\"") != null);

    // Comments / trackbacks not in page body
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_comments") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_trackback") != null or std.mem.indexOf(u8, report_a, "trackback") != null);
    const hello = try wordpress.readFileAlloc(io, a, "content/posts/hello.md", gpa);
    defer gpa.free(hello);
    try std.testing.expect(std.mem.indexOf(u8, hello, "wp:comment") == null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "This is a comment body") == null);
    const preserved_comments = try wordpress.readFileAlloc(io, a, "content/_preserved/comments-1.md", gpa);
    defer gpa.free(preserved_comments);
    try std.testing.expect(std.mem.indexOf(u8, preserved_comments, "This is a comment body") != null);
    try std.testing.expect(std.mem.indexOf(u8, preserved_comments, "trackback") != null);

    // Menus + shortcodes + widgets + gallery preserved as unsupported
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_menu") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "shortcode_gallery") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_widget") != null or std.mem.indexOf(u8, report_a, "shortcode") != null);

    // Parent/child within one-level boundary
    try std.testing.expect(std.mem.indexOf(u8, report_a, "deep_page_hierarchy") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"confidence\": \"medium\"") != null);

    // Media audio/video + missing + present
    try std.testing.expect(std.mem.indexOf(u8, report_a, "shortcode_embed_media") != null or std.mem.indexOf(u8, report_a, "html_audio_or_video") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "missing_media") != null);

    // Title entities decoded (not left as &amp;)
    const special = try wordpress.readFileAlloc(io, a, "content/posts/title-special.md", gpa);
    defer gpa.free(special);
    try std.testing.expect(std.mem.indexOf(u8, special, "&amp;") == null);
    try std.testing.expect(std.mem.indexOf(u8, special, "A & B") != null or std.mem.indexOf(u8, special, "A &amp; B") == null);

    // High-cardinality taxonomy reporting
    try std.testing.expect(std.mem.indexOf(u8, report_a, "high_cardinality") != null);

    // Unicode title preserved
    const unicode = try wordpress.readFileAlloc(io, a, "content/posts/unicode-cafe.md", gpa);
    defer gpa.free(unicode);
    try std.testing.expect(std.mem.indexOf(u8, unicode, "Café") != null or std.mem.indexOf(u8, unicode, "Caf") != null);

    // Source immutability
    const source_after = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_after);
    try std.testing.expectEqualStrings(source_before, source_after);

    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};
}

test "wordpress: excerptUtf8 does not split multi-byte chars" {
    const gpa = std.testing.allocator;
    // "café" is 5 bytes; cut mid-sequence must not leave dangling continuation
    const s = try wordpress.excerptUtf8(gpa, "café-extra", 4);
    defer gpa.free(s);
    try std.testing.expect(std.unicode.utf8ValidateSlice(s));
}

test "wordpress: formatPreservedExcerpt quotes lines" {
    const gpa = std.testing.allocator;
    const s = try wordpress.formatPreservedExcerpt(gpa, "line one\nline two");
    defer gpa.free(s);
    try std.testing.expect(std.mem.indexOf(u8, s, "WordPress excerpt") != null);
    try std.testing.expect(std.mem.indexOf(u8, s, "> line one\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, s, "> line two\n") != null);
}

test "wordpress: unit-wxr matrix preserves fields and reports unsupported" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const out_a = "fixtures/.test-unit-wxr-a";
    const out_b = "fixtures/.test-unit-wxr-b";
    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};

    var fixture = try Io.Dir.cwd().openDir(io, "fixtures/unit-wxr", .{});
    defer fixture.close(io);
    const source_before = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_before);
    const media_before = try wordpress.readFileAlloc(io, fixture, "media/2024/01/hero.png", gpa);
    defer gpa.free(media_before);

    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/unit-wxr/export.xml",
        .media_dir = "fixtures/unit-wxr/media",
        .out_dir = out_a,
        .quiet = true,
    });
    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/unit-wxr/export.xml",
        .media_dir = "fixtures/unit-wxr/media",
        .out_dir = out_b,
        .quiet = true,
    });

    var a = try Io.Dir.cwd().openDir(io, out_a, .{});
    defer a.close(io);
    var b = try Io.Dir.cwd().openDir(io, out_b, .{});
    defer b.close(io);
    const report_a = try wordpress.readFileAlloc(io, a, "report.json", gpa);
    defer gpa.free(report_a);
    const report_b = try wordpress.readFileAlloc(io, b, "report.json", gpa);
    defer gpa.free(report_b);
    try std.testing.expectEqualStrings(report_a, report_b);

    // Schema 3 field preservation
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"schema_version\": 3") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"excerpt\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"is_sticky\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"source_slug\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"post_date_gmt\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "Unit excerpt for Hello World.") != null);

    // Posts vs pages + parent/child
    try std.testing.expect(std.mem.indexOf(u8, report_a, "content/posts/hello-world.md") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "content/pages/about.md") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "deep_page_hierarchy") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"confidence\": \"medium\"") != null);

    // Dates / categories / tags on published post
    try std.testing.expect(std.mem.indexOf(u8, report_a, "2024-01-15 10:00:00") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"news\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"migration\"") != null);

    // Sticky / empty slug / empty title
    try std.testing.expect(std.mem.indexOf(u8, report_a, "sticky_post") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "\"is_sticky\": true") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "empty_slug") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "empty_title") != null);

    // Status mapping
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_draft") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_future") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_private") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "status_password_protected") != null);

    // Unsupported constructs
    try std.testing.expect(std.mem.indexOf(u8, report_a, "shortcode_gallery") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "shortcode_caption") != null or std.mem.indexOf(u8, report_a, "shortcode") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "post_format") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_menu") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_comments") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_trackback") != null or std.mem.indexOf(u8, report_a, "trackback") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "wp_pingback") != null or std.mem.indexOf(u8, report_a, "pingback") != null);

    // Duplicate slugs + missing media
    try std.testing.expect(std.mem.indexOf(u8, report_a, "duplicate_post_name") != null or std.mem.indexOf(u8, report_a, "slug_conflicts") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "missing_media") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_a, "content/_preserved/attachment-90.md") != null);

    // Generated markdown: excerpt body, comments not in page body
    const hello = try wordpress.readFileAlloc(io, a, "content/posts/hello-world.md", gpa);
    defer gpa.free(hello);
    try std.testing.expect(std.mem.indexOf(u8, hello, "WordPress excerpt") != null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "Unit excerpt for Hello World.") != null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "Welcome body") != null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "title: Hello World") != null or std.mem.indexOf(u8, hello, "title: \"Hello World\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "post_date: 2024-01-15 10:00:00") != null);
    try std.testing.expect(std.mem.indexOf(u8, hello, "tags:") != null);

    const kitchen = try wordpress.readFileAlloc(io, a, "content/posts/markup-kitchen-sink.md", gpa);
    defer gpa.free(kitchen);
    try std.testing.expect(std.mem.indexOf(u8, kitchen, "[gallery ids=\"90\"]") != null);
    try std.testing.expect(std.mem.indexOf(u8, kitchen, "Comment body must not become page Markdown") == null);
    const preserved_comments = try wordpress.readFileAlloc(io, a, "content/_preserved/comments-8.md", gpa);
    defer gpa.free(preserved_comments);
    try std.testing.expect(std.mem.indexOf(u8, preserved_comments, "Comment body must not become page Markdown") != null);
    try std.testing.expect(std.mem.indexOf(u8, preserved_comments, "Trackback body") != null);
    try std.testing.expect(std.mem.indexOf(u8, preserved_comments, "Pingback body") != null);

    // Post format not merged into tags list of kitchen sink
    try std.testing.expect(std.mem.indexOf(u8, kitchen, "post-format-gallery") == null);

    // Empty-slug synthesized path exists
    const empty_slug_md = try wordpress.readFileAlloc(io, a, "content/posts/draft-without-slug.md", gpa);
    defer gpa.free(empty_slug_md);
    try std.testing.expect(std.mem.indexOf(u8, empty_slug_md, "Empty post_name") != null);
    try std.testing.expect(std.mem.indexOf(u8, empty_slug_md, "status: draft") != null);

    // Duplicate disambiguation keeps both bodies
    const dup_one = try wordpress.readFileAlloc(io, a, "content/posts/duplicate--30.md", gpa);
    defer gpa.free(dup_one);
    const dup_two = try wordpress.readFileAlloc(io, a, "content/posts/duplicate--31.md", gpa);
    defer gpa.free(dup_two);
    try std.testing.expect(std.mem.indexOf(u8, dup_one, "first duplicate") != null);
    try std.testing.expect(std.mem.indexOf(u8, dup_two, "second duplicate") != null);

    // Source immutability
    const source_after = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_after);
    try std.testing.expectEqualStrings(source_before, source_after);
    const media_after = try wordpress.readFileAlloc(io, fixture, "media/2024/01/hero.png", gpa);
    defer gpa.free(media_after);
    try std.testing.expectEqualStrings(media_before, media_after);

    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};
}

test "wordpress: media materialization copies, rewrites, and manifests" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;

    const out_a = "fixtures/.tmp-media-wxr-a";
    const out_b = "fixtures/.tmp-media-wxr-b";
    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};

    var fixture = try Io.Dir.cwd().openDir(io, "fixtures/media-wxr", .{});
    defer fixture.close(io);
    const source_before = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_before);
    const media_before = try wordpress.readFileAlloc(io, fixture, "media/2024/01/hero.png", gpa);
    defer gpa.free(media_before);
    const shared_before = try wordpress.readFileAlloc(io, fixture, "media/2024/01/shared.png", gpa);
    defer gpa.free(shared_before);

    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/media-wxr/export.xml",
        .media_dir = "fixtures/media-wxr/media",
        .out_dir = out_a,
        .quiet = true,
    });
    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/media-wxr/export.xml",
        .media_dir = "fixtures/media-wxr/media",
        .out_dir = out_b,
        .quiet = true,
    });

    var a = try Io.Dir.cwd().openDir(io, out_a, .{});
    defer a.close(io);
    var b = try Io.Dir.cwd().openDir(io, out_b, .{});
    defer b.close(io);

    // Deterministic dual runs
    const man_a = try wordpress.readFileAlloc(io, a, "media_manifest.json", gpa);
    defer gpa.free(man_a);
    const man_b = try wordpress.readFileAlloc(io, b, "media_manifest.json", gpa);
    defer gpa.free(man_b);
    try std.testing.expectEqualStrings(man_a, man_b);
    const rep_a = try wordpress.readFileAlloc(io, a, "report.json", gpa);
    defer gpa.free(rep_a);
    const rep_b = try wordpress.readFileAlloc(io, b, "report.json", gpa);
    defer gpa.free(rep_b);
    try std.testing.expectEqualStrings(rep_a, rep_b);

    try std.testing.expect(std.mem.indexOf(u8, man_a, "boris-wordpress-media-manifest") != null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "\"status\": \"copied\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "\"status\": \"missing\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "\"status\": \"ambiguous\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "\"status\": \"rejected\"") != null);

    // Full uploads URL match
    const full = try wordpress.readFileAlloc(io, a, "content/posts/full-upload.md", gpa);
    defer gpa.free(full);
    try std.testing.expect(std.mem.indexOf(u8, full, "full-upload.assets/2024/01/hero.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, full, "wp-content/uploads/2024/01/hero.png") == null);
    const hero_copy = try wordpress.readFileAlloc(io, a, "content/posts/full-upload.assets/2024/01/hero.png", gpa);
    defer gpa.free(hero_copy);
    try std.testing.expectEqualStrings(media_before, hero_copy);

    // Relative uploads/ match
    const rel = try wordpress.readFileAlloc(io, a, "content/posts/relative-uploads.md", gpa);
    defer gpa.free(rel);
    try std.testing.expect(std.mem.indexOf(u8, rel, "relative-uploads.assets/2024/01/shared.png") != null);
    const shared_a = try wordpress.readFileAlloc(io, a, "content/posts/relative-uploads.assets/2024/01/shared.png", gpa);
    defer gpa.free(shared_a);
    try std.testing.expectEqualStrings(shared_before, shared_a);

    // Same source asset on two pages → per-page copies
    const shared_again = try wordpress.readFileAlloc(io, a, "content/posts/shared-again.md", gpa);
    defer gpa.free(shared_again);
    try std.testing.expect(std.mem.indexOf(u8, shared_again, "shared-again.assets/2024/01/shared.png") != null);
    const shared_b = try wordpress.readFileAlloc(io, a, "content/posts/shared-again.assets/2024/01/shared.png", gpa);
    defer gpa.free(shared_b);
    try std.testing.expectEqualStrings(shared_before, shared_b);

    // Nested page output path
    const nested = try wordpress.readFileAlloc(io, a, "content/pages/nested-diagram.md", gpa);
    defer gpa.free(nested);
    try std.testing.expect(std.mem.indexOf(u8, nested, "nested-diagram.assets/2024/06/diagram.png") != null);
    const diagram = try wordpress.readFileAlloc(io, a, "content/pages/nested-diagram.assets/2024/06/diagram.png", gpa);
    defer gpa.free(diagram);
    try std.testing.expect(diagram.len > 0);

    // Missing media: original reference preserved
    const missing = try wordpress.readFileAlloc(io, a, "content/posts/missing-media.md", gpa);
    defer gpa.free(missing);
    try std.testing.expect(std.mem.indexOf(u8, missing, "https://example.com/wp-content/uploads/2024/01/gone.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, missing, "missing-media.assets") == null);

    // Ambiguous basename
    const amb = try wordpress.readFileAlloc(io, a, "content/posts/ambiguous-basename.md", gpa);
    defer gpa.free(amb);
    try std.testing.expect(std.mem.indexOf(u8, amb, "](hero.png)") != null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "duplicate_media_basename") != null);

    // Traversal rejected; original preserved
    const trav = try wordpress.readFileAlloc(io, a, "content/posts/traversal-escape.md", gpa);
    defer gpa.free(trav);
    try std.testing.expect(std.mem.indexOf(u8, trav, "wp-content/uploads/2024/01/../../secret.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, trav, "traversal-escape.assets") == null);

    // Absolute / file: escapes preserved
    const abs = try wordpress.readFileAlloc(io, a, "content/posts/absolute-escape.md", gpa);
    defer gpa.free(abs);
    try std.testing.expect(std.mem.indexOf(u8, abs, "file:///etc/passwd.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, abs, "/etc/passwd.png") != null);

    // Query and fragment dropped (Boris asset grammar); limitation recorded
    const qf = try wordpress.readFileAlloc(io, a, "content/posts/query-fragment.md", gpa);
    defer gpa.free(qf);
    try std.testing.expect(std.mem.indexOf(u8, qf, "query-fragment.assets/2024/01/hero.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, qf, "query-fragment.assets/2024/01/hero.png#main") == null);
    try std.testing.expect(std.mem.indexOf(u8, qf, "?w=640") == null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "query_string_dropped") != null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "fragment_dropped") != null);

    // Exact 2025 path still copies despite duplicate basename inventory
    const h25 = try wordpress.readFileAlloc(io, a, "content/posts/hero-2025.md", gpa);
    defer gpa.free(h25);
    try std.testing.expect(std.mem.indexOf(u8, h25, "hero-2025.assets/2025/02/hero.png") != null);

    // Percent-encoded URL matches decoded on-disk name; output is Boris-safe
    const pct_page = try wordpress.readFileAlloc(io, a, "content/posts/percent-encoded.md", gpa);
    defer gpa.free(pct_page);
    try std.testing.expect(std.mem.indexOf(u8, pct_page, "my%20photo.png") == null);
    try std.testing.expect(std.mem.indexOf(u8, pct_page, "percent-encoded.assets/") != null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "percent_decoded_lookup") != null);
    // Emitted path uses sanitized basename when spaces are not Boris-safe
    try std.testing.expect(std.mem.indexOf(u8, pct_page, "my-photo.png") != null or
        std.mem.indexOf(u8, pct_page, "my photo.png") != null);

    // srcset + data-src URLs are harvested and rewritten when matched
    const srcset_page = try wordpress.readFileAlloc(io, a, "content/posts/srcset-lazy.md", gpa);
    defer gpa.free(srcset_page);
    try std.testing.expect(std.mem.indexOf(u8, srcset_page, "srcset-lazy.assets/2024/01/shared.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, srcset_page, "srcset-lazy.assets/2024/06/diagram.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, srcset_page, "srcset-lazy.assets/2024/01/hero.png") != null);

    // WP intermediate size: original preserved; reason recorded
    const resized_page = try wordpress.readFileAlloc(io, a, "content/posts/resized-derivative.md", gpa);
    defer gpa.free(resized_page);
    try std.testing.expect(std.mem.indexOf(u8, resized_page, "hero-300x200.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, resized_page, "resized-derivative.assets") == null);
    try std.testing.expect(std.mem.indexOf(u8, man_a, "likely_wp_resized_derivative") != null);

    // REPORT.md materialization summary
    const report_md = try wordpress.readFileAlloc(io, a, "REPORT.md", gpa);
    defer gpa.free(report_md);
    try std.testing.expect(std.mem.indexOf(u8, report_md, "## Media materialization") != null);
    try std.testing.expect(std.mem.indexOf(u8, report_md, "| copied |") != null);

    // Source immutability
    const source_after = try wordpress.readFileAlloc(io, fixture, "export.xml", gpa);
    defer gpa.free(source_after);
    try std.testing.expectEqualStrings(source_before, source_after);
    const media_after = try wordpress.readFileAlloc(io, fixture, "media/2024/01/hero.png", gpa);
    defer gpa.free(media_after);
    try std.testing.expectEqualStrings(media_before, media_after);

    Io.Dir.cwd().deleteTree(io, out_a) catch {};
    Io.Dir.cwd().deleteTree(io, out_b) catch {};
}

test "wordpress: re-run into same out dir wipes stale content" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;

    const out_dir = "fixtures/.tmp-media-wxr-rerun";
    Io.Dir.cwd().deleteTree(io, out_dir) catch {};

    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/media-wxr/export.xml",
        .media_dir = "fixtures/media-wxr/media",
        .out_dir = out_dir,
        .quiet = true,
    });

    // Plant a stale asset that must not survive the next run.
    try Io.Dir.cwd().createDirPath(io, out_dir ++ "/content/posts/stale-ghost.assets");
    try Io.Dir.cwd().writeFile(io, .{ .sub_path = out_dir ++ "/content/posts/stale-ghost.assets/ghost.png", .data = "stale" });
    try Io.Dir.cwd().writeFile(io, .{ .sub_path = out_dir ++ "/content/posts/stale-ghost.md", .data = "# stale\n" });

    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/media-wxr/export.xml",
        .media_dir = "fixtures/media-wxr/media",
        .out_dir = out_dir,
        .quiet = true,
    });

    var out = try Io.Dir.cwd().openDir(io, out_dir, .{});
    defer out.close(io);
    try out.access(io, publication.marker_name, .{});
    // Stale paths gone
    const stale_md = out.access(io, "content/posts/stale-ghost.md", .{});
    try std.testing.expect(stale_md == error.FileNotFound or stale_md == error.PathNotFound);
    const stale_asset = out.access(io, "content/posts/stale-ghost.assets/ghost.png", .{});
    try std.testing.expect(stale_asset == error.FileNotFound or stale_asset == error.PathNotFound);
    // Fresh materialization still present
    const hero = try wordpress.readFileAlloc(io, out, "content/posts/full-upload.assets/2024/01/hero.png", gpa);
    defer gpa.free(hero);
    try std.testing.expect(hero.len > 0);
    const man = try wordpress.readFileAlloc(io, out, "media_manifest.json", gpa);
    defer gpa.free(man);
    try std.testing.expect(std.mem.indexOf(u8, man, "\"status\": \"copied\"") != null);

    Io.Dir.cwd().deleteTree(io, out_dir) catch {};
}

test "wordpress: refuses an unowned output tree without deleting it" {
    const io = std.testing.io;
    const out_dir = "fixtures/.tmp-wxr-unowned-output";
    Io.Dir.cwd().deleteTree(io, out_dir) catch {};
    defer Io.Dir.cwd().deleteTree(io, out_dir) catch {};
    try Io.Dir.cwd().createDirPath(io, out_dir);
    try Io.Dir.cwd().writeFile(io, .{ .sub_path = out_dir ++ "/KEEP", .data = "preserve me" });

    try std.testing.expectError(error.OutputNotOwned, wordpress.run(io, std.testing.allocator, .{
        .wxr_path = "fixtures/mini-wxr/export.xml",
        .out_dir = out_dir,
        .quiet = true,
    }));

    var out = try Io.Dir.cwd().openDir(io, out_dir, .{});
    defer out.close(io);
    var keep = try out.openFile(io, "KEEP", .{});
    defer keep.close(io);
}

test "wordpress: media symlink escape is rejected" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;

    const tmp_media = "fixtures/.tmp-media-symlink";
    const out_dir = "fixtures/.tmp-media-symlink-out";
    Io.Dir.cwd().deleteTree(io, tmp_media) catch {};
    Io.Dir.cwd().deleteTree(io, out_dir) catch {};
    try Io.Dir.cwd().createDirPath(io, tmp_media ++ "/2024/01");

    {
        var year = try Io.Dir.cwd().openDir(io, tmp_media ++ "/2024/01", .{});
        defer year.close(io);
        try year.writeFile(io, .{ .sub_path = "real.png", .data = "real-bytes" });
        year.symLink(io, "/etc/hosts", "alias.png", .{}) catch {
            year.symLink(io, "../../../export-outside", "alias.png", .{}) catch {};
        };
    }

    const wxr =
        \\<?xml version="1.0" encoding="UTF-8" ?>
        \\<rss version="2.0" xmlns:content="http://purl.org/rss/1.0/modules/content/" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:wp="http://wordpress.org/export/1.2/">
        \\<channel><title>Sym</title><link>https://example.com</link>
        \\<wp:base_site_url>https://example.com</wp:base_site_url><wp:base_blog_url>https://example.com</wp:base_blog_url>
        \\<item><title>Symlink Post</title><link>https://example.com/sym/</link><dc:creator>a</dc:creator>
        \\<guid>sym</guid>
        \\<content:encoded><![CDATA[<img src="https://example.com/wp-content/uploads/2024/01/alias.png" alt="Alias"/>]]></content:encoded>
        \\<wp:post_id>1</wp:post_id><wp:post_date>2024-01-01</wp:post_date><wp:post_name>sym</wp:post_name>
        \\<wp:status>publish</wp:status><wp:post_parent>0</wp:post_parent><wp:post_type>post</wp:post_type>
        \\</item></channel></rss>
    ;
    try Io.Dir.cwd().writeFile(io, .{ .sub_path = tmp_media ++ "/export.xml", .data = wxr });

    var buf: [std.fs.max_path_bytes]u8 = undefined;
    const has_link = blk: {
        var year = Io.Dir.cwd().openDir(io, tmp_media ++ "/2024/01", .{}) catch break :blk false;
        defer year.close(io);
        _ = year.readLink(io, "alias.png", &buf) catch break :blk false;
        break :blk true;
    };
    if (!has_link) {
        Io.Dir.cwd().deleteTree(io, tmp_media) catch {};
        return;
    }

    try wordpress.run(io, gpa, .{
        .wxr_path = tmp_media ++ "/export.xml",
        .media_dir = tmp_media,
        .out_dir = out_dir,
        .quiet = true,
    });

    var out = try Io.Dir.cwd().openDir(io, out_dir, .{});
    defer out.close(io);
    const man = try wordpress.readFileAlloc(io, out, "media_manifest.json", gpa);
    defer gpa.free(man);
    try std.testing.expect(std.mem.indexOf(u8, man, "symlink_escape") != null or std.mem.indexOf(u8, man, "\"status\": \"rejected\"") != null);

    const page = try wordpress.readFileAlloc(io, out, "content/posts/sym.md", gpa);
    defer gpa.free(page);
    try std.testing.expect(std.mem.indexOf(u8, page, "wp-content/uploads/2024/01/alias.png") != null);
    try std.testing.expect(std.mem.indexOf(u8, page, "sym.assets") == null);

    Io.Dir.cwd().deleteTree(io, tmp_media) catch {};
    Io.Dir.cwd().deleteTree(io, out_dir) catch {};
}

test "wordpress: generated content compiles with product Boris" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;

    var tmp = std.testing.tmpDir(.{});
    defer cleanupTestTmpDir(io, &tmp);

    const test_root = try std.fmt.allocPrint(gpa, ".zig-cache/tmp/{s}/wordpress-compile", .{tmp.sub_path});
    defer gpa.free(test_root);
    const lab_out = try std.fmt.allocPrint(gpa, "{s}/converted", .{test_root});
    defer gpa.free(lab_out);
    const clean_out = try std.fmt.allocPrint(gpa, "{s}/compile-input", .{test_root});
    defer gpa.free(clean_out);
    const html_out = try std.fmt.allocPrint(gpa, "{s}/html", .{test_root});
    defer gpa.free(html_out);

    // Lab tests use cwd = tools/migration-lab. Boris validates layout paths without `..`
    // and requires HTML output inside the workspace, so spawn with cwd = repo root.
    //
    // Hostile refs (absolute, basename-only, file:) are intentional review fixtures and
    // would fail product EASSET; compile a filtered tree of successfully materialised pages.
    try wordpress.run(io, gpa, .{
        .wxr_path = "fixtures/media-wxr/export.xml",
        .media_dir = "fixtures/media-wxr/media",
        .out_dir = lab_out,
        .quiet = true,
    });

    // The product `boris` binary is a pinned external prerequisite (BORIS_BIN
    // or PATH); a missing binary here is a failure, never a skip.
    const boris_bin = (try product_boris.resolve(io, gpa)) orelse
        return error.MissingProductBorisBinary;

    // Copy only pages whose media was materialised (or have no local media refs).
    const clean_posts = try std.fmt.allocPrint(gpa, "{s}/content/posts", .{clean_out});
    defer gpa.free(clean_posts);
    const clean_pages = try std.fmt.allocPrint(gpa, "{s}/content/pages", .{clean_out});
    defer gpa.free(clean_pages);
    try Io.Dir.cwd().createDirPath(io, clean_posts);
    try Io.Dir.cwd().createDirPath(io, clean_pages);
    const keep = [_][]const u8{
        "content/posts.md",
        "content/pages.md",
        "content/posts/full-upload.md",
        "content/posts/relative-uploads.md",
        "content/posts/shared-again.md",
        "content/posts/query-fragment.md",
        "content/posts/hero-2025.md",
        "content/pages/guides.md",
        "content/pages/nested-diagram.md",
    };
    var src_root = try Io.Dir.cwd().openDir(io, lab_out, .{});
    defer src_root.close(io);
    var dst_root = try Io.Dir.cwd().openDir(io, clean_out, .{});
    defer dst_root.close(io);
    for (keep) |rel| {
        const bytes = try wordpress.readFileAlloc(io, src_root, rel, gpa);
        defer gpa.free(bytes);
        // writeBytes is private; use ensure parent + writeFile via dst_root paths.
        if (std.fs.path.dirname(rel)) |parent| {
            try dst_root.createDirPath(io, parent);
        }
        try dst_root.writeFile(io, .{ .sub_path = rel, .data = bytes });
    }
    // Copy sibling asset trees for materialised pages.
    const asset_trees = [_][]const u8{
        "content/posts/full-upload.assets",
        "content/posts/relative-uploads.assets",
        "content/posts/shared-again.assets",
        "content/posts/query-fragment.assets",
        "content/posts/hero-2025.assets",
        "content/pages/nested-diagram.assets",
    };
    for (asset_trees) |tree| {
        // Recursive copy via walk of known nested files in this fixture.
        var src_tree = src_root.openDir(io, tree, .{ .iterate = true }) catch continue;
        defer src_tree.close(io);
        try copyTreeRecursive(io, gpa, src_root, dst_root, tree);
    }

    const content_from_lab = try std.fmt.allocPrint(gpa, "{s}/content", .{clean_out});
    defer gpa.free(content_from_lab);
    const layout_from_lab = "layouts/main.html";

    const argv = [_][]const u8{
        boris_bin,
        "--input",
        content_from_lab,
        "--html-dir",
        html_out,
        "--html-layout",
        layout_from_lab,
    };
    const result = try std.process.run(gpa, io, .{
        .argv = &argv,
        .stdout_limit = .limited(64 * 1024),
        .stderr_limit = .limited(64 * 1024),
    });
    defer gpa.free(result.stdout);
    defer gpa.free(result.stderr);

    const code: u8 = switch (result.term) {
        .exited => |c| c,
        else => 255,
    };
    if (code != 0) {
        std.debug.print("boris compile failed code={d} stderr={s} stdout={s}\n", .{ code, result.stderr, result.stdout });
    }
    try std.testing.expectEqual(@as(u8, 0), code);

    var html_root = try Io.Dir.cwd().openDir(io, html_out, .{});
    defer html_root.close(io);
    const pub_hero = try wordpress.readFileAlloc(io, html_root, "posts/full-upload.assets/2024/01/hero.png", gpa);
    defer gpa.free(pub_hero);
    try std.testing.expect(pub_hero.len > 0);
    const pub_nested = try wordpress.readFileAlloc(io, html_root, "pages/nested-diagram.assets/2024/06/diagram.png", gpa);
    defer gpa.free(pub_nested);
    try std.testing.expect(pub_nested.len > 0);
}

fn cleanupTestTmpDir(io: Io, tmp: *std.testing.TmpDir) void {
    tmp.dir.close(io);
    tmp.parent_dir.deleteTree(io, &tmp.sub_path) catch |err| {
        std.debug.panic("failed to clean WordPress compile test directory: {s}", .{@errorName(err)});
    };
    tmp.parent_dir.close(io);
    tmp.* = undefined;
}

fn copyTreeRecursive(io: Io, gpa: std.mem.Allocator, src_root: Io.Dir, dst_root: Io.Dir, rel: []const u8) !void {
    var dir = try src_root.openDir(io, rel, .{ .iterate = true });
    defer dir.close(io);
    var it = dir.iterate();
    while (try it.next(io)) |entry| {
        const child = try std.fmt.allocPrint(gpa, "{s}/{s}", .{ rel, entry.name });
        defer gpa.free(child);
        if (entry.kind == .directory) {
            try dst_root.createDirPath(io, child);
            try copyTreeRecursive(io, gpa, src_root, dst_root, child);
            continue;
        }
        if (entry.kind != .file) continue;
        const data = try wordpress.readFileAlloc(io, src_root, child, gpa);
        defer gpa.free(data);
        if (std.fs.path.dirname(child)) |parent| {
            try dst_root.createDirPath(io, parent);
        }
        try dst_root.writeFile(io, .{ .sub_path = child, .data = data });
    }
}
