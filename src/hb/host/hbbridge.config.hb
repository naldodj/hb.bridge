/*
 _      _         _            _      _
| |__  | |__     | |__   _ __ (_)  __| |  __ _   ___
| '_ \ | '_ \    | '_ \ | '__|| | / _` | / _` | / _ \
| | | || |_) | _ | |_) || |   | || (_| || (_| ||  __/
|_| |_||_.__/ (_)|_.__/ |_|   |_| \__,_| \__, | \___|
                                         |___/
Released to Public Domain.
--------------------------------------------------------------------------------------
*/

#include "hbbridge.h"

/* Precedence: defaults < INI/JSON file < CLI. No listeners/directory creation. */
FUNCTION HBBridgeConfig( aArgs, cError )

    LOCAL cNul := Chr( 0 )
    LOCAL cArg, cName, cValue, cKey, cFile, cContents, cAutoFile,cPath,cCDW:=hb_cwd()

    LOCAL hConfig, hOptions, hFile

    LOCAL lExplicitConfig

    LOCAL nRead, nEqual

    LOCAL xValue

    hConfig := HBBridgeConfigDefaults()
    hOptions := {;
            "host" => "protheusHost";
            ,"port" => "protheusPort";
            ,"maxpayloadbytes" => "protheusMaxPayloadBytes";
            ,"maxwirebytes" => "protheusMaxWireBytes";
            ,"readchunkbytes" => "protheusReadChunkBytes";
            ,"iotimeout" => "protheusTimeoutMs";
            ,"netiohost" => "netioHost";
            ,"netioport" => "netioPort";
            ,"netioroot" => "netioRoot";
            ,"adminhost" => "adminHost";
            ,"adminport" => "adminPort";
            ,"httphost" => "httpHost";
            ,"httpport" => "httpPort";
            ,"httplistenbacklog" => "httpListenBacklog";
            ,"httpsendtimeoutms" => "httpSendTimeoutMs";
            ,"httpcompression" => "httpCompression";
            ,"httpcompressionminbytes" => "httpCompressionMinBytes";
            ,"httpcompressionlevel" => "httpCompressionLevel";
            ,"addonroot" => "addonRoot";
            ,"addoncachemaxbytes" => "addonCacheMaxBytes";
            ,"addoncachettlms" => "addonCacheTTLms";
            ,"maxworkers" => "maxWorkers";
            ,"netiotimeout" => "netioTimeout";
            ,"odbcpooling" => "sqlODBCPooling";
        }
    cFile := ""
    lExplicitConfig := .F.

    cError := ""
    IF aArgs == NIL
        aArgs := {}
    ENDIF
    IF ! HB_ISARRAY( aArgs )
        cError := "Arguments must be an array"
        RETURN NIL
    ENDIF
    FOR EACH cKey IN { "netioRoot", "addonRoot" }
        hConfig[ cKey ] := HBBridgeAbsolutePath( hConfig[ cKey ], cCDW )
    NEXT
    FOR EACH cArg IN aArgs
        IF ! HB_ISSTRING( cArg )
            cError := "Argument must be text"
            RETURN NIL
        ENDIF
        IF cNul $ cArg
            cError := "Argument contains NUL"
            RETURN NIL
        ENDIF
        IF Left( cArg, 8 ) == "-config="
            cPath:=SubStr( cArg, 9 )
            IF lExplicitConfig .OR. Empty( cPath )
                cError := "Specify a single -config=<file.ini|file.json>"
                RETURN NIL
            ENDIF
            lExplicitConfig := .T.
            cFile := HBBridgeAbsolutePath( cPath, cCDW )
            IF Empty( cFile )
                cError := "Invalid configuration path"
                RETURN NIL
            ENDIF
        ENDIF
    NEXT
    IF ! lExplicitConfig
        cAutoFile := hb_FNameDir( hb_ProgName() ) + "hbbridge.ini"
        IF hb_FileExists( cAutoFile )
            cFile := HBBridgeAbsolutePath( cAutoFile, cCDW )
        ENDIF
    ENDIF
    IF ! Empty( cFile )
        IF ! hb_FileExists( cFile )
            cError := "Configuration file not found"
            RETURN NIL
        ENDIF
        cContents := hb_MemoRead( cFile )
        IF hb_BLeft( cContents, 3 ) == Chr( 239 ) + Chr( 187 ) + Chr( 191 )
            cContents := hb_BSubStr( cContents, 4 )
        ENDIF
        IF Lower( hb_FNameExt( cFile ) ) == ".ini"
            hFile := HBBridgeConfigINI( cContents, hConfig, @cError )
        ELSE
            nRead := HBBridgeJSONDecode( cContents, @hFile, .T. )
            IF nRead == 0 .OR. ! HB_ISHASH( hFile ) .OR. ;
                ! Empty( hb_BSubStr( cContents, nRead + 1 ) )
                cError := "Invalid JSON configuration"
                RETURN NIL
            ENDIF
        ENDIF
        IF hFile == NIL
            RETURN NIL
        ENDIF
        FOR EACH xValue IN hFile
            cKey := xValue:__enumKey()
            IF ! hb_HHasKey( hConfig, cKey )
                cError := "Unknown configuration key: " + cKey
                RETURN NIL
            ENDIF
            IF ValType( xValue ) != ValType( hConfig[ cKey ] )
                cError := "Invalid configuration type: " + cKey
                RETURN NIL
            ENDIF
            hConfig[ cKey ] := xValue
            IF cKey == "httpCertificate" .OR. cKey == "httpPrivateKey"
                IF ! Empty( hConfig[ cKey ] )
                    hConfig[ cKey ] := HBBridgeAbsolutePath( hConfig[ cKey ], hb_FNameDir( cFile ) )
                ENDIF
            ELSEIF cKey == "netioRoot" .OR. cKey == "addonRoot"
                IF Empty( hConfig[ cKey ] ) .OR. cNul $ hConfig[ cKey ]
                    cError := "Directory is empty or contains NUL: " + cKey
                    RETURN NIL
                ENDIF
                hConfig[ cKey ] := HBBridgeAbsolutePath( hConfig[ cKey ], hb_FNameDir( cFile ) )
            ENDIF
        NEXT
        IF ! ( hConfig[ "addonCatalogFile" ] == "" ) .AND. ;
            ! ConfigLoadAddonINI( hConfig, hFile, hb_FNameDir( cFile ), @cError )
            RETURN NIL
        ENDIF
    ENDIF
    hConfig[ "sqlProfiles" ] := HBBridgeCredentialBindProfiles( hConfig[ "sqlProfiles" ], ;
        hConfig[ "credentials" ], hConfig[ "credentialKeys" ], ;
        iif( Empty( cFile ), cCDW, hb_FNameDir( cFile ) ), @cError )
    IF hConfig[ "sqlProfiles" ] == NIL
        RETURN NIL
    ENDIF
    hConfig[ "sqlProfiles" ] := HBBridgeSQLProfiles( hConfig[ "sqlProfiles" ], ;
        iif( Empty( cFile ), cCDW, hb_FNameDir( cFile ) ), @cError )
    IF hConfig[ "sqlProfiles" ] == NIL
        RETURN NIL
    ENDIF
    FOR EACH cArg IN aArgs
        IF Left( cArg, 8 ) == "-config=" .OR. cArg == "--config-info"
            LOOP
        ENDIF
        nEqual := At( "=", cArg )
        cName := SubStr( cArg, 2, Max( 0, nEqual - 2 ) )
        IF Left( cArg, 1 ) != "-" .OR. nEqual < 3 .OR. ! hb_HHasKey( hOptions, cName )
            cError := "Unknown option; see --help"
            RETURN NIL
        ENDIF
        cKey := hOptions[ cName ]
        cValue := SubStr( cArg, nEqual + 1 )
        IF Empty( cValue )
            cError := "Empty value: " + cName
            RETURN NIL
        ENDIF
        IF HB_ISNUMERIC( hConfig[ cKey ] )
            IF ! ( cValue == hb_ntos( Val( cValue ) ) )
                cError := "Invalid number: " + cName
                RETURN NIL
            ENDIF
            hConfig[ cKey ] := Val( cValue )
        ELSEIF cKey == "netioRoot" .OR. cKey == "addonRoot"
            hConfig[ cKey ] := HBBridgeAbsolutePath( cValue, cCDW )
        ELSE
            hConfig[ cKey ] := cValue
        ENDIF
    NEXT
    IF ! HBBridgeConfigValid( hConfig, @cError )
        RETURN NIL
    ENDIF

