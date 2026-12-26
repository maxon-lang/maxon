#pragma once

#if defined(_WIN32)
typedef long _off_t;
typedef long off_t;
#elif defined(__APPLE__)
typedef long long off_t;
#else
typedef long off_t;
#endif
