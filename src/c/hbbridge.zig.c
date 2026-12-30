/* Harbour C API adapter for the Zig Health response. */
#include "hbapi.h"
#include "hbbridge.native.abi.h"

HB_FUNC( ZIGENGINEDISPATCH )
{
    static const char fallback[] = "{\"success\": false, \"error\": \"Zig engine returned no response\"}";
    const char * result = NULL;
    size_t resultLength = 0;

    /* Missing and NIL arguments map to NULL, 0. A non-NULL empty reply is
     * valid. Reserve one VM terminator byte and keep the length within the
     * VM integer range before copying the borrowed response. */
    if( HBBridgeZigDispatchV1( hb_parc( 1 ), hb_parclen( 1 ), &result, &resultLength ) == HBBRIDGE_NATIVE_OK &&
        result != NULL && ( uintmax_t ) resultLength < ( uintmax_t ) HB_SIZE_MAX &&
        ( uintmax_t ) resultLength <= ( uintmax_t ) HB_VMLONG_MAX )
        hb_retclen( result, ( HB_SIZE ) resultLength );
    else
        hb_retclen( fallback, sizeof( fallback ) - 1 );
}
