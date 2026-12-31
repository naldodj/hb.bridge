/* Released to Public Domain. */

PROCEDURE HBBridgeStreamReceiverTests( nFailures, nChecks )

    ReceiverNegotiation( @nFailures, @nChecks )
    ReceiverConstruction( @nFailures, @nChecks )
    ReceiverDelivery( @nFailures, @nChecks )
    ReceiverFailure( @nFailures, @nChecks )
    ReceiverExpiry( @nFailures, @nChecks )
    ReceiverInFlight( .F., @nFailures, @nChecks )
    ReceiverInFlight( .T., @nFailures, @nChecks )

RETURN

STATIC PROCEDURE ReceiverNegotiation( nFailures, nChecks )

    LOCAL cKey

    LOCAL hMax := ReceiverLimits( 65536, 4294967295, 9007199254740991 )
    LOCAL hPeer := ReceiverLimits( 7, 11, 9 )
    LOCAL hResult, hBad
    LOCAL hCases := { "blockBytes" => { NIL, "1", 0, 1.5, 65537 }, ;
        "wireBytes" => { NIL, "4", 3, 4.5, 4294967296 }, ;
        "totalBytes" => { NIL, "1", 0, 1.5, 9007199254740992 } }

    LOCAL xBad

    hResult := HBBridgeStreamNegotiateV1( hMax, hMax )
    M1Assert( ReceiverBudget( hResult, 65536, 87384, 9007199254740991 ), ;
        "Stream negotiation supports the full v1 range", @nFailures, @nChecks )
    hResult := HBBridgeStreamNegotiateV1( hPeer, hMax )
    M1Assert( ReceiverBudget( hResult, 6, 8, 9 ) .AND. ;
        ReceiverBudget( HBBridgeStreamNegotiateV1( hMax, hPeer ), 6, 8, 9 ), ;
        "Stream negotiation uses complete Base64 quartets in either direction", @nFailures, @nChecks )
    IF HB_ISHASH( hResult )
        hResult[ "totalBytes" ] := 1
    ENDIF
    M1Assert( ReceiverBudget( hPeer, 7, 11, 9 ) .AND. ReceiverBudget( hMax, 65536, 4294967295, 9007199254740991 ), ;
        "Stream negotiation leaves both offers independent of the result", @nFailures, @nChecks )
    M1Assert( ReceiverBudget( HBBridgeStreamNegotiateV1( hPeer, ReceiverLimits( 4, 30, 12 ) ), 4, 8, 9 ) .AND. ;
        ReceiverBudget( HBBridgeStreamNegotiateV1( ReceiverLimits( 9, 4, 1 ), hPeer ), 1, 4, 1 ), ;
        "Stream negotiation combines independent block and total caps including a one-byte stream", @nFailures, @nChecks )

    hBad := ReceiverLimits( 1, 4, 1 )
    hBad[ "extra" ] := 0
    M1Assert( HBBridgeStreamNegotiateV1( NIL, hMax ) == NIL .AND. HBBridgeStreamNegotiateV1( hMax, hBad ) == NIL, ;
        "Stream negotiation requires exactly three fields per offer", @nFailures, @nChecks )
    FOR EACH cKey IN hb_HKeys( hCases )
        hBad := hb_HClone( hMax )
        hb_HDel( hBad, cKey )
        M1Assert( HBBridgeStreamNegotiateV1( hBad, hMax ) == NIL, ;
            "Stream negotiation requires " + cKey, @nFailures, @nChecks )
        hBad[ Upper( cKey ) ] := hMax[ cKey ]
        hb_HCaseMatch( hBad, .F. )
        M1Assert( HBBridgeStreamNegotiateV1( hMax, hBad ) == NIL, ;
            "Stream negotiation checks the stored spelling of " + cKey, @nFailures, @nChecks )
        hBad := hb_HClone( hMax )
        FOR EACH xBad IN hCases[ cKey ]
            hBad[ cKey ] := xBad
            M1Assert( HBBridgeStreamNegotiateV1( hBad, hPeer ) == NIL .AND. ;
                HBBridgeStreamNegotiateV1( hPeer, hBad ) == NIL, ;
                "Stream negotiation rejects invalid " + cKey + " case " + hb_ntos( xBad:__enumIndex() ), ;
                @nFailures, @nChecks )
        NEXT
    NEXT

RETURN

