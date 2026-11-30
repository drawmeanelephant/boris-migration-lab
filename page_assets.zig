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

    /// Return the copy record for one exact source path. Evidence must use
    /// this source-keyed lookup rather than the planner's most recent copy;
    /// A/B/A reference sequences are common in migrated pages.
    pub fn copyForSource(self: *const Planner, source_path: []const u8) ?AssetCopy {
        for (self.copies.items) |copy| {
            if (std.mem.eql(u8, copy.source_path, source_path)) return copy;
        }
        return null;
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
    // Whitespace is significant filename data by the time this helper runs;
    // syntax-level whitespace is removed by the individual scanner forms.
    const t = target;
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

fn isHexChar(c: u8) bool {
    return (c >= '0' and c <= '9') or
        (c >= 'a' and c <= 'f') or
        (c >= 'A' and c <= 'F');
}

fn hexVal(c: u8) u8 {
    if (c >= '0' and c <= '9') return c - '0';
    if (c >= 'a' and c <= 'f') return c - 'a' + 10;
    return c - 'A' + 10;
}

/// Decode a URL path segment as a path, not as HTML form data. Valid `%XX`
/// hex triplets decode; malformed or truncated percent sequences remain
/// literal. In particular `+` is a literal plus in a path and must not become
/// a space. A decoded NUL is preserved here so path validation can reject it
/// explicitly at the resolution boundary.
pub fn percentDecodeAlloc(allocator: std.mem.Allocator, s: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(allocator);
    var i: usize = 0;
    while (i < s.len) {
        if (s[i] == '%' and i + 2 < s.len and isHexChar(s[i + 1]) and isHexChar(s[i + 2])) {
            const hi = hexVal(s[i + 1]);
            const lo = hexVal(s[i + 2]);
            try out.append(allocator, (hi << 4) | lo);
            i += 3;
        } else {
            try out.append(allocator, s[i]);
            i += 1;
        }
    }
    return try out.toOwnedSlice(allocator);
}

pub const ReferenceClass = enum {
    empty,
    external_uri,
    protocol_relative_uri,
    fragment,
    unsafe_absolute,
    unsafe_drive,
    unsafe_windows_separator,
    local_path,
};

fn isAsciiAlpha(c: u8) bool {
    return (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z');
}

fn isSchemeChar(c: u8) bool {
    return isAsciiAlpha(c) or (c >= '0' and c <= '9') or c == '+' or c == '-' or c == '.';
}

fn schemeLen(target: []const u8) ?usize {
    if (target.len < 2 or !isAsciiAlpha(target[0])) return null;
    var i: usize = 1;
    while (i < target.len and isSchemeChar(target[i])) i += 1;
    if (i < target.len and target[i] == ':') return i;
    return null;
}

/// Classify the decoded user reference before any path joining or inventory
/// lookup. URI schemes are recognized generically and case-insensitively by
/// syntax rather than by an allowlist. A one-letter scheme is treated as a
/// Windows drive form: that is deliberately conservative because `x:foo` is a
/// drive-relative Windows path as well as a technically valid URI scheme, and
/// migration input must never resolve it as either a local file or fetchable
/// external URL.
pub fn classifyReferenceTarget(target: []const u8) ReferenceClass {
    const t = std.mem.trim(u8, target, " \t\r\n");
    if (t.len == 0) return .empty;
    if (t[0] == '#') return .fragment;
    if (std.mem.startsWith(u8, t, "//")) return .protocol_relative_uri;
    if (schemeLen(t)) |len| {
        if (len == 1) return .unsafe_drive;
        return .external_uri;
    }
    if (t[0] == '/') return .unsafe_absolute;
    if (std.mem.indexOfScalar(u8, t, '\\') != null) return .unsafe_windows_separator;
    return .local_path;
}

pub const InterpretedReference = struct {
    raw: []const u8,
    decoded: []const u8,
    class: ReferenceClass,
    /// Raw `?`/`#` delimiters are URI syntax. Percent-encoded `%3F`/`%23`
    /// are data instead and do not set these bits after decoding.
    has_raw_query: bool,
    has_raw_fragment: bool,
    traversal_shaped: bool,
};

/// Decode and classify a user-supplied reference once at the interpretation
/// boundary. Callers must make the safety decision before joining the target
/// to a page directory. This type deliberately keeps raw delimiter metadata
/// that percent-decoding alone would erase.
pub fn interpretReference(allocator: std.mem.Allocator, raw: []const u8) !InterpretedReference {
    const trimmed = raw;
    const decoded = try percentDecodeAlloc(allocator, trimmed);
    var class = classifyReferenceTarget(trimmed);
    if (class == .local_path) {
        // Encoded bytes are filename data rather than URI delimiters/scheme
        // syntax, but decoded absolute or Windows-separator spellings remain
        // unsafe path forms and must not be laundered through percent encoding.
        if (decoded.len > 0 and decoded[0] == '/') class = .unsafe_absolute;
        if (std.mem.indexOfScalar(u8, decoded, '\\') != null) class = .unsafe_windows_separator;
    }
    return .{
        .raw = trimmed,
        .decoded = decoded,
        .class = class,
        .has_raw_query = std.mem.indexOfScalar(u8, trimmed, '?') != null,
        .has_raw_fragment = std.mem.indexOfScalar(u8, trimmed, '#') != null,
        .traversal_shaped = isTraversalShapedTarget(decoded),
    };
}

pub const ReferenceInterpretation = union(enum) {
    /// External URIs, protocol-relative URIs, empty references, and fragments
    /// are deliberately outside the local-media inventory.
    external_or_special: InterpretedReference,
    /// Absolute, drive-prefixed, Windows-separator, or otherwise unsafe local
    /// forms. These must be refused before any page-relative join.
    unsafe_reference: InterpretedReference,
    /// Raw URI query/fragment delimiters on an otherwise local reference. The
    /// lab does not strip or invent semantics for these suffixes.
    unsupported_query_fragment: InterpretedReference,
    /// A decoded local path candidate safe to normalize against a page/source
    /// directory. Exact inventory resolution and basename policy remain
    /// emitter-specific because their source layouts differ.
    local: InterpretedReference,
};

/// Interpret a user reference into the shared boundary decision used by the
/// emitters. This is the single place where decoding, URI classification, raw
/// delimiter handling, and local/unsafe separation are combined.
pub fn interpretLocalReference(allocator: std.mem.Allocator, raw: []const u8) !ReferenceInterpretation {
    const ref = try interpretReference(allocator, raw);
    return switch (ref.class) {
        .empty, .fragment, .external_uri, .protocol_relative_uri => .{ .external_or_special = ref },
        .unsafe_absolute, .unsafe_drive, .unsafe_windows_separator => .{ .unsafe_reference = ref },
        .local_path => if (ref.has_raw_query or ref.has_raw_fragment)
            .{ .unsupported_query_fragment = ref }
        else
            .{ .local = ref },
    };
}

/// Normalize an already-decoded local reference after validating that it is
/// actually local. This helper is the only supported path from user reference
/// text to lexical inventory paths; non-local, drive-prefixed, absolute, and
/// Windows-separator forms fail before they can be joined to `base_dir`.
pub fn validateLocalReferenceTarget(decoded_target: []const u8) !void {
    // This function is called only after the raw reference has already been
    // classified. Do not classify a second time here: percent-decoded `#`/`?`
    // and encoded scheme-like bytes are filename data, not delimiters or URI
    // syntax. Decoded absolute/drive/Windows path forms remain unsafe.
    const t = decoded_target;
    if (t.len == 0) return error.EmptyPath;
    if (t[0] == '/' or t[0] == '\\') return error.UnsafePath;
    if (t.len >= 2 and ((t[0] >= 'a' and t[0] <= 'z') or (t[0] >= 'A' and t[0] <= 'Z')) and t[1] == ':') return error.UnsafePath;
    if (std.mem.indexOfScalar(u8, t, '\\') != null) return error.UnsafePath;
    if (std.mem.indexOfScalar(u8, t, 0) != null) return error.UnsafePath;
}

pub fn normalizeReferenceInRoot(allocator: std.mem.Allocator, base_dir: []const u8, decoded_target: []const u8) ![]u8 {
    // Validate before normalizeInRoot conceptually joins base_dir and target:
    // drive prefixes, absolute paths, and Windows separators are properties of
    // the user reference and must never become inert-looking path segments.
    try validateLocalReferenceTarget(decoded_target);
    return try normalizeInRoot(allocator, base_dir, decoded_target);
}

pub const MarkdownProtection = enum {
    active,
    fenced_code,
    inline_code,
    /// Container-prefixed context whose exact active/inactive semantics the
    /// conservative importer does not prove. Never copy or rewrite these hits.
    unsupported_container,
    /// Line indented as a code block. Never copy or rewrite these hits.
    indented_code,
    /// Inside an HTML comment. Never copy or rewrite these hits.
    html_comment,
    /// A later reference definition overridden by the effective first one.
    /// Never copy or rewrite these hits.
    duplicate_definition,
    /// A syntactically invalid or unsupported reference definition. Never
    /// copy or rewrite these hits.
    invalid_definition,
    unsupported_reference_title,
    unsupported_form,
};

pub const MarkdownReferenceKind = enum {
    wiki_link,
    wiki_embed,
    markdown_inline_link,
    markdown_inline_image,
    markdown_reference_definition,
    markdown_reference_usage,
    html_img,
};

/// One scanner hit. `target_start`/`target_end` delimit only the destination
/// bytes for Markdown/HTML media forms, so callers can rewrite the destination
/// without inventing a new serialization of the surrounding construct. Wiki
/// hits are rewritten as whole constructs; for them the span still identifies
/// the trimmed wiki target inside the outer brackets.
pub const MarkdownReferenceHit = struct {
    kind: MarkdownReferenceKind,
    start: usize,
    end: usize,
    target_start: usize,
    target_end: usize,
    target: []const u8,
    protection: MarkdownProtection,

    // Markdown inline link/image text.
    text: []const u8 = "",

    // Wiki-link parsed fields.
    raw_inner: []const u8 = "",
    alias: ?[]const u8 = null,
    fragment: ?[]const u8 = null,
    has_heading_or_block: bool = false,
    has_size_param: bool = false,
};

pub const MarkdownScanOptions = struct {
    include_wiki: bool = false,
    include_markdown_inline_links: bool = false,
    include_markdown_inline_images: bool = true,
    include_reference_definitions: bool = true,
    include_html_img: bool = true,
};

const FenceOpen = struct {
    char: u8,
    len: usize,
};

fn trimMarkdownSpace(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r\n");
}

fn fenceIndent(line: []const u8) ?usize {
    var pos: usize = 0;
    while (pos < line.len and line[pos] == ' ') pos += 1;
    if (pos > 3) return null;
    return pos;
}

fn parseFenceOpening(line: []const u8) ?FenceOpen {
    const start = fenceIndent(line) orelse return null;
    if (start >= line.len) return null;
    const c = line[start];
    if (c != '`' and c != '~') return null;
    var end = start;
    while (end < line.len and line[end] == c) end += 1;
    const len = end - start;
    if (len < 3) return null;
    const info = line[end..];
    // CommonMark excludes backticks in a backtick-fence info string. Tilde
    // fences have no equivalent restriction.
    if (c == '`' and std.mem.indexOfScalar(u8, info, '`') != null) return null;
    return .{ .char = c, .len = len };
}

fn isFenceClosing(line: []const u8, open: FenceOpen) bool {
    const start = fenceIndent(line) orelse return false;
    if (start >= line.len or line[start] != open.char) return false;
    var end = start;
    while (end < line.len and line[end] == open.char) end += 1;
    if (end - start < open.len) return false;
    return trimMarkdownSpace(line[end..]).len == 0;
}

fn orderedListMarkerEnd(line: []const u8, start: usize) ?usize {
    var pos = start;
    var digits: usize = 0;
    while (pos < line.len and line[pos] >= '0' and line[pos] <= '9' and digits < 10) {
        pos += 1;
        digits += 1;
    }
    if (digits == 0 or digits > 9 or pos >= line.len) return null;
    if (line[pos] != '.' and line[pos] != ')') return null;
    pos += 1;
    if (pos >= line.len or (line[pos] != ' ' and line[pos] != '\t')) return null;
    while (pos < line.len and (line[pos] == ' ' or line[pos] == '\t')) pos += 1;
    return pos;
}

/// Strip one or more simple blockquote/list marker prefixes. This is not a
/// container parser; it only recognizes explicit markers so uncertain contexts
/// can be protected conservatively.
fn containerPrefixLen(line: []const u8) usize {
    var pos: usize = 0;
    var consumed_any = false;
    while (pos < line.len) {
        var cursor = pos;
        var spaces: usize = 0;
        while (cursor < line.len and line[cursor] == ' ' and spaces <= 3) {
            cursor += 1;
            spaces += 1;
        }
        if (spaces > 3 or cursor >= line.len) break;
        if (line[cursor] == '>') {
            cursor += 1;
            if (cursor < line.len and line[cursor] == ' ') cursor += 1;
            pos = cursor;
            consumed_any = true;
            continue;
        }
        if ((line[cursor] == '-' or line[cursor] == '+' or line[cursor] == '*') and
            cursor + 1 < line.len and (line[cursor + 1] == ' ' or line[cursor + 1] == '\t'))
        {
            cursor += 1;
            while (cursor < line.len and (line[cursor] == ' ' or line[cursor] == '\t')) cursor += 1;
            pos = cursor;
            consumed_any = true;
            continue;
        }
        if (orderedListMarkerEnd(line, cursor)) |end| {
            pos = end;
            consumed_any = true;
            continue;
        }
        break;
    }
    return if (consumed_any) pos else 0;
}

const ContainerFenceOpen = struct {
    fence: FenceOpen,
    prefix: []const u8,
    uses_blockquote: bool,
    quote_count: usize,
};

fn parseContainerFenceOpening(line: []const u8) ?ContainerFenceOpen {
    const prefix_len = containerPrefixLen(line);
    if (prefix_len == 0 or prefix_len >= line.len) return null;
    const fence = parseFenceOpening(line[prefix_len..]) orelse return null;
    const prefix = line[0..prefix_len];
    var quote_count: usize = 0;
    for (prefix) |c| {
        if (c == '>') quote_count += 1;
    }
    return .{
        .fence = fence,
        .prefix = prefix,
        .uses_blockquote = quote_count > 0,
        .quote_count = quote_count,
    };
}

fn isValidContainerFenceClosing(line: []const u8, open: ContainerFenceOpen) bool {
    if (open.uses_blockquote) {
        // Parse blockquote markers structurally: up to three leading spaces,
        // repeated `>` markers, and at most one optional space after each.
        var pos: usize = 0;
        var leading: usize = 0;
        while (pos < line.len and line[pos] == ' ' and leading <= 3) {
            pos += 1;
            leading += 1;
        }
        if (leading > 3) return false;
        var count: usize = 0;
        while (pos < line.len and line[pos] == '>') {
            count += 1;
            pos += 1;
            while (pos < line.len and (line[pos] == ' ' or line[pos] == '\t')) pos += 1;
        }
        if (count != open.quote_count) return false;
        return isFenceClosing(line[pos..], open.fence);
    }
    // A bare list closing fence must be indented into the same list item. A
    // fresh marker or an under-indented line is not proof of closure for this
    // conservative importer, so the region remains uncertain/protected.
    if (line.len < open.prefix.len) return false;
    for (line[0..open.prefix.len]) |c| {
        if (c != ' ') return false;
    }
    return isFenceClosing(line[open.prefix.len..], open.fence);
}

fn isIndentedCodeLine(line: []const u8) bool {
    if (line.len == 0) return false;
    if (line[0] == '\t') return true;
    return line.len >= 4 and line[0] == ' ' and line[1] == ' ' and line[2] == ' ' and line[3] == ' ';
}

fn markProtection(map: []MarkdownProtection, start: usize, end: usize, protection: MarkdownProtection) void {
    for (map[start..end]) |*cell| cell.* = protection;
}

fn backtickRunLen(body: []const u8, pos: usize) usize {
    var end = pos;
    while (end < body.len and body[end] == '`') end += 1;
    return end - pos;
}

fn findExactBacktickRun(body: []const u8, start: usize, wanted: usize, map: []const MarkdownProtection, block_boundary: []const bool) ?usize {
    var i = start;
    while (i < body.len) {
        if (block_boundary[i]) return null;
        if (map[i] != .active) return null;
        if (body[i] == '\n') {
            var blank = i + 1;
            while (blank < body.len and (body[blank] == ' ' or body[blank] == '\t' or body[blank] == '\r')) blank += 1;
            if (blank >= body.len or body[blank] == '\n') return null;
        }
        if (body[i] != '`') {
            i += 1;
            continue;
        }
        const len = backtickRunLen(body, i);
        if (len == wanted) return i;
        i += len;
    }
    return null;
}

const MarkdownStructure = struct {
    protection: []MarkdownProtection,
    block_boundary: []bool,
    reference_definition: []bool,
};

fn htmlBlockCommentStart(line: []const u8) ?usize {
    var pos: usize = 0;
    while (pos < line.len and line[pos] == ' ' and pos <= 3) pos += 1;
    if (pos > 3) return null;
    if (std.mem.startsWith(u8, line[pos..], "<!--")) return pos;
    return null;
}

fn isAtxHeadingLine(line: []const u8) bool {
    var pos: usize = 0;
    while (pos < line.len and line[pos] == ' ' and pos <= 3) pos += 1;
    if (pos > 3) return false;
    var count: usize = 0;
    while (pos < line.len and line[pos] == '#' and count < 7) {
        pos += 1;
        count += 1;
    }
    if (count == 0 or count > 6) return false;
    return pos == line.len or line[pos] == ' ' or line[pos] == '\t';
}

fn isThematicBreakLine(line: []const u8) bool {
    var pos: usize = 0;
    while (pos < line.len and line[pos] == ' ' and pos <= 3) pos += 1;
    if (pos > 3 or pos >= line.len) return false;
    const c = line[pos];
    if (c != '-' and c != '_' and c != '*') return false;
    var count: usize = 0;
    while (pos < line.len) {
        if (line[pos] == c) {
            count += 1;
        } else if (line[pos] != ' ' and line[pos] != '\t') {
            return false;
        }
        pos += 1;
    }
    return count >= 3;
}

fn isSetextUnderlineLine(line: []const u8) bool {
    var pos: usize = 0;
    while (pos < line.len and line[pos] == ' ' and pos <= 3) pos += 1;
    if (pos > 3 or pos >= line.len) return false;
    const c = line[pos];
    if (c != '=' and c != '-') return false;
    while (pos < line.len and line[pos] == c) pos += 1;
    while (pos < line.len and (line[pos] == ' ' or line[pos] == '\t')) pos += 1;
    return pos == line.len;
}

fn rawEndFromLineEnd(body: []const u8, line_end: usize) usize {
    return if (line_end < body.len and body[line_end] == '\n') line_end + 1 else line_end;
}

fn referenceDefinitionSpanEnd(body: []const u8, raw_end: usize, parsed: ReferenceDefinitionParse) usize {
    if (parsed.evidence_end) |end| return end;
    if (parsed.invalid and parsed.target_start == parsed.target_end and raw_end < body.len) {
        if (parseMultilineReferenceDestination(body, raw_end)) |destination| {
            const destination_raw_end = rawEndFromLineEnd(body, destination.line_end);
            var trailing = destination.after_target;
            while (trailing < destination.line_end and (body[trailing] == ' ' or body[trailing] == '\t')) trailing += 1;
            if (trailing < destination.line_end) {
                if (validReferenceTitleAt(body, trailing)) |title_end| return title_end;
                return destination_raw_end;
            }
            if (validReferenceTitleContinuation(body, destination_raw_end)) |title_end| return title_end;
            return destination_raw_end;
        }
        return raw_end;
    }
    if (!parsed.invalid) {
        if (validReferenceTitleContinuation(body, raw_end)) |title_end| return title_end;
    }
    return raw_end;
}

/// Build a byte-granular protection map for the Markdown forms this importer
/// supports. Fenced code is line-oriented and handles backtick/tilde fences
/// with variable-length closing fences. Inline code spans use exact-length
/// backtick delimiters outside fenced blocks. Unclosed backtick runs remain
/// ordinary text, so an inline triple-backtick sequence cannot false-skip
/// later active references.
fn scanMarkdownStructure(allocator: std.mem.Allocator, body: []const u8) !MarkdownStructure {
    const map = try allocator.alloc(MarkdownProtection, body.len);
    errdefer allocator.free(map);
    for (map) |*cell| cell.* = .active;
    const block_boundary = try allocator.alloc(bool, body.len);
    errdefer allocator.free(block_boundary);
    for (block_boundary) |*cell| cell.* = false;
    const reference_definition = try allocator.alloc(bool, body.len);
    errdefer allocator.free(reference_definition);
    for (reference_definition) |*cell| cell.* = false;

    var open_fence: ?FenceOpen = null;
    var open_container_fence: ?ContainerFenceOpen = null;
    var open_html_comment_block = false;
    var open_reference_definition_end: usize = 0;
    var paragraph_open = false;
    var line_start: usize = 0;
    while (line_start < body.len) {
        var line_end = line_start;
        while (line_end < body.len and body[line_end] != '\n') line_end += 1;
        const raw_end = if (line_end < body.len) line_end + 1 else line_end;
        const line = body[line_start..line_end];
        const container_prefix = containerPrefixLen(line);
        const blank = trimMarkdownSpace(line).len == 0;
        var ordinary_paragraph = false;

        if (line_start < open_reference_definition_end) {
            block_boundary[line_start] = true;
        } else if (open_html_comment_block) {
            markProtection(map, line_start, raw_end, .html_comment);
            block_boundary[line_start] = true;
            if (std.mem.indexOf(u8, line, "-->") != null) open_html_comment_block = false;
        } else if (open_container_fence) |open| {
            markProtection(map, line_start, raw_end, .unsupported_container);
            block_boundary[line_start] = true;
            // Accept only a closer valid in the same container context as the
            // opener. Under-indented or unprefixed fence-looking lines do not
            // close the uncertain region conservatively.
            if (isValidContainerFenceClosing(line, open)) open_container_fence = null;
        } else if (open_fence) |open| {
            markProtection(map, line_start, raw_end, .fenced_code);
            block_boundary[line_start] = true;
            if (isFenceClosing(line, open)) open_fence = null;
        } else if (blank) {
            block_boundary[line_start] = true;
        } else if (parseContainerFenceOpening(line)) |open| {
            markProtection(map, line_start, raw_end, .unsupported_container);
            block_boundary[line_start] = true;
            open_container_fence = open;
        } else if (parseFenceOpening(line)) |open| {
            markProtection(map, line_start, raw_end, .fenced_code);
            block_boundary[line_start] = true;
            open_fence = open;
        } else if (container_prefix > 0) {
            // The importer does not prove active reference semantics inside
            // blockquote/list containers. Mark the whole line uncertain rather
            // than accidentally treating container text as top-level Markdown.
            markProtection(map, line_start, raw_end, .unsupported_container);
            block_boundary[line_start] = true;
        } else if (isIndentedCodeLine(line)) {
            markProtection(map, line_start, raw_end, .indented_code);
            block_boundary[line_start] = true;
        } else if (htmlBlockCommentStart(line)) |comment_start| {
            markProtection(map, line_start, raw_end, .html_comment);
            block_boundary[line_start] = true;
            const close = std.mem.indexOfPos(u8, line, comment_start + 4, "-->");
            if (close == null) open_html_comment_block = true;
        } else if (isAtxHeadingLine(line) or isThematicBreakLine(line) or isSetextUnderlineLine(line)) {
            block_boundary[line_start] = true;
        } else {
            var is_reference_definition = false;
            if (!paragraph_open) {
                if (parseReferenceDefinitionLine(body, line_start, line_end)) |parsed| {
                    if (parsed.structural) {
                        const span_end = referenceDefinitionSpanEnd(body, raw_end, parsed);
                        for (reference_definition[line_start..span_end]) |*cell| cell.* = true;
                        open_reference_definition_end = span_end;
                        block_boundary[line_start] = true;
                        is_reference_definition = true;
                    }
                }
            }
            ordinary_paragraph = !is_reference_definition;
        }
        paragraph_open = ordinary_paragraph;
        line_start = raw_end;
    }

    var i: usize = 0;
    while (i < body.len) {
        if (map[i] != .active or reference_definition[i]) {
            i += 1;
            continue;
        }
        // Backslash-escaped backticks are literal text and cannot open a code
        // span. Once a span is open its bytes are already marked inactive;
        // backslashes inside the span correctly have no escaping power there.
        if (body[i] == '\\') {
            i += @min(@as(usize, 2), body.len - i);
            continue;
        }
        if (body[i] != '`') {
            i += 1;
            continue;
        }
        const len = backtickRunLen(body, i);
        if (findExactBacktickRun(body, i + len, len, map, block_boundary)) |close| {
            markProtection(map, i, close + len, .inline_code);
            i = close + len;
        } else {
            i += len;
        }
    }
    // HTML comments are inactive when their opener is in active Markdown.
    // Code protection wins first: `<!--` inside fenced/indented/inline code is
    // literal code text and cannot open a comment. Once an active comment is
    // open, however, Markdown/code-looking bytes inside it are comment data.
    var comment_pos: usize = 0;
    while (std.mem.indexOfPos(u8, body, comment_pos, "<!--")) |open_pos| {
        if (map[open_pos] != .active or reference_definition[open_pos]) {
            comment_pos = open_pos + 4;
            continue;
        }
        const close_pos = std.mem.indexOfPos(u8, body, open_pos + 4, "-->") orelse body.len;
        markProtection(map, open_pos, @min(close_pos + (if (close_pos < body.len) @as(usize, 3) else 0), body.len), .html_comment);
        if (close_pos >= body.len) break;
        comment_pos = close_pos + 3;
    }

    return .{ .protection = map, .block_boundary = block_boundary, .reference_definition = reference_definition };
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

fn labelListContains(labels: []const []const u8, wanted: []const u8) bool {
    for (labels) |label| {
        if (std.mem.eql(u8, label, wanted)) return true;
    }
    return false;
}

fn findClosingBracket(body: []const u8, open: usize, protection: ?[]const MarkdownProtection) ?usize {
    var depth: usize = 1;
    var i = open + 1;
    while (i < body.len) {
        // Brackets inside an inline code span are literal text, not link
        // structure. This matters for alt text such as ![`]`].
        if (protection == null or protection.?[i] == .active) {
            if (body[i] == '\\') {
                i += 2;
                continue;
            }
            if (body[i] == '\n') return null;
            if (body[i] == '[') depth += 1;
            if (body[i] == ']') {
                depth -= 1;
                if (depth == 0) return i;
            }
        }
        i += 1;
    }
    return null;
}

const InlineWhitespaceSkip = struct {
    pos: usize,
    blank: bool,
};

fn skipInlineWhitespace(body: []const u8, start: usize) InlineWhitespaceSkip {
    var pos = start;
    var saw_newline = false;
    while (pos < body.len) {
        const c = body[pos];
        if (c == '\n') {
            if (saw_newline) return .{ .pos = pos, .blank = true };
            saw_newline = true;
            pos += 1;
            continue;
        }
        if (c == ' ' or c == '\t' or c == '\r') {
            pos += 1;
            continue;
        }
        break;
    }
    return .{ .pos = pos, .blank = false };
}

fn scanInlineTitle(body: []const u8, start: usize) ?usize {
    if (start >= body.len) return null;
    const opener = body[start];
    const closer: u8 = if (opener == '(') ')' else opener;
    if (opener != '"' and opener != '\'' and opener != '(') return null;
    var i = start + 1;
    var pending_line_end = false;
    while (i < body.len) {
        const c = body[i];
        if (c == '\\') {
            i += 2;
            pending_line_end = false;
            continue;
        }
        if (c == '\n') {
            if (pending_line_end) return null;
            pending_line_end = true;
            i += 1;
            continue;
        }
        if (c == ' ' or c == '\t' or c == '\r') {
            i += 1;
            continue;
        }
        pending_line_end = false;
        if (c == closer) return i + 1;
        if (opener == '(' and c == '(') return null;
        i += 1;
    }
    return null;
}

const InlineTargetParse = struct {
    target_start: usize,
    target_end: usize,
    end: usize,
};

fn parseInlineTarget(body: []const u8, open_paren: usize) ?InlineTargetParse {
    const leading = skipInlineWhitespace(body, open_paren + 1);
    if (leading.blank) return null;
    const pos = leading.pos;
    if (pos >= body.len) return null;
    if (body[pos] == ')') return .{ .target_start = pos, .target_end = pos, .end = pos + 1 };

    var ts = pos;
    var te = pos;
    var after_target = pos;
    if (body[pos] == '<') {
        ts = pos + 1;
        var close = ts;
        while (close < body.len) {
            if (body[close] == '\\') {
                close += 2;
                continue;
            }
            if (body[close] == '\n') return null;
            if (body[close] == '>') break;
            close += 1;
        }
        if (close >= body.len or body[close] != '>') return null;
        te = close;
        after_target = close + 1;
    } else {
        var depth: usize = 0;
        var i = pos;
        var terminated = false;
        while (i < body.len) {
            const c = body[i];
            if (c == '\\') {
                i += 2;
                continue;
            }
            if (c == ' ' or c == '\t' or c == '\r' or c == '\n') {
                if (depth != 0) return null;
                te = i;
                after_target = i;
                terminated = true;
                break;
            }
            if (c == '(') {
                depth += 1;
            } else if (c == ')') {
                if (depth == 0) {
                    te = i;
                    after_target = i;
                    terminated = true;
                    break;
                }
                depth -= 1;
            }
            i += 1;
        }
        if (!terminated or depth != 0) return null;
    }

    if (after_target < body.len and body[after_target] == ')') {
        return .{ .target_start = ts, .target_end = te, .end = after_target + 1 };
    }
    const separated = skipInlineWhitespace(body, after_target);
    if (separated.blank or separated.pos == after_target or separated.pos >= body.len) return null;
    const title_end = scanInlineTitle(body, separated.pos) orelse return null;
    const trailing = skipInlineWhitespace(body, title_end);
    if (trailing.blank or trailing.pos >= body.len or body[trailing.pos] != ')') return null;
    return .{ .target_start = ts, .target_end = te, .end = trailing.pos + 1 };
}

fn parseUnsupportedInlineTarget(body: []const u8, open_paren: usize) InlineTargetParse {
    const leading = skipInlineWhitespace(body, open_paren + 1);
    const pos = leading.pos;
    var ts = pos;
    var te = pos;
    if (pos < body.len and body[pos] == '<') {
        ts = pos + 1;
        var close = ts;
        while (close < body.len and body[close] != '>' and body[close] != '\n') close += 1;
        te = close;
    } else if (pos < body.len and body[pos] != ')') {
        var i = pos;
        while (i < body.len) {
            const c = body[i];
            if (c == '\\') {
                i += 2;
                continue;
            }
            if (c == ' ' or c == '\t' or c == '\r' or c == '\n' or c == ')') break;
            i += 1;
        }
        te = i;
    }
    var end = @max(te, open_paren + 1);
    if (end > body.len) end = body.len;
    return .{ .target_start = ts, .target_end = te, .end = end };
}

fn parseWikiReference(body: []const u8, start: usize, is_embed: bool, protection: MarkdownProtection) ?MarkdownReferenceHit {
    const open_end = if (is_embed) start + 3 else start + 2;
    var close = open_end;
    while (close + 1 < body.len and !(body[close] == ']' and body[close + 1] == ']')) : (close += 1) {
        if (body[close] == '\n') return null;
    }
    if (close + 1 >= body.len or body[close] != ']' or body[close + 1] != ']') return null;

    const inner = body[open_end..close];
    var target_begin: usize = 0;
    var target_end: usize = inner.len;
    var alias: ?[]const u8 = null;
    var fragment: ?[]const u8 = null;
    var has_hb = false;
    var has_size = false;

    if (std.mem.indexOfScalar(u8, inner, '|')) |pipe| {
        target_end = pipe;
        const after = inner[pipe + 1 ..];
        var all_digit = after.len > 0;
        for (after) |c| {
            if (c < '0' or c > '9') {
                all_digit = false;
                break;
            }
        }
        if (is_embed and all_digit) {
            has_size = true;
        } else {
            alias = trimMarkdownSpace(after);
        }
    }
    if (std.mem.indexOfScalar(u8, inner[target_begin..target_end], '#')) |hash_rel| {
        const hash = target_begin + hash_rel;
        fragment = inner[hash + 1 .. target_end];
        target_end = hash;
        has_hb = fragment.?.len > 0;
    }
    while (target_begin < target_end and (inner[target_begin] == ' ' or inner[target_begin] == '\t')) target_begin += 1;
    while (target_end > target_begin and (inner[target_end - 1] == ' ' or inner[target_end - 1] == '\t')) target_end -= 1;

    return .{
        .kind = if (is_embed) .wiki_embed else .wiki_link,
        .start = start,
        .end = close + 2,
        .target_start = open_end + target_begin,
        .target_end = open_end + target_end,
        .target = inner[target_begin..target_end],
        .protection = protection,
        .raw_inner = inner,
        .alias = alias,
        .fragment = fragment,
        .has_heading_or_block = has_hb,
        .has_size_param = has_size,
    };
}

const MarkdownInlineParse = struct {
    hit: ?MarkdownReferenceHit,
    reference_label: ?[]const u8,
    consumed_end: usize,
};

fn parseMarkdownInlineOrReferenceUsage(body: []const u8, start: usize, is_image: bool, protection_map: []const MarkdownProtection) ?MarkdownInlineParse {
    const protection = protection_map[start];
    const text_open = if (is_image) start + 2 else start + 1;
    const structural_protection: ?[]const MarkdownProtection = if (protection == .active) protection_map else null;
    const close = findClosingBracket(body, text_open - 1, structural_protection) orelse return null;
    const text = body[text_open..close];
    const after = close + 1;

    // A label immediately followed by a colon is a reference definition, not
    // a shortcut reference usage; otherwise every definition would use itself.
    if (!is_image and after < body.len and body[after] == ':') return null;

    if (after < body.len and body[after] == '(') {
        const valid_parse = parseInlineTarget(body, after);
        const parsed = if (valid_parse) |valid| valid else parseUnsupportedInlineTarget(body, after);
        const hit_protection = if (valid_parse == null and protection == .active) .unsupported_form else protection;
        return .{
            .hit = .{
                .kind = if (is_image) .markdown_inline_image else .markdown_inline_link,
                .start = start,
                .end = parsed.end,
                .target_start = parsed.target_start,
                .target_end = parsed.target_end,
                .target = body[parsed.target_start..parsed.target_end],
                .protection = hit_protection,
                .text = text,
            },
            .reference_label = null,
            .consumed_end = parsed.end,
        };
    }

    var label: []const u8 = text;
    var consumed_end = after;
    if (after < body.len and body[after] == '[') {
        if (findClosingBracket(body, after, structural_protection)) |label_close| {
            label = body[after + 1 .. label_close];
            if (label.len == 0) label = text;
            consumed_end = label_close + 1;
        }
    }
    if (label.len == 0) return null;
    return .{
        .hit = null,
        .reference_label = label,
        .consumed_end = consumed_end,
    };
}

fn parseHtmlImg(body: []const u8, start: usize, protection: MarkdownProtection) ?MarkdownReferenceHit {
    if (start + 4 >= body.len or !std.ascii.eqlIgnoreCase(body[start + 1 .. start + 4], "img")) return null;
    if (start + 4 < body.len) {
        const boundary = body[start + 4];
        if (!(boundary == ' ' or boundary == '\t' or boundary == '\r' or boundary == '\n' or boundary == '/' or boundary == '>')) return null;
    }
    var tag_end = start + 4;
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
    if (tag_end >= body.len) return null;

    var pos = start + 4;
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

        var ts = pos;
        var te = pos;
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
        if (std.ascii.eqlIgnoreCase(name, "src") and te >= ts) {
            return .{
                .kind = .html_img,
                .start = start,
                .end = tag_end + 1,
                .target_start = ts,
                .target_end = te,
                .target = body[ts..te],
                .protection = protection,
            };
        }
    }
    return null;
}

const ReferenceDefinitionParse = struct {
    label: []const u8,
    target_start: usize,
    target_end: usize,
    invalid: bool,
    unsupported_title: bool = false,
    evidence_end: ?usize = null,
    structural: bool = true,
};

fn validReferenceTitleAt(body: []const u8, start: usize) ?usize {
    const title_end = scanInlineTitle(body, start) orelse return null;
    var trailing = title_end;
    while (trailing < body.len and (body[trailing] == ' ' or body[trailing] == '\t' or body[trailing] == '\r')) trailing += 1;
    if (trailing >= body.len) return trailing;
    if (body[trailing] == '\n') return trailing + 1;
    return null;
}

fn parseReferenceDefinitionLine(body: []const u8, line_start: usize, line_end: usize) ?ReferenceDefinitionParse {
    if (line_start < line_end) {
        const prefix = containerPrefixLen(body[line_start..line_end]);
        if (prefix > 0 and line_start + prefix < line_end) {
            return parseReferenceDefinitionLine(body, line_start + prefix, line_end);
        }
    }
    var pos = line_start;
    while (pos < line_end and body[pos] == ' ') pos += 1;
    if (std.mem.startsWith(u8, body[pos..line_end], "<!--")) {
        const inner_start = pos + 4;
        var inner_end = line_end;
        if (std.mem.indexOf(u8, body[inner_start..line_end], "-->")) |close_rel| {
            inner_end = inner_start + close_rel;
        }
        return parseReferenceDefinitionLine(body, inner_start, inner_end);
    }
    if (pos >= line_end or body[pos] != '[') return null;
    var label_close = pos + 1;
    while (label_close < line_end and body[label_close] != ']') : (label_close += 1) {}
    if (label_close >= line_end or label_close + 1 >= line_end or body[label_close + 1] != ':') return null;

    var ts = label_close + 2;
    while (ts < line_end and (body[ts] == ' ' or body[ts] == '\t')) ts += 1;
    var line_content_end = line_end;
    while (line_content_end > ts and (body[line_content_end - 1] == ' ' or body[line_content_end - 1] == '\t' or body[line_content_end - 1] == '\r')) line_content_end -= 1;

    // A missing destination is usually a multiline reference definition. The
    // importer deliberately does not support that form, but recognizes the
    // definition-shaped line so it produces explicit unsupported evidence.
    if (ts >= line_content_end) {
        return .{ .label = body[pos + 1 .. label_close], .target_start = ts, .target_end = ts, .invalid = true };
    }

    var te = ts;
    var after_destination = ts;
    var invalid = false;
    if (body[ts] == '<') {
        var close = ts + 1;
        while (close < line_content_end and body[close] != '>') close += 1;
        if (close >= line_content_end) {
            // Unclosed angle destinations commonly continue on another line.
            // Preserve them as unsupported evidence without copying anything.
            te = line_content_end;
            after_destination = line_content_end;
            invalid = true;
            ts += 1;
        } else {
            te = close;
            after_destination = close + 1;
            ts += 1;
        }
    } else {
        var end_target = ts;
        while (end_target < line_content_end and body[end_target] != ' ' and body[end_target] != '\t') end_target += 1;
        te = end_target;
        after_destination = end_target;
    }

    var trailing = after_destination;
    while (trailing < line_content_end and (body[trailing] == ' ' or body[trailing] == '\t')) trailing += 1;
    var unsupported_title = false;
    var evidence_end: ?usize = null;
    var structural = true;
    if (trailing < line_content_end) {
        invalid = true;
        if (validReferenceTitleAt(body, trailing)) |title_end| {
            unsupported_title = true;
            evidence_end = title_end;
        } else {
            structural = false;
        }
    }

    return .{ .label = body[pos + 1 .. label_close], .target_start = ts, .target_end = te, .invalid = invalid, .unsupported_title = unsupported_title, .evidence_end = evidence_end, .structural = structural };
}

const MultilineReferenceDestination = struct {
    target_start: usize,
    target_end: usize,
    after_target: usize,
    line_end: usize,
};

fn parseMultilineReferenceDestination(body: []const u8, start: usize) ?MultilineReferenceDestination {
    if (start >= body.len or body[start] == '\n') return null;
    var line_end = start;
    while (line_end < body.len and body[line_end] != '\n') line_end += 1;
    var pos = start;
    while (pos < line_end and (body[pos] == ' ' or body[pos] == '\t')) pos += 1;
    if (pos >= line_end) return null;
    if (body[pos] == '<') {
        var close = pos + 1;
        while (close < line_end and body[close] != '>') close += 1;
        if (close >= line_end) return .{ .target_start = pos + 1, .target_end = line_end, .after_target = line_end, .line_end = line_end };
        return .{ .target_start = pos + 1, .target_end = close, .after_target = close + 1, .line_end = line_end };
    }
    var end = pos;
    while (end < line_end and body[end] != ' ' and body[end] != '\t' and body[end] != '\r') end += 1;
    if (end == pos) return null;
    return .{ .target_start = pos, .target_end = end, .after_target = end, .line_end = line_end };
}

fn validReferenceTitleContinuation(body: []const u8, start: usize) ?usize {
    if (start >= body.len) return null;
    var pos = start;
    while (pos < body.len and (body[pos] == ' ' or body[pos] == '\t')) pos += 1;
    if (pos >= body.len or body[pos] == '\n') return null;
    return validReferenceTitleAt(body, pos);
}

/// Scan the supported Markdown/HTML reference forms with one explicit lexer.
/// Inactive hits inside fenced or inline code are retained with a protection
/// tag so callers can preserve the existing audit evidence, but callers must
/// never rewrite or copy for a non-active hit.
const UsedReferenceLabel = struct {
    normalized: []const u8,
    protection: MarkdownProtection,
};

fn usedLabelContains(labels: []const UsedReferenceLabel, wanted: []const u8) ?MarkdownProtection {
    for (labels) |label| {
        if (std.mem.eql(u8, label.normalized, wanted)) return label.protection;
    }
    return null;
}

pub fn scanMarkdownReferences(allocator: std.mem.Allocator, body: []const u8, options: MarkdownScanOptions) ![]MarkdownReferenceHit {
    const structure = try scanMarkdownStructure(allocator, body);
    defer allocator.free(structure.protection);
    defer allocator.free(structure.block_boundary);
    defer allocator.free(structure.reference_definition);
    const protection = structure.protection;

    var label_arena_state = std.heap.ArenaAllocator.init(allocator);
    defer label_arena_state.deinit();
    const label_allocator = label_arena_state.allocator();
    var used_reference_labels: std.ArrayList(UsedReferenceLabel) = .empty;

    var hits: std.ArrayList(MarkdownReferenceHit) = .empty;
    errdefer hits.deinit(allocator);

    var i: usize = 0;
    while (i < body.len) {
        if (structure.reference_definition[i]) {
            i += 1;
            continue;
        }
        var consumed: usize = 0;
        const prot = protection[i];

        if (options.include_wiki and i + 3 < body.len and body[i] == '!' and body[i + 1] == '[' and body[i + 2] == '[') {
            if (parseWikiReference(body, i, true, prot)) |hit| {
                try hits.append(allocator, hit);
                consumed = hit.end;
            }
        } else if (options.include_wiki and i + 2 < body.len and body[i] == '[' and body[i + 1] == '[') {
            if (parseWikiReference(body, i, false, prot)) |hit| {
                try hits.append(allocator, hit);
                consumed = hit.end;
            }
        } else if (i + 1 < body.len and body[i] == '!' and body[i + 1] == '[') {
            if (parseMarkdownInlineOrReferenceUsage(body, i, true, protection)) |parsed| {
                if (parsed.reference_label) |label| {
                    if (options.include_reference_definitions) {
                        const normalized = try normalizeReferenceLabel(label_allocator, label);
                        if (normalized.len > 0) {
                            if (usedLabelContains(used_reference_labels.items, normalized) == null) {
                                try used_reference_labels.append(label_allocator, .{ .normalized = normalized, .protection = prot });
                            } else if (prot == .active) {
                                for (used_reference_labels.items) |*used| {
                                    if (std.mem.eql(u8, used.normalized, normalized)) used.protection = .active;
                                }
                            }
                        }
                    }
                    if (prot != .active) {
                        try hits.append(allocator, .{
                            .kind = .markdown_reference_usage,
                            .start = i,
                            .end = parsed.consumed_end,
                            .target_start = i,
                            .target_end = i,
                            .target = body[i..i],
                            .protection = prot,
                            .text = label,
                        });
                    }
                } else if (options.include_markdown_inline_images) {
                    try hits.append(allocator, parsed.hit.?);
                }
                consumed = parsed.consumed_end;
            }
        } else if (body[i] == '[' and (i == 0 or (body[i - 1] != '!' and body[i - 1] != ']'))) {
            if (parseMarkdownInlineOrReferenceUsage(body, i, false, protection)) |parsed| {
                if (parsed.reference_label) |label| {
                    if (options.include_reference_definitions) {
                        const normalized = try normalizeReferenceLabel(label_allocator, label);
                        if (normalized.len > 0) {
                            if (usedLabelContains(used_reference_labels.items, normalized) == null) {
                                try used_reference_labels.append(label_allocator, .{ .normalized = normalized, .protection = prot });
                            } else if (prot == .active) {
                                for (used_reference_labels.items) |*used| {
                                    if (std.mem.eql(u8, used.normalized, normalized)) used.protection = .active;
                                }
                            }
                        }
                    }
                    if (prot != .active) {
                        try hits.append(allocator, .{
                            .kind = .markdown_reference_usage,
                            .start = i,
                            .end = parsed.consumed_end,
                            .target_start = i,
                            .target_end = i,
                            .target = body[i..i],
                            .protection = prot,
                            .text = label,
                        });
                    }
                } else if (options.include_markdown_inline_links) {
                    try hits.append(allocator, parsed.hit.?);
                }
                consumed = parsed.consumed_end;
            }
        } else if (options.include_html_img and body[i] == '<') {
            if (parseHtmlImg(body, i, prot)) |hit| {
                try hits.append(allocator, hit);
                consumed = hit.end;
            }
        }

        i = if (consumed > i) consumed else i + 1;
    }

    if (options.include_reference_definitions) {
        var emitted_definition_labels: std.ArrayList([]const u8) = .empty;
        var line_start: usize = 0;
        while (line_start < body.len) {
            var line_end = line_start;
            while (line_end < body.len and body[line_end] != '\n') line_end += 1;
            const raw_end = if (line_end < body.len) line_end + 1 else line_end;
            if (parseReferenceDefinitionLine(body, line_start, line_end)) |line_parsed| {
                var parsed = line_parsed;
                var hit_end = @max(raw_end, parsed.evidence_end orelse raw_end);
                var unsupported_title = parsed.unsupported_title;
                if (parsed.invalid and parsed.target_start == parsed.target_end and raw_end < body.len) {
                    if (parseMultilineReferenceDestination(body, raw_end)) |multiline_target| {
                        parsed.target_start = multiline_target.target_start;
                        parsed.target_end = multiline_target.target_end;
                        hit_end = multiline_target.target_end;
                    }
                }
                if (!parsed.invalid and protection[line_start] == .active) {
                    if (validReferenceTitleContinuation(body, raw_end)) |title_end| {
                        parsed.invalid = true;
                        unsupported_title = true;
                        hit_end = title_end;
                    }
                }
                const normalized = try normalizeReferenceLabel(label_allocator, parsed.label);
                const duplicate = !parsed.invalid and labelListContains(emitted_definition_labels.items, normalized);
                // Only a syntactically valid, potentially effective top-level
                // first definition can override later ones. Invalid,
                // inactive, and uncertain-container definitions never claim
                // document-level ownership of the label.
                if (!parsed.invalid and !duplicate and protection[line_start] == .active) {
                    try emitted_definition_labels.append(label_allocator, normalized);
                }
                const usage_protection = usedLabelContains(used_reference_labels.items, normalized);
                if (parsed.invalid or usage_protection != null or duplicate) {
                    try hits.append(allocator, .{
                        .kind = .markdown_reference_definition,
                        .start = line_start,
                        .end = hit_end,
                        .target_start = parsed.target_start,
                        .target_end = parsed.target_end,
                        .target = body[parsed.target_start..parsed.target_end],
                        .protection = if (unsupported_title)
                            .unsupported_reference_title
                        else if (parsed.invalid)
                            .invalid_definition
                        else if (duplicate)
                            .duplicate_definition
                        else if (usage_protection.? != .active)
                            usage_protection.?
                        else
                            protection[line_start],
                    });
                }
            }
            line_start = raw_end;
        }
    }

    std.mem.sort(MarkdownReferenceHit, hits.items, {}, struct {
        fn less(_: void, a: MarkdownReferenceHit, b: MarkdownReferenceHit) bool {
            return a.start < b.start;
        }
    }.less);
    return try hits.toOwnedSlice(allocator);
}

// Compatibility-shaped media hit used by the emitters while their semantic
// rewrite policies remain mode-specific. Scanning itself is shared above.
pub const LocalMediaHitKind = enum {
    markdown_inline_link,
    markdown_inline_image,
    markdown_reference_definition,
    markdown_reference_usage,
    html_img,
};

pub const LocalMediaHit = struct {
    kind: LocalMediaHitKind,
    start: usize,
    end: usize,
    target_start: usize,
    target_end: usize,
    target: []const u8,
    protection: MarkdownProtection,
};

pub fn scanLocalMediaReferences(allocator: std.mem.Allocator, body: []const u8, include_inline_images: bool, include_inline_links: bool) ![]LocalMediaHit {
    const scanned = try scanMarkdownReferences(allocator, body, .{
        .include_markdown_inline_links = include_inline_links,
        .include_markdown_inline_images = include_inline_images,
        .include_reference_definitions = true,
        .include_html_img = true,
    });
    defer allocator.free(scanned);

    var out: std.ArrayList(LocalMediaHit) = .empty;
    errdefer out.deinit(allocator);
    for (scanned) |hit| {
        const kind: LocalMediaHitKind = switch (hit.kind) {
            .markdown_inline_link => .markdown_inline_link,
            .markdown_inline_image => .markdown_inline_image,
            .markdown_reference_definition => .markdown_reference_definition,
            .markdown_reference_usage => .markdown_reference_usage,
            .html_img => .html_img,
            else => continue,
        };
        try out.append(allocator, .{
            .kind = kind,
            .start = hit.start,
            .end = hit.end,
            .target_start = hit.target_start,
            .target_end = hit.target_end,
            .target = hit.target,
            .protection = hit.protection,
        });
    }
    return try out.toOwnedSlice(allocator);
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
    const hits = try scanLocalMediaReferences(a, body, true, false);
    try std.testing.expectEqual(@as(usize, 5), hits.len);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_inline_image, hits[0].kind);
    try std.testing.expectEqualStrings("assets/one.png", hits[0].target);
    try std.testing.expectEqual(LocalMediaHitKind.html_img, hits[1].kind);
    try std.testing.expectEqualStrings("assets/two.png", hits[1].target);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_reference_definition, hits[2].kind);
    try std.testing.expectEqualStrings("assets/three.png", hits[2].target);
    try std.testing.expectEqualStrings("assets/four.png", hits[3].target);
    try std.testing.expect(hits[4].protection != .active);
}

