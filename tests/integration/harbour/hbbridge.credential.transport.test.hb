/* Released to Public Domain. */

PROCEDURE HBBridgeCredentialTransportTests( nFailures, nChecks )

    LOCAL aCases := { "missing", "altered", "wrong-key" }

    LOCAL cCase, cError, cKey, cPath, cToken, cWrongKey

    LOCAL hConfig, hFile, hHTTP, hRegistry, hTCP

    LOCAL lKeyCreated := .F., lPrepared := .T., lWrongKeyCreated := .F.

    LOCAL nHandle := hb_FTempCreateEx( @cPath, hb_cwd(), "HBWirePrivate", ".json" )

    LOCAL xFailure

    M1Assert( nHandle >= 0, "credential transport owns its synthetic configuration", @nFailures, @nChecks )
    IF nHandle < 0
        RETURN
    ENDIF
    FClose( nHandle )
    cKey := cPath + ".HBWirePrivate.key"
    cWrongKey := cPath + ".HBWirePrivate.other.key"
    cToken := "HBWirePrivate" + Left( hb_MD5( cPath ), 16 )
    BEGIN SEQUENCE WITH {|oError| Break( oError ) }
        lKeyCreated := HBBridgeCredentialCreateKey( cKey, @cError )
        M1Assert( lKeyCreated .AND. ! hb_FileExists( cKey + ".absent" ), ;
            "credential transport owns a fresh key and a missing-key reference", @nFailures, @nChecks )
        IF ! lKeyCreated .OR. hb_FileExists( cKey + ".absent" )
            BREAK
        ENDIF
        lWrongKeyCreated := HBBridgeCredentialCreateKey( cWrongKey, @cError )
        M1Assert( lWrongKeyCreated, "credential transport creates an independent file key", @nFailures, @nChecks )
        IF ! lWrongKeyCreated
            BREAK
        ENDIF
        hFile := { "sqlProfiles" => {=>}, "credentials" => {=>}, "credentialKeys" => {=>} }
        FOR EACH cCase IN aCases
            lPrepared := WireProfile( hFile, cCase, cKey, cWrongKey, cToken ) .AND. lPrepared
        NEXT
        M1Assert( lPrepared, "original credentials authenticate before fault injection", @nFailures, @nChecks )
        IF ! lPrepared .OR. ! hb_MemoWrit( cPath, hb_jsonEncode( hFile ) )
            M1Assert( .F., "credential transport writes the fixture", @nFailures, @nChecks )
            BREAK
        ENDIF
        hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
        M1Assert( HB_ISHASH( hConfig ), "protected transport configuration loads", @nFailures, @nChecks )
        IF ! HB_ISHASH( hConfig )
            BREAK
        ENDIF
        hConfig[ "httpHost" ] := "127.0.0.1"
        hConfig[ "httpPassword" ] := cToken
        hRegistry := HBBridgeBuiltinRegistry( hConfig[ "sqlProfiles" ] )
        hTCP := HBBridgeServerStart( 0, 4, "127.0.0.1", hRegistry, NIL, hConfig )
        hConfig[ "httpPort" ] := HBBridgeHTTPTestFreePort()
        hHTTP := HBBridgeHTTPStart( hConfig, hRegistry, NIL, @cError )
        M1Assert( HB_ISHASH( hTCP ) .AND. HB_ISHASH( hHTTP ), ;
            "credential TCP and HTTP listeners start on loopback", @nFailures, @nChecks )
        IF HB_ISHASH( hTCP ) .AND. HB_ISHASH( hHTTP )
            FOR EACH cCase IN aCases
                WireCase( cCase, hTCP[ "port" ], hConfig, @nFailures, @nChecks )
            NEXT
            WireParallel( aCases, hTCP[ "port" ], hConfig, @nFailures, @nChecks )
            M1Assert( ! HBBridgeODBCPoolingInfo()[ "frozen" ], ;
                "credential failures leave the ODBC connection path untouched", @nFailures, @nChecks )
        ENDIF
    RECOVER USING xFailure
        IF xFailure != NIL
            M1Assert( .F., "unexpected credential transport fixture error", @nFailures, @nChecks )
        ENDIF
    ALWAYS
        IF HB_ISHASH( hHTTP )
            M1Assert( HBBridgeHTTPStop( hHTTP ), "credential HTTP listener stops", @nFailures, @nChecks )
        ENDIF
        IF HB_ISHASH( hTCP )
            M1Assert( HBBridgeServerStop( hTCP ), "credential TCP listener stops", @nFailures, @nChecks )
        ENDIF
        IF lWrongKeyCreated
            M1Assert( FErase( cWrongKey ) == 0, "credential transport removes independent key", @nFailures, @nChecks )
        ENDIF
        IF lKeyCreated
            M1Assert( FErase( cKey ) == 0, "credential transport removes owned key", @nFailures, @nChecks )
        ENDIF
        M1Assert( FErase( cPath ) == 0, "credential transport removes owned configuration", @nFailures, @nChecks )
    END SEQUENCE
