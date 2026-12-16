#!/usr/bin/env python3
"""在 Mach-O 主程序 __text 中验证 patterns/patterns.json 的唯一命中情况。

用法: verify_patterns.py <discover 可执行文件> [patterns.json]
"""

import json
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANCHOR = [0x52800040, 0x52800361, 0x52800022, 0x52800003]


def parse_text(path):
    data = open(path, "rb").read()
    magic, _, _, _, ncmds, _, _, _ = struct.unpack_from("<IiiIIIII", data, 0)
    if magic != 0xFEEDFACF:
        raise SystemExit("仅支持 thin 64-bit arm64 Mach-O")
    pos = 32
    text_seg = None
    sections = []
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, pos)
        body = data[pos + 8:pos + cmdsize]
        if cmd == 0x19:
            segname = body[:16].rstrip(b"\0").decode()
            if segname == "__TEXT":
                text_seg = struct.unpack_from("<QQQQ", body, 16)
            nsects = struct.unpack_from("<I", body, 56)[0]
            p = 64
            for _ in range(nsects):
                s = body[p:p + 80]
                p += 80
                sn = s[:16].rstrip(b"\0").decode()
                sg = s[16:32].rstrip(b"\0").decode()
                addr, size = struct.unpack_from("<QQ", s, 32)
                off = struct.unpack_from("<I", s, 48)[0]
                sections.append((sg, sn, addr, size, off))
        pos += cmdsize
    text = next((x for x in sections if x[0] == "__TEXT" and x[1] == "__text"), None)
    if not text or not text_seg:
        raise SystemExit("找不到 __TEXT,__text")
    return data, text, text_seg


def match(pat, data, text, site_idx, site_off):
    t_addr, t_size, t_off = text[2], text[3], text[4]
    rel = site_off
    for k, (w, m) in enumerate(zip(pat["words"], pat["masks"])):
        if k == site_idx:
            continue
        off = rel + 4 * (k - site_idx)
        if off < 0 or off + 4 > t_size:
            return False
        cur = struct.unpack_from("<I", data, t_off + off)[0]
        mask = int(m, 16)
        if mask and (cur & mask) != (int(w, 16) & mask):
            return False
    return True


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    binary = sys.argv[1]
    pj = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "patterns", "patterns.json")
    profile = json.load(open(pj, encoding="utf-8"))
    data, text, _ = parse_text(binary)
    t_addr, t_size, t_off = text[2], text[3], text[4]
    pre = int(profile["windowBefore"])
    post = int(profile["windowAfter"])
    site_idx = int(profile["siteIndex"])
    text_bytes = data[t_off:t_off + t_size]
    anchor_bytes = struct.pack("<4I", *ANCHOR)
    candidates = []
    pos = 0
    while True:
        j = text_bytes.find(anchor_bytes, pos)
        if j < 0:
            break
        w_off = j + 16
        if w_off + 4 <= len(text_bytes):
            w = struct.unpack_from("<I", text_bytes, w_off)[0]
            if (w & 0xFC000000) == 0x94000000:
                candidates.append(w_off)
        pos = j + 4
    print("binary:", binary)
    print("candidates with (2,27,1,0) check:", len(candidates))
    expected = {s["name"]: s.get("expectedAddress") for s in profile["sites"]}
    ok_all = True
    for site in profile["sites"]:
        hits = [off for off in candidates
                if match(site, data, text, site_idx, off)]
        addrs = ["0x%x" % (t_addr + off) for off in hits]
        ok = len(hits) == 1
        if ok and expected.get(site["name"]):
            ok = addrs[0].lower() == expected[site["name"]].lower()
        if not ok:
            ok_all = False
        print("  %-28s hits=%d %s %s" % (site["name"], len(hits), addrs[:5],
                                          "OK" if ok else "FAIL"))
    print("ALL OK" if ok_all else "SOME FAIL")
    return 0 if ok_all else 1


if __name__ == "__main__":
    sys.exit(main())