test "percent encoded hash and query remain local filename bytes" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hash_ref = try interpretReference(a, "%23hash.png");
    try std.testing.expectEqual(ReferenceClass.local_path, hash_ref.class);
    try std.testing.expectEqualStrings("#hash.png", hash_ref.decoded);
    try std.testing.expect(!hash_ref.has_raw_fragment);
    const query_ref = try interpretReference(a, "%3Fquery.png");
    try std.testing.expectEqual(ReferenceClass.local_path, query_ref.class);
    try std.testing.expectEqualStrings("?query.png", query_ref.decoded);
    try std.testing.expect(!query_ref.has_raw_query);
}

test "reference interpretation classification and decoding matrix" {
    const a = std.testing.allocator;
    const Case = struct {
        input: []const u8,
        class: ReferenceClass,
        decoded: []const u8,
    };
    const cases = [_]Case{
        .{ .input = "https://example.test/x.png", .class = .external_uri, .decoded = "https://example.test/x.png" },
        .{ .input = "HTTPS://example.test/x.png", .class = .external_uri, .decoded = "HTTPS://example.test/x.png" },
        .{ .input = "ftp://example.test/x.png", .class = .external_uri, .decoded = "ftp://example.test/x.png" },
        .{ .input = "BLOB:abc123", .class = .external_uri, .decoded = "BLOB:abc123" },
        .{ .input = "data:image/png;base64,aa", .class = .external_uri, .decoded = "data:image/png;base64,aa" },
        .{ .input = "x-custom+v1:thing", .class = .external_uri, .decoded = "x-custom+v1:thing" },
        .{ .input = "//cdn.example.test/x.png", .class = .protocol_relative_uri, .decoded = "//cdn.example.test/x.png" },
        .{ .input = "#local-fragment", .class = .fragment, .decoded = "#local-fragment" },
        .{ .input = "C:/Windows/win.ini", .class = .unsafe_drive, .decoded = "C:/Windows/win.ini" },
        .{ .input = "c:Windows/win.ini", .class = .unsafe_drive, .decoded = "c:Windows/win.ini" },
        .{ .input = "/etc/passwd", .class = .unsafe_absolute, .decoded = "/etc/passwd" },
        .{ .input = "assets\\pic.png", .class = .unsafe_windows_separator, .decoded = "assets\\pic.png" },
        .{ .input = "../assets/pic.png", .class = .local_path, .decoded = "../assets/pic.png" },
        .{ .input = "plus+one.png", .class = .local_path, .decoded = "plus+one.png" },
        .{ .input = "plus%20one.png", .class = .local_path, .decoded = "plus one.png" },
        .{ .input = "bad%zz.png", .class = .local_path, .decoded = "bad%zz.png" },
        .{ .input = "bad%4.png", .class = .local_path, .decoded = "bad%4.png" },
        .{ .input = "%2fetc/passwd", .class = .unsafe_absolute, .decoded = "/etc/passwd" },
    };
    for (cases) |case| {
        const ref = try interpretReference(a, case.input);
        defer a.free(ref.decoded);
        try std.testing.expectEqual(case.class, ref.class);
        try std.testing.expectEqualStrings(case.decoded, ref.decoded);
    }

    const query = try interpretReference(a, "image.png?x=1#frag");
    defer a.free(query.decoded);
    try std.testing.expect(query.has_raw_query);
    try std.testing.expect(query.has_raw_fragment);
    const encoded = try interpretReference(a, "image%3Fx%23y.png");
    defer a.free(encoded.decoded);
    try std.testing.expect(!encoded.has_raw_query);
    try std.testing.expect(!encoded.has_raw_fragment);
    try std.testing.expectEqualStrings("image?x#y.png", encoded.decoded);
}

