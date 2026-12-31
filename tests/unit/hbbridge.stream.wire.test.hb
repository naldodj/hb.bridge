/* Released to Public Domain. */
REQUEST HB_CODEPAGE_UTF8EX

PROCEDURE HBBridgeStreamWireTests( nFailures, nChecks )

    LOCAL cPrevious := hb_cdpSelect()
    LOCAL cId := Replicate( "Az0._-", 21 ) + "Z9"

    BEGIN SEQUENCE
        hb_cdpSelect( "UTF8EX" )
        WireVector( "", "", "C", "S", 0, 1, @nFailures, @nChecks )
        WireVector( "f", "Zg==", "C", "S", 0, 1, @nFailures, @nChecks )
        WireVector( "fo", "Zm8=", "C", "S", 1, 2, @nFailures, @nChecks )
        WireVector( "foo", "Zm9v", "C", "S", 2, 3, @nFailures, @nChecks )
        WireVector( hb_HexToStr( "00FFC3A780F09F98" ), "AP/Dp4Dwn5g=", "C", "S", 3, 8, @nFailures, @nChecks )
        WireVector( Replicate( hb_HexToStr( "FBFF00" ), 21845 ) + "f", Replicate( "+/8A", 21845 ) + "Zg==", ;
            cId, cId, 4294967295, 65536, @nFailures, @nChecks )
        WireVector( "", "", "C", "S", 4294967295, 65536, @nFailures, @nChecks )
        WireContextTests( @nFailures, @nChecks )
        WireSchemaTests( @nFailures, @nChecks )
        WireBase64Tests( @nFailures, @nChecks )
    ALWAYS
        hb_cdpSelect( cPrevious )
    END SEQUENCE

RETURN

