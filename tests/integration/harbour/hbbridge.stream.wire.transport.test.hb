/* Released to Public Domain. */

PROCEDURE HBBridgeStreamWireTransportTest( bEcho, cTransport, nFailures, nChecks )

    LOCAL cBytes := Replicate( hb_HexToStr( "00FFC3A780F09F98" ), 8192 ) + hb_HexToStr( "80001A" )

    LOCAL hProducer := { "blockBytes" => 65536, "wireBytes" => 87384, "totalBytes" => 65539 }
    LOCAL hConsumer := { "blockBytes" => 32768, "wireBytes" => 43692, "totalBytes" => 131072 }
    LOCAL hLimits

    hLimits := HBBridgeStreamNegotiateV1( hProducer, hProducer )
    M1Assert( StreamWireRoundTrip( bEcho, cBytes, hLimits, 65536, 2 ), ;
        cTransport + " Echo preserves 65539 binary bytes in two ordered stream v1 blocks and EOF", ;
        @nFailures, @nChecks )

    hLimits := HBBridgeStreamNegotiateV1( hProducer, hConsumer )
    M1Assert( StreamWireRoundTrip( bEcho, cBytes, hLimits, 32768, 3 ), ;
        cTransport + " Echo receiver acknowledges 65539 binary bytes in three negotiated blocks and EOF", ;
        @nFailures, @nChecks )

RETURN

STATIC FUNCTION StreamWireRoundTrip( bEcho, cBytes, hLimits, nExpectedSize, nBlocks )

    LOCAL hOwner := {=>}, hResult

    LOCAL nAccepted := 0, nBlockBytes

    LOCAL oReceiver

    IF ! HB_ISHASH( hLimits ) .OR. hb_HGetDef( hLimits, "blockBytes", 0 ) != nExpectedSize
        RETURN .F.
    ENDIF
    nBlockBytes := hLimits[ "blockBytes" ]
    oReceiver := HBBridgeStreamReceiver():New( hOwner, "call-19", "stream-19", hLimits, 30000, ;
        {| hFrame | StreamWireCheck( hFrame, cBytes, nBlockBytes, nBlocks, @nAccepted ) } )
    IF ! HB_ISOBJECT( oReceiver )
        RETURN .F.
    ENDIF
    hResult := HBBridgeStreamFromBytesV1( cBytes, "stream-19", nBlockBytes, ;
        {| hFrame | StreamWireEcho( bEcho, hFrame, nBlockBytes, oReceiver, hOwner, @nAccepted ) } )

RETURN hResult[ "success" ] .AND. hResult[ "byteCount" ] == 65539 .AND. ;
    hResult[ "blockCount" ] == nBlocks .AND. nAccepted == nBlocks + 1

STATIC FUNCTION StreamWireEcho( bEcho, hFrame, nBlockBytes, oReceiver, hOwner, nAccepted )

    LOCAL hWire := HBBridgeStreamToWireV1( hFrame, "call-19", nBlockBytes ), hResponse, hAck

    IF ! HB_ISHASH( hWire )
        RETURN .F.
    ENDIF
    hResponse := Eval( bEcho, hWire )
    IF ! HB_ISHASH( hResponse ) .OR. ! hb_HGetDef( hResponse, "success", .F. )
        RETURN .F.
    ENDIF
    hAck := oReceiver:Accept( hOwner, hb_HGetDef( hResponse, "params", NIL ) )

RETURN HB_ISHASH( hAck ) .AND. hb_HGetDef( hAck, "success", .F. ) .AND. ;
    nAccepted == hFrame[ "sequence" ] + 1 .AND. ;
    hb_HGetDef( hAck, "sequence", NIL ) == hFrame[ "sequence" ] .AND. ;
    hb_HGetDef( hAck, "byteCount", NIL ) == hFrame[ "byteCount" ] .AND. ;
    hb_HGetDef( hAck, "final", NIL ) == hFrame[ "final" ]

STATIC FUNCTION StreamWireCheck( hDecoded, cBytes, nBlockBytes, nBlocks, nAccepted )

    LOCAL cExpected := hb_BSubStr( cBytes, nAccepted * nBlockBytes + 1, nBlockBytes )

    IF ! HB_ISHASH( hDecoded ) .OR. hDecoded[ "version" ] != 1 .OR. ;
        ! ( hDecoded[ "streamId" ] == "stream-19" ) .OR. hDecoded[ "sequence" ] != nAccepted .OR. ;
        hDecoded[ "byteCount" ] != hb_BLen( cExpected ) .OR. hDecoded[ "final" ] != ( nAccepted == nBlocks ) .OR. ;
        ! ( hDecoded[ "data" ] == cExpected )
        RETURN .F.
    ENDIF
    nAccepted++

RETURN .T.
