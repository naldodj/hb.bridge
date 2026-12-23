/* Released to Public Domain. */
PROCEDURE M1INIConfigTests( nFailures, nChecks )

    LOCAL cError, cIni, cBad, cCase, cAutoFile := hb_FNameDir( hb_ProgName() ) + "hbbridge.ini"
    LOCAL cPrevious := NIL

    LOCAL hINI, hJSON, hInfo

    cIni := "[General]" + hb_eol() + "MaxWorkers=3" + hb_eol() + ;
        "AddonRoot=../addons" + hb_eol() + "[Protheus]" + hb_eol() + ;
        "Host=127.0.0.1" + hb_eol() + "Port=1700" + hb_eol() + ;
        "MaxPayloadBytes=0" + hb_eol() + "MaxWireBytes=0" + hb_eol() + ;
        "ReadChunkBytes=8192" + hb_eol() + "TimeoutMs=0" + hb_eol() + ;
        "[NETIO]" + hb_eol() + "Root=files" + hb_eol() + "Password=test;#=secret" + hb_eol() + ;
        "TimeoutMs=0" + hb_eol() + "[Admin]" + hb_eol() + "Password=" + hb_eol() + ;
        "[HTTP]" + hb_eol() + "ListenBacklog=32" + hb_eol() + ;
        "[SQL]" + hb_eol() + "ODBCPooling=driver" + hb_eol() + ;
        "[SQL/SqliteDemo]" + hb_eol() + "Driver=SQLite" + hb_eol() + "Database=sample.sqlite3" + hb_eol()
    hb_MemoWrit( "config-test/host.ini", cIni )
    hb_MemoWrit( "config-test/equivalent.json", ;
        '{"maxWorkers":3,"addonRoot":"../addons","protheusHost":"127.0.0.1",' + ;
        '"protheusPort":1700,"protheusMaxPayloadBytes":0,"protheusMaxWireBytes":0,' + ;
        '"protheusReadChunkBytes":8192,"protheusTimeoutMs":0,"netioRoot":"files",' + ;
        '"netioPassword":"test;#=secret","netioTimeout":0,"adminPassword":"","httpListenBacklog":32,' + ;
        '"sqlODBCPooling":"driver","sqlProfiles":{"SqliteDemo":{"driver":"sqlite","database":"sample.sqlite3"}}}' )
    hINI := HBBridgeConfig( { "-config=config-test/host.ini" }, @cError )
    hJSON := HBBridgeConfig( { "-config=config-test/equivalent.json" } )
    M1Assert( hINI != NIL .AND. hJSON != NIL .AND. ;
        hb_jsonEncode( hINI ) == hb_jsonEncode( hJSON ), ;
        "INI and JSON normalize to the same typed configuration: " + cError, @nFailures, @nChecks )
    M1Assert( hINI[ "sqlODBCPooling" ] == "driver" .AND. ;
        HBBridgeODBCPoolingInfo()[ "mode" ] == "off", ;
        "configuration parsing does not change native process pooling", @nFailures, @nChecks )
    hJSON := HBBridgeConfig( { "-config=config-test/host.ini", "-odbcpooling=off" }, @cError )
    M1Assert( hJSON != NIL .AND. hJSON[ "sqlODBCPooling" ] == "off", ;
        "CLI overrides INI ODBC pooling policy", @nFailures, @nChecks )
    M1Assert( hINI[ "netioPassword" ] == "test;#=secret" .AND. Empty( hINI[ "adminPassword" ] ) .AND. ;
        hINI[ "sqlProfiles" ][ "SqliteDemo" ][ "database" ] == ;
        HBBridgeAbsolutePath( "config-test/sample.sqlite3", hb_cwd() ), ;
        "INI preserves password punctuation, empty admin and relative SQLite paths", @nFailures, @nChecks )
    hINI := HBBridgeConfig( { "-port=1701", "-maxworkers=4", "-httplistenbacklog=31", ;
        "-config=config-test/host.ini" }, @cError )
    M1Assert( hINI != NIL .AND. hINI[ "protheusPort" ] == 1701 .AND. hINI[ "maxWorkers" ] == 4 .AND. ;
        hINI[ "httpListenBacklog" ] == 31, ;
        "CLI overrides INI regardless of argument order", @nFailures, @nChecks )
    hINI := HBBridgeConfig( { "--config-info", "-config=config-test/host.ini", "-netioroot=cli-ini" } )
    M1Assert( hINI != NIL .AND. hINI[ "netioRoot" ] == HBBridgeAbsolutePath( "cli-ini", hb_cwd() ), ;
        "INI CLI paths remain relative to working directory", @nFailures, @nChecks )
    hb_MemoWrit( "config-test/mssql.INI", Chr( 239 ) + Chr( 187 ) + Chr( 191 ) + ;
        "; comment" + Chr( 13 ) + Chr( 10 ) + "# comment" + Chr( 13 ) + Chr( 10 ) + ;
        "[sql/MssqlDemo]" + Chr( 13 ) + Chr( 10 ) + Chr( 9 ) + "driver = MSSQL" + Chr( 9 ) + ;
        Chr( 13 ) + Chr( 10 ) + "ConnectionString = DSN=fixture;UID=include user;PWD=a#b;c=d;" )
    hINI := HBBridgeConfig( { "-config=config-test/mssql.INI" }, @cError )
    M1Assert( hINI != NIL .AND. hINI[ "sqlProfiles" ][ "MssqlDemo" ][ "driver" ] == "mssql" .AND. ;
        hINI[ "sqlProfiles" ][ "MssqlDemo" ][ "connectionString" ] == ;
        "DSN=fixture;UID=include user;PWD=a#b;c=d;", ;
        "INI handles BOM/CRLF/tabs/case while preserving complete ODBC values", @nFailures, @nChecks )
    hInfo := HBBridgeConfigInfo( hINI )
    M1Assert( hInfo[ "httpListenBacklog" ] == hINI[ "httpListenBacklog" ], ;
        "config-info exposes the requested HTTP listen backlog", @nFailures, @nChecks )
    M1Assert( hInfo[ "sqlODBCPooling" ] == "off", ;
        "config-info exposes requested ODBC pooling without enabling it", @nFailures, @nChecks )
    M1Assert( hInfo[ "configVersion" ] == 1 .AND. hInfo[ "sqlProfiles" ][ "MssqlDemo" ][ "driver" ] == "mssql" .AND. ;
        ! ( "DSN=" $ hb_jsonEncode( hInfo ) ) .AND. ! ( "PWD=" $ hb_jsonEncode( hInfo ) ) .AND. ;
        Len( hInfo[ "sqlProfiles" ][ "MssqlDemo" ] ) == 1, ;
        "config-info metadata omits passwords, DSN and storage paths", @nFailures, @nChecks )

    hb_MemoWrit( "config-test/multiple.ini", ;
        "[SQL/sqlite_demo]" + hb_eol() + "Driver=sqlite" + hb_eol() + "Database=:memory:" + hb_eol() + ;
        "[SQL/MSSQL/pData]" + hb_eol() + "Driver=mssql" + hb_eol() + ;
        "ConnectionString=DSN=pData;Trusted_Connection=Yes;" + hb_eol() )
    hINI := HBBridgeConfig( { "-config=config-test/multiple.ini" }, @cError )
    M1Assert( hINI != NIL .AND. Len( hINI[ "sqlProfiles" ] ) == 2 .AND. ;
        hb_HHasKey( hINI[ "sqlProfiles" ], "MSSQL/pData" ) .AND. ;
        ! hb_HHasKey( hINI[ "sqlProfiles" ], "mssql/pdata" ), ;
        "multiple INI profiles preserve slash and case in opaque aliases", @nFailures, @nChecks )
    hInfo := HBBridgeConfigInfo( hINI )
    M1Assert( Len( hInfo[ "sqlProfiles" ] ) == 2 .AND. ;
        hInfo[ "sqlProfiles" ][ "MSSQL/pData" ][ "driver" ] == "mssql" .AND. ;
        ! ( "DSN=" $ hb_jsonEncode( hInfo ) ), ;
        "multiple profile metadata remains sanitized", @nFailures, @nChecks )
    FOR EACH cBad IN { ;
        "empty" => "", "noSection" => "Port=1512", "invalidLine" => "[General]" + hb_eol() + "broken", ;
        "unknownSection" => "[Service]" + hb_eol() + "Name=x", ;
        "unknownKey" => "[General]" + hb_eol() + "Workerz=1", ;
        "duplicateSection" => "[General]" + hb_eol() + "[general]", ;
        "duplicateKey" => "[Protheus]" + hb_eol() + "Port=1512" + hb_eol() + "port=1700", ;
        "openSection" => "[Protheus", "emptySection" => "[]", ;
        "emptyProfile" => "[SQL/]", "badNumber" => "[Protheus]" + hb_eol() + "Port=1512x", ;
        "outOfRange" => "[Protheus]" + hb_eol() + "Port=65536", ;
        "invalidODBCPooling" => "[SQL]" + hb_eol() + "ODBCPooling=auto", ;
        "zeroHTTPBacklog" => "[HTTP]" + hb_eol() + "ListenBacklog=0", ;
        "fractionalHTTPBacklog" => "[HTTP]" + hb_eol() + "ListenBacklog=1.5", ;
        "missingDriver" => "[SQL/demo]" + hb_eol() + "Database=:memory:", ;
        "extraProfileKey" => "[SQL/demo]" + hb_eol() + "Driver=sqlite" + hb_eol() + "User=x", ;
        "include" => "include config-test/host.ini", ;
        "nulValue" => "[NETIO]" + hb_eol() + "Password=x" + Chr( 0 ), ;
        "inlineComment" => "[Protheus]" + hb_eol() + "Port=1512 # comment" }
        cCase := cBad:__enumKey()
        hb_MemoWrit( "config-test/bad.ini", cBad )
        hINI := HBBridgeConfig( { "-config=config-test/bad.ini" }, @cError )
        M1Assert( hINI == NIL .AND. ! Empty( cError ), "INI rejects " + cCase, @nFailures, @nChecks )
    NEXT
    M1Assert( HBBridgeConfig( { "-config=F:relative.ini" }, @cError ) == NIL .AND. ! Empty( cError ), ;
        "invalid explicit config path cannot fall back to automatic INI", @nFailures, @nChecks )

    /* The runner's executable directory is isolated. Restore any prior file. */
    IF hb_FileExists( cAutoFile )
        cPrevious := hb_MemoRead( cAutoFile )
    ENDIF
    BEGIN SEQUENCE WITH {| oError | Break( oError ) }
        hb_MemoWrit( cAutoFile, "[General]" + hb_eol() + "MaxWorkers=7" )
        hINI := HBBridgeConfig( {} )
        M1Assert( hINI != NIL .AND. hINI[ "maxWorkers" ] == 7, ;
            "default hbbridge.ini is loaded from the executable directory", @nFailures, @nChecks )
        hINI := HBBridgeConfig( { "-config=config-test/equivalent.json" } )
        M1Assert( hINI != NIL .AND. hINI[ "maxWorkers" ] == 3, ;
            "explicit JSON replaces automatic INI instead of merging two files", @nFailures, @nChecks )
    ALWAYS
        IF cPrevious == NIL
            FErase( cAutoFile )
        ELSE
            hb_MemoWrit( cAutoFile, cPrevious )
        ENDIF
    END SEQUENCE

    M1StructuredSQLConfigTests( @nFailures, @nChecks )
    M1AddonCatalogConfigTests( @nFailures, @nChecks )
    M1AddonDirectoryConfigTests( @nFailures, @nChecks )
    M1AddonMetadataConfigTests( @nFailures, @nChecks )
    M1ExternalAddonCatalogTests( @nFailures, @nChecks )

