"""Private WSL launcher for the gate's instruction measurement."""

from contextlib import suppress
import ctypes
import os
from pathlib import Path
import platform
import shutil
import signal
import socket
import struct
import sys
import tarfile
import tempfile


PERF_EVENT_OPEN_X86_64 = 298
PERF_TYPE_HARDWARE = 0
PERF_COUNT_HW_INSTRUCTIONS = 1
PERF_ATTR_SIZE_VER0 = 64
TOTAL_TIME_ENABLED = 1
TOTAL_TIME_RUNNING = 2
DISABLED, INHERIT, EXCLUDE_KERNEL, EXCLUDE_HV, ENABLE_ON_EXEC = (1 << n for n in (0, 1, 5, 6, 12))
READING = struct.Struct("QQQ")
BUILD_SECONDS = 60
BUILD_REFUSED = 2


def counter(pid):
    flags = DISABLED | INHERIT | EXCLUDE_KERNEL | EXCLUDE_HV | ENABLE_ON_EXEC
    attr = ctypes.create_string_buffer(PERF_ATTR_SIZE_VER0)
    struct.pack_into("IIQQQQQ", attr, 0, PERF_TYPE_HARDWARE, len(attr), PERF_COUNT_HW_INSTRUCTIONS,
                     0, 0, TOTAL_TIME_ENABLED | TOTAL_TIME_RUNNING, flags)
    libc = ctypes.CDLL(None, use_errno=True)
    fd = libc.syscall(PERF_EVENT_OPEN_X86_64, ctypes.byref(attr), pid, -1, -1, 0)
    if fd < 0:
        raise OSError(ctypes.get_errno(), "perf_event_open: " + os.strerror(ctypes.get_errno()))
    return os.fdopen(fd, "rb", buffering=0)


def expired(signum, frame):
    raise TimeoutError(f"instruction build exceeded {BUILD_SECONDS}s")


def measure(compiler, args, log):
    env = dict(os.environ, MAXON_HASH_SEED="1111111111111111", MAXON_RUN_CACHE_ROOT="off")
    env.pop("MAXON_HASH_TIER", None)
    env.pop("MAXON_MAX_PROCS", None)

    # The child must wait until the event is attached. Exec starts the counter and
    # closes the socket, so an exec error cannot look like a compiler refusal.
    parent, child = socket.socketpair()
    pid = os.fork()
    if pid == 0:
        parent.close()
        try:
            if child.recv(1):
                os.dup2(log.fileno(), 1)
                os.dup2(1, 2)
                os.execve(compiler, [str(compiler), *args], env)
        except OSError as error:
            child.sendall(str(error).encode())
        finally:
            os._exit(1)

    child.close()
    with parent:
        try:
            os.setpgid(pid, pid)
            with counter(pid) as event:
                signal.signal(signal.SIGALRM, expired)
                signal.alarm(BUILD_SECONDS)
                parent.sendall(b"x")
                error = parent.recv(4096)
                if error:
                    raise OSError(error.decode(errors="replace"))
                result = os.waitid(os.P_PID, pid, os.WEXITED | os.WNOWAIT)
                if result.si_code != os.CLD_EXITED:
                    raise RuntimeError(f"compiler ended by signal {result.si_status}")
                if result.si_status:
                    log.seek(0)
                    reason = log.readline(300).decode(errors="replace").strip()
                    print("build refused")
                    print(reason or f"compiler exited {result.si_status}", file=sys.stderr)
                    sys.exit(BUILD_REFUSED)
                if not Path("self").is_file():
                    raise RuntimeError("compiler produced no self build")
                count, enabled, running = READING.unpack(event.read(READING.size))
                if not count or not running or running != enabled:
                    raise RuntimeError(f"invalid instruction count {count}, ran {running}/{enabled} ns")
                return count
        finally:
            signal.alarm(0)
            # Keep the leader's PID until the group has been stopped, even on timeout.
            parent.close()
            with suppress(ProcessLookupError):
                os.killpg(pid, signal.SIGKILL)
            os.waitpid(pid, 0)


def run(binary, archive, *args):
    if sys.platform != "linux" or platform.machine() != "x86_64":
        raise RuntimeError("instruction counter requires x86_64 Linux")
    with tempfile.TemporaryDirectory() as directory, tempfile.TemporaryFile() as log:
        root = Path(directory)
        with tarfile.open(archive) as sources:
            sources.extractall(root, filter="data")
        compiler = root / "compiler"
        shutil.copyfile(binary, compiler)
        compiler.chmod(0o700)
        os.chdir(root)
        return measure(compiler, args, log)


if __name__ == "__main__":
    try:
        print(run(*sys.argv[1:]))
    except Exception as error:
        sys.exit(" ".join(str(error).splitlines()) or type(error).__name__)
