/* Released to Public Domain. */
#include "hbclass.ch"

/* Both wire budgets cover only the Base64 value. Each transport reserves
 * its envelope separately. Return the encoded size of a full block. */
FUNCTION HBBridgeStreamNegotiateV1( hProducer, hConsumer )

    LOCAL nBlock, nWire, nTotal

    IF ! StreamLimitsValid( hProducer ) .OR. ! StreamLimitsValid( hConsumer )
        RETURN NIL
    ENDIF
    nBlock := Min( hProducer[ "blockBytes" ], hConsumer[ "blockBytes" ] )
    nWire := Min( hProducer[ "wireBytes" ], hConsumer[ "wireBytes" ] )
    nTotal := Min( hProducer[ "totalBytes" ], hConsumer[ "totalBytes" ] )
    nBlock := Min( Min( nBlock, nTotal ), 3 * Int( nWire / 4 ) )

RETURN { "blockBytes" => nBlock, "wireBytes" => 4 * Int( ( nBlock + 2 ) / 3 ), "totalBytes" => nTotal }

STATIC FUNCTION StreamLimitsValid( hLimits )

RETURN HB_ISHASH( hLimits ) .AND. Len( hLimits ) == 3 .AND. ;
    StreamLimitValid( hLimits, "blockBytes", 1, 65536 ) .AND. ;
    StreamLimitValid( hLimits, "wireBytes", 4, 4294967295 ) .AND. ;
    StreamLimitValid( hLimits, "totalBytes", 1, 9007199254740991 )

STATIC FUNCTION StreamLimitValid( hLimits, cKey, nMin, nMax )

    LOCAL nPosition := hb_HPos( hLimits, cKey )

RETURN nPosition > 0 .AND. hb_HKeyAt( hLimits, nPosition ) == cKey .AND. ;
    HBBridgeIntegerValid( hLimits[ cKey ], nMax ) .AND. hLimits[ cKey ] >= nMin

/* A trusted adapter supplies a private hash by identity, never a wire field.
 * SYNC methods share the instance mutex. Accept runs user code outside it.
 * The adapter owns the receiver and all resources used by the sink. */
CREATE CLASS HBBridgeStreamReceiver
    HIDDEN:
        VAR hOwner
        VAR cCallId
        VAR cStreamId
        VAR bSink
        VAR nBlockBytes
        VAR nRemaining
        VAR nSequence INIT 0
        VAR nStarted
        VAR nLifetimeMs
        VAR lBusy INIT .F.
        VAR cState INIT "closed"
        METHOD Claim( hOwner, hWire, bSink ) SYNC
        METHOD Commit( nBytes, lFinal, lAccepted ) SYNC
        METHOD ExpireLocked()
        METHOD TerminalErrorLocked()
        METHOD StopLocked( cState )
    EXPORTED:
        METHOD New( hOwner, cCallId, cStreamId, hLimits, nLifetimeMs, bSink ) SYNC
        METHOD Accept( hOwner, hWire )
        METHOD Close( hOwner ) SYNC
        METHOD Expire() SYNC
ENDCLASS

METHOD New( hOwner, cCallId, cStreamId, hLimits, nLifetimeMs, bSink ) CLASS HBBridgeStreamReceiver

    LOCAL hEffective, hEmpty

    IF ::hOwner != NIL .OR. ! HB_ISHASH( hOwner ) .OR. ! HB_ISBLOCK( bSink ) .OR. ;
        ! HBBridgeIntegerValid( nLifetimeMs, 4294967295 ) .OR. nLifetimeMs == 0
        RETURN NIL
    ENDIF
    hEffective := HBBridgeStreamNegotiateV1( hLimits, hLimits )
    IF hEffective == NIL
        RETURN NIL
    ENDIF
    /* Use the wire codec's exact correlation rules for both IDs. */
    hEmpty := { "version" => 1, "streamId" => cStreamId, "sequence" => 0, ;
        "byteCount" => 0, "final" => .T., "data" => "" }
    IF HBBridgeStreamToWireV1( hEmpty, cCallId, hEffective[ "blockBytes" ] ) == NIL
        RETURN NIL
    ENDIF
    ::nStarted := HBBridgeMonotonicMs()
    ::nLifetimeMs := nLifetimeMs
    ::hOwner := hOwner
    ::cCallId := cCallId
    ::cStreamId := cStreamId
    ::nBlockBytes := hEffective[ "blockBytes" ]
    ::nRemaining := hEffective[ "totalBytes" ]
    ::bSink := bSink
    ::cState := "open"

RETURN Self

