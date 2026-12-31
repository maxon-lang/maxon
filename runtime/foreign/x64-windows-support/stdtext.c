/* What the static part of Visual C++'s standard library has of text that asks Windows: the message of an error of
 * std::system_category, std::print to a console, what a code page says of its bytes, which std::format reads where the
 * library's literals are not UTF-8, the conversions between narrow and wide text that std::format and std::chrono take
 * from the part for std::filesystem, and the key by which std::regex holds characters of one class together. */

typedef unsigned long long u64;
typedef unsigned short wide;
typedef void *HANDLE;

typedef struct {
    unsigned int most_bytes_of_character;
    unsigned char default_character[2];
    unsigned char lead_bytes[12];
    wide unicode_default_character;
    unsigned int code_page;
    wide code_page_name[260];
} code_page_info;

__declspec(dllimport) unsigned long __stdcall FormatMessageA(unsigned long flags, const void *source, unsigned long id,
                                                             unsigned long language, char *text, unsigned long size,
                                                             void *arguments);
__declspec(dllimport) void *__stdcall LocalFree(void *block);
__declspec(dllimport) unsigned long __stdcall GetLastError(void);
__declspec(dllimport) int __stdcall GetConsoleMode(HANDLE console, unsigned long *mode);
__declspec(dllimport) int __stdcall WriteConsoleW(HANDLE console, const void *text, unsigned long length,
                                                  unsigned long *written, void *reserved);
__declspec(dllimport) int __stdcall MultiByteToWideChar(unsigned int code_page, unsigned long flags, const char *text,
                                                        int bytes, wide *to, int room);
__declspec(dllimport) int __stdcall WideCharToMultiByte(unsigned int code_page, unsigned long flags, const wide *text,
                                                        int units, char *to, int room, const char *replacement,
                                                        int *replaced);
__declspec(dllimport) int __stdcall AreFileApisANSI(void);
__declspec(dllimport) unsigned int __cdecl ___lc_codepage_func(void);
__declspec(dllimport) int __stdcall GetCPInfoExW(unsigned int code_page, unsigned long flags, code_page_info *info);
__declspec(dllimport) int __stdcall LCMapStringEx(const wide *locale, unsigned long flags, const wide *text, int length,
                                                  void *to, int room, void *version, void *reserved, long long handle);
__declspec(dllimport) int __cdecl _fileno(void *stream);
__declspec(dllimport) long long __cdecl _get_osfhandle(int descriptor);
__declspec(dllimport) wide **__cdecl ___lc_locale_name_func(void);
__declspec(dllimport) unsigned int __cdecl ___lc_collate_cp_func(void);
__declspec(dllimport) void *__cdecl malloc(u64 bytes);
__declspec(dllimport) void __cdecl free(void *block);

#define ERROR_SUCCESS 0
#define ERROR_FILE_NOT_FOUND 2
#define ERROR_NOT_SUPPORTED 50
#define ERROR_INVALID_PARAMETER 87

/* --- std::system_category --- */

#define FORMAT_ALLOCATE 0x100
#define FORMAT_IGNORE_INSERTS 0x200
#define FORMAT_FROM_SYSTEM 0x1000
#define ENGLISH_OF_THE_UNITED_STATES 0x0409
#define ANY_LANGUAGE 0

u64 __std_get_string_size_without_trailing_whitespace(const char *text, u64 length)
{
    while (length > 0) {
        char last = text[length - 1];
        if (last != ' ' && last != '\n' && last != '\r' && last != '\t' && last != '\0') break;
        length--;
    }
    return length;
}

/* The message in English, as std::generic_category's are, and in another language where Windows has no English one. */
u64 __std_system_error_allocate_message(unsigned long id, char **text)
{
    unsigned long flags = FORMAT_ALLOCATE | FORMAT_FROM_SYSTEM | FORMAT_IGNORE_INSERTS;
    unsigned long length = FormatMessageA(flags, 0, id, ENGLISH_OF_THE_UNITED_STATES, (char *)text, 0, 0);
    if (length == 0) length = FormatMessageA(flags, 0, id, ANY_LANGUAGE, (char *)text, 0, 0);
    return __std_get_string_size_without_trailing_whitespace(*text, length);
}

void __std_system_error_deallocate_message(char *text)
{
    LocalFree(text);
}

/* --- std::print --- */

#define UTF_8 65001
#define NO_HANDLE (-1LL)
#define NO_STREAM_OF_DESCRIPTOR (-1)
#define NO_OUTPUT_OF_DESCRIPTOR (-2)
/* The bytes that are written at once: UTF-16 never has more units than UTF-8 has bytes. */
#define PRINTED_BYTES 4096
/* The bytes that follow the first of a character, at most. */
#define CONTINUATION_BYTES 3

