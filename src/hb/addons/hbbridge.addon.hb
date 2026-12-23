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
#include "hbhrb.ch"
#include "fileio.ch"

/* Keep the configured order and use binary keys to detect normalized duplicates. */
FUNCTION HBBridgeAddonDirectories( aDirectories )
    LOCAL aNormalized := {}

    LOCAL cDirectory, cPath

    LOCAL hSeen := {=>}

    IF ! HB_ISARRAY( aDirectories )
        RETURN NIL
    ENDIF
    hb_HBinary( hSeen, .T. )
    FOR EACH cDirectory IN aDirectories
        cPath := HBBridgeAddonDirectoryPath( cDirectory )
        IF cPath == NIL .OR. hb_HHasKey( hSeen, cPath )
            RETURN NIL
        ENDIF
        hSeen[ cPath ] := .T.
        AAdd( aNormalized, cPath )
    NEXT
RETURN aNormalized

/* Accept the normalized policy from HBBridgeAddonDirectories, including NIL on failure. */
FUNCTION HBBridgeAddonDirectoryPermits( aDirectories, cModule )
    LOCAL cDirectory, cPath

    IF ! HB_ISARRAY( aDirectories )
        RETURN .F.
    ENDIF
    IF Empty( aDirectories )
        RETURN .T.
    ENDIF
    cPath := HBBridgeAddonModulePath( cModule )
    IF cPath == NIL
        RETURN .F.
    ENDIF
    FOR EACH cDirectory IN aDirectories
        IF hb_BLeft( cPath, hb_BLen( cDirectory ) + 1 ) == cDirectory + "/"
            RETURN .T.
        ENDIF
    NEXT
RETURN .F.

FUNCTION ExecuteAddonHRB( cAddonName, oParams, cAddonRoot, hContext )
    LOCAL cResult := "", cExt, cFile

    LOCAL hHrb

    hb_default( @cAddonRoot, "./addons" )
    cFile := hb_DirSepAdd( cAddonRoot ) + cAddonName

    hb_FNameSplit( cAddonName, NIL, NIL, @cExt )

    IF File( cFile )
        BEGIN SEQUENCE
            cExt := Lower( cExt )
            SWITCH cExt
            CASE ".prg"
            CASE ".hb"
            CASE ".hrb"
                EXIT
            OTHERWISE
                cExt := FileSig( cFile )
            ENDSWITCH
            SWITCH cExt
            CASE ".prg"
            CASE ".hb"
                cFile := hb_compileBuf( hb_argv( 0 ), "-n2", "-w", "-es2", "-q0", ;
                    "-D" + "__HBSCRIPT__HBNETIOSRV", cFile )
                IF cFile != NIL
                    hHrb := hb_hrbLoad( HB_HRB_BIND_FORCELOCAL, cFile )
                ENDIF
                IF ! Empty( hHrb )
                    cResult := hb_hrbDo( hHrb, HBBridgeJSONEncode( oParams ), hContext )
                ENDIF
                EXIT
            OTHERWISE
                // FORCELOCAL isolates symbols of simultaneously loaded HRBs.
                // Harbour may reuse an unloaded module's initialized STATIC frame
                // on a later load; scope isolation does not reset static values.
                // Addons must initialize per-call state from explicit parameters.
                hHrb := hb_hrbLoad( HB_HRB_BIND_FORCELOCAL, cFile )
                IF ! Empty( hHrb )
                    cResult := hb_hrbDo( hHrb, HBBridgeJSONEncode( oParams ), hContext )
                ENDIF
                EXIT
            ENDSWITCH
        ALWAYS
            IF ! Empty( hHrb )
                hb_hrbUnload( hHrb )
            ENDIF
        END SEQUENCE
    ENDIF
RETURN cResult

FUNCTION HBBridgeRunPublishedHRB( cBytes, xParams, hContext, lLoaded )
    LOCAL cResult

    LOCAL hHrb

    lLoaded := .F.
    BEGIN SEQUENCE WITH __BreakBlock()
        hHrb := hb_hrbLoad( HB_HRB_BIND_FORCELOCAL, cBytes )
    RECOVER
        RETURN NIL
    END SEQUENCE
    IF ! Empty( hHrb )
        lLoaded := .T.
        BEGIN SEQUENCE
            cResult := hb_hrbDo( hHrb, HBBridgeJSONEncode( xParams ), hContext )
        ALWAYS
            hb_hrbUnload( hHrb )
        END SEQUENCE
    ENDIF
RETURN cResult

STATIC FUNCTION FileSig( cFile )

    LOCAL cBuff, cSig, cExt

    LOCAL hFile

    cExt := ".prg"
    hFile := FOpen( cFile, FO_READ )
    IF hFile != F_ERROR
        cSig := hb_hrbSignature()
        cBuff := Space( hb_BLen( cSig ) )
        FRead( hFile, @cBuff, hb_BLen( cBuff ) )
        FClose( hFile )
        IF cBuff == cSig
            cExt := ".hrb"
        ENDIF
    ENDIF

    RETURN cExt
