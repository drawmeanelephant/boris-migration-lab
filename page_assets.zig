//! Shared page-local media planning and copying for migration emitters.
//!
//! A planned copy always lands below the referencing page's sibling
//! `<stem>.assets/` tree. Planners are page-scoped: a shared source asset is
//! planned once per referencing page, which makes duplication explicit and
//! keeps every adopted `content/` tree self-contained.

const std = @import("std");
const Io = std.Io;
const asset_filename = @import("asset_filename.zig");

pub const AssetCopy = struct {
    source_path: []const u8,
    page_output_path: []const u8,
    within: []const u8,
    /// Out-relative destination, including `content/`.
    output_path: []const u8,
    /// Page-sibling reference emitted into Markdown/HTML (`<stem>.assets/…`).
    reference: []const u8,
    copied: bool = false,
    status: []const u8 = "planned",
    reason: []const u8 = "",
};

pub fn pageStemFromOutput(output_path: []const u8) []const u8 {
    const base = std.fs.path.basename(output_path);
    if (std.mem.endsWith(u8, base, ".md")) return base[0 .. base.len - 3];
    return base;
}

pub fn pageAssetRoot(allocator: std.mem.Allocator, output_path: []const u8) ![]u8 {
    if (std.mem.endsWith(u8, output_path, ".md")) {
        return try std.fmt.allocPrint(allocator, "{s}.assets", .{output_path[0 .. output_path.len - 3]});
    }
    return try std.fmt.allocPrint(allocator, "{s}.assets", .{output_path});
}

fn isDirPrefix(dir: []const u8, path: []const u8) bool {
    return path.len > dir.len and path[dir.len] == '/' and std.ascii.startsWithIgnoreCase(path, dir);
}

fn flattened(allocator: std.mem.Allocator, path: []const u8) ![]u8 {
    const out = try allocator.dupe(u8, path);
    for (out) |*c| {
        if (c.* == '/') c.* = '-';
    }
    return out;
}

fn suffixedWithin(allocator: std.mem.Allocator, base: []const u8, n: usize) ![]u8 {
    const dot = std.mem.lastIndexOfScalar(u8, base, '.');
    const slash = std.mem.lastIndexOfScalar(u8, base, '/');
    if (dot != null and (slash == null or dot.? > slash.?)) {
        return try std.fmt.allocPrint(allocator, "{s}-{d}{s}", .{ base[0..dot.?], n, base[dot.?..] });
    }
    return try std.fmt.allocPrint(allocator, "{s}-{d}", .{ base, n });
}