test "strict markdown html comment blocks beat cross-line inline code" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "`unclosed\n<!-- ` ![c](media/inactive.png) -->\n![active](media/active.png)", true, false);
    try std.testing.expectEqual(@as(usize, 2), hits.len);
    try std.testing.expectEqualStrings("media/inactive.png", hits[0].target);
    try std.testing.expectEqual(MarkdownProtection.html_comment, hits[0].protection);
    try std.testing.expectEqualStrings("media/active.png", hits[1].target);
    try std.testing.expectEqual(MarkdownProtection.active, hits[1].protection);
}

test "strict markdown reference definitions detect next-line titles" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "![x][ref]\n\n[ref]: media/active.png\n\"title\"\n", true, false);
    try std.testing.expectEqual(@as(usize, 1), hits.len);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_reference_definition, hits[0].kind);
    try std.testing.expectEqualStrings("media/active.png", hits[0].target);
    try std.testing.expectEqual(MarkdownProtection.unsupported_reference_title, hits[0].protection);
}

test "strict markdown comment reference pairs retain definition target evidence" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "<!-- ![x][ref] -->\n<!-- [ref]: media/inactive.png -->", true, false);
    try std.testing.expectEqual(@as(usize, 2), hits.len);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_reference_usage, hits[0].kind);
    try std.testing.expectEqual(MarkdownProtection.html_comment, hits[0].protection);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_reference_definition, hits[1].kind);
    try std.testing.expectEqualStrings("media/inactive.png", hits[1].target);
    try std.testing.expectEqual(MarkdownProtection.html_comment, hits[1].protection);
}

