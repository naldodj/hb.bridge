/* Released to Public Domain. High-resolution clock for the loader probe. */
#if ! defined( _WIN32 ) && ! defined( _POSIX_C_SOURCE )
    #define _POSIX_C_SOURCE 199309L
#endif

#include "hbapi.h"
#include "hbapierr.h"

#if defined( HB_OS_WIN )
    #include <windows.h>
#elif defined( HB_OS_LINUX )
    #include <time.h>
#endif

HB_FUNC( HBBRIDGELOADERTICKSPERSECOND )
{
#if defined( HB_OS_WIN )
    LARGE_INTEGER frequency;
    if( QueryPerformanceFrequency( &frequency ) && frequency.QuadPart > 0 )
    {
        hb_retnint( ( HB_MAXINT ) frequency.QuadPart );
        return;
    }
#elif defined( HB_OS_LINUX )
    hb_retnint( 1000000000 );
    return;
#endif
    hb_errRT_BASE( EG_UNSUPPORTED, 3012, "Benchmark clock unavailable",
        HB_ERR_FUNCNAME, HB_ERR_ARGS_BASEPARAMS );
}

HB_FUNC( HBBRIDGELOADERTICKS )
{
#if defined( HB_OS_WIN )
    LARGE_INTEGER ticks;
    if( QueryPerformanceCounter( &ticks ) )
    {
        hb_retnint( ( HB_MAXINT ) ticks.QuadPart );
        return;
    }
#elif defined( HB_OS_LINUX )
    struct timespec now;
    if( clock_gettime( CLOCK_MONOTONIC, &now ) == 0 && now.tv_sec >= 0 &&
        ( HB_MAXUINT ) now.tv_sec <= ( ( HB_MAXUINT ) HB_VMLONG_MAX - 999999999 ) / 1000000000 )
    {
        hb_retnint( ( HB_MAXINT ) now.tv_sec * 1000000000 + now.tv_nsec );
        return;
    }
#endif
    hb_errRT_BASE( EG_UNSUPPORTED, 3012, "Benchmark clock unavailable",
        HB_ERR_FUNCNAME, HB_ERR_ARGS_BASEPARAMS );
}