pub const Planner = struct {
    allocator: std.mem.Allocator,
    page_output_path: []const u8,
    stem: []const u8,
    asset_root: []const u8,
    copies: std.ArrayList(AssetCopy) = .empty,

    pub fn init(allocator: std.mem.Allocator, page_output_path: []const u8) !Planner {
        return .{
            .allocator = allocator,
            .page_output_path = page_output_path,
            .stem = pageStemFromOutput(page_output_path),
            .asset_root = try pageAssetRoot(allocator, page_output_path),
        };
    }

    /// Return the page-local reference for `source_path`, copying its bytes
    /// once for this page. `within_seed` is the stable source-relative path
    /// used to shape the within-tree name; it may differ from `source_path`
    /// when an importer strips source-format ids first. A second reference to
    /// the same source reuses the first copy. Shared sources are deliberately
    /// copied again by each referencing page's planner.
    pub fn referenceAndCopy(
        self: *Planner,
        io: Io,
        source_root: Io.Dir,
        out_root: Io.Dir,
        source_path: []const u8,
        within_seed: []const u8,
    ) !?[]const u8 {
        for (self.copies.items) |copy| {
            if (std.mem.eql(u8, copy.source_path, source_path)) {
                return if (copy.copied) copy.reference else null;
            }
        }

        const a = self.allocator;
        const base_within = try asset_filename.sanitizeWithinTree(a, within_seed);
        var within: []const u8 = base_within;
        var n: usize = 2;
        var collided = false;
        while (true) {
            var taken = false;
            var dir_clash = false;
            for (self.copies.items) |copy| {
                if (std.ascii.eqlIgnoreCase(copy.within, within)) taken = true;
                if (isDirPrefix(copy.within, within) or isDirPrefix(within, copy.within)) dir_clash = true;
            }
            if (!taken and !dir_clash) break;
            collided = true;
            if (dir_clash and std.mem.indexOfScalar(u8, within, '/') != null) {
                within = try flattened(a, within);
                continue;
            }
            within = try suffixedWithin(a, base_within, n);
            n += 1;
        }

        const output_path = try std.fmt.allocPrint(a, "{s}/{s}", .{ self.asset_root, within });
        const reference = try std.fmt.allocPrint(a, "{s}.assets/{s}", .{ self.stem, within });
        try self.copies.append(a, .{
            .source_path = source_path,
            .page_output_path = self.page_output_path,
            .within = within,
            .output_path = output_path,
            .reference = reference,
            .reason = if (collided) "asset_name_collision" else "",
        });
        const idx = self.copies.items.len - 1;

        copyFileRel(io, source_root, source_path, out_root, output_path) catch |err| {
            if (err == error.OutOfMemory) return err;
            const copy = &self.copies.items[idx];
            copy.copied = false;
            copy.status = if (err == error.SymlinkRejected)
                "symlink_rejected"
            else if (err == error.UnsafePathRejected)
                "unsafe_path_rejected"
            else if (err == error.DestinationCollision)
                "destination_collision"
            else
                "copy_failed";
            if (copy.reason.len == 0) copy.reason = copy.status;
            return null;
        };
        const copy = &self.copies.items[idx];
        copy.copied = true;
        copy.status = "copied";
        return reference;
    }
};

pub fn isUnsafeRelativePath(path: []const u8) bool {
    if (path.len == 0) return true;
    if (path[0] == '/' or path[0] == '\\') return true;
    if (path.len >= 2 and path[1] == ':') return true;
    if (std.mem.indexOfScalar(u8, path, '\\') != null) return true;
    if (std.mem.indexOfScalar(u8, path, 0) != null) return true;
    var it = std.mem.splitScalar(u8, path, '/');
    while (it.next()) |segment| {
        if (segment.len == 0 or std.mem.eql(u8, segment, ".") or std.mem.eql(u8, segment, "..")) return true;
    }
    return false;
}

pub fn hasSymlinkComponent(io: Io, root: Io.Dir, rel: []const u8) bool {
    var checked: std.ArrayList(u8) = .empty;
    defer checked.deinit(std.heap.page_allocator);
    var parts = std.mem.splitScalar(u8, rel, '/');
    while (parts.next()) |part| {
        if (part.len == 0) continue;
        if (checked.items.len > 0) checked.append(std.heap.page_allocator, '/') catch return true;
        checked.appendSlice(std.heap.page_allocator, part) catch return true;
        var target: [std.fs.max_path_bytes]u8 = undefined;
        _ = root.readLink(io, checked.items, &target) catch continue;
        return true;
    }
    return false;
}

fn readFileAlloc(io: Io, dir: Io.Dir, path: []const u8, allocator: std.mem.Allocator) ![]u8 {
    var file = try dir.openFile(io, path, .{});
    defer file.close(io);
    var reader = file.reader(io, &.{});
    return try reader.interface.allocRemaining(allocator, .unlimited);
}

fn ensureParent(io: Io, root: Io.Dir, rel_path: []const u8) !void {
    if (std.fs.path.dirname(rel_path)) |parent| {
        if (parent.len > 0) try root.createDirPath(io, parent);
    }
}

fn writeBytes(io: Io, root: Io.Dir, rel_path: []const u8, data: []const u8) !void {
    try ensureParent(io, root, rel_path);
    try root.writeFile(io, .{ .sub_path = rel_path, .data = data });
}