test "strict markdown multiline inline image targets are scanned" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "![x](\nmedia/active.png)", true, false);
    try std.testing.expectEqual(@as(usize, 1), hits.len);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_inline_image, hits[0].kind);
    try std.testing.expectEqualStrings("media/active.png", hits[0].target);
    try std.testing.expectEqual(MarkdownProtection.active, hits[0].protection);
}

test "strict markdown unsupported multiline inline forms keep target evidence" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "![x](\nmedia/active.png\n)\n![after](media/after.png)", true, false);
    try std.testing.expectEqual(@as(usize, 2), hits.len);
    try std.testing.expectEqualStrings("media/active.png", hits[0].target);
    try std.testing.expectEqual(MarkdownProtection.unsupported_form, hits[0].protection);
    try std.testing.expectEqualStrings("media/after.png", hits[1].target);
    try std.testing.expectEqual(MarkdownProtection.active, hits[1].protection);
}

test "strict markdown inline code does not cross heading block boundaries" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "`unclosed\n# `x`\n![x](media/active.png)", true, false);
    try std.testing.expectEqual(@as(usize, 1), hits.len);
    try std.testing.expectEqualStrings("media/active.png", hits[0].target);
    try std.testing.expectEqual(MarkdownProtection.active, hits[0].protection);
}

