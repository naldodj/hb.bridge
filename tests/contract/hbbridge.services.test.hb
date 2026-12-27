#include "error.ch"

PROCEDURE M1ServiceTests( nFailures, nChecks )

    LOCAL aCycle, aCatalog

    LOCAL cJson

    LOCAL hRegistry, hContext, hResult, hSpec, hCustom, hFaults, hDecoded

    LOCAL oNativeError, oOther

    LOCAL xBad

    hRegistry := HBBridgeBuiltinRegistry()
    hContext := HBBridgeContext( "test" )
    aCycle := {}

    hResult := HBBridgeDispatch( hRegistry, "Core.Upper", "harbour", hContext )
    M1Assert( hResult[ "result" ] == "HARBOUR", "registered core function", @nFailures, @nChecks )
    FOR EACH xBad IN { "1", 0, 1.5, .T. }
        hResult := HBBridgeDispatch( hRegistry, "Echo", NIL, hContext, xBad )
        M1Assert( hResult[ "code" ] == "INVALID_VERSION", "invalid service version rejected", @nFailures, @nChecks )
    NEXT
    hResult := HBBridgeDispatch( hRegistry, "Echo", NIL, hContext, 2 )
    M1Assert( hResult[ "code" ] == "SERVICE_NOT_FOUND", "unknown service version rejected", @nFailures, @nChecks )
    hResult := HBBridgeDispatch( hRegistry, "Admin.Status", NIL, hContext )
    M1Assert( hResult[ "code" ] == "FORBIDDEN", "data context cannot invoke admin service", @nFailures, @nChecks )
    hResult := HBBridgeDispatch( hRegistry, "Core.Upper", 1, hContext )
    M1Assert( hResult[ "code" ] == "INVALID_PARAMS", "signature enforced", @nFailures, @nChecks )
    AAdd( aCycle, aCycle )
    M1Assert( ! HBBridgeValueAllowed( aCycle ) .AND. ! HBBridgeValueAllowed( {|| NIL } ) .AND. ;
        ! HBBridgeValueAllowed( { 1 => "numeric key" } ), "cycles, executable values and nonstring keys rejected", @nFailures, @nChecks )
    ASize( aCycle, 0 )
    hResult := HBBridgeDispatch( hRegistry, "ADDON.Execute", ;
        { "module" => "../outside.hrb", "params" => {=>} }, hContext )
    M1Assert( hResult[ "code" ] == "INVALID_MODULE", "addon traversal rejected", @nFailures, @nChecks )
    aCatalog := HBBridgeCatalog( hRegistry, hContext )
    aCatalog[ 1 ][ "name" ] := "modified"
    M1Assert( HBBridgeCatalog( hRegistry, hContext )[ 1 ][ "name" ] == "Health", ;
        "discovery returns independent public metadata", @nFailures, @nChecks )
    M1Assert( ! hb_HHasKey( aCatalog[ 1 ], "handler" ) .AND. Len( aCatalog ) == 7, ;
        "discovery filters admin and handler internals", @nFailures, @nChecks )
    hSpec := { "name" => "Test.Fault", "version" => 1, "params" => "any", "result" => "any", ;
        "permission" => "service.call", "dependencies" => {}, "modes" => { "immediate" } }
    hCustom := HBBridgeRegistry()
    M1Assert( HBBridgeRegister( hCustom, hSpec, {|| Break( "test" ) } ) .AND. ;
        ! HBBridgeRegister( hCustom, hSpec, {|| NIL } ), "duplicate registration rejected", @nFailures, @nChecks )
    HBBridgeRegistrySeal( hCustom )
    hResult := HBBridgeDispatch( hCustom, "Test.Fault", NIL, hContext )
    M1Assert( hResult[ "code" ] == "SERVICE_ERROR", "handler failure contained in common core", @nFailures, @nChecks )
    M1Assert( ! HBBridgeRegister( hCustom, hSpec, {|| NIL } ), "sealed registry rejects mutation", @nFailures, @nChecks )

    oNativeError := ErrorNew()
    oNativeError:severity := ES_ERROR
    oNativeError:genCode := EG_OPEN
    oNativeError:subCode := 1001
    oNativeError:osCode := 7
    oNativeError:subsystem := "SDDODBC"
    oNativeError:description := 'fixture-sensitive-description "quoted"'
    oNativeError:operation := "SELECT fixture-sensitive-operation"
    oNativeError:filename := "fixture-sensitive-path.ini"
    /* Native Error args require an array; these values must stay private. */
    oNativeError:args := { "PWD=fixture-sensitive-password" }
    oOther := HBObject():New()
    hFaults := HBBridgeRegistry()
    hSpec[ "name" ] := "Test.NativeFault"
    HBBridgeRegister( hFaults, hSpec, {|| Break( oNativeError ) } )
    hSpec[ "name" ] := "Test.ObjectFault"
    HBBridgeRegister( hFaults, hSpec, {|| Break( oOther ) } )
    HBBridgeRegistrySeal( hFaults )
    hResult := HBBridgeDispatch( hFaults, "Test.NativeFault", NIL, hContext )
    M1Assert( hResult[ "code" ] == "SERVICE_ERROR" .AND. ;
        hResult[ "message" ] == "Error SDDODBC/1001 (generic code 21, OS code 7)", ;
        "native failures retain safe numeric complementary diagnostics", @nFailures, @nChecks )
    cJson := hb_jsonEncode( hResult )
    M1Assert( ! ( "fixture-sensitive" $ cJson ), ;
        "native failure replies exclude descriptions, SQL, paths and password args", @nFailures, @nChecks )
    cJson := DispatcherRequest( '{"service":"Test.NativeFault"}', hFaults, hContext )
    M1Assert( hb_jsonDecode( cJson, @hDecoded ) > 0 .AND. ;
        hDecoded[ "code" ] == "SERVICE_ERROR" .AND. ! ( "fixture-sensitive" $ cJson ), ;
        "native error diagnostics remain valid sanitized JSON through the TCP adapter", @nFailures, @nChecks )
    oNativeError:subsystem := "fixture-sensitive-subsystem"
    oNativeError:severity := ES_WARNING
    hResult := HBBridgeDispatch( hFaults, "Test.NativeFault", NIL, hContext )
    M1Assert( hResult[ "message" ] == "Warning UNKNOWN/1001 (generic code 21, OS code 7)", ;
        "unknown subsystem text is replaced with a fixed English label", @nFailures, @nChecks )
    hResult := HBBridgeDispatch( hFaults, "Test.ObjectFault", NIL, hContext )
    M1Assert( hResult[ "code" ] == "SERVICE_ERROR" .AND. hResult[ "message" ] == "", ;
        "unrelated objects cannot raise another error while formatting a failure", @nFailures, @nChecks )
    M1Assert( HBBridgeErrorMessage( NIL ) == "" .AND. HBBridgeErrorMessage( "fixture-sensitive" ) == "" .AND. ;
        HBBridgeErrorMessage( { "description" => "fixture-sensitive" } ) == "", ;
        "nonobject BREAK values have no public native diagnostics", @nFailures, @nChecks )

    FOR EACH cJson IN { '{"service":"Echo","params":null}', '{"service":"Echo","params":{"nested":[1,true,null]}}' }
        hb_jsonDecode( DispatcherRequest( cJson, hRegistry, hContext ), @hResult )
        M1Assert( hResult[ "success" ], "Protheus adapter preserves null and nested values", @nFailures, @nChecks )
    NEXT
    hb_jsonDecode( DispatcherRequest( '{"service":"Health"} trailing', hRegistry, hContext ), @hResult )
    M1Assert( hResult[ "code" ] == "INVALID_JSON", "trailing JSON garbage rejected", @nFailures, @nChecks )
    M1AddonCatalogServiceTests( @nFailures, @nChecks )
