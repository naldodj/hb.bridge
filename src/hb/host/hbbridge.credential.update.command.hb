/* Released to Public Domain. Offline update of one protected MSSQL credential. */

FUNCTION HBBridgeCredentialUpdateCommand( aArgs, cMessage )
    LOCAL cArg, cConfig, cProfile
    LOCAL lMode := .F.
#if defined( __PLATFORM__LINUX ) .OR. defined( __PLATFORM__WINDOWS )
    LOCAL nStatus
#endif

    cMessage := "FAIL"
    IF ! HB_ISARRAY( aArgs ) .OR. Len( aArgs ) != 3
        RETURN 1
    ENDIF
    FOR EACH cArg IN aArgs
        IF ! HB_ISSTRING( cArg ) .OR. Chr( 0 ) $ cArg .OR. Chr( 10 ) $ cArg .OR. Chr( 13 ) $ cArg
            RETURN 1
        ELSEIF cArg == "--credential-update" .AND. ! lMode
            lMode := .T.
        ELSEIF hb_BLeft( cArg, 9 ) == "--config=" .AND. cConfig == NIL
            cConfig := hb_BSubStr( cArg, 10 )
        ELSEIF hb_BLeft( cArg, 10 ) == "--profile=" .AND. cProfile == NIL
            cProfile := hb_BSubStr( cArg, 11 )
        ELSE
            RETURN 1
        ENDIF
    NEXT
    IF ! lMode .OR. Empty( cProfile ) .OR. Empty( cConfig ) .OR. Lower( hb_BRight( cConfig, 4 ) ) != ".ini"
        RETURN 1
    ENDIF
#if defined( __PLATFORM__LINUX )
    /* Keep the path as supplied for native descriptor-relative traversal.
     * The regular configuration resolver treats backslashes as separators. */
    IF hb_BLeft( cConfig, 1 ) != "/" .OR. "\" $ cConfig
        RETURN 1
    ENDIF
#endif
#if defined( __PLATFORM__LINUX ) .OR. defined( __PLATFORM__WINDOWS )
    BEGIN SEQUENCE WITH __BreakBlock()
        nStatus := CredentialUpdateFromTerminal( cConfig, cProfile )
    RECOVER
        RETURN 1
    END SEQUENCE
RETURN HBBridgeCredentialPublishStatus( nStatus, @cMessage )
#else
    IF ! ( hb_BLeft( cConfig, 1 ) == "/" .OR. hb_BLeft( cConfig, 2 ) == "\\" .OR. ;
        ( Upper( hb_BLeft( cConfig, 1 ) ) $ "ABCDEFGHIJKLMNOPQRSTUVWXYZ" .AND. ;
        hb_BSubStr( cConfig, 2, 1 ) == ":" .AND. hb_BSubStr( cConfig, 3, 1 ) $ "\/" ) )
        RETURN 1
    ENDIF
    cMessage := "UNSUPPORTED"
RETURN 1
#endif

#if defined( __PLATFORM__LINUX ) .OR. defined( __PLATFORM__WINDOWS )
/* Creation and rotation share the publisher's post-rename outcomes. */
FUNCTION HBBridgeCredentialPublishStatus( nStatus, cMessage )
    cMessage := "FAIL"
    DO CASE
    CASE nStatus == 0
        cMessage := "PASS"
        RETURN 0
    CASE nStatus == 2
        cMessage := "UNSUPPORTED"
    CASE nStatus == 4
        cMessage := "CONFIG CHANGED"
    CASE nStatus == 8
        cMessage := "PUBLISHED; durability unconfirmed"
        RETURN 2
    CASE nStatus == 9
        cMessage := "METADATA ACCESS UNAVAILABLE"
    CASE nStatus == 10
        cMessage := "PUBLISHED; verification incomplete"
        RETURN 2
    ENDCASE
RETURN 1

STATIC FUNCTION CredentialUpdateFromTerminal( cConfig, cProfile )
    LOCAL cBase, cError, cExpected, cObserved, cPassword, cPlan
    LOCAL nStatus

    cExpected := HBBridgeCredentialSnapshot( cConfig, @nStatus )
    IF ! HB_ISSTRING( cExpected )
        RETURN nStatus
    ENDIF
    cPassword := HBBridgeCredentialReadSecret( @nStatus )
    IF ! HB_ISSTRING( cPassword )
        RETURN 1
    ENDIF
    cObserved := HBBridgeCredentialSnapshot( cConfig, @nStatus )
    IF ! HB_ISSTRING( cObserved )
        RETURN nStatus
    ENDIF
    cBase := hb_BLeft( cConfig, hb_BRAt( hb_ps(), cConfig ) )
    cPlan := HBBridgeCredentialPrepareCheckedUpdate( cExpected, cObserved, cBase, cProfile, cPassword, ;
        HBBridgeConfigDefaults(), @cError )
    cPassword := NIL
    IF ! HB_ISSTRING( cPlan )
        RETURN iif( cError == "CONFIG_CHANGED", 4, 1 )
    ENDIF
    HBBridgeCredentialPublish( cConfig, cExpected, cPlan, @nStatus )
RETURN nStatus
#endif