test "strict markdown html block closing line remains inactive" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "<!-- comment --> ![x](media/inactive.png)\n![x](media/active.png)", true, false);
    try std.testing.expectEqual(@as(usize, 2), hits.len);
    try std.testing.expectEqualStrings("media/inactive.png", hits[0].target);
    try std.testing.expectEqual(MarkdownProtection.html_comment, hits[0].protection);
    try std.testing.expectEqualStrings("media/active.png", hits[1].target);
    try std.testing.expectEqual(MarkdownProtection.active, hits[1].protection);
}

test "strict markdown reference title contents are not inline media" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const hits = try scanLocalMediaReferences(a, "![x][ref]\n\n[ref]: media/active.png \"title\n![inside](media/inactive.png)\nmore\"\n![after](media/after.png)", true, false);
    try std.testing.expectEqual(@as(usize, 2), hits.len);
    try std.testing.expectEqual(LocalMediaHitKind.markdown_reference_definition, hits[0].kind);
    try std.testing.expectEqualStrings("media/active.png", hits[0].target);
    try std.testing.expectEqual(MarkdownProtection.unsupported_reference_title, hits[0].protection);
    try std.testing.expectEqualStrings("media/after.png", hits[1].target);
    try std.testing.expectEqual(MarkdownProtection.active, hits[1].protection);
}