RETURN

STATIC PROCEDURE M1AddonCatalogServiceTests( nFailures, nChecks )

    LOCAL cRoot := HBBridgeAbsolutePath( "config-test", hb_cwd() )
    LOCAL cSource := hb_DirSepAdd( cRoot ) + "catalog.fixture.hb"
    LOCAL cFile := hb_DirSepAdd( cRoot ) + "catalog.fixture.hrb"
    LOCAL cMarker := hb_DirSepAdd( cRoot ) + "catalog.fixture.executed"
    LOCAL cBody, cHRB, cReplacement, cMode, cName

    LOCAL hCatalog, hContext, hRegistry, hReply, hEntry, hRequest, hLegacy

    cBody := "FUNCTION CatalogFixture( cInput, hContext )" + hb_eol() + ;
        "    LOCAL hInput, hGate := hContext[ 'state' ]" + hb_eol() + ;
        "    IF hGate != NIL" + hb_eol() + ;
        "        hb_mutexNotify( hGate[ 'ready' ], .T. )" + hb_eol() + ;
        "        IF ! hb_mutexSubscribe( hGate[ 'release' ], 5 )" + hb_eol() + ;
        "            RETURN hb_jsonEncode( { 'success' => .F. } )" + hb_eol() + ;
        "        ENDIF" + hb_eol() + ;
        "    ENDIF" + hb_eol() + ;
        "    hb_MemoWrit( hb_DirSepAdd( hContext[ 'addonRoot' ] ) + 'catalog.fixture.executed', 'ran' )" + hb_eol() + ;
        "    hb_jsonDecode( cInput, @hInput )" + hb_eol() + ;
        "RETURN hb_jsonEncode( { 'success' => .T., 'revision' => 'v1', 'input' => hInput, " + ;
        "'transport' => hContext[ 'transport' ] } )"

    BEGIN SEQUENCE WITH {| oError | Break( oError ) }
        FErase( cMarker )
        IF hb_MemoWrit( cSource, cBody )
            cHRB := hb_compileBuf( hb_argv( 0 ), "-n2", "-w", "-es2", "-q0", cSource )
        ENDIF
        IF ! HB_ISSTRING( cHRB ) .OR. ! hb_MemoWrit( cFile, cHRB )
            M1Assert( .F., "build addon catalog HRB fixture", @nFailures, @nChecks )
            BREAK
        ENDIF

        hCatalog := { ;
            "direct" => { "module" => "catalog.fixture.hrb", "version" => 1, "enabled" => .T., ;
                "contract" => "direct-v1" }, ;
            "bundle" => { "module" => "catalog.fixture.hrb", "version" => 2, "enabled" => .T., ;
                "contract" => "bundle-action-v1", "action" => "published" }, ;
            "disabled" => { "module" => "catalog.fixture.hrb", "version" => 1, "enabled" => .F., ;
                "contract" => "direct-v1" }, ;
            "missing" => { "module" => "catalog.fixture.missing.hrb", "version" => 1, "enabled" => .T., ;
                "contract" => "direct-v1" } }
        hContext := HBBridgeContext( "catalog-test", cRoot )
        hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "auto" )
        hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
        M1Assert( hReply[ "success" ] .AND. Len( hReply[ "addons" ] ) == 3 .AND. ! File( cMarker ), ;
            "discovery lists only enabled entries without executing them", @nFailures, @nChecks )
        IF hReply[ "success" ] .AND. HB_ISARRAY( hReply[ "addons" ] )
            FOR EACH hEntry IN hReply[ "addons" ]
                cName := hEntry[ "name" ]
                M1Assert( hb_HHasKey( hCatalog, cName ) .AND. hCatalog[ cName ][ "enabled" ] .AND. ;
                    Len( hEntry ) == 4 .AND. hEntry[ "version" ] == hCatalog[ cName ][ "version" ] .AND. ;
                    hEntry[ "contract" ] == hCatalog[ cName ][ "contract" ] .AND. ;
                    hEntry[ "available" ] == ( cName != "missing" ), ;
                    "discovery exposes safe metadata and availability for " + cName, @nFailures, @nChecks )
            NEXT
        ENDIF

        hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, HBBridgeContext( "admin", cRoot, NIL, .T. ) )
        M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "FORBIDDEN", ;
            "discovery requires addon.execute permission", @nFailures, @nChecks )

