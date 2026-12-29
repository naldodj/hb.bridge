/* Released to Public Domain. Synthetic local publication integration only. */

#include "fileio.ch"

#define FIXTURE_PROFILE "mssql/example"
#define FIXTURE_ID      "fixture"
#define FIXTURE_KEY_ID  "primary"
#define FIXTURE_USER    "fixture_user"
#define FIXTURE_OLD     "synthetic old password"
#define FIXTURE_INPUT   ( "  synthetic-" + hb_UTF8Chr( 233 ) + "-replacement  " )
#define CREATE_PROFILE  "MSSQL/Example"
#define CREATE_ID       "example-reader"
#define CREATE_USER     "synthetic.reader"
#define CREATE_INPUT    ( "  synthetic-" + hb_UTF8Chr( 233 ) + "-new-password  " )

#ifdef HBBRIDGE_NTFS_PREPARED_TEST
PROCEDURE HBBridgeCredentialPublishIntegrationTests( nFailures, nChecks, cTerminalCase, nPreparedStatus, lINIPath )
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
            IF PCount() == 5
                nPreparedStatus := TestNTFSPrepared( cBase, cConfigPath, cINI, cPlan, cProfile, cNew, ;
                    lINIPath, @nFailures, @nChecks )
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

STATIC FUNCTION CreateFixtureINI( cKeyFile )
    LOCAL cEOL := Chr( 13 ) + Chr( 10 )

RETURN hb_UTF8Chr( 65279 ) + "# synthetic fixture; retain this line" + cEOL + ;
    "[SQL/" + CREATE_PROFILE + "]" + cEOL + "Driver=mssql" + cEOL + ;
    "Authentication=sql" + cEOL + "DSN=__HBBridgeMissingDSN__" + cEOL + ;
    "Username=" + CREATE_USER + cEOL + "Password=synthetic-old-password" + cEOL + ;
    "[Key/" + FIXTURE_KEY_ID + "]" + cEOL + "Provider=file" + cEOL + "Location=" + cKeyFile + cEOL

/* The acceptance driver owns the private directory across both invocations. */
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
FUNCTION HBBridgeCredentialCLIFixture( cAction, lCreate, nNtfsStatus )
#else
FUNCTION HBBridgeCredentialCLIFixture( cAction, lCreate )
#endif
    LOCAL cBase := hb_cwd(), cKeyFile := iif( lCreate, "credential-create cl" + hb_UTF8Chr( 233 ) + ".key", ;
        "credential-update-cli.key" )
    LOCAL cConfigPath := HBBridgeAbsolutePath( iif( lCreate, "credential-create-cli.ini", "credential-update-cli.ini" ), cBase )
    LOCAL cKeyPath := HBBridgeAbsolutePath( cKeyFile, cBase ), cEnvelope, cError, cINI
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
    LOCAL cSeedPath := HBBridgeAbsolutePath( "hbbridge-ntfs-publication.ini", cBase )
    LOCAL cStage
#endif

    LOCAL hCredential

    LOCAL lClosed, lIniCreated := .F., lKeyCreated := .F., lOK := .F., lWritten
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
    LOCAL lProtectedINI := cAction == "setup-windows"
    LOCAL lSeedCreated := .F.
#else
    LOCAL lProtectedINI := .F.
#endif

    LOCAL nFile
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
    LOCAL nWin32
