//! Tests of linux/fcx_xkb_table.c: which key (and Shift/AltGr) types a
//! character in a few xkb layouts. They read xkeyboard-config's files, so
//! they need it installed (it comes with libxkbcommon on desktops).
const std = @import("std");
const c = @import("c");

/// The key a character is expected on.
const Key = struct { code: u16, shift: bool = false, altgr: bool = false };

/// Runs `f` with the table of `layout`.
fn withTable(layout: [:0]const u8, f: fn (*c.fcx_xkb_table) anyerror!void) !void {
    const ctx = c.xkb_context_new(c.XKB_CONTEXT_NO_FLAGS) orelse return error.NoXkbContext;
    defer c.xkb_context_unref(ctx);
    const table = c.fcx_xkb_table_new(ctx, layout.ptr) orelse return error.LayoutNotLoaded;
    defer c.fcx_xkb_table_free(table);
    try f(table);
}

/// Fails unless `char` is typed by `want`.
fn expectKey(table: *c.fcx_xkb_table, char: u21, want: Key) !void {
    const k = c.fcx_xkb_table_find(table, char) orelse {
        std.debug.print("U+{X:0>4} not found\n", .{char});
        return error.TestExpectedEqual;
    };
    try std.testing.expectEqual(want.code, k.*.keycode);
    try std.testing.expectEqual(want.shift, k.*.shift != 0);
    try std.testing.expectEqual(want.altgr, k.*.altgr != 0);
}

/// Fails if the layout can type `char`.
fn expectMissing(table: *c.fcx_xkb_table, char: u21) !void {
    try std.testing.expect(c.fcx_xkb_table_find(table, char) == null);
}

test "us" {
    try withTable("us", struct {
        fn f(t: *c.fcx_xkb_table) !void {
            try expectKey(t, 'a', .{ .code = c.KEY_A });
            try expectKey(t, 'A', .{ .code = c.KEY_A, .shift = true });
            try expectKey(t, '1', .{ .code = c.KEY_1 });
            try expectKey(t, '!', .{ .code = c.KEY_1, .shift = true });
            try expectKey(t, '@', .{ .code = c.KEY_2, .shift = true });
            try expectKey(t, ' ', .{ .code = c.KEY_SPACE });
            try expectMissing(t, 'é');
            try expectMissing(t, '€');
        }
    }.f);
}

test "it" {
    try withTable("it", struct {
        fn f(t: *c.fcx_xkb_table) !void {
            try expectKey(t, 'è', .{ .code = c.KEY_LEFTBRACE });
            try expectKey(t, 'é', .{ .code = c.KEY_LEFTBRACE, .shift = true });
            try expectKey(t, '#', .{ .code = c.KEY_APOSTROPHE, .altgr = true });
            try expectKey(t, '€', .{ .code = c.KEY_E, .altgr = true });
            // '@' is on AltGr in Italian (AltGr+ò, and AltGr+Q in xkb).
            const at = c.fcx_xkb_table_find(t, '@') orelse return error.TestExpectedEqual;
            try std.testing.expect(at.*.altgr != 0 and at.*.shift == 0);
        }
    }.f);
}

test "de" {
    try withTable("de", struct {
        fn f(t: *c.fcx_xkb_table) !void {
            try expectKey(t, 'z', .{ .code = c.KEY_Y });
            try expectKey(t, 'y', .{ .code = c.KEY_Z });
            try expectKey(t, '@', .{ .code = c.KEY_Q, .altgr = true });
            try expectKey(t, '€', .{ .code = c.KEY_E, .altgr = true });
        }
    }.f);
}

test "fr" {
    try withTable("fr", struct {
        fn f(t: *c.fcx_xkb_table) !void {
            try expectKey(t, 'a', .{ .code = c.KEY_Q });
            try expectKey(t, '1', .{ .code = c.KEY_1, .shift = true });
        }
    }.f);
}

test "layout with variant" {
    try withTable("de(nodeadkeys)", struct {
        fn f(t: *c.fcx_xkb_table) !void {
            try expectKey(t, 'z', .{ .code = c.KEY_Y });
        }
    }.f);
}

test "bad layouts give null" {
    const ctx = c.xkb_context_new(c.XKB_CONTEXT_NO_FLAGS) orelse return error.NoXkbContext;
    defer c.xkb_context_unref(ctx);
    for ([_][:0]const u8{ "nope", "us(nope)", "", "us(", "us)", "(intl)", "us,it", "../us", "us(intl", "us(in(tl))" }) |layout| {
        if (c.fcx_xkb_table_new(ctx, layout.ptr)) |t| {
            c.fcx_xkb_table_free(t);
            std.debug.print("layout {s} should not load\n", .{layout});
            return error.TestUnexpectedResult;
        }
    }
}