#if defined( __PLATFORM__LINUX )
        M1AddonCatalogSymlinkTests( hContext, cFile, @nFailures, @nChecks )
        M1Assert( ! File( cMarker ), "refused symlink artifacts never execute", @nFailures, @nChecks )
#endif

        M1AddonDirectoryTests( hContext, cMarker, @nFailures, @nChecks )
        M1AddonMetadataTests( hCatalog, hContext, cMarker, @nFailures, @nChecks )
        hRequest := { "name" => "direct", "params" => { "value" => 42, "action" => "caller" } }
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext )
        M1Assert( hReply[ "success" ] .AND. hReply[ "transport" ] == "catalog-test" .AND. ;
            hReply[ "input" ][ "value" ] == 42 .AND. hReply[ "input" ][ "action" ] == "caller" .AND. File( cMarker ), ;
            "direct contract receives caller JSON and native context", @nFailures, @nChecks )

        hRequest[ "name" ] := "bundle"
        hRequest[ "version" ] := 2
        hb_jsonDecode( DispatcherRequest( hb_jsonEncode( { "service" => "ADDON.Execute", "params" => hRequest } ), ;
            hRegistry, hContext ), @hReply )
        M1Assert( hReply[ "success" ] .AND. hReply[ "input" ][ "action" ] == "published" .AND. ;
            hReply[ "input" ][ "params" ][ "action" ] == "caller", ;
            "TCP adapter preserves bundle params and applies the configured action", @nFailures, @nChecks )

        hRequest[ "action" ] := "override"
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext )
        M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "INVALID_PARAMS", ;
            "named bundle request cannot supply a top-level action", @nFailures, @nChecks )
        hb_HDel( hRequest, "action" )

        hRequest[ "version" ] := 1
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext )
        M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_VERSION", ;
            "named execution rejects a mismatched addon version", @nFailures, @nChecks )
        hb_HDel( hRequest, "version" )
        FOR EACH cName IN { "disabled", "unknown" }
            hRequest[ "name" ] := cName
            hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext )
            M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_NOT_PUBLISHED", ;
                "named execution treats unpublished name uniformly: " + cName, @nFailures, @nChecks )
        NEXT
        hRequest[ "name" ] := "DIRECT"
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext )
        M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "INVALID_PARAMS", ;
            "named execution rejects noncanonical case", @nFailures, @nChecks )
        hRequest[ "name" ] := "missing"
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext )
        M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_UNAVAILABLE", ;
            "published addon with a missing artifact is unavailable", @nFailures, @nChecks )

        hLegacy := { "module" => "catalog.fixture.hrb", "params" => {=>} }
        FOR EACH cMode IN { "auto", "catalog" }
            hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, cMode )
            hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hLegacy, hContext )
            M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_MODULE_DISABLED", ;
                "module request is blocked in " + cMode + " mode with entries", @nFailures, @nChecks )
        NEXT
        hRegistry := HBBridgeBuiltinRegistry( NIL, {=>}, "catalog" )
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hLegacy, hContext )
        M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_MODULE_DISABLED", ;
            "explicit catalog mode blocks modules with an empty catalog", @nFailures, @nChecks )
        hReply := HBBridgeDispatch( HBBridgeBuiltinRegistry(), "ADDON.Execute", hLegacy, hContext )
        M1Assert( hReply[ "success" ], "empty default catalog preserves legacy module execution", @nFailures, @nChecks )
        hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "legacy" )
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hLegacy, hContext )
        M1Assert( hReply[ "success" ], "explicit legacy mode permits module execution with entries", @nFailures, @nChecks )
        hLegacy[ "name" ] := "direct"
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hLegacy, hContext )
        M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "INVALID_PARAMS", ;
            "mixed named and module request is rejected", @nFailures, @nChecks )

        IF hb_MemoWrit( cSource, StrTran( cBody, "'v1'", "'v2'" ) )
            cReplacement := hb_compileBuf( hb_argv( 0 ), "-n2", "-w", "-es2", "-q0", cSource )
        ENDIF
        IF HB_ISSTRING( cReplacement ) .AND. hb_BLen( cReplacement ) == hb_BLen( cHRB )
            M1AddonCacheTests( hCatalog, hContext, cFile, cHRB, cReplacement, @nFailures, @nChecks )
        ELSE
            M1Assert( .F., "build same-size replacement HRB fixture", @nFailures, @nChecks )
        ENDIF
    ALWAYS
        FErase( cFile )
        FErase( cSource )
        FErase( cMarker )
    END SEQUENCE

