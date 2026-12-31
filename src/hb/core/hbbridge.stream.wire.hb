/* Released to Public Domain. */

/* A single correlated frame. The caller owns sequencing and the block limit. */
FUNCTION HBBridgeStreamToWireV1( hFrame, cCallId, nMaxBlockBytes )

    LOCAL cData

    IF ! StreamIdValid( cCallId ) .OR. ! StreamHeaderValid( hFrame, nMaxBlockBytes, .F. ) .OR. ;
        hb_BLen( hFrame[ "data" ] ) != hFrame[ "byteCount" ]
        RETURN NIL
    ENDIF

    cData := hb_Base64Encode( hFrame[ "data" ] )

RETURN { "version" => 1, "callId" => cCallId, "streamId" => hFrame[ "streamId" ], ;
    "sequence" => hFrame[ "sequence" ], "byteCount" => hFrame[ "byteCount" ], ;
    "wireBytes" => hb_BLen( cData ), "final" => hFrame[ "final" ], ;
    "encoding" => "base64", "compression" => "none", "data" => cData }

FUNCTION HBBridgeStreamFromWireV1( hWire, cCallId, cStreamId, nSequence, nMaxBlockBytes )

    LOCAL cData, cDecoded

    LOCAL nBytes, nWireBytes, nPadding

    IF ! StreamIdValid( cCallId ) .OR. ! StreamHeaderValid( hWire, nMaxBlockBytes, .T. )
        RETURN NIL
    ENDIF
    IF ! HB_ISSTRING( hWire[ "callId" ] ) .OR. ! ( hWire[ "callId" ] == cCallId ) .OR. ;
        ! HB_ISSTRING( cStreamId ) .OR. ! ( hWire[ "streamId" ] == cStreamId ) .OR. ;
        ! HB_ISNUMERIC( nSequence ) .OR. ! ( hWire[ "sequence" ] == nSequence ) .OR. ;
        ! HB_ISSTRING( hWire[ "encoding" ] ) .OR. ! ( hWire[ "encoding" ] == "base64" ) .OR. ;
        ! HB_ISSTRING( hWire[ "compression" ] ) .OR. ! ( hWire[ "compression" ] == "none" )
        RETURN NIL
    ENDIF

    cData := hWire[ "data" ]
    nBytes := hWire[ "byteCount" ]
    nWireBytes := 4 * Int( ( nBytes + 2 ) / 3 )
    nPadding := ( 3 - nBytes % 3 ) % 3
    /* Required trailing padding bounds the actual output even for a partial triple. */
    IF ! HB_ISNUMERIC( hWire[ "wireBytes" ] ) .OR. ! ( hWire[ "wireBytes" ] == nWireBytes ) .OR. ;
        hb_BLen( cData ) != nWireBytes .OR. ;
        ( nPadding > 0 .AND. ! ( hb_BRight( cData, nPadding ) == Replicate( "=", nPadding ) ) )
        RETURN NIL
    ENDIF

    /* Harbour skips non-alphabet bytes. Exact re-encoding also checks unused bits. */
    cDecoded := hb_Base64Decode( cData )
    IF hb_BLen( cDecoded ) != nBytes .OR. ! ( hb_Base64Encode( cDecoded ) == cData )
        RETURN NIL
    ENDIF

RETURN { "version" => 1, "streamId" => cStreamId, "sequence" => nSequence, ;
    "byteCount" => nBytes, "final" => hWire[ "final" ], "data" => cDecoded }

STATIC FUNCTION StreamHeaderValid( hFrame, nMaxBlockBytes, lWire )

    IF ! HB_ISHASH( hFrame ) .OR. Len( hFrame ) != iif( lWire, 10, 6 ) .OR. ;
        ! StreamInteger( nMaxBlockBytes, 1, 65536 )
        RETURN .F.
    ENDIF
    IF ! StreamHasKey( hFrame, "version" ) .OR. ! StreamHasKey( hFrame, "streamId" ) .OR. ;
        ! StreamHasKey( hFrame, "sequence" ) .OR. ! StreamHasKey( hFrame, "byteCount" ) .OR. ;
        ! StreamHasKey( hFrame, "final" ) .OR. ! StreamHasKey( hFrame, "data" )
        RETURN .F.
    ENDIF
    IF lWire .AND. ( ! StreamHasKey( hFrame, "callId" ) .OR. ! StreamHasKey( hFrame, "wireBytes" ) .OR. ;
        ! StreamHasKey( hFrame, "encoding" ) .OR. ! StreamHasKey( hFrame, "compression" ) )
        RETURN .F.
    ENDIF

RETURN HB_ISNUMERIC( hFrame[ "version" ] ) .AND. hFrame[ "version" ] == 1 .AND. ;
    StreamIdValid( hFrame[ "streamId" ] ) .AND. StreamInteger( hFrame[ "sequence" ], 0, 4294967295 ) .AND. ;
    StreamInteger( hFrame[ "byteCount" ], 0, nMaxBlockBytes ) .AND. ;
    HB_ISLOGICAL( hFrame[ "final" ] ) .AND. hFrame[ "final" ] == ( hFrame[ "byteCount" ] == 0 ) .AND. ;
    HB_ISSTRING( hFrame[ "data" ] )

/* Check the stored spelling even if the caller enabled case-insensitive lookups.
 * A positional lookup never auto-adds a missing field. */
STATIC FUNCTION StreamHasKey( hFrame, cKey )

    LOCAL nPosition := hb_HPos( hFrame, cKey )

RETURN nPosition > 0 .AND. hb_HKeyAt( hFrame, nPosition ) == cKey

STATIC FUNCTION StreamInteger( nValue, nMin, nMax )

RETURN HB_ISNUMERIC( nValue ) .AND. nValue >= nMin .AND. nValue <= nMax .AND. nValue == Int( nValue )

STATIC FUNCTION StreamIdValid( cId )

    LOCAL cAllowed := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-"

    LOCAL nBytes, nIndex

    IF ! HB_ISSTRING( cId )
        RETURN .F.
    ENDIF
    nBytes := hb_BLen( cId )
    IF nBytes < 1 .OR. nBytes > 128
        RETURN .F.
    ENDIF
    FOR nIndex := 1 TO nBytes
        IF hb_BAt( hb_BSubStr( cId, nIndex, 1 ), cAllowed ) == 0
            RETURN .F.
        ENDIF
    NEXT

RETURN .T.
