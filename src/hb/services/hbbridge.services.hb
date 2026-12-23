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

/* Services exchange Harbour values. JSON conversions belong to external ABIs. */
FUNCTION HBBridgeBuiltinRegistry( hSQLProfiles, hAddonCatalog, cAddonModuleMode, ;
    nAddonCacheMaxBytes, nAddonCacheTTLms, aAddonAllowedDirectories )

    LOCAL aDirectories

    LOCAL cName

    LOCAL hRegistry := HBBridgeRegistry()
    LOCAL hAddonCache := HBBridgeAddonCache( nAddonCacheMaxBytes, nAddonCacheTTLms )
    LOCAL hEntry

    LOCAL lDirectoryPolicy

    hb_default( @hAddonCatalog, {=>} )
    hb_default( @cAddonModuleMode, "auto" )
    hAddonCatalog := hb_HClone( hAddonCatalog )
    hb_HBinary( hAddonCatalog, .T. )
    /* Filter the private snapshot once. A rejected policy cannot reopen auto mode. */
    aDirectories := iif( PCount() < 6, {}, HBBridgeAddonDirectories( aAddonAllowedDirectories ) )
    lDirectoryPolicy := aDirectories == NIL .OR. ! Empty( aDirectories )
    IF lDirectoryPolicy
        FOR EACH cName IN hb_HKeys( hAddonCatalog )
            hEntry := hAddonCatalog[ cName ]
            IF ! HB_ISHASH( hEntry ) .OR. ;
                ! HBBridgeAddonDirectoryPermits( aDirectories, hb_HGetDef( hEntry, "module", NIL ) )
                hb_HDel( hAddonCatalog, cName )
            ENDIF
        NEXT
    ENDIF

    Builtin( hRegistry, "Health", "any", "service.call", { "hbbridge_zig" }, ;
        {| x, ctx | HBBridgeServiceHealth( x, ctx ) } )
    Builtin( hRegistry, "Echo", "any", "service.call", {}, ;
        {| x | { "success" => .T., "service" => "Echo", "params" => x } } )
    Builtin( hRegistry, "ADDON.Execute", "H", "addon.execute", { "hbcompiler", "hbhrb" }, ;
        {| x, ctx | HBBridgeServiceAddon( x, ctx, hAddonCatalog, cAddonModuleMode, hAddonCache, lDirectoryPolicy ) } )
    Builtin( hRegistry, "ADDON.List", "any", "addon.execute", {}, ;
        {| x, ctx | AddonList( x, ctx, hAddonCatalog, hAddonCache ) } )
    Builtin( hRegistry, "Service.List", "any", "capabilities.read", {}, ;
        {| x, ctx | HBBridgeServiceList( x, ctx ) } )
    Builtin( hRegistry, "Core.Upper", "C", "core.call", { "hbextern" }, ;
        {| x | { "success" => .T., "result" => Upper( x ) } } )
    Builtin( hRegistry, "Core.Version", "any", "core.call", { "hbextern" }, ;
        {|| { "success" => .T., "result" => Version() } } )
    Builtin( hRegistry, "Admin.Status", "any", "admin.read", {}, ;
        {| x, ctx | HBBridgeServiceStatus( x, ctx ) } )
    IF HB_ISHASH( hSQLProfiles ) .AND. Len( hSQLProfiles ) > 0
        hSQLProfiles := hb_HClone( hSQLProfiles )
        Builtin( hRegistry, "RPCRDD.Query", "H", "service.call", { "rddsql", "sddsqlt3", "sddodbc" }, ;
            {| x | HBBridgeSQLQuery( x, hSQLProfiles ) } )
        Builtin( hRegistry, "RPCRDD.QueryTyped", "H", "service.call", { "rddsql", "sddsqlt3", "sddodbc" }, ;
            {| x | HBBridgeSQLQueryTyped( x, hSQLProfiles ) } )
        Builtin( hRegistry, "RPCRDD.Execute", "H", "service.call", { "rddsql", "sddsqlt3", "sddodbc" }, ;
            {| x | HBBridgeSQLExecute( x, hSQLProfiles ) } )
    ENDIF

RETURN HBBridgeRegistrySeal( hRegistry )

STATIC PROCEDURE Builtin( hRegistry, cName, cParams, cPermission, aDependencies, bHandler )
    HBBridgeRegister( hRegistry, { "name" => cName, "version" => 1, ;
        "params" => cParams, "result" => "H", "permission" => cPermission, ;
        "dependencies" => aDependencies, "modes" => { "immediate" } }, bHandler )
RETURN

