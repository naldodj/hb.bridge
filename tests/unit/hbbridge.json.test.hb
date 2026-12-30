/* Released to Public Domain. */
REQUEST HB_CODEPAGE_UTF8EX

PROCEDURE HBBridgeJSONTests( nFailures, nChecks )

    LOCAL cPrevious, cBits, cJSON, cInvalid, cUnicode
    LOCAL cHealth := '{"success": true, "message": "hbBridge Zig Engine Active"}'

    LOCAL hCases, hResult, hCycle

    LOCAL nConsumed

    LOCAL xValue, xDecoded

    cPrevious := hb_cdpSelect()
    hCycle := {=>}
    cUnicode := hb_HexToStr( "C3A7E6BCA2F09F9880" )

    hb_cdpSelect( "UTF8EX" )
    M1Assert( HBBridgeHealthTestNative( cHealth ), ;
        "Native Health ABI v1 empty and binary input preserve the borrowed response", @nFailures, @nChecks )
    M1Assert( HBBridgeHealthTestErrors(), ;
        "Native Health ABI v1 invalid arguments leave both outputs unchanged", @nFailures, @nChecks )
    M1Assert( ZigEngineDispatch( "{}" ) == cHealth .AND. ZigEngineDispatch() == cHealth, ;
        "Health adapter preserves the exact demonstration JSON", @nFailures, @nChecks )
    M1Assert( HBBridgeJSONTestNativeContract(), "Native number ABI v1 constants and status width", @nFailures, @nChecks )
    M1Assert( HBBridgeJSONTestNativeParse(), ;
        "Native number ABI v1 bounded slice, signed zero and invalid arguments", @nFailures, @nChecks )
    FOR EACH cInvalid IN { "1e999", "1e-999", "nan", "1e+", "1" + Chr( 0 ) + "2" }
        M1Assert( HBBridgeJSONTestNativeInvalid( cInvalid ), ;
            "Native number ABI v1 parse preserves output on error " + hb_StrToHex( cInvalid ), @nFailures, @nChecks )
    NEXT
    FOR EACH cBits IN { "7FF0000000000000", "7FF8000000000000" }
        M1Assert( HBBridgeJSONTestNativeFormatErrors( HBBridgeJSONTestDouble( cBits ) ), ;
            "Native number ABI v1 format errors preserve storage and length " + cBits, @nFailures, @nChecks )
    NEXT
    NativeABIThreads( cHealth, @nFailures, @nChecks )
    hCases := { "fraction" => "405EDD3A92A30553", "negative" => "C05EDD3A92A30553", ;
        "tenth" => "3FB999999999999A", "digits" => "3FF3C0CA428C59FB", ;
        "small" => "3BC79CA10C924223", "large" => "4415AF1D78B58C40", ;
        "minNormal" => "0010000000000000", "minSubnormal" => "0000000000000001", ;
        "maxFinite" => "7FEFFFFFFFFFFFFF", "negativeZero" => "8000000000000000" }
    FOR EACH cBits IN hCases
        xValue := HBBridgeJSONTestDouble( cBits )
        M1Assert( HBBridgeJSONTestNativeRoundTrip( xValue ), ;
            "Native number ABI v1 exact fit and binary64 round trip " + cBits:__enumKey(), @nFailures, @nChecks )
        cJSON := HBBridgeJSONEncode( { "value" => xValue } )
        nConsumed := HBBridgeJSONDecode( cJSON, @xDecoded )
        M1Assert( HBBridgeJSONComplete( cJSON, nConsumed ) .AND. ;
            HBBridgeJSONTestSame( xValue, xDecoded[ "value" ] ), ;
            "D03 binary64 round trip " + cBits:__enumKey(), @nFailures, @nChecks )
    NEXT
    xValue := HBBridgeJSONTestDouble( "405EDD3A92A30553" )
    M1Assert( ! ( HBBridgeJSONEncode( xValue ) == "123" ), ;
        "D03 zero decimal metadata does not discard FLOAT fraction", @nFailures, @nChecks )
    M1Assert( HBBridgeJSONEncode( 12.50 ) == "12.50", ;
        "D03 exact existing DECIMAL scale is retained", @nFailures, @nChecks )
    FOR EACH cJSON IN { "9223372036854775807", "-9223372036854775808", "9007199254740993" }
        nConsumed := HBBridgeJSONDecode( cJSON, @xValue )
        M1Assert( HBBridgeJSONComplete( cJSON, nConsumed ) .AND. HBBridgeJSONEncode( xValue ) == cJSON, ;
            "D03 native signed integer precision " + cJSON, @nFailures, @nChecks )
    NEXT
    FOR EACH cInvalid IN { "", "01", "+1", "1.", "1e", "1e+", "1e999", "1e-999", ;
        "9223372036854775808", "[1,]", '{"x":1,}', "[true false]", '"bad\x"', ;
        '"bad' + Chr( 0 ) + '"', "true" + Chr( 0 ), "null trailing" }
        nConsumed := HBBridgeJSONDecode( cInvalid, @xValue )
        M1Assert( ! HBBridgeJSONComplete( cInvalid, nConsumed ), ;
            "D03 rejects malformed/range JSON " + hb_StrToHex( cInvalid ), @nFailures, @nChecks )
    NEXT
    M1Assert( HBBridgeJSONEncode( HBBridgeJSONTestDouble( "7FF0000000000000" ) ) == NIL .AND. ;
        HBBridgeJSONEncode( HBBridgeJSONTestDouble( "7FF8000000000000" ) ) == NIL, ;
        "D03 nonfinite numeric results fail explicitly", @nFailures, @nChecks )
    cJSON := HBBridgeJSONEncode( { "unicode" => cUnicode, "nul" => "A" + Chr( 0 ) + "B", ;
        "empty" => "", "null" => NIL, "values" => { .T., .F., SToD( "20261019" ) } } )
    nConsumed := HBBridgeJSONDecode( cJSON, @hResult )
    M1Assert( HBBridgeJSONComplete( cJSON, nConsumed ) .AND. hResult[ "unicode" ] == cUnicode .AND. ;
        hResult[ "nul" ] == "A" + Chr( 0 ) + "B" .AND. hResult[ "empty" ] == "" .AND. ;
        hResult[ "null" ] == NIL .AND. hResult[ "values" ][ 1 ] .AND. ! hResult[ "values" ][ 2 ], ;
        "D03 text/null/logical/native date behavior survives nested JSON", @nFailures, @nChecks )
    hCycle[ "self" ] := hCycle
    M1Assert( HBBridgeJSONEncode( hCycle ) == '{"self":null}', ;
        "D03 cycles retain native JSON null behavior", @nFailures, @nChecks )
    hCycle[ "self" ] := NIL
    hb_cdpSelect( "EN" )
    cJSON := DispatcherRequest( '{"service":"Echo","params":{"text":"' + cUnicode + '"}}' )
    M1Assert( hb_cdpSelect() == "EN", "D03 dispatcher restores caller codepage on success", @nFailures, @nChecks )
    HBBridgeJSONDecode( cJSON, @hResult )
    M1Assert( hResult[ "success" ] .AND. hResult[ "params" ][ "text" ] == cUnicode, ;
        "D03 dispatcher executes Unicode under UTF8EX from EN caller", @nFailures, @nChecks )
    cJSON := DispatcherRequest( '{"service":"Echo","params":{"text":"\ud83d\ude00"}}' )
    HBBridgeJSONDecode( cJSON, @hResult )
    M1Assert( hResult[ "params" ][ "text" ] == hb_HexToStr( "F09F9880" ), ;
        "D03 shared dispatcher normalizes Unicode surrogate pairs", @nFailures, @nChecks )
    FOR EACH cInvalid IN { '{"service":"Echo","params":"' + Chr( 255 ) + '"}', ;
        '{"service":"Health","params":"\ud800"}', '{"service":"Health"}' + Chr( 0 ) }
        cJSON := DispatcherRequest( cInvalid )
        HBBridgeJSONDecode( cJSON, @hResult )
        M1Assert( ! hResult[ "success" ] .AND. hb_cdpSelect() == "EN", ;
            "D03 rejects invalid text and restores caller codepage", @nFailures, @nChecks )
    NEXT
    hb_cdpSelect( cPrevious )

