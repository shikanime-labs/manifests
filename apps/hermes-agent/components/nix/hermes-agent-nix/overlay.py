"""Run a command with a writable layer over /nix, for a read-only container.

The layer is a mount in a user and mount namespace of the command's own. It
starts empty. If it can't be mounted, the command runs without it.
"""

import ctypes
import os
import shutil
import sys

LAYER = "/var/lib/nix-overlay"
MS_REC = 0x4000
MS_PRIVATE = 0x40000

libc = ctypes.CDLL(None, use_errno=True)


def mount(source, target, fstype, flags, data):
    args = [a and a.encode() for a in (source, target, fstype)]
    if libc.mount(*args, ctypes.c_ulong(flags), data and data.encode()):
        errno = ctypes.get_errno()
        raise OSError(errno, os.strerror(errno), target)


def write(path, text):
    with open(path, "w") as file:
        file.write(text)


def mount_layer():
    uid, gid = os.getuid(), os.getgid()
    os.unshare(os.CLONE_NEWUSER | os.CLONE_NEWNS)
    write("/proc/self/setgroups", "deny")
    write("/proc/self/uid_map", f"{uid} {uid} 1")
    write("/proc/self/gid_map", f"{gid} {gid} 1")
    mount("none", "/", None, MS_REC | MS_PRIVATE, None)
    upper, work = f"{LAYER}/upper", f"{LAYER}/work"
    for path in (upper, work):
        if os.path.exists(path):
            shutil.rmtree(path)
        os.mkdir(path)
    options = f"lowerdir=/nix,upperdir={upper},workdir={work},userxattr"
    mount("overlay", "/nix", "overlay", 0, options)


try:
    mount_layer()
except OSError as error:
    print(f"/nix stays read-only: {error}", file=sys.stderr, flush=True)
os.execvp(sys.argv[1], sys.argv[1:])