RETURN

STATIC PROCEDURE M1AddonDirectoryTests( hContext, cMarker, nFailures, nChecks )

    LOCAL aDirectories := { "scope" }

    LOCAL cName, cMode, cModule
    LOCAL cScope := hb_DirSepAdd( hContext[ "addonRoot" ] ) + "scope"
    LOCAL cPair := hb_DirSepAdd( cScope ) + "pair"
    LOCAL cBase := hb_DirSepAdd( cPair )

    LOCAL hCatalog := {=>}, hRegistry, hReply
    LOCAL hModules := { "alpha" => "scope/pair/alpha.hrb", "beta" => "scope/pair/beta.hrb", ;
        "root" => "catalog.fixture.hrb", "sibling" => "scope-old/pair/alpha.hrb", ;
        "uppercase" => "Scope/pair/alpha.hrb" }

    BEGIN SEQUENCE WITH __BreakBlock()
        IF ! hb_DirBuild( cPair ) .OR. ! M1BuildScopeFixture( cBase, "alpha" ) .OR. ! M1BuildScopeFixture( cBase, "beta" )
            M1Assert( .F., "build both addon scope fixtures", @nFailures, @nChecks )
            BREAK
        ENDIF
        FOR EACH cModule IN hModules
            hCatalog[ cModule:__enumKey() ] := { "module" => cModule, "version" => 1, ;
                "enabled" => .T., "contract" => "direct-v1" }
        NEXT
        hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "auto", NIL, NIL, aDirectories )
        aDirectories[ 1 ] := "scope-old"
        hCatalog[ "alpha" ][ "module" ] := "catalog.fixture.hrb"
        hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
        M1Assert( hReply[ "success" ] .AND. Len( hReply[ "addons" ] ) == 2 .AND. ;
            AScan( hReply[ "addons" ], {| h | h[ "name" ] == "alpha" .AND. h[ "available" ] } ) > 0 .AND. ;
            AScan( hReply[ "addons" ], {| h | h[ "name" ] == "beta" .AND. h[ "available" ] } ) > 0, ;
            "discovery snapshots the catalog and exposes only the allowed subtree", @nFailures, @nChecks )
        FOR EACH cName IN { "root", "sibling", "uppercase" }
            hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => cName, "params" => NIL }, hContext )
            M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_NOT_PUBLISHED", ;
                "directory exclusion looks unpublished for " + cName, @nFailures, @nChecks )
        NEXT
        M1AddonScopeTests( hRegistry, hContext[ "addonRoot" ], @nFailures, @nChecks )

        FOR EACH cMode IN { "auto", "legacy" }
            aDirectories := { "scope" }
            hRegistry := HBBridgeBuiltinRegistry( NIL, {=>}, cMode, NIL, NIL, aDirectories )
            ASize( aDirectories, 0 )
            FOR EACH cModule IN { "catalog.fixture.hrb", "scope/pair/alpha.hrb" }
                hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", ;
                    { "module" => cModule, "params" => NIL }, hContext )
                M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_MODULE_DISABLED", ;
                    "directory policy disables raw modules with an empty " + cMode + " catalog: " + cModule, ;
                    @nFailures, @nChecks )
            NEXT
        NEXT
        M1Assert( ! File( cMarker ), "directory exclusions never execute the root artifact", @nFailures, @nChecks )
    ALWAYS
        FErase( cBase + "alpha.hrb" )
        FErase( cBase + "beta.hrb" )
        hb_DirDelete( cPair )
        hb_DirDelete( cScope )
    END SEQUENCE

RETURN

