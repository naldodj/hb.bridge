/* Released to Public Domain. */

/* Synchronous, in-process stream. The opaque ID and all lengths are bytes.
 * Only confirmed EOF produces a final frame. Callback exceptions propagate
 * to the caller, and rejecting a frame does not rewind the source. */
FUNCTION HBBridgeStreamPumpV1( cStreamId, nBlockBytes, bRead, bSink )

    LOCAL nIdBytes, nBytes, nTotal := 0, nSequence := 0

    LOCAL xData, xAccepted

    IF ! HB_ISSTRING( cStreamId ) .OR. ! HB_ISNUMERIC( nBlockBytes ) .OR. ;
        ! HB_ISBLOCK( bRead ) .OR. ! HB_ISBLOCK( bSink )
        RETURN HBBridgeError( "INVALID_STREAM", "Invalid stream arguments" )
    ENDIF
    nIdBytes := hb_BLen( cStreamId )
    IF nIdBytes < 1 .OR. nIdBytes > 128 .OR. nBlockBytes < 1 .OR. ;
        nBlockBytes > 65536 .OR. nBlockBytes != Int( nBlockBytes )
        RETURN HBBridgeError( "INVALID_STREAM", "Invalid stream ID or block size" )
    ENDIF

    DO WHILE .T.
        xData := Eval( bRead, nBlockBytes )
        IF ! HB_ISSTRING( xData )
            RETURN HBBridgeError( "STREAM_READ_FAILED", "Stream read failed" )
        ENDIF
        nBytes := hb_BLen( xData )
        IF nBytes > nBlockBytes
            RETURN HBBridgeError( "STREAM_READ_FAILED", "Stream block exceeds the requested size" )
        ENDIF
        xAccepted := Eval( bSink, { "version" => 1, "streamId" => cStreamId, ;
            "sequence" => nSequence, "byteCount" => nBytes, "final" => nBytes == 0, "data" => xData } )
        IF ! HB_ISLOGICAL( xAccepted ) .OR. ! xAccepted
            RETURN HBBridgeError( "STREAM_CONSUMER_STOPPED", "Stream consumer rejected a frame" )
        ENDIF
        IF nBytes == 0
            EXIT
        ENDIF
        nTotal += nBytes
        nSequence++
        /* Release this reference before the producer reuses its buffer. */
        xData := NIL
    ENDDO

RETURN { "success" => .T., "byteCount" => nTotal, "blockCount" => nSequence }

FUNCTION HBBridgeStreamFromBytesV1( cBytes, cStreamId, nBlockBytes, bSink )

    LOCAL nOffset := 0

    IF ! HB_ISSTRING( cBytes )
        RETURN HBBridgeError( "INVALID_STREAM", "Invalid stream byte string" )
    ENDIF

RETURN HBBridgeStreamPumpV1( cStreamId, nBlockBytes, ;
    {| nSize | StreamReadBytes( cBytes, @nOffset, nSize ) }, bSink )

STATIC FUNCTION StreamReadBytes( cBytes, nOffset, nSize )

    LOCAL cData := hb_BSubStr( cBytes, nOffset + 1, nSize )

    nOffset += hb_BLen( cData )

RETURN cData

/* Borrow the caller's open VF handle at its current position. The caller
 * retains responsibility for closing it on success, failure or exception. */
FUNCTION HBBridgeStreamFromFileV1( pFile, cStreamId, nBlockBytes, bSink )

    LOCAL cBuffer

    IF ! HB_ISPOINTER( pFile )
        RETURN HBBridgeError( "INVALID_STREAM", "Invalid stream file handle" )
    ENDIF

RETURN HBBridgeStreamPumpV1( cStreamId, nBlockBytes, ;
    {| nSize | StreamReadFile( pFile, @cBuffer, nSize ) }, bSink )

STATIC FUNCTION StreamReadFile( pFile, cBuffer, nSize )

    LOCAL lEof := .F.

    LOCAL nRead, nError

    /* Allocate only after the pump validates the requested capacity. */
    IF cBuffer == NIL
        cBuffer := Space( nSize )
    ENDIF
    BEGIN SEQUENCE WITH __BreakBlock()
        nRead := hb_vfRead( pFile, @cBuffer, nSize )
        nError := FError()
        IF nRead == 0 .AND. nError == 0
            lEof := hb_vfEof( pFile )
            nError := FError()
        ENDIF
    RECOVER
        /* A closed or foreign pointer can raise a VF argument error. */
        RETURN NIL
    END SEQUENCE
    IF nError != 0 .OR. nRead < 0 .OR. nRead > nSize .OR. ( nRead == 0 .AND. ! lEof )
        RETURN NIL
    ENDIF

RETURN hb_BSubStr( cBuffer, 1, nRead )
