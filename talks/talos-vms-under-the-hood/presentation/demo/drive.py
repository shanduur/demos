#!/usr/bin/env python3
"""Run a command in a 110x30 pseudo-terminal and press Ctrl-] once the guest console
shows a login prompt (beat 2 of demo.sh), so the recording needs no hands on the keyboard."""
import fcntl, os, pty, select, struct, sys, termios, time

COLS, ROWS = 110, 30
PROMPT = b"login:"
DETACH = b"\x1d"

pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])

fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))
tail, detach_at = b"", None
while True:
    if detach_at and time.monotonic() >= detach_at:
        os.write(fd, DETACH)
        detach_at = None
    ready, _, _ = select.select([fd], [], [], 0.2)
    if not ready:
        continue
    try:
        data = os.read(fd, 4096)
    except OSError:  # child closed the pty
        break
    if not data:
        break
    sys.stdout.buffer.write(data)
    sys.stdout.buffer.flush()
    tail = (tail + data)[-256:]
    if PROMPT in tail:
        tail, detach_at = b"", time.monotonic() + 2  # let the prompt sit on screen
_, status = os.waitpid(pid, 0)
sys.exit(os.waitstatus_to_exitcode(status))
