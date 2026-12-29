/* Released to Public Domain. Prepare context-bound credential edits. */

/* Key-only resolution also works before a new SQL profile is complete. */
FUNCTION HBBridgeCredentialCreateKeyPath( cContents, cBase, cKeyId, hDefaults, cError )
    LOCAL cFailure, cPath
    LOCAL hFile, hKeys

    cError := "INVALID_CREDENTIAL_CREATE"
    BEGIN SEQUENCE WITH __BreakBlock()
        hFile := CredentialReadINI( cContents, hDefaults )
        IF ! HB_ISHASH( hFile ) .OR. ! hb_HHasKey( hFile, "credentialKeys" ) .OR. ;
            ! HB_ISSTRING( cBase ) .OR. Empty( cBase )
            Break( NIL )
        ENDIF
        hKeys := hFile[ "credentialKeys" ]
        IF ! hb_HHasKey( hKeys, cKeyId ) .OR. ;
            ! HB_ISHASH( HBBridgeCredentialBindProfiles( {=>}, {=>}, hKeys, cBase, @cFailure ) )
            Break( NIL )
        ENDIF
        cPath := HBBridgeAbsolutePath( hKeys[ cKeyId ][ "location" ], cBase )
        IF Empty( cPath )
            Break( NIL )
        ENDIF
        cError := ""
    RECOVER
        cPath := NIL
    END SEQUENCE
RETURN cPath

/* Enroll only an unprotected SQL login. A new ID must not repair a dangling
 * reference elsewhere or become shared with another profile. */
FUNCTION HBBridgeCredentialPlanCreate( cContents, cBase, cProfile, cCredential, cKeyId, cUser, cEnvelope, hDefaults, cError )
    LOCAL cFailure, cPlan, cUsername
    LOCAL hAfter, hBefore, hBound, hProfile, hRaw

    cError := "INVALID_CREDENTIAL_CREATE"
    BEGIN SEQUENCE WITH __BreakBlock()
        hBefore := CredentialReadINI( cContents, hDefaults )
        IF ! HB_ISHASH( hBefore ) .OR. ! hb_HHasKey( hBefore, "sqlProfiles" ) .OR. ;
            ! hb_HHasKey( hBefore[ "sqlProfiles" ], cProfile ) .OR. ! hb_HHasKey( hBefore, "credentialKeys" ) .OR. ;
            ! HB_ISSTRING( cBase ) .OR. Empty( cBase )
            Break( NIL )
        ENDIF
        IF ! hb_HHasKey( hBefore, "credentials" )
            hBefore[ "credentials" ] := {=>}
        ENDIF
        hProfile := hBefore[ "sqlProfiles" ][ cProfile ]
        cUsername := hb_HGetDef( hProfile, "username", "" )
        IF hb_HHasKey( hBefore[ "credentials" ], cCredential ) .OR. hb_HHasKey( hProfile, "credential" ) .OR. ;
            ( ! Empty( cUsername ) .AND. !( cUsername == cUser ) ) .OR. ;
            hb_BLeft( hb_HGetDef( hProfile, "password", "" ), 5 ) == "enc:v"
            Break( NIL )
        ENDIF
        FOR EACH hRaw IN hBefore[ "sqlProfiles" ]
            IF hb_HGetDef( hRaw, "credential", NIL ) == cCredential
                Break( NIL )
            ENDIF
        NEXT
        IF hb_HHasKey( hProfile, "username" )
            hb_HDel( hProfile, "username" )
        ENDIF
        IF hb_HHasKey( hProfile, "password" )
            hb_HDel( hProfile, "password" )
        ENDIF
        hProfile[ "credential" ] := cCredential
        hBefore[ "credentials" ][ cCredential ] := { "user" => cUser, "keyId" => cKeyId, "password" => cEnvelope }
        hBound := HBBridgeCredentialBindProfiles( hBefore[ "sqlProfiles" ], hBefore[ "credentials" ], ;
            hBefore[ "credentialKeys" ], cBase, @cFailure )
        IF ! HB_ISHASH( hBound ) .OR. ! HB_ISHASH( HBBridgeSQLProfiles( hBound, cBase, @cFailure ) )
            Break( NIL )
        ENDIF
        cPlan := HBBridgeCredentialInsertINI( cContents, cProfile, cCredential, cKeyId, cUser, cEnvelope )
        hAfter := CredentialReadINI( cPlan, hDefaults )
        IF ! HB_ISHASH( hAfter ) .OR. hb_Serialize( hBefore ) != hb_Serialize( hAfter )
            Break( NIL )
        ENDIF
        cError := ""
    RECOVER
        cPlan := NIL
    END SEQUENCE
RETURN cPlan

STATIC FUNCTION CredentialReadINI( cContents, hDefaults )
    LOCAL cBOM := Chr( 239 ) + Chr( 187 ) + Chr( 191 ), cFailure

    IF ! HB_ISSTRING( cContents ) .OR. ! HB_ISHASH( hDefaults )
        RETURN NIL
    ENDIF
    IF hb_BLeft( cContents, 3 ) == cBOM
        cContents := hb_BSubStr( cContents, 4 )
    ENDIF
