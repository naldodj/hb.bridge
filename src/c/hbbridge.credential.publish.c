/* Released to Public Domain. Restricted, cooperative credential file publication. */
#if ! defined( _WIN32 ) && ! defined( _GNU_SOURCE )
    #define _GNU_SOURCE
#endif
#include "hbapi.h"
#include "hbapicdp.h"
#include <stddef.h>
#include <string.h>

#if defined( HB_OS_WIN ) && ( defined( HBBRIDGE_CREDENTIAL_UPDATE ) || defined( HBBRIDGE_PUBLISH_TEST ) )
    #define HBBRIDGE_WINDOWS_PUBLISH
    #include <windows.h>
    #include <aclapi.h>
    #if defined( HBBRIDGE_PUBLISH_TEST )
        #include <sddl.h>
    #endif
    #include <wchar.h>
#endif

#if defined( HBBRIDGE_CREDENTIAL_UPDATE ) && \
    ( defined( HBBRIDGE_PUBLISH_PROBE ) || defined( HBBRIDGE_PUBLISH_TEST ) )
    #error Product credential updates cannot include publication probes or test hooks
#endif

#if defined( HB_OS_LINUX ) && ( defined( HBBRIDGE_CREDENTIAL_UPDATE ) || defined( HBBRIDGE_PUBLISH_PROBE ) )
    #define HBBRIDGE_LINUX_PUBLISH
    #include <errno.h>
    #include <fcntl.h>
    #include <linux/fs.h>
    #if defined( HBBRIDGE_CREDENTIAL_UPDATE )
        #include <linux/magic.h>
        #include <sys/vfs.h>
    #endif
    #include <stdio.h>
    #include <stdlib.h>
    #if defined( HBBRIDGE_PUBLISH_TEST )
        #include <signal.h>
    #endif
    #include <sys/file.h>
    #include <sys/ioctl.h>
    #include <sys/random.h>
    #include <sys/stat.h>
    #include <sys/types.h>
    #include <sys/xattr.h>
    #include <unistd.h>
#endif

/* Status 8 means the rename succeeded but directory synchronization failed.
 * Status 10 means the Windows rename succeeded but verification or cleanup failed.
 * A caller must inspect the destination instead of repeating either operation. */
enum
{
    HB_PUBLISH_OK = 0,
    HB_PUBLISH_INVALID = 1,
    HB_PUBLISH_UNSUPPORTED = 2,
    HB_PUBLISH_UNSAFE = 3,
    HB_PUBLISH_CONFLICT = 4,
    HB_PUBLISH_BUSY = 5,
    HB_PUBLISH_IO = 6,
    HB_PUBLISH_CLEANUP = 7,
    HB_PUBLISH_NOT_DURABLE = 8,
    HB_PUBLISH_PRIVILEGE_REQUIRED = 9,
    HB_PUBLISH_UNVERIFIED = 10
};

#define HB_CREDENTIAL_SNAPSHOT_MAX ( 1024 * 1024 )

#if defined( HBBRIDGE_LINUX_PUBLISH )
static void HBBridgePublishWipe( void * buffer, size_t size )
{
    volatile unsigned char * data = ( volatile unsigned char * ) buffer;
    while( size-- > 0 ) *data++ = 0;
}

static int HBBridgePublishCompare( int fd, const unsigned char * expected, size_t size )
{
    unsigned char buffer[ 8192 ];
    size_t offset = 0;
    int status = HB_PUBLISH_OK;

    while( offset < size )
    {
        size_t amount = size - offset < sizeof( buffer ) ? size - offset : sizeof( buffer );
        ssize_t count = pread( fd, buffer, amount, ( off_t ) offset );
        if( count < 0 )
        {
            if( errno == EINTR ) continue;
            status = HB_PUBLISH_IO;
            break;
        }
        if( count == 0 || memcmp( buffer, expected + offset, ( size_t ) count ) != 0 )
        {
            status = HB_PUBLISH_CONFLICT;
            break;
        }
        offset += ( size_t ) count;
    }
    if( status == HB_PUBLISH_OK )
    {
        ssize_t count;
        do
            count = pread( fd, buffer, 1, ( off_t ) size );
        while( count < 0 && errno == EINTR );
        if( count < 0 ) status = HB_PUBLISH_IO;
        else if( count > 0 ) status = HB_PUBLISH_CONFLICT;
    }
    HBBridgePublishWipe( buffer, sizeof( buffer ) );
    return status;
}

static int HBBridgePublishSync( int fd )
{
    int result;
    do
        result = fsync( fd );
    while( result < 0 && errno == EINTR );
    return result;
}

static HB_BOOL HBBridgePublishRandom( unsigned char * output, size_t size )
{
    size_t offset = 0;
    while( offset < size )
    {
        ssize_t count = getrandom( output + offset, size - offset, 0 );
        if( count < 0 && errno == EINTR ) continue;
        if( count <= 0 ) return HB_FALSE;
        offset += ( size_t ) count;
    }
    return HB_TRUE;
}

static HB_BOOL HBBridgePublishSameFile( const struct stat * first, const struct stat * second )
{
    return first->st_dev == second->st_dev && first->st_ino == second->st_ino &&
        first->st_size == second->st_size && first->st_mode == second->st_mode &&
        first->st_uid == second->st_uid && first->st_gid == second->st_gid &&
        first->st_nlink == second->st_nlink &&
        first->st_mtim.tv_sec == second->st_mtim.tv_sec && first->st_mtim.tv_nsec == second->st_mtim.tv_nsec &&
        first->st_ctim.tv_sec == second->st_ctim.tv_sec && first->st_ctim.tv_nsec == second->st_ctim.tv_nsec;
}

static int HBBridgePublishRecheck( int file, int dirfd, const char * name, const struct stat * before )
{
    struct stat current, byName;

    if( fstat( file, &current ) != 0 ) return HB_PUBLISH_IO;
    if( ! HBBridgePublishSameFile( before, &current ) ) return HB_PUBLISH_CONFLICT;
    if( fstatat( dirfd, name, &byName, AT_SYMLINK_NOFOLLOW ) != 0 )
        return errno == ENOENT ? HB_PUBLISH_CONFLICT : HB_PUBLISH_IO;
    return HBBridgePublishSameFile( before, &byName ) ? HB_PUBLISH_OK : HB_PUBLISH_CONFLICT;
}

/* Pin each directory before opening its child. A trusted sticky ancestor
 * permits private subdirectories of /tmp; the publication directory itself
 * must never be group- or other-writable. */
static int HBBridgePublishOpenParent( char * parent )
{
    char * component = parent;
    const int flags = O_PATH | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW;
    int dirfd = open( "/", flags );
    uid_t owner = geteuid();

    while( dirfd >= 0 )
    {
        char * end;
        struct stat info;
        int next;

        while( *component == '/' ) component++;
        if( fstat( dirfd, &info ) != 0 || ( info.st_uid != owner && info.st_uid != 0 ) ||
            ( ( info.st_mode & ( S_IWGRP | S_IWOTH ) ) != 0 &&
                ( ! *component || ( info.st_mode & S_ISVTX ) == 0 ) ) )
            break;
        if( ! *component )
        {
            /* fsync needs a readable handle only for this final directory. */
            next = openat( dirfd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC );
            close( dirfd );
            return next;
        }
        end = strchrnul( component, '/' );
        if( *end ) *end++ = '\0';
        if( ! strcmp( component, ".." ) ) break;
        next = openat( dirfd, component, flags );
        close( dirfd );
        dirfd = next;
        component = end;
    }
    if( dirfd >= 0 ) close( dirfd );
    return -1;
}

#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
/* ext lists trusted.* conditionally. Prove visibility on an unnamed inode
 * under the current mount and credentials before trusting an empty list.
 * user.* and security.* can also be disabled by the mount or kernel. */
static int HBBridgeCredentialWitness( int file, const char * name, int unavailable )
{
    char listed[ sizeof( "security.hbbridge_visibility" ) ];
    size_t length = strlen( name ) + 1;
    ssize_t count;

    if( fsetxattr( file, name, "1", 1, XATTR_CREATE ) != 0 )
        return errno == EPERM || errno == EACCES || errno == EOPNOTSUPP ? unavailable : HB_PUBLISH_IO;
    count = flistxattr( file, listed, sizeof( listed ) );
    if( count != ( ssize_t ) length || memcmp( listed, name, length ) != 0 ) return unavailable;
    return fremovexattr( file, name ) == 0 ? HB_PUBLISH_OK : HB_PUBLISH_IO;
}

static int HBBridgeCredentialAdmitDirectory( int dirfd )
{
    struct statfs fs;
    int file, status;

    if( fstatfs( dirfd, &fs ) != 0 ) return HB_PUBLISH_IO;
    if( fs.f_type != EXT4_SUPER_MAGIC ) return HB_PUBLISH_UNSUPPORTED;
    file = openat( dirfd, ".", O_TMPFILE | O_EXCL | O_RDWR | O_CLOEXEC, 0600 );
    if( file < 0 ) return errno == EOPNOTSUPP || errno == EISDIR ? HB_PUBLISH_UNSUPPORTED : HB_PUBLISH_IO;
    status = HB_PUBLISH_UNSAFE;
    if( flistxattr( file, NULL, 0 ) == 0 )
    {
        status = HBBridgeCredentialWitness( file, "trusted.hbbridge_visibility", HB_PUBLISH_PRIVILEGE_REQUIRED );
        if( status == HB_PUBLISH_OK )
            status = HBBridgeCredentialWitness( file, "user.hbbridge_visibility", HB_PUBLISH_UNSUPPORTED );
        if( status == HB_PUBLISH_OK )
            status = HBBridgeCredentialWitness( file, "security.hbbridge_visibility", HB_PUBLISH_UNSUPPORTED );
        /* With ACL support disabled, Linux returns EOPNOTSUPP for this name. */
        if( status == HB_PUBLISH_OK &&
            ( fgetxattr( file, "system.posix_acl_access", NULL, 0 ) >= 0 || errno != ENODATA ) )
            status = HB_PUBLISH_UNSUPPORTED;
    }
    if( close( file ) != 0 && status == HB_PUBLISH_OK ) status = HB_PUBLISH_IO;
    return status;
}
#endif

static int HBBridgeCredentialDirectory( const char * path, const char ** base, int * dirfd )
{
    const char * slash = strrchr( path, '/' );
    size_t length;
    char * parent;

    if( path[ 0 ] != '/' || ! slash || ! slash[ 1 ] ) return HB_PUBLISH_INVALID;
    *base = slash + 1;
    if( ! strcmp( *base, "." ) || ! strcmp( *base, ".." ) ) return HB_PUBLISH_INVALID;
    length = slash == path ? 1 : ( size_t ) ( slash - path );
    parent = hb_strndup( path, length );
    *dirfd = HBBridgePublishOpenParent( parent );
    hb_xfree( parent );
    if( *dirfd < 0 ) return HB_PUBLISH_UNSAFE;
#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
    {
        int status = HBBridgeCredentialAdmitDirectory( *dirfd );
        if( status != HB_PUBLISH_OK ) { close( *dirfd ); *dirfd = -1; }
        return status;
    }
#else
    return HB_PUBLISH_OK;
#endif
}

/* Inode flags such as nodump do not appear in the extended attribute list.
 * Only the filesystem's extent marker is supported on the test filesystems. */
static HB_BOOL HBBridgeCredentialMetadata( int file, int * flags )
{
#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
    struct fsxattr attributes;
    if( ioctl( file, FS_IOC_FSGETXATTR, &attributes ) != 0 || attributes.fsx_xflags != 0 ||
        attributes.fsx_projid != 0 || attributes.fsx_extsize != 0 || attributes.fsx_cowextsize != 0 )
        return HB_FALSE;
#endif
    return flistxattr( file, NULL, 0 ) == 0 && ioctl( file, FS_IOC_GETFLAGS, flags ) == 0 &&
        ( *flags & ~FS_EXTENT_FL ) == 0;
}

static int HBBridgeCredentialOpenOriginal( int dirfd, const char * base, struct stat * info, int * flags )
{
    struct stat byName;
#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
    struct stat directory;
#endif
    int file;

    if( fstatat( dirfd, base, &byName, AT_SYMLINK_NOFOLLOW ) != 0 || ! S_ISREG( byName.st_mode ) )
        return -1;
#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
    if( ( byName.st_mode & 07777 ) != 0600 || fstat( dirfd, &directory ) != 0 ||
        byName.st_dev != directory.st_dev ) return -1;
#endif
    file = openat( dirfd, base, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK );
    if( file >= 0 && ( fstat( file, info ) != 0 || ! HBBridgePublishSameFile( info, &byName ) ||
        info->st_nlink != 1 || info->st_uid != geteuid() || ( info->st_mode & ( 07000 | S_IWGRP | S_IWOTH ) ) != 0 ||
        ! HBBridgeCredentialMetadata( file, flags ) ) )
    {
        close( file );
        return -1;
    }
    return file;
}

