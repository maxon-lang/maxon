#pragma once

#if defined(_WIN32)
typedef struct _iobuf FILE;
#elif defined(__APPLE__)
typedef struct __sFILE FILE;
#else
typedef struct _IO_FILE FILE;
#endif
