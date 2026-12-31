/* The handlers of the functions of C++ that check a security cookie: of one that has an object to destroy or catches an
 * exception, whose data for __CxxFrameHandler3 or __CxxFrameHandler4 is the 32 bits that say where its tables are, with
 * the cookie's data behind them; and of a noexcept function with __try scopes. */

#include "gshandler.h"

EXCEPTION_DISPOSITION __cdecl __CxxFrameHandler3(PEXCEPTION_RECORD record, PVOID establisher, PCONTEXT context,
                                                 PDISPATCHER_CONTEXT dispatcher);
EXCEPTION_DISPOSITION __cdecl __CxxFrameHandler4(PEXCEPTION_RECORD record, PVOID establisher, PCONTEXT context,
                                                 PDISPATCHER_CONTEXT dispatcher);
EXCEPTION_DISPOSITION __cdecl __C_specific_handler_noexcept(PEXCEPTION_RECORD record, PVOID establisher,
                                                            PCONTEXT context, PDISPATCHER_CONTEXT dispatcher);

typedef struct {
    LONG tables;
    guard_data guard;
} cxx_data;

EXCEPTION_DISPOSITION __cdecl __GSHandlerCheck_EH(PEXCEPTION_RECORD record, PVOID establisher, PCONTEXT context,
                                                  PDISPATCHER_CONTEXT dispatcher)
{
    const cxx_data *data = (const cxx_data *)dispatcher->HandlerData;

    return check_and_hand_over(record, establisher, context, dispatcher, &data->guard, __CxxFrameHandler3);
}

EXCEPTION_DISPOSITION __cdecl __GSHandlerCheck_EH4(PEXCEPTION_RECORD record, PVOID establisher, PCONTEXT context,
                                                   PDISPATCHER_CONTEXT dispatcher)
{
    const cxx_data *data = (const cxx_data *)dispatcher->HandlerData;

    return check_and_hand_over(record, establisher, context, dispatcher, &data->guard, __CxxFrameHandler4);
}

EXCEPTION_DISPOSITION __cdecl __GSHandlerCheck_SEH_noexcept(PEXCEPTION_RECORD record, PVOID establisher,
                                                            PCONTEXT context, PDISPATCHER_CONTEXT dispatcher)
{
    const SCOPE_TABLE_AMD64 *scopes = (const SCOPE_TABLE_AMD64 *)dispatcher->HandlerData;
    const guard_data *data = (const guard_data *)&scopes->ScopeRecord[scopes->Count];

    return check_and_hand_over(record, establisher, context, dispatcher, data, __C_specific_handler_noexcept);
}