/* Return the bytes only after checking that both the descriptor and its
 * directory entry still identify the same snapshot. No lock or stage is created. */
static int HBBridgeCredentialReadSnapshot( const char * path )
{
    const char * base;
    char * contents = NULL;
    struct stat before;
    size_t offset = 0, size = 0;
    int dirfd = -1, file = -1, flags;
    int status = HBBridgeCredentialDirectory( path, &base, &dirfd );

    if( status != HB_PUBLISH_OK ) return status;
    file = HBBridgeCredentialOpenOriginal( dirfd, base, &before, &flags );
    if( file < 0 ) { status = HB_PUBLISH_UNSAFE; goto cleanup; }
    if( before.st_size <= 0 || before.st_size > HB_CREDENTIAL_SNAPSHOT_MAX )
    {
        status = HB_PUBLISH_INVALID;
        goto cleanup;
    }
    size = ( size_t ) before.st_size;
    contents = ( char * ) hb_xgrab( size + 1 );
    while( offset < size )
    {
        ssize_t count = read( file, contents + offset, size - offset );
        if( count < 0 && errno == EINTR ) continue;
        if( count <= 0 )
        {
            status = count == 0 ? HB_PUBLISH_CONFLICT : HB_PUBLISH_IO;
            goto cleanup;
        }
        offset += ( size_t ) count;
    }
#if defined( HBBRIDGE_PUBLISH_TEST )
    if( getenv( "HBBRIDGE_TEST_SNAPSHOT_PAUSE_BEFORE_RECHECK" ) ) raise( SIGSTOP );
#endif
    status = HBBridgePublishRecheck( file, dirfd, base, &before );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    contents[ size ] = '\0';
    hb_retclen_buffer( contents, size );
    contents = NULL;
cleanup:
    if( contents ) { HBBridgePublishWipe( contents, offset ); hb_xfree( contents ); }
    if( file >= 0 ) close( file );
    close( dirfd );
    return status;
}

