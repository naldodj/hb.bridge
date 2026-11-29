/* Released to Public Domain. Focused protected SQL profile checks. */

REQUEST HB_CODEPAGE_UTF8EX

PROCEDURE HBBridgeCredentialSQLTest( cMode )

    LOCAL cCase, cPrefix := "--terminal-update-fixture="
    LOCAL nFailures := 0, nChecks := 0
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
    LOCAL nPreparedStatus := -1
#endif

    hb_cdpSelect( "UTF8EX" )
    IF PCount() == 0
        HBBridgeCredentialConfigTests( @nFailures, @nChecks )
        HBBridgeCredentialPublishIntegrationTests( @nFailures, @nChecks )
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
    ELSEIF PCount() == 1 .AND. cMode == "--ntfs-prepared-fixture"
        BEGIN SEQUENCE WITH __BreakBlock()
            HBBridgeCredentialPublishIntegrationTests( @nFailures, @nChecks, NIL, @nPreparedStatus )
        RECOVER
            M1Assert( .F., "NTFS prepared fixture completed", @nFailures, @nChecks )
        END SEQUENCE
        IF nFailures == 0 .AND. ( nPreparedStatus == 0 .OR. nPreparedStatus == 9 )
            OutStd( "NTFS_PREPARED_STATUS=" + hb_ntos( nPreparedStatus ) + hb_eol() )
        ELSEIF nFailures == 0
            M1Assert( .F., "NTFS prepared fixture returned an expected status", @nFailures, @nChecks )
        ENDIF
#endif
    ELSE
        IF PCount() != 1 .OR. !( Left( cMode, Len( cPrefix ) ) == cPrefix )
            ErrorLevel( 1 )
            RETURN
        ENDIF
        cCase := SubStr( cMode, Len( cPrefix ) + 1 )
        IF AScan( { "publish", "cancel", "redirect", "conflict" }, {| cAllowed | cAllowed == cCase } ) == 0
            ErrorLevel( 1 )
            RETURN
        ENDIF
#if defined( __PLATFORM__LINUX )
        BEGIN SEQUENCE WITH __BreakBlock()
            HBBridgeCredentialPublishIntegrationTests( @nFailures, @nChecks, cCase )
        RECOVER
            M1Assert( .F., "terminal update fixture completed", @nFailures, @nChecks )
        END SEQUENCE
#else
        OutStd( "CREDENTIAL_EDIT_UNSUPPORTED" + hb_eol() )
        ErrorLevel( 1 )
        RETURN
#endif
    ENDIF
    OutStd( "Protected SQL credential checks=" + hb_ntos( nChecks ) + "; failures=" + hb_ntos( nFailures ) + hb_eol() )
    ErrorLevel( iif( nFailures == 0, 0, 1 ) )
RETURN

PROCEDURE M1Assert( lOK, cMessage, nFailures, nChecks )
    nChecks++
    IF ! lOK
        nFailures++
    ENDIF
    OutStd( iif( lOK, "PASS: ", "FAIL: " ) + cMessage + hb_eol() )
RETURN
