#include "libc.h"

typedef wide character;
typedef wide_or_end or_end;

#define END ((wide_or_end)END_OF_FILE)
#define TEXT_CHARACTER wide_or_end
#define IS_SPACE(c) iswspace(c)
#define LENGTH(text) wcslen(text)
#define TAKE_FROM(from) getwc(from)
#define GIVE_BACK_TO(last, to) ungetwc(last, to)
#define SCAN_STREAM __isoc99_fwscanf
#define SCAN_STREAM_LIST __isoc99_vfwscanf
#define SCAN_TEXT __isoc99_swscanf
#define SCAN_TEXT_LIST __isoc99_vswscanf

#include "c23scan.h"

SCANS(vfwscanf, fwscanf, from, 0, stream *from)
SCANS(vswscanf, swscanf, 0, text, const wide *text)
SCANS(vwscanf, wscanf, stdin, 0)
