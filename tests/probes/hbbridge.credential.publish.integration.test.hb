/* Released to Public Domain. Synthetic local publication integration only. */

#include "fileio.ch"

#define FIXTURE_PROFILE "mssql/example"
#define FIXTURE_ID      "fixture"
#define FIXTURE_KEY_ID  "primary"
#define FIXTURE_USER    "fixture_user"
#define FIXTURE_OLD     "synthetic old password"
#define FIXTURE_INPUT   ( "  synthetic-" + hb_UTF8Chr( 233 ) + "-replacement  " )

#ifdef HBBRIDGE_NTFS_PREPARED_TEST
PROCEDURE HBBridgeCredentialPublishIntegrationTests( nFailures, nChecks, cTerminalCase, nPreparedStatus )
#else
PROCEDURE HBBridgeCredentialPublishIntegrationTests( nFailures, nChecks, cTerminalCase )
#endif
    LOCAL cBase := hb_cwd(), cConfigPath, cEnvelope, cError, cINI, cKeyBytes, cKeyPath, cLockPath, cPlan
    LOCAL cProfile := FIXTURE_PROFILE, cNew := "synthetic replacement password"
#if defined( __PLATFORM__LINUX )
    LOCAL cOutcome, cObserved
#endif
    LOCAL hConfig
    LOCAL lConfigCreated := .F., lKeyCreated := .F., lLockOwned := .F., lPublished
    LOCAL nStatus := -1

    cKeyPath := HBBridgeAbsolutePath( "credential-publish-fixture.key", cBase )
    cConfigPath := HBBridgeAbsolutePath( "credential-publish-fixture.ini", cBase )
    cLockPath := cConfigPath + ".hbbridge.lock"
    BEGIN SEQUENCE WITH __BreakBlock()
        IF hb_FileExists( cKeyPath ) .OR. hb_FileExists( cConfigPath ) .OR. hb_FileExists( cLockPath )
            M1Assert( .F., "publication fixture paths are unused", @nFailures, @nChecks )
            Break( NIL )
        ENDIF
        lKeyCreated := HBBridgeCredentialCreateKey( cKeyPath, @cError )
        IF ! lKeyCreated
            M1Assert( .F., "publication fixture key is created", @nFailures, @nChecks )
            Break( NIL )
        ENDIF
        cKeyBytes := hb_MemoRead( cKeyPath )
        cEnvelope := HBBridgeCredentialEncrypt( cKeyPath, cProfile, FIXTURE_ID, FIXTURE_KEY_ID, ;
            FIXTURE_USER, FIXTURE_OLD, @cError )
        IF ! HB_ISSTRING( cEnvelope )
            M1Assert( .F., "publication fixture envelope is created", @nFailures, @nChecks )
            Break( NIL )
        ENDIF
        cINI := FixtureINI( "credential-publish-fixture.key", cEnvelope )
        lConfigCreated := .T.
        IF ! hb_MemoWrit( cConfigPath, cINI )
            M1Assert( .F., "publication fixture INI is written", @nFailures, @nChecks )
            Break( NIL )
        ENDIF
        hConfig := HBBridgeConfig( { "-config=" + cConfigPath }, @cError )
        IF ! HB_ISHASH( hConfig )
            M1Assert( .F., "publication fixture INI is parsed", @nFailures, @nChecks )
            Break( NIL )
        ENDIF
        lLockOwned := .T.
        IF HB_ISSTRING( cTerminalCase )
#if defined( __PLATFORM__LINUX )
            cNew := FIXTURE_INPUT
            cOutcome := TerminalFixtureUpdate( cConfigPath, cBase, cProfile, hConfig )
            M1Assert( cOutcome == cTerminalCase, "terminal update outcome", @nFailures, @nChecks )
            cObserved := hb_MemoRead( cConfigPath )
            DO CASE
            CASE cTerminalCase == "publish"
                M1Assert( PublishedMatches( cConfigPath, cProfile, cNew ) .AND. ;
                    hb_BAt( cNew, cObserved ) == 0, "saved credential reopens with terminal input", @nFailures, @nChecks )
            CASE cTerminalCase == "conflict"
                M1Assert( cObserved == cINI + "# synthetic concurrent edit" + hb_eol(), ;
                    "concurrent edit survives the terminal session", @nFailures, @nChecks )
            OTHERWISE
                M1Assert( cObserved == cINI, "input refusal preserves the original INI", @nFailures, @nChecks )
            ENDCASE
