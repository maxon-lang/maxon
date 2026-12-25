"""How often is a program's file still busy after the program ended and was waited for? No Maxon code is in this."""
import errno, os, subprocess, sys, time

def rounds(image, path, arguments, seconds):
    data = open(image, 'rb').read()
    done, held = 0, []
    end = time.time() + seconds
    while time.time() < end:
        done += 1
        began, waited = time.time(), False
        while True:
            try:
                fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o755)
                break
            except OSError as e:
                assert e.errno == errno.ETXTBSY, e
                waited = True
        if waited:
            held.append(round((time.time() - began) * 1000, 1))
        os.write(fd, data)
        os.close(fd)
        subprocess.run([path, *arguments], check=True)
    return f'{done} rounds, {len(held)} busy, longest ms {sorted(held)[-4:]}'

here = os.path.dirname(os.path.abspath(sys.argv[0]))
image = os.path.join(here, 'threads')
path = os.path.join(here, 'copy')
print('kernel', os.uname().release, os.uname().machine)
for count, maps in [('0', '0'), ('4', '0'), ('0', '17'), ('4', '17'), ('16', '17')]:
    print(f'{count} threads, {maps} mappings: {rounds(image, path, [count, maps], 11)}', flush=True)
os.unlink(path)