STATIC FUNCTION M1BuildScopeFixture( cBase, cName )

    LOCAL cEol := hb_eol(), cSource := cBase + cName + ".hb", cHRB, cBody

    /* Initialize every call explicitly. An unloaded module may retain its STATIC frame. */
    cBody := "STATIC s_cOwner, s_nCalls" + cEol + ;
        "FUNCTION M1ScopeEntry( cInput, hContext )" + cEol + ;
        "    LOCAL hGate := hContext[ 'state' ]" + cEol + ;
        "    HB_SYMBOL_UNUSED( cInput )" + cEol + ;
        "    s_cOwner := '" + cName + "'" + cEol + ;
        "    s_nCalls := 0" + cEol + ;
        "    hb_mutexNotify( hGate[ 'ready' ], M1ScopeSample() )" + cEol + ;
        "    IF ! hb_mutexSubscribe( hGate[ 'release' ], 10 )" + cEol + ;
        "        RETURN hb_jsonEncode( { 'success' => .F. } )" + cEol + ;
        "    ENDIF" + cEol + ;
        "RETURN hb_jsonEncode( { 'success' => .T., 'sample' => M1ScopeSample() } )" + cEol + ;
        "FUNCTION M1ScopeSample()" + cEol + ;
        "RETURN '" + cName + ":' + s_cOwner + ':' + hb_ntos( ++s_nCalls )" + cEol
    BEGIN SEQUENCE
        IF hb_MemoWrit( cSource, cBody )
            cHRB := hb_compileBuf( hb_argv( 0 ), "-n2", "-w", "-es2", "-q0", cSource )
        ENDIF
    ALWAYS
        FErase( cSource )
    END SEQUENCE
RETURN HB_ISSTRING( cHRB ) .AND. hb_MemoWrit( cBase + cName + ".hrb", cHRB )

STATIC PROCEDURE M1AddonScopeTests( hRegistry, cRoot, nFailures, nChecks )

    LOCAL cName, cSample

    LOCAL hWorkers := {=>}, hGates := {=>}, hContext, hReply

    LOCAL lReady, lJoined

    BEGIN SEQUENCE
        FOR EACH cName IN { "alpha", "beta" }
            hGates[ cName ] := { "ready" => hb_mutexCreate(), "release" => hb_mutexCreate() }
            hContext := HBBridgeContext( "scope-worker", cRoot, hGates[ cName ] )
            hWorkers[ cName ] := hb_threadStart( 0, @HBBridgeDispatch(), hRegistry, "ADDON.Execute", ;
                { "name" => cName, "params" => NIL }, hContext )
            lReady := ! Empty( hWorkers[ cName ] ) .AND. hb_mutexSubscribe( hGates[ cName ][ "ready" ], 4, @cSample )
            M1Assert( lReady .AND. cSample == cName + ":" + cName + ":1", ;
                "ordinary helper reads its own initialized statics in " + cName, @nFailures, @nChecks )
            IF ! lReady
                BREAK
            ENDIF
        NEXT
        M1Assert( hb_threadWait( hWorkers[ "alpha" ], 0 ) == 0 .AND. hb_threadWait( hWorkers[ "beta" ], 0 ) == 0 .AND. ;
            ! hb_IsFunction( "M1SCOPESAMPLE" ), "both HRBs are active with no global helper binding", @nFailures, @nChecks )
    ALWAYS
        /* Run beta's helper while alpha waits, then recheck alpha after beta unloads. */
        FOR EACH cName IN { "beta", "alpha" }
            IF hb_HHasKey( hWorkers, cName )
                hb_mutexNotify( hGates[ cName ][ "release" ], .T. )
                lJoined := ! Empty( hWorkers[ cName ] ) .AND. hb_threadWait( hWorkers[ cName ], 5 ) != 0 .AND. ;
                    hb_threadJoin( hWorkers[ cName ], @hReply )
                M1Assert( lJoined .AND. HB_ISHASH( hReply ) .AND. hReply[ "success" ] .AND. ;
                    hReply[ "sample" ] == cName + ":" + cName + ":2", ;
                    "joined " + cName + " retains its own helper, owner and counter after overlap", @nFailures, @nChecks )
            ENDIF
        NEXT
    END SEQUENCE

RETURN

