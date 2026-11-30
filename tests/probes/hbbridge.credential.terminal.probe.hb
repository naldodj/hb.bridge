/* Released to Public Domain. Synthetic interactive terminal-input probe. */

PROCEDURE HBBridgeCredentialTerminalProbe()
    LOCAL cSecret
    LOCAL nOriginal := HBBridgeTerminalTestMode(), nStatus := -1

    cSecret := HBBridgeCredentialReadSecret( @nStatus )
    IF nOriginal != NIL .AND. HBBridgeTerminalTestMode() == nOriginal
        OutStd( "TERMINAL_MODE_RESTORED" + hb_eol() )
    ENDIF
    IF nStatus == 0 .AND. ( cSecret == "synthetic-" + hb_UTF8Chr( 233 ) + "-secret" .OR. ;
        cSecret == "  synthetic-" + hb_UTF8Chr( 233 ) + "-secret  " .OR. ;
        cSecret == "synthetic-" + hb_UTF8Chr( 128640 ) + "-secret" )
        DO CASE
        CASE Left( cSecret, 1 ) == " "
            OutStd( "TERMINAL_PROBE_MATCH_PADDED" + hb_eol() )
        CASE hb_UTF8Chr( 128640 ) $ cSecret
            OutStd( "TERMINAL_PROBE_MATCH_SUPPLEMENTARY" + hb_eol() )
        OTHERWISE
            OutStd( "TERMINAL_PROBE_MATCH" + hb_eol() )
        ENDCASE
        ErrorLevel( 0 )
    ELSEIF nStatus == 0 .AND. cSecret == Replicate( "x", 4096 )
        OutStd( "TERMINAL_LIMIT_MATCH" + hb_eol() )
        ErrorLevel( 0 )
    ELSE
        OutStd( "TERMINAL_PROBE_STATUS=" + hb_ntos( nStatus ) + hb_eol() )
        ErrorLevel( 1 )
    ENDIF
    cSecret := NIL
RETURN
