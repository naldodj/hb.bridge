/* Released to Public Domain. Local credential input. */
#if ! defined( _WIN32 ) && ! defined( _POSIX_C_SOURCE )
    #define _POSIX_C_SOURCE 200809L
#endif
#include "hbapi.h"
#include "hbapicdp.h"
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

#if defined( HB_OS_WIN )
    #include <windows.h>
    #if defined( HBBRIDGE_CREDENTIAL_UPDATE )
        #include "hbapiitm.h"
        #include "hbinit.h"
        #include <shellapi.h>
    #endif
#elif defined( HB_OS_UNIX )
    #include <errno.h>
    #include <poll.h>
    #include <signal.h>
    #include <termios.h>
    #include <unistd.h>
    #if defined( HB_OS_LINUX ) && defined( HBBRIDGE_CREDENTIAL_UPDATE )
        #include <stdlib.h>
        #include "hbvm.h"
    #endif
#endif

#define HB_CREDENTIAL_TERMINAL_MAX 4096

#if defined( HB_OS_LINUX ) && defined( HBBRIDGE_CREDENTIAL_UPDATE )
/* GTTRM can consume bytes from stdin during VM initialization. Select the
 * stream GT before initialization only for the enrollment command. */
int main( int argc, char * argv[] )
{
    int index;
    HB_BOOL enrollment = HB_FALSE, internalOption = HB_FALSE;

    for( index = 1; index < argc; ++index )
    {
        if( strncmp( argv[ index ], "--credential-create", 19 ) == 0 &&
            strcmp( argv[ index ], "--credential-create-key" ) != 0 )
            enrollment = HB_TRUE;
        if( hb_cmdargIsInternal( argv[ index ], NULL ) )
            internalOption = HB_TRUE;
    }
    if( enrollment )
    {
        if( internalOption || setenv( "HARBOUR", "//GT:CGI", 1 ) != 0 )
        {
            fputs( "Credential creation: FAIL\n", stderr );
            return 1;
        }
        hb_vmSetDefaultGT( "CGI" );
    }
    hb_cmdargInit( argc, argv );
    hb_vmInit( HB_TRUE );
    return hb_vmQuit();
}
#endif

static void HBBridgeTerminalWipe( void * buffer, size_t length )
{
    volatile unsigned char * bytes = ( volatile unsigned char * ) buffer;
    while( length-- > 0 ) *bytes++ = 0;
}

#if defined( HB_OS_WIN )
#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
/* Select the stream GT before Harbour initializes its keyboard driver.
 * The normal host keeps its original GT for Inkey() and Ctrl+Q. */
HB_CALL_ON_STARTUP_BEGIN( HBBridgeCredentialSelectGT )
    int count = 0, index;
    LPWSTR * args = CommandLineToArgvW( GetCommandLineW(), &count );
    if( args )
    {
        for( index = 1; index < count; ++index )
        {
            if( wcsncmp( args[ index ], L"--credential-update", 19 ) == 0 ||
                wcsncmp( args[ index ], L"--credential-create", 19 ) == 0 )
            {
                /* This process needs a stream GT even with inherited GT settings. */
                SetEnvironmentVariableW( L"HARBOUR", L"//GT:CGI" );
                hb_vmSetDefaultGT( "CGI" );
                break;
            }
        }
        LocalFree( args );
    }
HB_CALL_ON_STARTUP_END( HBBridgeCredentialSelectGT )

#if defined( HB_PRAGMA_STARTUP )
    #pragma startup HBBridgeCredentialSelectGT
#elif defined( HB_DATASEG_STARTUP )
    #define HB_DATASEG_BODY HB_DATASEG_FUNC( HBBridgeCredentialSelectGT )
    #include "hbiniseg.h"
#endif

/* Main's parameters have already passed through the default VM codepage.
 * Decode the original arguments strictly, including UTF-16 surrogate pairs. */
HB_FUNC( HBBRIDGECREDENTIALWINDOWSARGS )
{
    int count = 0, index;
    LPWSTR * args = CommandLineToArgvW( GetCommandLineW(), &count );
    /* Each command validates its own set of options. Creation accepts at most eight. */
    if( args && count >= 2 && count <= 9 )
    {
        PHB_ITEM result = hb_itemArrayNew( count - 1 );
        for( index = 1; index < count; ++index )
        {
            int size = WideCharToMultiByte( CP_UTF8, WC_ERR_INVALID_CHARS, args[ index ], -1, NULL, 0, NULL, NULL );
            char * utf8;
            if( size <= 0 ) break;
            utf8 = ( char * ) hb_xgrab( size );
            if( WideCharToMultiByte( CP_UTF8, WC_ERR_INVALID_CHARS, args[ index ], -1, utf8, size, NULL, NULL ) != size )
            {
                hb_xfree( utf8 );
                break;
            }
            hb_arraySetCLPtr( result, index, utf8, size - 1 );
        }
        if( index == count ) hb_itemReturn( result );
        hb_itemRelease( result );
    }
    if( args ) LocalFree( args );
}
#endif

