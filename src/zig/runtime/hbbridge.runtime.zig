const NativeStatus = @import("hbbridge.native.abi.zig").NativeStatus;

comptime {
    _ = @import("hbbridge.number.zig");
    _ = @import("hbbridge.credentials.zig");
}

const health_response = "{\"success\": true, \"message\": \"hbBridge Zig Engine Active\"}";

export fn HBBridgeZigDispatchV1(input: [*c]const u8, length: usize, result: [*c][*c]const u8, result_length: [*c]usize) callconv(.c) NativeStatus {
    if ((input == null and length != 0) or result == null or result_length == null) return .invalid_argument;

    // Health is independent of the request bytes. The borrowed reply is static.
    result[0] = health_response.ptr;
    result_length[0] = health_response.len;
    return .ok;
}