RETURN

STATIC PROCEDURE M1StructuredSQLConfigTests( nFailures, nChecks )

    LOCAL cPassword := "a#;=}}" + hb_UTF8Chr( 233 ) + ";UID=extra", cCase, cError, cINI, cField, cControl

    LOCAL hBase := { "driver" => "mssql", "authentication" => "sql", "dsn" => "fixture", ;
        "username" => "reader", "password" => "synthetic-private-password" }
    LOCAL hProfiles := { ;
        "dsnSQL" => { "driver" => "mssql", "authentication" => "sql", "dsn" => "fixture", ;
            "database" => "db;}", "username" => "reader;PWD=override}", "password" => cPassword, ;
            "encrypt" => "mandatory", "trustServerCertificate" => .F. }, ;
        "dsnIntegrated" => { "driver" => "mssql", "authentication" => "integrated", ;
            "dsn" => "fixture", "database" => "override" }, ;
        "directSQL" => { "driver" => "mssql", "authentication" => "sql", ;
            "odbcDriver" => "ODBC Driver 18 for SQL Server", "server" => "tcp:localhost,1433", ;
            "database" => "sample", "username" => "reader", "password" => "fixture", ;
            "encrypt" => "optional", "trustServerCertificate" => .T. }, ;
        "directIntegrated" => { "driver" => "mssql", "authentication" => "integrated", ;
            "odbcDriver" => "ODBC Driver 18 for SQL Server", "server" => "localhost", ;
            "database" => "sample", "encrypt" => "strict", "trustServerCertificate" => .F. } }
    LOCAL hExpected := { ;
        "dsnSQL" => "DSN=fixture;DATABASE={db;}}};Trusted_Connection=No;" + ;
            "UID={reader;PWD=override}}};PWD={a#;=}}}}" + hb_UTF8Chr( 233 ) + ;
            ";UID=extra};Encrypt=Yes;TrustServerCertificate=No;", ;
        "dsnIntegrated" => "DSN=fixture;DATABASE={override};Trusted_Connection=Yes;", ;
        "directSQL" => "DRIVER={ODBC Driver 18 for SQL Server};SERVER={tcp:localhost,1433};" + ;
            "DATABASE={sample};Trusted_Connection=No;UID={reader};PWD={fixture};" + ;
            "Encrypt=No;TrustServerCertificate=Yes;", ;
        "directIntegrated" => "DRIVER={ODBC Driver 18 for SQL Server};SERVER={localhost};" + ;
            "DATABASE={sample};Trusted_Connection=Yes;Encrypt=Strict;TrustServerCertificate=No;" }
    LOCAL hControls := { "nul" => Chr( 0 ), "cr" => Chr( 13 ), "lf" => Chr( 10 ) }
    LOCAL hBad := {=>}, hProfile, hINI, hJSON, hInfo, hNormalized

    FOR EACH hProfile IN hProfiles
        cCase := hProfile:__enumKey()
        cINI := StructuredSQLTestINI( hProfile )
        hb_MemoWrit( "config-test/structured.ini", cINI )
        hb_MemoWrit( "config-test/structured.json", ;
            hb_jsonEncode( { "sqlProfiles" => { "MSSQL/pData" => hProfile } } ) )
        hINI := HBBridgeConfig( { "-config=config-test/structured.ini" }, @cError )
        hJSON := HBBridgeConfig( { "-config=config-test/structured.json" }, @cError )
        M1Assert( hINI != NIL .AND. hJSON != NIL .AND. hb_jsonEncode( hINI ) == hb_jsonEncode( hJSON ), ;
            "structured MSSQL INI/JSON parity: " + cCase, @nFailures, @nChecks )
        IF hINI != NIL
            hNormalized := hINI[ "sqlProfiles" ][ "MSSQL/pData" ]
            M1Assert( Len( hNormalized ) == 2 .AND. hNormalized[ "driver" ] == "mssql" .AND. ;
                hNormalized[ "connectionString" ] == hExpected[ cCase ], ;
                "structured MSSQL attributes normalize exactly: " + cCase, @nFailures, @nChecks )
            hInfo := HBBridgeConfigInfo( hINI )
            M1Assert( Len( hInfo[ "sqlProfiles" ][ "MSSQL/pData" ] ) == 1 .AND. ;
                ! ( "PWD=" $ hb_jsonEncode( hInfo ) ) .AND. ! ( "DSN=" $ hb_jsonEncode( hInfo ) ) .AND. ;
                ! ( cPassword $ hb_jsonEncode( hInfo ) ), ;
                "structured MSSQL metadata contains only its driver: " + cCase, @nFailures, @nChecks )
        ELSE
            M1Assert( .F., "structured MSSQL accepted profile: " + cCase, @nFailures, @nChecks )
        ENDIF
    NEXT

    hProfile := hb_HClone( hBase )
    hProfile[ "password" ] := " " + Chr( 9 ) + "fixture " + Chr( 9 )
    hb_MemoWrit( "config-test/structured.ini", StructuredSQLTestINI( hProfile ) )
    hINI := HBBridgeConfig( { "-config=config-test/structured.ini" }, @cError )
    hNormalized := HBBridgeSQLProfiles( { "test" => hProfile }, hb_cwd(), @cError )
    M1Assert( hINI != NIL .AND. hINI[ "sqlProfiles" ][ "MSSQL/pData" ][ "connectionString" ] == ;
        "DSN=fixture;Trusted_Connection=No;UID={reader};PWD={fixture};" .AND. ;
        hNormalized != NIL .AND. hNormalized[ "test" ][ "connectionString" ] == ;
        "DSN=fixture;Trusted_Connection=No;UID={reader};PWD={ " + Chr( 9 ) + "fixture " + Chr( 9 ) + "};", ;
        "INI trims password edges while JSON/native configuration preserves them", @nFailures, @nChecks )
    hProfile[ "password" ] := "   "
    hb_MemoWrit( "config-test/structured.ini", StructuredSQLTestINI( hProfile ) )
    hINI := HBBridgeConfig( { "-config=config-test/structured.ini" }, @cError )
    hNormalized := HBBridgeSQLProfiles( { "test" => hProfile }, hb_cwd(), @cError )
    M1Assert( hINI == NIL .AND. hNormalized != NIL .AND. ;
        hNormalized[ "test" ][ "connectionString" ] == ;
        "DSN=fixture;Trusted_Connection=No;UID={reader};PWD={   };", ;
        "INI rejects a trimmed empty password; literal JSON spaces are not rewritten", @nFailures, @nChecks )
    hProfile[ "password" ] := '"fixture"'
    hb_MemoWrit( "config-test/structured.ini", StructuredSQLTestINI( hProfile ) )
    hINI := HBBridgeConfig( { "-config=config-test/structured.ini" }, @cError )
    M1Assert( hINI != NIL .AND. hINI[ "sqlProfiles" ][ "MSSQL/pData" ][ "connectionString" ] == ;
        'DSN=fixture;Trusted_Connection=No;UID={reader};PWD={"fixture"};', ;
        "INI password quotes are literal characters", @nFailures, @nChecks )

    hBad[ "missingAuthentication" ] := hb_HClone( hBase )
    hb_HDel( hBad[ "missingAuthentication" ], "authentication" )
    hBad[ "unsupportedAuthentication" ] := hb_HClone( hBase )
    hBad[ "unsupportedAuthentication" ][ "authentication" ] := "automatic"
    hBad[ "missingPassword" ] := hb_HClone( hBase )
    hb_HDel( hBad[ "missingPassword" ], "password" )
    hBad[ "emptyPassword" ] := hb_HClone( hBase )
    hBad[ "emptyPassword" ][ "password" ] := ""
    hBad[ "missingUsername" ] := hb_HClone( hBase )
    hb_HDel( hBad[ "missingUsername" ], "username" )
    hBad[ "blankUsername" ] := hb_HClone( hBase )
    hBad[ "blankUsername" ][ "username" ] := "   "
    hBad[ "integratedCredentials" ] := hb_HClone( hBase )
    hBad[ "integratedCredentials" ][ "authentication" ] := "integrated"
    hBad[ "integratedEmptyUsername" ] := hb_HClone( hProfiles[ "dsnIntegrated" ] )
    hBad[ "integratedEmptyUsername" ][ "username" ] := ""
    hBad[ "integratedEmptyPassword" ] := hb_HClone( hProfiles[ "dsnIntegrated" ] )
    hBad[ "integratedEmptyPassword" ][ "password" ] := ""
    hBad[ "mixedConnectionForms" ] := hb_HClone( hBase )
    hBad[ "mixedConnectionForms" ][ "connectionString" ] := "DSN=fixture;"
    hBad[ "dsnAndServer" ] := hb_HClone( hBase )
    hBad[ "dsnAndServer" ][ "server" ] := "localhost"
    hBad[ "dsnAndDriver" ] := hb_HClone( hBase )
    hBad[ "dsnAndDriver" ][ "odbcDriver" ] := "ODBC Driver 18 for SQL Server"
    hBad[ "missingODBCDriver" ] := hb_HClone( hProfiles[ "directSQL" ] )
    hb_HDel( hBad[ "missingODBCDriver" ], "odbcDriver" )
    hBad[ "missingServer" ] := hb_HClone( hProfiles[ "directSQL" ] )
    hb_HDel( hBad[ "missingServer" ], "server" )
    hBad[ "missingDatabase" ] := hb_HClone( hProfiles[ "directSQL" ] )
    hb_HDel( hBad[ "missingDatabase" ], "database" )
    hBad[ "unknownKey" ] := hb_HClone( hBase )
    hBad[ "unknownKey" ][ "synthetic-private-password" ] := "unknown"
    hBad[ "invalidEncrypt" ] := hb_HClone( hBase )
    hBad[ "invalidEncrypt" ][ "encrypt" ] := "yes"
    hBad[ "stringTrust" ] := hb_HClone( hBase )
    hBad[ "stringTrust" ][ "trustServerCertificate" ] := "false"
    FOR EACH cControl IN { "leftBracket" => "[", "rightBracket" => "]", ;
        "leftBrace" => "{", "rightBrace" => "}", "leftParenthesis" => "(", "rightParenthesis" => ")", ;
        "comma" => ",", "semicolon" => ";", "question" => "?", "asterisk" => "*", ;
        "equal" => "=", "exclamation" => "!", "at" => "@", "backslash" => Chr( 92 ), ;
        "tab" => Chr( 9 ), "control" => Chr( 1 ), "delete" => Chr( 127 ) }
        hBad[ "dsn" + cControl:__enumKey() ] := hb_HClone( hBase )
        hBad[ "dsn" + cControl:__enumKey() ][ "dsn" ] := "fixture" + cControl + "tail"
    NEXT
    hBad[ "dsnLeadingSpace" ] := hb_HClone( hBase )
    hBad[ "dsnLeadingSpace" ][ "dsn" ] := " fixture"
    hBad[ "dsnTrailingSpace" ] := hb_HClone( hBase )
    hBad[ "dsnTrailingSpace" ][ "dsn" ] := "fixture "
    hBad[ "dsnInjection" ] := hb_HClone( hBase )
    hBad[ "dsnInjection" ][ "dsn" ] := "fixture;Trusted_Connection=Yes;UID=other"
    FOR EACH cField IN { "authentication" => .T., "dsn" => .T., "username" => .T., "password" => .T. }
        cCase := cField:__enumKey()
        hBad[ "numeric" + cCase ] := hb_HClone( hBase )
        hBad[ "numeric" + cCase ][ cCase ] := 123
    NEXT
    FOR EACH cField IN { "odbcDriver" => .T., "server" => .T., "database" => .T., ;
        "username" => .T., "password" => .T. }
        cCase := cField:__enumKey()
        FOR EACH cControl IN hControls
            hBad[ cCase + cControl:__enumKey() ] := hb_HClone( hProfiles[ "directSQL" ] )
            hBad[ cCase + cControl:__enumKey() ][ cCase ] := "synthetic-private-password" + cControl
        NEXT
    NEXT
    hBad[ "rawCR" ] := { "driver" => "mssql", "connectionString" => "DSN=fixture;" + Chr( 13 ) }
    hBad[ "rawLF" ] := { "driver" => "mssql", "connectionString" => "DSN=fixture;" + Chr( 10 ) }
    FOR EACH hProfile IN hBad
        cCase := hProfile:__enumKey()
        hb_MemoWrit( "config-test/structured-bad.json", ;
            hb_jsonEncode( { "sqlProfiles" => { "test" => hProfile } } ) )
        hJSON := HBBridgeConfig( { "-config=config-test/structured-bad.json" }, @cError )
        M1Assert( hJSON == NIL .AND. ! Empty( cError ) .AND. ;
            ! ( "synthetic-private-password" $ cError ), ;
            "structured MSSQL rejects safely: " + cCase, @nFailures, @nChecks )
    NEXT
    FOR EACH cINI IN { ;
        "invalidTrust" => "TrustServerCertificate=yes", ;
        "missingTrust" => "TrustServerCertificate=", ;
        "invalidEncrypt" => "Encrypt=yes", ;
        "duplicatePassword" => "Password=second", ;
        "unknownCredential" => "User=reader" }
        cCase := cINI:__enumKey()
        hb_MemoWrit( "config-test/structured-bad.ini", StructuredSQLTestINI( hBase ) + cINI + hb_eol() )
        hINI := HBBridgeConfig( { "-config=config-test/structured-bad.ini" }, @cError )
        M1Assert( hINI == NIL .AND. ! Empty( cError ) .AND. ;
            ! ( "synthetic-private-password" $ cError ), ;
            "structured MSSQL INI rejects safely: " + cCase, @nFailures, @nChecks )
    NEXT

