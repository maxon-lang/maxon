// What the printf and scanf that are inline in a program's own objects do once the program has started, which the options
// that the start sets for them decide: c_runtime.c and cxx_runtime.cpp ask it in C and in C++.
#include <stdio.h>
#include <string.h>
#include <wchar.h>

#pragma warning(disable : 4996)

// A bit for each that holds: a number half way between two is rounded to the even one, and %s of a wide printf, then of a
// wide scanf, is a wide string beside %ls and %hs.
static int formats_held(void)
{
    int held = 0;
    char narrow[64];
    wchar_t wide[64];
    wchar_t plain[16] = {0};
    wchar_t longer[16] = {0};
    char shorter[16] = {0};

    sprintf(narrow, "%.0f %.0f %.1f %.2f", 0.5, 2.5, 0.25, 1.125);
    if (strcmp(narrow, "0 2 0.2 1.12") == 0) held |= 1;
    swprintf(wide, 64, L"%s %ls %hs", L"wide", L"long", "short");
    if (wcscmp(wide, L"wide long short") == 0) held |= 2;
    if (swscanf(L"one two six", L"%s %ls %hs", plain, longer, shorter) == 3 && wcscmp(plain, L"one") == 0 &&
        wcscmp(longer, L"two") == 0 && strcmp(shorter, "six") == 0)
        held |= 4;
    return held;
}