RETURN hConfig

STATIC FUNCTION ConfigCatalogPathValid( cPath )
RETURN HB_ISSTRING( cPath ) .AND. ( cPath == "" .OR. ! Empty( cPath ) ) .AND. ;
    ! ( Chr( 0 ) $ cPath .OR. Chr( 13 ) $ cPath .OR. Chr( 10 ) $ cPath )

/* Reject partial reads before a truncated catalog can be parsed as a valid subset. */
STATIC FUNCTION ConfigReadAddonINI( cPath )
    LOCAL cContents
    LOCAL nSize := hb_vfSize( cPath )

    IF nSize <= 0 .OR. nSize > HBBridgeRuntimeLimits()[ "stringBytesMax" ]
        RETURN NIL
    ENDIF
    cContents := hb_vfLoad( cPath )
    IF ! HB_ISSTRING( cContents ) .OR. hb_BLen( cContents ) != nSize
        RETURN NIL
    ENDIF
    IF hb_BLeft( cContents, 3 ) == Chr( 239 ) + Chr( 187 ) + Chr( 191 )
        cContents := hb_BSubStr( cContents, 4 )
    ENDIF
RETURN cContents

STATIC FUNCTION ConfigLoadAddonINI( hConfig, hMain, cBase, cError )
    LOCAL cPath := hConfig[ "addonCatalogFile" ], cContents, cKey
    LOCAL hExternal
    LOCAL xValue

    IF ! Empty( hConfig[ "addonCatalog" ] )
        cError := "Inline addon entries cannot be combined with AddonCatalogFile."
        RETURN .F.
    ENDIF
    IF ! ConfigCatalogPathValid( cPath )
        cError := "Invalid addon catalog path."
        RETURN .F.
    ENDIF
    cPath := HBBridgeAbsolutePath( cPath, cBase )
    IF ! Empty( cPath ) .AND. hb_FileExists( cPath )
        cContents := ConfigReadAddonINI( cPath )
    ENDIF
    IF cContents == NIL
        cError := "Addon catalog file not found or unreadable."
        RETURN .F.
    ENDIF
    hExternal := HBBridgeConfigINI( cContents, hConfig, @cError, .T. )
    IF hExternal == NIL
        RETURN .F.
    ENDIF
    FOR EACH xValue IN hExternal
        cKey := xValue:__enumKey()
        IF ! ( cKey == "addonCatalog" ) .AND. hb_HHasKey( hMain, cKey )
            cError := "Duplicate addon setting in main and external configuration: " + cKey
            RETURN .F.
        ENDIF
        IF cKey == "addonRoot"
            hConfig[ cKey ] := HBBridgeAbsolutePath( xValue, hb_FNameDir( cPath ) )
            IF Empty( xValue ) .OR. Empty( hConfig[ cKey ] )
                cError := "Invalid external addon root."
                RETURN .F.
            ENDIF
        ELSE
            hConfig[ cKey ] := xValue
        ENDIF
    NEXT
    hConfig[ "addonCatalogFile" ] := cPath