STATIC PROCEDURE M1AddonMetadataTests( hCatalog, hContext, cMarker, nFailures, nChecks )

    LOCAL hBundle := hb_HClone( hCatalog[ "bundle" ] ), hDirect := hb_HClone( hCatalog[ "direct" ] )
    LOCAL hLimited := HBBridgeContext( "restricted", hContext[ "addonRoot" ] )
    LOCAL hRequest := { "name" => "bundle", "params" => 17 }
    LOCAL hRegistry, hReply, hEntry, hMetadata

    hBundle[ "paramsType" ] := "N"
    hBundle[ "permission" ] := "core.call"
    hBundle[ "dependencies" ] := { "Echo", "Service.List" }
    hRegistry := HBBridgeBuiltinRegistry( NIL, { "bundle" => hBundle }, "legacy" )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", ;
        { "module" => hBundle[ "module" ], "params" => {=>} }, hContext )
    M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_MODULE_DISABLED", ;
        "direct registry construction cannot bypass addon constraints in legacy mode", @nFailures, @nChecks )

    hRegistry := HBBridgeBuiltinRegistry( NIL, { "bundle" => hBundle } )
    hBundle[ "dependencies" ][ 1 ] := "Missing"
    hLimited[ "permissions" ] := { "addon.execute" }
    hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hLimited )
    M1Assert( hReply[ "success" ] .AND. Empty( hReply[ "addons" ] ), ;
        "discovery hides entries requiring an additional permission", @nFailures, @nChecks )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hLimited )
    M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "FORBIDDEN", ;
        "named execution enforces the additional permission", @nFailures, @nChecks )
    hLimited[ "permissions" ] := { "addon.execute", "core.call", "service.call" }
    hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hLimited )
    M1Assert( hReply[ "success" ] .AND. Len( hReply[ "addons" ] ) == 1 .AND. ! hReply[ "addons" ][ 1 ][ "available" ], ;
        "discovery reports a denied service dependency as unavailable", @nFailures, @nChecks )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hLimited )
    M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_DEPENDENCY", ;
        "all service dependencies must be permitted", @nFailures, @nChecks )

    hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
    IF hReply[ "success" ] .AND. Len( hReply[ "addons" ] ) == 1 .AND. hb_HHasKey( hReply[ "addons" ][ 1 ], "metadata" )
        hEntry := hReply[ "addons" ][ 1 ]
        hMetadata := hEntry[ "metadata" ]
        M1Assert( hEntry[ "available" ] .AND. Len( hEntry ) == 5 .AND. Len( hMetadata ) == 4 .AND. ;
            hMetadata[ "paramsType" ] == "N" .AND. hMetadata[ "resultType" ] == "H" .AND. ;
            hMetadata[ "permission" ] == "core.call" .AND. ;
            hb_jsonEncode( hMetadata[ "dependencies" ] ) == '["Echo","Service.List"]', ;
            "discovery exposes an independent metadata snapshot without module or action", @nFailures, @nChecks )
        hMetadata[ "paramsType" ] := "H"
        hMetadata[ "dependencies" ][ 1 ] := "Missing"
        hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
        hMetadata := hReply[ "addons" ][ 1 ][ "metadata" ]
        M1Assert( hMetadata[ "paramsType" ] == "N" .AND. hMetadata[ "dependencies" ][ 1 ] == "Echo", ;
            "mutating a discovery result cannot change the catalog", @nFailures, @nChecks )
    ELSE
        M1Assert( .F., "annotated bundle publishes metadata", @nFailures, @nChecks )
    ENDIF
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => "bundle", "params" => {=>} }, hContext )
    M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "INVALID_PARAMS", ;
        "bundle parameters are checked before constructing the action envelope", @nFailures, @nChecks )
    M1Assert( ! File( cMarker ), "denied and invalid requests never execute the HRB", @nFailures, @nChecks )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", hRequest, hContext )
    M1Assert( hReply[ "success" ] .AND. hReply[ "input" ][ "action" ] == "published" .AND. ;
        hReply[ "input" ][ "params" ] == 17 .AND. File( cMarker ), ;
        "typed bundle accepts the original numeric value and runs the configured action", @nFailures, @nChecks )
    FErase( cMarker )

    hDirect[ "description" ] := "Fixture"
    hRegistry := HBBridgeBuiltinRegistry( NIL, { "direct" => hDirect } )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
    hMetadata := hReply[ "addons" ][ 1 ][ "metadata" ]
    M1Assert( Len( hMetadata ) == 5 .AND. hMetadata[ "description" ] == "Fixture" .AND. ;
        hMetadata[ "paramsType" ] == "any" .AND. hMetadata[ "resultType" ] == "H" .AND. ;
        hMetadata[ "permission" ] == "addon.execute" .AND. HB_ISARRAY( hMetadata[ "dependencies" ] ) .AND. ;
        Empty( hMetadata[ "dependencies" ] ), "description-only metadata exposes contract defaults", @nFailures, @nChecks )
    hDirect[ "dependencies" ] := { "echo" }
    hRegistry := HBBridgeBuiltinRegistry( NIL, { "direct" => hDirect } )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
    M1Assert( hReply[ "success" ] .AND. ! hReply[ "addons" ][ 1 ][ "available" ], ;
        "dependency lookup requires the exact registered service name", @nFailures, @nChecks )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => "direct", "params" => NIL }, hContext )
    M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_DEPENDENCY" .AND. ! File( cMarker ), ;
        "missing dependencies prevent direct HRB execution", @nFailures, @nChecks )

RETURN

STATIC FUNCTION M1CacheRevision( hRegistry, hContext, cName )

    LOCAL hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => cName, "params" => {=>} }, hContext )

RETURN iif( hReply[ "success" ], hb_HGetDef( hReply, "revision", "" ), "" )