typedef struct {
    long long console;
    unsigned long error;
} console_of_stream;

console_of_stream __std_get_unicode_console_handle_from_file_stream(void *stream)
{
    console_of_stream result = {0, ERROR_INVALID_PARAMETER};
    unsigned long mode;

    if (stream == 0) return result;

    int descriptor = _fileno(stream);
    if (descriptor == NO_OUTPUT_OF_DESCRIPTOR) result.error = ERROR_NOT_SUPPORTED;
    if (descriptor == NO_OUTPUT_OF_DESCRIPTOR || descriptor == NO_STREAM_OF_DESCRIPTOR) return result;

    long long handle = _get_osfhandle(descriptor);
    if (handle == NO_HANDLE) return result;

    if (!GetConsoleMode((HANDLE)handle, &mode)) {
        result.error = ERROR_FILE_NOT_FOUND;
        return result;
    }
    result.console = handle;
    result.error = ERROR_SUCCESS;
    return result;
}

/* An invalid byte is written as U+FFFD, which MultiByteToWideChar puts in its place. */
unsigned long __std_print_to_unicode_console(long long console, const char *text, u64 length)
{
    wide units[PRINTED_BYTES];

    if (console == NO_HANDLE || text == 0) return ERROR_INVALID_PARAMETER;

    while (length > 0) {
        u64 taken = length;
        if (taken > PRINTED_BYTES) {
            taken = PRINTED_BYTES;
            while (taken > PRINTED_BYTES - CONTINUATION_BYTES && (text[taken] & 0xC0) == 0x80) taken--;
        }

        int count = MultiByteToWideChar(UTF_8, 0, text, (int)taken, units, PRINTED_BYTES);
        if (count == 0) return GetLastError();
        if (!WriteConsoleW((HANDLE)console, units, count, 0, 0)) return GetLastError();

        text += taken;
        length -= taken;
    }
    return ERROR_SUCCESS;
}

unsigned long __std_print_newline_only_to_unicode_console(long long console)
{
    static const wide newline = '\n';

    if (console == NO_HANDLE) return ERROR_INVALID_PARAMETER;
    if (!WriteConsoleW((HANDLE)console, &newline, 1, 0, 0)) return GetLastError();
    return ERROR_SUCCESS;
}

/* --- code pages --- */

#define BYTE_BITS 8
#define LEAD_BYTE_SET_BYTES 32

typedef struct {
    unsigned int page;
    unsigned int most_bytes_of_character;
    int is_c_locale;
    unsigned char is_lead_byte[LEAD_BYTE_SET_BYTES];
} conversion_of_page;

unsigned long __std_get_cvt(unsigned int code_page, conversion_of_page *conversion)
{
    code_page_info info;

    for (int at = 0; at < LEAD_BYTE_SET_BYTES; at++) conversion->is_lead_byte[at] = 0;
    conversion->is_c_locale = 0;

    if (!GetCPInfoExW(code_page, 0, &info)) return GetLastError();

    conversion->page = info.code_page;
    conversion->most_bytes_of_character = info.most_bytes_of_character;
    /* The lead bytes are pairs of a first and a last one, ended by a pair of zeros. */
    for (int pair = 0; pair < (int)sizeof info.lead_bytes; pair += 2) {
        if (info.lead_bytes[pair] == 0 && info.lead_bytes[pair + 1] == 0) break;
        for (unsigned int byte = info.lead_bytes[pair]; byte <= info.lead_bytes[pair + 1]; byte++)
            conversion->is_lead_byte[byte / BYTE_BITS] |= (unsigned char)(1 << (byte % BYTE_BITS));
    }
    return ERROR_SUCCESS;
}

/* --- narrow and wide text --- */

#define ANSI_PAGE 0
#define OEM_PAGE 1
#define GB18030 54936
#define REFUSE_INVALID_NARROW 0x8
#define REFUSE_INVALID_WIDE 0x80
#define REFUSE_NEAREST_CHARACTER 0x400
#define ERROR_INVALID_FLAGS 1004
#define ERROR_NO_UNICODE_TRANSLATION 1113

/* What a conversion gives: the units that it wrote, or 0 and why. */
typedef struct {
    int length;
    unsigned long error;
} converted;

/* The code page by which the functions of files read narrow text, or the C library's where that is UTF-8. */
unsigned int __std_fs_code_page(void)
{
    if (___lc_codepage_func() == UTF_8) return UTF_8;
    return AreFileApisANSI() ? ANSI_PAGE : OEM_PAGE;
}

