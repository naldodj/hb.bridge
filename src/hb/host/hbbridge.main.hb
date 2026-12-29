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

#include "inkey.ch"
#include "hbinkey.ch"

#if defined( __PLATFORM__WINDOWS ) .OR. defined( __PLATFORM__LINUX )
REQUEST HB_GT_CGI
#endif

PROCEDURE Main( ... )

    LOCAL aArgs := hb_AParams()

    LOCAL cError, cChannel,cHBEOL:=hb_eol()

    LOCAL hConfig, hHost, hStatus

    LOCAL nKey, nExit
    LOCAL nInkeyOption:=hb_bitOr( INKEY_ALL, HB_INKEY_GTEVENT )

    IF AScan( aArgs, {| cArg | hb_BLeft( cArg, 19 ) == "--credential-update" } ) > 0
#if defined( __PLATFORM__WINDOWS )
        aArgs := HBBridgeCredentialWindowsArgs()
#endif
        nExit := HBBridgeCredentialUpdateCommand( aArgs, @cError )
        IF nExit == 0
            OutStd( "Credential update: " + cError + cHBEOL )
        ELSE
            OutErr( "Credential update: " + cError + cHBEOL )
        ENDIF
        ErrorLevel( nExit )
        RETURN
    ENDIF
    IF AScan( aArgs, {| cArg | hb_BLeft( cArg, 19 ) == "--credential-create" .AND. ;
        !( cArg == "--credential-create-key" ) } ) > 0
#if defined( __PLATFORM__WINDOWS )
        aArgs := HBBridgeCredentialWindowsArgs()
#endif
        nExit := HBBridgeCredentialCreateCommand( aArgs, @cError )
        IF nExit != 0
            OutErr( "Credential creation: " + cError + cHBEOL )
        ENDIF
        ErrorLevel( nExit )
        RETURN
    ENDIF
    IF AScan( aArgs, {| cArg | cArg == "--credential-create-key" } ) > 0
#if defined( __PLATFORM__WINDOWS )
        aArgs := HBBridgeCredentialWindowsArgs()
#endif
        IF HBBridgeCredentialKeyCommand( aArgs )
            OutStd( "Credential key creation: PASS" + cHBEOL )
        ELSE
            OutErr( "Credential key creation: FAIL" + cHBEOL )
            ErrorLevel( 1 )
        ENDIF
        RETURN
    ENDIF
    IF AScan( aArgs, {| cArg | cArg == "--credential-test" } ) > 0
        IF HBBridgeCredentialTestCommand( aArgs )
            OutStd( "Credential connection test: PASS" + cHBEOL )
        ELSE
            OutErr( "Credential connection test: FAIL" + cHBEOL )
            ErrorLevel( 1 )
        ENDIF
        RETURN
    ENDIF
    IF AScan( aArgs, {| cArg | cArg == "--help" .OR. cArg == "-h" } ) > 0
        OutStd( HBBridgeConfigHelp() )
        RETURN
    ENDIF
    hConfig := HBBridgeConfig( aArgs, @cError )
    IF hConfig == NIL
        OutErr( cError + cHBEOL )
        ErrorLevel( 1 )
        RETURN
    ENDIF
    IF AScan( aArgs, {| cArg | cArg == "--config-info" } ) > 0
        OutStd( hb_jsonEncode( HBBridgeConfigInfo( hConfig ) ) + cHBEOL )
        RETURN
    ENDIF
    hHost := HBBridgeHostStart( hConfig, @cError )
    IF hHost == NIL
        OutErr( cError + cHBEOL )
        ErrorLevel( 1 )
        RETURN
    ENDIF
    hStatus := HBBridgeHostStatus( hHost )
    FOR EACH cChannel IN hb_HKeys( hStatus[ "endpoints" ] )
        OutStd( "hbBridge " + cChannel + " " + hStatus[ "endpoints" ][ cChannel ][ "host" ] + ;
            ":" + hb_ntos( hStatus[ "endpoints" ][ cChannel ][ "port" ] ) + cHBEOL )
    NEXT
    IF Len( hConfig[ "sqlProfiles" ] ) > 0
        OutStd( "hbBridge RPCRDD.Query enabled; SQL profiles=" + ;
            hb_ntos( Len( hConfig[ "sqlProfiles" ] ) ) + cHBEOL )
    ELSE
        OutStd( "hbBridge RPCRDD.Query disabled; sqlProfiles is empty" + cHBEOL )
    ENDIF
    OutStd( "CTRL+Q para encerrar" + cHBEOL )
    BEGIN SEQUENCE WITH {| oError | Break( oError ) }
        DO WHILE HBBridgeHostRunning( hHost )
            nKey := Inkey( 0.1, nInkeyOption )
            IF nKey == HB_K_CTRL_Q
                EXIT
            ENDIF
        ENDDO
        IF ! HBBridgeHostRunning( hHost )
            ErrorLevel( 1 )
        ENDIF
    RECOVER
        ErrorLevel( 1 )
    ALWAYS
        HBBridgeHostStop( hHost )
    END SEQUENCE
RETURN
