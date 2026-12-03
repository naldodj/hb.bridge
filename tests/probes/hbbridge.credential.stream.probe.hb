/* Released to Public Domain. Synthetic Windows credential file probes. */
#include "fileio.ch"

PROCEDURE HBBridgeCredentialStreamProbeMain( cPathHex, cMode, cOtherSDDL, cFlag )
    LOCAL cStage
    LOCAL nCode, nStatus

    IF cPathHex == "--snapshot" .OR. cPathHex == "--snapshot-ini"
        SnapshotProbe( cMode, cOtherSDDL, cPathHex == "--snapshot-ini" )
    ELSEIF cMode == "descriptor-fixture"
        OutStd( HBBridgeCredentialDescriptorFixture( cPathHex, cOtherSDDL, Val( cFlag ) ) + hb_eol() )
    ELSEIF cMode == "audit-fixture" .OR. cMode == "audit-replace-fixture"
        nStatus := HBBridgeCredentialAuditFixture( hb_HexToStr( cPathHex ), @cStage, @nCode, cMode == "audit-replace-fixture" )
        OutStd( "AUDIT_STATUS=" + hb_ntos( nStatus ) + hb_eol() )
        IF nStatus != 0
            OutErr( "AUDIT_STAGE=" + cStage + " WIN32=" + hb_ntos( nCode ) + hb_eol() )
        ENDIF
    ELSEIF cMode == "metadata"
        OutStd( "METADATA_STATUS=" + hb_ntos( HBBridgeCredentialMetadataProbe( hb_HexToStr( cPathHex ) ) ) + hb_eol() )
    ELSEIF cMode == "sacl"
        OutStd( "SACL_STATUS=" + hb_ntos( HBBridgeCredentialSACLProbe( hb_HexToStr( cPathHex ) ) ) + hb_eol() )
    ELSE
        OutStd( "STREAM_STATUS=" + hb_ntos( HBBridgeCredentialStreamProbe( hb_HexToStr( cPathHex ) ) ) + hb_eol() )
    ENDIF
RETURN

STATIC PROCEDURE SnapshotProbe( cPathHex, cExpectedPath, lAdmission )
    LOCAL cExpected, cPath, cSnapshot, cStage
    LOCAL nBytes := -1, nHandle, nMatch := -1, nStatus, nWin32

    cPath := hb_HexToStr( hb_DefaultValue( cPathHex, "" ) )
    IF lAdmission
        cSnapshot := HBBridgeCredentialNTFSINISnapshot( cPath, @nStatus, @cStage, @nWin32 )
    ELSE
        cSnapshot := HBBridgeCredentialNTFSSnapshot( cPath, @nStatus, @cStage, @nWin32 )
    ENDIF
    IF HB_ISSTRING( cSnapshot ) .AND. nStatus == 0
        nBytes := hb_BLen( cSnapshot )
        IF HB_ISSTRING( cExpectedPath )
            nMatch := 0
            nHandle := FOpen( cExpectedPath, FO_READ + FO_DENYWRITE )
            IF nHandle != F_ERROR
                cExpected := hb_FReadLen( nHandle, nBytes + 1 )
                nMatch := iif( FError() == 0 .AND. cExpected == cSnapshot, 1, 0 )
                FClose( nHandle )
            ENDIF
        ENDIF
    ELSE
        OutErr( "SNAPSHOT_STAGE=" + cStage + " WIN32=" + hb_ntos( nWin32 ) + hb_eol() )
    ENDIF
    OutStd( "SNAPSHOT_STATUS=" + hb_ntos( nStatus ) + ";BYTES=" + hb_ntos( nBytes ) + ;
        ";MATCH=" + hb_ntos( nMatch ) + hb_eol() )
RETURN
