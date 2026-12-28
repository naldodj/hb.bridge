/* Released to Public Domain. */
#include "hbapi.h"
#include "hbbridge.native.abi.h"
#include <stdint.h>
#include <string.h>

/* Construct exact IEEE-754 inputs independently of either JSON parser. */
HB_FUNC( HBBRIDGEJSONTESTDOUBLE )
{
    const char * text = hb_parc( 1 );

    double value;

    int index;

    uint64_t bits = 0;
    if( text == NULL || hb_parclen( 1 ) != 16 )
    {
        hb_ret();
        return;
    }
    for( index = 0; index < 16; ++index )
    {
        unsigned char digit = ( unsigned char ) text[ index ];
        bits = ( bits << 4 ) | ( digit >= 'A' ? digit - 'A' + 10 : digit - '0' );
    }
    memcpy( &value, &bits, sizeof( value ) );
    hb_retndlen( value, 0, hb_parnidef( 2, 0 ) );
}

HB_FUNC( HBBRIDGEJSONTESTSAME )
{
    double first = hb_parnd( 1 ), second = hb_parnd( 2 );
    hb_retl( memcmp( &first, &second, sizeof( first ) ) == 0 );
}

HB_FUNC( HBBRIDGEJSONTESTNATIVECONTRACT )
{
    hb_retl( HBBRIDGE_NATIVE_ABI_VERSION == 1 && HBBRIDGE_NATIVE_NUMBER_BUFFER_V1 == 64 &&
            sizeof( HBBridgeNativeStatus ) == sizeof( int32_t ) &&
            HBBRIDGE_NATIVE_OK == 0 && HBBRIDGE_NATIVE_INVALID_ARGUMENT == 1 &&
            HBBRIDGE_NATIVE_BUFFER_TOO_SMALL == 2 && HBBRIDGE_NATIVE_INVALID_VALUE == 3 );
}

/* Caller-owned storage is independent for every invocation, including MT workers. */
HB_FUNC( HBBRIDGEJSONTESTNATIVEROUNDTRIP )
{
    char full[ HBBRIDGE_NATIVE_NUMBER_BUFFER_V1 + 1 ], exact[ sizeof( full ) ];

    double value = hb_parnd( 1 ), parsed = 0.0;

    size_t length = 0, written = 0;

    memset( full, '#', sizeof( full ) );
    memset( exact, '#', sizeof( exact ) );
    hb_retl( HBBridgeNumberFormatV1( value, full, sizeof( full ) - 1, &length ) == HBBRIDGE_NATIVE_OK &&
            length > 0 && length < sizeof( full ) &&
            memcmp( full + length, exact + length, sizeof( full ) - length ) == 0 &&
            HBBridgeNumberFormatV1( value, exact, length, &written ) == HBBRIDGE_NATIVE_OK &&
            written == length && memcmp( full, exact, sizeof( full ) ) == 0 &&
            HBBridgeNumberParseV1( exact, written, &parsed ) == HBBRIDGE_NATIVE_OK &&
            memcmp( &parsed, &value, sizeof( value ) ) == 0 );
}

HB_FUNC( HBBRIDGEJSONTESTNATIVEFORMATERRORS )
{
    char buffer[ HBBRIDGE_NATIVE_NUMBER_BUFFER_V1 ], original[ sizeof( buffer ) ], reference[ sizeof( buffer ) ];

    double nonfinite = hb_parnd( 1 );

    size_t length = 0, written = SIZE_MAX;

    memset( original, '#', sizeof( original ) );
    memcpy( buffer, original, sizeof( buffer ) );
    hb_retl( HBBridgeNumberFormatV1( 12.5, NULL, sizeof( buffer ), &written ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT &&
            written == SIZE_MAX &&
            HBBridgeNumberFormatV1( 12.5, buffer, sizeof( buffer ), NULL ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT &&
            memcmp( buffer, original, sizeof( buffer ) ) == 0 &&
            HBBridgeNumberFormatV1( nonfinite, buffer, sizeof( buffer ), &written ) == HBBRIDGE_NATIVE_INVALID_VALUE &&
            written == SIZE_MAX && memcmp( buffer, original, sizeof( buffer ) ) == 0 &&
            HBBridgeNumberFormatV1( 12.5, buffer, 0, &written ) == HBBRIDGE_NATIVE_BUFFER_TOO_SMALL &&
            written == SIZE_MAX && memcmp( buffer, original, sizeof( buffer ) ) == 0 &&
            HBBridgeNumberFormatV1( 12.5, reference, sizeof( reference ), &length ) == HBBRIDGE_NATIVE_OK &&
            length > 1 && length <= sizeof( buffer ) &&
            HBBridgeNumberFormatV1( 12.5, buffer, length - 1, &written ) == HBBRIDGE_NATIVE_BUFFER_TOO_SMALL &&
            written == SIZE_MAX && memcmp( buffer, original, sizeof( buffer ) ) == 0 );
}

HB_FUNC( HBBRIDGEJSONTESTNATIVEPARSE )
{
    const char input[] = { '-', '0', 'x' };

    double parsed = 12.5, negativeZero = -0.0;

    hb_retl( HBBridgeNumberParseV1( NULL, 2, &parsed ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT && parsed == 12.5 &&
            HBBridgeNumberParseV1( input, 0, &parsed ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT && parsed == 12.5 &&
            HBBridgeNumberParseV1( input, 2, NULL ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT &&
            HBBridgeNumberParseV1( input, sizeof( input ), &parsed ) == HBBRIDGE_NATIVE_INVALID_VALUE && parsed == 12.5 &&
            HBBridgeNumberParseV1( input, 2, &parsed ) == HBBRIDGE_NATIVE_OK &&
            memcmp( &parsed, &negativeZero, sizeof( parsed ) ) == 0 );
}

HB_FUNC( HBBRIDGEJSONTESTNATIVEINVALID )
{
    double parsed = 12.5;

    hb_retl( HBBridgeNumberParseV1( hb_parc( 1 ), hb_parclen( 1 ), &parsed ) == HBBRIDGE_NATIVE_INVALID_VALUE &&
            parsed == 12.5 );
}
