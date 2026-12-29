/* Released to Public Domain. Offline initial enrollment of a protected credential. */

REQUEST HB_CODEPAGE_UTF8EX

FUNCTION HBBridgeCredentialCreateCommand( aArgs, cMessage )
    LOCAL cPrevious := hb_cdpSelect()
    LOCAL hOptions
    LOCAL nExit := 1

    cMessage := "FAIL"
    BEGIN SEQUENCE WITH __BreakBlock()
        hb_cdpSelect( "UTF8EX" )
        hOptions := HBBridgeCredentialCreateOptions( aArgs )
        IF HB_ISHASH( hOptions )
#if defined( __PLATFORM__LINUX ) .OR. defined( __PLATFORM__WINDOWS )
            nExit := CredentialCreate( hOptions, @cMessage )
#else
            cMessage := "UNSUPPORTED"
#endif
        ENDIF
    RECOVER
        cMessage := "FAIL"
        nExit := 1
    ALWAYS
        hb_cdpSelect( cPrevious )
    END SEQUENCE
RETURN nExit

#if defined( __PLATFORM__LINUX ) .OR. defined( __PLATFORM__WINDOWS )
STATIC FUNCTION CredentialCreate( hOptions, cMessage )
    LOCAL cBase, cBlock, cConfig := hb_HGetDef( hOptions, "--config", NIL )
    LOCAL cCredential := hOptions[ "--credential" ], cEnvelope, cError, cExpected
    LOCAL cKeyId := hOptions[ "--key-id" ], cKeyPath := hb_HGetDef( hOptions, "--key", NIL )
    LOCAL cPlan, cProfile := hOptions[ "--profile" ], cUser := hOptions[ "--user" ]
#if defined( __PLATFORM__WINDOWS )
    LOCAL cStage
#endif
    LOCAL hDefaults
    LOCAL lWrite := hb_HHasKey( hOptions, "--write" )
#if defined( __PLATFORM__WINDOWS )
    LOCAL nCode
#endif
    LOCAL nExit, nSize, nStatus

    IF cConfig != NIL
        IF Lower( hb_BRight( cConfig, 4 ) ) != ".ini"
            RETURN 1
        ENDIF
#if defined( __PLATFORM__WINDOWS )
        cConfig := hb_DirSepToOS( cConfig )
        IF !( Upper( hb_BLeft( cConfig, 1 ) ) $ "ABCDEFGHIJKLMNOPQRSTUVWXYZ" ) .OR. ;
            !( hb_BSubStr( cConfig, 2, 2 ) == ":\" ) .OR. ":" $ hb_BSubStr( cConfig, 3 )
            RETURN 1
        ENDIF
#else
        IF hb_BLeft( cConfig, 1 ) != "/" .OR. "\" $ cConfig
            RETURN 1
        ENDIF
#endif
        IF lWrite
            cExpected := HBBridgeCredentialSnapshot( cConfig, @nStatus )
            IF ! HB_ISSTRING( cExpected )
                RETURN HBBridgeCredentialPublishStatus( nStatus, @cMessage )
            ENDIF
        ELSE
            /* A read-only lookup does not need Windows audit privileges. */
            nSize := hb_vfSize( cConfig )
            IF nSize <= 0 .OR. nSize > 1024 * 1024
                RETURN 1
            ENDIF
            cExpected := hb_vfLoad( cConfig, nSize + 1 )
            IF ! HB_ISSTRING( cExpected ) .OR. hb_BLen( cExpected ) != nSize
                RETURN 1
            ENDIF
        ENDIF
        cBase := hb_BLeft( cConfig, hb_BRAt( hb_ps(), cConfig ) )
        hDefaults := HBBridgeConfigDefaults()
        cKeyPath := HBBridgeCredentialCreateKeyPath( cExpected, cBase, cKeyId, hDefaults, @cError )
        IF ! HB_ISSTRING( cKeyPath ) .OR. Empty( cKeyPath )
            RETURN 1
        ENDIF
    ENDIF
    cEnvelope := CredentialCreateEnvelope( cKeyPath, cProfile, cCredential, cKeyId, cUser, ;
        hb_HHasKey( hOptions, "--password-stdin" ), @cMessage )
    IF ! HB_ISSTRING( cEnvelope )
        RETURN 1
    ENDIF
    IF ! lWrite
        cBlock := HBBridgeCredentialCreateBlock( cCredential, cUser, cKeyId, cEnvelope, hb_eol() )
        /* Bypass GT codepage conversion and wrapping for the machine-readable block. */
        IF ! HB_ISSTRING( cBlock ) .OR. Empty( cBlock ) .OR. FWrite( 1, cBlock ) != hb_BLen( cBlock )
            RETURN 1
        ENDIF
        RETURN 0
    ENDIF
    cPlan := HBBridgeCredentialPlanCreate( cExpected, cBase, cProfile, cCredential, cKeyId, cUser, ;
        cEnvelope, hDefaults, @cError )
    IF ! HB_ISSTRING( cPlan )
        RETURN 1
    ENDIF
    /* Publish rechecks the original bytes under its lock after the prompts. */
#if defined( __PLATFORM__WINDOWS )
    HBBridgeCredentialPublish( cConfig, cExpected, cPlan, @nStatus, @cStage, @nCode )
#else
    HBBridgeCredentialPublish( cConfig, cExpected, cPlan, @nStatus )
#endif
    nExit := HBBridgeCredentialPublishStatus( nStatus, @cMessage )
    IF nStatus == 0
        OutStd( "Credential creation: PASS" + hb_eol() )
#if defined( __PLATFORM__WINDOWS )
    ELSEIF cMessage == "FAIL" .AND. HB_ISSTRING( cStage ) .AND. HB_ISNUMERIC( nCode )
        cMessage += " [stage=" + cStage + " code=" + hb_ntos( nCode ) + "]"
#endif
    ENDIF
RETURN nExit

STATIC FUNCTION CredentialCreateEnvelope( cKeyPath, cProfile, cCredential, cKeyId, cUser, lStdin, cMessage )
    LOCAL cEnvelope, cError, cPassword, cVerified

    cPassword := HBBridgeCredentialReadNewSecret( lStdin )
    IF ! HB_ISSTRING( cPassword )
        RETURN NIL
    ENDIF
    cEnvelope := HBBridgeCredentialEncrypt( cKeyPath, cProfile, cCredential, cKeyId, cUser, cPassword, @cError )
    IF HB_ISSTRING( cEnvelope ) .AND. cError == NIL
        cVerified := HBBridgeCredentialDecrypt( cKeyPath, cProfile, cCredential, cKeyId, cUser, cEnvelope, @cError )
    ENDIF
    IF cError != NIL
        /* The provider reports constant status codes only. */
        cMessage := cError
        RETURN NIL
    ENDIF
    IF ! HB_ISSTRING( cVerified ) .OR. !( cVerified == cPassword )
        RETURN NIL
    ENDIF
RETURN cEnvelope
#endif
