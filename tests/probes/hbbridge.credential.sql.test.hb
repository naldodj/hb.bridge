/* Released to Public Domain. Focused protected SQL profile checks. */

REQUEST HB_CODEPAGE_UTF8EX

PROCEDURE HBBridgeCredentialSQLTest( cMode )

    LOCAL cCase, cPrefix := "--terminal-update-fixture="
    LOCAL cUpdatePrefix := "--credential-update-fixture=", cCreatePrefix := "--credential-create-fixture="
    LOCAL cResultPrefix

    LOCAL lCreate, lFixtureOK
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
    LOCAL lINIPath
    LOCAL nPreparedStatus := -1
#endif
    LOCAL nFailures := 0, nChecks := 0

    hb_cdpSelect( "UTF8EX" )
    IF PCount() == 0
        HBBridgeCredentialConfigTests( @nFailures, @nChecks )
        HBBridgeCredentialPublishIntegrationTests( @nFailures, @nChecks )
    ELSEIF PCount() == 1 .AND. ( Left( cMode, Len( cUpdatePrefix ) ) == cUpdatePrefix .OR. ;
        Left( cMode, Len( cCreatePrefix ) ) == cCreatePrefix )
        lCreate := Left( cMode, Len( cCreatePrefix ) ) == cCreatePrefix
        cCase := SubStr( cMode, Len( iif( lCreate, cCreatePrefix, cUpdatePrefix ) ) + 1 )
        cResultPrefix := iif( lCreate, "CREDENTIAL_CREATE_FIXTURE_", "CREDENTIAL_UPDATE_FIXTURE_" )
        IF !( cCase == "setup" .OR. cCase == "verify" .OR. cCase == "setup-windows" )
            ErrorLevel( 1 )
            RETURN
        ENDIF
        BEGIN SEQUENCE WITH __BreakBlock()
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
            lFixtureOK := HBBridgeCredentialCLIFixture( cCase, lCreate, @nPreparedStatus )
#else
            lFixtureOK := HBBridgeCredentialCLIFixture( cCase, lCreate )
#endif
        RECOVER
            lFixtureOK := .F.
        END SEQUENCE
        IF lFixtureOK
            OutStd( cResultPrefix + Upper( cCase ) + "_OK" + hb_eol() )
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
        ELSEIF nPreparedStatus == 9
            OutStd( cResultPrefix + "AUDIT_UNAVAILABLE" + hb_eol() )
            ErrorLevel( 9 )
            RETURN
#endif
        ENDIF
        ErrorLevel( iif( lFixtureOK, 0, 1 ) )
        RETURN
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
    ELSEIF PCount() == 1 .AND. ( cMode == "--ntfs-prepared-fixture" .OR. cMode == "--ntfs-ini-publication-fixture" )
        lINIPath := cMode == "--ntfs-ini-publication-fixture"
        cCase := iif( lINIPath, "NTFS_INI_PUBLICATION_STATUS=", "NTFS_PREPARED_STATUS=" )
        BEGIN SEQUENCE WITH __BreakBlock()
            HBBridgeCredentialPublishIntegrationTests( @nFailures, @nChecks, NIL, @nPreparedStatus, lINIPath )
        RECOVER
            M1Assert( .F., "NTFS prepared fixture completed", @nFailures, @nChecks )
        END SEQUENCE
        IF nFailures == 0 .AND. ( nPreparedStatus == 0 .OR. nPreparedStatus == 9 )
            OutStd( cCase + hb_ntos( nPreparedStatus ) + hb_eol() )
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
