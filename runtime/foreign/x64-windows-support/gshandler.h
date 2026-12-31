/* What the handlers of the functions that check a security cookie share (gshandler.c, gshandlercxx.c). */

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

/* The low bits of `cookie` say in which phase the function's own handler has anything to do, the rest its offset from
 * the frame. */
#define CALLS_ON_EXCEPTION 1
#define CALLS_ON_UNWIND 2

typedef struct {
    LONG cookie;
    LONG aligned_base;
    LONG alignment;
} guard_data;

typedef EXCEPTION_DISPOSITION(__cdecl *language_handler)(PEXCEPTION_RECORD record, PVOID establisher, PCONTEXT context,
                                                         PDISPATCHER_CONTEXT dispatcher);

/* Ends the process where the cookie of the frame is not the one that the function stored. */
void __maxon_check_frame(ULONG64 establisher, const DISPATCHER_CONTEXT *dispatcher, const guard_data *data);

/* Checks the cookie, and then has the handler of the function's language do what it has to do in this phase. */
static __inline EXCEPTION_DISPOSITION check_and_hand_over(PEXCEPTION_RECORD record, PVOID establisher,
                                                          PCONTEXT context, PDISPATCHER_CONTEXT dispatcher,
                                                          const guard_data *data, language_handler handler)
{
    LONG wanted = (record->ExceptionFlags & EXCEPTION_UNWIND) ? CALLS_ON_UNWIND : CALLS_ON_EXCEPTION;

    __maxon_check_frame((ULONG64)establisher, dispatcher, data);
    if (data->cookie & wanted)
        return handler(record, establisher, context, dispatcher);
    return ExceptionContinueSearch;
}
