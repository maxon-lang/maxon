#pragma once

#if defined(_WIN32)
typedef struct _iobuf FILE;
#define _FILE_DEFINED
#define stdin (__acrt_iob_func(0))
#elif defined(__APPLE__)
typedef struct __sFILE FILE;
#define _STDIO_H_
#define stdin __stdinp
#else
typedef struct _IO_FILE FILE;
#endif
