const std = @import("std");
const Io = std.Io;

pub const schema_version: u32 = 1;

fn appendJsonString(a: std.mem.Allocator, out: *std.ArrayList(u8), value: []const u8) !void {
    const encoded = try std.json.Stringify.valueAlloc(a, value, .{});
    defer a.free(encoded);
    try out.appendSlice(a, encoded);
}

fn appendStringField(a: std.mem.Allocator, out: *std.ArrayList(u8), key: []const u8, value: []const u8) !void {
    try out.append(a, ',');
    try appendJsonString(a, out, key);
    try out.append(a, ':');
    try appendJsonString(a, out, value);
}

pub fn appendHello(a: std.mem.Allocator, out: *std.ArrayList(u8), tool: []const u8) !void {
    try out.appendSlice(a, "{\"event\":\"hello\",\"tool\":");
    try appendJsonString(a, out, tool);
    try out.print(a, ",\"progress_schema\":{d}}}", .{schema_version});
}

pub fn appendPhase(a: std.mem.Allocator, out: *std.ArrayList(u8), event: []const u8, phase_name: []const u8, mode: []const u8) !void {
    try out.append(a, '{');
    try appendJsonString(a, out, "event");
    try out.append(a, ':');
    try appendJsonString(a, out, event);
    try appendStringField(a, out, "phase", phase_name);
    try appendStringField(a, out, "mode", mode);
    try out.append(a, '}');
}

pub const Emitter = struct {
    io: Io,
    a: std.mem.Allocator,
    enabled: bool,

    pub fn hello(self: Emitter, tool: []const u8) void {
        var out: std.ArrayList(u8) = .empty;
        defer out.deinit(self.a);
        appendHello(self.a, &out, tool) catch return;
        self.writeLine(out.items);
    }

    pub fn phaseStarted(self: Emitter, phase_name: []const u8, mode: []const u8) void {
        self.phase("phase-started", phase_name, mode);
    }

    pub fn phaseFinished(self: Emitter, phase_name: []const u8, mode: []const u8) void {
        self.phase("phase-finished", phase_name, mode);
    }

    pub fn done(self: Emitter, exit_code: u8, outputs: []const []const u8) void {
        var out: std.ArrayList(u8) = .empty;
        defer out.deinit(self.a);
        out.appendSlice(self.a, "{\"event\":\"done\",\"exit\":") catch return;
        out.print(self.a, "{d}", .{exit_code}) catch return;
        out.appendSlice(self.a, ",\"outputs\":[") catch return;
        for (outputs, 0..) |output, index| {
            if (index != 0) out.append(self.a, ',') catch return;
            appendJsonString(self.a, &out, output) catch return;
        }
        out.appendSlice(self.a, "]}") catch return;
        self.writeLine(out.items);
    }

    pub fn failure(self: Emitter, code: []const u8, message: []const u8, path: ?[]const u8) void {
        var out: std.ArrayList(u8) = .empty;
        defer out.deinit(self.a);
        out.appendSlice(self.a, "{\"event\":\"error\",\"code\":") catch return;
        appendJsonString(self.a, &out, code) catch return;
        appendStringField(self.a, &out, "message", message) catch return;
        if (path) |p| appendStringField(self.a, &out, "path", p) catch return;
        out.append(self.a, '}') catch return;
        self.writeLine(out.items);
    }

    fn phase(self: Emitter, event: []const u8, phase_name: []const u8, mode: []const u8) void {
        var out: std.ArrayList(u8) = .empty;
        defer out.deinit(self.a);
        appendPhase(self.a, &out, event, phase_name, mode) catch return;
        self.writeLine(out.items);
    }

    fn writeLine(self: Emitter, bytes: []const u8) void {
        if (!self.enabled) return;
        var buffer: [1024]u8 = undefined;
        var stderr_writer = std.Io.File.stderr().writerStreaming(self.io, &buffer);
        stderr_writer.interface.writeAll(bytes) catch return;
        stderr_writer.interface.writeAll("\n") catch return;
        stderr_writer.interface.flush() catch {};
    }
};

test "progress hello handshake is exact" {
    const a = std.testing.allocator;
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(a);
    try appendHello(a, &out, "boris-migration-lab/test");
    try std.testing.expectEqualStrings("{\"event\":\"hello\",\"tool\":\"boris-migration-lab/test\",\"progress_schema\":1}", out.items);
}

test "progress phase event shape" {
    const a = std.testing.allocator;
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(a);
    try appendPhase(a, &out, "phase-started", "validate", "jekyll");
    try std.testing.expectEqualStrings("{\"event\":\"phase-started\",\"phase\":\"validate\",\"mode\":\"jekyll\"}", out.items);
}
