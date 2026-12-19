/* Released to Public Domain. Benchmark the published sample bundle in one process. */
#include "hbhrb.ch"

#define SAMPLE_MODULE "hbbridgeaddons.hrb"

PROCEDURE HBBridgeHRBLoaderBenchmark( cRoot, cMode, cWarmup, cMeasured )

    LOCAL hReport

    LOCAL nWarmup := Iterations( cWarmup ), nMeasured := Iterations( cMeasured )

    LOCAL xFailure

    BEGIN SEQUENCE WITH __BreakBlock()
        IF PCount() != 4 .OR. Empty( cRoot ) .OR. ;
            AScan( { "catalog", "file", "memory", "phases" }, {| c | c == cMode } ) == 0 .OR. ;
            nWarmup < 0 .OR. nMeasured < 1
            Break( "Expected addonRoot, mode (catalog/file/memory/phases), warmup (0..100000), measured (1..100000)" )
        ENDIF
        hReport := Measure( cRoot, cMode, nWarmup, nMeasured )
        OutStd( HBBridgeJSONEncode( hReport ) + hb_eol() )
    RECOVER USING xFailure
        OutErr( iif( HB_ISSTRING( xFailure ), xFailure, "Loader benchmark failed" ) + hb_eol() )
        ErrorLevel( 1 )
    END SEQUENCE
RETURN

STATIC FUNCTION Iterations( cValue )
    LOCAL nIndex, nLength, nValue

    IF ! HB_ISSTRING( cValue ) .OR. Empty( cValue ) .OR. Len( cValue ) > 6
        RETURN -1
    ENDIF
    nLength := Len( cValue )
    FOR nIndex := 1 TO nLength
        IF !( SubStr( cValue, nIndex, 1 ) $ "0123456789" )
            RETURN -1
        ENDIF
    NEXT
    nValue := Val( cValue )
RETURN iif( nValue <= 100000, nValue, -1 )

STATIC FUNCTION Measure( cRoot, cMode, nWarmup, nMeasured )

    LOCAL aNames := { "total" }

    LOCAL bCall

    LOCAL cBytes, cMetric, cSignature := hb_hrbSignature()

    LOCAL hContext := HBBridgeContext( "local", cRoot ), hParams := {=>}
    LOCAL hRequest := { "name" => "sample", "params" => hParams }
    LOCAL hEnvelope := { "action" => "sample", "params" => hParams }
    LOCAL hEntry, hRegistry, hReport, hResult
    LOCAL hTicks := {=>}, hFirst, hSamples := {=>}, hMetrics := {=>}

    LOCAL nIndex, nStart, nPreload, nUsPerTick := 1000000.0 / HBBridgeLoaderTicksPerSecond()
    LOCAL nP50 := Int( ( nMeasured * 50 + 99 ) / 100 ), nP95 := Int( ( nMeasured * 95 + 99 ) / 100 )

    DO CASE
    CASE cMode == "catalog"
        hEntry := { "enabled" => .T., "module" => SAMPLE_MODULE, "version" => 1, ;
            "contract" => "bundle-action-v1", "action" => "sample" }
        hRegistry := HBBridgeBuiltinRegistry( NIL, { "sample" => hEntry }, "catalog" )
        bCall := {|| HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext ) }
    CASE cMode == "file"
        bCall := {|| RunBundle( HBBridgeAddonArtifact( cRoot, SAMPLE_MODULE, .T. ), cSignature, hEnvelope, hContext ) }
    CASE cMode == "memory"
        nStart := HBBridgeLoaderTicks()
        cBytes := HBBridgeAddonArtifact( cRoot, SAMPLE_MODULE, .T. )
        nPreload := HBBridgeLoaderTicks() - nStart
        bCall := {|| RunBundle( cBytes, cSignature, hEnvelope, hContext ) }
    CASE cMode == "phases"
        aNames := { "total", "read", "load", "execute", "unload" }
        bCall := {|| RunPhases( cRoot, cSignature, hEnvelope, hContext, hTicks ) }
    ENDCASE

    /* ASort needs an ordered sample vector for each nearest-rank percentile. */
    FOR EACH cMetric IN aNames
        hSamples[ cMetric ] := Array( nMeasured )
    NEXT
    /* Index -nWarmup is the first call, followed by warmup and positive sample indices. */
    FOR nIndex := -nWarmup TO nMeasured
        nStart := HBBridgeLoaderTicks()
        hResult := Eval( bCall )
        hTicks[ "total" ] := HBBridgeLoaderTicks() - nStart
        IF ! HB_ISHASH( hResult ) .OR. Len( hResult ) != 2 .OR. ;
            !( hb_HGetDef( hResult, "success", NIL ) == .T. ) .OR. ;
            !( hb_HGetDef( hResult, "addon_msg", NIL ) == "Executado via HRB Addon no hbBridge!" )
            Break( "Published sample returned an unexpected result" )
        ENDIF
        IF nIndex == -nWarmup
            hFirst := hb_HClone( hTicks )
        ELSEIF nIndex > 0
            FOR EACH cMetric IN aNames
                hSamples[ cMetric ][ nIndex ] := hTicks[ cMetric ]
            NEXT
        ENDIF
    NEXT

    FOR EACH cMetric IN aNames
        ASort( hSamples[ cMetric ] )
        hMetrics[ cMetric ] := { "firstUs" => hFirst[ cMetric ] * nUsPerTick, ;
            "p50Us" => hSamples[ cMetric ][ nP50 ] * nUsPerTick, "p95Us" => hSamples[ cMetric ][ nP95 ] * nUsPerTick }
    NEXT
    /* Size reporting must not pre-read the file ahead of the first published call. */
    IF cMode != "memory"
        cBytes := HBBridgeAddonArtifact( cRoot, SAMPLE_MODULE, .T. )
    ENDIF
    CheckSignature( cBytes, cSignature )
    hReport := { "mode" => cMode, "warmupIterations" => nWarmup, "measuredIterations" => nMeasured, ;
        "artifactBytes" => hb_BLen( cBytes ), "firstUs" => hMetrics[ "total" ][ "firstUs" ], "metrics" => hMetrics }
    IF cMode == "memory"
        hReport[ "preloadUs" ] := nPreload * nUsPerTick
    ENDIF