RETURN .T.

/* Schema defaults for parsing a supplied configuration snapshot without file discovery. */
FUNCTION HBBridgeConfigDefaults()
RETURN {;
    "protheusHost" => "0.0.0.0";
    ,"protheusPort" => 1512;
    ,"protheusMaxPayloadBytes" => 0;
    ,"protheusMaxWireBytes" => 0;
    ,"protheusReadChunkBytes" => HBBRIDGE_IO_CHUNK_DEFAULT_BYTES;
    ,"protheusTimeoutMs" => HBBRIDGE_IO_TIMEOUT_DEFAULT_MS;
    ,"netioHost" => "0.0.0.0";
    ,"netioPort" => 2941;
    ,"netioRoot" => "data";
    ,"netioPassword" => "";
    ,"adminHost" => "127.0.0.1";
    ,"adminPort" => 2940;
    ,"adminPassword" => "";
    ,"httpEnabled" => .F.;
    ,"httpHost" => "127.0.0.1";
    ,"httpPort" => 8080;
    ,"httpListenBacklog" => HBBridgeRuntimeLimits()[ "socketListenBacklogDefault" ];
    ,"httpSendTimeoutMs" => HBBRIDGE_IO_TIMEOUT_DEFAULT_MS;
    ,"httpCompression" => "auto";
    ,"httpCompressionMinBytes" => 1024;
    ,"httpCompressionLevel" => 1;
    ,"httpPassword" => "";
    ,"httpTLS" => .F.;
    ,"httpCertificate" => "";
    ,"httpPrivateKey" => "";
    ,"addonRoot" => "addons";
    ,"addonAllowedDirectories" => {};
    ,"addonCatalogFile" => "";
    ,"addonCatalog" => {=>};
    ,"addonModuleMode" => "auto";
    ,"addonCacheMaxBytes" => 0;
    ,"addonCacheTTLms" => 1000;
    ,"maxWorkers" => 64;
    ,"netioTimeout" => 0;
    ,"sqlODBCPooling" => "off";
    ,"sqlProfiles" => {=>};
    ,"credentials" => {=>};
    ,"credentialKeys" => {=>};
}

/* Machine-readable launcher metadata, without credentials or storage paths. */
FUNCTION HBBridgeConfigInfo( hConfig )
    LOCAL hProfiles := {=>}, hProfile
    FOR EACH hProfile IN hConfig[ "sqlProfiles" ]
        hProfiles[ hProfile:__enumKey() ] := { "driver" => hProfile[ "driver" ] }
    NEXT
RETURN { "configVersion" => 1, "protheusHost" => hConfig[ "protheusHost" ], ;
    "protheusPort" => hConfig[ "protheusPort" ], "maxWorkers" => hConfig[ "maxWorkers" ], ;
    "httpEnabled" => hConfig[ "httpEnabled" ], "httpHost" => hConfig[ "httpHost" ], ;
    "httpPort" => hConfig[ "httpPort" ], "httpListenBacklog" => hConfig[ "httpListenBacklog" ], ;
    "httpSendTimeoutMs" => hConfig[ "httpSendTimeoutMs" ], ;
    "httpCompression" => hConfig[ "httpCompression" ], ;
    "httpCompressionMinBytes" => hConfig[ "httpCompressionMinBytes" ], ;
    "httpCompressionLevel" => hConfig[ "httpCompressionLevel" ], ;
    "httpTLS" => hConfig[ "httpTLS" ], "addonModuleMode" => hConfig[ "addonModuleMode" ], ;
    "addonCatalogExternal" => ! Empty( hb_HGetDef( hConfig, "addonCatalogFile", "" ) ), ;
    "addonCatalogEntries" => Len( hConfig[ "addonCatalog" ] ), ;
    "addonAllowedDirectoryCount" => Len( hb_HGetDef( hConfig, "addonAllowedDirectories", {} ) ), ;
    "addonCacheMaxBytes" => hConfig[ "addonCacheMaxBytes" ], ;
    "addonCacheTTLms" => hConfig[ "addonCacheTTLms" ], ;
    "sqlODBCPooling" => hConfig[ "sqlODBCPooling" ], "sqlProfiles" => hProfiles }

