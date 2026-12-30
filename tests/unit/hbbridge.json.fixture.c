/* Released to Public Domain. */
#include "hbapi.h"
#include "hbthread.h"
#include "hbatomic.h"
#include "hbvm.h"
#include "hbbridge.native.abi.h"
#include <stdint.h>
#include <stdlib.h>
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

HB_FUNC( HBBRIDGEHEALTHTESTNATIVE )
{
    const char input[] = { 'a', 0, 'b' };
    const char * expected = hb_parc( 1 ), * first = NULL, * next = NULL;

    size_t length = hb_parclen( 1 ), firstLength = 0, nextLength = 0;

    /* Recheck the first borrowed span after dispatching a non-terminated input. */
    hb_retl( expected != NULL &&
            HBBridgeZigDispatchV1( NULL, 0, &first, &firstLength ) == HBBRIDGE_NATIVE_OK &&
            first != NULL && firstLength == length && memcmp( first, expected, length ) == 0 &&
            HBBridgeZigDispatchV1( input, sizeof( input ), &next, &nextLength ) == HBBRIDGE_NATIVE_OK &&
            next != NULL && nextLength == length && memcmp( next, expected, length ) == 0 &&
            memcmp( first, expected, length ) == 0 );
}

HB_FUNC( HBBRIDGEHEALTHTESTERRORS )
{
    const char * sentinel = "unchanged", * result = sentinel;

    size_t length = SIZE_MAX;

    hb_retl( HBBridgeZigDispatchV1( NULL, 1, &result, &length ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT &&
            result == sentinel && length == SIZE_MAX &&
            HBBridgeZigDispatchV1( "", 0, NULL, &length ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT &&
            length == SIZE_MAX &&
            HBBridgeZigDispatchV1( "", 0, &result, NULL ) == HBBRIDGE_NATIVE_INVALID_ARGUMENT &&
            result == sentinel );
}

typedef struct
{
    HB_COUNTER references;
    char request[ 65539 ];
    const char * result;
    size_t resultLength;
    HBBridgeNativeStatus status;
} HBBridgeHealthJob;

static void ReleaseHealthJob( HBBridgeHealthJob * job )
{
    if( HB_ATOM_DEC( &job->references ) == 0 )
        free( job );
}

/* Raw OS thread. Only the private copy, native ABI and atomic lifetime are available. */
static HB_THREAD_STARTFUNC( NativeHealthWorker )
{
    HBBridgeHealthJob * job = ( HBBridgeHealthJob * ) Cargo;

    size_t index;

    /* Health ignores input, so check the marker on both sides of the NUL here. */
    for( index = 2; index < sizeof( job->request ); ++index )
        if( job->request[ index ] != job->request[ 0 ] )
            break;
    if( index == sizeof( job->request ) && job->request[ 1 ] == '\0' )
    {
        job->status = HBBridgeZigDispatchV1( job->request, sizeof( job->request ),
            &job->result, &job->resultLength );
        job->request[ 0 ] = '\0';
    }
    ReleaseHealthJob( job );
    HB_THREAD_RAWEND
}

HB_FUNC( HBBRIDGEHEALTHTESTWORKER )
{
    char marker;

    HBBridgeHealthJob * job;

    HB_BOOL joined = HB_FALSE;
    HB_THREAD_HANDLE handle;
    HB_THREAD_ID id;

    if( hb_parclen( 1 ) != sizeof( job->request ) )
    {
        hb_ret();
        return;
    }
    job = ( HBBridgeHealthJob * ) malloc( sizeof( *job ) );
    if( job == NULL )
    {
        hb_ret();
        return;
    }

    memcpy( job->request, hb_parc( 1 ), sizeof( job->request ) );
    marker = job->request[ 0 ];
    /* Reserve one reference per side before creation, even if join later fails. */
    job->references = 2;
    job->status = HBBRIDGE_NATIVE_INVALID_ARGUMENT;
    job->result = NULL;
    job->resultLength = 0;

    hb_vmUnlock();
    handle = hb_threadCreate( &id, NativeHealthWorker, job );
    if( ! handle )
        ReleaseHealthJob( job );
    else
    {
        joined = hb_threadJoin( handle );
        if( ! joined )
            hb_threadDetach( handle );
    }
    hb_vmLock();

    /* Only a successful join publishes results. The borrowed span outlives the worker. */
    if( joined && job->request[ 0 ] == '\0' && job->request[ 2 ] == marker &&
        job->status == HBBRIDGE_NATIVE_OK && job->result != NULL &&
        ( uintmax_t ) job->resultLength < ( uintmax_t ) HB_SIZE_MAX &&
        ( uintmax_t ) job->resultLength <= ( uintmax_t ) HB_VMLONG_MAX )
        hb_retclen( job->result, ( HB_SIZE ) job->resultLength );
    else
        hb_ret();
    ReleaseHealthJob( job );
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
