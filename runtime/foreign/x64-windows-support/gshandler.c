/* The handlers that the unwind tables of a function checking a security cookie name. The compiler leaves their data
 * after the handler's address: the place of the cookie in the frame, with flags, and for a frame aligned beyond 16
 * bytes how to find it; __GSHandlerCheck_SEH has the function's __try scopes before that. They check the cookie
 * before an exception or an unwind passes the frame, so that a handler never runs over an overwritten one. */

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

void __security_check_cookie(unsigned __int64 cookie);

/* The low bits of `cookie` are flags, the rest its offset from the frame. */
#define CALLS_ON_EXCEPTION 1
#define CALLS_ON_UNWIND 2
#define FRAME_IS_ALIGNED 4
#define COOKIE_OFFSET_BITS (~7)

#define FRAME_OFFSET_SCALE 16

typedef struct {
    LONG cookie;
    LONG aligned_base;
    LONG alignment;
} guard_data;

/* The head of UNWIND_INFO. */
typedef struct {
    BYTE version_and_flags;
    BYTE prolog_bytes;
    BYTE code_count;
    BYTE frame_register : 4;
    BYTE frame_offset : 4;
} unwind_head;

/* The stored value is the process's cookie XORed with the value that the function's frame pointer had, which is the
 * stack pointer after the prologue where it has none. */
static void check_frame(ULONG64 establisher, const DISPATCHER_CONTEXT *dispatcher, const guard_data *data)
{
    const unwind_head *unwind = (const unwind_head *)(dispatcher->ImageBase + dispatcher->FunctionEntry->UnwindData);
    ULONG64 holds_cookie = establisher;
    ULONG64 mixed_with = establisher;

    if (data->cookie & FRAME_IS_ALIGNED)
        holds_cookie = (establisher + data->aligned_base) & (ULONG64)-(LONG64)data->alignment;
    if (unwind->frame_register != 0)
        mixed_with += (ULONG64)unwind->frame_offset * FRAME_OFFSET_SCALE;

    __security_check_cookie(*(const ULONG64 *)(holds_cookie + (data->cookie & COOKIE_OFFSET_BITS)) ^ mixed_with);
}

EXCEPTION_DISPOSITION __cdecl __GSHandlerCheck(PEXCEPTION_RECORD record, PVOID establisher, PCONTEXT context,
                                               PDISPATCHER_CONTEXT dispatcher)
{
    check_frame((ULONG64)establisher, dispatcher, (const guard_data *)dispatcher->HandlerData);
    return ExceptionContinueSearch;
}

EXCEPTION_DISPOSITION __cdecl __GSHandlerCheck_SEH(PEXCEPTION_RECORD record, PVOID establisher, PCONTEXT context,
                                                   PDISPATCHER_CONTEXT dispatcher)
{
    const SCOPE_TABLE_AMD64 *scopes = (const SCOPE_TABLE_AMD64 *)dispatcher->HandlerData;
    const guard_data *data = (const guard_data *)&scopes->ScopeRecord[scopes->Count];
    LONG wanted = (record->ExceptionFlags & EXCEPTION_UNWIND) ? CALLS_ON_UNWIND : CALLS_ON_EXCEPTION;

    check_frame((ULONG64)establisher, dispatcher, data);
    if (data->cookie & wanted)
        return __C_specific_handler(record, establisher, context, dispatcher);
    return ExceptionContinueSearch;
}
