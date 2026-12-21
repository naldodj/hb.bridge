/* Released to Public Domain. */

#ifdef HB_BRIDGE_NETIO_PROBE_HOST

// NETIO resolves a public function before calling the filter. FORCELOCAL
// keeps the HRB's symbols private, so link this one echo into the test host.
// A direct call returns only its input and cannot satisfy the client checks.
FUNCTION HBBridgeNetioProbeEcho( xValue )

RETURN xValue

#else

// INIT and Main belong to the module. Both requests use one NETIO worker.
STATIC s_nInit := 0
STATIC s_nMain := 0
THREAD STATIC t_nCalls := 0

PROCEDURE Main()

    s_nMain++

RETURN

INIT PROCEDURE ProbeInit()

    s_nInit++

RETURN

STATIC FUNCTION HBNETIOSRV_RPCMAIN( sFunc, hPayload )

    IF !( sFunc:name == "HBBRIDGENETIOPROBEECHO" ) .OR. PCount() != 2 .OR. ! HB_ISHASH( hPayload )
        RETURN NIL
    ENDIF

    t_nCalls++

RETURN { "echo" => HBBridgeNetioProbeEcho( hPayload ), "filtered" => sFunc:name, ;
    "calls" => t_nCalls, "init" => s_nInit, "main" => s_nMain, "marker" => ProbeMarker() }

STATIC FUNCTION HBBridgeNetioProbeEcho( hPayload )

RETURN hPayload

STATIC FUNCTION ProbeMarker()

#ifdef __HBSCRIPT__HBNETIOSRV
RETURN .T.
#else
RETURN .F.
#endif

#endif
