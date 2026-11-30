//! ⌘V's images on the Mac: image files copied in the Finder, else a
//! picture's PNG or TIFF (saved as PNG). Text on the clipboard wins, so a
//! copied cell or paragraph that also carries a picture pastes as words.
const std = @import("std");
const objc = @import("nanoui").objc;
const attach = @import("attach.zig");

/// NSBitmapImageFileTypePNG
const png_type: objc.NSUInteger = 4;

pub fn paste(a: *attach.Attachments) bool {
    const pool = objc.Pool.push();
    defer pool.pop();
    const pb = objc.msg(objc.Object, objc.class("NSPasteboard"), "generalPasteboard", .{});
    const classes = objc.msg(objc.Object, objc.class("NSArray"), "arrayWithObject:", .{objc.class("NSURL")});
    const yes = objc.msg(objc.Object, objc.class("NSNumber"), "numberWithBool:", .{objc.YES});
    const options = objc.msg(objc.Object, objc.class("NSDictionary"), "dictionaryWithObject:forKey:", .{ yes, objc.nsString("NSPasteboardURLReadingFileURLsOnlyKey") });
    if (objc.msg(?objc.Object, pb, "readObjectsForClasses:options:", .{ classes, options })) |urls| {
        const n = objc.msg(objc.NSUInteger, urls, "count", .{});
        if (n > 0) {
            // Files: the images among them; others paste as their names.
            var took = false;
            for (0..n) |i| {
                const url = objc.msg(objc.Object, urls, "objectAtIndex:", .{@as(objc.NSUInteger, i)});
                const path = objc.fromNSString(objc.msg(?objc.Object, url, "path", .{}));
                if (attach.isImagePath(path)) took = a.addFile(path) or took;
            }
            return took;
        }
    }
    const types = objc.msg(?objc.Object, pb, "types", .{}) orelse return false;
    if (objc.msg(objc.BOOL, types, "containsObject:", .{objc.nsString("public.utf8-plain-text")})) return false;
    const data = if (objc.msg(objc.BOOL, types, "containsObject:", .{objc.nsString("public.png")}))
        objc.msg(?objc.Object, pb, "dataForType:", .{objc.nsString("public.png")})
    else if (objc.msg(objc.BOOL, types, "containsObject:", .{objc.nsString("public.tiff")})) tiff: {
        const tiff = objc.msg(?objc.Object, pb, "dataForType:", .{objc.nsString("public.tiff")}) orelse return false;
        const rep = objc.msg(?objc.Object, objc.class("NSBitmapImageRep"), "imageRepWithData:", .{tiff}) orelse return false;
        const props = objc.msg(objc.Object, objc.class("NSDictionary"), "dictionary", .{});
        break :tiff objc.msg(?objc.Object, rep, "representationUsingType:properties:", .{ png_type, props });
    } else null;
    const d = data orelse return false;
    const len = objc.msg(objc.NSUInteger, d, "length", .{});
    if (len == 0 or len > attach.max_bytes) return false;
    const bytes = objc.msg(?[*]const u8, d, "bytes", .{}) orelse return false;
    const png = a.gpa.dupe(u8, bytes[0..len]) catch return false;
    return a.addPng(png);
}
