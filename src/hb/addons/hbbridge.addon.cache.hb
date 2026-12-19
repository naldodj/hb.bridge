/* Released to Public Domain. */

/* The registry's handlers share this cache. Only retained HRB bytes count
 * against the budget. A running call keeps its own reference after expiry. */
FUNCTION HBBridgeAddonCache( nMaxBytes, nTTLms )
    LOCAL hEntries := {=>}

    hb_default( @nTTLms, 1000 )
    IF Empty( nMaxBytes ) .OR. ! HBBridgeIntegerValid( nMaxBytes, HBBridgeRuntimeLimits()[ "stringBytesMax" ] ) .OR. ;
        ! HBBridgeIntegerValid( nTTLms, 2147483647 ) .OR. nTTLms == 0
        RETURN NIL
    ENDIF
    hb_HBinary( hEntries, .T. )
RETURN { "mutex" => hb_mutexCreate(), "entries" => hEntries, "used" => 0, ;
    "maxBytes" => nMaxBytes, "ttlMs" => nTTLms }

FUNCTION HBBridgeAddonCachedArtifact( hCache, cRoot, cModule, lRead, hSnapshot )
    LOCAL cKey

    hSnapshot := NIL
    IF hCache == NIL
        IF lRead
            RETURN VerifiedBytes( cRoot, cModule )
        ENDIF
        RETURN HBBridgeAddonArtifact( cRoot, cModule, .F. )
    ENDIF

    cModule := HBBridgeAddonModulePath( cModule )
    IF cModule == NIL .OR. ! HB_ISSTRING( cRoot )
        RETURN iif( lRead, NIL, .F. )
    ENDIF
    cKey := cRoot + Chr( 0 ) + cModule
    /* Serialize refresh with lookup so an older reader cannot publish over
     * a newer snapshot. All VM loading and addon code run after unlock. */
    hSnapshot := hb_mutexEval( hCache[ "mutex" ], ;
        {|| SnapshotLocked( hCache, cKey, cRoot, cModule, lRead ) } )
    IF ! lRead
        RETURN hSnapshot != NIL .OR. HBBridgeAddonArtifact( cRoot, cModule, .F. )
    ENDIF
    IF hSnapshot != NIL
        RETURN hSnapshot[ "bytes" ]
    ENDIF
RETURN NIL

STATIC FUNCTION VerifiedBytes( cRoot, cModule )
    LOCAL cBytes := HBBridgeAddonArtifact( cRoot, cModule, .T. )
    LOCAL cSignature := hb_hrbSignature()

    /* hb_hrbLoad treats strings without a complete signature as filenames. */
    IF HB_ISSTRING( cBytes ) .AND. hb_BLen( cBytes ) > hb_BLen( cSignature ) .AND. ;
        hb_BLeft( cBytes, hb_BLen( cSignature ) ) == cSignature
        RETURN cBytes
    ENDIF
RETURN NIL

STATIC FUNCTION SnapshotLocked( hCache, cKey, cRoot, cModule, lRead )
    LOCAL cBytes, cOther

    LOCAL hEntries := hCache[ "entries" ]
    LOCAL hSnapshot := FreshLocked( hCache, cKey, HBBridgeMonotonicMs() )

    LOCAL nSize, nNow, nMaxBytes := hCache[ "maxBytes" ]

    IF hSnapshot != NIL .OR. ! lRead
        RETURN hSnapshot
    ENDIF
    cBytes := VerifiedBytes( cRoot, cModule )
    IF cBytes == NIL
        RETURN NIL
    ENDIF
    nSize := hb_BLen( cBytes )
    nNow := HBBridgeMonotonicMs()
    hSnapshot := { "key" => cKey, "bytes" => cBytes, "readAt" => nNow }
    IF nSize > nMaxBytes
        RETURN hSnapshot
    ENDIF
    /* Reclaim other expired entries only under pressure. A full cache
     * leaves this call uncached without displacing fresh artifacts. */
    IF nSize > nMaxBytes - hCache[ "used" ]
        FOR EACH cOther IN hb_HKeys( hEntries )
            FreshLocked( hCache, cOther, nNow )
            IF nSize <= nMaxBytes - hCache[ "used" ]
                EXIT
            ENDIF
        NEXT
    ENDIF
    IF nSize <= nMaxBytes - hCache[ "used" ]
        hEntries[ cKey ] := hSnapshot
        hCache[ "used" ] += nSize
    ENDIF
RETURN hSnapshot

STATIC FUNCTION FreshLocked( hCache, cKey, nNow )
    LOCAL hSnapshot := hb_HGetDef( hCache[ "entries" ], cKey, NIL )

    IF hSnapshot != NIL .AND. nNow - hSnapshot[ "readAt" ] >= hCache[ "ttlMs" ]
        RemoveLocked( hCache, hSnapshot )
        RETURN NIL
    ENDIF
RETURN hSnapshot

/* A failed VM load must never discard a replacement published meanwhile. */
PROCEDURE HBBridgeAddonCacheReject( hCache, hSnapshot )
    hb_mutexEval( hCache[ "mutex" ], {|| RemoveLocked( hCache, hSnapshot ) } )
RETURN

STATIC PROCEDURE RemoveLocked( hCache, hSnapshot )
    LOCAL cKey := hSnapshot[ "key" ]

    IF hb_HGetDef( hCache[ "entries" ], cKey, NIL ) == hSnapshot
        hCache[ "used" ] -= hb_BLen( hSnapshot[ "bytes" ] )
        hb_HDel( hCache[ "entries" ], cKey )
    ENDIF
RETURN