FUNCTION HBBridgeServiceHealth( xParams, hContext )
    LOCAL hResult
    HB_SYMBOL_UNUSED( xParams )
    HB_SYMBOL_UNUSED( hContext )
    hb_jsonDecode( ZigEngineDispatch( '{}' ), @hResult )
RETURN hResult

FUNCTION HBBridgeServiceList( xParams, hContext )
    HB_SYMBOL_UNUSED( xParams )
RETURN { "success" => .T., "services" => HBBridgeCatalog( hContext[ "registry" ], hContext ), ;
    "nativeTypes" => { "U", "C", "L", "N", "D", "T", "A", "H" }, ;
    "hashKeys" => "C", "textEncoding" => "client-managed", "serviceVersion" => 1 }

STATIC FUNCTION AddonList( xParams, hContext, hCatalog, hCache )
    LOCAL aAddons := {}

    LOCAL cName

    LOCAL hEntry, hAddon, hMetadata

    HB_SYMBOL_UNUSED( xParams )
    FOR EACH cName IN hb_HKeys( hCatalog )
        hEntry := hCatalog[ cName ]
        IF ! hEntry[ "enabled" ] .OR. ! AddonPermitted( hEntry, hContext )
            LOOP
        ENDIF
        hAddon := { "name" => cName, "version" => hEntry[ "version" ], ;
            "contract" => hEntry[ "contract" ], "available" => .F. }
        IF AddonDependenciesAvailable( hEntry, hContext )
            hAddon[ "available" ] := HBBridgeAddonCachedArtifact( hCache, hContext[ "addonRoot" ], ;
                hEntry[ "module" ], .F. )
        ENDIF
        IF hb_HHasKey( hEntry, "description" ) .OR. hb_HHasKey( hEntry, "paramsType" ) .OR. ;
            hb_HHasKey( hEntry, "dependencies" ) .OR. hb_HHasKey( hEntry, "permission" )
            hMetadata := { "paramsType" => hb_HGetDef( hEntry, "paramsType", "any" ), ;
                "resultType" => "H", "dependencies" => AClone( hb_HGetDef( hEntry, "dependencies", {} ) ), ;
                "permission" => hb_HGetDef( hEntry, "permission", "addon.execute" ) }
            IF hb_HHasKey( hEntry, "description" )
                hMetadata[ "description" ] := hEntry[ "description" ]
            ENDIF
            hAddon[ "metadata" ] := hMetadata
        ENDIF
        AAdd( aAddons, hAddon )
    NEXT
RETURN { "success" => .T., "addons" => aAddons }

/* Dispatch already requires addon.execute for both list and execute. */
STATIC FUNCTION AddonPermitted( hEntry, hContext )
RETURN ! hb_HHasKey( hEntry, "permission" ) .OR. HBBridgePermitted( hEntry, hContext )

STATIC FUNCTION AddonDependenciesAvailable( hEntry, hContext )
RETURN ! hb_HHasKey( hEntry, "dependencies" ) .OR. ;
    HBBridgeServicesPermitted( hEntry[ "dependencies" ], hContext, 1 )