static int HBBridgePublishLinux( const char * path, const unsigned char * expected, size_t expectedSize,
    const unsigned char * replacement, size_t replacementSize )
{
    const char * base;
    const char hex[] = "0123456789abcdef";
    const char lockSuffix[] = ".hbbridge.lock";
    const char stagePrefix[] = ".hbbridge-stage-";
    unsigned char random[ 16 ] = { 0 };
    char stageName[ sizeof( stagePrefix ) + 32 ] = { 0 };
    char * lockName = NULL;
    size_t baseLength, index, offset = 0;
    struct stat original, staging, lockInfo;
    int dirfd = -1, file = -1, lock = -1, stage = -1, originalFlags, stageFlags, status, check;
    HB_BOOL stageExists = HB_FALSE;

    /* A successfully written INI must remain readable for the next update. */
    if( expectedSize > HB_CREDENTIAL_SNAPSHOT_MAX || replacementSize > HB_CREDENTIAL_SNAPSHOT_MAX )
        return HB_PUBLISH_INVALID;
    status = HBBridgeCredentialDirectory( path, &base, &dirfd );
    if( status != HB_PUBLISH_OK ) return status;
    status = HB_PUBLISH_IO;
    baseLength = strlen( base );
    if( baseLength > ( size_t ) -1 - sizeof( lockSuffix ) ) { status = HB_PUBLISH_INVALID; goto cleanup; }
    lockName = ( char * ) hb_xgrab( baseLength + sizeof( lockSuffix ) );
    memcpy( lockName, base, baseLength );
    memcpy( lockName + baseLength, lockSuffix, sizeof( lockSuffix ) );

    lock = openat( dirfd, lockName, O_RDWR | O_CREAT | O_CLOEXEC | O_NOFOLLOW, 0600 );
    if( lock < 0 || fstat( lock, &lockInfo ) != 0 || ! S_ISREG( lockInfo.st_mode ) ||
        lockInfo.st_nlink != 1 || lockInfo.st_uid != geteuid() ||
        ( lockInfo.st_mode & ( S_IRWXG | S_IRWXO ) ) != 0 )
    {
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
    if( flock( lock, LOCK_EX | LOCK_NB ) != 0 )
    {
        status = errno == EWOULDBLOCK || errno == EAGAIN ? HB_PUBLISH_BUSY : HB_PUBLISH_IO;
        goto cleanup;
    }
    check = HBBridgePublishRecheck( lock, dirfd, lockName, &lockInfo );
    if( check != HB_PUBLISH_OK ) { status = check; goto cleanup; }
    file = HBBridgeCredentialOpenOriginal( dirfd, base, &original, &originalFlags );
    if( file < 0 )
    {
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
    if( original.st_size < 0 || ( unsigned long long ) original.st_size != ( unsigned long long ) expectedSize )
    {
        status = HB_PUBLISH_CONFLICT;
        goto cleanup;
    }
    check = HBBridgePublishCompare( file, expected, expectedSize );
    if( check != HB_PUBLISH_OK ) { status = check; goto cleanup; }
    if( ! HBBridgePublishRandom( random, sizeof( random ) ) ) goto cleanup;
    memcpy( stageName, stagePrefix, sizeof( stagePrefix ) - 1 );
    for( index = 0; index < sizeof( random ); index++ )
    {
        stageName[ sizeof( stagePrefix ) - 1 + index * 2 ] = hex[ random[ index ] >> 4 ];
        stageName[ sizeof( stagePrefix ) + index * 2 ] = hex[ random[ index ] & 15 ];
    }
    stage = openat( dirfd, stageName, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0600 );
    if( stage < 0 ) goto cleanup;
    stageExists = HB_TRUE;
    if( fstat( stage, &staging ) != 0 || ! S_ISREG( staging.st_mode ) || staging.st_nlink != 1 ||
        ( staging.st_mode & ( S_IRWXG | S_IRWXO ) ) != 0 || ! HBBridgeCredentialMetadata( stage, &stageFlags ) )
    {
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
    while( offset < replacementSize )
    {
        ssize_t count = write( stage, replacement + offset, replacementSize - offset );
        if( count < 0 && errno == EINTR ) continue;
        if( count <= 0 ) goto cleanup;
        offset += ( size_t ) count;
    }
    if( ( staging.st_uid != original.st_uid || staging.st_gid != original.st_gid ) &&
        fchown( stage, original.st_uid, original.st_gid ) != 0 ) goto cleanup;
    if( fchmod( stage, original.st_mode & 0777 ) != 0 || HBBridgePublishSync( stage ) != 0 ||
        fstat( stage, &staging ) != 0 || staging.st_uid != original.st_uid || staging.st_gid != original.st_gid ||
        ( staging.st_mode & 07777 ) != ( original.st_mode & 07777 ) ) goto cleanup;
    if( ! HBBridgeCredentialMetadata( stage, &stageFlags ) || stageFlags != originalFlags )
    {
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
#if defined( HBBRIDGE_PUBLISH_TEST )
    if( getenv( "HBBRIDGE_TEST_PUBLISH_PAUSE_BEFORE_RECHECK" ) ) raise( SIGSTOP );
#endif
    check = HBBridgePublishRecheck( file, dirfd, base, &original );
    if( check == HB_PUBLISH_OK ) check = HBBridgePublishCompare( file, expected, expectedSize );
    if( check != HB_PUBLISH_OK ) { status = check; goto cleanup; }
#if defined( HBBRIDGE_PUBLISH_TEST )
    if( getenv( "HBBRIDGE_TEST_PUBLISH_BEFORE_RENAME" ) ) goto cleanup;
#endif
#if defined( HBBRIDGE_CREDENTIAL_UPDATE )
    check = HBBridgePublishRecheck( stage, dirfd, stageName, &staging );
    if( check != HB_PUBLISH_OK ) { status = check; goto cleanup; }
    if( ! HBBridgeCredentialMetadata( file, &originalFlags ) || ! HBBridgeCredentialMetadata( stage, &stageFlags ) ||
        originalFlags != stageFlags )
    {
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
#endif
    /* Cooperating writers keep this sidecar locked through rename. */
    check = HBBridgePublishRecheck( file, dirfd, base, &original );
    if( check == HB_PUBLISH_OK ) check = HBBridgePublishRecheck( lock, dirfd, lockName, &lockInfo );
    if( check != HB_PUBLISH_OK ) { status = check; goto cleanup; }
    if( renameat( dirfd, stageName, dirfd, base ) != 0 ) goto cleanup;
    stageExists = HB_FALSE;
#if defined( HBBRIDGE_PUBLISH_TEST )
    if( getenv( "HBBRIDGE_TEST_PUBLISH_DIRSYNC_FAIL" ) )
    {
        status = HB_PUBLISH_NOT_DURABLE;
        goto cleanup;
    }
#endif
    status = HBBridgePublishSync( dirfd ) == 0 ? HB_PUBLISH_OK : HB_PUBLISH_NOT_DURABLE;
cleanup:
    if( stage >= 0 ) close( stage );
    if( stageExists && unlinkat( dirfd, stageName, 0 ) != 0 ) status = HB_PUBLISH_CLEANUP;
    if( file >= 0 ) close( file );
    if( lock >= 0 ) close( lock );
    if( dirfd >= 0 ) close( dirfd );
    if( lockName ) hb_xfree( lockName );
    HBBridgePublishWipe( random, sizeof( random ) );
    return status;
}
#endif

#if defined( HBBRIDGE_WINDOWS_PUBLISH )
static WCHAR * HBBridgePublishWindowsPath( const char * path, size_t size )
{
    WCHAR * wide;
    int wideSize;

    if( ! path || size == 0 || strlen( path ) != size || ! hb_cdpUTF8Validate( path, size ) )
        return NULL;
    wideSize = MultiByteToWideChar( CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0 );
    if( wideSize == 0 ) return NULL;
    wide = ( WCHAR * ) hb_xgrab( ( size_t ) wideSize * sizeof( WCHAR ) );
    if( MultiByteToWideChar( CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, wideSize ) != wideSize )
    {
        hb_xfree( wide );
        return NULL;
    }
    return wide;
}

typedef struct { const char * stage; DWORD code; char comparison[ 128 ]; } HB_AUDIT_DIAGNOSTIC;

static void HBBridgeAuditDiagnostic( HB_AUDIT_DIAGNOSTIC * detail, const char * stage, DWORD code )
{
    if( detail ) { detail->stage = stage; detail->code = code; }
}

#if defined( HBBRIDGE_PUBLISH_TEST )
/* Reading the SACL is necessary but not sufficient for safe publication. */
static int HBBridgeInspectSecurity( HANDLE file, PSECURITY_DESCRIPTOR * capture, HB_AUDIT_DIAGNOSTIC * detail )
{
    PSECURITY_DESCRIPTOR descriptor = NULL;
    PACL dacl = NULL, sacl = NULL;
    PSID owner = NULL, group = NULL;
    BOOL present = FALSE, defaulted = FALSE;
    DWORD result;
    int status = HB_PUBLISH_IO;
    result = GetSecurityInfo( file, SE_FILE_OBJECT,
        OWNER_SECURITY_INFORMATION | GROUP_SECURITY_INFORMATION | DACL_SECURITY_INFORMATION | SACL_SECURITY_INFORMATION,
        &owner, &group, &dacl, &sacl, &descriptor );
    if( result != ERROR_SUCCESS || ! descriptor || ! IsValidSecurityDescriptor( descriptor ) ||
        ! owner || ! IsValidSid( owner ) || ! group || ! IsValidSid( group ) ||
        ( dacl && ! IsValidAcl( dacl ) ) ||
        ! GetSecurityDescriptorSacl( descriptor, &present, &sacl, &defaulted ) ||
        ( present && sacl && ! IsValidAcl( sacl ) ) )
    {
        HBBridgeAuditDiagnostic( detail, result ? "inspect.GetSecurityInfo" : "inspect.validateDescriptor", result );
        goto cleanup;
    }
    status = HB_PUBLISH_OK;
    if( capture )
    {
        *capture = descriptor;
        descriptor = NULL;
    }
cleanup:
    if( descriptor ) LocalFree( descriptor );
    return status;
}

#endif

static int HBBridgeInspectStreams( HANDLE file, DWORD unsupportedAttributes, HB_AUDIT_DIAGNOSTIC * detail )
{
    BY_HANDLE_FILE_INFORMATION info;
    unsigned char * data = NULL;
    DWORD capacity = 4096, offset = 0, streams = 0;
    int status = HB_PUBLISH_INVALID;

    if( ! GetFileInformationByHandle( file, &info ) )
    {
        HBBridgeAuditDiagnostic( detail, "inspect.GetFileInformationByHandle", GetLastError() );
        status = HB_PUBLISH_IO;
        goto cleanup;
    }
    if( info.nNumberOfLinks != 1 || ( info.dwFileAttributes & unsupportedAttributes ) != 0 )
    {
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
    for( ;; )
    {
        DWORD error;
        data = ( unsigned char * ) hb_xgrab( capacity );
        memset( data, 0, capacity );
        if( GetFileInformationByHandleEx( file, FileStreamInfo, data, capacity ) ) break;
        error = GetLastError();
        hb_xfree( data );
        data = NULL;
        if( ( error != ERROR_MORE_DATA && error != ERROR_INSUFFICIENT_BUFFER ) || capacity >= 4194304 )
        {
            HBBridgeAuditDiagnostic( detail, "inspect.FileStreamInfo", error );
            status = HB_PUBLISH_IO;
            goto cleanup;
        }
        capacity *= 2;
    }
    for( ;; )
    {
        FILE_STREAM_INFO * entry;
        size_t header = offsetof( FILE_STREAM_INFO, StreamName );
        DWORD next;
        if( offset > capacity || capacity - offset < header )
        {
            status = HB_PUBLISH_IO;
            goto cleanup;
        }
        entry = ( FILE_STREAM_INFO * ) ( data + offset );
        next = entry->NextEntryOffset;
        if( entry->StreamNameLength > capacity - offset - header ||
            ( next && ( next < header || next > capacity - offset ||
                entry->StreamNameLength > next - header ) ) )
        {
            status = HB_PUBLISH_IO;
            goto cleanup;
        }
        streams++;
        if( streams != 1 || entry->StreamNameLength != sizeof( L"::$DATA" ) - sizeof( wchar_t ) ||
            wmemcmp( entry->StreamName, L"::$DATA", 7 ) != 0 )
        {
            status = HB_PUBLISH_UNSAFE;
            goto cleanup;
        }
        if( next == 0 ) break;
        offset += next;
    }
    status = streams == 1 ? HB_PUBLISH_OK : HB_PUBLISH_UNSAFE;
cleanup:
    if( data ) hb_xfree( data );
    return status;
}

enum { HB_METADATA_STREAMS, HB_METADATA_SECURITY, HB_METADATA_COMBINED };

static HB_BOOL HBBridgeDrivePath( const WCHAR * path )
{
    return ( ( path[ 0 ] >= L'A' && path[ 0 ] <= L'Z' ) || ( path[ 0 ] >= L'a' && path[ 0 ] <= L'z' ) ) &&
        path[ 1 ] == L':' && ( path[ 2 ] == L'\\' || path[ 2 ] == L'/' ) && ! wcschr( path + 2, L':' );
}

#if defined( HBBRIDGE_PUBLISH_TEST )
static int HBBridgeInspectWindowsFile( WCHAR * path, int mode, HB_AUDIT_DIAGNOSTIC * detail )
{
    const DWORD flags = FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS;
    DWORD access = FILE_READ_ATTRIBUTES, share = FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE;
    DWORD error;
    HANDLE file = INVALID_HANDLE_VALUE;
    HB_BOOL missingPrivilege = HB_FALSE;
    int status = HB_PUBLISH_INVALID;

    if( ! path ) return status;
    if( mode == HB_METADATA_COMBINED )
    {
        /* The combined probe accepts an ordinary drive-qualified path to its unnamed stream. */
        if( ! HBBridgeDrivePath( path ) ) return status;
        access |= FILE_READ_DATA;
        share = FILE_SHARE_READ;
    }
    if( mode != HB_METADATA_STREAMS ) access |= READ_CONTROL | ACCESS_SYSTEM_SECURITY;
    file = CreateFileW( path, access, share, NULL, OPEN_EXISTING, flags, NULL );
    if( file == INVALID_HANDLE_VALUE && mode == HB_METADATA_COMBINED && GetLastError() == ERROR_PRIVILEGE_NOT_HELD )
    {
        /* No initial handle was obtained. Gather only refusal evidence on the fallback handle. */
        missingPrivilege = HB_TRUE;
        file = CreateFileW( path, FILE_READ_ATTRIBUTES | FILE_READ_DATA, share, NULL, OPEN_EXISTING, flags, NULL );
    }
    if( file == INVALID_HANDLE_VALUE )
    {
        error = GetLastError();
        HBBridgeAuditDiagnostic( detail, "inspect.CreateFileW", error );
        if( error == ERROR_PRIVILEGE_NOT_HELD ) return HB_PUBLISH_PRIVILEGE_REQUIRED;
        if( error == ERROR_SHARING_VIOLATION ) return HB_PUBLISH_BUSY;
        return HB_PUBLISH_IO;
    }
    if( mode == HB_METADATA_COMBINED )
    {
        if( GetFileType( file ) != FILE_TYPE_DISK )
            status = HB_PUBLISH_UNSAFE;
        else
            status = HBBridgeInspectStreams( file, ~( FILE_ATTRIBUTE_NORMAL | FILE_ATTRIBUTE_ARCHIVE ), detail );
        if( status == HB_PUBLISH_OK )
            status = missingPrivilege ? HB_PUBLISH_PRIVILEGE_REQUIRED : HBBridgeInspectSecurity( file, NULL, detail );
    }
    else
        status = mode == HB_METADATA_SECURITY ? HBBridgeInspectSecurity( file, NULL, detail ) :
            HBBridgeInspectStreams( file, FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DIRECTORY, detail );
    CloseHandle( file );
    return status;
}

static void HBBridgeWindowsProbeResult( int mode )
{
    WCHAR * wide = HBBridgePublishWindowsPath( hb_parc( 1 ), hb_parclen( 1 ) );
    int status = HBBridgeInspectWindowsFile( wide, mode, NULL );
    if( wide ) hb_xfree( wide );
    hb_retni( status );
}

HB_FUNC( HBBRIDGECREDENTIALSACLPROBE )
{
    HBBridgeWindowsProbeResult( HB_METADATA_SECURITY );
}

HB_FUNC( HBBRIDGECREDENTIALSTREAMPROBE )
{
    HBBridgeWindowsProbeResult( HB_METADATA_STREAMS );
}

HB_FUNC( HBBRIDGECREDENTIALMETADATAPROBE )
{
    HBBridgeWindowsProbeResult( HB_METADATA_COMBINED );
}

#endif

#define HB_AUDIT_REQUIRE( condition, stageName, errorCode ) \
    do { if( !( condition ) ) { HBBridgeAuditDiagnostic( detail, stageName, errorCode ); goto cleanup; } } while( 0 )

/* Publication requires a stable, caller-controlled directory tree. */
static PSECURITY_DESCRIPTOR HBBridgeAuditDescriptor( HANDLE file, HB_BOOL ordinary )
{
    const SECURITY_INFORMATION parts = OWNER_SECURITY_INFORMATION | GROUP_SECURITY_INFORMATION |
        DACL_SECURITY_INFORMATION | SACL_SECURITY_INFORMATION | ( ordinary ? BACKUP_SECURITY_INFORMATION : 0 );
    PSECURITY_DESCRIPTOR descriptor;
    DWORD needed = 0, used = 0;
    if( GetKernelObjectSecurity( file, parts, NULL, 0, &needed ) ||
        GetLastError() != ERROR_INSUFFICIENT_BUFFER || ! needed || needed > 262144 ) return NULL;
    descriptor = ( PSECURITY_DESCRIPTOR ) LocalAlloc( LPTR, needed );
    if( ! descriptor ) return NULL;
    if( ! GetKernelObjectSecurity( file, parts, descriptor, needed, &used ) || used != needed ||
        ! IsValidSecurityDescriptor( descriptor ) )
    {
        LocalFree( descriptor );
        return NULL;
    }
    return descriptor;
}

/* Compare security contents, not self-relative offsets, ACL free space or
 * alignment padding between components. ACE order and ACE bytes are significant. */
static const char * HBBridgeAuditCompareACL( PACL a, PACL b, DWORD * differingACE )
{
    DWORD i;
    if( ! a || ! b ) return a == b ? NULL : "null";
    if( ! IsValidAcl( a ) || ! IsValidAcl( b ) ) return "invalid";
    if( a->AclRevision != b->AclRevision ) return "revision";
    if( a->AceCount != b->AceCount ) return "count";
    for( i = 0; i < a->AceCount; ++i )
    {
        ACE_HEADER * x, * y;
        if( ! GetAce( a, i, ( void ** ) &x ) || ! GetAce( b, i, ( void ** ) &y ) ||
            x->AceSize != y->AceSize || memcmp( x, y, x->AceSize ) != 0 )
        {
            *differingACE = i;
            return "ace";
        }
    }
    return NULL;
}

static HB_BOOL HBBridgeAuditSameDescriptor( PSECURITY_DESCRIPTOR a, PSECURITY_DESCRIPTOR b,
    const char * phase, HB_AUDIT_DIAGNOSTIC * detail )
{
    SECURITY_DESCRIPTOR_CONTROL ca = 0, cb = 0;
    DWORD ra, rb, which, index = 0;
    UCHAR rma, rmb;
    PSID sa, sb;
    PACL aa, ab;
    BOOL pa, pb, da, db;
    const char * component = "descriptor", * difference = NULL;

    if( ! IsValidSecurityDescriptor( a ) || ! IsValidSecurityDescriptor( b ) ||
        ! GetSecurityDescriptorControl( a, &ca, &ra ) || ! GetSecurityDescriptorControl( b, &cb, &rb ) ) goto mismatch;
    component = "revision";
    if( ra != rb ) goto mismatch;
    /* Control includes owner/group defaulting, ACL presence/defaulting,
     * protected and inheritance flags. Only absolute vs relative is layout. */
    if( ( ca ^ cb ) & ~SE_SELF_RELATIVE )
    {
#if defined( HBBRIDGE_PUBLISH_TEST )
        hb_snprintf( detail->comparison, sizeof( detail->comparison ), "%s.control.expected%04X.actual%04X",
            phase, ( unsigned ) ca, ( unsigned ) cb );
#else
        hb_snprintf( detail->comparison, sizeof( detail->comparison ), "%s.control", phase );
#endif
        goto report;
    }
    component = "rmControl";
    if( ( ca & SE_RM_CONTROL_VALID ) && ( GetSecurityDescriptorRMControl( a, &rma ) != ERROR_SUCCESS ||
        GetSecurityDescriptorRMControl( b, &rmb ) != ERROR_SUCCESS || rma != rmb ) ) goto mismatch;
    for( which = 0; which < 2; ++which )
    {
        component = which ? "group" : "owner";
        if( which ? ! GetSecurityDescriptorGroup( a, &sa, &da ) || ! GetSecurityDescriptorGroup( b, &sb, &db ) :
            ! GetSecurityDescriptorOwner( a, &sa, &da ) || ! GetSecurityDescriptorOwner( b, &sb, &db ) ) goto mismatch;
        if( da != db || ( ! sa || ! sb ? sa != sb : ! EqualSid( sa, sb ) ) ) goto mismatch;
    }
    for( which = 0; which < 2; ++which )
    {
        component = which ? "sacl" : "dacl";
        if( which ? ! GetSecurityDescriptorSacl( a, &pa, &aa, &da ) || ! GetSecurityDescriptorSacl( b, &pb, &ab, &db ) :
            ! GetSecurityDescriptorDacl( a, &pa, &aa, &da ) || ! GetSecurityDescriptorDacl( b, &pb, &ab, &db ) )
            goto mismatch;
        if( pa != pb ) goto mismatch;
        if( pa )
        {
            if( da != db ) goto mismatch;
            difference = HBBridgeAuditCompareACL( aa, ab, &index );
            if( difference ) goto mismatch;
        }
    }
    return HB_TRUE;
mismatch:
#if defined( HBBRIDGE_PUBLISH_TEST )
    if( difference && strcmp( difference, "ace" ) == 0 )
        hb_snprintf( detail->comparison, sizeof( detail->comparison ), "%s.%s.ace%lu", phase, component, ( unsigned long ) index );
    else
#endif
        hb_snprintf( detail->comparison, sizeof( detail->comparison ), "%s.%s%s%s",
            phase, component, difference ? "." : "", difference ? difference : "" );
report:
    HBBridgeAuditDiagnostic( detail, detail->comparison, 0 );
    return HB_FALSE;
}

#if defined( HBBRIDGE_PUBLISH_TEST )
/* Exercise the same comparator with Win32-parsed synthetic descriptors.
 * The second self-relative descriptor deliberately has different offsets. */
HB_FUNC( HBBRIDGECREDENTIALDESCRIPTORFIXTURE )
{
    HB_AUDIT_DIAGNOSTIC detail = { "fixture.parse", 0, { 0 } };
    PSECURITY_DESCRIPTOR a = NULL, b = NULL;
    SECURITY_DESCRIPTOR_RELATIVE * shifted = NULL;
    const size_t header = sizeof( SECURITY_DESCRIPTOR_RELATIVE ), gap = sizeof( DWORD );
    DWORD size = 0;
    WORD flag = ( WORD ) hb_parni( 3 );
    const char * first = hb_parc( 1 ), * second = hb_parc( 2 );
    if( ! first || ! second || ( flag & ~( SE_OWNER_DEFAULTED | SE_GROUP_DEFAULTED | SE_DACL_DEFAULTED |
        SE_SACL_DEFAULTED | SE_DACL_AUTO_INHERITED | SE_SACL_AUTO_INHERITED ) ) ) goto cleanup;
    if( ! ConvertStringSecurityDescriptorToSecurityDescriptorA( first, SDDL_REVISION_1, &a, NULL ) ||
        ! ConvertStringSecurityDescriptorToSecurityDescriptorA( second, SDDL_REVISION_1, &b, &size ) ||
        size < header || size > 262144 ) goto cleanup;
    shifted = ( SECURITY_DESCRIPTOR_RELATIVE * ) hb_xgrabz( size + gap );
    memcpy( shifted, b, header );
    memcpy( ( BYTE * ) shifted + header + gap, ( BYTE * ) b + header, size - header );
    if( shifted->Owner ) shifted->Owner += ( DWORD ) gap;
    if( shifted->Group ) shifted->Group += ( DWORD ) gap;
    if( shifted->Dacl ) shifted->Dacl += ( DWORD ) gap;
    if( shifted->Sacl ) shifted->Sacl += ( DWORD ) gap;
    shifted->Control ^= flag;
    if( HBBridgeAuditSameDescriptor( a, shifted, "compare", &detail ) ) detail.stage = "equal";
cleanup:
    if( shifted ) hb_xfree( shifted );
    if( b ) LocalFree( b );
    if( a ) LocalFree( a );
    hb_retc( detail.stage );
}

#endif

static HB_BOOL HBBridgeAuditSameFile( const BY_HANDLE_FILE_INFORMATION * a, const BY_HANDLE_FILE_INFORMATION * b )
{
    return a->dwVolumeSerialNumber == b->dwVolumeSerialNumber &&
        a->nFileIndexHigh == b->nFileIndexHigh && a->nFileIndexLow == b->nFileIndexLow;
}

static int HBBridgeAuditCompareBytes( HANDLE file, const char * expected, DWORD length,
    const char * phase, HB_AUDIT_DIAGNOSTIC * detail )
{
    BYTE buffer[ 8192 ];
    DWORD offset = 0, count, error = ERROR_SUCCESS;
    LARGE_INTEGER zero;
    int status = HB_PUBLISH_IO;
    zero.QuadPart = 0;
    if( ! SetFilePointerEx( file, zero, NULL, FILE_BEGIN ) ) error = GetLastError();
    else for( ;; )
    {
        DWORD amount = length - offset;
        if( amount > sizeof( buffer ) ) amount = sizeof( buffer );
        if( ! ReadFile( file, buffer, amount ? amount : 1, &count, NULL ) )
        {
            error = GetLastError();
            break;
        }
        if( ! amount || ! count || memcmp( buffer, expected + offset, count ) != 0 )
        {
            status = ! amount && ! count ? HB_PUBLISH_OK : HB_PUBLISH_CONFLICT;
            break;
        }
        offset += count;
    }
    SecureZeroMemory( buffer, sizeof( buffer ) );
    if( status != HB_PUBLISH_OK ) HBBridgeAuditDiagnostic( detail, phase, error );
    return status;
}

static int HBBridgeCheckHandlePath( HANDLE file, const WCHAR * path, HB_AUDIT_DIAGNOSTIC * detail )
{
    WCHAR resolved[ MAX_PATH + 4 ];
    const DWORD capacity = sizeof( resolved ) / sizeof( resolved[ 0 ] );
    DWORD size = GetFinalPathNameByHandleW( file, resolved, capacity, FILE_NAME_NORMALIZED | VOLUME_NAME_DOS );
    if( ! size )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.finalPath", GetLastError() );
        return HB_PUBLISH_IO;
    }
    if( size >= capacity || size <= 4 || wmemcmp( resolved, L"\\\\?\\", 4 ) != 0 ||
        CompareStringOrdinal( path, -1, resolved + 4, -1, TRUE ) != CSTR_EQUAL )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.pathAlias", 0 );
        return HB_PUBLISH_UNSAFE;
    }
    return HB_PUBLISH_OK;
}

/* Admit only basic discretionary and audit ACEs in the supported file profile.
 * A backup-information query also exposes special SACL entries such as labels. */
static HB_BOOL HBBridgePublishACL( PACL acl, HB_BOOL audit )
{
    DWORD i;
    if( ! acl || ! IsValidAcl( acl ) ) return HB_FALSE;
    for( i = 0; i < acl->AceCount; ++i )
    {
        ACE_HEADER * ace;
        if( ! GetAce( acl, i, ( void ** ) &ace ) || ( ace->AceFlags & INHERITED_ACE ) ||
            ( audit ? ace->AceType != SYSTEM_AUDIT_ACE_TYPE :
                ace->AceType != ACCESS_ALLOWED_ACE_TYPE && ace->AceType != ACCESS_DENIED_ACE_TYPE ) )
            return HB_FALSE;
    }
    return HB_TRUE;
}

static HB_BOOL HBBridgeProtectedACLs( PSECURITY_DESCRIPTOR descriptor )
{
    const SECURITY_DESCRIPTOR_CONTROL mask = SE_DACL_PROTECTED | SE_SACL_PROTECTED;
    SECURITY_DESCRIPTOR_CONTROL control;
    DWORD revision;
    PACL acl;
    BOOL present, defaulted;
    return GetSecurityDescriptorControl( descriptor, &control, &revision ) && ( control & mask ) == mask &&
        GetSecurityDescriptorDacl( descriptor, &present, &acl, &defaulted ) && present && HBBridgePublishACL( acl, HB_FALSE ) &&
        GetSecurityDescriptorSacl( descriptor, &present, &acl, &defaulted ) && present && HBBridgePublishACL( acl, HB_TRUE );
}

typedef struct
{
    HANDLE file;
    WCHAR path[ MAX_PATH ];
    BY_HANDLE_FILE_INFORMATION info;
} HB_PUBLISH_LOCK;

#if defined( HBBRIDGE_PUBLISH_TEST )
static const char s_lockMarker[] = "hbBridge NTFS publish fixture lock\r\n";
#else
static const char s_lockMarker[] = "hbBridge NTFS publish lock\r\n";
#endif

static int HBBridgeNTFSLock( const WCHAR * path, HB_PUBLISH_LOCK * lock, HB_BOOL ordinary,
    HB_AUDIT_DIAGNOSTIC * detail );
static int HBBridgeRecheckLock( HB_PUBLISH_LOCK * lock, HB_AUDIT_DIAGNOSTIC * detail );

static int HBBridgeReplaceNTFS( WCHAR * path, HANDLE original, const char * originalBytes, DWORD originalSize,
    const char * replacement, DWORD replacementSize, HB_PUBLISH_LOCK * strictLock, HB_AUDIT_DIAGNOSTIC * detail )
{
    /* FileRenameInfoEx is value 22; older SDK target levels hide its enum
     * and DWORD Flags member. The remaining layout matches FILE_RENAME_INFO. */
    typedef struct { DWORD flags; HANDLE root; DWORD nameBytes; WCHAR name[ 1 ]; } HB_RENAME_EX;
    const DWORD share = FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE;
    const DWORD access = GENERIC_READ | READ_CONTROL | ACCESS_SYSTEM_SECURITY;
    SECURITY_ATTRIBUTES attributes = { sizeof( SECURITY_ATTRIBUTES ), NULL, FALSE };
    FILE_DISPOSITION_INFO disposition = { TRUE };
    BY_HANDLE_FILE_INFORMATION prior, staged, observed;
    PSECURITY_DESCRIPTOR source = NULL, stageSD = NULL, finalSD = NULL, observedSD = NULL;
    DWORD count = 0, revision, result;
    SECURITY_DESCRIPTOR creation;
    const SECURITY_DESCRIPTOR_CONTROL protectedACLs = SE_DACL_PROTECTED | SE_SACL_PROTECTED;
    PACL dacl = NULL, sacl = NULL;
    BOOL present = FALSE, defaulted = FALSE;
    SECURITY_DESCRIPTOR_CONTROL control;
    WCHAR filesystem[ 32 ];
    HANDLE stage = INVALID_HANDLE_VALUE, check = INVALID_HANDLE_VALUE;
    size_t chars = wcslen( path ), bytes = chars * sizeof( WCHAR );
    WCHAR * stagePath = NULL;
    HB_RENAME_EX * rename = NULL;
    DWORD renameSize;
    HB_BOOL published = HB_FALSE;
    HB_BOOL ordinary = strictLock != NULL;
    int status = HB_PUBLISH_IO;

    HB_AUDIT_REQUIRE( chars < 32760, "replace.pathLength", 0 );
    HB_AUDIT_REQUIRE( GetVolumeInformationByHandleW( original, NULL, 0, NULL, NULL, NULL, filesystem, 32 ),
        "replace.volumeInfo", GetLastError() );
    HB_AUDIT_REQUIRE( wcscmp( filesystem, L"NTFS" ) == 0, "replace.requiresNTFS", 0 );
    if( ordinary )
    {
        status = HBBridgeCheckHandlePath( original, path, detail );
        if( status != HB_PUBLISH_OK ) goto cleanup;
    }
    HBBridgeAuditDiagnostic( detail, "replace.sourceStreams", 0 );
    status = HBBridgeInspectStreams( original, ~( FILE_ATTRIBUTE_NORMAL | FILE_ATTRIBUTE_ARCHIVE ), detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    status = HBBridgeAuditCompareBytes( original, originalBytes, originalSize, "publish.expectedBytes", detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    status = HB_PUBLISH_IO;
    HB_AUDIT_REQUIRE( GetFileInformationByHandle( original, &prior ), "replace.sourceInfo", GetLastError() );
    HB_AUDIT_REQUIRE( prior.nFileIndexHigh || prior.nFileIndexLow, "replace.sourceIdentity", 0 );
    source = HBBridgeAuditDescriptor( original, ordinary );
    HB_AUDIT_REQUIRE( source, "replace.sourceDescriptor", GetLastError() );
    HB_AUDIT_REQUIRE( GetSecurityDescriptorControl( source, &control, &revision ), "replace.getControl", GetLastError() );
    if( ordinary && ! HBBridgeProtectedACLs( source ) )
    {
        HBBridgeAuditDiagnostic( detail, "publish.protectedACLs", 0 );
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
    HB_AUDIT_REQUIRE( ( control & SE_DACL_PROTECTED ) && ( control & SE_SACL_PROTECTED ), "replace.protectedACLs", 0 );
    /* The creating token supplies owner/group,
     * both captured ACLs are protected, and the audit ACL is set by handle.
     * The complete effective descriptor must still match before writing. */
    HB_AUDIT_REQUIRE( InitializeSecurityDescriptor( &creation, SECURITY_DESCRIPTOR_REVISION ),
        "replace.initializeStageSD", GetLastError() );
    HB_AUDIT_REQUIRE( GetSecurityDescriptorDacl( source, &present, &dacl, &defaulted ) && present && dacl &&
        SetSecurityDescriptorDacl( &creation, TRUE, dacl, defaulted ), "replace.prepareDacl", GetLastError() );
    HB_AUDIT_REQUIRE( GetSecurityDescriptorSacl( source, &present, &sacl, &defaulted ) && present && sacl &&
        SetSecurityDescriptorSacl( &creation, TRUE, sacl, defaulted ), "replace.prepareSacl", GetLastError() );
    HB_AUDIT_REQUIRE( SetSecurityDescriptorControl( &creation, protectedACLs, protectedACLs ),
        "replace.protectStageACLs", GetLastError() );
    attributes.lpSecurityDescriptor = &creation;
    if( ordinary )
    {
        status = HBBridgeNTFSLock( path, strictLock, HB_TRUE, detail );
        if( status != HB_PUBLISH_OK ) goto cleanup;
        status = HB_PUBLISH_IO;
    }
    stagePath = ( WCHAR * ) hb_xgrab( bytes + sizeof( L".stage" ) );
    memcpy( stagePath, path, bytes );
    memcpy( stagePath + chars, L".stage", sizeof( L".stage" ) );
    stage = CreateFileW( stagePath, access | GENERIC_WRITE | DELETE, FILE_SHARE_READ, &attributes, CREATE_NEW,
        FILE_FLAG_OPEN_REPARSE_POINT | FILE_ATTRIBUTE_NORMAL, NULL );
    HB_AUDIT_REQUIRE( stage != INVALID_HANDLE_VALUE, "replace.createStage", GetLastError() );
    result = SetSecurityInfo( stage, SE_FILE_OBJECT, SACL_SECURITY_INFORMATION | PROTECTED_SACL_SECURITY_INFORMATION,
        NULL, NULL, NULL, sacl );
    HB_AUDIT_REQUIRE( result == ERROR_SUCCESS, "replace.setStageSacl", result );
    stageSD = HBBridgeAuditDescriptor( stage, ordinary );
    HB_AUDIT_REQUIRE( stageSD, "replace.stageDescriptor", GetLastError() );
    if( ! HBBridgeAuditSameDescriptor( source, stageSD, "replace.stageDescriptor", detail ) ) goto cleanup;
    HB_AUDIT_REQUIRE( WriteFile( stage, replacement, replacementSize, &count, NULL ) &&
        count == replacementSize, "replace.writeStage", GetLastError() );
    HB_AUDIT_REQUIRE( FlushFileBuffers( stage ), "replace.flushStage", GetLastError() );
    if( HBBridgeAuditCompareBytes( stage, replacement, replacementSize, "replace.stageBytes", detail )
        != HB_PUBLISH_OK ) goto cleanup;
    HB_AUDIT_REQUIRE( HBBridgeInspectStreams( stage, ~( FILE_ATTRIBUTE_NORMAL | FILE_ATTRIBUTE_ARCHIVE ), detail )
        == HB_PUBLISH_OK, "replace.stageStreams", 0 );
    HB_AUDIT_REQUIRE( GetFileInformationByHandle( stage, &staged ), "replace.stageInfo", GetLastError() );
    HB_AUDIT_REQUIRE( ( staged.nFileIndexHigh || staged.nFileIndexLow ) &&
        ! HBBridgeAuditSameFile( &prior, &staged ), "replace.stageIdentity", 0 );
    check = CreateFileW( path, ordinary ? access : GENERIC_READ, share, NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, NULL );
    HB_AUDIT_REQUIRE( check != INVALID_HANDLE_VALUE, "replace.preflightOpen", GetLastError() );
    HB_AUDIT_REQUIRE( GetFileInformationByHandle( check, &observed ), "replace.preflightInfo", GetLastError() );
    if( ! HBBridgeAuditSameFile( &prior, &observed ) )
    {
        HBBridgeAuditDiagnostic( detail, "replace.preflightIdentity", 0 );
        status = HB_PUBLISH_CONFLICT;
        goto cleanup;
    }
    status = HBBridgeAuditCompareBytes( check, originalBytes, originalSize, "replace.preflightSnapshot", detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    if( ordinary )
    {
        status = HBBridgeCheckHandlePath( check, path, detail );
        if( status != HB_PUBLISH_OK ) goto cleanup;
        HBBridgeAuditDiagnostic( detail, "replace.preflightStreams", 0 );
        status = HBBridgeInspectStreams( check, ~( FILE_ATTRIBUTE_NORMAL | FILE_ATTRIBUTE_ARCHIVE ), detail );
        if( status != HB_PUBLISH_OK ) goto cleanup;
        status = HB_PUBLISH_IO;
        observedSD = HBBridgeAuditDescriptor( check, HB_TRUE );
        HB_AUDIT_REQUIRE( observedSD, "replace.preflightDescriptor", GetLastError() );
        status = HB_PUBLISH_CONFLICT;
        if( prior.dwFileAttributes != observed.dwFileAttributes )
        {
            HBBridgeAuditDiagnostic( detail, "replace.preflightAttributes", 0 );
            goto cleanup;
        }
        if( ! HBBridgeAuditSameDescriptor( source, observedSD, "replace.preflightDescriptor", detail ) ) goto cleanup;
    }
    status = HB_PUBLISH_IO;
    HB_AUDIT_REQUIRE( CloseHandle( check ), "cleanup.preflight", GetLastError() );
    check = INVALID_HANDLE_VALUE;

    renameSize = ( DWORD ) ( offsetof( HB_RENAME_EX, name ) + bytes + sizeof( WCHAR ) );
    rename = ( HB_RENAME_EX * ) hb_xgrabz( renameSize );
    rename->flags = 0x1 | 0x2; /* REPLACE_IF_EXISTS | POSIX_SEMANTICS */
    rename->nameBytes = ( DWORD ) bytes;
    memcpy( rename->name, path, bytes );
    if( ordinary )
    {
        status = HBBridgeCheckHandlePath( stage, stagePath, detail );
        if( status == HB_PUBLISH_OK ) status = HBBridgeRecheckLock( strictLock, detail );
        if( status != HB_PUBLISH_OK ) goto cleanup;
        status = HB_PUBLISH_IO;
    }
    HB_AUDIT_REQUIRE( SetFileInformationByHandle( stage, ( FILE_INFO_BY_HANDLE_CLASS ) 22,
        rename, renameSize ), "replace.FileRenameInfoEx", GetLastError() );
    published = HB_TRUE;
    if( HBBridgeAuditCompareBytes( original, originalBytes, originalSize, "published.originalReader", detail )
        != HB_PUBLISH_OK ) goto cleanup;
    check = CreateFileW( path, access, share, NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, NULL );
    HB_AUDIT_REQUIRE( check != INVALID_HANDLE_VALUE, "published.open", GetLastError() );
    HB_AUDIT_REQUIRE( GetFileInformationByHandle( check, &observed ) && HBBridgeAuditSameFile( &staged, &observed ),
        "published.identityAndBytes", 0 );
    if( HBBridgeAuditCompareBytes( check, replacement, replacementSize, "published.identityAndBytes", detail )
        != HB_PUBLISH_OK ) goto cleanup;
    if( ordinary )
    {
        if( HBBridgeCheckHandlePath( check, path, detail ) != HB_PUBLISH_OK ) goto cleanup;
        HBBridgeAuditDiagnostic( detail, "published.streams", 0 );
        if( HBBridgeInspectStreams( check, ~( FILE_ATTRIBUTE_NORMAL | FILE_ATTRIBUTE_ARCHIVE ), detail ) != HB_PUBLISH_OK )
            goto cleanup;
    }
    finalSD = HBBridgeAuditDescriptor( check, ordinary );
    HB_AUDIT_REQUIRE( finalSD, "published.descriptor", GetLastError() );
    if( ! HBBridgeAuditSameDescriptor( source, finalSD, "published.descriptor", detail ) ) goto cleanup;
    HBBridgeAuditDiagnostic( detail, "complete", 0 );
    status = HB_PUBLISH_OK;
cleanup:
    if( check != INVALID_HANDLE_VALUE && ! CloseHandle( check ) )
    {
        HBBridgeAuditDiagnostic( detail, "cleanup.check", GetLastError() );
        status = HB_PUBLISH_CLEANUP;
    }
    if( stage != INVALID_HANDLE_VALUE )
    {
        if( ! published && ! SetFileInformationByHandle( stage, FileDispositionInfo, &disposition, sizeof( disposition ) ) )
        {
            HBBridgeAuditDiagnostic( detail, "cleanup.stage", GetLastError() );
            status = HB_PUBLISH_CLEANUP;
        }
        if( ! CloseHandle( stage ) )
        {
            HBBridgeAuditDiagnostic( detail, "cleanup.stageClose", GetLastError() );
            status = HB_PUBLISH_CLEANUP;
        }
    }
    if( rename ) hb_xfree( rename );
    if( stagePath ) hb_xfree( stagePath );
    if( finalSD ) LocalFree( finalSD );
    if( observedSD ) LocalFree( observedSD );
    if( stageSD ) LocalFree( stageSD );
    if( source ) LocalFree( source );
    return published && status != HB_PUBLISH_OK ? HB_PUBLISH_UNVERIFIED : status;
}

#if defined( HBBRIDGE_PUBLISH_TEST )
static int HBBridgeCheckAuditFixture( WCHAR * path, const char * contents, DWORD length, const char * replacement,
    DWORD replacementSize, HB_BOOL seedOnly, HB_BOOL * created, HB_AUDIT_DIAGNOSTIC * detail )
{
    HB_BOOL protectedOriginal = seedOnly || replacement != NULL;
    SECURITY_ATTRIBUTES attributes = { sizeof( SECURITY_ATTRIBUTES ), NULL, FALSE };
    const DWORD security = SACL_SECURITY_INFORMATION | PROTECTED_SACL_SECURITY_INFORMATION;
    PSECURITY_DESCRIPTOR supplied = NULL, first = NULL, last = NULL;
    PACL source = NULL, before = NULL, after = NULL;
    SYSTEM_AUDIT_ACE * ace;
    BOOL present, defaulted;
    SECURITY_DESCRIPTOR_CONTROL control;
    DWORD revision, written, result;
    HANDLE file = INVALID_HANDLE_VALUE;
    int status = HB_PUBLISH_IO;

    HB_AUDIT_REQUIRE( ConvertStringSecurityDescriptorToSecurityDescriptorW(
        protectedOriginal ? L"D:P(A;;FA;;;OW)(A;;FA;;;SY)S:P(AU;SA;0x1;;;WD)" : L"S:P(AU;SA;0x1;;;WD)",
        SDDL_REVISION_1, &supplied, NULL ), "fixture.parseSDDL", GetLastError() );
    HB_AUDIT_REQUIRE( GetSecurityDescriptorSacl( supplied, &present, &source, &defaulted ),
        "fixture.GetSecurityDescriptorSacl", GetLastError() );
    HB_AUDIT_REQUIRE( present && source, "fixture.sourceSACL", 0 );
    attributes.lpSecurityDescriptor = supplied;
    file = CreateFileW( path, GENERIC_WRITE | READ_CONTROL | ACCESS_SYSTEM_SECURITY | ( protectedOriginal ? GENERIC_READ : 0 ),
        protectedOriginal ? FILE_SHARE_READ | FILE_SHARE_DELETE : 0, protectedOriginal ? &attributes : NULL, CREATE_NEW,
        FILE_FLAG_OPEN_REPARSE_POINT | FILE_ATTRIBUTE_NORMAL, NULL );
    HB_AUDIT_REQUIRE( file != INVALID_HANDLE_VALUE, "fixture.CreateFileW", GetLastError() );
    *created = HB_TRUE;
    HB_AUDIT_REQUIRE( WriteFile( file, contents, length, &written, NULL ),
        "fixture.WriteFile", GetLastError() );
    HB_AUDIT_REQUIRE( written == length, "fixture.shortWrite", 0 );
    result = SetSecurityInfo( file, SE_FILE_OBJECT, security, NULL, NULL, NULL, source );
    HB_AUDIT_REQUIRE( result == ERROR_SUCCESS, "fixture.SetSecurityInfo", result );
    result = GetSecurityInfo( file, SE_FILE_OBJECT, SACL_SECURITY_INFORMATION | ( seedOnly ? DACL_SECURITY_INFORMATION : 0 ),
        NULL, NULL, NULL, &before, &first );
    HB_AUDIT_REQUIRE( result == ERROR_SUCCESS, "before.GetSecurityInfo", result );
    HB_AUDIT_REQUIRE( before && IsValidAcl( before ), "before.validSACL", 0 );
    HB_AUDIT_REQUIRE( GetSecurityDescriptorControl( first, &control, &revision ), "before.getControl", GetLastError() );
    HB_AUDIT_REQUIRE( control & SE_SACL_PROTECTED, "before.protected", 0 );
    HB_AUDIT_REQUIRE( before->AceCount == 1, "before.aceCount", 0 );
    HB_AUDIT_REQUIRE( GetAce( before, 0, ( void ** ) &ace ), "before.GetAce", GetLastError() );
    HB_AUDIT_REQUIRE( ace->Header.AceType == SYSTEM_AUDIT_ACE_TYPE, "before.auditType", 0 );
    HB_AUDIT_REQUIRE( ace->Header.AceFlags == SUCCESSFUL_ACCESS_ACE_FLAG, "before.auditFlags", 0 );
    HB_AUDIT_REQUIRE( ace->Mask == FILE_READ_DATA, "before.auditMask", 0 );
    HB_AUDIT_REQUIRE( IsWellKnownSid( &ace->SidStart, WinWorldSid ), "before.auditTrustee", 0 );
    if( seedOnly )
    {
        HB_AUDIT_REQUIRE( control & SE_DACL_PROTECTED, "before.protectedDacl", 0 );
        HB_AUDIT_REQUIRE( FlushFileBuffers( file ), "fixture.flush", GetLastError() );
        HBBridgeAuditDiagnostic( detail, "complete", 0 );
        status = HB_PUBLISH_OK;
        goto cleanup;
    }
    if( replacement )
    {
        status = HBBridgeReplaceNTFS( path, file, contents, length, replacement, replacementSize, NULL, detail );
        goto cleanup;
    }
    CloseHandle( file );
    file = INVALID_HANDLE_VALUE;
    HBBridgeAuditDiagnostic( detail, "inspect.metadata", 0 );
    status = HBBridgeInspectWindowsFile( path, HB_METADATA_COMBINED, detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    status = HB_PUBLISH_IO;
    file = CreateFileW( path, READ_CONTROL | ACCESS_SYSTEM_SECURITY, FILE_SHARE_READ, NULL, OPEN_EXISTING,
        FILE_FLAG_OPEN_REPARSE_POINT, NULL );
    HB_AUDIT_REQUIRE( file != INVALID_HANDLE_VALUE, "after.CreateFileW", GetLastError() );
    result = GetSecurityInfo( file, SE_FILE_OBJECT, SACL_SECURITY_INFORMATION, NULL, NULL, NULL, &after, &last );
    HB_AUDIT_REQUIRE( result == ERROR_SUCCESS, "after.GetSecurityInfo", result );
    HB_AUDIT_REQUIRE( after && IsValidAcl( after ), "after.validSACL", 0 );
    HB_AUDIT_REQUIRE( GetSecurityDescriptorControl( last, &control, &revision ), "after.getControl", GetLastError() );
    HB_AUDIT_REQUIRE( control & SE_SACL_PROTECTED, "after.protected", 0 );
    HB_AUDIT_REQUIRE( before->AclSize == after->AclSize, "after.aclSize", 0 );
    HB_AUDIT_REQUIRE( memcmp( before, after, before->AclSize ) == 0, "after.aclBytes", 0 );
    HBBridgeAuditDiagnostic( detail, "complete", 0 );
    status = HB_PUBLISH_OK;
cleanup:
    if( file != INVALID_HANDLE_VALUE ) CloseHandle( file );
    if( last ) LocalFree( last );
    if( first ) LocalFree( first );
    if( supplied ) LocalFree( supplied );
    return status;
}

#endif

typedef struct
{
    HANDLE token;
    TOKEN_PRIVILEGES previous;
    BOOL impersonated, adjusted;
} HB_AUDIT_TOKEN;

/* Enable the audit privilege only on a private thread token. */
static int HBBridgeAuditEnter( HB_AUDIT_TOKEN * scope, HB_AUDIT_DIAGNOSTIC * detail )
{
    TOKEN_PRIVILEGES requested;
    DWORD size, error;
    int status = HB_PUBLISH_IO;
    if( OpenThreadToken( GetCurrentThread(), TOKEN_QUERY, TRUE, &scope->token ) )
    {
        HBBridgeAuditDiagnostic( detail, "token.alreadyImpersonating", 0 );
        goto cleanup;
    }
    error = GetLastError();
    HB_AUDIT_REQUIRE( error == ERROR_NO_TOKEN, "token.queryOriginal", error );
    HB_AUDIT_REQUIRE( ImpersonateSelf( SecurityImpersonation ), "token.ImpersonateSelf", GetLastError() );
    scope->impersonated = TRUE;
    HB_AUDIT_REQUIRE( OpenThreadToken( GetCurrentThread(), TOKEN_QUERY | TOKEN_ADJUST_PRIVILEGES, TRUE,
        &scope->token ),
        "token.OpenThreadToken", GetLastError() );
    HB_AUDIT_REQUIRE( LookupPrivilegeValueW( NULL, L"SeSecurityPrivilege", &requested.Privileges[ 0 ].Luid ),
        "token.LookupPrivilegeValueW", GetLastError() );
    requested.PrivilegeCount = 1;
    requested.Privileges[ 0 ].Attributes = SE_PRIVILEGE_ENABLED;
    SetLastError( ERROR_SUCCESS );
    scope->adjusted = AdjustTokenPrivileges( scope->token, FALSE, &requested, sizeof( scope->previous ),
        &scope->previous, &size );
    error = GetLastError();
    HB_AUDIT_REQUIRE( scope->adjusted, "token.AdjustTokenPrivileges", error );
    if( error == ERROR_NOT_ALL_ASSIGNED ) status = HB_PUBLISH_PRIVILEGE_REQUIRED;
    HB_AUDIT_REQUIRE( error == ERROR_SUCCESS, "token.enablePrivilege", error );
    status = HB_PUBLISH_OK;
cleanup:
    return status;
}

static HB_BOOL HBBridgeAuditLeave( HB_AUDIT_TOKEN * scope, HB_AUDIT_DIAGNOSTIC * detail )
{
    HB_BOOL ok = HB_TRUE;
    if( scope->adjusted && scope->previous.PrivilegeCount > 0 )
    {
        SetLastError( ERROR_SUCCESS );
        if( ! AdjustTokenPrivileges( scope->token, FALSE, &scope->previous, 0, NULL, NULL ) ||
            GetLastError() != ERROR_SUCCESS )
        {
            HBBridgeAuditDiagnostic( detail, "token.restorePrivilege", GetLastError() );
            ok = HB_FALSE;
        }
    }
    if( scope->token && ! CloseHandle( scope->token ) )
    {
        HBBridgeAuditDiagnostic( detail, "token.close", GetLastError() );
        ok = HB_FALSE;
    }
    if( scope->impersonated && ! RevertToSelf() )
    {
        HBBridgeAuditDiagnostic( detail, "token.RevertToSelf", GetLastError() );
        ok = HB_FALSE;
    }
    return ok;
}

/* Attribute checks reject observed reparse ancestors in a stable tree. */
static int HBBridgeSnapshotAncestors( WCHAR * path, HB_AUDIT_DIAGNOSTIC * detail )
{
    WCHAR * part = path + 3, * slash;
    DWORD attributes;
    while( ( slash = wcschr( part, L'\\' ) ) != NULL )
    {
        if( slash == part || slash[ -1 ] == L'.' || slash[ -1 ] == L' ' ) return HB_PUBLISH_INVALID;
        *slash = L'\0';
        attributes = GetFileAttributesW( path );
        *slash = L'\\';
        if( attributes == INVALID_FILE_ATTRIBUTES )
        {
            HBBridgeAuditDiagnostic( detail, "snapshot.ancestorAttributes", GetLastError() );
            return HB_PUBLISH_IO;
        }
        if( !( attributes & FILE_ATTRIBUTE_DIRECTORY ) || ( attributes & FILE_ATTRIBUTE_REPARSE_POINT ) )
        {
            HBBridgeAuditDiagnostic( detail, "snapshot.ancestorType", 0 );
            return HB_PUBLISH_UNSAFE;
        }
        part = slash + 1;
    }
    return HB_PUBLISH_OK;
}

#if defined( HBBRIDGE_PUBLISH_TEST )
static int HBBridgeSnapshotFixturePath( WCHAR * path, HB_AUDIT_DIAGNOSTIC * detail )
{
    WCHAR root[] = L"A:\\";
    WCHAR * part, * slash;
    if( ! path || ! HBBridgeDrivePath( path ) || wcslen( path ) >= MAX_PATH ) return HB_PUBLISH_INVALID;
    for( part = path + 2; *part; ++part ) if( *part == L'/' ) *part = L'\\';
    slash = wcsrchr( path, L'\\' );
    if( slash <= path + 2 || wcscmp( slash + 1, L"hbbridge-ntfs-snapshot.ini" ) != 0 ) return HB_PUBLISH_INVALID;
    root[ 0 ] = path[ 0 ];
    if( GetDriveTypeW( root ) != DRIVE_FIXED )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.drive", 0 );
        return HB_PUBLISH_UNSUPPORTED;
    }
    return HBBridgeSnapshotAncestors( path, detail );
}

#endif

static HB_BOOL HBBridgeSnapshotDeviceName( const WCHAR * part, const WCHAR * end )
{
    const WCHAR * stem = part;
    size_t length;
    while( stem < end && *stem != L'.' ) ++stem;
    while( stem > part && stem[ -1 ] == L' ' ) --stem;
    length = ( size_t ) ( stem - part );
    if( length == 3 )
        return CompareStringOrdinal( part, 3, L"CON", 3, TRUE ) == CSTR_EQUAL ||
            CompareStringOrdinal( part, 3, L"PRN", 3, TRUE ) == CSTR_EQUAL ||
            CompareStringOrdinal( part, 3, L"AUX", 3, TRUE ) == CSTR_EQUAL ||
            CompareStringOrdinal( part, 3, L"NUL", 3, TRUE ) == CSTR_EQUAL;
    if( length == 4 && ( ( part[ 3 ] >= L'0' && part[ 3 ] <= L'9' ) ||
        part[ 3 ] == 0x00B9 || part[ 3 ] == 0x00B2 || part[ 3 ] == 0x00B3 ) )
        return CompareStringOrdinal( part, 3, L"COM", 3, TRUE ) == CSTR_EQUAL ||
            CompareStringOrdinal( part, 3, L"LPT", 3, TRUE ) == CSTR_EQUAL;
    return ( length == 6 && CompareStringOrdinal( part, 6, L"CONIN$", 6, TRUE ) == CSTR_EQUAL ) ||
        ( length == 7 && CompareStringOrdinal( part, 7, L"CONOUT$", 7, TRUE ) == CSTR_EQUAL );
}

static int HBBridgeSnapshotINIPath( WCHAR * path, HB_AUDIT_DIAGNOSTIC * detail )
{
    const WCHAR devicePrefix[] = L"\\Device\\";
    const size_t prefixLength = sizeof( devicePrefix ) / sizeof( devicePrefix[ 0 ] ) - 1;
    WCHAR drive[] = L"A:", root[] = L"A:\\", mapping[ 1024 ];
    const WCHAR * part, * end;
    size_t length;

    if( ! path || ! HBBridgeDrivePath( path ) || path[ 2 ] != L'\\' ) return HB_PUBLISH_INVALID;
    length = wcslen( path );
    if( length < 8 || length >= MAX_PATH || CompareStringOrdinal( path + length - 4, 4,
        L".ini", 4, TRUE ) != CSTR_EQUAL ) return HB_PUBLISH_INVALID;
    part = path + 3;
    for( end = part; ; ++end )
    {
        if( *end == L'\\' || *end == L'\0' )
        {
            if( end == part || end[ -1 ] == L'.' || end[ -1 ] == L' ' ||
                HBBridgeSnapshotDeviceName( part, end ) ) return HB_PUBLISH_INVALID;
            if( *end == L'\0' ) break;
            part = end + 1;
        }
        else if( *end < 32 || wcschr( L"<>:\"/|?*", *end ) ) return HB_PUBLISH_INVALID;
    }
    if( end - part <= 4 ) return HB_PUBLISH_INVALID;

    drive[ 0 ] = root[ 0 ] = path[ 0 ];
    if( GetDriveTypeW( root ) != DRIVE_FIXED )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.drive", 0 );
        return HB_PUBLISH_UNSUPPORTED;
    }
    if( ! QueryDosDeviceW( drive, mapping, sizeof( mapping ) / sizeof( mapping[ 0 ] ) ) )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.driveMapping", GetLastError() );
        return HB_PUBLISH_IO;
    }
    /* The first mapping is current. A drive substitution maps to another path. */
    if( wcsncmp( mapping, devicePrefix, prefixLength ) != 0 ||
        ! mapping[ prefixLength ] || wcschr( mapping + prefixLength, L'\\' ) )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.driveAlias", 0 );
        return HB_PUBLISH_UNSUPPORTED;
    }
    return HBBridgeSnapshotAncestors( path, detail );
}

typedef struct
{
    BY_HANDLE_FILE_INFORMATION info;
    FILE_BASIC_INFO basic;
    PSECURITY_DESCRIPTOR descriptor;
} HB_SNAPSHOT_META;

static int HBBridgeSnapshotMetadata( HANDLE file, HB_SNAPSHOT_META * meta, HB_AUDIT_DIAGNOSTIC * detail )
{
    int status;
    HBBridgeAuditDiagnostic( detail, "snapshot.streams", 0 );
    status = HBBridgeInspectStreams( file, ~( FILE_ATTRIBUTE_ARCHIVE | FILE_ATTRIBUTE_NORMAL ), detail );
    if( status != HB_PUBLISH_OK ) return status;
    if( ! GetFileInformationByHandle( file, &meta->info ) ||
        ! GetFileInformationByHandleEx( file, FileBasicInfo, &meta->basic, sizeof( meta->basic ) ) )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.fileInfo", GetLastError() );
        return HB_PUBLISH_IO;
    }
    if( !( meta->info.nFileIndexHigh || meta->info.nFileIndexLow ) || meta->info.nNumberOfLinks != 1 ||
        ( meta->basic.FileAttributes & ~( FILE_ATTRIBUTE_ARCHIVE | FILE_ATTRIBUTE_NORMAL ) ) )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.fileType", 0 );
        return HB_PUBLISH_UNSAFE;
    }
    if( meta->info.nFileSizeHigh || ! meta->info.nFileSizeLow || meta->info.nFileSizeLow > HB_CREDENTIAL_SNAPSHOT_MAX )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.size", 0 );
        return HB_PUBLISH_UNSAFE;
    }
#if defined( HBBRIDGE_PUBLISH_TEST )
    return HBBridgeInspectSecurity( file, &meta->descriptor, detail );
#else
    meta->descriptor = HBBridgeAuditDescriptor( file, HB_TRUE );
    if( ! meta->descriptor )
    {
        DWORD error = GetLastError();
        HBBridgeAuditDiagnostic( detail, "snapshot.descriptor", error );
        return error == ERROR_PRIVILEGE_NOT_HELD ? HB_PUBLISH_PRIVILEGE_REQUIRED : HB_PUBLISH_IO;
    }
    if( ! HBBridgeProtectedACLs( meta->descriptor ) )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.protectedACLs", 0 );
        return HB_PUBLISH_UNSAFE;
    }
    return HB_PUBLISH_OK;
#endif
}

/* Capture bytes only from the handle inspected on both sides of the read.
 * The caller transfers ownership to Harbour after releasing the token. */
static int HBBridgeReadNTFSSnapshot( const WCHAR * path, HB_BOOL verifyPath, char ** contents, DWORD * length,
    HB_AUDIT_DIAGNOSTIC * detail )
{
    HB_SNAPSHOT_META before = { 0 }, after = { 0 };
    WCHAR filesystem[ 32 ];
    HANDLE file;
    DWORD offset = 0, count = 0, error;
    int status = HB_PUBLISH_IO;
    file = CreateFileW( path, GENERIC_READ | ACCESS_SYSTEM_SECURITY, FILE_SHARE_READ, NULL, OPEN_EXISTING,
        FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, NULL );
    if( file == INVALID_HANDLE_VALUE )
    {
        error = GetLastError();
        HBBridgeAuditDiagnostic( detail, "snapshot.open", error );
        if( error == ERROR_PRIVILEGE_NOT_HELD ) return HB_PUBLISH_PRIVILEGE_REQUIRED;
        return error == ERROR_SHARING_VIOLATION ? HB_PUBLISH_BUSY : HB_PUBLISH_IO;
    }
    if( GetFileType( file ) != FILE_TYPE_DISK )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.disk", 0 );
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
    HB_AUDIT_REQUIRE( GetVolumeInformationByHandleW( file, NULL, 0, NULL, NULL, NULL, filesystem, 32 ),
        "snapshot.volume", GetLastError() );
    if( wcscmp( filesystem, L"NTFS" ) != 0 )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.requiresNTFS", 0 );
        status = HB_PUBLISH_UNSUPPORTED;
        goto cleanup;
    }
    status = HBBridgeSnapshotMetadata( file, &before, detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    if( verifyPath )
    {
        status = HBBridgeCheckHandlePath( file, path, detail );
        if( status != HB_PUBLISH_OK ) goto cleanup;
    }
    *length = before.info.nFileSizeLow;
    *contents = ( char * ) hb_xgrab( *length + 1 );
    status = HB_PUBLISH_IO;
    while( offset < *length )
    {
        HB_AUDIT_REQUIRE( ReadFile( file, *contents + offset, *length - offset, &count, NULL ),
            "snapshot.read", GetLastError() );
        if( count == 0 ) break;
        offset += count;
    }
    HB_AUDIT_REQUIRE( ReadFile( file, *contents + *length, 1, &count, NULL ), "snapshot.eof", GetLastError() );
    if( count || offset != *length )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.lengthChanged", 0 );
        status = HB_PUBLISH_CONFLICT;
        goto cleanup;
    }
    status = HBBridgeSnapshotMetadata( file, &after, detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    HBBridgeAuditDiagnostic( detail, "snapshot.metadataChanged", 0 );
    status = HB_PUBLISH_CONFLICT;
    if( ! HBBridgeAuditSameFile( &before.info, &after.info ) || before.info.nFileSizeLow != after.info.nFileSizeLow ||
        before.basic.FileAttributes != after.basic.FileAttributes ||
        before.basic.CreationTime.QuadPart != after.basic.CreationTime.QuadPart ||
        before.basic.ChangeTime.QuadPart != after.basic.ChangeTime.QuadPart ||
        before.basic.LastWriteTime.QuadPart != after.basic.LastWriteTime.QuadPart ||
        ! HBBridgeAuditSameDescriptor( before.descriptor, after.descriptor, "snapshot.descriptorChanged", detail ) )
        goto cleanup;
    ( *contents )[ *length ] = '\0';
    HBBridgeAuditDiagnostic( detail, "complete", 0 );
    status = HB_PUBLISH_OK;
cleanup:
    if( after.descriptor ) LocalFree( after.descriptor );
    if( before.descriptor ) LocalFree( before.descriptor );
    if( ! CloseHandle( file ) )
    {
        HBBridgeAuditDiagnostic( detail, "snapshot.close", GetLastError() );
        status = HB_PUBLISH_IO;
    }
    return status;
}

static int HBBridgeNTFSPath( WCHAR * path, HB_BOOL ordinary, HB_AUDIT_DIAGNOSTIC * detail )
{
#if defined( HBBRIDGE_PUBLISH_TEST )
    if( ! ordinary ) return HBBridgeSnapshotFixturePath( path, detail );
#else
    HB_SYMBOL_UNUSED( ordinary );
#endif
    return HBBridgeSnapshotINIPath( path, detail );
}

static int HBBridgeNTFSEnter( WCHAR * path, HB_BOOL ordinary,
    HB_AUDIT_TOKEN * scope, HB_AUDIT_DIAGNOSTIC * detail )
{
    WCHAR root[] = L"A:\\", filesystem[ 32 ];
    int status = HBBridgeNTFSPath( path, ordinary, detail );
    if( status != HB_PUBLISH_OK ) return status;
    if( wcslen( path ) + wcslen( L".hbbridge.lock" ) >= MAX_PATH ) return HB_PUBLISH_INVALID;
    status = HBBridgeAuditEnter( scope, detail );
    if( status != HB_PUBLISH_OK ) return status;
    root[ 0 ] = path[ 0 ];
    if( ! GetVolumeInformationW( root, NULL, 0, NULL, NULL, NULL, filesystem, 32 ) )
    {
        HBBridgeAuditDiagnostic( detail, "publish.volume", GetLastError() );
        return HB_PUBLISH_IO;
    }
    if( wcscmp( filesystem, L"NTFS" ) != 0 )
    {
        HBBridgeAuditDiagnostic( detail, "publish.requiresNTFS", 0 );
        return HB_PUBLISH_UNSUPPORTED;
    }
    return HB_PUBLISH_OK;
}

static int HBBridgeNTFSSnapshot( HB_BOOL ordinary, HB_AUDIT_DIAGNOSTIC * detail )
{
    HB_AUDIT_TOKEN scope = { 0 };
    WCHAR * path = HBBridgePublishWindowsPath( hb_parc( 1 ), hb_parclen( 1 ) );
    char * contents = NULL;
    DWORD length = 0;
    int status;
#if defined( HBBRIDGE_PUBLISH_TEST )
    status = HBBridgeNTFSPath( path, ordinary, detail );
    if( status == HB_PUBLISH_OK ) status = HBBridgeAuditEnter( &scope, detail );
#else
    status = HBBridgeNTFSEnter( path, ordinary, &scope, detail );
#endif
    if( status == HB_PUBLISH_OK ) status = HBBridgeReadNTFSSnapshot( path, ordinary, &contents, &length, detail );
    if( ! HBBridgeAuditLeave( &scope, detail ) ) status = HB_PUBLISH_IO;
    if( path ) hb_xfree( path );
    if( status == HB_PUBLISH_OK ) hb_retclen_buffer( contents, length );
    else if( contents ) { SecureZeroMemory( contents, length + 1 ); hb_xfree( contents ); }
    return status;
}

#if defined( HBBRIDGE_PUBLISH_TEST )
static void HBBridgeNTFSSnapshotProbe( HB_BOOL ordinary )
{
    HB_AUDIT_DIAGNOSTIC detail = { "snapshot.path", 0, { 0 } };
    int status = HB_PUBLISH_INVALID;
    if( hb_pcount() == 4 && HB_ISBYREF( 2 ) && HB_ISBYREF( 3 ) && HB_ISBYREF( 4 ) )
        status = HBBridgeNTFSSnapshot( ordinary, &detail );
    hb_storni( status, 2 );
    hb_storc( detail.stage, 3 );
    hb_stornint( ( HB_MAXINT ) detail.code, 4 );
    if( status != HB_PUBLISH_OK ) hb_ret();
}

HB_FUNC( HBBRIDGECREDENTIALNTFSSNAPSHOT )
{
    HBBridgeNTFSSnapshotProbe( HB_FALSE );
}

HB_FUNC( HBBRIDGECREDENTIALNTFSINISNAPSHOT )
{
    HBBridgeNTFSSnapshotProbe( HB_TRUE );
}

static void HBBridgeNTFSSeed( HB_BOOL ordinary )
{
    HB_AUDIT_DIAGNOSTIC detail = { "fixture.arguments", 0, { 0 } };
    HB_AUDIT_TOKEN scope = { 0 };
    WCHAR * path = HBBridgePublishWindowsPath( hb_parc( 1 ), hb_parclen( 1 ) );
    WCHAR * slash = path ? wcsrchr( path, L'\\' ) : NULL;
    HB_SIZE length = hb_parclen( 2 );
    HANDLE parent = INVALID_HANDLE_VALUE;
    HB_BOOL created = HB_FALSE;
    int status = HB_PUBLISH_INVALID;
    if( hb_pcount() == 5 && length && length <= HB_CREDENTIAL_SNAPSHOT_MAX &&
        HB_ISBYREF( 3 ) && HB_ISBYREF( 4 ) && HB_ISBYREF( 5 ) &&
        ( ! ordinary || ( slash && slash - path > 2 && wcscmp( slash + 1, L"hbbridge-ntfs-publication.ini" ) == 0 ) ) )
        status = HBBridgeNTFSEnter( path, ordinary, &scope, &detail );
    if( ordinary && status == HB_PUBLISH_OK )
    {
        *slash = L'\0';
        parent = CreateFileW( path, FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL,
            OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT, NULL );
        if( parent == INVALID_HANDLE_VALUE )
        {
            HBBridgeAuditDiagnostic( &detail, "fixture.openParent", GetLastError() );
            status = HB_PUBLISH_IO;
        }
        else status = HBBridgeCheckHandlePath( parent, path, &detail );
        *slash = L'\\';
    }
    if( status == HB_PUBLISH_OK )
        status = HBBridgeCheckAuditFixture( path, hb_parc( 2 ), ( DWORD ) length, NULL, 0, HB_TRUE, &created, &detail );
    if( parent != INVALID_HANDLE_VALUE && ! CloseHandle( parent ) )
    {
        HBBridgeAuditDiagnostic( &detail, "cleanup.parent", GetLastError() );
        status = HB_PUBLISH_CLEANUP;
    }
    if( ! HBBridgeAuditLeave( &scope, &detail ) ) status = HB_PUBLISH_IO;
    if( path ) hb_xfree( path );
    hb_storl( created, 3 );
    hb_storc( detail.stage, 4 );
    hb_stornint( ( HB_MAXINT ) detail.code, 5 );
    hb_retni( status );
}

HB_FUNC( HBBRIDGECREDENTIALNTFSSEED )
{
    HBBridgeNTFSSeed( HB_FALSE );
}

HB_FUNC( HBBRIDGECREDENTIALNTFSINISEED )
{
    HBBridgeNTFSSeed( HB_TRUE );
}

#endif

/* Metadata-only opens can identify the current directory entry while the
 * exclusive handle still denies other readers, writers and deleters. */
static int HBBridgeRecheckLock( HB_PUBLISH_LOCK * lock, HB_AUDIT_DIAGNOSTIC * detail )
{
    BY_HANDLE_FILE_INFORMATION current;
    HANDLE named;
    int status = HBBridgeCheckHandlePath( lock->file, lock->path, detail );
    if( status != HB_PUBLISH_OK ) return status;
    named = CreateFileW( lock->path, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, NULL );
    if( named == INVALID_HANDLE_VALUE )
    {
        DWORD error = GetLastError();
        HBBridgeAuditDiagnostic( detail, "publish.lockName", error );
        return error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND ? HB_PUBLISH_CONFLICT : HB_PUBLISH_IO;
    }
    if( ! GetFileInformationByHandle( named, &current ) )
    {
        HBBridgeAuditDiagnostic( detail, "publish.lockInfo", GetLastError() );
        status = HB_PUBLISH_IO;
    }
    else if( ! HBBridgeAuditSameFile( &current, &lock->info ) || current.nNumberOfLinks != 1 ||
        current.dwFileAttributes != lock->info.dwFileAttributes )
    {
        HBBridgeAuditDiagnostic( detail, "publish.lockIdentity", 0 );
        status = HB_PUBLISH_CONFLICT;
    }
    if( ! CloseHandle( named ) )
    {
        HBBridgeAuditDiagnostic( detail, "cleanup.lockName", GetLastError() );
        status = HB_PUBLISH_CLEANUP;
    }
    if( status == HB_PUBLISH_OK )
    {
        status = HBBridgeAuditCompareBytes( lock->file, s_lockMarker, sizeof( s_lockMarker ) - 1,
            "publish.lockMarker", detail );
        if( status == HB_PUBLISH_CONFLICT ) status = HB_PUBLISH_UNSAFE;
    }
    return status;
}

static int HBBridgeNTFSLock( const WCHAR * path, HB_PUBLISH_LOCK * lock, HB_BOOL ordinary,
    HB_AUDIT_DIAGNOSTIC * detail )
{
    const DWORD flags = FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS;
    FILE_DISPOSITION_INFO disposition = { TRUE };
    DWORD written, error;
    HB_BOOL created;
    int status;

    wcscpy( lock->path, path );
    wcscat( lock->path, L".hbbridge.lock" );
    lock->file = CreateFileW( lock->path, GENERIC_READ | GENERIC_WRITE | DELETE, 0, NULL, CREATE_NEW, flags, NULL );
    created = lock->file != INVALID_HANDLE_VALUE;
    if( ! created && GetLastError() == ERROR_FILE_EXISTS )
        lock->file = CreateFileW( lock->path, GENERIC_READ, 0, NULL, OPEN_EXISTING, flags, NULL );
    if( lock->file == INVALID_HANDLE_VALUE )
    {
        error = GetLastError();
        HBBridgeAuditDiagnostic( detail, "publish.openLock", error );
        return HB_PUBLISH_IO;
    }
    HBBridgeAuditDiagnostic( detail, "publish.lockType", 0 );
    status = GetFileType( lock->file ) == FILE_TYPE_DISK ?
        HBBridgeInspectStreams( lock->file, ~( FILE_ATTRIBUTE_NORMAL | FILE_ATTRIBUTE_ARCHIVE ), detail ) : HB_PUBLISH_UNSAFE;
    if( ordinary && status == HB_PUBLISH_OK ) status = HBBridgeCheckHandlePath( lock->file, lock->path, detail );
    if( status == HB_PUBLISH_OK && created &&
        ( ! WriteFile( lock->file, s_lockMarker, sizeof( s_lockMarker ) - 1, &written, NULL ) ||
            written != sizeof( s_lockMarker ) - 1 ) )
    {
        HBBridgeAuditDiagnostic( detail, "publish.writeLock", GetLastError() );
        status = HB_PUBLISH_IO;
    }
    if( status == HB_PUBLISH_OK )
    {
        status = HBBridgeAuditCompareBytes( lock->file, s_lockMarker, sizeof( s_lockMarker ) - 1,
            "publish.lockMarker", detail );
        if( status == HB_PUBLISH_CONFLICT ) status = HB_PUBLISH_UNSAFE;
    }
    if( ordinary && status == HB_PUBLISH_OK )
    {
        if( ! GetFileInformationByHandle( lock->file, &lock->info ) )
        {
            HBBridgeAuditDiagnostic( detail, "publish.lockInfo", GetLastError() );
            status = HB_PUBLISH_IO;
        }
        else if( ! lock->info.nFileIndexHigh && ! lock->info.nFileIndexLow )
        {
            HBBridgeAuditDiagnostic( detail, "publish.lockIdentity", 0 );
            status = HB_PUBLISH_UNSAFE;
        }
    }
    if( created && status != HB_PUBLISH_OK &&
        ! SetFileInformationByHandle( lock->file, FileDispositionInfo, &disposition, sizeof( disposition ) ) )
    {
        HBBridgeAuditDiagnostic( detail, "cleanup.lock", GetLastError() );
        status = HB_PUBLISH_CLEANUP;
    }
    return status;
}

static int HBBridgeNTFSPublish( HB_BOOL ordinary, HB_AUDIT_DIAGNOSTIC * detail )
{
    HB_AUDIT_TOKEN scope = { 0 };
    WCHAR * path = HBBridgePublishWindowsPath( hb_parc( 1 ), hb_parclen( 1 ) );
    HB_SIZE expected = hb_parclen( 2 ), replacement = hb_parclen( 3 );
    HANDLE original = INVALID_HANDLE_VALUE;
    HB_PUBLISH_LOCK lock = { INVALID_HANDLE_VALUE, { 0 }, { 0 } };
    HB_BOOL published = HB_FALSE;
    int status = HB_PUBLISH_INVALID;
    if( expected && expected <= HB_CREDENTIAL_SNAPSHOT_MAX &&
        replacement && replacement <= HB_CREDENTIAL_SNAPSHOT_MAX )
        status = HBBridgeNTFSEnter( path, ordinary, &scope, detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    original = CreateFileW( path, GENERIC_READ | ACCESS_SYSTEM_SECURITY, FILE_SHARE_READ | FILE_SHARE_DELETE,
        NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, NULL );
    if( original == INVALID_HANDLE_VALUE )
    {
        HBBridgeAuditDiagnostic( detail, "publish.openOriginal", GetLastError() );
        status = HB_PUBLISH_IO;
        goto cleanup;
    }
    if( GetFileType( original ) != FILE_TYPE_DISK )
    {
        HBBridgeAuditDiagnostic( detail, "publish.originalType", 0 );
        status = HB_PUBLISH_UNSAFE;
        goto cleanup;
    }
#if defined( HBBRIDGE_PUBLISH_TEST )
    if( ! ordinary )
    {
        status = HBBridgeNTFSLock( path, &lock, HB_FALSE, detail );
        if( status != HB_PUBLISH_OK ) goto cleanup;
    }
#endif
    status = HBBridgeReplaceNTFS( path, original, hb_parc( 2 ), ( DWORD ) expected,
        hb_parc( 3 ), ( DWORD ) replacement, ordinary ? &lock : NULL, detail );
    published = status == HB_PUBLISH_OK || status == HB_PUBLISH_UNVERIFIED;
cleanup:
    if( status == HB_PUBLISH_IO && detail->code == ERROR_PRIVILEGE_NOT_HELD ) status = HB_PUBLISH_PRIVILEGE_REQUIRED;
    if( status == HB_PUBLISH_IO && ( detail->code == ERROR_SHARING_VIOLATION || detail->code == ERROR_LOCK_VIOLATION ) )
        status = HB_PUBLISH_BUSY;
    if( original != INVALID_HANDLE_VALUE && ! CloseHandle( original ) )
    {
        HBBridgeAuditDiagnostic( detail, "cleanup.original", GetLastError() );
        status = published ? HB_PUBLISH_UNVERIFIED : HB_PUBLISH_IO;
    }
    if( lock.file != INVALID_HANDLE_VALUE && ! CloseHandle( lock.file ) )
    {
        HBBridgeAuditDiagnostic( detail, "cleanup.lock", GetLastError() );
        status = published ? HB_PUBLISH_UNVERIFIED : HB_PUBLISH_IO;
    }
    if( ! HBBridgeAuditLeave( &scope, detail ) ) status = published ? HB_PUBLISH_UNVERIFIED : HB_PUBLISH_IO;
    if( path ) hb_xfree( path );
    return status;
}

#if defined( HBBRIDGE_PUBLISH_TEST )
static void HBBridgeNTFSPublishProbe( HB_BOOL ordinary )
{
    HB_AUDIT_DIAGNOSTIC detail = { "publish.arguments", 0, { 0 } };
    int status = HB_PUBLISH_INVALID;
    if( hb_pcount() == 5 && HB_ISBYREF( 4 ) && HB_ISBYREF( 5 ) )
        status = HBBridgeNTFSPublish( ordinary, &detail );
    hb_storc( detail.stage, 4 );
    hb_stornint( ( HB_MAXINT ) detail.code, 5 );
    hb_retni( status );
}

HB_FUNC( HBBRIDGECREDENTIALNTFSPUBLISH )
{
    HBBridgeNTFSPublishProbe( HB_FALSE );
}

HB_FUNC( HBBRIDGECREDENTIALNTFSINIPUBLISH )
{
    HBBridgeNTFSPublishProbe( HB_TRUE );
}

HB_FUNC( HBBRIDGECREDENTIALAUDITFIXTURE )
{
    HB_AUDIT_DIAGNOSTIC diagnostic = { "fixture.path", 0, { 0 } };
    HB_AUDIT_DIAGNOSTIC * detail = &diagnostic;
    WCHAR * path = HBBridgePublishWindowsPath( hb_parc( 1 ), hb_parclen( 1 ) );
    const WCHAR * base;
    HB_AUDIT_TOKEN scope = { 0 };
    HB_BOOL replace = hb_parl( 4 ), prepared = hb_pcount() > 4, created = HB_FALSE, published = HB_FALSE;
    const char * contents = replace ? "[fixture]\r\nrevision=1\r\n" : "synthetic audit fixture";
    const char * replacement = replace ? "[fixture]\r\nrevision=2\r\n" : NULL;
    size_t length = strlen( contents ), replacementSize = replacement ? strlen( replacement ) : 0;
    const WCHAR * name = replace ? L"hbbridge-audit-replace.ini" : L"hbbridge-audit-fixture.ini";
    int status = HB_PUBLISH_INVALID;

    if( ! path || ! HBBridgeDrivePath( path ) ) goto cleanup;
    base = wcsrchr( path, L'\\' );
    if( prepared )
    {
        if( ! replace || hb_pcount() != 7 || ! HB_ISBYREF( 7 ) ) goto cleanup;
        contents = hb_parc( 5 );
        replacement = hb_parc( 6 );
        length = hb_parclen( 5 );
        replacementSize = hb_parclen( 6 );
        if( ! contents || ! length || length > HB_CREDENTIAL_SNAPSHOT_MAX ||
            ! replacement || ! replacementSize || replacementSize > HB_CREDENTIAL_SNAPSHOT_MAX ) goto cleanup;
        name = L"hbbridge-ntfs-prepared.ini";
    }
    if( ! base || wcscmp( base + 1, name ) != 0 ) goto cleanup;
    status = HBBridgeAuditEnter( &scope, detail );
    if( status != HB_PUBLISH_OK ) goto cleanup;
    status = HBBridgeCheckAuditFixture( path, contents, ( DWORD ) length, replacement, ( DWORD ) replacementSize,
        HB_FALSE, &created, detail );
    published = replace && ( status == HB_PUBLISH_OK || status == HB_PUBLISH_UNVERIFIED );
cleanup:
    if( ! HBBridgeAuditLeave( &scope, detail ) ) status = published ? HB_PUBLISH_UNVERIFIED : HB_PUBLISH_IO;
    if( path ) hb_xfree( path );
    hb_storc( diagnostic.stage, 2 );
    hb_stornint( ( HB_MAXINT ) diagnostic.code, 3 );
    if( prepared ) hb_storl( created, 7 );
    hb_retni( status );
}
#endif
#endif

static HB_BOOL HBBridgeCredentialPathValid( const char * path, size_t size )
{
    return path && size > 0 && strlen( path ) == size && hb_cdpUTF8Validate( path, size );
}

HB_FUNC( HBBRIDGECREDENTIALSNAPSHOT )
{
    const char * path = hb_parc( 1 );
    int status = HB_PUBLISH_INVALID;

    if( HBBridgeCredentialPathValid( path, hb_parclen( 1 ) ) )
    {
#if defined( HBBRIDGE_LINUX_PUBLISH )
        status = HBBridgeCredentialReadSnapshot( path );
#elif defined( HBBRIDGE_WINDOWS_PUBLISH ) && defined( HBBRIDGE_CREDENTIAL_UPDATE )
        HB_AUDIT_DIAGNOSTIC detail = { "arguments", 0, { 0 } };
        if( hb_pcount() == 2 && HB_ISBYREF( 2 ) ) status = HBBridgeNTFSSnapshot( HB_TRUE, &detail );
#else
        status = HB_PUBLISH_UNSUPPORTED;
#endif
    }
    if( status != HB_PUBLISH_OK ) hb_ret();
    hb_storni( status, 2 );
}

/* This primitive is deliberately not registered as a network service. */
HB_FUNC( HBBRIDGECREDENTIALPUBLISH )
{
    const char * path = hb_parc( 1 );
    const unsigned char * expected = ( const unsigned char * ) hb_parc( 2 );
    const unsigned char * replacement = ( const unsigned char * ) hb_parc( 3 );
    size_t pathSize = hb_parclen( 1 );
    size_t expectedSize = hb_parclen( 2 );
    size_t replacementSize = hb_parclen( 3 );
    int status = HB_PUBLISH_INVALID;

    if( HB_ISBYREF( 4 ) && HBBridgeCredentialPathValid( path, pathSize ) &&
        expected && expectedSize > 0 && replacement && replacementSize > 0 )
    {
#if defined( HBBRIDGE_LINUX_PUBLISH )
        status = HBBridgePublishLinux( path, expected, expectedSize, replacement, replacementSize );
#elif defined( HBBRIDGE_WINDOWS_PUBLISH ) && defined( HBBRIDGE_CREDENTIAL_UPDATE )
        HB_AUDIT_DIAGNOSTIC detail = { "publish.arguments", 0, { 0 } };
        HB_BOOL diagnostics = hb_pcount() == 6 && HB_ISBYREF( 5 ) && HB_ISBYREF( 6 );
        if( hb_pcount() == 4 || diagnostics ) status = HBBridgeNTFSPublish( HB_TRUE, &detail );
        if( diagnostics )
        {
            /* Only fixed stage identifiers and numeric error codes leave the publisher. */
            hb_storc( detail.stage, 5 );
            hb_stornint( ( HB_MAXINT ) detail.code, 6 );
        }
#else
        status = HB_PUBLISH_UNSUPPORTED;
#endif
    }
    hb_storni( status, 4 );
    hb_retl( status == HB_PUBLISH_OK );
}
