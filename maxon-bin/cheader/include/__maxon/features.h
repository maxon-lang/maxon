#if defined(__linux__) && !defined(__maxon_leveled)
#define __maxon_leveled
#if (defined(__STRICT_ANSI__) || defined(_POSIX_SOURCE) || defined(_POSIX_C_SOURCE) || defined(_XOPEN_SOURCE)) && !defined(_GNU_SOURCE) && !defined(_ALL_SOURCE) && !defined(_DEFAULT_SOURCE) && !defined(_BSD_SOURCE) && !defined(_SVID_SOURCE)
#define __maxon_reserved_zone
#endif
#endif
#if !defined(__maxon_narrowed)
#if defined(_WIN32)
#if defined(__STDC__) || defined(_CRT_DECLARE_NONSTDC_NAMES) || defined(_CRT_INTERNAL_NONSTDC_NAMES)
#define __maxon_narrowed
#endif
#elif defined(__APPLE__)
#if defined(__STRICT_ANSI__) || defined(_ANSI_SOURCE) || defined(_POSIX_SOURCE) || defined(_POSIX_C_SOURCE) || defined(_XOPEN_SOURCE) || defined(_NONSTD_SOURCE)
#define __maxon_narrowed
#endif
#elif !defined(_GNU_SOURCE)
#if defined(__STRICT_ANSI__) || defined(_ISOC99_SOURCE) || defined(_ISOC11_SOURCE) || defined(_ISOC2X_SOURCE) || defined(_ISOC23_SOURCE) || defined(_ISOC2Y_SOURCE) || defined(_POSIX_SOURCE) || defined(_POSIX_C_SOURCE) || defined(_XOPEN_SOURCE) || defined(_BSD_SOURCE) || defined(_SVID_SOURCE)
#define __maxon_narrowed
#endif
#endif
#endif
