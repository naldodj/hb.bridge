/* Released to Public Domain. */

PROCEDURE HBBridgeStreamWireTransportTest( bEcho, cTransport, nFailures, nChecks )

    LOCAL cBytes := Replicate( hb_HexToStr( "00FFC3A780F09F98" ), 8192 ) + hb_HexToStr( "80001A" )

    LOCAL hResult

    LOCAL nAccepted := 0

    hResult := HBBridgeStreamFromBytesV1( cBytes, "stream-18", 65536, ;
        {| hFrame | StreamWireEcho( bEcho, hFrame, cBytes, @nAccepted ) } )
    M1Assert( hResult[ "success" ] .AND. hResult[ "byteCount" ] == 65539 .AND. ;
        hResult[ "blockCount" ] == 2 .AND. nAccepted == 3, ;
        cTransport + " Echo preserves 65539 binary bytes in two ordered stream v1 blocks and EOF", ;
        @nFailures, @nChecks )

RETURN

STATIC FUNCTION StreamWireEcho( bEcho, hFrame, cBytes, nAccepted )

    LOCAL cExpected

    LOCAL hWire := HBBridgeStreamToWireV1( hFrame, "call-18", 65536 ), hResponse, hDecoded

    IF ! HB_ISHASH( hWire )
        RETURN .F.
    ENDIF
    hResponse := Eval( bEcho, hWire )
    IF ! HB_ISHASH( hResponse ) .OR. ! hb_HGetDef( hResponse, "success", .F. )
        RETURN .F.
    ENDIF
    hDecoded := HBBridgeStreamFromWireV1( hb_HGetDef( hResponse, "params", NIL ), ;
        "call-18", "stream-18", nAccepted, 65536 )
    cExpected := hb_BSubStr( cBytes, nAccepted * 65536 + 1, 65536 )
    IF ! HB_ISHASH( hDecoded ) .OR. hDecoded[ "version" ] != 1 .OR. ;
        ! ( hDecoded[ "streamId" ] == "stream-18" ) .OR. hDecoded[ "sequence" ] != nAccepted .OR. ;
        hDecoded[ "byteCount" ] != hb_BLen( cExpected ) .OR. hDecoded[ "final" ] != ( nAccepted == 2 ) .OR. ;
        ! ( hDecoded[ "data" ] == cExpected )
        RETURN .F.
    ENDIF
    nAccepted++

RETURN .T.