RETURN HBBridgeConfigINI( cContents, hDefaults, @cFailure )

/* This preflight compares byte snapshots. Publication must recheck under its
 * own lock; this check alone cannot make a subsequent write atomic. */
FUNCTION HBBridgeCredentialPrepareCheckedUpdate( cExpected, cObserved, cBase, cProfile, cPassword, hDefaults, cError )
    LOCAL nLength

    cError := "INVALID_CREDENTIAL_UPDATE"
    IF ! HB_ISSTRING( cExpected ) .OR. ! HB_ISSTRING( cObserved )
        RETURN NIL
    ENDIF
    nLength := hb_BLen( cExpected )
    IF nLength != hb_BLen( cObserved ) .OR. ( nLength > 0 .AND. hb_BAt( cExpected, cObserved ) != 1 )
        cError := "CONFIG_CHANGED"
        RETURN NIL
    ENDIF
RETURN HBBridgeCredentialPrepareUpdate( cObserved, cBase, cProfile, cPassword, hDefaults, @cError )

FUNCTION HBBridgeCredentialPrepareUpdate( cContents, cBase, cProfile, cPassword, hDefaults, cError )
    LOCAL cExisting, cEnvelope, cFailure, cPlan, cVerified
    LOCAL hBound, hCredential, hFile, hNormalized, hProfile, hRaw
    LOCAL nReferences := 0

    cError := "INVALID_CREDENTIAL_UPDATE"
    IF ! HB_ISSTRING( cContents ) .OR. ! HB_ISSTRING( cBase ) .OR. Empty( cBase ) .OR. ;
        ! HB_ISSTRING( cProfile ) .OR. Empty( cProfile ) .OR. ! HB_ISSTRING( cPassword ) .OR. ;
        ! HB_ISHASH( hDefaults )
        RETURN NIL
    ENDIF
    BEGIN SEQUENCE WITH {| oError | Break( oError ) }
        hFile := CredentialReadINI( cContents, hDefaults )
        IF ! HB_ISHASH( hFile ) .OR. ! hb_HHasKey( hFile, "sqlProfiles" ) .OR. ;
            ! hb_HHasKey( hFile, "credentials" ) .OR. ! hb_HHasKey( hFile, "credentialKeys" )
            Break( NIL )
        ENDIF
        hBound := HBBridgeCredentialBindProfiles( hFile[ "sqlProfiles" ], hFile[ "credentials" ], ;
            hFile[ "credentialKeys" ], cBase, @cFailure )
        IF ! HB_ISHASH( hBound )
            Break( NIL )
        ENDIF
        hNormalized := HBBridgeSQLProfiles( hBound, cBase, @cFailure )
        IF ! HB_ISHASH( hNormalized ) .OR. ! hb_HHasKey( hNormalized, cProfile )
            Break( NIL )
        ENDIF
        hProfile := hNormalized[ cProfile ]
        IF ! HB_ISHASH( hProfile ) .OR. hb_HGetDef( hProfile, "driver", "" ) != "mssql" .OR. ;
            ! HBBridgeCredentialBoundValid( hb_HGetDef( hProfile, "credential", NIL ) )
            Break( NIL )
        ENDIF
        hCredential := hProfile[ "credential" ]
        /* One envelope is bound to one profile; do not invalidate other references. */
        FOR EACH hRaw IN hFile[ "sqlProfiles" ]
            IF HB_ISHASH( hRaw ) .AND. hb_HGetDef( hRaw, "credential", NIL ) == hCredential[ "id" ]
                nReferences++
            ENDIF
        NEXT
        IF nReferences != 1
            Break( NIL )
        ENDIF
        cExisting := HBBridgeCredentialDecrypt( hCredential[ "keyPath" ], cProfile, hCredential[ "id" ], ;
            hCredential[ "keyId" ], hCredential[ "user" ], hCredential[ "envelope" ], @cFailure )
        IF ! HB_ISSTRING( cExisting )
            Break( NIL )
        ENDIF
        cExisting := NIL
        cEnvelope := HBBridgeCredentialEncrypt( hCredential[ "keyPath" ], cProfile, hCredential[ "id" ], ;
            hCredential[ "keyId" ], hCredential[ "user" ], cPassword, @cFailure )
        IF ! HB_ISSTRING( cEnvelope )
            Break( NIL )
        ENDIF
        cVerified := HBBridgeCredentialDecrypt( hCredential[ "keyPath" ], cProfile, hCredential[ "id" ], ;
            hCredential[ "keyId" ], hCredential[ "user" ], cEnvelope, @cFailure )
        IF ! HB_ISSTRING( cVerified ) .OR. !( cVerified == cPassword )
            Break( NIL )
        ENDIF
        cVerified := NIL
        cPlan := HBBridgeCredentialPlanINI( cContents, hCredential[ "id" ], cEnvelope, hDefaults, @cFailure )
        IF ! HB_ISSTRING( cPlan )
            Break( NIL )
        ENDIF
        cError := ""
    RECOVER
        cPlan := NIL
    ALWAYS
        cExisting := NIL
        cVerified := NIL
    END SEQUENCE
RETURN cPlan