static volatile LONG s_terminalInterrupted = 0;

static BOOL WINAPI HBBridgeTerminalControl( DWORD event )
{
    if( event == CTRL_C_EVENT || event == CTRL_BREAK_EVENT )
    {
        InterlockedExchange( &s_terminalInterrupted, 1 );
        return TRUE;
    }
    return FALSE;
}

typedef struct
{
    HANDLE input;
    WCHAR wide[ HB_CREDENTIAL_TERMINAL_MAX + 2 ];
    DWORD count;
    BOOL success;
} HB_CREDENTIAL_LINE;

static DWORD WINAPI HBBridgeTerminalReadLine( LPVOID argument )
{
    HB_CREDENTIAL_LINE * line = ( HB_CREDENTIAL_LINE * ) argument;
    line->success = ReadConsoleW( line->input, line->wide, HB_CREDENTIAL_TERMINAL_MAX + 2, &line->count, NULL );
    return 0;
}

static int HBBridgeTerminalRead( char * output, size_t * length, const char * prompt )
{
    HANDLE input = GetStdHandle( STD_INPUT_HANDLE );
    HANDLE reader;
    HB_CREDENTIAL_LINE line = { 0 };
    WCHAR * wide = line.wide;
    DWORD original = 0, readCount, index;
    int status = 2, utf8Length;
    BOOL modeChanged = FALSE, handlerInstalled = FALSE;

    if( input == INVALID_HANDLE_VALUE || input == NULL || ! GetConsoleMode( input, &original ) )
        return 1;
    InterlockedExchange( &s_terminalInterrupted, 0 );
    if( ! SetConsoleCtrlHandler( HBBridgeTerminalControl, TRUE ) ) goto cleanup;
    handlerInstalled = TRUE;
    if( ! SetConsoleMode( input, ( original | ENABLE_LINE_INPUT | ENABLE_PROCESSED_INPUT ) & ~ENABLE_ECHO_INPUT ) )
        goto cleanup;
    modeChanged = TRUE;
    if( fputs( prompt, stderr ) == EOF || fflush( stderr ) != 0 ) goto cleanup;
    line.input = input;
    reader = CreateThread( NULL, 0, HBBridgeTerminalReadLine, &line, 0, NULL );
    if( ! reader ) goto cleanup;
    /* A console control event can run the handler without waking a cooked
     * read. Retry cancellation if the event arrived before the read began.
     * Join before restoring echo or releasing the worker's stack arguments. */
    while( WaitForSingleObject( reader, 50 ) != WAIT_OBJECT_0 )
    {
        if( InterlockedCompareExchange( &s_terminalInterrupted, 0, 0 ) != 0 )
            CancelSynchronousIo( reader );
    }
    CloseHandle( reader );
    if( ! line.success || InterlockedCompareExchange( &s_terminalInterrupted, 0, 0 ) != 0 )
    {
        if( InterlockedCompareExchange( &s_terminalInterrupted, 0, 0 ) != 0 ) status = 4;
        goto cleanup;
    }
    readCount = line.count;
    if( readCount == 0 || wide[ readCount - 1 ] != L'\n' )
    {
        status = 3;
        goto cleanup;
    }
    readCount--;
    if( readCount > 0 && wide[ readCount - 1 ] == L'\r' ) readCount--;
    if( readCount == 0 || wmemchr( wide, L'\0', readCount ) != NULL ||
        wmemchr( wide, L'\r', readCount ) != NULL || wmemchr( wide, L'\n', readCount ) != NULL )
    {
        status = 3;
        goto cleanup;
    }
    for( index = 0; index < readCount; index++ )
    {
        if( ( wide[ index ] < 0x20 && wide[ index ] != L'\t' ) || wide[ index ] == 0x7f )
        {
            status = 3;
            goto cleanup;
        }
    }
    utf8Length = WideCharToMultiByte( CP_UTF8, WC_ERR_INVALID_CHARS, wide, ( int ) readCount,
        output, HB_CREDENTIAL_TERMINAL_MAX, NULL, NULL );
    if( utf8Length <= 0 )
    {
        status = 3;
        goto cleanup;
    }
    *length = ( size_t ) utf8Length;
    status = 0;
cleanup:
    if( modeChanged && ! FlushConsoleInputBuffer( input ) ) status = 5;
    if( modeChanged && ! SetConsoleMode( input, original ) ) status = 5;
    if( status != 5 && InterlockedCompareExchange( &s_terminalInterrupted, 0, 0 ) != 0 ) status = 4;
    if( handlerInstalled && ! SetConsoleCtrlHandler( HBBridgeTerminalControl, FALSE ) ) status = 5;
    if( modeChanged ) { fputc( '\n', stderr ); fflush( stderr ); }
    HBBridgeTerminalWipe( &line, sizeof( line ) );
    return status;
}
#elif defined( HB_OS_UNIX )
static volatile sig_atomic_t s_terminalSignal = 0;