STATIC PROCEDURE M1AddonCacheTests( hCatalog, hContext, cFile, cV1, cV2, nFailures, nChecks )

    LOCAL cOther := hb_DirSepAdd( hContext[ "addonRoot" ] ) + "catalog.fixture.other.hrb"

    LOCAL hRegistry, hReply, hEntry

    LOCAL lAvailable

    LOCAL nBytes := hb_BLen( cV1 ), nTTL := 100

    hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "catalog" )
    M1Assert( M1CacheRevision( hRegistry, hContext, "direct" ) == "v1" .AND. hb_MemoWrit( cFile, cV2 ) .AND. ;
        M1CacheRevision( hRegistry, hContext, "direct" ) == "v2", ;
        "default registry reads the replacement on the next call", @nFailures, @nChecks )
    hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "catalog", nBytes - 1, 60000 )
    M1Assert( M1CacheRevision( hRegistry, hContext, "direct" ) == "v2" .AND. hb_MemoWrit( cFile, cV1 ) .AND. ;
        M1CacheRevision( hRegistry, hContext, "direct" ) == "v1", ;
        "oversized HRBs execute without occupying cache space", @nFailures, @nChecks )

    BEGIN SEQUENCE
        hCatalog[ "other" ] := hb_HClone( hCatalog[ "direct" ] )
        hCatalog[ "other" ][ "module" ] := "catalog.fixture.other.hrb"
        hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "legacy", nBytes, 60000 )
        M1Assert( M1CacheRevision( hRegistry, hContext, "direct" ) == "v1" .AND. hb_MemoWrit( cFile, cV2 ), ;
            "fill the exact byte budget and replace the published HRB", @nFailures, @nChecks )
        M1Assert( hb_MemoWrit( cOther, cV1 ) .AND. M1CacheRevision( hRegistry, hContext, "other" ) == "v1" .AND. ;
            hb_MemoWrit( cOther, cV2 ) .AND. M1CacheRevision( hRegistry, hContext, "other" ) == "v2", ;
            "a full cache runs a second artifact uncached", @nFailures, @nChecks )
        M1Assert( M1CacheRevision( hRegistry, hContext, "direct" ) == "v1", ;
            "a fresh entry survives replacement and budget pressure", @nFailures, @nChecks )
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => "bundle", "params" => 17 }, hContext )
        M1Assert( hReply[ "success" ] .AND. hReply[ "revision" ] == "v1" .AND. ;
            hReply[ "input" ][ "action" ] == "published" .AND. hReply[ "input" ][ "params" ] == 17, ;
            "catalog aliases share bytes while applying their own contract", @nFailures, @nChecks )
        hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", ;
            { "module" => "catalog.fixture.hrb", "params" => NIL }, hContext )
        M1Assert( hReply[ "success" ] .AND. hReply[ "revision" ] == "v2", ;
            "legacy module calls bypass the published byte cache", @nFailures, @nChecks )
        hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "catalog", nBytes, 60000 )
        M1Assert( M1CacheRevision( hRegistry, hContext, "direct" ) == "v2", ;
            "a new registry cannot inherit another registry's bytes", @nFailures, @nChecks )
        M1Assert( FErase( cFile ) == 0, "remove a fresh cached artifact", @nFailures, @nChecks )
        hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
        lAvailable := .F.
        IF hReply[ "success" ]
            FOR EACH hEntry IN hReply[ "addons" ]
                IF hEntry[ "name" ] == "direct"
                    lAvailable := hEntry[ "available" ]
                ENDIF
            NEXT
        ENDIF
        M1Assert( lAvailable .AND. M1CacheRevision( hRegistry, hContext, "direct" ) == "v2", ;
            "discovery and execution agree while deleted bytes are still fresh", @nFailures, @nChecks )
    ALWAYS
        FErase( cOther )
        hb_HDel( hCatalog, "other" )
    END SEQUENCE

    hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "catalog" )
    M1ActiveReplacement( hRegistry, hContext, cFile, cV1, cV2, 0, @nFailures, @nChecks )
    hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "catalog", nBytes, nTTL )
    M1ActiveReplacement( hRegistry, hContext, cFile, cV1, cV2, nTTL, @nFailures, @nChecks )

    M1Assert( FErase( cFile ) == 0, "remove the published replacement", @nFailures, @nChecks )
    hb_idleSleep( ( nTTL + 50 ) / 1000 )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => "direct", "params" => NIL }, hContext )
    M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_UNAVAILABLE", ;
        "expired bytes cannot mask a missing artifact", @nFailures, @nChecks )
    hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "catalog", nBytes, 60000 )
    M1Assert( hb_MemoWrit( cFile, hb_hrbSignature() + Chr( 0 ) + Chr( 0 ) ), ;
        "publish a truncated HRB with a complete signature", @nFailures, @nChecks )
    hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => "direct", "params" => NIL }, hContext )
    M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_UNAVAILABLE", ;
        "the VM rejects an incomplete HRB", @nFailures, @nChecks )
    M1Assert( hb_MemoWrit( cFile, cV1 ) .AND. M1CacheRevision( hRegistry, hContext, "direct" ) == "v1", ;
        "a failed VM load cannot keep a repaired HRB out of the cache", @nFailures, @nChecks )
    M1CacheRejection( hContext[ "addonRoot" ], hCatalog[ "direct" ][ "module" ], cFile, cV1, cV2, @nFailures, @nChecks )

RETURN