FUNCTION HBBridgeConfigValid( hConfig, cError )

    LOCAL aChannels := { "protheus", "netio" }
    LOCAL aDirectories

    LOCAL cCR := Chr( 13 ), cLF := Chr( 10 ), cNul := Chr( 0 )
    LOCAL cKey, cLeft, cRight

    LOCAL hRuntimeLimits, hCatalog

    LOCAL nValue, nLeft, nRight, nChannels

    cError := ""
    IF ! HB_ISHASH( hConfig )
        cError := "Configuration must be a hash"
        RETURN .F.
    ENDIF
    FOR EACH cKey IN {;
        "protheusHost";
        ,"protheusPort";
        ,"protheusMaxPayloadBytes";
        ,"protheusMaxWireBytes";
        ,"protheusReadChunkBytes";
        ,"protheusTimeoutMs";
        ,"netioHost";
        ,"netioPort";
        ,"netioRoot";
        ,"netioPassword";
        ,"adminHost";
        ,"adminPort";
        ,"adminPassword";
        ,"httpEnabled";
        ,"httpHost";
        ,"httpPort";
        ,"httpListenBacklog";
        ,"httpSendTimeoutMs";
        ,"httpCompression";
        ,"httpCompressionMinBytes";
        ,"httpCompressionLevel";
        ,"httpPassword";
        ,"httpTLS";
        ,"httpCertificate";
        ,"httpPrivateKey";
        ,"addonRoot";
        ,"addonCatalog";
        ,"addonModuleMode";
        ,"addonCacheMaxBytes";
        ,"addonCacheTTLms";
        ,"maxWorkers";
        ,"netioTimeout";
        ,"sqlODBCPooling";
        ,"sqlProfiles" }
        IF ! hb_HHasKey( hConfig, cKey )
            cError := "Missing key: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    IF ! ConfigCatalogPathValid( hb_HGetDef( hConfig, "addonCatalogFile", "" ) )
        cError := "Invalid addon catalog path."
        RETURN .F.
    ENDIF
    IF ! ( hConfig[ "addonModuleMode" ] == "auto" .OR. hConfig[ "addonModuleMode" ] == "catalog" .OR. ;
            hConfig[ "addonModuleMode" ] == "legacy" )
        cError := "Addon module mode must be auto, catalog or legacy."
        RETURN .F.
    ENDIF
    IF ! HB_ISSTRING( hConfig[ "sqlODBCPooling" ] )
        cError := "ODBC pooling must be off or driver."
        RETURN .F.
    ENDIF
    IF ! ( hConfig[ "sqlODBCPooling" ] == "off" .OR. hConfig[ "sqlODBCPooling" ] == "driver" )
        cError := "ODBC pooling must be off or driver."
        RETURN .F.
    ENDIF
    IF HBBridgeSQLProfiles( hConfig[ "sqlProfiles" ], hb_cwd(), @cError ) == NIL
        RETURN .F.
    ENDIF
    hRuntimeLimits := HBBridgeRuntimeLimits()
    IF ! HBBridgeIntegerValid( hConfig[ "addonCacheMaxBytes" ], hRuntimeLimits[ "stringBytesMax" ] )
        cError := "Value outside the runtime range: addonCacheMaxBytes"
        RETURN .F.
    ENDIF
    nValue := hConfig[ "addonCacheTTLms" ]
    IF ! HBBridgeIntegerValid( nValue, 2147483647 ) .OR. nValue == 0
        cError := "Value outside the runtime range: addonCacheTTLms"
        RETURN .F.
    ENDIF
    IF ! HB_ISSTRING( hConfig[ "httpCompression" ] )
        cError := "HTTP compression must be auto or off"
        RETURN .F.
    ENDIF
    IF ! ( hConfig[ "httpCompression" ] == "auto" .OR. hConfig[ "httpCompression" ] == "off" )
        cError := "HTTP compression must be auto or off"
        RETURN .F.
    ENDIF
    IF ! HB_ISNUMERIC( hConfig[ "httpCompressionLevel" ] )
        cError := "Invalid HTTP compression level"
        RETURN .F.
    ENDIF
    nValue := hConfig[ "httpCompressionLevel" ]
    IF nValue != Int( nValue ) .OR. nValue < 1 .OR. nValue > 9
        cError := "HTTP compression level must be between 1 and 9"
        RETURN .F.
    ENDIF
    FOR EACH cKey IN { "httpSendTimeoutMs", "httpCompressionMinBytes" }
        nValue := hConfig[ cKey ]
        IF ! HB_ISNUMERIC( nValue )
            cError := "Invalid number: " + cKey
            RETURN .F.
        ENDIF
        IF ! HBBridgeIntegerValid( nValue, iif( cKey == "httpSendTimeoutMs", ;
            2147483647, hRuntimeLimits[ "stringBytesMax" ] ) )
            cError := "Value outside the runtime range: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    FOR EACH cKey IN { "protheusMaxPayloadBytes", "protheusMaxWireBytes", "protheusTimeoutMs" }
        nValue := hConfig[ cKey ]
        IF ! HB_ISNUMERIC( nValue )
            cError := "Invalid number: " + cKey
            RETURN .F.
        ENDIF
        IF ! HBBridgeIntegerValid( nValue, hRuntimeLimits[ "stringBytesMax" ] )
            cError := "Value outside the runtime range: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    nValue := hConfig[ "protheusReadChunkBytes" ]
    IF ! HB_ISNUMERIC( nValue )
        cError := "Invalid number: protheusReadChunkBytes"
        RETURN .F.
    ENDIF
    IF ! HBBridgeIntegerValid( nValue, Min( hRuntimeLimits[ "socketChunkBytesMax" ], ;
        hRuntimeLimits[ "zlibChunkBytesMax" ] ) ) .OR. nValue == 0
        cError := "Value outside the runtime range: protheusReadChunkBytes"
        RETURN .F.
    ENDIF
    nValue := hConfig[ "httpListenBacklog" ]
    IF ! HBBridgeIntegerValid( nValue, hRuntimeLimits[ "socketListenBacklogMax" ] ) .OR. nValue == 0
        cError := "Value outside the runtime range: httpListenBacklog"
        RETURN .F.
    ENDIF
    FOR EACH cKey IN {;
        "protheusPort";
        ,"netioPort";
        ,"adminPort";
        ,"httpPort";
        ,"maxWorkers";
        ,"netioTimeout" }
        nValue := hConfig[ cKey ]
        IF ! HB_ISNUMERIC( nValue )
            cError := "Invalid number: " + cKey
            RETURN .F.
        ENDIF
        IF nValue != Int( nValue ) .OR. nValue < iif( cKey == "protheusPort" .OR. cKey == "netioTimeout", 0, 1 ) .OR. ;
            ( Right( cKey, 4 ) == "Port" .AND. nValue > 65535 ) .OR. ;
            ( cKey == "netioTimeout" .AND. nValue > hRuntimeLimits[ "netioTimeoutMsMax" ] )
            cError := "Value outside the allowed range: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    FOR EACH cKey IN { "protheusHost", "netioHost", "adminHost", "httpHost" }
        IF ! ValidIPv4( hConfig[ cKey ] )
            cError := "Invalid IPv4 address: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    FOR EACH cKey IN { "netioPassword", "adminPassword" }
        IF ! HB_ISSTRING( hConfig[ cKey ] )
            cError := "Invalid credential: " + cKey
            RETURN .F.
        ENDIF
        /* NETIO truncates passwords at 64 bytes; fail instead of silently altering. */
        IF Len( hConfig[ cKey ] ) > 64 .OR. cNul $ hConfig[ cKey ]
            cError := "Credential must not exceed 64 bytes or contain NUL: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    FOR EACH cKey IN { "netioRoot", "addonRoot" }
        IF ! HB_ISSTRING( hConfig[ cKey ] ) .OR. Empty( hConfig[ cKey ] ) .OR. cNul $ hConfig[ cKey ]
            cError := "Invalid directory: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    IF ! HB_ISLOGICAL( hConfig[ "httpEnabled" ] ) .OR. ! HB_ISLOGICAL( hConfig[ "httpTLS" ] )
        cError := "HTTP Enabled and TLS must be logical values"
        RETURN .F.
    ENDIF
    FOR EACH cKey IN { "httpPassword", "httpCertificate", "httpPrivateKey" }
        IF ! HB_ISSTRING( hConfig[ cKey ] ) .OR. cNul $ hConfig[ cKey ] .OR. ;
            cLF $ hConfig[ cKey ] .OR. cCR $ hConfig[ cKey ]
            cError := "Invalid HTTP configuration: " + cKey
            RETURN .F.
        ENDIF
    NEXT
    IF hConfig[ "httpEnabled" ]
        IF Empty( hConfig[ "httpPassword" ] )
            cError := "HTTP requires its own service password"
            RETURN .F.
        ENDIF
        IF ! Empty( hConfig[ "adminPassword" ] ) .AND. ;
            hConfig[ "httpPassword" ] == hConfig[ "adminPassword" ]
            cError := "HTTP service and administration passwords must differ"
            RETURN .F.
        ENDIF
        IF hConfig[ "httpTLS" ]
            IF ! hb_IsFunction( "__HBEXTERN__HBSSL__" )
                cError := "TLS requires a build with hbssl and OpenSSL"
                RETURN .F.
            ENDIF
            IF Empty( hConfig[ "httpCertificate" ] ) .OR. Empty( hConfig[ "httpPrivateKey" ] )
                cError := "TLS requires a certificate and private key"
                RETURN .F.
            ENDIF
        ENDIF
        AAdd( aChannels, "http" )
    ENDIF
    IF ! Empty( hConfig[ "adminPassword" ] )
        AAdd( aChannels, "admin" )
    ENDIF
    nChannels := Len( aChannels )
    FOR nLeft := 1 TO nChannels - 1
        FOR nRight := nLeft + 1 TO nChannels
            cLeft := aChannels[ nLeft ]
            cRight := aChannels[ nRight ]
            IF hConfig[ cLeft + "Port" ] == hConfig[ cRight + "Port" ] .AND. ;
                ( hConfig[ cLeft + "Host" ] == hConfig[ cRight + "Host" ] .OR. ;
                    hConfig[ cLeft + "Host" ] == "0.0.0.0" .OR. hConfig[ cRight + "Host" ] == "0.0.0.0" )
                cError := "Endpoint conflict: " + cLeft + "/" + cRight
                RETURN .F.
            ENDIF
        NEXT
    NEXT

    aDirectories := HBBridgeAddonDirectories( hb_HGetDef( hConfig, "addonAllowedDirectories", {} ) )
    IF aDirectories == NIL
        cError := "Invalid addon allowed directories."
        RETURN .F.
    ENDIF
    hCatalog := ConfigAddonCatalog( hConfig[ "addonCatalog" ], aDirectories, @cError )
    IF hCatalog == NIL
        RETURN .F.
    ENDIF
    IF hConfig[ "addonModuleMode" ] == "legacy" .AND. ;
        ( ! Empty( aDirectories ) .OR. HBBridgeAddonRequiresCatalog( hCatalog ) )
        cError := "Addon restrictions cannot be enforced in legacy module mode."
        RETURN .F.
    ENDIF
    hConfig[ "addonAllowedDirectories" ] := aDirectories
    hConfig[ "addonCatalog" ] := hCatalog