#endif
    IF cAction == "verify"
        IF lCreate
            RETURN CreatedMatches( cConfigPath, cKeyPath )
        ENDIF
        IF ! PublishedMatches( cConfigPath, FIXTURE_PROFILE, FIXTURE_INPUT, @hCredential )
            RETURN .F.
        ENDIF
        RETURN hb_MemoRead( cConfigPath ) == FixtureINI( cKeyFile, hCredential[ "envelope" ] )
    ENDIF
    IF ( cAction != "setup" .AND. ! lProtectedINI ) .OR. hb_FileExists( cConfigPath ) .OR. ;
        hb_FileExists( cConfigPath + ".hbbridge.lock" )
        RETURN .F.
    ENDIF
    BEGIN SEQUENCE WITH __BreakBlock()
        lKeyCreated := HBBridgeCredentialCreateKey( cKeyPath, @cError )
        IF ! lKeyCreated
            Break( NIL )
        ENDIF
        IF lCreate
            cINI := CreateFixtureINI( cKeyFile )
        ELSE
            cEnvelope := HBBridgeCredentialEncrypt( cKeyPath, FIXTURE_PROFILE, FIXTURE_ID, FIXTURE_KEY_ID, ;
                FIXTURE_USER, FIXTURE_OLD, @cError )
            IF ! HB_ISSTRING( cEnvelope )
                Break( NIL )
            ENDIF
            cINI := FixtureINI( cKeyFile, cEnvelope )
        ENDIF
        IF lProtectedINI
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
            nNtfsStatus := HBBridgeCredentialNTFSINISeed( cSeedPath, cINI, @lSeedCreated, @cStage, @nWin32 )
            IF nNtfsStatus != 0 .OR. ! lSeedCreated .OR. FRename( cSeedPath, cConfigPath ) != 0
                Break( NIL )
            ENDIF
            lSeedCreated := .F.
            lIniCreated := .T.
#endif
        ELSE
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
        ENDIF
        IF lCreate
            lOK := hb_MemoRead( cConfigPath ) == cINI .AND. HB_ISHASH( HBBridgeConfig( { "-config=" + cConfigPath }, @cError ) )
        ELSE
            lOK := PublishedMatches( cConfigPath, FIXTURE_PROFILE, FIXTURE_OLD )
        ENDIF
    ALWAYS
#ifdef HBBRIDGE_NTFS_PREPARED_TEST
        IF lSeedCreated
            FErase( cSeedPath )
        ENDIF
#endif
        IF ! lOK .AND. lIniCreated
            FErase( cConfigPath )
        ENDIF
        IF ! lOK .AND. lKeyCreated
            FErase( cKeyPath )
        ENDIF
    END SEQUENCE
RETURN lOK