STATIC PROCEDURE WireVector( cRaw, cBase64, cCall, cStream, nSeq, nLimit, nFailures, nChecks )

    LOCAL cLabel := "Stream wire v1 " + hb_ntos( hb_BLen( cRaw ) ) + " bytes at sequence " + hb_ntos( nSeq )

    LOCAL hFrame := WireFrame( cRaw, cStream, nSeq )
    LOCAL hWire := WireEnvelope( cBase64, cCall, cStream, nSeq, hb_BLen( cRaw ) )
    LOCAL hInput, hResult

    // Independent fixtures keep matching encoder and decoder errors visible.
    hInput := hb_HClone( hFrame )
    hResult := HBBridgeStreamToWireV1( hInput, cCall, nLimit )
    M1Assert( WireMatches( hResult, hWire ) .AND. WireMatches( hInput, hFrame ), ;
        cLabel + " encodes without changing the frame", @nFailures, @nChecks )
    hInput := hb_HClone( hWire )
    hResult := HBBridgeStreamFromWireV1( hInput, cCall, cStream, nSeq, nLimit )
    M1Assert( WireMatches( hResult, hFrame ) .AND. WireMatches( hInput, hWire ), ;
        cLabel + " decodes without changing the envelope", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE WireContextTests( nFailures, nChecks )

    LOCAL hFrame := WireFrame( "fo", "S", 1 )
    LOCAL hWire := WireEnvelope( "Zm8=", "C", "S", 1, 2 )

    LOCAL xBad

    M1Assert( HBBridgeStreamFromWireV1( hWire, "c", "S", 1, 2 ) == NIL .AND. ;
        HBBridgeStreamFromWireV1( hWire, "C", "s", 1, 2 ) == NIL .AND. ;
        HBBridgeStreamFromWireV1( hWire, "C", "S", 0, 2 ) == NIL .AND. ;
        HBBridgeStreamFromWireV1( hWire, "C", "S", 2, 2 ) == NIL, ;
        "Stream wire v1 checks both case-sensitive IDs and the expected sequence", @nFailures, @nChecks )
    FOR EACH xBad IN { NIL, "2", 0, 1, 2.5, 65537 }
        M1Assert( HBBridgeStreamToWireV1( hFrame, "C", xBad ) == NIL .AND. ;
            HBBridgeStreamFromWireV1( hWire, "C", "S", 1, xBad ) == NIL, ;
            "Stream wire v1 rejects missing, invalid or exceeded limit " + hb_ntos( xBad:__enumIndex() ), ;
            @nFailures, @nChecks )
    NEXT

    // Match the supplied context so that correlation alone cannot reject invalid values.
    FOR EACH xBad IN { NIL, "1", -1, 1.5, 4294967296 }
        hFrame[ "sequence" ] := hWire[ "sequence" ] := xBad
        M1Assert( HBBridgeStreamToWireV1( hFrame, "C", 2 ) == NIL .AND. ;
            HBBridgeStreamFromWireV1( hWire, "C", "S", xBad, 2 ) == NIL, ;
            "Stream wire v1 rejects invalid uint32 sequence " + hb_ntos( xBad:__enumIndex() ), @nFailures, @nChecks )
    NEXT
    hFrame[ "sequence" ] := hWire[ "sequence" ] := 1
    FOR EACH xBad IN { NIL, 1, "", "A B", "a/b", "A" + hb_BChar( 0 ), hb_HexToStr( "C3A7" ), Replicate( "a", 129 ) }
        hWire[ "callId" ] := xBad
        M1Assert( HBBridgeStreamToWireV1( hFrame, xBad, 2 ) == NIL .AND. ;
            HBBridgeStreamFromWireV1( hWire, xBad, "S", 1, 2 ) == NIL, ;
            "Stream wire v1 rejects invalid call ID " + hb_ntos( xBad:__enumIndex() ), @nFailures, @nChecks )
        hWire[ "callId" ] := "C"
        hFrame[ "streamId" ] := hWire[ "streamId" ] := xBad
        M1Assert( HBBridgeStreamToWireV1( hFrame, "C", 2 ) == NIL .AND. ;
            HBBridgeStreamFromWireV1( hWire, "C", xBad, 1, 2 ) == NIL, ;
            "Stream wire v1 rejects invalid stream ID " + hb_ntos( xBad:__enumIndex() ), @nFailures, @nChecks )
        hFrame[ "streamId" ] := hWire[ "streamId" ] := "S"
    NEXT

RETURN

STATIC PROCEDURE WireSchemaTests( nFailures, nChecks )

    LOCAL cKey

    LOCAL hFrame := WireFrame( "fo", "S", 1 )
    LOCAL hWire := WireEnvelope( "Zm8=", "C", "S", 1, 2 )
    LOCAL hBad
    LOCAL hChanges := { "version" => 2, "byteCount" => 1, "final" => .T., "data" => NIL, ;
        "encoding" => "BASE64", "compression" => "gzip", "wireBytes" => 3, "extra" => 0 }

    M1Assert( HBBridgeStreamToWireV1( NIL, "C", 2 ) == NIL .AND. ;
        HBBridgeStreamFromWireV1( NIL, "C", "S", 1, 2 ) == NIL, ;
        "Stream wire v1 requires hashes", @nFailures, @nChecks )
    FOR EACH cKey IN hb_HKeys( hWire )
        hBad := hb_HClone( hWire )
        hb_HDel( hBad, cKey )
        M1Assert( HBBridgeStreamFromWireV1( hBad, "C", "S", 1, 2 ) == NIL, ;
            "Stream wire v1 requires envelope key " + cKey, @nFailures, @nChecks )
        IF hb_HHasKey( hFrame, cKey )
            hBad := hb_HClone( hFrame )
            hb_HDel( hBad, cKey )
            M1Assert( HBBridgeStreamToWireV1( hBad, "C", 2 ) == NIL, ;
                "Stream wire v1 requires frame key " + cKey, @nFailures, @nChecks )
        ENDIF
    NEXT
    FOR EACH cKey IN hb_HKeys( hChanges )
        hBad := hb_HClone( hWire )
        hBad[ cKey ] := hChanges[ cKey ]
        M1Assert( HBBridgeStreamFromWireV1( hBad, "C", "S", 1, 2 ) == NIL, ;
            "Stream wire v1 rejects invalid envelope field " + cKey, @nFailures, @nChecks )
        IF hb_HHasKey( hFrame, cKey ) .OR. cKey == "extra"
            hBad := hb_HClone( hFrame )
            hBad[ cKey ] := hChanges[ cKey ]
            M1Assert( HBBridgeStreamToWireV1( hBad, "C", 2 ) == NIL, ;
                "Stream wire v1 rejects invalid frame field " + cKey, @nFailures, @nChecks )
        ENDIF
    NEXT
    hb_HDel( hWire, "data" )
    hb_HDel( hFrame, "data" )
    hWire[ "DATA" ] := "Zm8="
    hFrame[ "DATA" ] := "fo"
    hb_HCaseMatch( hWire, .F. )
    hb_HCaseMatch( hFrame, .F. )
    M1Assert( HBBridgeStreamToWireV1( hFrame, "C", 2 ) == NIL .AND. ;
        HBBridgeStreamFromWireV1( hWire, "C", "S", 1, 2 ) == NIL, ;
        "Stream wire v1 checks original key spelling in case-insensitive hashes", @nFailures, @nChecks )

    hFrame := WireFrame( "", "S", 1 )
    hWire := WireEnvelope( "", "C", "S", 1, 0 )
    hFrame[ "final" ] := hWire[ "final" ] := .F.
    M1Assert( HBBridgeStreamToWireV1( hFrame, "C", 2 ) == NIL .AND. ;
        HBBridgeStreamFromWireV1( hWire, "C", "S", 1, 2 ) == NIL, ;
        "Stream wire v1 rejects empty nonfinal frames", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE WireBase64Tests( nFailures, nChecks )

    LOCAL cBad

    LOCAL hWire

    // Keep wireBytes truthful, including whitespace and embedded NULs.
    FOR EACH cBad IN { "Zh==", "Zg", "Zg=", "Zg===", "Z=g=", "Zg=A", "Zg!!", "_w==", "-w==", ;
        "Zg =", "Zg==" + hb_BChar( 10 ), "Zg" + hb_BChar( 0 ) + "=", "Zg==Zg==", "Zm9v" }
        hWire := WireEnvelope( cBad, "C", "S", 1, 1 )
        M1Assert( HBBridgeStreamFromWireV1( hWire, "C", "S", 1, 3 ) == NIL, ;
            "Stream wire v1 rejects malformed or miscounted base64 " + hb_ntos( cBad:__enumIndex() ), ;
            @nFailures, @nChecks )
    NEXT
    hWire := WireEnvelope( "Zm9=", "C", "S", 1, 2 )
    M1Assert( HBBridgeStreamFromWireV1( hWire, "C", "S", 1, 2 ) == NIL, ;
        "Stream wire v1 rejects nonzero pad bits before a single equals sign", @nFailures, @nChecks )
    hWire := WireEnvelope( "Zg==", "C", "S", 1, 2 )
    M1Assert( HBBridgeStreamFromWireV1( hWire, "C", "S", 1, 2 ) == NIL, ;
        "Stream wire v1 rejects a byte count larger than the decoded payload", @nFailures, @nChecks )

RETURN

STATIC FUNCTION WireFrame( cRaw, cStream, nSeq )
RETURN { "version" => 1, "streamId" => cStream, "sequence" => nSeq, ;
    "byteCount" => hb_BLen( cRaw ), "final" => hb_BLen( cRaw ) == 0, "data" => cRaw }

STATIC FUNCTION WireEnvelope( cBase64, cCall, cStream, nSeq, nBytes )
RETURN { "version" => 1, "callId" => cCall, "streamId" => cStream, "sequence" => nSeq, ;
    "byteCount" => nBytes, "wireBytes" => hb_BLen( cBase64 ), "final" => nBytes == 0, ;
    "encoding" => "base64", "compression" => "none", "data" => cBase64 }

STATIC FUNCTION WireMatches( hActual, hExpected )

    LOCAL cKey

    IF ! HB_ISHASH( hActual ) .OR. Len( hActual ) != Len( hExpected )
        RETURN .F.
    ENDIF
    FOR EACH cKey IN hb_HKeys( hActual )
        IF ! hb_HHasKey( hExpected, cKey ) .OR. ! ( hActual[ cKey ] == hExpected[ cKey ] )
            RETURN .F.
        ENDIF
    NEXT

RETURN .T.