/// Copy bytes unchanged, refusing source/destination symlink components,
/// traversal-shaped paths, and silent overwrite of different bytes. Re-copying
/// identical bytes is idempotent because some emitters write into a reusable
/// report directory rather than a fresh stage.
pub fn copyFileRel(io: Io, src_root: Io.Dir, src_rel: []const u8, dst_root: Io.Dir, dst_rel: []const u8) !void {
    if (isUnsafeRelativePath(src_rel) or isUnsafeRelativePath(dst_rel)) return error.UnsafePathRejected;
    if (hasSymlinkComponent(io, src_root, src_rel)) return error.SymlinkRejected;
    if (hasSymlinkComponent(io, dst_root, dst_rel)) return error.SymlinkRejected;

    const data = try readFileAlloc(io, src_root, src_rel, std.heap.page_allocator);
    defer std.heap.page_allocator.free(data);
    if (dst_root.access(io, dst_rel, .{})) |_| {
        const existing = try readFileAlloc(io, dst_root, dst_rel, std.heap.page_allocator);
        defer std.heap.page_allocator.free(existing);
        if (!std.mem.eql(u8, existing, data)) return error.DestinationCollision;
        return;
    } else |_| {}
    try writeBytes(io, dst_root, dst_rel, data);
}

// ---------------------------------------------------------------------------
// Local media reference scanning and safe virtual-path normalization
// ---------------------------------------------------------------------------

pub fn isTraversalShapedTarget(target: []const u8) bool {
    const t = std.mem.trim(u8, target, " \t\r\n");
    if (t.len == 0) return false;
    if (t[0] == '/' or t[0] == '\\') return true;
    if (t.len >= 2 and t[1] == ':') return true;
    if (std.mem.indexOfScalar(u8, t, '\\') != null) return true;
    var it = std.mem.splitScalar(u8, t, '/');
    while (it.next()) |segment| {
        if (std.mem.eql(u8, segment, "..")) return true;
    }
    return false;
}

/// Normalize `target` against an in-root base directory. Internal `..`
/// segments are resolved lexically; popping above the source root, absolute
/// paths, drive prefixes, NULs, and Windows separators are rejected. The
/// result never contains `.`/`..` segments and is safe to compare with
/// inventory-relative source paths.
pub fn normalizeInRoot(allocator: std.mem.Allocator, base_dir: []const u8, target: []const u8) ![]u8 {
    const t = std.mem.trim(u8, target, " \t\r\n");
    if (t.len == 0) return error.EmptyPath;
    if (t[0] == '/' or t[0] == '\\') return error.UnsafePath;
    if (t.len >= 2 and t[1] == ':') return error.UnsafePath;
    if (std.mem.indexOfScalar(u8, t, '\\') != null) return error.UnsafePath;
    if (std.mem.indexOfScalar(u8, t, 0) != null) return error.UnsafePath;

    var segments: std.ArrayList([]const u8) = .empty;
    defer segments.deinit(allocator);

    var base_it = std.mem.splitScalar(u8, base_dir, '/');
    while (base_it.next()) |segment| {
        if (segment.len == 0 or std.mem.eql(u8, segment, ".")) continue;
        if (std.mem.eql(u8, segment, "..")) return error.UnsafePath;
        try segments.append(allocator, segment);
    }

    var it = std.mem.splitScalar(u8, t, '/');
    while (it.next()) |segment| {
        if (segment.len == 0 or std.mem.eql(u8, segment, ".")) continue;
        if (std.mem.eql(u8, segment, "..")) {
            if (segments.items.len == 0) return error.EscapesRoot;
            _ = segments.pop();
            continue;
        }
        try segments.append(allocator, segment);
    }
    if (segments.items.len == 0) return error.EmptyPath;

    var len: usize = 0;
    for (segments.items) |segment| len += segment.len;
    len += segments.items.len - 1;
    const out = try allocator.alloc(u8, len);
    var pos: usize = 0;
    for (segments.items, 0..) |segment, i| {
        if (i > 0) {
            out[pos] = '/';
            pos += 1;
        }
        @memcpy(out[pos .. pos + segment.len], segment);
        pos += segment.len;
    }
    return out;
}

