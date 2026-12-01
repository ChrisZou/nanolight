//! Ask Codex's Return: an interactive Codex session in a new Warp tab.
const std = @import("std");

const app = "/Applications/Warp.app";
const executable = app ++ "/Contents/MacOS/stable";
const config_dir_name = ".warp/tab_configs";
const workdir = "/code/ai/warp";

fn openTab(arena: std.mem.Allocator, io: std.Io, url: []const u8) !void {
    const result = std.process.run(arena, io, .{
        .argv = &.{ "/usr/bin/open", "-a", app, url },
        .stdout_limit = .limited(1024),
        .stderr_limit = .limited(4096),
        .timeout = .{ .deadline = .fromNow(io, .{ .raw = .fromMilliseconds(5000), .clock = .awake }) },
    }) catch |err| return if (err == error.Timeout) error.TimedOut else error.OpenFailed;
    switch (result.term) {
        .exited => |code| if (code != 0) return error.OpenFailed,
        else => return error.OpenFailed,
    }
}

/// Run the interactive CLI in a Warp terminal tab. Warp sees only the generated
/// script name in its command template; the prompt is a single literal argv.
pub fn openCodex(gpa: std.mem.Allocator, io: std.Io, home: []const u8, question: []const u8, images: []const []const u8) !void {
    if ((question.len == 0 and images.len == 0) or std.mem.indexOfScalar(u8, question, 0) != null) return error.BadTask;
    for (images) |p| if (p.len == 0 or std.mem.indexOfScalar(u8, p, 0) != null) return error.BadTask;
    std.Io.Dir.accessAbsolute(io, executable, .{}) catch return error.WarpNotFound;
    var codex_buf: [512]u8 = undefined;
    const codex = @import("ai.zig").findCodex(io, &codex_buf, home);
    if (codex.len == 0) return error.CodexNotFound;
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    var nonce: [16]u8 = undefined;
    io.random(&nonce);
    const name = try std.fmt.allocPrint(arena, "nanolight_codex_{x}", .{&nonce});
    const script_path = try std.fmt.allocPrint(arena, "/tmp/{s}.sh", .{name});
    const config_dir = try std.fs.path.join(arena, &.{ home, config_dir_name });
    const filename = try std.fmt.allocPrint(arena, "{s}.toml", .{name});
    const config_path = try std.fs.path.join(arena, &.{ config_dir, filename });
    const dir = try std.fmt.allocPrint(arena, "{s}" ++ workdir, .{home});
    const cwd = std.Io.Dir.cwd();
    try cwd.createDirPath(io, dir);
    try cwd.createDirPath(io, config_dir);

    var script: std.Io.Writer.Allocating = .init(arena);
    try script.writer.writeAll("/bin/rm -f -- \"$0\" ");
    try shellArg(&script.writer, config_path);
    try script.writer.writeAll("\nexec ");
    try codexCommand(&script.writer, codex, question, images);
    try script.writer.writeByte('\n');

    var config_text: std.Io.Writer.Allocating = .init(arena);
    try config_text.writer.writeAll("name = \"Codex\"\n[[panes]]\nid = \"main\"\ntype = \"terminal\"\ndirectory = ");
    try tomlString(&config_text.writer, dir);
    try config_text.writer.print("\ncommands = [\"/bin/sh {s}\"]\nis_focused = true\n", .{script_path});

    try writePrivate(io, script_path, script.written());
    errdefer cwd.deleteFile(io, script_path) catch {};
    try writePrivate(io, config_path, config_text.written());
    errdefer cwd.deleteFile(io, config_path) catch {};
    const url = try std.fmt.allocPrint(arena, "warp://tab_config/{s}", .{name});
    try openTab(arena, io, url);
}

/// `codex -i <image>… -- <question>`, every value a literal argument.
fn codexCommand(w: *std.Io.Writer, codex: []const u8, question: []const u8, images: []const []const u8) !void {
    try shellArg(w, codex);
    for (images) |p| {
        try w.writeAll(" -i ");
        try shellArg(w, p);
    }
    if (question.len == 0) return;
    try w.writeAll(" -- ");
    try shellArg(w, question);
}

test "images are attached as literal paths before the question" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try codexCommand(&out.writer, "/bin/codex", "what's this?", &.{ "/tmp/a b.png", "/tmp/$(x).png" });
    try std.testing.expectEqualStrings("'/bin/codex' -i '/tmp/a b.png' -i '/tmp/$(x).png' -- 'what'\\''s this?'", out.written());
    out.clearRetainingCapacity();
    try codexCommand(&out.writer, "/bin/codex", "", &.{"/tmp/a.png"});
    try std.testing.expectEqualStrings("'/bin/codex' -i '/tmp/a.png'", out.written());
}

fn shellArg(w: *std.Io.Writer, arg: []const u8) !void {
    try w.writeByte('\'');
    for (arg) |byte| {
        if (byte == '\'') try w.writeAll("'\\''") else try w.writeByte(byte);
    }
    try w.writeByte('\'');
}

fn writePrivate(io: std.Io, path: []const u8, text: []const u8) !void {
    const file = try std.Io.Dir.createFileAbsolute(io, path, .{ .exclusive = true, .permissions = .fromMode(0o600) });
    defer file.close(io);
    errdefer std.Io.Dir.deleteFileAbsolute(io, path) catch {};
    try file.writeStreamingAll(io, text);
}

test "Codex prompt remains a literal shell argument" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try shellArg(&out.writer, "what's \"$HOME\"?\n{{example}}");
    try std.testing.expectEqualStrings("'what'\\''s \"$HOME\"?\n{{example}}'", out.written());
}

fn tomlString(w: *std.Io.Writer, s: []const u8) !void {
    try w.writeByte('"');
    for (s) |ch| switch (ch) {
        '"' => try w.writeAll("\\\""),
        '\\' => try w.writeAll("\\\\"),
        '\t' => try w.writeAll("\\t"),
        0...8, 10...0x1f, 0x7f => try w.print("\\u{x:0>4}", .{ch}),
        else => try w.writeByte(ch),
    };
    try w.writeByte('"');
}

test "TOML escaping keeps a directory from adding configuration fields" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try tomlString(&out.writer, "/Users/quote\"and\\slash\ncommands = [\"bad\"]\t\r\x01");
    try std.testing.expectEqualStrings("\"/Users/quote\\\"and\\\\slash\\u000acommands = [\\\"bad\\\"]\\t\\u000d\\u0001\"", out.written());
}
