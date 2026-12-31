/* Released to Public Domain. */
#include "fileio.ch"

REQUEST HB_CODEPAGE_UTF8EX

PROCEDURE HBBridgeStreamTests( nFailures, nChecks )

    LOCAL cPrevious := hb_cdpSelect()

    BEGIN SEQUENCE
        hb_cdpSelect( "UTF8EX" )
        StreamPayloadTests( @nFailures, @nChecks )
        StreamValidationTests( @nFailures, @nChecks )
        StreamFailureTests( @nFailures, @nChecks )
    ALWAYS
        hb_cdpSelect( cPrevious )
    END SEQUENCE
    StreamFileTests( @nFailures, @nChecks )

RETURN

STATIC PROCEDURE StreamPayloadTests( nFailures, nChecks )

    LOCAL aFrames := {}, aReads

    LOCAL bSink := {| hFrame | AAdd( aFrames, hFrame ), .T. }

    LOCAL cId := Replicate( "a", 128 )
    LOCAL cFull := Replicate( hb_HexToStr( "00FFC3A780F09F98" ), 8192 )
    LOCAL cTail := hb_HexToStr( "80001A" )

    LOCAL hResult

    LOCAL lBounded := .T.

    LOCAL nRead := 0

    // Retain these few test frames to catch a producer reusing a mutable hash.
    aReads := { cFull, cTail, "" }
    hResult := HBBridgeStreamPumpV1( cId, 65536, ;
        {| nLimit | lBounded := lBounded .AND. nLimit == 65536, aReads[ ++nRead ] }, bSink )
    M1Assert( StreamTotals( hResult, 65539, 2 ) .AND. nRead == 3 .AND. lBounded, ;
        "Stream v1 passes the byte limit to each read and excludes EOF from totals", @nFailures, @nChecks )
    M1Assert( Len( aFrames ) == 3 .AND. StreamFrame( aFrames[ 1 ], cId, 0, cFull ) .AND. ;
        StreamFrame( aFrames[ 2 ], cId, 1, cTail ) .AND. StreamFrame( aFrames[ 3 ], cId, 2, "" ), ;
        "Stream v1 preserves NUL, invalid UTF-8 and split characters across 64 KiB", @nFailures, @nChecks )

    aFrames := {}
    nRead := 0
    aReads := { " ", "xy", "z", "" }
    hResult := HBBridgeStreamPumpV1( "short", 2, {|| aReads[ ++nRead ] }, bSink )
    M1Assert( StreamTotals( hResult, 4, 3 ) .AND. Len( aFrames ) == 4 .AND. ;
        StreamFrame( aFrames[ 1 ], "short", 0, " " ) .AND. StreamFrame( aFrames[ 2 ], "short", 1, "xy" ) .AND. ;
        StreamFrame( aFrames[ 3 ], "short", 2, "z" ) .AND. StreamFrame( aFrames[ 4 ], "short", 3, "" ), ;
        "Stream v1 starts a fresh sequence and treats short and blank reads as data", @nFailures, @nChecks )

    aFrames := {}
    hResult := HBBridgeStreamFromBytesV1( hb_HexToStr( "C3A7" ), "exact", 1, bSink )
    M1Assert( StreamTotals( hResult, 2, 2 ) .AND. Len( aFrames ) == 3 .AND. ;
        StreamFrame( aFrames[ 1 ], "exact", 0, hb_HexToStr( "C3" ) ) .AND. ;
        StreamFrame( aFrames[ 2 ], "exact", 1, hb_HexToStr( "A7" ) ) .AND. ;
        StreamFrame( aFrames[ 3 ], "exact", 2, "" ), ;
        "Stream v1 emits one empty final frame after an exact multiple of one-byte blocks", @nFailures, @nChecks )

    aFrames := {}
    nRead := 0
    hResult := HBBridgeStreamPumpV1( "empty", 1, {|| ++nRead, "" }, bSink )
    M1Assert( StreamTotals( hResult, 0, 0 ) .AND. nRead == 1 .AND. Len( aFrames ) == 1 .AND. ;
        StreamFrame( aFrames[ 1 ], "empty", 0, "" ), ;
        "Stream v1 empty source delivers only sequence zero at EOF", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE StreamValidationTests( nFailures, nChecks )

    LOCAL bRead, bSink

    LOCAL nReads := 0, nWrites := 0

    LOCAL xInvalid

    bRead := {|| ++nReads, "" }
    bSink := {|| ++nWrites, .T. }
    FOR EACH xInvalid IN { NIL, 1, "", Replicate( "a", 129 ), Replicate( hb_HexToStr( "C3A7" ), 65 ) }
        M1Assert( StreamError( HBBridgeStreamPumpV1( xInvalid, 4, bRead, bSink ), "INVALID_STREAM" ), ;
            "Stream v1 rejects invalid ID case " + hb_ntos( xInvalid:__enumIndex() ), @nFailures, @nChecks )
    NEXT
    FOR EACH xInvalid IN { NIL, "4", 0, -1, 1.5, 65537 }
        M1Assert( StreamError( HBBridgeStreamPumpV1( "id", xInvalid, bRead, bSink ), "INVALID_STREAM" ), ;
            "Stream v1 rejects invalid block size case " + hb_ntos( xInvalid:__enumIndex() ), @nFailures, @nChecks )
    NEXT
    M1Assert( StreamError( HBBridgeStreamPumpV1( "id", 4, NIL, bSink ), "INVALID_STREAM" ) .AND. ;
        StreamError( HBBridgeStreamPumpV1( "id", 4, bRead, NIL ), "INVALID_STREAM" ), ;
        "Stream v1 requires both callbacks", @nFailures, @nChecks )
    M1Assert( StreamError( HBBridgeStreamFromBytesV1( NIL, "id", 4, bSink ), "INVALID_STREAM" ) .AND. ;
        StreamError( HBBridgeStreamFromFileV1( "path", "id", 4, bSink ), "INVALID_STREAM" ), ;
        "Stream v1 requires a byte string or an open VF handle for its adapters", @nFailures, @nChecks )
    M1Assert( nReads == 0 .AND. nWrites == 0, ;
        "Stream v1 rejects invalid arguments before invoking either callback", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE StreamFailureTests( nFailures, nChecks )

    LOCAL aFrames, aReads

    LOCAL hResult

    LOCAL nRead

    LOCAL xInvalid, xCaught

    FOR EACH xInvalid IN { NIL, .F., "abc", hb_HexToStr( "C3A7C3A7" ) }
        aFrames := {}
        aReads := { "ok", xInvalid, "" }
        nRead := 0
        hResult := HBBridgeStreamPumpV1( "read", 2, {|| aReads[ ++nRead ] }, ;
            {| hFrame | AAdd( aFrames, hFrame ), .T. } )
        M1Assert( StreamError( hResult, "STREAM_READ_FAILED" ) .AND. nRead == 2 .AND. Len( aFrames ) == 1 .AND. ;
            StreamFrame( aFrames[ 1 ], "read", 0, "ok" ), ;
            "Stream v1 stops without EOF on invalid read " + hb_ntos( xInvalid:__enumIndex() ), @nFailures, @nChecks )
    NEXT

    FOR EACH xInvalid IN { .F., NIL, 1 }
        aFrames := {}
        aReads := { "ab", "cd", "" }
        nRead := 0
        hResult := HBBridgeStreamPumpV1( "stop", 2, {|| aReads[ ++nRead ] }, ;
            {| hFrame | AAdd( aFrames, hFrame ), xInvalid } )
        M1Assert( StreamError( hResult, "STREAM_CONSUMER_STOPPED" ) .AND. nRead == 1 .AND. Len( aFrames ) == 1 .AND. ;
            StreamFrame( aFrames[ 1 ], "stop", 0, "ab" ), ;
            "Stream v1 requires logical acceptance before reading again " + hb_ntos( xInvalid:__enumIndex() ), ;
            @nFailures, @nChecks )
    NEXT

    aFrames := {}
    aReads := { "ok", "" }
    nRead := 0
    hResult := HBBridgeStreamPumpV1( "eof", 2, {|| aReads[ ++nRead ] }, ;
        {| hFrame | AAdd( aFrames, hFrame ), ! hFrame[ "final" ] } )
    M1Assert( StreamError( hResult, "STREAM_CONSUMER_STOPPED" ) .AND. nRead == 2 .AND. Len( aFrames ) == 2 .AND. ;
        StreamFrame( aFrames[ 2 ], "eof", 1, "" ), ;
        "Stream v1 reports a rejected final frame without retrying it", @nFailures, @nChecks )

    nRead := 0
    BEGIN SEQUENCE
        HBBridgeStreamPumpV1( "throw", 2, {|| ++nRead, Break( "reader" ) }, {|| Break( "sink" ) } )
    RECOVER USING xCaught
    END SEQUENCE
    M1Assert( xCaught == "reader" .AND. nRead == 1, ;
        "Stream v1 propagates a reader exception to the caller", @nFailures, @nChecks )
    nRead := 0
    BEGIN SEQUENCE
        HBBridgeStreamPumpV1( "throw", 2, {|| aReads[ ++nRead ] }, {|| Break( "sink" ) } )
    RECOVER USING xCaught
    END SEQUENCE
    M1Assert( xCaught == "sink" .AND. nRead == 1, ;
        "Stream v1 propagates a sink exception before another read", @nFailures, @nChecks )

RETURN

STATIC PROCEDURE StreamFileTests( nFailures, nChecks )

    LOCAL aFrames := {}

    LOCAL cPath, cData := hb_HexToStr( "00FF1A0D0A" )

    LOCAL hResult

    LOCAL pFile := hb_vfTempFile( @cPath )

    M1Assert( ! Empty( pFile ), "Stream v1 opens a temporary VF file", @nFailures, @nChecks )
    IF Empty( pFile )
        RETURN
    ENDIF
    BEGIN SEQUENCE WITH {| oError | Break( oError ) }
        M1Assert( hb_vfWrite( pFile, "skip" + cData ) == 9 .AND. hb_vfSeek( pFile, 4, FS_SET ) == 4, ;
            "Stream v1 positions a synthetic binary file", @nFailures, @nChecks )
        hResult := HBBridgeStreamFromFileV1( pFile, "file", 2, {| hFrame | AAdd( aFrames, hFrame ), .F. } )
        M1Assert( StreamError( hResult, "STREAM_CONSUMER_STOPPED" ) .AND. Len( aFrames ) == 1 .AND. ;
            StreamFrame( aFrames[ 1 ], "file", 0, hb_BLeft( cData, 2 ) ) .AND. hb_vfSeek( pFile, 0, FS_RELATIVE ) == 6, ;
            "Stream v1 borrows the current VF position and stops without reading ahead", @nFailures, @nChecks )
        aFrames := {}
        hResult := HBBridgeStreamFromFileV1( pFile, "resume", 2, {| hFrame | AAdd( aFrames, hFrame ), .T. } )
        M1Assert( StreamTotals( hResult, 3, 2 ) .AND. Len( aFrames ) == 3 .AND. ;
            StreamFrame( aFrames[ 1 ], "resume", 0, hb_BSubStr( cData, 3, 2 ) ) .AND. ;
            StreamFrame( aFrames[ 2 ], "resume", 1, hb_BRight( cData, 1 ) ) .AND. ;
            StreamFrame( aFrames[ 3 ], "resume", 2, "" ) .AND. hb_vfSeek( pFile, 0, FS_RELATIVE ) == 9, ;
            "Stream v1 resumes from the borrowed handle and leaves it open at EOF", @nFailures, @nChecks )
    RECOVER
        M1Assert( .F., "Stream v1 VF operations complete without exceptions", @nFailures, @nChecks )
    ALWAYS
        BEGIN SEQUENCE WITH __BreakBlock()
            hb_vfClose( pFile )
        RECOVER
            M1Assert( .F., "Stream v1 leaves the VF handle for its owner to close", @nFailures, @nChecks )
        END SEQUENCE
        M1Assert( hb_vfErase( cPath ) == 0, "Stream v1 removes the temporary file", @nFailures, @nChecks )
    END SEQUENCE
    aFrames := {}
    hResult := HBBridgeStreamFromFileV1( pFile, "closed", 2, {| hFrame | AAdd( aFrames, hFrame ), .T. } )
    M1Assert( StreamError( hResult, "STREAM_READ_FAILED" ) .AND. Empty( aFrames ), ;
        "Stream v1 distinguishes a closed handle from confirmed EOF", @nFailures, @nChecks )

RETURN

STATIC FUNCTION StreamFrame( hFrame, cId, nSequence, cData )
RETURN HB_ISHASH( hFrame ) .AND. hFrame[ "version" ] == 1 .AND. hFrame[ "streamId" ] == cId .AND. ;
    hFrame[ "sequence" ] == nSequence .AND. hFrame[ "byteCount" ] == hb_BLen( cData ) .AND. ;
    hFrame[ "final" ] == ( hb_BLen( cData ) == 0 ) .AND. hFrame[ "data" ] == cData

STATIC FUNCTION StreamTotals( hResult, nBytes, nBlocks )
RETURN HB_ISHASH( hResult ) .AND. hResult[ "success" ] == .T. .AND. ;
    hResult[ "byteCount" ] == nBytes .AND. hResult[ "blockCount" ] == nBlocks

STATIC FUNCTION StreamError( hResult, cCode )
RETURN HB_ISHASH( hResult ) .AND. hResult[ "success" ] == .F. .AND. hResult[ "code" ] == cCode