RETURN

STATIC FUNCTION StructuredSQLTestINI( hProfile )
    LOCAL cINI := "[SQL/MSSQL/pData]" + hb_eol(), cKey

    LOCAL xValue
    FOR EACH xValue IN hProfile
        cKey := xValue:__enumKey()
        cINI += Upper( cKey ) + "="
        IF HB_ISLOGICAL( xValue )
            cINI += iif( xValue, "TRUE", "FALSE" )
        ELSEIF cKey == "driver" .OR. cKey == "authentication" .OR. cKey == "encrypt"
            cINI += Upper( xValue )
        ELSE
            cINI += xValue
        ENDIF
        cINI += hb_eol()
    NEXT
RETURN cINI

STATIC PROCEDURE M1AddonCatalogConfigTests( nFailures, nChecks )

    LOCAL cPath := "config-test/addon-catalog.ini", cError, cBad
    LOCAL cJSONPath := "config-test/addon-catalog.json", cJSONEntry := '{"module":"test.hrb"}'
    LOCAL cEol := hb_eol(), cSection := "[Addon/test]" + cEol

    LOCAL hConfig, hCatalog, hJSON, hInfo

    LOCAL nBytesMax := HBBridgeRuntimeLimits()[ "stringBytesMax" ]

    hb_MemoWrit( cPath, "[General]" + cEol + "AddonModuleMode=catalog" + cEol + ;
        "AddonCacheMaxBytes=65536" + cEol + "AddonCacheTTLms=250" + cEol + ;
        "[Addon/test]" + cEol + "Module=build/direct.hrb" + cEol + ;
        "[addon/test-bundle]" + cEol + "Module=bundle.hrb" + cEol + ;
        "Version=2" + cEol + "Enabled=false" + cEol + "Contract=bundle-action-v1" + cEol + "Action=fixture" )
    hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonModuleMode" ] == "catalog" .AND. ;
        Len( hConfig[ "addonCatalog" ] ) == 2, "INI loads named addon entries: " + cError, @nFailures, @nChecks )
    IF hConfig != NIL
        hInfo := HBBridgeConfigInfo( hConfig )
        M1Assert( ! hInfo[ "addonCatalogExternal" ] .AND. hInfo[ "addonCatalogEntries" ] == 2, ;
            "config-info counts inline addon entries", @nFailures, @nChecks )
        M1Assert( hInfo[ "addonCacheMaxBytes" ] == 65536 .AND. hInfo[ "addonCacheTTLms" ] == 250, ;
            "config-info exposes the INI addon cache budget and lifetime", @nFailures, @nChecks )
        hCatalog := hConfig[ "addonCatalog" ]
        M1Assert( hCatalog[ "test" ][ "module" ] == "build/direct.hrb" .AND. ;
            hCatalog[ "test" ][ "version" ] == 1 .AND. hCatalog[ "test" ][ "enabled" ] .AND. ;
            hCatalog[ "test" ][ "contract" ] == "direct-v1", ;
            "INI addon defaults preserve the relative HRB path", @nFailures, @nChecks )
        M1Assert( hCatalog[ "test-bundle" ][ "version" ] == 2 .AND. ! hCatalog[ "test-bundle" ][ "enabled" ] .AND. ;
            hCatalog[ "test-bundle" ][ "contract" ] == "bundle-action-v1" .AND. ;
            hCatalog[ "test-bundle" ][ "action" ] == "fixture", ;
            "INI preserves the explicit bundle contract and action", @nFailures, @nChecks )
    ENDIF

    hb_MemoWrit( cJSONPath, '{"addonModuleMode":"catalog","addonCacheMaxBytes":65536,"addonCacheTTLms":250,' + ;
        '"addonCatalog":{' + ;
        '"test":{"module":"build/direct.hrb"},' + ;
        '"test-bundle":{"module":"bundle.hrb","version":2,"enabled":false,' + ;
        '"contract":"bundle-action-v1","action":"fixture"}}}' )
    hJSON := HBBridgeConfig( { "-config=" + cJSONPath }, @cError )
    M1Assert( hConfig != NIL .AND. hJSON != NIL .AND. ;
        hb_jsonEncode( hJSON ) == hb_jsonEncode( hConfig ), ;
        "typed JSON and INI normalize to the same addon catalog: " + cError, @nFailures, @nChecks )

    hConfig := HBBridgeConfig( { "-addoncachemaxbytes=0", "-config=" + cPath, "-addoncachettlms=1" }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonCacheMaxBytes" ] == 0 .AND. hConfig[ "addonCacheTTLms" ] == 1, ;
        "CLI can disable the INI cache and set the minimum lifetime", @nFailures, @nChecks )
    hConfig := HBBridgeConfig( { "-config=" + cPath, "-addoncachemaxbytes=4096", "-addoncachettlms=2147483647" }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonCacheMaxBytes" ] == 4096 .AND. ;
        hConfig[ "addonCacheTTLms" ] == 2147483647, "CLI accepts the maximum addon cache lifetime", @nFailures, @nChecks )
    FOR EACH cBad IN { "-addoncachemaxbytes=-1", "-addoncachettlms=0", "-addoncachettlms=2147483648" }
        M1Assert( HBBridgeConfig( { "-config=" + cPath, cBad }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "CLI rejects invalid cache option " + cBad, @nFailures, @nChecks )
    NEXT

    hb_MemoWrit( cPath, "[General]" + cEol + "AddonModuleMode=legacy" )
    hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonModuleMode" ] == "legacy" .AND. ;
        Empty( hConfig[ "addonCatalog" ] ), "INI accepts explicit legacy mode with no entries", @nFailures, @nChecks )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonCacheMaxBytes" ] == 0 .AND. hConfig[ "addonCacheTTLms" ] == 1000, ;
        "addon byte cache defaults to disabled with a one-second lifetime", @nFailures, @nChecks )
    IF hConfig != NIL
        hConfig[ "addonCacheMaxBytes" ] := nBytesMax
        M1Assert( HBBridgeConfigValid( hConfig, @cError ), "addon cache accepts runtime byte limit", @nFailures, @nChecks )
        hConfig[ "addonCacheMaxBytes" ] := nBytesMax + 1
        M1Assert( ! HBBridgeConfigValid( hConfig, @cError ) .AND. ! Empty( cError ), ;
            "addon cache refuses budgets above the runtime byte limit", @nFailures, @nChecks )
    ENDIF

    FOR EACH cBad IN { ;
        "negative budget" => "[General]" + cEol + "AddonCacheMaxBytes=-1", ;
        "fractional budget" => "[General]" + cEol + "AddonCacheMaxBytes=0.5", ;
        "zero lifetime" => "[General]" + cEol + "AddonCacheTTLms=0", ;
        "lifetime overflow" => "[General]" + cEol + "AddonCacheTTLms=2147483648", ;
        "unknown mode" => "[General]" + cEol + "AddonModuleMode=other", ;
        "empty name" => "[Addon/]" + cEol + "Module=test.hrb", ;
        "uppercase name" => "[Addon/Test]" + cEol + "Module=test.hrb", ;
        "non-ASCII name" => "[Addon/t" + hb_UTF8Chr( 233 ) + "st]" + cEol + "Module=test.hrb", ;
        "slash in name" => "[Addon/test/extra]" + cEol + "Module=test.hrb", ;
        "duplicate entry" => cSection + "Module=test.hrb" + cEol + cSection + "Module=other.hrb", ;
        "missing module" => cSection + "Version=1", ;
        "source module" => cSection + "Module=test.hb", ;
        "absolute module" => cSection + "Module=/test.hrb", ;
        "parent module" => cSection + "Module=../test.hrb", ;
        "duplicate module" => cSection + "Module=test.hrb" + cEol + "module=other.hrb", ;
        "unexpected key" => cSection + "Module=test.hrb" + cEol + "Other=1", ;
        "zero version" => cSection + "Module=test.hrb" + cEol + "Version=0", ;
        "fractional version" => cSection + "Module=test.hrb" + cEol + "Version=1.5", ;
        "invalid enabled value" => cSection + "Module=test.hrb" + cEol + "Enabled=yes", ;
        "unknown contract" => cSection + "Module=test.hrb" + cEol + "Contract=bundle-action-v2", ;
        "missing bundle action" => cSection + "Module=test.hrb" + cEol + "Contract=bundle-action-v1", ;
        "empty bundle action" => cSection + "Module=test.hrb" + cEol + ;
            "Contract=bundle-action-v1" + cEol + "Action=", ;
        "direct action" => cSection + "Module=test.hrb" + cEol + "Action=fixture" }
        hb_MemoWrit( cPath, cBad )
        hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
        M1Assert( hConfig == NIL .AND. ! Empty( cError ), ;
            "INI rejects addon catalog " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT

    FOR EACH cBad IN { ;
        "budget string" => '{"addonCacheMaxBytes":"1024"}', ;
        "boolean budget" => '{"addonCacheMaxBytes":true}', ;
        "fractional lifetime" => '{"addonCacheTTLms":1.5}', ;
        "negative lifetime" => '{"addonCacheTTLms":-1}', ;
        "duplicate catalog" => '{"addonCatalog":{},"addonCatalog":{}}', ;
        "duplicate alias" => '{"addonCatalog":{"test":' + cJSONEntry + ',"test":' + cJSONEntry + '}}', ;
        "escaped duplicate alias" => '{"addonCatalog":{"test":' + cJSONEntry + ',"' + ;
            Chr( 92 ) + 'u0074est":' + cJSONEntry + '}}', ;
        "duplicate module" => '{"addonCatalog":{"test":{"module":"test.hrb","module":"other.hrb"}}}', ;
        "numeric version string" => '{"addonCatalog":{"test":{"module":"test.hrb","version":"2"}}}', ;
        "boolean string" => '{"addonCatalog":{"test":{"module":"test.hrb","enabled":"false"}}}', ;
        "null action" => '{"addonCatalog":{"test":{"module":"test.hrb","contract":"bundle-action-v1","action":null}}}' }
        hb_MemoWrit( cJSONPath, cBad )
        hConfig := HBBridgeConfig( { "-config=" + cJSONPath }, @cError )
        M1Assert( hConfig == NIL .AND. ! Empty( cError ), ;
            "JSON rejects addon catalog " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT

RETURN

STATIC PROCEDURE M1AddonDirectoryConfigTests( nFailures, nChecks )

    LOCAL cPath := "config-test/addon-directories.ini", cJSON := "config-test/addon-directories.json"
    LOCAL cEol := hb_eol(), cGeneral := "[General]" + cEol + "AddonAllowedDirectories="
    LOCAL cEntry := cEol + "[Addon/test]" + cEol + "Module="
    LOCAL cError, cBad

    LOCAL hConfig, hInfo

    hb_MemoWrit( cPath, cGeneral + "orders\public, report" + cEntry + "orders/public/v1/test.hrb" + ;
        cEol + "[Addon/report]" + cEol + "Module=report/test.hrb" )
    hConfig := HBBridgeConfig( { "-config=" + cPath, "--config-info" }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonModuleMode" ] == "auto" .AND. ;
        hb_jsonEncode( hConfig[ "addonAllowedDirectories" ] ) == '["orders/public","report"]', ;
        "INI trims and normalizes directory subtrees in auto mode: " + cError, @nFailures, @nChecks )
    IF hConfig != NIL
        hInfo := HBBridgeConfigInfo( hConfig )
        M1Assert( hInfo[ "addonAllowedDirectoryCount" ] == 2 .AND. ;
            ! hb_HHasKey( hInfo, "addonAllowedDirectories" ) .AND. ! ( "orders" $ hb_jsonEncode( hInfo ) ), ;
            "config-info reports only the allowed directory count", @nFailures, @nChecks )
        M1Assert( HBBridgeConfigValid( hConfig, @cError ) .AND. ;
            hb_jsonEncode( hConfig[ "addonAllowedDirectories" ] ) == '["orders/public","report"]', ;
            "revalidation preserves normalized allowed directories", @nFailures, @nChecks )
    ENDIF
    hb_MemoWrit( cJSON, '{"addonModuleMode":"catalog","addonAllowedDirectories":["orders\\public","report"],' + ;
        '"addonCatalog":{"test":{"module":"orders/public/v1/test.hrb"}}}' )
    hConfig := HBBridgeConfig( { "-config=" + cJSON }, @cError )
    M1Assert( hConfig != NIL .AND. hb_jsonEncode( hConfig[ "addonAllowedDirectories" ] ) == '["orders/public","report"]', ;
        "typed JSON accepts the same subtrees in catalog mode: " + cError, @nFailures, @nChecks )

    FOR EACH cBad IN { "[General]", cGeneral }
        hb_MemoWrit( cPath, cBad + cEntry + "test.hrb" )
        hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
        M1Assert( hConfig != NIL .AND. HB_ISARRAY( hConfig[ "addonAllowedDirectories" ] ) .AND. ;
            Empty( hConfig[ "addonAllowedDirectories" ] ) .AND. HBBridgeConfigInfo( hConfig )[ "addonAllowedDirectoryCount" ] == 0, ;
            "missing or empty INI directory policy preserves root modules", @nFailures, @nChecks )
    NEXT
    hb_MemoWrit( cJSON, '{"addonAllowedDirectories":[],"addonModuleMode":"legacy"}' )
    hConfig := HBBridgeConfig( { "-config=" + cJSON }, @cError )
    M1Assert( hConfig != NIL .AND. Empty( hConfig[ "addonAllowedDirectories" ] ), ;
        "empty JSON directory policy preserves legacy mode", @nFailures, @nChecks )

    FOR EACH cBad IN { ;
        "empty first item" => ",orders", "empty middle item" => "orders, ,report", ;
        "empty last item" => "orders,", "duplicate" => "orders,orders", ;
        "normalized duplicate" => "orders\public,orders/public", ;
        "duplicate key" => "orders" + cEol + "AddonAllowedDirectories=report", ;
        "absolute" => "/orders", "drive" => "C:\orders", "UNC" => "\\server\orders", ;
        "current component" => "orders/./public", "parent component" => "orders/../public", ;
        "empty component" => "orders//public", "trailing separator" => "orders/", ;
        "legacy without entries" => "orders" + cEol + "AddonModuleMode=legacy", ;
        "root module" => "orders" + cEntry + "test.hrb", ;
        "prefix sibling" => "orders" + cEntry + "orders-old/test.hrb", ;
        "case mismatch" => "orders" + cEntry + "Orders/test.hrb", ;
        "disabled outside subtree" => "orders" + cEntry + "report/test.hrb" + cEol + "Enabled=false" }
        hb_MemoWrit( cPath, cGeneral + cBad )
        M1Assert( HBBridgeConfig( { "-config=" + cPath }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "INI rejects addon directory policy " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT
    FOR EACH cBad IN { ;
        "CSV string" => '"orders,report"', "null" => "null", "object" => "{}", ;
        "non-string item" => '["orders",1]', "empty item" => '[""]', ;
        "normalized duplicate" => '["orders\\public","orders/public"]', ;
        "outside subtree" => '["orders"],"addonCatalog":{"test":{"module":"report/test.hrb"}}', ;
        "legacy" => '["orders"],"addonModuleMode":"legacy"' }
        hb_MemoWrit( cJSON, '{"addonAllowedDirectories":' + cBad + '}' )
        M1Assert( HBBridgeConfig( { "-config=" + cJSON }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "JSON rejects addon directory policy " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT

RETURN

STATIC PROCEDURE M1AddonMetadataConfigTests( nFailures, nChecks )

    LOCAL cPath := "config-test/addon-catalog.ini", cJSONPath := "config-test/addon-catalog.json"
    LOCAL cEol := hb_eol(), cEntry := "[Addon/test]" + cEol + "Module=test.hrb" + cEol
    LOCAL cLegacy := "[General]" + cEol + "AddonModuleMode=legacy" + cEol + cEntry
    LOCAL cJSON := '{"addonCatalog":{"test":{"module":"test.hrb",'
    LOCAL cDescription := Replicate( hb_UTF8Chr( 233 ), 128 ), cBad, cError, cType, cCatalog

    LOCAL hConfig, hEntry, hJSON

    hb_MemoWrit( cPath, cEntry + "Description=" + cDescription + cEol + "ParamsType=H" + cEol + ;
        "Dependencies=Echo, Core.Upper" + cEol + "Permission=core.call" )
    hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
    M1Assert( hConfig != NIL, "INI accepts a 256-byte UTF-8 description: " + cError, @nFailures, @nChecks )
    IF hConfig != NIL
        hEntry := hConfig[ "addonCatalog" ][ "test" ]
        M1Assert( hEntry[ "description" ] == cDescription .AND. hEntry[ "paramsType" ] == "H" .AND. ;
            hEntry[ "permission" ] == "core.call" .AND. hb_jsonEncode( hEntry[ "dependencies" ] ) == '["Echo","Core.Upper"]', ;
            "INI keeps flat addon metadata and trims each dependency", @nFailures, @nChecks )
        cCatalog := hb_jsonEncode( hConfig[ "addonCatalog" ] )
        M1Assert( HBBridgeConfigValid( hConfig, @cError ) .AND. hb_jsonEncode( hConfig[ "addonCatalog" ] ) == cCatalog, ;
            "revalidating addon metadata preserves the normalized catalog", @nFailures, @nChecks )
        hb_MemoWrit( cJSONPath, cJSON + '"description":"' + cDescription + '","paramsType":"H",' + ;
            '"dependencies":["Echo","Core.Upper"],"permission":"core.call"}}}' )
        hJSON := HBBridgeConfig( { "-config=" + cJSONPath }, @cError )
        M1Assert( hJSON != NIL .AND. hb_jsonEncode( hJSON[ "addonCatalog" ] ) == cCatalog, ;
            "typed JSON and INI normalize to identical addon metadata: " + cError, @nFailures, @nChecks )
    ENDIF
    FOR EACH cType IN { "any", "U", "C", "L", "N", "A", "H" }
        hb_MemoWrit( cPath, cEntry + "ParamsType=" + cType )
        hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
        M1Assert( hConfig != NIL .AND. hConfig[ "addonCatalog" ][ "test" ][ "paramsType" ] == cType, ;
            "auto mode accepts addon params type " + cType, @nFailures, @nChecks )
    NEXT
    hb_MemoWrit( cPath, cLegacy + "Description=Example" + cEol + "ParamsType=any" + cEol + ;
        "Permission=addon.execute" + cEol + "Dependencies=" )
    hConfig := HBBridgeConfig( { "-config=" + cPath }, @cError )
    M1Assert( hConfig != NIL .AND. ! HBBridgeAddonRequiresCatalog( hConfig[ "addonCatalog" ] ), ;
        "legacy mode accepts descriptive metadata and explicit defaults", @nFailures, @nChecks )
    FOR EACH cBad IN { "ParamsType=N", "Dependencies=Echo", "Permission=service.call" }
        hb_MemoWrit( cPath, cLegacy + cBad )
        M1Assert( HBBridgeConfig( { "-config=" + cPath }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "legacy mode rejects a bypassable constraint " + cBad, @nFailures, @nChecks )
    NEXT
    FOR EACH cBad IN { ;
        "long description" => "Description=" + cDescription + "x", ;
        "invalid UTF-8" => "Description=" + Chr( 255 ), ;
        "unsupported type" => "ParamsType=D", "lowercase type" => "ParamsType=h", ;
        "empty dependency" => "Dependencies=Echo, ,Health", "leading comma" => "Dependencies=,Echo", ;
        "trailing comma" => "Dependencies=Echo,", "duplicate dependency" => "Dependencies=Echo, Echo", ;
        "unknown permission" => "Permission=service.write", ;
        "duplicate metadata" => "ParamsType=C" + cEol + "paramstype=N" }
        hb_MemoWrit( cPath, cEntry + cBad )
        M1Assert( HBBridgeConfig( { "-config=" + cPath }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "INI rejects addon metadata " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT
    FOR EACH cBad IN { ;
        "multiline description" => '"description":"first\nsecond"', "numeric description" => '"description":2', ;
        "noncanonical key" => '"ParamsType":"H"', "padded type" => '"paramsType":"H "', ;
        "null permission" => '"permission":null', "permission case" => '"permission":"Admin.Read"', ;
        "dependency string" => '"dependencies":"Echo"', "non-string dependency" => '"dependencies":[true]', ;
        "padded dependency" => '"dependencies":[" Echo"]', "empty dependency" => '"dependencies":[""]', ;
        "malformed dependency" => '"dependencies":["Core..Upper"]', ;
        "duplicate dependency" => '"dependencies":["Echo","Echo"]', ;
        "duplicate metadata" => '"paramsType":"H","paramsType":"A"', "result override" => '"resultType":"C"' }
        hb_MemoWrit( cJSONPath, cJSON + cBad + '}}}' )
        M1Assert( HBBridgeConfig( { "-config=" + cJSONPath }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "JSON rejects addon metadata " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT

RETURN

STATIC PROCEDURE M1ExternalAddonCatalogTests( nFailures, nChecks )

    LOCAL cPath := "config-test/external.ini", cJSONPath := "config-test/external.json"
    LOCAL cCatalog := "config-test/catalog/modules.ini", cArg := "-config=" + cPath
    LOCAL cEol := hb_eol(), cGeneral := "[General]" + cEol
    LOCAL cMain := cGeneral + "AddonCatalogFile=catalog/modules.ini" + cEol
    LOCAL cEntry := "[Addon/sample]" + cEol + "Module=build/sample.hrb" + cEol
    LOCAL cBad, cError, cInfo

    LOCAL hConfig, hJSON, hInfo

    hb_DirBuild( "config-test/catalog" )
    hb_MemoWrit( cCatalog, Chr( 239 ) + Chr( 187 ) + Chr( 191 ) + cGeneral + ;
        "AddonRoot=published" + cEol + "AddonModuleMode=catalog" + cEol + ;
        "AddonAllowedDirectories=build, trusted\tools" + cEol + ;
        "AddonCacheMaxBytes=8192" + cEol + "AddonCacheTTLms=750" + cEol + cEntry + ;
        "Description=Test publication" + cEol + "ParamsType=H" + cEol + ;
        "Dependencies=RPCRDD.QueryTyped" + cEol + "Permission=service.call" )
    hb_MemoWrit( cPath, cMain + "MaxWorkers=3" )
    hConfig := HBBridgeConfig( { cArg, "--config-info" }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "maxWorkers" ] == 3 .AND. ;
        hConfig[ "addonRoot" ] == HBBridgeAbsolutePath( "config-test/catalog/published", hb_cwd() ) .AND. ;
        hConfig[ "addonModuleMode" ] == "catalog" .AND. hConfig[ "addonCacheMaxBytes" ] == 8192 .AND. ;
        hConfig[ "addonCacheTTLms" ] == 750 .AND. hb_HHasKey( hConfig[ "addonCatalog" ], "sample" ) .AND. ;
        hConfig[ "addonCatalog" ][ "sample" ][ "module" ] == "build/sample.hrb", ;
        "external INI resolves each path from the declaring file: " + cError, @nFailures, @nChecks )
    IF hConfig != NIL
        M1Assert( hb_jsonEncode( hConfig[ "addonAllowedDirectories" ] ) == '["build","trusted/tools"]', ;
            "external INI applies directories relative to the addon root", @nFailures, @nChecks )
        M1Assert( hConfig[ "addonCatalog" ][ "sample" ][ "description" ] == "Test publication" .AND. ;
            hConfig[ "addonCatalog" ][ "sample" ][ "paramsType" ] == "H" .AND. ;
            hConfig[ "addonCatalog" ][ "sample" ][ "dependencies" ][ 1 ] == "RPCRDD.QueryTyped" .AND. ;
            hConfig[ "addonCatalog" ][ "sample" ][ "permission" ] == "service.call", ;
            "external INI normalizes the same addon metadata", @nFailures, @nChecks )
        hInfo := HBBridgeConfigInfo( hConfig )
        cInfo := hb_jsonEncode( hInfo )
        M1Assert( hInfo[ "addonCatalogExternal" ] .AND. hInfo[ "addonCatalogEntries" ] == 1 .AND. ;
            ! ( "modules.ini" $ cInfo ) .AND. ! ( "published" $ cInfo ) .AND. ! ( "sample.hrb" $ cInfo ), ;
            "config-info reports external addon count without storage paths", @nFailures, @nChecks )
    ENDIF
    hb_MemoWrit( cJSONPath, '{"maxWorkers":3,"addonCatalogFile":"catalog/modules.ini","addonCatalog":{}}' )
    hJSON := HBBridgeConfig( { "-config=" + cJSONPath }, @cError )
    M1Assert( hConfig != NIL .AND. hJSON != NIL .AND. hb_jsonEncode( hConfig ) == hb_jsonEncode( hJSON ), ;
        "JSON with an empty inline catalog loads the same external INI: " + cError, @nFailures, @nChecks )
    hConfig := HBBridgeConfig( { "-addonroot=cli", "-addoncachemaxbytes=0", cArg, "-addoncachettlms=5" }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonRoot" ] == HBBridgeAbsolutePath( "cli", hb_cwd() ) .AND. ;
        hConfig[ "addonCacheMaxBytes" ] == 0 .AND. hConfig[ "addonCacheTTLms" ] == 5, ;
        "CLI overrides external addon settings before or after -config", @nFailures, @nChecks )

    FOR EACH cBad IN { ;
        "root" => "AddonRoot=published", "mode" => "AddonModuleMode=catalog", ;
        "allowed directories" => "AddonAllowedDirectories=build", ;
        "budget" => "AddonCacheMaxBytes=8192", "lifetime" => "AddonCacheTTLms=750", ;
        "inline entries" => "[Addon/other]" + cEol + "Module=other.hrb" }
        hb_MemoWrit( cPath, cMain + cBad )
        M1Assert( HBBridgeConfig( { cArg }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "main INI rejects overlap with external catalog " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT
    FOR EACH cBad IN { ;
        "nonempty inline catalog" => '{"addonCatalogFile":"catalog/modules.ini",' + ;
            '"addonCatalog":{"other":{"module":"other.hrb"}}}', ;
        "invalid path type" => '{"addonCatalogFile":true}', ;
        "missing file" => '{"addonCatalogFile":"catalog/missing.ini"}' }
        hb_MemoWrit( cJSONPath, cBad )
        M1Assert( HBBridgeConfig( { "-config=" + cJSONPath }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "main JSON rejects external addon catalog " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT

    hb_MemoWrit( cCatalog, cEntry )
    hb_MemoWrit( cPath, cMain + "AddonRoot=local" + cEol + "AddonModuleMode=catalog" + cEol + ;
        "AddonCacheMaxBytes=4096" + cEol + "AddonCacheTTLms=500" )
    hConfig := HBBridgeConfig( { cArg }, @cError )
    M1Assert( hConfig != NIL .AND. hConfig[ "addonRoot" ] == HBBridgeAbsolutePath( "config-test/local", hb_cwd() ) .AND. ;
        hConfig[ "addonModuleMode" ] == "catalog" .AND. hConfig[ "addonCacheMaxBytes" ] == 4096 .AND. ;
        hConfig[ "addonCacheTTLms" ] == 500 .AND. hb_HHasKey( hConfig[ "addonCatalog" ], "sample" ), ;
        "external entries preserve addon settings declared only in the main INI", @nFailures, @nChecks )

    hb_MemoWrit( cPath, cMain )
    hb_MemoWrit( "config-test/catalog/another.ini", cEntry )
    FOR EACH cBad IN { ;
        "empty file" => "", ;
        "nested reference" => cGeneral + "AddonCatalogFile=another.ini", ;
        "host setting" => cGeneral + "MaxWorkers=3" + cEol + cEntry, ;
        "empty host section" => cEntry + "[HTTP]", ;
        "SQL profile" => cEntry + "[SQL/demo]" + cEol + "Driver=sqlite" + cEol + "Database=:memory:", ;
        "duplicate alias" => cEntry + cEntry, ;
        "malformed dependency" => cEntry + "Dependencies=Echo/1", ;
        "unsafe module path" => "[Addon/sample]" + cEol + "Module=../sample.hrb", ;
        "outside allowed directory" => cGeneral + "AddonAllowedDirectories=trusted" + cEol + cEntry, ;
        "invalid cache lifetime" => cGeneral + "AddonCacheTTLms=0" + cEol + cEntry }
        hb_MemoWrit( cCatalog, cBad )
        M1Assert( HBBridgeConfig( { cArg }, @cError ) == NIL .AND. ! Empty( cError ), ;
            "external addon INI rejects " + cBad:__enumKey(), @nFailures, @nChecks )
    NEXT

RETURN
