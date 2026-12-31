/* std::bad_array_new_length, which operator new throws where it is asked for the size that stands for an array too
 * large for any (new.c). The classes are declared here as far as a handler sees them: their names, which a catch is
 * matched by, their order of virtual functions and their data, which vcruntime's two functions copy and destroy. What
 * cl gives of them beside the throw (copying, destroying, what) is in COMDATs of which any copy stands, as in every
 * object that uses the classes, so a library's own are no second definition; the constructors that only the throw calls
 * are kept inside it. */

struct __std_exception_data {
    const char *_What;
    bool _DoFree;
};

extern "C" void __cdecl __std_exception_copy(const __std_exception_data *from, __std_exception_data *to);
extern "C" void __cdecl __std_exception_destroy(__std_exception_data *data);

namespace std {

class exception {
public:
    __forceinline exception(const char *what, int) noexcept : data{what, false} {}
    exception(const exception &other) noexcept : data{} { __std_exception_copy(&other.data, &data); }
    virtual ~exception() noexcept { __std_exception_destroy(&data); }
    virtual const char *what() const { return data._What != nullptr ? data._What : "Unknown exception"; }

private:
    __std_exception_data data;
};

class bad_alloc : public exception {
public:
    __forceinline bad_alloc(const char *what) noexcept : exception(what, 1) {}
};

class bad_array_new_length : public bad_alloc {
public:
    __forceinline bad_array_new_length() noexcept : bad_alloc("bad array new length") {}
};

}

extern "C" __declspec(noreturn) void __cdecl __maxon_throw_bad_array_new_length(void)
{
    throw std::bad_array_new_length();
}