#ifdef HBBRIDGE_NTFS_PREPARED_TEST
STATIC FUNCTION TestNTFSPrepared( cBase, cConfigPath, cINI, cCandidate, cProfile, cNew, lINIPath, nFailures, nChecks )
    LOCAL cName := iif( lINIPath, "hbbridge-ntfs-publication.ini", "hbbridge-ntfs-snapshot.ini" )
    LOCAL cSeedPath := HBBridgeAbsolutePath( cName, cBase ), cCreatedPath := cSeedPath
    LOCAL cTarget := iif( lINIPath, HBBridgeAbsolutePath( "protected-settings.ini", cBase ), cSeedPath )
    LOCAL cLockPath := cTarget + ".hbbridge.lock", cStagePath := cTarget + ".stage"
    LOCAL cError, cExpected, cObserved, cPlan, cStage
    LOCAL hConfig
    LOCAL lCreated := .F.
    LOCAL nCode, nLock, nSeedStatus := -1, nStatus

    IF hb_FileExists( cSeedPath ) .OR. hb_FileExists( cTarget ) .OR. hb_FileExists( cStagePath ) .OR. ;
        hb_FileExists( cLockPath )
        M1Assert( .F., "NTFS fixture paths are unused", @nFailures, @nChecks )
        RETURN nSeedStatus
    ENDIF
    BEGIN SEQUENCE WITH __BreakBlock()
        IF lINIPath
            TestNTFSINIArguments( cTarget, cConfigPath, cINI, cCandidate, @nFailures, @nChecks )
            nSeedStatus := HBBridgeCredentialNTFSINISeed( cSeedPath, cINI, @lCreated, @cStage, @nCode )
        ELSE
            nSeedStatus := HBBridgeCredentialNTFSSeed( cTarget, cINI, @lCreated, @cStage, @nCode )
        ENDIF
        IF nSeedStatus == 9
            M1Assert( ! lCreated .AND. cStage == "token.enablePrivilege" .AND. nCode == 1300 .AND. ;
                ! hb_FileExists( cSeedPath ) .AND. ! hb_FileExists( cTarget ) .AND. ;
                ! hb_FileExists( cLockPath ) .AND. ! hb_FileExists( cStagePath ), ;
                "missing audit privilege prevents fixture creation", @nFailures, @nChecks )
            nStatus := PublishNTFSFixture( lINIPath, cTarget, cINI, cCandidate, @cStage, @nCode )
            M1Assert( nStatus == 9 .AND. cStage == "token.enablePrivilege" .AND. nCode == 1300 .AND. ;
                ! hb_FileExists( cTarget ) .AND. ! hb_FileExists( cLockPath ) .AND. ! hb_FileExists( cStagePath ), ;
                "missing audit privilege refuses publication before creating any NTFS artifacts", ;
                @nFailures, @nChecks )
        ELSEIF nSeedStatus != 0 .OR. ! lCreated
            M1Assert( .F., "NTFS fixture creation failed at " + cStage + " (Win32 " + hb_ntos( nCode ) + ")", ;
                @nFailures, @nChecks )
            Break( NIL )
        ELSE
            IF lINIPath
                IF FRename( cSeedPath, cTarget ) != 0
                    M1Assert( .F., "NTFS fixture renames its seed to an ordinary INI", @nFailures, @nChecks )
                    Break( NIL )
                ENDIF
                cCreatedPath := cTarget
                nStatus := HBBridgeCredentialNTFSINIPublish( cConfigPath, cINI, cCandidate, @cStage, @nCode )
                M1Assert( nStatus == 3 .AND. cStage == "publish.protectedACLs" .AND. ;
                    hb_MemoRead( cConfigPath ) == cINI .AND. ! hb_FileExists( cConfigPath + ".hbbridge.lock" ) .AND. ;
                    ! hb_FileExists( cConfigPath + ".stage" ), ;
                    "default source security refuses publication before creating the sidecar", @nFailures, @nChecks )
                TestNTFSINIObstruction( cTarget, cLockPath, cINI, cCandidate, 3, "publish.lockMarker", ;
                    @nFailures, @nChecks )
            ENDIF
            cExpected := SnapshotNTFSFixture( lINIPath, cTarget, @nStatus, @cStage, @nCode )
            IF nStatus != 0 .OR. !( cExpected == cINI )
                M1Assert( .F., "NTFS snapshot returns the seeded INI bytes", @nFailures, @nChecks )
                Break( NIL )
            ENDIF
            hConfig := HBBridgeConfig( { "-config=" + cTarget }, @cError )
            cPlan := HBBridgeCredentialPrepareCheckedUpdate( cExpected, cINI, cBase, cProfile, cNew, hConfig, @cError )
            IF ! HB_ISSTRING( cPlan ) .OR. cError != ""
                M1Assert( .F., "NTFS snapshot authenticates and prepares the replacement", @nFailures, @nChecks )
                Break( NIL )
            ENDIF
            nStatus := PublishNTFSFixture( lINIPath, cTarget, cExpected, cPlan, @cStage, @nCode )
            IF nStatus != 0 .OR. !( cStage == "complete" )
                M1Assert( .F., "NTFS publication failed at " + cStage + " (Win32 " + hb_ntos( nCode ) + ")", ;
                    @nFailures, @nChecks )
                Break( NIL )
            ENDIF
            cObserved := SnapshotNTFSFixture( lINIPath, cTarget, @nStatus, @cStage, @nCode )
            M1Assert( nStatus == 0 .AND. cObserved == cPlan .AND. hb_BAt( cNew, cPlan ) == 0 .AND. ;
                PublishedMatches( cTarget, cProfile, cNew ), ;
                "reopened NTFS INI matches the prepared bytes and decrypts to the new password", @nFailures, @nChecks )
            nLock := FOpen( cLockPath, FO_READWRITE + FO_EXCLUSIVE )
            IF nLock == F_ERROR
                M1Assert( .F., "NTFS fixture acquires the existing sidecar exclusively", @nFailures, @nChecks )
                Break( NIL )
            ENDIF
            BEGIN SEQUENCE
                nStatus := PublishNTFSFixture( lINIPath, cTarget, cPlan, cINI, @cStage, @nCode )
                M1Assert( nStatus == 5 .AND. hb_MemoRead( cTarget ) == cPlan .AND. ! hb_FileExists( cStagePath ), ;
                    "busy NTFS sidecar refuses a current update and preserves the published INI", @nFailures, @nChecks )
            ALWAYS
                M1Assert( FClose( nLock ), "NTFS fixture releases the exclusive sidecar", @nFailures, @nChecks )
            END SEQUENCE
            nStatus := PublishNTFSFixture( lINIPath, cTarget, cExpected, cINI, @cStage, @nCode )
            M1Assert( nStatus == 4 .AND. cStage == "publish.expectedBytes" .AND. hb_MemoRead( cTarget ) == cPlan, ;
                "stale NTFS publication preserves the authenticated replacement", @nFailures, @nChecks )
            IF lINIPath
                TestNTFSINIObstruction( cTarget, cStagePath, cPlan, cINI, 6, "replace.createStage", ;
                    @nFailures, @nChecks )
            ENDIF
        ENDIF
    ALWAYS
        M1Assert( ! hb_FileExists( cStagePath ), "NTFS publication leaves no stage", @nFailures, @nChecks )
        /* The unique test directory has no other participants or waiters. */
        IF hb_FileExists( cLockPath )
            M1Assert( FErase( cLockPath ) == 0, "NTFS fixture removes its sidecar", @nFailures, @nChecks )
        ENDIF
        IF lCreated
            M1Assert( FErase( cCreatedPath ) == 0, "NTFS fixture removes its INI", @nFailures, @nChecks )
        ENDIF
    END SEQUENCE
