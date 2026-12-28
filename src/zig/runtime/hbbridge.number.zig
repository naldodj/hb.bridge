const std = @import("std");

// Fixed-width return values shared with includes/hbbridge.native.abi.h.
const NativeStatus = enum(i32) {
    ok = 0,
    invalid_argument = 1,
    buffer_too_small = 2,
    invalid_value = 3,
};

// Ryu emits a locale-independent shortest representation of the received f64.
// Buffers belong to C; no allocation or process/thread state crosses this ABI.
export fn HBBridgeNumberFormatV1(value: f64, output: [*c]u8, capacity: usize, written: [*c]usize) callconv(.c) NativeStatus {
    if (output == null or written == null) return .invalid_argument;
    if (!std.math.isFinite(value)) return .invalid_value;

    // Render privately so even a short exact fit works and failure never
    // commits a partial token or changes the caller's byte count.
    var scratch: [std.fmt.float.bufferSize(.scientific, f64)]u8 = undefined;
    const result = std.fmt.float.render(&scratch, value, .{ .mode = .scientific }) catch return .buffer_too_small;
    if (result.len > capacity) return .buffer_too_small;
    @memcpy(output[0..result.len], result);
    written[0] = result.len;
    return .ok;
}

export fn HBBridgeNumberParseV1(input: [*c]const u8, length: usize, output: [*c]f64) callconv(.c) NativeStatus {
    if (input == null or output == null or length == 0) return .invalid_argument;
    const value = std.fmt.parseFloat(f64, input[0..length]) catch return .invalid_value;
    if (!std.math.isFinite(value)) return .invalid_value;
    // Reject nonzero underflow as well as overflow. An explicit -0 stays -0.
    if (value == 0) {
        for (input[0..length]) |digit| {
            if (digit == 'e' or digit == 'E') break;
            if (digit >= '1' and digit <= '9') return .invalid_value;
        }
    }
    output[0] = value;
    return .ok;
}

test "finite doubles format and parse without losing a bit" {
    const values = [_]f64{ 123.4567, 0.1, 1.2345678901234567, 1.0e-100, 1.0e100, std.math.floatMin(f64), std.math.floatMax(f64), @bitCast(@as(u64, 1)), -0.0 };
    var buffer: [64]u8 = undefined;

    var parsed: f64 = undefined;
    var length: usize = undefined;

    for (values) |value| {
        try std.testing.expectEqual(NativeStatus.ok, HBBridgeNumberFormatV1(value, &buffer, buffer.len, &length));
        try std.testing.expect(length != 0);
        try std.testing.expectEqual(NativeStatus.ok, HBBridgeNumberParseV1(&buffer, length, &parsed));
        try std.testing.expectEqual(@as(u64, @bitCast(value)), @as(u64, @bitCast(parsed)));
    }
}

test "format accepts an exact fit and commits only on success" {
    const sentinel = [_]u8{'#'} ** 8;
    var buffer = sentinel;
    var length: usize = 77;
    try std.testing.expectEqual(NativeStatus.invalid_argument, HBBridgeNumberFormatV1(1, null, buffer.len, &length));
    try std.testing.expectEqual(NativeStatus.invalid_argument, HBBridgeNumberFormatV1(1, &buffer, buffer.len, null));
    try std.testing.expectEqual(NativeStatus.invalid_value, HBBridgeNumberFormatV1(std.math.inf(f64), &buffer, buffer.len, &length));
    try std.testing.expectEqual(NativeStatus.invalid_value, HBBridgeNumberFormatV1(std.math.nan(f64), &buffer, buffer.len, &length));
    try std.testing.expectEqual(NativeStatus.buffer_too_small, HBBridgeNumberFormatV1(1, &buffer, 0, &length));
    try std.testing.expectEqual(NativeStatus.buffer_too_small, HBBridgeNumberFormatV1(1, &buffer, 2, &length));
    try std.testing.expectEqual(sentinel, buffer);
    try std.testing.expectEqual(@as(usize, 77), length);
    try std.testing.expectEqual(NativeStatus.ok, HBBridgeNumberFormatV1(1, &buffer, 3, &length));
    try std.testing.expectEqual(@as(usize, 3), length);
    try std.testing.expectEqualStrings("1e0#####", &buffer);
}

test "invalid input, nonfinite and underflow values leave the result unchanged" {
    var parsed: f64 = 42.5;
    try std.testing.expectEqual(NativeStatus.invalid_argument, HBBridgeNumberParseV1(null, 1, &parsed));
    try std.testing.expectEqual(NativeStatus.invalid_argument, HBBridgeNumberParseV1("", 0, &parsed));
    try std.testing.expectEqual(NativeStatus.invalid_argument, HBBridgeNumberParseV1("1", 1, null));
    for ([_][]const u8{ "1e999", "1e-999", "nan", "1e", "1x" }) |invalid| {
        try std.testing.expectEqual(NativeStatus.invalid_value, HBBridgeNumberParseV1(invalid.ptr, invalid.len, &parsed));
        try std.testing.expectEqual(@as(f64, 42.5), parsed);
    }
}