static void HBBridgeTerminalSignal( int signalNumber )
{
    if( s_terminalSignal == 0 ) s_terminalSignal = signalNumber;
}

static int HBBridgeTerminalSetMode( const struct termios * mode, int action )
{
    int result;
    do { result = tcsetattr( STDIN_FILENO, action, mode ); } while( result != 0 && errno == EINTR );
    return result;
}

/* This process-wide signal handling is reserved for the local CLI before
 * listeners or application worker threads are started. */
static int HBBridgeTerminalRead( char * output, size_t * length, const char * prompt )
{
    static const int signals[] = { SIGINT, SIGTERM, SIGHUP, SIGQUIT, SIGTSTP };
    struct sigaction oldActions[ sizeof( signals ) / sizeof( signals[ 0 ] ) ];
    struct sigaction action;
    sigset_t blocked, previousMask;
    struct termios original, hidden;
    struct pollfd pollInput;
    size_t installed = 0, count = 0, index;
    int status = 2;
    HB_BOOL modeChanged = HB_FALSE, invalid = HB_FALSE, maskChanged;

    if( ! isatty( STDIN_FILENO ) || tcgetattr( STDIN_FILENO, &original ) != 0 ||
        tcgetpgrp( STDIN_FILENO ) != getpgrp() ) return 1;
    memset( &action, 0, sizeof( action ) );
    action.sa_handler = HBBridgeTerminalSignal;
    sigemptyset( &action.sa_mask );
    s_terminalSignal = 0;
    for( index = 0; index < sizeof( signals ) / sizeof( signals[ 0 ] ); index++ )
    {
        if( sigaction( signals[ index ], &action, &oldActions[ index ] ) != 0 ) goto cleanup;
        installed++;
    }
    if( s_terminalSignal != 0 ) goto cleanup;
    hidden = original;
    hidden.c_lflag &= ( tcflag_t ) ~( ECHO | ECHONL | ICANON );
    hidden.c_lflag |= ISIG;
    hidden.c_cc[ VMIN ] = 1;
    hidden.c_cc[ VTIME ] = 0;
    if( HBBridgeTerminalSetMode( &hidden, TCSAFLUSH ) != 0 ) goto cleanup;
    modeChanged = HB_TRUE;
    if( s_terminalSignal != 0 ) goto cleanup;
    if( fputs( prompt, stderr ) == EOF || fflush( stderr ) != 0 ) goto cleanup;
    pollInput.fd = STDIN_FILENO;
    pollInput.events = POLLIN;
    pollInput.revents = 0;
    while( s_terminalSignal == 0 )
    {
        unsigned char ch;
        ssize_t received;
        int ready = poll( &pollInput, 1, 100 );
        if( ready < 0 && errno == EINTR ) continue;
        if( ready < 0 || ( ready > 0 && ( pollInput.revents & ( POLLERR | POLLHUP | POLLNVAL ) ) ) ) break;
        if( ready == 0 || !( pollInput.revents & POLLIN ) ) continue;
        received = read( STDIN_FILENO, &ch, 1 );
        if( received < 0 && errno == EINTR ) continue;
        if( received != 1 ) break;
        if( ch == '\n' || ch == '\r' )
        {
            status = ! invalid && count > 0 && hb_cdpUTF8Validate( output, count ) ? 0 : 3;
            *length = status == 0 ? count : 0;
            break;
        }
        if( ch == 0x7f || ch == 0x08 )
        {
            if( count > 0 )
            {
                count--;
                while( count > 0 && ( ( unsigned char ) output[ count ] & 0xc0 ) == 0x80 ) count--;
            }
            continue;
        }
        if( ch < 0x20 && ch != '\t' ) { invalid = HB_TRUE; continue; }
        if( count < HB_CREDENTIAL_TERMINAL_MAX ) output[ count++ ] = ( char ) ch;
        else invalid = HB_TRUE;
    }
    if( s_terminalSignal != 0 ) status = 4;
cleanup:
    sigemptyset( &blocked );
    for( index = 0; index < sizeof( signals ) / sizeof( signals[ 0 ] ); index++ )
        sigaddset( &blocked, signals[ index ] );
    maskChanged = sigprocmask( SIG_BLOCK, &blocked, &previousMask ) == 0;
    if( ! maskChanged ) status = 5;
    if( modeChanged && HBBridgeTerminalSetMode( &original, TCSAFLUSH ) != 0 ) status = 5;
    if( s_terminalSignal != 0 && status != 5 ) status = 4;
    while( installed > 0 )
    {
        installed--;
        if( sigaction( signals[ installed ], &oldActions[ installed ], NULL ) != 0 ) status = 5;
    }
    if( maskChanged && sigprocmask( SIG_SETMASK, &previousMask, NULL ) != 0 ) status = 5;
    if( modeChanged ) { fputc( '\n', stderr ); fflush( stderr ); }
    return status;
}
#endif

