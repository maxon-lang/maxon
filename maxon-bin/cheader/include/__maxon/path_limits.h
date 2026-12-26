#pragma once

#define NAME_MAX 255
#if defined(__APPLE__)
#define PATH_MAX 1024
#define PIPE_BUF 512
#else
#define PATH_MAX 4096
#define PIPE_BUF 4096
#endif
