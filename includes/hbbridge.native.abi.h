/* Released to Public Domain. */
#ifndef HBBRIDGE_NATIVE_ABI_H
#define HBBRIDGE_NATIVE_ABI_H

#include <stddef.h>
#include <stdint.h>

#define HBBRIDGE_NATIVE_ABI_VERSION 1
#define HBBRIDGE_NATIVE_NUMBER_BUFFER_V1 64

typedef int32_t HBBridgeNativeStatus;
enum
{
    HBBRIDGE_NATIVE_OK = 0,
    HBBRIDGE_NATIVE_INVALID_ARGUMENT = 1,
    HBBRIDGE_NATIVE_BUFFER_TOO_SMALL = 2,
    HBBRIDGE_NATIVE_INVALID_VALUE = 3
};

#ifdef __cplusplus
extern "C" {
#endif

/* Caller-supplied pointers must be aligned, valid for the declared byte
 * ranges or scalar types, and mutually non-overlapping. No caller pointers
 * are retained. All outputs remain unchanged on failure. NULL arguments
 * return INVALID_ARGUMENT except where explicitly allowed. */

/* Health accepts arbitrary bytes, including embedded NULs, and currently
 * ignores their contents. Input may be NULL only for zero length. Both
 * output pointers are required. On success, borrow the immutable static
 * response for the lifetime of the linked module. Never free it. Use the
 * returned byte count only. No terminator is required in either direction. */
HBBridgeNativeStatus HBBridgeZigDispatchV1( const char * input, size_t length,
                                           const char ** result, size_t * resultLength );

/* Write a finite binary64 value in ASCII scientific notation with the
 * shortest round-trip significand into caller-owned storage and return
 * its byte count via written. No trailing NUL is written. Exact fits
 * succeed. Nonfinite values return INVALID_VALUE. Insufficient capacity
 * returns BUFFER_TOO_SMALL. HBBRIDGE_NATIVE_NUMBER_BUFFER_V1 always suffices. */
HBBridgeNativeStatus HBBridgeNumberFormatV1( double value, char * output,
                                            size_t capacity, size_t * written );

/* Parse exactly length bytes, preserving signed zero. Zero length returns
 * INVALID_ARGUMENT. Malformed input, nonfinite values, overflow and nonzero
 * underflow to zero return INVALID_VALUE. JSON syntax is checked by the caller. */
HBBridgeNativeStatus HBBridgeNumberParseV1( const char * input, size_t length,
                                            double * value );

#ifdef __cplusplus
}
#endif

#endif