RETURN hReport

STATIC PROCEDURE CheckSignature( cBytes, cSignature )
    LOCAL nLength := hb_BLen( cSignature )

    IF ! HB_ISSTRING( cBytes ) .OR. hb_BLen( cBytes ) <= nLength .OR. hb_BLeft( cBytes, nLength ) != cSignature
        Break( "Published HRB is unavailable or has an invalid signature" )
    ENDIF
RETURN

STATIC FUNCTION RunBundle( cBytes, cSignature, hEnvelope, hContext )
    LOCAL cJSON

    LOCAL lLoaded

    CheckSignature( cBytes, cSignature )
    cJSON := HBBridgeRunPublishedHRB( cBytes, hEnvelope, hContext, @lLoaded )
    IF ! lLoaded
        Break( "Published HRB could not be loaded" )
    ENDIF
RETURN DecodeResult( cJSON )

STATIC FUNCTION RunPhases( cRoot, cSignature, hEnvelope, hContext, hTicks )
    LOCAL cBytes, cJSON

    LOCAL hHRB

    LOCAL nStart, nRead, nLoad, nExecute, nUnload

    nStart := HBBridgeLoaderTicks()
    cBytes := HBBridgeAddonArtifact( cRoot, SAMPLE_MODULE, .T. )
    CheckSignature( cBytes, cSignature )
    nRead := HBBridgeLoaderTicks()
    hHRB := hb_hrbLoad( HB_HRB_BIND_FORCELOCAL, cBytes )
    BEGIN SEQUENCE
        nLoad := HBBridgeLoaderTicks()
        IF Empty( hHRB )
            Break( "Published HRB could not be loaded" )
        ENDIF
        cJSON := hb_hrbDo( hHRB, HBBridgeJSONEncode( hEnvelope ), hContext )
        nExecute := HBBridgeLoaderTicks()
    ALWAYS
        IF ! Empty( hHRB )
            hb_hrbUnload( hHRB )
        ENDIF
    END SEQUENCE
    nUnload := HBBridgeLoaderTicks()
    hTicks[ "read" ] := nRead - nStart
    hTicks[ "load" ] := nLoad - nRead
    hTicks[ "execute" ] := nExecute - nLoad
    hTicks[ "unload" ] := nUnload - nExecute
RETURN DecodeResult( cJSON )

STATIC FUNCTION DecodeResult( cJSON )
    LOCAL hResult

    IF ! HB_ISSTRING( cJSON ) .OR. ! HBBridgeJSONComplete( cJSON, HBBridgeJSONDecode( cJSON, @hResult ) ) .OR. ;
        ! HB_ISHASH( hResult )
        Break( "Published HRB returned invalid JSON" )
    ENDIF
RETURN hResult