fn hexVal(c: u8) u8 {
    if (c >= '0' and c <= '9') return c - '0';
    if (c >= 'a' and c <= 'f') return c - 'a' + 10;
    if (c >= 'A' and c <= 'F') return c - 'A' + 10;
    return 0;
}

pub fn percentDecodeAlloc(allocator: std.mem.Allocator, s: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(allocator);
    var i: usize = 0;
    while (i < s.len) {
        if (s[i] == '%' and i + 2 < s.len) {
            const hi = hexVal(s[i + 1]);
            const lo = hexVal(s[i + 2]);
            try out.append(allocator, (hi << 4) | lo);
            i += 3;
        } else if (s[i] == '+') {
            try out.append(allocator, ' ');
            i += 1;
        } else {
            try out.append(allocator, s[i]);
            i += 1;
        }
    }
    return try out.toOwnedSlice(allocator);
}

pub const LocalMediaHitKind = enum {
    markdown_inline_image,
    markdown_reference_definition,
    html_img,
};

pub const LocalMediaHit = struct {
    kind: LocalMediaHitKind,
    /// Full construct used as report evidence.
    start: usize,
    end: usize,
    /// Exact byte span containing only the local target. Rewriting replaces
    /// this span and preserves the surrounding Markdown/HTML form.
    target_start: usize,
    target_end: usize,
    target: []const u8,
    in_fence: bool,
};

fn scanFenceMap(body: []const u8, allocator: std.mem.Allocator) ![]bool {
    const map = try allocator.alloc(bool, body.len);
    @memset(map, false);
    var i: usize = 0;
    var in_fence = false;
    while (i < body.len) {
        if (i + 2 < body.len and body[i] == '`' and body[i + 1] == '`' and body[i + 2] == '`') {
            in_fence = !in_fence;
            map[i] = in_fence;
            map[i + 1] = in_fence;
            map[i + 2] = in_fence;
            i += 3;
            continue;
        }
        map[i] = in_fence;
        i += 1;
    }
    return map;
}

fn normalizeReferenceLabel(allocator: std.mem.Allocator, label: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(allocator);
    var in_space = true;
    for (std.mem.trim(u8, label, " \t\r\n")) |c| {
        if (c == ' ' or c == '\t' or c == '\r' or c == '\n') {
            if (!in_space) try out.append(allocator, ' ');
            in_space = true;
        } else {
            try out.append(allocator, std.ascii.toLower(c));
            in_space = false;
        }
    }
    return try out.toOwnedSlice(allocator);
}

fn scanMarkdownInlineImages(allocator: std.mem.Allocator, body: []const u8, fence: []const bool, hits: *std.ArrayList(LocalMediaHit)) !void {
    var i: usize = 0;
    while (i + 1 < body.len) {
        if (body[i] != '!' or body[i + 1] != '[') {
            i += 1;
            continue;
        }
        const start = i;
        var j = i + 2;
        var depth: usize = 1;
        while (j < body.len) : (j += 1) {
            if (body[j] == '\n') break;
            if (body[j] == '[') depth += 1;
            if (body[j] == ']') {
                depth -= 1;
                if (depth == 0) break;
            }
        }
        if (j >= body.len or body[j] != ']' or j + 1 >= body.len or body[j + 1] != '(') {
            i = start + 2;
            continue;
        }
        const url_open = j + 2;
        var k = url_open;
        while (k < body.len and body[k] != ')' and body[k] != '\n') : (k += 1) {}
        if (k >= body.len or body[k] != ')') {
            i = url_open;
            continue;
        }
        var ts = url_open;
        var te = k;
        while (ts < te and (body[ts] == ' ' or body[ts] == '\t')) ts += 1;
        while (te > ts and (body[te - 1] == ' ' or body[te - 1] == '\t')) te -= 1;
        if (ts < te and body[ts] == '<') {
            const close = std.mem.indexOfScalarPos(u8, body, ts + 1, '>') orelse {
                i = k + 1;
                continue;
            };
            if (close > te) {
                i = k + 1;
                continue;
            }
            ts += 1;
            te = close;
        } else {
            var end = ts;
            while (end < te and body[end] != ' ' and body[end] != '\t') end += 1;
            te = end;
        }
        if (te > ts) {
            try hits.append(allocator, .{
                .kind = .markdown_inline_image,
                .start = start,
                .end = k + 1,
                .target_start = ts,
                .target_end = te,
                .target = body[ts..te],
                .in_fence = fence[start],
            });
        }
        i = k + 1;
    }
}