static converted said(int length)
{
    converted result = {length, ERROR_SUCCESS};
    if (length == 0) result.error = GetLastError();
    return result;
}

converted __std_fs_convert_narrow_to_wide(unsigned int code_page, const char *text, int bytes, wide *to, int room)
{
    return said(MultiByteToWideChar(code_page, REFUSE_INVALID_NARROW, text, bytes, to, room));
}

/* A code page that knows no flags converts without them. */
static converted narrowed(unsigned int code_page, unsigned long flags, const wide *text, int units, char *to, int room,
                          int *replaced)
{
    converted result = said(WideCharToMultiByte(code_page, flags, text, units, to, room, 0, replaced));
    if (result.error == ERROR_INVALID_FLAGS) result = said(WideCharToMultiByte(code_page, 0, text, units, to, room, 0, 0));
    return result;
}

/* A character that the code page has not fails the conversion. */
converted __std_fs_convert_wide_to_narrow(unsigned int code_page, const wide *text, int units, char *to, int room)
{
    int replaced = 0;

    if (code_page == UTF_8 || code_page == GB18030)
        return narrowed(code_page, REFUSE_INVALID_WIDE, text, units, to, room, 0);

    converted result = narrowed(code_page, REFUSE_NEAREST_CHARACTER, text, units, to, room, &replaced);
    if (replaced) {
        result.length = 0;
        result.error = ERROR_NO_UNICODE_TRANSLATION;
    }
    return result;
}

converted __std_fs_convert_wide_to_narrow_replace_chars(unsigned int code_page, const wide *text, int units, char *to,
                                                        int room)
{
    return narrowed(code_page, REFUSE_NEAREST_CHARACTER, text, units, to, room, 0);
}

/* --- std::regex --- */

/* A sort key that holds neither case, nor marks, nor the kind of kana, nor the width. */
#define KEY_FLAGS (0x00000400 | 0x00000010 | 0x00000020 | 0x00010000 | 0x00020000)
#define COLLATION_CATEGORY 1
#define ANSI_CODE_PAGE 0
#define NO_KEY (~0ULL)

typedef struct {
    unsigned int page;
    const wide *locale;
} collation;

/* The key of a text in the C library's locale or in the one that std::regex was given. Gives the key's bytes, which it
 * writes where they fit in the room, or NO_KEY. */
static u64 sort_key(const wide *locale, const wide *text, u64 length, unsigned char *to, u64 room)
{
    int needed = LCMapStringEx(locale, KEY_FLAGS, text, (int)length, 0, 0, 0, 0, 0);
    if (needed == 0) return NO_KEY;
    if ((u64)needed <= room) LCMapStringEx(locale, KEY_FLAGS, text, (int)length, to, needed, 0, 0, 0);
    return needed;
}

u64 __std_regex_transform_primary_char(char *to, char *to_end, const char *from, const char *from_end,
                                       const collation *of)
{
    u64 room = to_end - to;
    u64 length = from_end - from;
    const wide *locale = of == 0 ? ___lc_locale_name_func()[COLLATION_CATEGORY] : of->locale;
    unsigned int page = of == 0 ? ___lc_collate_cp_func() : of->page;

    if (locale == 0 && page == ANSI_CODE_PAGE) {
        if (length <= room)
            for (u64 at = 0; at < length; at++) to[at] = from[at];
        return length;
    }

    int count = MultiByteToWideChar(page, 0, from, (int)length, 0, 0);
    wide *units = count == 0 ? 0 : malloc(count * sizeof *units);
    if (units == 0) return NO_KEY;

    MultiByteToWideChar(page, 0, from, (int)length, units, count);
    u64 key = sort_key(locale, units, count, (unsigned char *)to, room);
    free(units);
    return key;
}

/* The key of a wide text has one unit for each byte of the sort key. */
u64 __std_regex_transform_primary_wchar_t(wide *to, wide *to_end, const wide *from, const wide *from_end,
                                          const collation *of)
{
    u64 room = to_end - to;
    u64 length = from_end - from;
    const wide *locale = of == 0 ? ___lc_locale_name_func()[COLLATION_CATEGORY] : of->locale;

    if (locale == 0) {
        if (length <= room)
            for (u64 at = 0; at < length; at++) to[at] = from[at];
        return length;
    }

    u64 key = sort_key(locale, from, length, (unsigned char *)to, room);
    if (key != NO_KEY && key <= room)
        for (u64 at = key; at-- > 0;) to[at] = ((unsigned char *)to)[at];
    return key;
}
