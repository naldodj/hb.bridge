/* Released to Public Domain. */

PROCEDURE Main( cPort, cPassword, cMode, cAdminPort, cAdminPassword )

    LOCAL cStep := "arguments"

    LOCAL lMarker

    LOCAL nCall

    LOCAL pAdmin, pData

    ErrorLevel( 1 )
    IF PCount() != 5 .OR. ! ValidPort( cPort ) .OR. ! ValidPort( cAdminPort ) .OR. ;
        cPort == cAdminPort .OR. Empty( cPassword ) .OR. Empty( cAdminPassword ) .OR. ;
        cPassword == cAdminPassword .OR. Len( cPassword ) > 64 .OR. Len( cAdminPassword ) > 64 .OR. ;
        !( cMode == "hb" .OR. cMode == "prg" .OR. cMode == "hrb" )
        OutErr( "FAIL netio-rpc arguments" + hb_eol() )
        RETURN
    ENDIF

    lMarker := !( cMode == "hrb" )
    BEGIN SEQUENCE WITH {|oError| Break( oError ) }
        cStep := "data connection"
        pData := ConnectLoopback( Val( cPort ), cPassword )
        IF pData == NIL
            BREAK
        ENDIF

        FOR nCall := 1 TO 2
            cStep := "echo " + hb_ntos( nCall )
            IF ! VerifyEcho( pData, nCall, lMarker )
                BREAK
            ENDIF
        NEXT
        pData := NIL

        cStep := "management connection"
        pAdmin := ConnectLoopback( Val( cAdminPort ), cAdminPassword )
        IF pAdmin == NIL
            BREAK
        ENDIF
        cStep := "shutdown"
        IF !( netio_FuncExec( pAdmin, "hbnetiomgm_shutdown" ) == .T. )
            BREAK
        ENDIF

        OutStd( "PASS netio-rpc mode=" + cMode + " calls=2 init=1 main=0 marker=" + ;
            iif( lMarker, "1", "0" ) + " shutdown=1" + hb_eol() )
        ErrorLevel( 0 )
    RECOVER
        OutErr( "FAIL netio-rpc mode=" + cMode + " step=" + cStep + hb_eol() )
    END SEQUENCE

RETURN

STATIC FUNCTION ValidPort( cPort )

    LOCAL nPort := Val( cPort )

RETURN nPort >= 1 .AND. nPort <= 65535 .AND. Int( nPort ) == nPort .AND. hb_ntos( nPort ) == cPort

STATIC FUNCTION ConnectLoopback( nPort, cPassword )

    LOCAL nAttempt

    LOCAL pConnection

    FOR nAttempt := 1 TO 20
        pConnection := netio_GetConnection( "127.0.0.1", nPort, 250, cPassword )
        IF pConnection != NIL
            netio_Timeout( pConnection, 3000 )
            RETURN pConnection
        ENDIF
        hb_idleSleep( 0.1 )
    NEXT

RETURN NIL

STATIC FUNCTION VerifyEcho( pData, nCall, lMarker )

    LOCAL hPayload := { "id" => nCall, "bytes" => "hb" + Chr( 0 ) + "bridge", ;
        "date" => 0d20260925, "active" => nCall == 1 }
    LOCAL hReply := netio_FuncExec( pData, "HBBridgeNetioProbeEcho", hPayload )
    LOCAL hEcho

    IF ! HB_ISHASH( hReply ) .OR. !( hReply[ "filtered" ] == "HBBRIDGENETIOPROBEECHO" ) .OR. ;
        hReply[ "calls" ] != nCall .OR. hReply[ "init" ] != 1 .OR. ;
        hReply[ "main" ] != 0 .OR. hReply[ "marker" ] != lMarker
        RETURN .F.
    ENDIF
    hEcho := hReply[ "echo" ]

RETURN HB_ISHASH( hEcho ) .AND. hEcho[ "id" ] == nCall .AND. ;
    hEcho[ "bytes" ] == hPayload[ "bytes" ] .AND. hEcho[ "date" ] == hPayload[ "date" ] .AND. ;
    hEcho[ "active" ] == hPayload[ "active" ]