fn scanMarkdownReferenceDefinitions(allocator: std.mem.Allocator, body: []const u8, fence: []const bool, hits: *std.ArrayList(LocalMediaHit)) !void {
    var used_labels = std.StringHashMapUnmanaged(void){};
    defer used_labels.deinit(allocator);

    // Collect labels actually used by reference-style images. Definitions for
    // ordinary reference links are not media references and must not create
    // misleading media evidence.
    var i: usize = 0;
    while (i + 1 < body.len) {
        if (body[i] != '!' or body[i + 1] != '[') {
            i += 1;
            continue;
        }
        var alt_end = i + 2;
        while (alt_end < body.len and body[alt_end] != ']' and body[alt_end] != '\n') alt_end += 1;
        if (alt_end >= body.len or body[alt_end] != ']') {
            i += 2;
            continue;
        }
        var label: []const u8 = "";
        var consumed_end = alt_end + 1;
        if (consumed_end < body.len and body[consumed_end] == '[') {
            const label_open = consumed_end + 1;
            var label_end = label_open;
            while (label_end < body.len and body[label_end] != ']' and body[label_end] != '\n') label_end += 1;
            if (label_end < body.len and body[label_end] == ']') {
                label = body[label_open..label_end];
                consumed_end = label_end + 1;
            }
        }
        var is_reference_usage = consumed_end > alt_end + 1;
        if (!is_reference_usage and (consumed_end >= body.len or body[consumed_end] != '(')) {
            // Shortcut reference image: ![hero]. Inline images are excluded by
            // the immediately following target parenthesis.
            label = body[i + 2 .. alt_end];
            is_reference_usage = label.len > 0;
        }
        if (is_reference_usage) {
            if (label.len == 0) label = body[i + 2 .. alt_end];
            const normalized = try normalizeReferenceLabel(allocator, label);
            if (normalized.len > 0) try used_labels.put(allocator, normalized, {});
        }
        i = consumed_end;
    }
    if (used_labels.count() == 0) return;

    var line_start: usize = 0;
    while (line_start < body.len) {
        var line_end = line_start;
        while (line_end < body.len and body[line_end] != '\n') line_end += 1;
        const raw_end = if (line_end < body.len) line_end + 1 else line_end;
        defer line_start = raw_end;
        if (fence[line_start]) continue;

        var pos = line_start;
        var indent: usize = 0;
        while (pos < line_end and body[pos] == ' ' and indent < 4) {
            pos += 1;
            indent += 1;
        }
        if (indent > 3 or pos >= line_end or body[pos] != '[') continue;
        const label_close = std.mem.indexOfScalarPos(u8, body, pos + 1, ']') orelse continue;
        if (label_close >= line_end or label_close + 1 >= line_end or body[label_close + 1] != ':') continue;
        const normalized = try normalizeReferenceLabel(allocator, body[pos + 1 .. label_close]);
        if (!used_labels.contains(normalized)) continue;

        var ts = label_close + 2;
        while (ts < line_end and (body[ts] == ' ' or body[ts] == '\t')) ts += 1;
        var te = line_end;
        while (te > ts and (body[te - 1] == ' ' or body[te - 1] == '\t' or body[te - 1] == '\r')) te -= 1;
        if (ts >= te) continue;
        if (body[ts] == '<') {
            const close = std.mem.indexOfScalarPos(u8, body, ts + 1, '>') orelse continue;
            if (close > te) continue;
            ts += 1;
            te = close;
        } else {
            var end = ts;
            while (end < te and body[end] != ' ' and body[end] != '\t') end += 1;
            te = end;
        }
        if (te <= ts) continue;
        try hits.append(allocator, .{
            .kind = .markdown_reference_definition,
            .start = line_start,
            .end = raw_end,
            .target_start = ts,
            .target_end = te,
            .target = body[ts..te],
            .in_fence = false,
        });
    }
}

