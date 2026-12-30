// Fixed-width return values shared with includes/hbbridge.native.abi.h.
pub const NativeStatus = enum(i32) {
    ok = 0,
    invalid_argument = 1,
    buffer_too_small = 2,
    invalid_value = 3,
};