RETURN

STATIC PROCEDURE NativeABIThreads( cHealth, nFailures, nChecks )

    LOCAL aThreads := {}

    LOCAL hReady := hb_mutexCreate(), hStart := hb_mutexCreate(), hThread, hResult

    LOCAL lJoined

    LOCAL nWorker, nThreads

    FOR nWorker := 1 TO 2
        hThread := hb_threadStart( 0, @NativeABIWorker(), hReady, hStart, nWorker )
        IF ! Empty( hThread )
            AAdd( aThreads, hThread )
        ENDIF
    NEXT
    nThreads := Len( aThreads )
    M1Assert( nThreads == 2 .AND. hb_mutexSubscribe( hReady, 2 ) .AND. hb_mutexSubscribe( hReady, 2 ), ;
        "Native ABI v1 both Harbour workers reach the start barrier", @nFailures, @nChecks )
    FOR nWorker := 1 TO nThreads
        hb_mutexNotify( hStart, .T. )
    NEXT
    IF nThreads > 0
        M1Assert( hb_threadWait( aThreads, 5, .T. ) == nThreads, ;
            "Native ABI v1 Harbour workers finish within five seconds", @nFailures, @nChecks )
    ENDIF
    FOR EACH hThread IN aThreads
        hResult := NIL
        lJoined := hb_threadWait( hThread, 0 ) != 0 .AND. hb_threadJoin( hThread, @hResult ) .AND. HB_ISHASH( hResult )
        M1Assert( lJoined .AND. hResult[ "health" ] == cHealth .AND. hResult[ "intact" ], ;
            "Native Health ABI v1 private binary copy and joined reply " + hb_ntos( hThread:__enumIndex() ), @nFailures, @nChecks )
        M1Assert( lJoined .AND. hResult[ "number" ], ;
            "Native number ABI v1 independent worker buffers " + hb_ntos( hThread:__enumIndex() ), @nFailures, @nChecks )
    NEXT

RETURN

STATIC FUNCTION NativeABIWorker( hReady, hStart, nWorker )

    LOCAL cTag := Chr( 64 + nWorker ), cRequest := cTag + Chr( 0 ) + Replicate( cTag, 65537 )

    LOCAL hResult := {=>}

    LOCAL nBase := nWorker * 100000, nSample

    hb_mutexNotify( hReady, .T. )
    IF ! hb_mutexSubscribe( hStart, 5 )
        RETURN NIL
    ENDIF
    hResult[ "health" ] := HBBridgeHealthTestWorker( cRequest )
    hResult[ "intact" ] := cRequest == cTag + Chr( 0 ) + Replicate( cTag, 65537 )
    hResult[ "number" ] := .T.
    FOR nSample := 1 TO 1024
        IF ! HBBridgeJSONTestNativeRoundTrip( nBase + nSample * 0.125 )
            hResult[ "number" ] := .F.
            EXIT
        ENDIF
    NEXT

RETURN hResult