RETURN nSeedStatus

STATIC FUNCTION PublishNTFSFixture( lINIPath, cPath, cExpected, cCandidate, cStage, nCode )
    IF lINIPath
        RETURN HBBridgeCredentialNTFSINIPublish( cPath, cExpected, cCandidate, @cStage, @nCode )
    ENDIF
RETURN HBBridgeCredentialNTFSPublish( cPath, cExpected, cCandidate, @cStage, @nCode )

STATIC FUNCTION SnapshotNTFSFixture( lINIPath, cPath, nStatus, cStage, nCode )
    IF lINIPath
        RETURN HBBridgeCredentialNTFSINISnapshot( cPath, @nStatus, @cStage, @nCode )
    ENDIF
RETURN HBBridgeCredentialNTFSSnapshot( cPath, @nStatus, @cStage, @nCode )

STATIC PROCEDURE TestNTFSINIArguments( cTarget, cConfigPath, cINI, cCandidate, nFailures, nChecks )
    LOCAL aInvalidPaths := { "hbbridge-ntfs-publication.ini", cTarget + ".txt", cTarget + ":synthetic.ini", ;
        cTarget + Chr( 0 ) + ".ini" }
    LOCAL cPath, cStage
    LOCAL lCreated := .F.
    LOCAL nCode, nStatus

    FOR EACH cPath IN aInvalidPaths
        nStatus := HBBridgeCredentialNTFSINIPublish( cPath, cINI, cCandidate, @cStage, @nCode )
        M1Assert( nStatus == 1 .AND. cStage == "publish.arguments", ;
            "invalid INI publication path fails before privilege acquisition", @nFailures, @nChecks )
    NEXT
    nStatus := HBBridgeCredentialNTFSINISeed( cConfigPath, cINI, @lCreated, @cStage, @nCode )
    M1Assert( nStatus == 1 .AND. ! lCreated .AND. cStage == "fixture.arguments" .AND. ;
        hb_MemoRead( cConfigPath ) == cINI, "seed refuses an ordinary non-fixture basename", @nFailures, @nChecks )
RETURN