#endif
        ELSE
            cPlan := HBBridgeCredentialPrepareCheckedUpdate( cINI, hb_MemoRead( cConfigPath ), cBase, ;
                cProfile, cNew, hConfig, @cError )
            IF ! HB_ISSTRING( cPlan ) .OR. cError != ""
                M1Assert( .F., "authenticated publication update is prepared", @nFailures, @nChecks )
                Break( NIL )
            ENDIF
            M1Assert( hb_BAt( cNew, cPlan ) == 0 .AND. hb_BAt( "# synthetic fixture; retain this line", cPlan ) > 0, ;
                "prepared INI retains unrelated content and excludes plaintext", @nFailures, @nChecks )
            lPublished := HBBridgeCredentialPublish( cConfigPath, cINI, cPlan, @nStatus )
#if defined( __PLATFORM__LINUX )
            M1Assert( lPublished .AND. nStatus == 0 .AND. hb_MemoRead( cConfigPath ) == cPlan, ;
                "candidate publishes the prepared INI", @nFailures, @nChecks )
            IF lPublished .AND. nStatus == 0
                M1Assert( PublishedMatches( cConfigPath, cProfile, cNew ), ;
                    "published profile decrypts to the replacement", @nFailures, @nChecks )
                M1Assert( ! HBBridgeCredentialPublish( cConfigPath, cINI, cPlan, @nStatus ) .AND. ;
                    nStatus == 4 .AND. hb_MemoRead( cConfigPath ) == cPlan, ;
                    "stale publication preserves the updated INI", @nFailures, @nChecks )
            ENDIF
#else
            M1Assert( ! lPublished .AND. nStatus == 2 .AND. hb_MemoRead( cConfigPath ) == cINI, ;
                "unsupported publisher preserves the original INI", @nFailures, @nChecks )
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
            IF PCount() == 4
                nPreparedStatus := TestNTFSPrepared( cBase, cINI, cPlan, cProfile, cNew, hConfig, @nFailures, @nChecks )
            ENDIF
#endif
#endif
        ENDIF
        M1Assert( hb_MemoRead( cKeyPath ) == cKeyBytes, "publication preserves the private key", @nFailures, @nChecks )
    ALWAYS
        IF lConfigCreated .AND. hb_FileExists( cConfigPath )
            FErase( cConfigPath )
        ENDIF
        IF lKeyCreated .AND. hb_FileExists( cKeyPath )
            FErase( cKeyPath )
        ENDIF
        /* The unique test directory has no other participants or waiters. */
        IF lLockOwned .AND. hb_FileExists( cLockPath )
            FErase( cLockPath )
        ENDIF
    END SEQUENCE
RETURN

STATIC FUNCTION FixtureINI( cKeyFile, cEnvelope )
    LOCAL cEOL := hb_eol()

RETURN "# synthetic fixture; retain this line" + cEOL + ;
    "[SQL/" + FIXTURE_PROFILE + "]" + cEOL + "Driver=mssql" + cEOL + ;
    "Authentication=sql" + cEOL + "DSN=__HBBridgeMissingDSN__" + cEOL + ;
    "Credential=" + FIXTURE_ID + cEOL + "[Credential/" + FIXTURE_ID + "]" + cEOL + ;
    "User=" + FIXTURE_USER + cEOL + "KeyId=" + FIXTURE_KEY_ID + cEOL + "Password=" + cEnvelope + cEOL + ;
    "[Key/" + FIXTURE_KEY_ID + "]" + cEOL + "Provider=file" + cEOL + "Location=" + cKeyFile + cEOL