test "markdown scanner protection matrix covers fences inline code and false skips" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const Case = struct {
        input: []const u8,
        active_targets: []const u8,
        protected_targets: []const u8,
    };
    const cases = [_]Case{
        .{
            .input = "```\n![x](fenced.png)\n```\n![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "fenced.png",
        },
        .{
            .input = "~~~markdown\n![x](fenced.png)\n~~~\n![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "fenced.png",
        },
        .{
            .input = "````markdown\n![x](fenced-one.png)\n```\n![x](fenced-two.png)\n````\n![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "fenced-one.png;fenced-two.png",
        },
        .{
            .input = "```\n![x](fenced.png)\n````\n![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "fenced.png",
        },
        .{
            .input = "`![x](code.png)` ![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "code.png",
        },
        .{
            .input = "``![x](code.png)`still-code` `` ![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "code.png",
        },
        .{
            .input = "prefix ``` not-a-fence\n![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "",
        },
        .{
            .input = "prefix `unclosed-code\n![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "",
        },
        .{
            .input = "prefix \\`escaped-opening ![x](active-inline.png)` more\n![x](active-after.png)",
            .active_targets = "active-inline.png;active-after.png",
            .protected_targets = "",
        },
        .{
            .input = "![`]`x](assets/alt-code.png)",
            .active_targets = "assets/alt-code.png",
            .protected_targets = "",
        },
        .{
            .input = "    ![x](indented.png)\n![x](active.png)",
            .active_targets = "active.png",
            .protected_targets = "indented.png",
        },
        .{
            .input = "> ```markdown\n> ![x](quote-fenced.png)\n>```\n![x](quote-active.png)",
            .active_targets = "quote-active.png",
            .protected_targets = "quote-fenced.png",
        },
        .{
            .input = "  > ```\n  > ![x](indent-fenced.png)\n  > ```\n![x](indent-active.png)",
            .active_targets = "indent-active.png",
            .protected_targets = "indent-fenced.png",
        },
        .{
            .input = "> ```\n> ![x](bad-fenced.png)\n```\n![x](bad-after.png)",
            .active_targets = "",
            .protected_targets = "bad-fenced.png;bad-after.png",
        },
        .{
            .input = "<!--\n![x](commented.png)\n<img src=\"comment-html.png\">\n-->\n![x](after-comment.png)",
            .active_targets = "after-comment.png",
            .protected_targets = "commented.png;comment-html.png",
        },
        .{
            .input = "<!-- ![x](same-comment.png) -->\n![x](same-active.png)",
            .active_targets = "same-active.png",
            .protected_targets = "same-comment.png",
        },
        .{
            .input = "`unclosed\n![x](not-swallowed.png)\n\n`later\n![x](after-paragraph.png)",
            .active_targets = "not-swallowed.png;after-paragraph.png",
            .protected_targets = "",
        },
        .{
            .input = ">  > ```\n>  > ![x](nested-fenced.png)\n>  > ```\n![x](nested-active.png)",
            .active_targets = "nested-active.png",
            .protected_targets = "nested-fenced.png",
        },
        .{
            .input = "```\n<!--\n![x](fence-comment-code.png)\n-->\n```\n![x](after-fence-comment.png)",
            .active_targets = "after-fence-comment.png",
            .protected_targets = "fence-comment-code.png",
        },
        .{
            .input = "`<!--` ![x](after-inline-comment.png)",
            .active_targets = "after-inline-comment.png",
            .protected_targets = "",
        },
        .{
            .input = "    <!-- ![x](indented-comment-code.png)\n![x](after-indented-comment.png)",
            .active_targets = "after-indented-comment.png",
            .protected_targets = "indented-comment-code.png",
        },
    };

    for (cases) |case| {
        const hits = try scanLocalMediaReferences(a, case.input, true, false);
        var active_count: usize = 0;
        var protected_count: usize = 0;
        for (hits) |hit| {
            if (hit.protection != .active) {
                protected_count += 1;
                try std.testing.expect(std.mem.indexOf(u8, case.protected_targets, hit.target) != null);
            } else {
                active_count += 1;
                try std.testing.expect(std.mem.indexOf(u8, case.active_targets, hit.target) != null);
            }
        }
        var expected_active: usize = 0;
        var it = std.mem.splitScalar(u8, case.active_targets, ';');
        while (it.next()) |part| {
            if (part.len > 0) expected_active += 1;
        }
        var expected_protected: usize = 0;
        var pit = std.mem.splitScalar(u8, case.protected_targets, ';');
        while (pit.next()) |part| {
            if (part.len > 0) expected_protected += 1;
        }
        try std.testing.expectEqual(expected_active, active_count);
        try std.testing.expectEqual(expected_protected, protected_count);
    }
}

test "markdown scanner preserves protected reference-pair evidence" {
    var arena_state = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const coded = "`<![x][hero]>`\n[hero]: assets/no.png";
    const coded_hits = try scanLocalMediaReferences(a, coded, true, false);
    try std.testing.expectEqual(@as(usize, 2), coded_hits.len);
    for (coded_hits) |hit| try std.testing.expect(hit.protection == .inline_code);

    const mixed = "`![x][unused]`\n![x][hero]\n[hero]: assets/yes.png\n[unused]: assets/no.png";
    const mixed_hits = try scanLocalMediaReferences(a, mixed, true, false);
    try std.testing.expectEqual(@as(usize, 3), mixed_hits.len);
    var saw_active_yes = false;
    var saw_protected_no = false;
    for (mixed_hits) |hit| {
        if (std.mem.eql(u8, hit.target, "assets/yes.png") and hit.protection == .active) saw_active_yes = true;
        if (std.mem.eql(u8, hit.target, "assets/no.png") and hit.protection == .inline_code) saw_protected_no = true;
    }
    try std.testing.expect(saw_active_yes);
    try std.testing.expect(saw_protected_no);
}
