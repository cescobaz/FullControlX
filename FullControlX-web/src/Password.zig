//! The shared secret that prefixes every route: `/<password>/info`,
//! `/<password>/ws`. Whoever knows the URL can drive the mouse and keyboard,
//! so the password is what keeps other devices on the network out.
//!
//! Only a SHA-256 digest is compared, in constant time, so the check leaks
//! neither the password's bytes nor its length through timing.
const std = @import("std");
const Io = std.Io;
const Sha256 = std.crypto.hash.sha2.Sha256;

const Password = @This();

/// The password as it appears in URLs.
text: []const u8,
/// SHA-256 of `text`, what `matches` compares.
digest: [Sha256.digest_length]u8,

/// Random bytes in a generated password: 128 bits.
const random_len = 16;
/// The length of a generated password, in characters.
pub const generated_len = std.base64.url_safe_no_pad.Encoder.calcSize(random_len);

/// Uses `text` as is. It must be URL-safe (see `isValid`).
pub fn fromText(text: []const u8) error{InvalidPassword}!Password {
    if (!isValid(text)) return error.InvalidPassword;
    var digest: [Sha256.digest_length]u8 = undefined;
    Sha256.hash(text, &digest, .{});
    return .{ .text = text, .digest = digest };
}

/// A random password, base64url without padding, written into `buf`.
pub fn generate(io: Io, buf: *[generated_len]u8) !Password {
    var bytes: [random_len]u8 = undefined;
    try io.randomSecure(&bytes);
    _ = std.base64.url_safe_no_pad.Encoder.encode(buf, &bytes);
    return fromText(buf) catch unreachable;
}

/// The length of the longest password allowed.
pub const max_len = 128;

/// 1 to max_len RFC 3986 unreserved characters, so the password never
/// needs percent-encoding in a URL path.
pub fn isValid(text: []const u8) bool {
    if (text.len == 0 or text.len > max_len) return false;
    for (text) |ch| switch (ch) {
        'A'...'Z', 'a'...'z', '0'...'9', '-', '.', '_', '~' => {},
        else => return false,
    };
    return true;
}

/// Whether `candidate` is the password. Takes the same time wherever they
/// differ.
pub fn matches(self: *const Password, candidate: []const u8) bool {
    var digest: [Sha256.digest_length]u8 = undefined;
    Sha256.hash(candidate, &digest, .{});
    var diff: u8 = 0;
    for (digest, self.digest) |a, b| diff |= a ^ b;
    return diff == 0;
}

/// Splits `/<password>/<rest>` and returns `/<rest>` when the password
/// matches; null otherwise (wrong password, or no `/<password>/` prefix).
pub fn route(self: *const Password, path: []const u8) ?[]const u8 {
    if (path.len == 0 or path[0] != '/') return null;
    const end = std.mem.indexOfScalarPos(u8, path, 1, '/') orelse return null;
    if (!self.matches(path[1..end])) return null;
    return path[end..];
}

test "isValid" {
    try std.testing.expect(isValid("abc-DEF_09.~"));
    try std.testing.expect(!isValid(""));
    try std.testing.expect(!isValid("a/b"));
    try std.testing.expect(!isValid("a b"));
    try std.testing.expect(!isValid("a%20"));
    const longest: [max_len]u8 = @splat('a');
    const too_long: [max_len + 1]u8 = @splat('a');
    try std.testing.expect(isValid(&longest));
    try std.testing.expect(!isValid(&too_long));
}

test "matches" {
    const p = try fromText("s3cret");
    try std.testing.expect(p.matches("s3cret"));
    try std.testing.expect(!p.matches("s3cre"));
    try std.testing.expect(!p.matches("s3cretX"));
    try std.testing.expect(!p.matches(""));
}

test "route" {
    const p = try fromText("pw");
    try std.testing.expectEqualStrings("/info", p.route("/pw/info").?);
    try std.testing.expectEqualStrings("/ws", p.route("/pw/ws").?);
    try std.testing.expectEqualStrings("/", p.route("/pw/").?);
    try std.testing.expect(p.route("/pw") == null);
    try std.testing.expect(p.route("/info") == null);
    try std.testing.expect(p.route("/nope/info") == null);
    try std.testing.expect(p.route("//info") == null);
    try std.testing.expect(p.route("") == null);
}

test "generate" {
    var a_buf: [generated_len]u8 = undefined;
    var b_buf: [generated_len]u8 = undefined;
    const a = try generate(std.testing.io, &a_buf);
    const b = try generate(std.testing.io, &b_buf);
    try std.testing.expectEqual(@as(usize, 22), a.text.len);
    try std.testing.expect(isValid(a.text));
    try std.testing.expect(!std.mem.eql(u8, a.text, b.text));
}