STATIC PROCEDURE TestNTFSINIObstruction( cTarget, cObstruction, cExpected, cCandidate, nRefusal, cRefusalStage, ;
    nFailures, nChecks )
    LOCAL cMarker := "preexisting synthetic file", cStage
    LOCAL lClosed, lWritten
    LOCAL nCode, nFile, nStatus

    nFile := hb_FCreate( cObstruction, HB_FA_RUSR + HB_FA_WUSR, FO_EXCL + FO_EXCLUSIVE )
    IF nFile == F_ERROR
        M1Assert( .F., "NTFS fixture creates its obstruction exclusively", @nFailures, @nChecks )
        RETURN
    ENDIF
    BEGIN SEQUENCE
        BEGIN SEQUENCE
            lWritten := FWrite( nFile, cMarker ) == hb_BLen( cMarker )
        ALWAYS
            lClosed := FClose( nFile )
        END SEQUENCE
        IF lWritten .AND. lClosed
            nStatus := HBBridgeCredentialNTFSINIPublish( cTarget, cExpected, cCandidate, @cStage, @nCode )
            M1Assert( nStatus == nRefusal .AND. cStage == cRefusalStage .AND. ;
                hb_MemoRead( cTarget ) == cExpected .AND. hb_MemoRead( cObstruction ) == cMarker, ;
                "NTFS refusal at " + cRefusalStage + " preserves both files", @nFailures, @nChecks )
        ELSE
            M1Assert( .F., "NTFS fixture writes and closes its obstruction", @nFailures, @nChecks )
        ENDIF
    ALWAYS
        M1Assert( FErase( cObstruction ) == 0, "NTFS fixture removes its obstruction", @nFailures, @nChecks )
    END SEQUENCE
RETURN
#endif

STATIC FUNCTION CreatedMatches( cConfigPath, cKeyPath )
    LOCAL aContext := { CREATE_PROFILE, CREATE_ID, FIXTURE_KEY_ID, CREATE_USER }
    LOCAL cError, cField
    LOCAL hCredential
    LOCAL nField, nFields := Len( aContext )

    IF ! PublishedMatches( cConfigPath, CREATE_PROFILE, CREATE_INPUT, @hCredential ) .OR. ;
        !( hCredential[ "keyPath" ] == cKeyPath ) .OR. !( hCredential[ "id" ] == CREATE_ID ) .OR. ;
        !( hCredential[ "keyId" ] == FIXTURE_KEY_ID ) .OR. !( hCredential[ "user" ] == CREATE_USER )
        RETURN .F.
    ENDIF
    /* Each authenticated field must independently bind the same envelope. */
    FOR nField := 1 TO nFields
        cField := aContext[ nField ]
        aContext[ nField ] := cField + "-other"
        IF HBBridgeCredentialDecrypt( cKeyPath, aContext[ 1 ], aContext[ 2 ], aContext[ 3 ], aContext[ 4 ], ;
            hCredential[ "envelope" ], @cError ) != NIL .OR. !( cError == "AUTHENTICATION_FAILED" )
            RETURN .F.
        ENDIF
        aContext[ nField ] := cField
    NEXT
RETURN .T.

STATIC FUNCTION PublishedMatches( cConfigPath, cProfile, cExpected, hCredential )
    LOCAL cError
    LOCAL hProfile, hPublished := HBBridgeConfig( { "-config=" + cConfigPath }, @cError )

    IF ! HB_ISHASH( hPublished )
        RETURN .F.
    ENDIF
    hProfile := hb_HGetDef( hPublished[ "sqlProfiles" ], cProfile, NIL )
    IF ! HB_ISHASH( hProfile ) .OR. ! HBBridgeCredentialBoundValid( hb_HGetDef( hProfile, "credential", NIL ) )
        RETURN .F.
    ENDIF
    hCredential := hProfile[ "credential" ]
RETURN HBBridgeCredentialDecrypt( hCredential[ "keyPath" ], cProfile, hCredential[ "id" ], hCredential[ "keyId" ], ;
    hCredential[ "user" ], hCredential[ "envelope" ], @cError ) == cExpected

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