RETURN .T.

STATIC FUNCTION ConfigAddonCatalog( hInput, aDirectories, cError )
    LOCAL cCR := Chr( 13 ), cLF := Chr( 10 ), cNul := Chr( 0 )
    LOCAL cName, cKey, cModule, cContract

    LOCAL hCatalog := {=>}, hEntry, hNormalized
    LOCAL hFields := { "module" => NIL, "version" => NIL, "enabled" => NIL, ;
        "contract" => NIL, "action" => NIL, "description" => NIL, "paramsType" => NIL, ;
        "dependencies" => NIL, "permission" => NIL }
    LOCAL hTypes := { "any" => NIL, "U" => NIL, "C" => NIL, "L" => NIL, "N" => NIL, "A" => NIL, "H" => NIL }
    LOCAL hPermissions := { "addon.execute" => NIL, "service.call" => NIL, "core.call" => NIL, ;
        "capabilities.read" => NIL, "admin.read" => NIL }

    LOCAL lEnabled

    LOCAL nVersion

    LOCAL xValue

    IF ! HB_ISHASH( hInput )
        cError := "Addon catalog must be an object."
        RETURN NIL
    ENDIF
    FOR EACH hEntry IN hInput
        cName := hEntry:__enumKey()
        IF ! HBBridgeAddonNameValid( cName ) .OR. ! HB_ISHASH( hEntry )
            cError := "Invalid addon catalog entry."
            RETURN NIL
        ENDIF
        FOR EACH cKey IN hb_HKeys( hEntry )
            IF ! hb_HHasKey( hFields, cKey )
                cError := "Unknown addon catalog field."
                RETURN NIL
            ENDIF
        NEXT
        cModule := HBBridgeAddonModulePath( hb_HGetDef( hEntry, "module", NIL ) )
        IF cModule == NIL
            cError := "Invalid addon module."
            RETURN NIL
        ENDIF
        IF ! HBBridgeAddonDirectoryPermits( aDirectories, cModule )
            cError := "Addon module outside allowed directories."
            RETURN NIL
        ENDIF
        nVersion := hb_HGetDef( hEntry, "version", 1 )
        IF ! HBBridgeAddonVersionValid( nVersion )
            cError := "Addon version must be a positive integer."
            RETURN NIL
        ENDIF
        lEnabled := hb_HGetDef( hEntry, "enabled", .T. )
        IF ! HB_ISLOGICAL( lEnabled )
            cError := "Addon enabled must be a logical value."
            RETURN NIL
        ENDIF
        cContract := hb_HGetDef( hEntry, "contract", "direct-v1" )
        hNormalized := { "module" => cModule, "version" => nVersion, "enabled" => lEnabled, "contract" => cContract }
        DO CASE
        CASE HB_ISSTRING( cContract ) .AND. cContract == "direct-v1"
            IF hb_HHasKey( hEntry, "action" )
                cError := "Direct addons cannot specify an action."
                RETURN NIL
            ENDIF
        CASE HB_ISSTRING( cContract ) .AND. cContract == "bundle-action-v1"
            IF ! HBBridgeAddonActionValid( hb_HGetDef( hEntry, "action", NIL ) )
                cError := "Bundle addons require a valid action."
                RETURN NIL
            ENDIF
            hNormalized[ "action" ] := hEntry[ "action" ]
        OTHERWISE
            cError := "Unknown addon contract."
            RETURN NIL
        ENDCASE
        /* Preserve omission so existing entries retain their public shape after revalidation. */
        IF hb_HHasKey( hEntry, "description" )
            xValue := hEntry[ "description" ]
            IF ! HB_ISSTRING( xValue ) .OR. hb_BLen( xValue ) > 256 .OR. ;
                cNul $ xValue .OR. cCR $ xValue .OR. cLF $ xValue .OR. ! HBBridgeUTF8Valid( xValue )
                cError := "Addon description must be a single UTF-8 line of at most 256 bytes."
                RETURN NIL
            ENDIF
            hNormalized[ "description" ] := xValue
        ENDIF
        IF hb_HHasKey( hEntry, "paramsType" )
            xValue := hEntry[ "paramsType" ]
            IF ! HB_ISSTRING( xValue ) .OR. ! hb_HHasKey( hTypes, xValue )
                cError := "Invalid addon parameter type."
                RETURN NIL
            ENDIF
            hNormalized[ "paramsType" ] := xValue
        ENDIF
        IF hb_HHasKey( hEntry, "dependencies" )
            xValue := hEntry[ "dependencies" ]
            IF ! ConfigAddonDependenciesValid( xValue )
                cError := "Addon dependencies must be an array of unique service names."
                RETURN NIL
            ENDIF
            hNormalized[ "dependencies" ] := AClone( xValue )
        ENDIF
        IF hb_HHasKey( hEntry, "permission" )
            xValue := hEntry[ "permission" ]
            IF ! HB_ISSTRING( xValue ) .OR. ! hb_HHasKey( hPermissions, xValue )
                cError := "Invalid addon permission."
                RETURN NIL
            ENDIF
            hNormalized[ "permission" ] := xValue
        ENDIF
        hCatalog[ cName ] := hNormalized
    NEXT
