//! Images attached to the query for Ask Codex: pasted (saved as PNG in a
//! private folder) or dropped (the file itself). Each keeps its bytes for
//! the thumbnail. A pasted image is deleted when it is removed, unless it
//! was handed to Codex, which may still be reading it; `sweep` takes those
//! once they are a day old.
const std = @import("std");

pub const max = 4;
/// Larger files are not attached (Codex would refuse them too).
pub const max_bytes = 20 << 20;
const max_path = 1024;
const stale_s = 24 * 60 * 60;

pub const Image = struct {
    path_buf: [max_path]u8 = undefined,
    path_len: usize = 0,
    /// A file this folder made, removed with the attachment.
    owned: bool = false,
    bytes: []u8 = &.{},
    id: u64 = 0,

    pub fn path(im: *const Image) []const u8 {
        return im.path_buf[0..im.path_len];
    }
};

pub const Attachments = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    /// The private folder for pasted images; empty: pasting is off.
    dir: []const u8 = "",
    items: [max]Image = undefined,
    n: usize = 0,
    next_id: u64 = 1,

    pub fn slice(a: *const Attachments) []const Image {
        return a.items[0..a.n];
    }

    /// The paths, in order, for a handoff.
    pub fn paths(a: *const Attachments, out: *[max][]const u8) []const []const u8 {
        for (a.slice(), 0..) |*im, i| out[i] = im.path();
        return out[0..a.n];
    }

    /// Attach an image file as it is. False when it isn't one, is too
    /// large, or there's no room.
    pub fn addFile(a: *Attachments, file: []const u8) bool {
        if (a.n == max or file.len == 0 or file.len > max_path or !isImagePath(file)) return false;
        for (a.slice()) |*im| if (std.mem.eql(u8, im.path(), file)) return false;
        const bytes = std.Io.Dir.cwd().readFileAlloc(a.io, file, a.gpa, .limited(max_bytes)) catch return false;
        a.push(file, bytes, false);
        return true;
    }

    /// Save PNG bytes (taken, gpa-owned) in the private folder and attach them.
    pub fn addPng(a: *Attachments, png: []u8) bool {
        if (a.n == max or a.dir.len == 0 or png.len == 0 or png.len > max_bytes) {
            a.gpa.free(png);
            return false;
        }
        a.sweep();
        var nonce: [8]u8 = undefined;
        a.io.random(&nonce);
        var buf: [max_path]u8 = undefined;
        const file = std.fmt.bufPrint(&buf, "{s}/{x}.png", .{ a.dir, &nonce }) catch {
            a.gpa.free(png);
            return false;
        };
        writePrivate(a.io, a.dir, file, png) catch {
            a.gpa.free(png);
            return false;
        };
        a.push(file, png, true);
        return true;
    }

    fn push(a: *Attachments, file: []const u8, bytes: []u8, owned: bool) void {
        const im = &a.items[a.n];
        im.* = .{ .bytes = bytes, .owned = owned, .id = a.next_id, .path_len = file.len };
        @memcpy(im.path_buf[0..file.len], file);
        a.next_id += 1;
        a.n += 1;
    }

    pub fn removeLast(a: *Attachments) void {
        if (a.n > 0) a.removeAt(a.n - 1);
    }

    pub fn removeAt(a: *Attachments, i: usize) void {
        if (i >= a.n) return;
        a.release(&a.items[i]);
        std.mem.copyForwards(Image, a.items[i .. a.n - 1], a.items[i + 1 .. a.n]);
        a.n -= 1;
    }

    /// Codex reads the files from here on: they stay shown, but are no
    /// longer deleted with the attachment.
    pub fn keepFiles(a: *Attachments) void {
        for (a.items[0..a.n]) |*im| im.owned = false;
    }

    pub fn clear(a: *Attachments) void {
        while (a.n > 0) a.removeLast();
    }

    /// Codex has the files now: forget them without deleting them.
    pub fn handOff(a: *Attachments) void {
        a.keepFiles();
        a.clear();
    }

    fn release(a: *Attachments, im: *Image) void {
        if (im.owned) std.Io.Dir.deleteFileAbsolute(a.io, im.path()) catch {};
        a.gpa.free(im.bytes);
        im.* = .{};
    }

    /// Pasted images handed off more than a day ago.
    pub fn sweep(a: *Attachments) void {
        if (a.dir.len == 0) return;
        var d = std.Io.Dir.cwd().openDir(a.io, a.dir, .{ .iterate = true }) catch return;
        defer d.close(a.io);
        const now = std.Io.Clock.real.now(a.io).toSeconds();
        var it = d.iterate();
        while (it.next(a.io) catch null) |e| {
            if (e.kind != .file or !std.mem.endsWith(u8, e.name, ".png")) continue;
            const st = d.statFile(a.io, e.name, .{}) catch continue;
            if (now - st.mtime.toSeconds() < stale_s) continue;
            var live = false;
            for (a.slice()) |*im| live = live or std.mem.eql(u8, std.fs.path.basename(im.path()), e.name);
            if (!live) d.deleteFile(a.io, e.name) catch {};
        }
    }

    pub fn deinit(a: *Attachments) void {
        a.clear();
    }
};

fn writePrivate(io: std.Io, dir: []const u8, file: []const u8, bytes: []const u8) !void {
    const d = try std.Io.Dir.cwd().createDirPathOpen(io, dir, .{ .permissions = .fromMode(0o700) });
    defer d.close(io);
    try d.setPermissions(io, .fromMode(0o700));
    const f = try std.Io.Dir.createFileAbsolute(io, file, .{ .exclusive = true, .permissions = .fromMode(0o600) });
    defer f.close(io);
    errdefer std.Io.Dir.deleteFileAbsolute(io, file) catch {};
    try f.writeStreamingAll(io, bytes);
}