RETURN

STATIC FUNCTION WireProfile( hFile, cCase, cKey, cWrongKey, cToken )

    LOCAL cAlias := "wire/" + cCase, cBytes, cEnvelope, cError, cId := cToken + "ref" + cCase
    LOCAL cKeyId := cToken + "key" + cCase, cPassword := cToken + "pass" + cCase, cUser := cToken + "user" + cCase
    LOCAL cKeyLocation := cKey

    cEnvelope := HBBridgeCredentialEncrypt( cKey, cAlias, cId, cKeyId, cUser, cPassword, @cError )
    IF ! HB_ISSTRING( cEnvelope ) .OR. ;
        ! ( HBBridgeCredentialDecrypt( cKey, cAlias, cId, cKeyId, cUser, cEnvelope, @cError ) == cPassword )
        RETURN .F.
    ENDIF
    DO CASE
    CASE cCase == "missing"
        cKeyLocation := cKey + ".absent"
    CASE cCase == "wrong-key"
        cKeyLocation := cWrongKey
    CASE cCase == "altered"
        cBytes := hb_base64Decode( hb_BSubStr( cEnvelope, 8 ) )
        hb_BPoke( @cBytes, hb_BLen( cBytes ), hb_bitXor( hb_BCode( hb_BRight( cBytes, 1 ) ), 1 ) )
        cEnvelope := "enc:v1:" + hb_base64Encode( cBytes )
    ENDCASE
    hFile[ "sqlProfiles" ][ cAlias ] := { "driver" => "mssql", "dsn" => Left( cToken, 24 ), ;
        "authentication" => "sql", "credential" => cId }
    hFile[ "credentials" ][ cId ] := { "user" => cUser, "password" => cEnvelope, "keyId" => cKeyId }
    hFile[ "credentialKeys" ][ cKeyId ] := { "provider" => "file", "location" => cKeyLocation }
RETURN .T.

STATIC PROCEDURE WireCase( cCase, nPort, hConfig, nFailures, nChecks )

    LOCAL cAlias := "wire/" + cCase, cAuth := "Bearer " + hConfig[ "httpPassword" ], cError

    LOCAL hCredential := hConfig[ "sqlProfiles" ][ cAlias ][ "credential" ], hResult

    M1Assert( HBBridgeCredentialDecrypt( hCredential[ "keyPath" ], cAlias, hCredential[ "id" ], hCredential[ "keyId" ], ;
        hCredential[ "user" ], hCredential[ "envelope" ], @cError ) == NIL .AND. ;
        cError == iif( cCase == "missing", "KEY_UNAVAILABLE", "AUTHENTICATION_FAILED" ), ;
        "provider distinguishes the injected credential fault: " + cCase, @nFailures, @nChecks )
    M1Assert( HBBridgeSQLConnection( cAlias, hConfig[ "sqlProfiles" ][ cAlias ], @cError ) == NIL .AND. ;
        cError == "SQL credential is unavailable.", "resolver rejects credential: " + cCase, @nFailures, @nChecks )
    hResult := WireExchange( "TCP", nPort, cAuth, cCase, 42 )
    M1Assert( hResult[ "failure" ], "TCP returns the sanitized credential failure: " + cCase, @nFailures, @nChecks )
    M1Assert( hResult[ "echo" ], "TCP Echo after " + cCase, @nFailures, @nChecks )
    hResult := WireExchange( "HTTP", hConfig[ "httpPort" ], cAuth, cCase, 42 )
    M1Assert( hResult[ "failure" ], "HTTP returns the sanitized credential failure: " + cCase, @nFailures, @nChecks )
    M1Assert( hResult[ "echo" ], "HTTP Echo after " + cCase, @nFailures, @nChecks )
RETURN

