#pragma once

#if defined(_WIN32)
typedef long long time_t;
#else
typedef long time_t;
#endif
