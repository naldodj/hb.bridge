/* Released to Public Domain. */
PROCEDURE Main()

    LOCAL cBinary := "A" + Chr( 0 ) + "B", cLarge := Replicate( "x", 65536 ) + cBinary
    LOCAL cFallback := '{"success": false, "error": "Zig engine returned no response"}'

    LOCAL nFailures := 0

    Check( ZigEngineDispatch() == "nil" .AND. ZigEngineDispatch( NIL ) == "nil", ;
        "missing and NIL arguments pass a null pointer and zero length", @nFailures )
    Check( ZigEngineDispatch( "" ) == "", "non-null zero-length response", @nFailures )
    Check( ZigEngineDispatch( cBinary ) == cBinary, "embedded NUL in request and response", @nFailures )
    Check( ZigEngineDispatch( cLarge ) == cLarge, "binary response beyond 64 KiB", @nFailures )
    Check( ZigEngineDispatch( "N" ) == cFallback, "null response uses fallback", @nFailures )
    Check( ZigEngineDispatch( "E" ) == cFallback, "dispatch error uses fallback", @nFailures )
    Check( ZigEngineDispatch( "O" ) == cFallback, "oversized length rejected before copy", @nFailures )
    ErrorLevel( nFailures )

RETURN

STATIC PROCEDURE Check( lSuccess, cLabel, nFailures )

    IF ! lSuccess
        nFailures++
    ENDIF
    OutStd( iif( lSuccess, "PASS ", "FAIL " ) + "Health adapter " + cLabel + hb_eol() )

RETURN

#pragma BEGINDUMP

#include "hbapi.h"
#include "hbbridge.native.abi.h"

/* Link the real Harbour adapter against this test double instead of the Zig archive. */
HBBridgeNativeStatus HBBridgeZigDispatchV1( const char * input, size_t length,
                                            const char ** result, size_t * resultLength )
{
    if( result == NULL || resultLength == NULL || ( input == NULL && length != 0 ) )
        return HBBRIDGE_NATIVE_INVALID_ARGUMENT;
    if( length == 1 && input[ 0 ] == 'E' )
        return HBBRIDGE_NATIVE_INVALID_VALUE;

    *result = input;
    *resultLength = length;
    if( input == NULL )
    {
        *result = "nil";
        *resultLength = 3;
    }
    else if( length == 0 )
        *result = "ignored";
    else if( length == 1 && input[ 0 ] == 'N' )
    {
        *result = NULL;
        *resultLength = 0;
    }
    else if( length == 1 && input[ 0 ] == 'O' )
    {
        *result = "short";
        /* Cross the VM integer limit even when size_t can represent more bytes. */
        *resultLength = ( uintmax_t ) HB_VMLONG_MAX < ( uintmax_t ) SIZE_MAX ?
                        ( size_t ) HB_VMLONG_MAX + 1 : SIZE_MAX;
    }
    return HBBRIDGE_NATIVE_OK;
}

#pragma ENDDUMP