/* The acceptance driver owns the private directory across both invocations. */
FUNCTION HBBridgeCredentialUpdateFixture( cAction )
    LOCAL cBase := hb_cwd(), cKeyFile := "credential-update-cli.key"
    LOCAL cConfigPath := HBBridgeAbsolutePath( "credential-update-cli.ini", cBase )
    LOCAL cKeyPath := HBBridgeAbsolutePath( cKeyFile, cBase ), cEnvelope, cError, cINI

    LOCAL lClosed, lIniCreated := .F., lKeyCreated := .F., lOK := .F., lWritten

    LOCAL nFile

    IF cAction == "verify"
        IF ! PublishedMatches( cConfigPath, FIXTURE_PROFILE, FIXTURE_INPUT, @cEnvelope )
            RETURN .F.
        ENDIF
        RETURN hb_MemoRead( cConfigPath ) == FixtureINI( cKeyFile, cEnvelope )
    ENDIF
    IF !( cAction == "setup" ) .OR. hb_FileExists( cConfigPath + ".hbbridge.lock" )
        RETURN .F.
    ENDIF
    BEGIN SEQUENCE WITH __BreakBlock()
        lKeyCreated := HBBridgeCredentialCreateKey( cKeyPath, @cError )
        IF ! lKeyCreated
            Break( NIL )
        ENDIF
        cEnvelope := HBBridgeCredentialEncrypt( cKeyPath, FIXTURE_PROFILE, FIXTURE_ID, FIXTURE_KEY_ID, ;
            FIXTURE_USER, FIXTURE_OLD, @cError )
        IF ! HB_ISSTRING( cEnvelope )
            Break( NIL )
        ENDIF
        cINI := FixtureINI( cKeyFile, cEnvelope )
        nFile := hb_FCreate( cConfigPath, HB_FA_RUSR + HB_FA_WUSR, FO_EXCL + FO_EXCLUSIVE )
        IF nFile == F_ERROR
            Break( NIL )
        ENDIF
        lIniCreated := .T.
        BEGIN SEQUENCE
            lWritten := FWrite( nFile, cINI ) == hb_BLen( cINI )
        ALWAYS
            lClosed := FClose( nFile )
        END SEQUENCE
        IF ! lWritten .OR. ! lClosed
            Break( NIL )
        ENDIF
        lOK := PublishedMatches( cConfigPath, FIXTURE_PROFILE, FIXTURE_OLD )
    ALWAYS
        IF ! lOK .AND. lIniCreated
            FErase( cConfigPath )
        ENDIF
        IF ! lOK .AND. lKeyCreated
            FErase( cKeyPath )
        ENDIF
    END SEQUENCE
RETURN lOK

#ifdef HBBRIDGE_NTFS_PREPARED_TEST
STATIC FUNCTION TestNTFSPrepared( cBase, cINI, cPlan, cProfile, cNew, hConfig, nFailures, nChecks )
    LOCAL cError, cObserved, cStage
    LOCAL cTarget := HBBridgeAbsolutePath( "hbbridge-ntfs-prepared.ini", cBase )
    LOCAL lCreated := .F.
    LOCAL nCode, nStatus := -1

    IF hb_FileExists( cTarget ) .OR. hb_FileExists( cTarget + ".stage" )
        M1Assert( .F., "NTFS fixture paths are unused", @nFailures, @nChecks )
        RETURN nStatus
    ENDIF
    BEGIN SEQUENCE WITH __BreakBlock()
        nStatus := HBBridgeCredentialAuditFixture( cTarget, @cStage, @nCode, .T., cINI, cPlan, @lCreated )
        DO CASE
        CASE nStatus == 0
            M1Assert( lCreated .AND. cStage == "complete", ;
                "NTFS replacement preserves the descriptor and the original open reader", @nFailures, @nChecks )
            cObserved := hb_MemoRead( cTarget )
            M1Assert( cObserved == cPlan .AND. PublishedMatches( cTarget, cProfile, cNew ), ;
                "reopened NTFS INI matches the prepared bytes and decrypts to the new password", @nFailures, @nChecks )
            M1Assert( HBBridgeCredentialPrepareCheckedUpdate( cINI, cObserved, cBase, cProfile, cNew, hConfig, ;
                @cError ) == NIL .AND. cError == "CONFIG_CHANGED" .AND. hb_MemoRead( cTarget ) == cPlan, ;
                "stale preparation preserves the published NTFS INI", @nFailures, @nChecks )
        CASE nStatus == 9
            M1Assert( ! lCreated .AND. cStage == "token.enablePrivilege" .AND. nCode == 1300 .AND. ;
                ! hb_FileExists( cTarget ), "missing audit privilege refuses before creating the NTFS INI", ;
                @nFailures, @nChecks )
        OTHERWISE
            M1Assert( .F., "NTFS replacement failed at " + cStage + " (Win32 " + hb_ntos( nCode ) + ")", ;
                @nFailures, @nChecks )
        ENDCASE
        M1Assert( ! hb_FileExists( cTarget + ".stage" ), "NTFS fixture leaves no stage", @nFailures, @nChecks )
    ALWAYS
        IF lCreated
            M1Assert( FErase( cTarget ) == 0, "NTFS fixture removes its INI", @nFailures, @nChecks )
        ENDIF
    END SEQUENCE
