/* Released to Public Domain. */

/* A strict INI adapter. Native hb_iniReadStr has inline # comments, includes
 * and permissive malformed/duplicate handling. Preserve complete ODBC values
 * and reject mistakes before converting to the shared configuration schema.
 */
FUNCTION HBBridgeConfigINI( cContents, hDefaults, cError, lAddonOnly )

    LOCAL cCR := Chr( 13 ), cLF := Chr( 10 ), cNul := Chr( 0 )
    LOCAL cSection, cProfile, cSectionID, cLine, cKey, cValue, cTarget, cKind

    LOCAL hSections, hProfileKeys, hCredentialKeys, hKeyKeys, hAddonKeys, hFile, hSeenSections, hSeenKeys

    LOCAL lHasSection

    LOCAL nStart, nEnd, nLine, nEqual, nContentsLength

    hb_default( @lAddonOnly, .F. )
    hSections := { ;
        "GENERAL" => { "ADDONROOT" => "addonRoot", ;
            "ADDONALLOWEDDIRECTORIES" => "addonAllowedDirectories", ;
            "ADDONMODULEMODE" => "addonModuleMode", "ADDONCACHEMAXBYTES" => "addonCacheMaxBytes", ;
            "ADDONCACHETTLMS" => "addonCacheTTLms" }, ;
        "SQL" => { "ODBCPOOLING" => "sqlODBCPooling" }, ;
        "PROTHEUS" => { "HOST" => "protheusHost", "PORT" => "protheusPort", ;
            "MAXPAYLOADBYTES" => "protheusMaxPayloadBytes", "MAXWIREBYTES" => "protheusMaxWireBytes", ;
            "READCHUNKBYTES" => "protheusReadChunkBytes", "TIMEOUTMS" => "protheusTimeoutMs" }, ;
        "NETIO" => { "HOST" => "netioHost", "PORT" => "netioPort", "ROOT" => "netioRoot", ;
            "PASSWORD" => "netioPassword", "TIMEOUTMS" => "netioTimeout" }, ;
        "ADMIN" => { "HOST" => "adminHost", "PORT" => "adminPort", "PASSWORD" => "adminPassword" }, ;
        "HTTP" => { "ENABLED" => "httpEnabled", "HOST" => "httpHost", "PORT" => "httpPort", ;
            "LISTENBACKLOG" => "httpListenBacklog", ;
            "SENDTIMEOUTMS" => "httpSendTimeoutMs", "COMPRESSION" => "httpCompression", ;
            "COMPRESSIONMINBYTES" => "httpCompressionMinBytes", "COMPRESSIONLEVEL" => "httpCompressionLevel", ;
            "PASSWORD" => "httpPassword", "TLS" => "httpTLS", "CERTIFICATE" => "httpCertificate", ;
            "PRIVATEKEY" => "httpPrivateKey" } }
    IF ! lAddonOnly
        hSections[ "GENERAL" ][ "MAXWORKERS" ] := "maxWorkers"
        hSections[ "GENERAL" ][ "ADDONCATALOGFILE" ] := "addonCatalogFile"
    ENDIF
    hProfileKeys := { "DRIVER" => "driver", "DATABASE" => "database", ;
        "CONNECTIONSTRING" => "connectionString", "AUTHENTICATION" => "authentication", ;
        "DSN" => "dsn", "ODBCDRIVER" => "odbcDriver", "SERVER" => "server", ;
        "USERNAME" => "username", "PASSWORD" => "password", "CREDENTIAL" => "credential", "ENCRYPT" => "encrypt", ;
        "TRUSTSERVERCERTIFICATE" => "trustServerCertificate", ;
        "LOGINTIMEOUTSECONDS" => "loginTimeoutSeconds", "QUERYTIMEOUTSECONDS" => "queryTimeoutSeconds" }
    hCredentialKeys := { "USER" => "user", "KEYID" => "keyId", "PASSWORD" => "password" }
    hKeyKeys := { "PROVIDER" => "provider", "LOCATION" => "location" }
    hAddonKeys := { "MODULE" => "module", "VERSION" => "version", "ENABLED" => "enabled", ;
        "CONTRACT" => "contract", "ACTION" => "action", "DESCRIPTION" => "description", ;
        "PARAMSTYPE" => "paramsType", "DEPENDENCIES" => "dependencies", "PERMISSION" => "permission" }
    hFile := {=>}
    hSeenSections := {=>}
    hSeenKeys := {=>}
    cSection := ""
    cProfile := ""
    cKind := ""
    nStart := 1
    nLine := 0
    lHasSection := .F.

    cError := ""
    nContentsLength := hb_BLen( cContents )
    DO WHILE nStart <= nContentsLength
        nEnd := hb_BAt( cLF, cContents, nStart )
        IF nEnd == 0
            nEnd := nContentsLength + 1
        ENDIF
        cLine := hb_BSubStr( cContents, nStart, nEnd - nStart )
        nStart := nEnd + 1
        nLine++
        IF Right( cLine, 1 ) == cCR
            cLine := Left( cLine, Len( cLine ) - 1 )
        ENDIF
        cLine := INITrim( cLine )
        IF Empty( cLine ) .OR. Left( cLine, 1 ) $ ";#"
            LOOP
        ENDIF
        cError := "Invalid INI configuration at line " + hb_ntos( nLine ) + "."
        IF cNul $ cLine .OR. cCR $ cLine
            RETURN NIL
        ENDIF
        IF Left( cLine, 1 ) == "["
            IF Right( cLine, 1 ) != "]"
                RETURN NIL
            ENDIF
            cSection := INITrim( SubStr( cLine, 2, Len( cLine ) - 2 ) )
            IF Empty( cSection ) .OR. "[" $ cSection .OR. "]" $ cSection
                RETURN NIL
            ENDIF
            cProfile := ""
            cKind := ""
            IF Upper( Left( cSection, 4 ) ) == "SQL/"
                cProfile := SubStr( cSection, 5 )
                cKind := "sqlProfiles"
                cSectionID := "SQL/" + cProfile
            ELSEIF Upper( Left( cSection, 11 ) ) == "CREDENTIAL/"
                cProfile := SubStr( cSection, 12 )
                cKind := "credentials"
                cSectionID := "CREDENTIAL/" + cProfile
            ELSEIF Upper( Left( cSection, 4 ) ) == "KEY/"
                cProfile := SubStr( cSection, 5 )
                cKind := "credentialKeys"
                cSectionID := "KEY/" + cProfile
            ELSEIF Upper( Left( cSection, 6 ) ) == "ADDON/"
                cProfile := SubStr( cSection, 7 )
                cKind := "addonCatalog"
                cSectionID := "ADDON/" + cProfile
            ELSE
                cSection := Upper( cSection )
                IF ! hb_HHasKey( hSections, cSection )
                    cError := "Unknown INI section at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                cSectionID := cSection
            ENDIF
            IF lAddonOnly .AND. ! ( cKind == "addonCatalog" .OR. cSection == "GENERAL" )
                cError := "Unexpected addon catalog INI section at line " + hb_ntos( nLine ) + "."
                RETURN NIL
            ENDIF
            IF ! Empty( cKind ) .AND. Empty( AllTrim( cProfile ) )
                RETURN NIL
            ENDIF
            IF hb_HHasKey( hSeenSections, cSectionID )
                cError := "Duplicate INI section at line " + hb_ntos( nLine ) + "."
                RETURN NIL
            ENDIF
            hSeenSections[ cSectionID ] := .T.
            hSeenKeys := {=>}
            lHasSection := .T.
            IF ! Empty( cKind )
                IF ! hb_HHasKey( hFile, cKind )
                    hFile[ cKind ] := {=>}
                ENDIF
                hFile[ cKind ][ cProfile ] := {=>}
            ENDIF
            LOOP
        ENDIF
        nEqual := At( "=", cLine )
        IF ! lHasSection .OR. nEqual < 2
            RETURN NIL
        ENDIF
        cKey := Upper( INITrim( Left( cLine, nEqual - 1 ) ) )
        cValue := INITrim( SubStr( cLine, nEqual + 1 ) )
        IF hb_HHasKey( hSeenKeys, cKey )
            cError := "Duplicate INI key at line " + hb_ntos( nLine ) + "."
            RETURN NIL
        ENDIF
        hSeenKeys[ cKey ] := .T.
        IF cKind == "sqlProfiles"
            IF ! hb_HHasKey( hProfileKeys, cKey )
                cError := "Unknown SQL profile INI key at line " + hb_ntos( nLine ) + "."
                RETURN NIL
            ENDIF
            cTarget := hProfileKeys[ cKey ]
            IF cTarget == "loginTimeoutSeconds" .OR. cTarget == "queryTimeoutSeconds"
                IF Empty( cValue ) .OR. ! ( cValue == hb_ntos( Val( cValue ) ) )
                    cError := "Invalid SQL timeout number at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                hFile[ "sqlProfiles" ][ cProfile ][ cTarget ] := Val( cValue )
            ELSEIF cTarget == "trustServerCertificate"
                IF ! ( Lower( cValue ) == "true" .OR. Lower( cValue ) == "false" )
                    cError := "INI logical values must be true or false at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                hFile[ "sqlProfiles" ][ cProfile ][ cTarget ] := Lower( cValue ) == "true"
            ELSEIF cTarget == "driver" .OR. cTarget == "authentication" .OR. cTarget == "encrypt"
                hFile[ "sqlProfiles" ][ cProfile ][ cTarget ] := Lower( cValue )
            ELSE
                hFile[ "sqlProfiles" ][ cProfile ][ cTarget ] := cValue
            ENDIF
        ELSEIF cKind == "addonCatalog"
            IF ! hb_HHasKey( hAddonKeys, cKey )
                cError := "Unknown addon INI key at line " + hb_ntos( nLine ) + "."
                RETURN NIL
            ENDIF
            cTarget := hAddonKeys[ cKey ]
            IF cTarget == "enabled"
                IF ! ( cValue == "true" .OR. cValue == "false" )
                    cError := "Addon Enabled must be true or false at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                hFile[ cKind ][ cProfile ][ cTarget ] := cValue == "true"
            ELSEIF cTarget == "version"
                IF Empty( cValue ) .OR. ! ( cValue == hb_ntos( Int( Val( cValue ) ) ) ) .OR. Val( cValue ) <= 0
                    cError := "Invalid addon version at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                hFile[ cKind ][ cProfile ][ cTarget ] := Val( cValue )
            ELSEIF cTarget == "dependencies"
                hFile[ cKind ][ cProfile ][ cTarget ] := INIAddonList( cValue )
            ELSE
                hFile[ cKind ][ cProfile ][ cTarget ] := cValue
            ENDIF
        ELSEIF cKind == "credentials" .OR. cKind == "credentialKeys"
            IF cKind == "credentials"
                IF ! hb_HHasKey( hCredentialKeys, cKey )
                    cError := "Unknown credential INI key at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                cTarget := hCredentialKeys[ cKey ]
            ELSE
                IF ! hb_HHasKey( hKeyKeys, cKey )
                    cError := "Unknown key-provider INI key at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                cTarget := hKeyKeys[ cKey ]
            ENDIF
            hFile[ cKind ][ cProfile ][ cTarget ] := iif( cTarget == "provider", Lower( cValue ), cValue )
        ELSE
            IF ! hb_HHasKey( hSections[ cSection ], cKey )
                cError := "Unknown INI key at line " + hb_ntos( nLine ) + "."
                RETURN NIL
            ENDIF
            cTarget := hSections[ cSection ][ cKey ]
            IF cTarget == "addonAllowedDirectories"
                hFile[ cTarget ] := INIAddonList( cValue )
            ELSEIF HB_ISLOGICAL( hDefaults[ cTarget ] )
                IF ! ( Lower( cValue ) == "true" .OR. Lower( cValue ) == "false" )
                    cError := "INI logical values must be true or false at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                hFile[ cTarget ] := Lower( cValue ) == "true"
            ELSEIF HB_ISNUMERIC( hDefaults[ cTarget ] )
                IF Empty( cValue ) .OR. ! ( cValue == hb_ntos( Val( cValue ) ) )
                    cError := "Invalid INI number at line " + hb_ntos( nLine ) + "."
                    RETURN NIL
                ENDIF
                hFile[ cTarget ] := Val( cValue )
            ELSE
                hFile[ cTarget ] := cValue
            ENDIF
        ENDIF
    ENDDO
    IF ! lHasSection
        cError := "INI configuration has no sections."
        RETURN NIL
    ENDIF
    cError := ""

RETURN hFile

STATIC FUNCTION INIAddonList( cValue )
    LOCAL aNames

    LOCAL cName

    IF cValue == ""
        RETURN {}
    ENDIF
    /* Keep empty tokens for rejection by the shared catalog validator. */
    aNames := hb_ATokens( cValue, "," )
    FOR EACH cName IN aNames
        cName := INITrim( cName )
    NEXT
RETURN aNames

STATIC FUNCTION INITrim( cText )
    LOCAL cWhitespace := " " + Chr( 9 )

    LOCAL nStart := 1, nEnd := hb_BLen( cText )
    DO WHILE nStart <= nEnd .AND. hb_BSubStr( cText, nStart, 1 ) $ cWhitespace
        nStart++
    ENDDO
    DO WHILE nEnd >= nStart .AND. hb_BSubStr( cText, nEnd, 1 ) $ cWhitespace
        nEnd--
    ENDDO
RETURN hb_BSubStr( cText, nStart, nEnd - nStart + 1 )