STATIC PROCEDURE M1ActiveReplacement( hRegistry, hContext, cFile, cV1, cV2, nTTL, nFailures, nChecks )

    LOCAL cMode := iif( nTTL == 0, "uncached", "cached" ), cRevision

    LOCAL hGate := { "ready" => hb_mutexCreate(), "release" => hb_mutexCreate() }
    LOCAL hBlocked := HBBridgeContext( "cache-worker", hContext[ "addonRoot" ], hGate ), hWorker

    LOCAL lReady, lJoined

    /* Only the worker receives the gate. Replace the fixture after it has loaded v1. */
    M1Assert( hb_MemoWrit( cFile, cV1 ), cMode + " worker starts with v1 on disk", @nFailures, @nChecks )
    BEGIN SEQUENCE
        hWorker := hb_threadStart( 0, @M1CacheRevision(), hRegistry, hBlocked, "direct" )
        lReady := ! Empty( hWorker ) .AND. hb_mutexSubscribe( hGate[ "ready" ], 5 )
        M1Assert( lReady, cMode + " call entered the HRB before replacement", @nFailures, @nChecks )
        IF lReady
            M1Assert( hb_MemoWrit( cFile, cV2 ), cMode + " HRB replaced during execution", @nFailures, @nChecks )
            IF nTTL > 0
                hb_idleSleep( ( nTTL + 50 ) / 1000 )
            ENDIF
            M1Assert( M1CacheRevision( hRegistry, hContext, "direct" ) == "v2" .AND. hb_threadWait( hWorker, 0 ) == 0, ;
                cMode + " call completes on v2 while v1 is active", @nFailures, @nChecks )
        ENDIF
    ALWAYS
        hb_mutexNotify( hGate[ "release" ], .T. )
        lJoined := ! Empty( hWorker ) .AND. hb_threadWait( hWorker, 6 ) != 0 .AND. hb_threadJoin( hWorker, @cRevision )
        M1Assert( lJoined .AND. cRevision == "v1", cMode + " in-flight call completes on v1", @nFailures, @nChecks )
    END SEQUENCE

RETURN

STATIC PROCEDURE M1CacheRejection( cRoot, cModule, cFile, cV1, cV2, nFailures, nChecks )

    LOCAL hCache := HBBridgeAddonCache( hb_BLen( cV1 ), 60000 ), hFirst, hLate, hCurrent

    /* Model two failed loads of the same snapshot with one rejection arriving after repair. */
    M1Assert( HBBridgeAddonCachedArtifact( hCache, cRoot, cModule, .T., @hFirst ) == cV1 .AND. ;
        HBBridgeAddonCachedArtifact( hCache, cRoot, cModule, .T., @hLate ) == cV1 .AND. hFirst == hLate, ;
        "two readers hold the same cached generation", @nFailures, @nChecks )
    IF hFirst == NIL .OR. hLate == NIL
        RETURN
    ENDIF
    HBBridgeAddonCacheReject( hCache, hFirst )
    M1Assert( hb_MemoWrit( cFile, cV2 ) .AND. ;
        HBBridgeAddonCachedArtifact( hCache, cRoot, cModule, .T., @hCurrent ) == cV2, ;
        "a new generation replaces the rejected snapshot under the same key", @nFailures, @nChecks )
    IF hCurrent == NIL
        RETURN
    ENDIF
    HBBridgeAddonCacheReject( hCache, hLate )
    M1Assert( hb_MemoWrit( cFile, cV1 ) .AND. HBBridgeAddonCachedArtifact( hCache, cRoot, cModule, .T. ) == cV2, ;
        "late rejection preserves the cached replacement", @nFailures, @nChecks )
    HBBridgeAddonCacheReject( hCache, hCurrent )
    M1Assert( HBBridgeAddonCachedArtifact( hCache, cRoot, cModule, .T. ) == cV1, ;
        "rejecting the current replacement reloads the repaired artifact", @nFailures, @nChecks )

RETURN

#if defined( __PLATFORM__LINUX )
STATIC PROCEDURE M1AddonCatalogSymlinkTests( hContext, cFile, nFailures, nChecks )

    LOCAL cRoot := hb_DirSepAdd( hContext[ "addonRoot" ] )
    LOCAL cFileLink := cRoot + "catalog.fixture.file-link.hrb"
    LOCAL cDirLink := cRoot + "catalog.fixture.dir-link"
    LOCAL cModule

    LOCAL hCatalog, hRegistry, hReply

    LOCAL lFileLinked := .F., lDirLinked := .F.

    BEGIN SEQUENCE WITH {| oError | Break( oError ) }
        lFileLinked := hb_FLinkSym( cFile, cFileLink ) == 0
        lDirLinked := hb_FLinkSym( hContext[ "addonRoot" ], cDirLink ) == 0
        M1Assert( lFileLinked .AND. lDirLinked, "create addon file and directory symlink fixtures", @nFailures, @nChecks )
        FOR EACH cModule IN { "catalog.fixture.file-link.hrb", "catalog.fixture.dir-link/catalog.fixture.hrb" }
            hCatalog := { "linked" => { "module" => cModule, "version" => 1, "enabled" => .T., ;
                "contract" => "direct-v1" } }
            hRegistry := HBBridgeBuiltinRegistry( NIL, hCatalog, "catalog" )
            hReply := HBBridgeDispatch( hRegistry, "ADDON.List", NIL, hContext )
            M1Assert( hReply[ "success" ] .AND. Len( hReply[ "addons" ] ) == 1 .AND. ;
                ! hReply[ "addons" ][ 1 ][ "available" ], ;
                "discovery marks symlink artifact unavailable: " + cModule, @nFailures, @nChecks )
            hReply := HBBridgeDispatch( hRegistry, "ADDON.Execute", { "name" => "linked", "params" => NIL }, hContext )
            M1Assert( ! hReply[ "success" ] .AND. hReply[ "code" ] == "ADDON_UNAVAILABLE", ;
                "named execution refuses symlink artifact: " + cModule, @nFailures, @nChecks )
        NEXT
    ALWAYS
        IF lFileLinked
            FErase( cFileLink )
        ENDIF
        IF lDirLinked
            FErase( cDirLink )
        ENDIF
    END SEQUENCE

RETURN
#endif