RETURN hCatalog

STATIC FUNCTION ConfigAddonDependenciesValid( aDependencies )
    LOCAL cLetters := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    LOCAL cAllowed := cLetters + "0123456789_-"
    LOCAL cName, cByte

    LOCAL hSeen := {=>}

    LOCAL lStart

    LOCAL nIndex, nLength

    IF ! HB_ISARRAY( aDependencies )
        RETURN .F.
    ENDIF
    hb_HBinary( hSeen, .T. )
    FOR EACH cName IN aDependencies
        IF ! HB_ISSTRING( cName )
            RETURN .F.
        ENDIF
        nLength := hb_BLen( cName )
        IF nLength < 1 .OR. nLength > 128 .OR. hb_HHasKey( hSeen, cName )
            RETURN .F.
        ENDIF
        lStart := .T.
        FOR nIndex := 1 TO nLength
            cByte := hb_BSubStr( cName, nIndex, 1 )
            IF lStart
                IF ! ( cByte $ cLetters )
                    RETURN .F.
                ENDIF
            ELSEIF ! ( cByte == "." .OR. cByte $ cAllowed )
                RETURN .F.
            ENDIF
            lStart := cByte == "."
        NEXT
        IF lStart
            RETURN .F.
        ENDIF
        hSeen[ cName ] := .T.
    NEXT
