"""Wait until a shell that just started answers at once.

Until then it is still building its windows. A key that gets no answer within a second goes
to the fallback (scripts/shell-key), which on a busy machine is not what a test is about.
"""
import socket
import sys
import time

quick, end = 0, time.monotonic() + 15
while quick < 3:
    if time.monotonic() > end:
        sys.exit(1)
    begun = time.monotonic()
    try:
        with socket.socket(socket.AF_UNIX) as shell:
            shell.settimeout(5)
            shell.connect(sys.argv[1])
            shell.sendall(b'{"op":"press","name":"nothing"}\n')  # closes a menu that is not there
            shell.recv(100)
    except OSError:
        quick = 0
    else:
        quick = quick + 1 if time.monotonic() - begun < 0.1 else 0
    time.sleep(0.05)
