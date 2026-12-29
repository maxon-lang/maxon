// A library whose constructor calls a function that it does not define, by the name of one in glue.c.
extern int glue_names_are_own_gcc(void);

static int answer;

__attribute__((constructor)) static void ask(void) { answer = glue_names_are_own_gcc(); }

int needs_answer(void) { return answer; }