RETURN nStatus
#endif

STATIC FUNCTION PublishedMatches( cConfigPath, cProfile, cExpected, cEnvelope )
    LOCAL cError
    LOCAL hProfile, hPublished := HBBridgeConfig( { "-config=" + cConfigPath }, @cError )

    IF ! HB_ISHASH( hPublished )
        RETURN .F.
    ENDIF
    hProfile := hb_HGetDef( hPublished[ "sqlProfiles" ], cProfile, NIL )
    IF ! HB_ISHASH( hProfile ) .OR. ! HBBridgeCredentialBoundValid( hb_HGetDef( hProfile, "credential", NIL ) )
        RETURN .F.
    ENDIF
    hProfile := hProfile[ "credential" ]
    cEnvelope := hProfile[ "envelope" ]
RETURN HBBridgeCredentialDecrypt( hProfile[ "keyPath" ], cProfile, hProfile[ "id" ], hProfile[ "keyId" ], ;
    hProfile[ "user" ], cEnvelope, @cError ) == cExpected

#if defined( __PLATFORM__LINUX )
STATIC FUNCTION TerminalFixtureUpdate( cConfigPath, cBase, cProfile, hConfig )
    LOCAL cError, cExpected, cObserved, cPassword, cPlan
    LOCAL nStatus := -1

    cExpected := HBBridgeCredentialSnapshot( cConfigPath, @nStatus )
    IF ! HB_ISSTRING( cExpected ) .OR. nStatus != 0
        RETURN "snapshot-failed"
    ENDIF
    cPassword := HBBridgeCredentialReadSecret( @nStatus )
    IF ! HB_ISSTRING( cPassword )
        IF nStatus == 1
            RETURN "redirect"
        ELSEIF nStatus == 4
            RETURN "cancel"
        ENDIF
        RETURN "input-failed"
    ENDIF
    cObserved := HBBridgeCredentialSnapshot( cConfigPath, @nStatus )
    IF ! HB_ISSTRING( cObserved ) .OR. nStatus != 0
        cPassword := NIL
        RETURN "snapshot-failed"
    ENDIF
    cPlan := HBBridgeCredentialPrepareCheckedUpdate( cExpected, cObserved, cBase, cProfile, cPassword, hConfig, @cError )
    cPassword := NIL
    IF ! HB_ISSTRING( cPlan )
        RETURN iif( cError == "CONFIG_CHANGED", "conflict", "prepare-failed" )
    ENDIF
    IF HBBridgeCredentialPublish( cConfigPath, cExpected, cPlan, @nStatus )
        RETURN "publish"
    ENDIF
    IF nStatus == 4
        RETURN "conflict"
    ELSEIF nStatus == 8
        RETURN "published-not-durable"
    ENDIF
RETURN "publication-failed"
#endif