RETURN .T.

/* Raw module execution bypasses selector checks, even for disabled catalog entries. */
FUNCTION HBBridgeAddonRequiresCatalog( hCatalog )
    LOCAL hEntry

    FOR EACH hEntry IN hCatalog
        IF ! ( hb_HGetDef( hEntry, "paramsType", "any" ) == "any" ) .OR. ;
            ! Empty( hb_HGetDef( hEntry, "dependencies", NIL ) ) .OR. ;
            ! ( hb_HGetDef( hEntry, "permission", "addon.execute" ) == "addon.execute" )
            RETURN .T.
        ENDIF
    NEXT
RETURN .F.

FUNCTION HBBridgeAddonVersionValid( xVersion )
RETURN HBBridgeIntegerValid( xVersion, 9223372036854775807 ) .AND. xVersion > 0

FUNCTION HBBridgeAddonActionValid( cAction )
    LOCAL cLetters := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    LOCAL cAllowed := cLetters + "0123456789_-"
    LOCAL nIndex, nLength

    IF ! HB_ISSTRING( cAction )
        RETURN .F.
    ENDIF
    nLength := hb_BLen( cAction )
    IF nLength < 1 .OR. nLength > 64 .OR. ! ( hb_BLeft( cAction, 1 ) $ cLetters )
        RETURN .F.
    ENDIF
    FOR nIndex := 2 TO nLength
        IF ! ( hb_BSubStr( cAction, nIndex, 1 ) $ cAllowed )
            RETURN .F.
        ENDIF
    NEXT