STATIC PROCEDURE ReceiverConstruction( nFailures, nChecks )

    LOCAL bSink := {|| .T. }

    LOCAL hOwner := {=>}, hLimits := ReceiverLimits( 1, 4, 1 )

    LOCAL oReceiver

    LOCAL xBad

    M1Assert( HBBridgeStreamReceiver():New( NIL, "C", "S", hLimits, 1000, bSink ) == NIL .AND. ;
        HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, 1000, NIL ) == NIL .AND. ;
        HBBridgeStreamReceiver():New( hOwner, "C", "S", {=>}, 1000, bSink ) == NIL, ;
        "Stream receiver requires owner, limits and sink", @nFailures, @nChecks )
    M1Assert( HBBridgeStreamReceiver():New( hOwner, "", "S", hLimits, 1000, bSink ) == NIL .AND. ;
        HBBridgeStreamReceiver():New( hOwner, "C", "a/b", hLimits, 1000, bSink ) == NIL, ;
        "Stream receiver requires valid wire IDs before delivery", @nFailures, @nChecks )
    FOR EACH xBad IN { NIL, "1", 0, 1.5, 4294967296 }
        M1Assert( HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, xBad, bSink ) == NIL, ;
            "Stream receiver rejects invalid lifetime " + hb_ntos( xBad:__enumIndex() ), @nFailures, @nChecks )
    NEXT
    oReceiver := HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, 4294967295, bSink )
    M1Assert( HB_ISOBJECT( oReceiver ) .AND. ! oReceiver:Expire() .AND. ;
        oReceiver:New( {=>}, "X", "Y", hLimits, 1000, bSink ) == NIL .AND. ;
        ReceiverAck( oReceiver:Accept( hOwner, ReceiverWire( 0, "" ) ), 0, 0 ), ;
        "Stream receiver rejects reinitialization and accepts an empty stream at maximum lifetime", @nFailures, @nChecks )
    M1Assert( HB_ISOBJECT( oReceiver ) .AND. oReceiver:New( hOwner, "C", "S", hLimits, 1000, bSink ) == NIL, ;
        "Stream receiver cannot be reopened after EOF", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE ReceiverDelivery( nFailures, nChecks )

    LOCAL aFrames := {}

    LOCAL cData := hb_HexToStr( "00FF80" )

    LOCAL hOwner := { "session" => 1 }, hOther := hb_HClone( hOwner )
    LOCAL hLimits := ReceiverLimits( 9, 7, 5 )
    LOCAL hFirst := ReceiverWire( 0, cData ), hBad, hResult

    LOCAL oReceiver := HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, 60000, ;
        {| hFrame | AAdd( aFrames, hb_HClone( hFrame ) ), hb_HClear( hFrame ), .T. } )

    // Neither a later change to the offer nor a sink modifying its frame can change admission or ACKs.
    hLimits[ "wireBytes" ] := 12
    hLimits[ "totalBytes" ] := 9
    M1Assert( ! oReceiver:Close( hOther ) .AND. ReceiverError( oReceiver:Accept( hOther, hFirst ), ;
        "STREAM_OWNER_MISMATCH" ) .AND. ReceiverError( oReceiver:Accept( NIL, NIL ), "STREAM_OWNER_MISMATCH" ), ;
        "Stream receiver checks owner identity before parsing a block", @nFailures, @nChecks )
    hBad := hb_HClone( hFirst )
    hBad[ "data" ] := "!!!!"
    M1Assert( ReceiverError( oReceiver:Accept( hOwner, hBad ), "STREAM_INVALID_BLOCK" ) .AND. ;
        ReceiverError( oReceiver:Accept( hOwner, ReceiverWire( 1, "" ) ), "STREAM_INVALID_BLOCK" ) .AND. ;
        ReceiverError( oReceiver:Accept( hOwner, ReceiverWire( 0, "abcd" ) ), "STREAM_INVALID_BLOCK" ), ;
        "Stream receiver rejects malformed, out-of-order and oversized frames", @nFailures, @nChecks )
    hBad := hb_HClone( hFirst )
    hBad[ "callId" ] := "c"
    M1Assert( ReceiverError( oReceiver:Accept( hOwner, hBad ), "STREAM_INVALID_BLOCK" ), ;
        "Stream receiver binds the call ID", @nFailures, @nChecks )
    hBad := hb_HClone( hFirst )
    hBad[ "streamId" ] := "s"
    M1Assert( ReceiverError( oReceiver:Accept( hOwner, hBad ), "STREAM_INVALID_BLOCK" ) .AND. Empty( aFrames ), ;
        "Stream receiver rejects a different stream before invoking the sink", @nFailures, @nChecks )
    hResult := oReceiver:Accept( hOwner, hFirst )
    M1Assert( ReceiverAck( hResult, 0, 3 ) .AND. Len( aFrames ) == 1 .AND. aFrames[ 1 ][ "data" ] == cData, ;
        "Stream receiver delivers raw bytes and snapshots metadata before invoking the sink", @nFailures, @nChecks )
    M1Assert( ReceiverError( oReceiver:Accept( hOwner, hFirst ), "STREAM_INVALID_BLOCK" ) .AND. ;
        ReceiverError( oReceiver:Accept( hOwner, ReceiverWire( 1, "abc" ) ), "STREAM_INVALID_BLOCK" ) .AND. ;
        Len( aFrames ) == 1, "Stream receiver rejects replay and cumulative overflow", @nFailures, @nChecks )
    M1Assert( ReceiverAck( oReceiver:Accept( hOwner, ReceiverWire( 1, "xy" ) ), 1, 2 ) .AND. ;
        ReceiverError( oReceiver:Accept( hOwner, ReceiverWire( 2, "z" ) ), "STREAM_INVALID_BLOCK" ) .AND. ;
        ReceiverAck( oReceiver:Accept( hOwner, ReceiverWire( 2, "" ) ), 2, 0 ) .AND. Len( aFrames ) == 3 .AND. ;
        aFrames[ 2 ][ "data" ] == "xy" .AND. aFrames[ 3 ][ "final" ], ;
        "Stream receiver preserves sequence on rejection and permits EOF at the total cap", @nFailures, @nChecks )
    M1Assert( ReceiverError( oReceiver:Accept( hOwner, ReceiverWire( 3, "" ) ), "STREAM_CLOSED" ) .AND. ;
        ReceiverError( oReceiver:Accept( hOther, NIL ), "STREAM_OWNER_MISMATCH" ) .AND. ;
        oReceiver:Close( hOwner ) .AND. oReceiver:Close( hOwner ) .AND. ! oReceiver:Expire() .AND. Len( aFrames ) == 3, ;
        "Stream receiver makes EOF terminal and owner close idempotent", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE ReceiverFailure( nFailures, nChecks )

    LOCAL bSink

    LOCAL hOwner := {=>}, hLimits := ReceiverLimits( 3, 4, 9 ), hFirst := ReceiverWire( 0, "abc" ), hResult

    LOCAL nCalls

    LOCAL oReceiver

    FOR EACH bSink IN { {|| .F. }, {|| NIL }, {|| 1 }, {|| Break( "private-sink-detail" ) } }
        nCalls := 0
        oReceiver := HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, 60000, {|| ++nCalls, Eval( bSink ) } )
        hResult := NIL
        BEGIN SEQUENCE WITH __BreakBlock()
            hResult := oReceiver:Accept( hOwner, hFirst )
        RECOVER
        END SEQUENCE
        M1Assert( ReceiverError( hResult, "STREAM_CONSUMER_STOPPED" ) .AND. ;
            ! ( "private-sink-detail" $ hb_jsonEncode( hResult ) ) .AND. ;
            ReceiverError( oReceiver:Accept( hOwner, hFirst ), "STREAM_CLOSED" ) .AND. nCalls == 1, ;
            "Stream receiver stops after sink failure without leaking details " + hb_ntos( bSink:__enumIndex() ), ;
            @nFailures, @nChecks )
    NEXT
    oReceiver := HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, 60000, {|| .F. } )
    M1Assert( ReceiverError( oReceiver:Accept( hOwner, ReceiverWire( 0, "" ) ), "STREAM_CONSUMER_STOPPED" ), ;
        "Stream receiver requires sink acceptance at EOF", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE ReceiverExpiry( nFailures, nChecks )

    LOCAL bSink

    LOCAL hOwner := {=>}, hLimits := ReceiverLimits( 1, 4, 1 ), hWire := ReceiverWire( 0, "x" )

    LOCAL nCalls := 0

    LOCAL oLazy, oSwept

    bSink := {|| ++nCalls, .T. }
    oLazy := HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, 1, bSink )
    oSwept := HBBridgeStreamReceiver():New( hOwner, "C", "S", hLimits, 1, bSink )
    hb_idleSleep( 0.06 )
    M1Assert( ReceiverError( oLazy:Accept( hb_HClone( hOwner ), NIL ), "STREAM_OWNER_MISMATCH" ) .AND. ;
        ReceiverError( oLazy:Accept( hOwner, hWire ), "STREAM_EXPIRED" ) .AND. ! oLazy:Expire(), ;
        "Stream receiver checks owner before lazy expiry and never delivers expired frames", @nFailures, @nChecks )
    M1Assert( oSwept:Expire() .AND. ! oSwept:Expire() .AND. ;
        ReceiverError( oSwept:Accept( hOwner, hWire ), "STREAM_EXPIRED" ) .AND. nCalls == 0, ;
        "Stream receiver sweeper reports only the first expiry transition", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE ReceiverInFlight( lExpire, nFailures, nChecks )

    LOCAL cAction := iif( lExpire, "expiry", "close" )
    LOCAL cCode := iif( lExpire, "STREAM_EXPIRED", "STREAM_CLOSED" )

    LOCAL hOwner := {=>}, hOther := hb_HClone( hOwner ), hWire := ReceiverWire( 0, "x" )
    LOCAL hReady := hb_mutexCreate(), hRelease := hb_mutexCreate(), hWorker, hResult

    LOCAL lReady, lJoined

    LOCAL nLifetime := iif( lExpire, 500, 60000 )

    LOCAL oReceiver := HBBridgeStreamReceiver():New( hOwner, "C", "S", ReceiverLimits( 1, 4, 1 ), nLifetime, ;
        {|| hb_mutexNotify( hReady, .T. ), hb_mutexSubscribe( hRelease, 5 ) } )

    // The bounded gate also releases the worker if a regression holds the receiver lock across the sink.
    BEGIN SEQUENCE
        hWorker := hb_threadStart( 0, {|| oReceiver:Accept( hOwner, hWire ) } )
        lReady := ! Empty( hWorker ) .AND. hb_mutexSubscribe( hReady, 3 )
        M1Assert( lReady, "Stream receiver enters the sink before " + cAction, @nFailures, @nChecks )
        IF lReady
            M1Assert( ReceiverError( oReceiver:Accept( hOther, hWire ), "STREAM_OWNER_MISMATCH" ) .AND. ;
                ReceiverError( oReceiver:Accept( hOwner, hWire ), "STREAM_BUSY" ) .AND. ! hb_mutexSubscribe( hReady, 0 ), ;
                "Stream receiver allows one active delivery before " + cAction, @nFailures, @nChecks )
            IF lExpire
                hb_idleSleep( ( nLifetime + 50 ) / 1000 )
                M1Assert( oReceiver:Expire(), "Stream receiver sweeps a blocked sink", @nFailures, @nChecks )
            ELSE
                M1Assert( oReceiver:Close( hOwner ), "Stream owner closes a blocked sink", @nFailures, @nChecks )
            ENDIF
            M1Assert( ReceiverError( oReceiver:Accept( hOwner, hWire ), cCode ) .AND. hb_threadWait( hWorker, 0 ) == 0, ;
                "Stream receiver exposes " + cAction + " before the sink returns", @nFailures, @nChecks )
        ENDIF
    ALWAYS
        hb_mutexNotify( hRelease, .T. )
        lJoined := ! Empty( hWorker ) .AND. hb_threadWait( hWorker, 6 ) != 0 .AND. hb_threadJoin( hWorker, @hResult )
        M1Assert( lJoined .AND. ReceiverError( hResult, cCode ) .AND. ;
            ReceiverError( oReceiver:Accept( hOwner, hWire ), cCode ), ;
            "Stream receiver suppresses an in-flight ACK after " + cAction, @nFailures, @nChecks )
    END SEQUENCE

RETURN

STATIC FUNCTION ReceiverLimits( nBlock, nWire, nTotal )
RETURN { "blockBytes" => nBlock, "wireBytes" => nWire, "totalBytes" => nTotal }

STATIC FUNCTION ReceiverBudget( hLimits, nBlock, nWire, nTotal )
RETURN HB_ISHASH( hLimits ) .AND. Len( hLimits ) == 3 .AND. hLimits[ "blockBytes" ] == nBlock .AND. ;
    hLimits[ "wireBytes" ] == nWire .AND. hLimits[ "totalBytes" ] == nTotal

STATIC FUNCTION ReceiverWire( nSequence, cData )

    LOCAL nBytes := hb_BLen( cData )

RETURN HBBridgeStreamToWireV1( { "version" => 1, "streamId" => "S", "sequence" => nSequence, ;
    "byteCount" => nBytes, "final" => nBytes == 0, "data" => cData }, "C", 65536 )

STATIC FUNCTION ReceiverAck( hResult, nSequence, nBytes )
RETURN HB_ISHASH( hResult ) .AND. Len( hResult ) == 4 .AND. hResult[ "success" ] == .T. .AND. ;
    hResult[ "sequence" ] == nSequence .AND. hResult[ "byteCount" ] == nBytes .AND. hResult[ "final" ] == ( nBytes == 0 )

STATIC FUNCTION ReceiverError( hResult, cCode )
RETURN HB_ISHASH( hResult ) .AND. hResult[ "success" ] == .F. .AND. hResult[ "code" ] == cCode