METHOD Accept( hOwner, hWire ) CLASS HBBridgeStreamReceiver

    LOCAL bSink

    LOCAL hFrame := ::Claim( hOwner, hWire, @bSink )
    LOCAL hResult

    LOCAL lFinal, lAccepted := .F.

    LOCAL nBytes

    LOCAL xAccepted

    IF bSink == NIL
        RETURN hFrame
    ENDIF
    /* Snapshot metadata before the callback can change the decoded hash. */
    nBytes := hFrame[ "byteCount" ]
    lFinal := hFrame[ "final" ]
    BEGIN SEQUENCE WITH __BreakBlock()
        xAccepted := Eval( bSink, hFrame )
        lAccepted := HB_ISLOGICAL( xAccepted ) .AND. xAccepted
    RECOVER
        /* Side effects may already exist. Exceptions stop the stream, too. */
        lAccepted := .F.
    ALWAYS
        hResult := ::Commit( nBytes, lFinal, lAccepted )
    END SEQUENCE

RETURN hResult

METHOD Claim( hOwner, hWire, bSink ) CLASS HBBridgeStreamReceiver

    LOCAL hError, hFrame

    LOCAL nLimit

    IF ! HB_ISHASH( hOwner ) .OR. ! ( hOwner == ::hOwner )
        RETURN HBBridgeError( "STREAM_OWNER_MISMATCH", "Stream owner mismatch" )
    ENDIF
    hError := ::TerminalErrorLocked()
    IF hError != NIL
        RETURN hError
    ENDIF
    IF ::lBusy
        RETURN HBBridgeError( "STREAM_BUSY", "A stream block is already in flight" )
    ENDIF

    /* Reserve the last sequence for EOF. The codec requires a positive
     * capacity even when the only admissible block is empty. */
    nLimit := Min( ::nBlockBytes, ::nRemaining )
    IF nLimit == 0 .OR. ::nSequence == 4294967295
        IF ! HB_ISHASH( hWire ) .OR. ! HBBridgeIntegerValid( hb_HGetDef( hWire, "byteCount", NIL ), 0 )
            RETURN HBBridgeError( "STREAM_INVALID_BLOCK", "Expected an empty final stream block" )
        ENDIF
        nLimit := 1
    ENDIF
    hFrame := HBBridgeStreamFromWireV1( hWire, ::cCallId, ::cStreamId, ::nSequence, nLimit )
    IF hFrame == NIL
        RETURN HBBridgeError( "STREAM_INVALID_BLOCK", "Invalid stream block" )
    ENDIF
    ::lBusy := .T.
    bSink := ::bSink

RETURN hFrame

METHOD Commit( nBytes, lFinal, lAccepted ) CLASS HBBridgeStreamReceiver

    LOCAL hError

    LOCAL nSequence := ::nSequence

    /* Close or expiry during delivery wins even if the sink accepted. */
    ::lBusy := .F.
    hError := ::TerminalErrorLocked()
    IF hError != NIL
        RETURN hError
    ENDIF
    IF ! lAccepted
        ::StopLocked( "closed" )
        RETURN HBBridgeError( "STREAM_CONSUMER_STOPPED", "Stream consumer stopped" )
    ENDIF
    IF lFinal
        ::StopLocked( "closed" )
    ELSE
        ::nRemaining -= nBytes
        ::nSequence++
    ENDIF

RETURN { "success" => .T., "sequence" => nSequence, "byteCount" => nBytes, "final" => lFinal }

METHOD Close( hOwner ) CLASS HBBridgeStreamReceiver

    IF ! HB_ISHASH( hOwner ) .OR. ! ( hOwner == ::hOwner )
        RETURN .F.
    ENDIF
    IF ::cState == "open"
        ::StopLocked( "closed" )
    ENDIF

RETURN .T.

METHOD Expire() CLASS HBBridgeStreamReceiver
RETURN ::ExpireLocked()

METHOD ExpireLocked() CLASS HBBridgeStreamReceiver

    LOCAL nNow

    IF ! ( ::cState == "open" )
        RETURN .F.
    ENDIF
    /* A clock failure after delivery must never allow replay of side effects.
     * Release the sink and let the native clock error propagate. */
    BEGIN SEQUENCE
        nNow := HBBridgeMonotonicMs()
    ALWAYS
        IF nNow == NIL
            ::StopLocked( "closed" )
        ENDIF
    END SEQUENCE
    IF nNow - ::nStarted >= ::nLifetimeMs
        ::StopLocked( "expired" )
        RETURN .T.
    ENDIF

RETURN .F.

METHOD TerminalErrorLocked() CLASS HBBridgeStreamReceiver

    ::ExpireLocked()
    IF ::cState == "expired"
        RETURN HBBridgeError( "STREAM_EXPIRED", "Stream lifetime expired" )
    ENDIF
    IF ::cState == "closed"
        RETURN HBBridgeError( "STREAM_CLOSED", "Stream is closed" )
    ENDIF

RETURN NIL

METHOD StopLocked( cState ) CLASS HBBridgeStreamReceiver

    ::cState := cState
    ::bSink := NIL

RETURN NIL