fn asciiEqIgnoreCase(a: []const u8, b: []const u8) bool {
    return std.ascii.eqlIgnoreCase(a, b);
}

fn scanHtmlImages(allocator: std.mem.Allocator, body: []const u8, fence: []const bool, hits: *std.ArrayList(LocalMediaHit)) !void {
    var i: usize = 0;
    while (i + 4 < body.len) {
        if (body[i] != '<' or !std.ascii.eqlIgnoreCase(body[i + 1 .. i + 4], "img")) {
            i += 1;
            continue;
        }
        const start = i;
        var tag_end = i + 4;
        var quote: u8 = 0;
        while (tag_end < body.len) : (tag_end += 1) {
            const c = body[tag_end];
            if (quote != 0) {
                if (c == quote) quote = 0;
            } else if (c == '"' or c == '\'') {
                quote = c;
            } else if (c == '>') {
                break;
            }
        }
        if (tag_end >= body.len) break;
        const end = tag_end + 1;

        var pos = i + 4;
        var found = false;
        var ts: usize = 0;
        var te: usize = 0;
        while (pos < tag_end) {
            while (pos < tag_end and (body[pos] == ' ' or body[pos] == '\t' or body[pos] == '\r' or body[pos] == '\n' or body[pos] == '/')) pos += 1;
            const name_start = pos;
            while (pos < tag_end and body[pos] != ' ' and body[pos] != '\t' and body[pos] != '\r' and body[pos] != '\n' and body[pos] != '=' and body[pos] != '/') pos += 1;
            const name = body[name_start..pos];
            while (pos < tag_end and (body[pos] == ' ' or body[pos] == '\t' or body[pos] == '\r' or body[pos] == '\n')) pos += 1;
            if (pos >= tag_end or body[pos] != '=') continue;
            pos += 1;
            while (pos < tag_end and (body[pos] == ' ' or body[pos] == '\t' or body[pos] == '\r' or body[pos] == '\n')) pos += 1;
            if (pos >= tag_end) break;
            if (body[pos] == '"' or body[pos] == '\'') {
                const q = body[pos];
                pos += 1;
                ts = pos;
                while (pos < tag_end and body[pos] != q) pos += 1;
                te = pos;
                if (pos < tag_end) pos += 1;
            } else {
                ts = pos;
                while (pos < tag_end and body[pos] != ' ' and body[pos] != '\t' and body[pos] != '\r' and body[pos] != '\n') pos += 1;
                te = pos;
            }
            if (asciiEqIgnoreCase(name, "src") and te > ts) {
                found = true;
                break;
            }
        }
        if (found) {
            try hits.append(allocator, .{
                .kind = .html_img,
                .start = start,
                .end = end,
                .target_start = ts,
                .target_end = te,
                .target = body[ts..te],
                .in_fence = fence[start],
            });
        }
        i = end;
    }
}

