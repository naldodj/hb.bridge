/* Released to Public Domain. Open administrator-published HRBs under addonRoot. */
#if ! defined( _WIN32 ) && ! defined( _GNU_SOURCE )
    #define _GNU_SOURCE
#endif
#include "hbapi.h"
#include "hbapifs.h"
#include <string.h>

#if defined( HB_OS_WIN )
    #include <windows.h>
    #include <wchar.h>
#elif defined( HB_OS_LINUX )
    #include <fcntl.h>
    #include <sys/stat.h>
    #include <unistd.h>
#endif

static HB_BOOL LowerLetter( char ch )
{
    return ch >= 'a' && ch <= 'z';
}

static HB_BOOL Digit( char ch )
{
    return ch >= '0' && ch <= '9';
}

HB_FUNC( HBBRIDGEADDONNAMEVALID )
{
    const char * name = hb_parc( 1 );
    HB_SIZE length = hb_parclen( 1 ), i;
    HB_BOOL valid = length > 0 && length <= 64 && LowerLetter( name[ 0 ] );

    for( i = 1; valid && i < length; ++i )
        valid = LowerLetter( name[ i ] ) || Digit( name[ i ] ) || name[ i ] == '_' || name[ i ] == '-';
    hb_retl( valid );
}

static HB_BOOL PortablePart( const char * part, HB_SIZE length )
{
    HB_SIZE base = 0;

    if( ! length || length > 255 || part[ 0 ] == '.' || part[ length - 1 ] == '.' )
        return HB_FALSE;
    while( base < length && part[ base ] != '.' )
        ++base;
    if( base == 3 && ( hb_strnicmp( part, "CON", 3 ) == 0 || hb_strnicmp( part, "PRN", 3 ) == 0 ||
        hb_strnicmp( part, "AUX", 3 ) == 0 || hb_strnicmp( part, "NUL", 3 ) == 0 ) )
        return HB_FALSE;
    return !( base == 4 && part[ 3 ] >= '1' && part[ 3 ] <= '9' &&
        ( hb_strnicmp( part, "COM", 3 ) == 0 || hb_strnicmp( part, "LPT", 3 ) == 0 ) );
}

static char * PortablePath( int argument, HB_BOOL module )
{
    const char * input = hb_parc( argument );
    HB_SIZE length = hb_parclen( argument ), start = 0, i;
    char * path;

    if( ! length || ( module && ( length <= 4 || hb_strnicmp( input + length - 4, ".hrb", 4 ) != 0 ) ) )
        return NULL;
    path = hb_strndup( input, length );
    for( i = 0; i < length; ++i )
    {
        char ch = input[ i ];
        if( ch == '/' || ch == '\\' )
        {
            if( ! PortablePart( input + start, i - start ) )
                break;
            path[ i ] = '/';
            start = i + 1;
        }
        else if( !( LowerLetter( ch ) || ( ch >= 'A' && ch <= 'Z' ) || Digit( ch ) ||
                    ch == '.' || ch == '_' || ch == '-' ) )
            break;
    }
    if( i == length && PortablePart( input + start, length - start ) )
        return path;
    hb_xfree( path );
    return NULL;
}

HB_FUNC( HBBRIDGEADDONMODULEPATH )
{
    char * path = PortablePath( 1, HB_TRUE );
    if( path )
        hb_retc_buffer( path );
}

HB_FUNC( HBBRIDGEADDONDIRECTORYPATH )
{
    char * path = PortablePath( 1, HB_FALSE );
    if( path )
        hb_retc_buffer( path );
}

/* The configured root's location and its ancestors are controlled by the
 * administrator. Refuse links/reparse points on the root and all descendants.
 * Return the checked file handle so execution never reopens the pathname. */
#if defined( HB_OS_WIN )
static HANDLE OpenPart( const WCHAR * path, HB_BOOL directory )
{
    BY_HANDLE_FILE_INFORMATION info;
    HANDLE file = CreateFileW( path, directory ? FILE_READ_ATTRIBUTES : GENERIC_READ,
        FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, NULL );

    if( file != INVALID_HANDLE_VALUE &&
        ( GetFileType( file ) != FILE_TYPE_DISK || ! GetFileInformationByHandle( file, &info ) ||
            ( info.dwFileAttributes & ( FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DEVICE ) ) ||
            ( ( info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY ) != 0 ) != directory ) )
    {
        CloseHandle( file );
        file = INVALID_HANDLE_VALUE;
    }
    return file;
}