STATIC PROCEDURE WireParallel( aCases, nTCPPort, hConfig, nFailures, nChecks )

    LOCAL cAuth := "Bearer " + hConfig[ "httpPassword" ], cCase, cLabel

    LOCAL hPorts := { "TCP" => nTCPPort, "HTTP" => hConfig[ "httpPort" ] }
    LOCAL hReady := hb_mutexCreate(), hStart := hb_mutexCreate(), hThreads := {=>}, hThread, hResult

    LOCAL lReady := .F., lJoined

    LOCAL nId := 0, nIndex, nPort

    BEGIN SEQUENCE WITH {|oError| Break( oError ) }
        FOR EACH cCase IN aCases
            FOR EACH nPort IN hPorts
                cLabel := nPort:__enumKey() + " " + cCase
                nId++
                hThreads[ cLabel ] := hb_threadStart( 0, @WireWorker(), hReady, hStart, ;
                    nPort:__enumKey(), nPort, cAuth, cCase, nId )
                IF Empty( hThreads[ cLabel ] )
                    BREAK
                ENDIF
            NEXT
        NEXT
        FOR nIndex := 1 TO nId
            IF ! hb_mutexSubscribe( hReady, 5 )
                BREAK
            ENDIF
        NEXT
        lReady := .T.
    RECOVER
        lReady := .F.
    ALWAYS
        /* Each worker consumes one queued start event, even if it arrives late. */
        FOR EACH hThread IN hThreads
            IF ! Empty( hThread )
                hb_mutexNotify( hStart, lReady )
            ENDIF
        NEXT
        FOR EACH hThread IN hThreads
            hResult := NIL
            cLabel := hThread:__enumKey()
            lJoined := ! Empty( hThread ) .AND. hb_threadJoin( hThread, @hResult )
            M1Assert( lJoined .AND. HB_ISHASH( hResult ), "parallel worker completed: " + cLabel, @nFailures, @nChecks )
            IF HB_ISHASH( hResult )
                M1Assert( hResult[ "failure" ], "parallel sanitized credential failure: " + cLabel, @nFailures, @nChecks )
                M1Assert( hResult[ "echo" ], "parallel matching Echo after failure: " + cLabel, @nFailures, @nChecks )
            ENDIF
        NEXT
    END SEQUENCE
    M1Assert( lReady, "all credential clients reached the start gate", @nFailures, @nChecks )
RETURN

STATIC FUNCTION WireWorker( hReady, hStart, cRoute, nPort, cAuth, cCase, nId )

    LOCAL hResult

    LOCAL lStart := .F.

    BEGIN SEQUENCE WITH {|oError| Break( oError ) }
        hb_mutexNotify( hReady, .T. )
        IF hb_mutexSubscribe( hStart, 15, @lStart ) .AND. lStart
            hResult := WireExchange( cRoute, nPort, cAuth, cCase, nId )
        ENDIF
    RECOVER
        hResult := NIL
    END SEQUENCE
RETURN hResult

STATIC FUNCTION WireExchange( cRoute, nPort, cAuth, cCase, nId )

    LOCAL cEcho := hb_jsonEncode( { "service" => "Echo", "params" => { "id" => nId } } ), cPlain
    LOCAL cRequest := hb_jsonEncode( { "service" => "RPCRDD.Query", "params" => { "alias" => "wire/" + cCase, "sql" => "SELECT 1" } } )

    LOCAL hContract := { "code" => "CONNECTION_FAILED", "error" => "Database connection is unavailable." }, hResponse

    LOCAL lFailure, lEcho

    IF cRoute == "TCP"
        hResponse := MTRequest( nPort, cRequest,, @cPlain )
        lFailure := HBBridgeTestSQLSafeFailure( hResponse, hContract ) .AND. WireClean( cPlain )
        hResponse := MTRequest( nPort, cEcho,, @cPlain )
        lEcho := WireEcho( hResponse, nId ) .AND. WireClean( cPlain )
    ELSE
        hResponse := HBBridgeHTTPTestRequest( nPort, "POST", "/api/v1/rpc", cRequest, cAuth )
        lFailure := hResponse[ "status" ] == 500 .AND. HBBridgeTestSQLSafeFailure( hResponse[ "json" ], hContract ) .AND. ;
            WireClean( hResponse[ "headers" ] + hResponse[ "decodedBody" ] )
        hResponse := HBBridgeHTTPTestRequest( nPort, "POST", "/api/v1/rpc", cEcho, cAuth )
        lEcho := hResponse[ "status" ] == 200 .AND. WireEcho( hResponse[ "json" ], nId ) .AND. ;
            WireClean( hResponse[ "headers" ] + hResponse[ "decodedBody" ] )
    ENDIF
RETURN { "failure" => lFailure, "echo" => lEcho }

STATIC FUNCTION WireClean( cPlain )
RETURN HB_ISSTRING( cPlain ) .AND. ! Empty( cPlain ) .AND. ! ( "HBWirePrivate" $ cPlain ) .AND. ! ( "enc:v1:" $ cPlain )

STATIC FUNCTION WireEcho( hResponse, nId )
RETURN HB_ISHASH( hResponse ) .AND. hb_HGetDef( hResponse, "success", .F. ) == .T. .AND. ;
    HB_ISHASH( hb_HGetDef( hResponse, "params", NIL ) ) .AND. hb_HGetDef( hResponse[ "params" ], "id", NIL ) == nId
