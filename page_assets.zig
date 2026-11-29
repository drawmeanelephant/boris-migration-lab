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