RETURN .T.

STATIC FUNCTION ValidIPv4( cAddress )
    LOCAL aParts

    LOCAL cPart

    LOCAL nPart

    IF ! HB_ISSTRING( cAddress )
        RETURN .F.
    ENDIF
    aParts := hb_ATokens( cAddress, "." )
    IF Len( aParts ) != 4
        RETURN .F.
    ENDIF
    FOR EACH cPart IN aParts
        nPart:=Val( cPart )
        IF Empty( cPart ) .OR. ! ( cPart == hb_ntos( nPart ) ) .OR. nPart < 0 .OR. nPart > 255
            RETURN .F.
        ENDIF
    NEXT
RETURN .T.

FUNCTION HBBridgeAbsolutePath( cPath, cBase )

    LOCAL cPs:=hb_ps()
    LOCAL cBaseDrive
    LOCAL cOsDriveSeparator:=hb_osDriveSeparator()

    LOCAL nDriveEnd
    IF ! HB_ISSTRING( cPath ) .OR. Chr( 0 ) $ cPath
        RETURN ""
    ENDIF
    cPath := hb_DirSepToOS( cPath )
    IF ! Empty( cOsDriveSeparator )
        nDriveEnd := At( cOsDriveSeparator, cPath )
        IF nDriveEnd > 0 .AND. SubStr( cPath, nDriveEnd + 1, 1 ) != cPs
            /* Drive-relative paths depend on hidden per-drive working directories. */
            RETURN ""
        ENDIF
        IF nDriveEnd == 0 .AND. Left( cPath, 1 ) == cPs .AND. Left( cPath, 2 ) != cPs + cPs
            cBaseDrive := Left( cBase, At( cOsDriveSeparator, cBase ) )
            IF Empty( cBaseDrive )
                RETURN ""
            ENDIF
            cPath := cBaseDrive + cPath
        ENDIF
    ENDIF
RETURN hb_PathNormalize( hb_PathJoin( hb_DirSepAdd( cBase ), cPath ) )

FUNCTION HBBridgeConfigHelp()
    LOCAL cConfigHelp
    #pragma __cstream | cConfigHelp:=%s
hbBridge [-config=file.ini|file.json] [-host=0.0.0.0] [-port=1512]
[-netiohost=0.0.0.0] [-netioport=2941] [-netioroot=data]
[-adminhost=127.0.0.1] [-adminport=2940] [-addonroot=addons]
[-addoncachemaxbytes=0] [-addoncachettlms=1000]
[-httphost=127.0.0.1] [-httpport=8080]
[-httplistenbacklog=<native SOMAXCONN>]
[-maxworkers=64] [-netiotimeout=0]
[-odbcpooling=off|driver]
[-maxpayloadbytes=0] [-maxwirebytes=0] [-readchunkbytes=65536] [-iotimeout=30000]
Payload/wire: 0 disables application ceilings; positive values limit bytes per message.
Readchunkbytes sizes the read buffer without limiting message size.
Iotimeout: milliseconds per transfer; 0 disables the budget. Ranges follow the runtime.
Netiotimeout: 0 selects the native unlimited wait; positive values are milliseconds.
Set addoncachemaxbytes to 0 to disable HRB byte caching. The TTL must be 1 to 2147483647 ms.
NETIO/admin passwords belong in the file; administration is disabled without its password.
HTTP optional: [HTTP] Enabled=true, Password=<service secret>; disabled by default.
HTTP ListenBacklog: positive native C integer; default uses the OS SOMAXCONN.
ODBC pooling: process-wide, opt-in driver mode; restart to change after first use.
Admin web uses the separate [Admin] Password; user name is admin.
SQL profiles in INI/JSON enable RPCRDD.Query with SQLite or MSSQL through ODBC.
Without -config, look for hbbridge.ini beside the executable.
--config-info validates and prints JSON metadata without credentials or starting listeners.
--credential-create-key --key=<path> creates a private key without replacing an existing file.
--credential-create --profile=<alias> --credential=<id> --key-id=<id> --user=<login>
    Use --key=<path> or --config=<absolute.ini> to select the key and print the sealed INI section.
    Add --write with --config to enroll the profile in the INI without replacing existing credentials.
    Enter the password at the local terminal, or use --password-stdin for redirected UTF-8 input.
--credential-update --config=<absolute.ini> --profile=<alias> replaces a saved protected MSSQL password on supported Windows and Linux filesystems.
--credential-test --config=<file> --profile=<alias> checks one saved protected MSSQL profile without listeners.
Precedence: defaults < INI/JSON file < CLI. CTRL+Q stops the console.
#pragma __endtext
RETURN cConfigHelp
