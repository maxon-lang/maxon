#include "libc.h"

typedef char character;
typedef int or_end;

#define END END_OF_FILE
#define TEXT_CHARACTER unsigned char
#define IS_SPACE(c) isspace(c)
#define LENGTH(text) strlen(text)
#define TAKE_FROM(from) getc(from)
#define GIVE_BACK_TO(last, to) ungetc(last, to)
#define SCAN_STREAM __isoc99_fscanf
#define SCAN_STREAM_LIST __isoc99_vfscanf
#define SCAN_TEXT __isoc99_sscanf
#define SCAN_TEXT_LIST __isoc99_vsscanf

#include "c23scan.h"

SCANS(vfscanf, fscanf, from, 0, stream *from)
SCANS(vsscanf, sscanf, 0, text, const char *text)
SCANS(vscanf, scanf, stdin, 0)