FUNCTION HBBridgeServiceAddon( hParams, hContext, hCatalog, cMode, hCache, lDirectoryPolicy )
    LOCAL cName, cType

    LOCAL hEntry

    LOCAL lModule := hb_HHasKey( hParams, "module" ), lName := hb_HHasKey( hParams, "name" )
    LOCAL lVersion := hb_HHasKey( hParams, "version" )

    LOCAL xParams

    IF lName == lModule .OR. ! hb_HHasKey( hParams, "params" )
        RETURN HBBridgeError( "INVALID_PARAMS", "One addon selector and parameters are required" )
    ENDIF
    hb_default( @hCatalog, {=>} )
    hb_default( @cMode, "auto" )
    IF lModule
        IF lVersion
            RETURN HBBridgeError( "INVALID_PARAMS", "Version requires a published addon name" )
        ENDIF
        IF lDirectoryPolicy == .T. .OR. ;
            !( cMode == "legacy" .OR. ( cMode == "auto" .AND. Len( hCatalog ) == 0 ) ) .OR. ;
            HBBridgeAddonRequiresCatalog( hCatalog )
            RETURN HBBridgeError( "ADDON_MODULE_DISABLED", "Module execution is disabled" )
        ENDIF
        RETURN LegacyAddon( hParams, hContext )
    ENDIF
    cName := hParams[ "name" ]
    IF ! HBBridgeAddonNameValid( cName ) .OR. Len( hParams ) != iif( lVersion, 3, 2 ) .OR. ;
        ( lVersion .AND. ! HBBridgeAddonVersionValid( hParams[ "version" ] ) )
        RETURN HBBridgeError( "INVALID_PARAMS", "Invalid published addon request" )
    ENDIF
    IF ! hb_HHasKey( hCatalog, cName ) .OR. ! hCatalog[ cName ][ "enabled" ]
        RETURN HBBridgeError( "ADDON_NOT_PUBLISHED", "Addon is not published" )
    ENDIF
    hEntry := hCatalog[ cName ]
    IF ! AddonPermitted( hEntry, hContext )
        RETURN HBBridgeError( "FORBIDDEN", "Addon is not authorized on this channel" )
    ENDIF
    IF lVersion .AND. hParams[ "version" ] != hEntry[ "version" ]
        RETURN HBBridgeError( "ADDON_VERSION", "Addon version is unavailable" )
    ENDIF
    xParams := hParams[ "params" ]
    cType := hb_HGetDef( hEntry, "paramsType", "any" )
    IF ! ( cType == "any" .OR. cType == ValType( xParams ) )
        RETURN HBBridgeError( "INVALID_PARAMS", "Unsupported addon parameter type" )
    ENDIF
    IF ! AddonDependenciesAvailable( hEntry, hContext )
        RETURN HBBridgeError( "ADDON_DEPENDENCY", "Required addon service is unavailable" )
    ENDIF
    IF hEntry[ "contract" ] == "bundle-action-v1"
        xParams := { "action" => hEntry[ "action" ], "params" => xParams }
    ENDIF
RETURN PublishedAddon( hEntry[ "module" ], xParams, hContext, hCache )

STATIC FUNCTION LegacyAddon( hParams, hContext )
    LOCAL cJson, cModule, cPart
    cModule := hParams[ "module" ]
    IF ! HB_ISSTRING( cModule ) .OR. Empty( cModule )
        RETURN HBBridgeError( "INVALID_MODULE", "Invalid module" )
    ENDIF
    cModule := StrTran( cModule, "\", "/" )
    IF Left( cModule, 1 ) == "/" .OR. ":" $ cModule .OR. Chr( 0 ) $ cModule
        RETURN HBBridgeError( "INVALID_MODULE", "Module must be relative to addonRoot" )
    ENDIF
    FOR EACH cPart IN hb_ATokens( cModule, "/" )
        IF cPart == ".." .OR. Empty( cPart )
            RETURN HBBridgeError( "INVALID_MODULE", "Invalid module path" )
        ENDIF
    NEXT
    /* Existing addons take/return JSON. Keep their ABI explicit here. */
    /* Optional native second argument lets trusted addons call the same
     * permission-checked registry. It is never part of request/response JSON.
     */
    cJson := ExecuteAddonHRB( cModule, hParams[ "params" ], hContext[ "addonRoot" ], hContext )
RETURN AddonResult( cJson )

STATIC FUNCTION PublishedAddon( cModule, xParams, hContext, hCache )
    LOCAL cBytes, cJson

    LOCAL hSnapshot

    LOCAL lLoaded := .F.

    cBytes := HBBridgeAddonCachedArtifact( hCache, hContext[ "addonRoot" ], cModule, .T., @hSnapshot )
    IF cBytes != NIL
        cJson := HBBridgeRunPublishedHRB( cBytes, xParams, hContext, @lLoaded )
    ENDIF
    IF ! lLoaded
        IF hSnapshot != NIL
            HBBridgeAddonCacheReject( hCache, hSnapshot )
        ENDIF
        RETURN HBBridgeError( "ADDON_UNAVAILABLE", "Published addon is unavailable" )
    ENDIF
RETURN AddonResult( cJson )

STATIC FUNCTION AddonResult( cJson )
    LOCAL hResult

    LOCAL nConsumed

    IF ! HB_ISSTRING( cJson ) .OR. Empty( cJson )
        RETURN HBBridgeError( "ADDON_RESULT", "Addon is missing or returned no response" )
    ENDIF
    nConsumed := HBBridgeJSONDecode( cJson, @hResult )
    IF ! HBBridgeJSONComplete( cJson, nConsumed ) .OR. ! HB_ISHASH( hResult )
        RETURN HBBridgeError( "ADDON_RESULT", "Invalid addon JSON response" )
    ENDIF
RETURN hResult

FUNCTION HBBridgeServiceStatus( xParams, hContext )
    HB_SYMBOL_UNUSED( xParams )
RETURN HBBridgeHostStatus( hContext[ "state" ] )
