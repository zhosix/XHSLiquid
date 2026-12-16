#!/usr/bin/env python3
"""向 .app 主程序添加 LC_LOAD_DYLIB，并把 dylib 复制到 .app/Frameworks。

用法: inject_dylib.py <App.app> <dylib> [install_name]
默认 install_name 为 @executable_path/Frameworks/<dylib 文件名>。
修改后需要重新签名整个 .app（以及 dylib）。
"""

import os
import plistlib
import shutil
import struct
import sys

MH_MAGIC_64 = 0xFEEDFACF
LC_LOAD_DYLIB = 0x0C
LC_SEGMENT_64 = 0x19


def first_section_offset(data, ncmds):
    pos = 32
    best = None
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, pos)
        if cmd == LC_SEGMENT_64:
            nsects = struct.unpack_from("<I", data, pos + 8 + 56)[0]
            p = pos + 8 + 64
            for _ in range(nsects):
                off = struct.unpack_from("<I", data, p + 48)[0]
                if off and (best is None or off < best):
                    best = off
                p += 80
        pos += cmdsize
    return best


def existing_dylibs(data, ncmds):
    pos = 32
    out = set()
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, pos)
        if cmd == LC_LOAD_DYLIB:
            name_off = struct.unpack_from("<I", data, pos + 8)[0]
            raw = data[pos + name_off:pos + cmdsize].split(b"\0", 1)[0]
            out.add(raw.decode("utf-8", "replace"))
        pos += cmdsize
    return out


def add_load_dylib(binary_path, install_name):
    data = bytearray(open(binary_path, "rb").read())
    magic, cputype, cpusub, filetype, ncmds, sizeofcmds, flags, res = struct.unpack_from("<IiiIIIII", data, 0)
    if magic != MH_MAGIC_64:
        raise SystemExit("只支持 thin 64-bit Mach-O: %s" % binary_path)
    if install_name in existing_dylibs(data, ncmds):
        print("LC_LOAD_DYLIB already present:", install_name)
        return False
    name = install_name.encode("utf-8") + b"\0"
    cmdsize = (24 + len(name) + 7) & ~7
    header_end = 32 + sizeofcmds
    first_off = first_section_offset(data, ncmds)
    if first_off is None or header_end + cmdsize > first_off:
        raise SystemExit("头部 load command 预留空间不足: need %d, avail %d"
                         % (cmdsize, (first_off or 0) - header_end))
    cmd = struct.pack("<IIIIII", LC_LOAD_DYLIB, cmdsize, 24, 0, 0x00010000, 0x00010000)
    cmd += name
    cmd += b"\0" * (cmdsize - len(cmd))
    data[header_end:header_end + cmdsize] = cmd
    struct.pack_into("<I", data, 16, ncmds + 1)
    struct.pack_into("<I", data, 20, sizeofcmds + cmdsize)
    mode = os.stat(binary_path).st_mode
    open(binary_path, "wb").write(data)
    os.chmod(binary_path, mode)
    print("added LC_LOAD_DYLIB:", install_name)
    return True


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    app = os.path.abspath(sys.argv[1])
    dylib = os.path.abspath(sys.argv[2])
    info = plistlib.load(open(os.path.join(app, "Info.plist"), "rb"))
    exe_name = info["CFBundleExecutable"]
    exe_path = os.path.join(app, exe_name)
    frameworks = os.path.join(app, "Frameworks")
    os.makedirs(frameworks, exist_ok=True)
    dest = os.path.join(frameworks, os.path.basename(dylib))
    shutil.copy2(dylib, dest)
    install_name = sys.argv[3] if len(sys.argv) > 3 else "@executable_path/Frameworks/" + os.path.basename(dylib)
    add_load_dylib(exe_path, install_name)
    print("copied dylib ->", dest)


if __name__ == "__main__":
    main()