static HB_FHANDLE OpenArtifact( const char * root, char * module )
{
    int wideSize = MultiByteToWideChar( CP_UTF8, MB_ERR_INVALID_CHARS, root, -1, NULL, 0 );
    DWORD count;
    HANDLE file = INVALID_HANDLE_VALUE, * dirs;
    WCHAR * wideRoot, * path;
    HB_SIZE i, length, held = 0, depth = 1, moduleLength = strlen( module );

    if( wideSize <= 0 || wideSize > 32767 || moduleLength >= 32767 )
        return FS_ERROR;
    wideRoot = ( WCHAR * ) hb_xgrab( ( HB_SIZE ) wideSize * sizeof( WCHAR ) );
    if( ! MultiByteToWideChar( CP_UTF8, MB_ERR_INVALID_CHARS, root, -1, wideRoot, wideSize ) ||
        !( count = GetFullPathNameW( wideRoot, 0, NULL, NULL ) ) || count + moduleLength + 1 > 32767 )
    {
        hb_xfree( wideRoot );
        return FS_ERROR;
    }
    path = ( WCHAR * ) hb_xgrab( ( count + moduleLength + 1 ) * sizeof( WCHAR ) );
    length = GetFullPathNameW( wideRoot, count, path, NULL );
    hb_xfree( wideRoot );
    if( length == 0 || length >= count )
    {
        hb_xfree( path );
        return FS_ERROR;
    }
    while( length > 1 && path[ length - 1 ] == L'\\' && path[ length - 2 ] != L':' )
        path[ --length ] = 0;
    for( i = 0; i < moduleLength; ++i )
        if( module[ i ] == '/' )
            ++depth;
    dirs = ( HANDLE * ) hb_xgrab( depth * sizeof( HANDLE ) );

    /* Pin each directory against ordinary writes, renames and deletion while
     * opening its child. Open the final file without write/delete sharing. */
    dirs[ held ] = OpenPart( path, HB_TRUE );
    if( dirs[ held ] != INVALID_HANDLE_VALUE )
    {
        ++held;
        if( path[ length - 1 ] != L'\\' )
            path[ length++ ] = L'\\';
        for( i = 0; i < moduleLength; ++i )
        {
            if( module[ i ] == '/' )
            {
                path[ length ] = 0;
                dirs[ held ] = OpenPart( path, HB_TRUE );
                if( dirs[ held ] == INVALID_HANDLE_VALUE )
                    break;
                ++held;
                path[ length++ ] = L'\\';
            }
            else
                path[ length++ ] = ( WCHAR ) module[ i ];
        }
        if( i == moduleLength )
        {
            path[ length ] = 0;
            file = OpenPart( path, HB_FALSE );
        }
    }
    while( held > 0 )
        CloseHandle( dirs[ --held ] );
    hb_xfree( dirs );
    hb_xfree( path );
    return ( HB_FHANDLE ) file;
}
#elif defined( HB_OS_LINUX )
static HB_FHANDLE OpenArtifact( const char * root, char * module )
{
    const int dirFlags = O_PATH | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC;
    char * rootPath = hb_strdup( root ), * part = module, * separator;
    HB_SIZE length = strlen( rootPath );
    int dir, file;
    struct stat info;

    /* Trailing slashes would make open() follow a symlink-to-directory. */
    while( length > 1 && rootPath[ length - 1 ] == '/' )
        rootPath[ --length ] = '\0';
    dir = open( rootPath, dirFlags );
    hb_xfree( rootPath );
    if( dir < 0 )
        return FS_ERROR;
    while( ( separator = strchr( part, '/' ) ) != NULL )
    {
        int child;
        *separator = '\0';
        child = openat( dir, part, dirFlags );
        close( dir );
        if( child < 0 )
            return FS_ERROR;
        dir = child;
        part = separator + 1;
    }
    file = openat( dir, part, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK | O_NOCTTY );
    close( dir );
    if( file >= 0 && ( fstat( file, &info ) < 0 || ! S_ISREG( info.st_mode ) ) )
    {
        close( file );
        file = -1;
    }
    return file;
}
#else
static HB_FHANDLE OpenArtifact( const char * root, char * module )
{
    HB_SYMBOL_UNUSED( root );
    HB_SYMBOL_UNUSED( module );
    return FS_ERROR;
}
#endif

HB_FUNC( HBBRIDGEADDONARTIFACT )
{
    const char * root = hb_parc( 1 );
    char * module = PortablePath( 2, HB_TRUE );
    HB_FHANDLE file = FS_ERROR;
    HB_BOOL readBytes = hb_parl( 3 );

    if( module )
    {
        if( root && *root && strlen( root ) == hb_parclen( 1 ) )
            file = OpenArtifact( root, module );
        hb_xfree( module );
    }
    if( ! readBytes )
        hb_retl( file != FS_ERROR );
    else if( file != FS_ERROR )
    {
        HB_FOFFSET size = hb_fsSeekLarge( file, 0, FS_END );
        if( size > 0 && ( HB_MAXUINT ) size < ( HB_MAXUINT ) HB_SIZE_MAX &&
            hb_fsSeekLarge( file, 0, FS_SET ) == 0 && hb_fsError() == 0 )
        {
            HB_SIZE length = ( HB_SIZE ) size;
            char * bytes = ( char * ) hb_xalloc( length + 1 );
            if( bytes )
            {
                char extra;
                if( hb_fsReadLarge( file, bytes, length ) == length &&
                    hb_fsReadLarge( file, &extra, 1 ) == 0 && hb_fsError() == 0 )
                {
                    bytes[ length ] = '\0';
                    hb_retclen_buffer( bytes, length );
                }
                else
                    hb_xfree( bytes );
            }
        }
    }
    if( file != FS_ERROR )
        hb_fsClose( file );
}