/* Returns NIL on failure. The caller owns the Harbour string on success. */
HB_FUNC( HBBRIDGECREDENTIALREADSECRET )
{
    char buffer[ HB_CREDENTIAL_TERMINAL_MAX ] = { 0 };
    size_t length = 0;
    int status = 1;

#if defined( HB_OS_WIN ) || defined( HB_OS_UNIX )
    status = HBBridgeTerminalRead( buffer, &length, "Password: " );
#endif
    if( status == 0 ) hb_retclen( buffer, length );
    else hb_ret();
    HBBridgeTerminalWipe( buffer, sizeof( buffer ) );
    hb_storni( status, 1 );
}

#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
/* Read at most one password, CRLF and one byte to detect excess input.
 * Raw I/O avoids text-mode conversion and DOS EOF handling on Windows. */
static HB_BOOL HBBridgeCredentialStdin( char * buffer, size_t * length )
{
    const size_t capacity = HB_CREDENTIAL_TERMINAL_MAX + 3;
    size_t count = 0, index;
#if defined( HB_OS_WIN )
    HANDLE input = GetStdHandle( STD_INPUT_HANDLE );
    DWORD type = GetFileType( input );
    if( type != FILE_TYPE_PIPE && type != FILE_TYPE_DISK ) return HB_FALSE;
#else
    if( isatty( STDIN_FILENO ) ) return HB_FALSE;
#endif
    for( ;; )
    {
#if defined( HB_OS_WIN )
        DWORD received;
        if( ! ReadFile( input, buffer + count, ( DWORD ) ( capacity - count ), &received, NULL ) )
        {
            if( type == FILE_TYPE_PIPE && GetLastError() == ERROR_BROKEN_PIPE ) break;
            return HB_FALSE;
        }
#else
        ssize_t received = read( STDIN_FILENO, buffer + count, capacity - count );
        if( received < 0 && errno == EINTR ) continue;
        if( received < 0 ) return HB_FALSE;
#endif
        if( received == 0 ) break;
        count += ( size_t ) received;
        if( count >= capacity ) return HB_FALSE;
    }
    if( count && buffer[ count - 1 ] == '\n' )
    {
        count--;
        if( count && buffer[ count - 1 ] == '\r' ) count--;
    }
    if( ! count || count > HB_CREDENTIAL_TERMINAL_MAX || ! hb_cdpUTF8Validate( buffer, count ) )
        return HB_FALSE;
    for( index = 0; index < count; ++index )
    {
        unsigned char ch = ( unsigned char ) buffer[ index ];
        if( ( ch < 0x20 && ch != '\t' ) || ch == 0x7f ) return HB_FALSE;
    }
    *length = count;
    return HB_TRUE;
}

/* Only creation permits explicit redirection. Updates remain terminal-only. */
HB_FUNC( HBBRIDGECREDENTIALREADNEWSECRET )
{
    char buffer[ HB_CREDENTIAL_TERMINAL_MAX + 3 ], confirm[ HB_CREDENTIAL_TERMINAL_MAX ];
    size_t length = 0, repeated = 0;
    HB_BOOL success;

    if( hb_parl( 1 ) )
        success = HBBridgeCredentialStdin( buffer, &length );
    else
        success = HBBridgeTerminalRead( buffer, &length, "Password: " ) == 0 &&
            HBBridgeTerminalRead( confirm, &repeated, "Confirm password: " ) == 0 &&
            length == repeated && memcmp( buffer, confirm, length ) == 0;
    if( success ) hb_retclen( buffer, length );
    else hb_ret();
    HBBridgeTerminalWipe( confirm, sizeof( confirm ) );
    HBBridgeTerminalWipe( buffer, sizeof( buffer ) );
}
#endif