/// The kinds Codex reads.
pub fn isImagePath(p: []const u8) bool {
    const ext = std.fs.path.extension(p);
    for ([_][]const u8{ ".png", ".jpg", ".jpeg", ".gif", ".webp" }) |e| if (std.ascii.eqlIgnoreCase(ext, e)) return true;
    return false;
}

/// A dropped `file://` URL's path, percent-decoded into `buf`.
pub fn filePath(buf: []u8, url: []const u8) ?[]const u8 {
    const prefix = "file://";
    if (!std.mem.startsWith(u8, url, prefix)) return null;
    var rest = url[prefix.len..];
    if (std.mem.startsWith(u8, rest, "localhost/")) rest = rest["localhost".len..];
    if (rest.len == 0 or rest[0] != '/') return null;
    var n: usize = 0;
    var i: usize = 0;
    while (i < rest.len) : (i += 1) {
        if (n == buf.len) return null;
        var ch = rest[i];
        if (ch == '%') {
            if (i + 2 >= rest.len) return null;
            ch = std.fmt.parseInt(u8, rest[i + 1 .. i + 3], 16) catch return null;
            i += 2;
        }
        if (ch == 0) return null;
        buf[n] = ch;
        n += 1;
    }
    if (n > 1 and buf[n - 1] == '/') return null;
    return buf[0..n];
}

test "dropped file URLs decode to paths" {
    var buf: [256]u8 = undefined;
    try std.testing.expectEqualStrings("/Users/a/My Pic.PNG", filePath(&buf, "file:///Users/a/My%20Pic.PNG").?);
    try std.testing.expectEqualStrings("/tmp/截图.png", filePath(&buf, "file:///tmp/%E6%88%AA%E5%9B%BE.png").?);
    try std.testing.expect(filePath(&buf, "https://x.com/a.png") == null);
    try std.testing.expect(filePath(&buf, "file:///tmp/%00.png") == null);
    try std.testing.expect(filePath(&buf, "file:///tmp/folder/") == null);
    try std.testing.expect(isImagePath("/a/b.JPG"));
    try std.testing.expect(!isImagePath("/a/b.pdf"));
}

test "pasted images are private, removed with the attachment, kept once handed off" {
    const t = std.testing;
    var tmp = t.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [max_path]u8 = undefined;
    const root = root_buf[0..try tmp.dir.realPath(t.io, &root_buf)];
    var dir_buf: [max_path]u8 = undefined;
    const dir = try std.fmt.bufPrint(&dir_buf, "{s}/images", .{root});
    var a: Attachments = .{ .gpa = t.allocator, .io = t.io, .dir = dir };
    defer a.deinit();

    try t.expect(a.addPng(try t.allocator.dupe(u8, "\x89PNG one")));
    try t.expect(a.addPng(try t.allocator.dupe(u8, "\x89PNG two")));
    var paths_buf: [max][]const u8 = undefined;
    const paths = a.paths(&paths_buf);
    try t.expectEqual(@as(usize, 2), paths.len);
    const st = try std.Io.Dir.cwd().statFile(t.io, paths[0], .{});
    try t.expectEqual(@as(std.posix.mode_t, 0o600), st.permissions.toMode() & 0o777);
    const dst = try std.Io.Dir.cwd().statFile(t.io, dir, .{});
    try t.expectEqual(@as(std.posix.mode_t, 0o700), dst.permissions.toMode() & 0o777);

    var second: [max_path]u8 = undefined;
    const second_path = second[0..paths[1].len];
    @memcpy(second_path, paths[1]);
    a.removeLast();
    try t.expectError(error.FileNotFound, std.Io.Dir.cwd().statFile(t.io, second_path, .{}));

    var first: [max_path]u8 = undefined;
    const first_path = first[0..a.items[0].path().len];
    @memcpy(first_path, a.items[0].path());
    a.handOff();
    try t.expectEqual(@as(usize, 0), a.n);
    _ = try std.Io.Dir.cwd().statFile(t.io, first_path, .{});
}

test "dropped files are attached as they are, never deleted" {
    const t = std.testing;
    var tmp = t.tmpDir(.{});
    defer tmp.cleanup();
    try tmp.dir.writeFile(t.io, .{ .sub_path = "shot.png", .data = "\x89PNG" });
    try tmp.dir.writeFile(t.io, .{ .sub_path = "notes.txt", .data = "hi" });
    var root_buf: [max_path]u8 = undefined;
    const root = root_buf[0..try tmp.dir.realPath(t.io, &root_buf)];
    var a: Attachments = .{ .gpa = t.allocator, .io = t.io };
    defer a.deinit();
    var buf: [max_path]u8 = undefined;
    const png = try std.fmt.bufPrint(&buf, "{s}/shot.png", .{root});
    try t.expect(a.addFile(png));
    try t.expect(!a.addFile(png)); // Once.
    var txt_buf: [max_path]u8 = undefined;
    try t.expect(!a.addFile(try std.fmt.bufPrint(&txt_buf, "{s}/notes.txt", .{root})));
    a.clear();
    _ = try tmp.dir.statFile(t.io, "shot.png", .{});
    // No folder for pasting: a pasted image is refused, its bytes freed.
    try t.expect(!a.addPng(try t.allocator.dupe(u8, "\x89PNG")));
}