/// Scan common local-media reference forms. Inline Markdown images are
/// optional because Notion already has a legacy inline scanner; reference
/// definitions are emitted only when a reference-style image uses their label.
pub fn scanLocalMediaReferences(allocator: std.mem.Allocator, body: []const u8, include_inline_images: bool) ![]LocalMediaHit {
    const fence = try scanFenceMap(body, allocator);
    defer allocator.free(fence);
    var hits: std.ArrayList(LocalMediaHit) = .empty;
    errdefer hits.deinit(allocator);
    if (include_inline_images) try scanMarkdownInlineImages(allocator, body, fence, &hits);
    try scanMarkdownReferenceDefinitions(allocator, body, fence, &hits);
    try scanHtmlImages(allocator, body, fence, &hits);
    std.mem.sort(LocalMediaHit, hits.items, {}, struct {
        fn less(_: void, a: LocalMediaHit, b: LocalMediaHit) bool {
            return a.start < b.start;
        }
    }.less);
    return try hits.toOwnedSlice(allocator);
}

test "planner duplicates shared sources only within one page and sanitizes paths" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const io = std.testing.io;
    try tmp.dir.writeFile(io, .{ .sub_path = "source.bin", .data = "bytes" });

    var planner = try Planner.init(a, "content/docs/page.md");
    defer planner.copies.deinit(a);
    const ref1 = (try planner.referenceAndCopy(io, tmp.dir, tmp.dir, "source.bin", "My Assets/source.bin")).?;
    const ref2 = try planner.referenceAndCopy(io, tmp.dir, tmp.dir, "source.bin", "My Assets/source.bin");
    try std.testing.expectEqualStrings(ref1, ref2.?);
    try std.testing.expectEqualStrings("page.assets/My-Assets/source.bin", ref1);
    try std.testing.expect(planner.copies.items.len == 1);
    const copied_bytes = try readFileAlloc(io, tmp.dir, "content/docs/page.assets/My-Assets/source.bin", std.testing.allocator);
    defer std.testing.allocator.free(copied_bytes);
    try std.testing.expectEqualStrings("bytes", copied_bytes);
}

test "normalizeInRoot resolves internal parent segments and refuses escapes" {
    const a = std.testing.allocator;
    const valid = try normalizeInRoot(a, "Home/Nested", "../media/pic.png");
    defer a.free(valid);
    try std.testing.expectEqualStrings("Home/media/pic.png", valid);
    const folded = try normalizeInRoot(a, "", "A/../pic.png");
    defer a.free(folded);
    try std.testing.expectEqualStrings("pic.png", folded);
    try std.testing.expectError(error.EscapesRoot, normalizeInRoot(a, "Home", "../../passwd"));
    try std.testing.expectError(error.UnsafePath, normalizeInRoot(a, "", "/etc/passwd"));
    try std.testing.expectError(error.UnsafePath, normalizeInRoot(a, "", "C:/Windows/win.ini"));
    try std.testing.expect(isTraversalShapedTarget("../media/pic.png"));
    try std.testing.expect(isTraversalShapedTarget("A/../pic.png"));
    try std.testing.expect(!isTraversalShapedTarget("A/pic.png"));
}

test "scanLocalMediaReferences finds inline, reference, and HTML image targets" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const body =
        \\![inline](assets/one.png)
        \\![ref][hero]
        \\![shortcut]
        \\<img src="assets/two.png" alt="x">
        \\[hero]: assets/three.png "title"
        \\[shortcut]: assets/four.png
        \\```markdown
        \\![fenced](assets/no.png)
        \\```
    ;
    const hits = try scanLocalMediaReferences(a, body, true);
    try std.testing.expectEqual(@as(usize, 5), hits.len);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_inline_image, hits[0].kind);
    try std.testing.expectEqualStrings("assets/one.png", hits[0].target);
    try std.testing.expectEqual(LocalMediaHitKind.html_img, hits[1].kind);
    try std.testing.expectEqualStrings("assets/two.png", hits[1].target);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_reference_definition, hits[2].kind);
    try std.testing.expectEqualStrings("assets/three.png", hits[2].target);
    try std.testing.expectEqualStrings("assets/four.png", hits[3].target);
    try std.testing.expect(hits[4].in_fence);
}
