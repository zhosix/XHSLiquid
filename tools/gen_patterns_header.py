#!/usr/bin/env python3
"""从 patterns/patterns.json 生成 C 头文件 Sources/XHSBypassPatterns.h。"""

import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "patterns", "patterns.json")
DST = os.path.join(ROOT, "Sources", "XHSBypassPatterns.h")


def main():
    data = json.load(open(SRC, encoding="utf-8"))
    sites = data["sites"]
    pre = int(data["windowBefore"])
    post = int(data["windowAfter"])
    lines = [
        "// 由 tools/gen_patterns_header.py 根据 patterns/patterns.json 自动生成，请勿手改。",
        "#ifndef XHSBYPASS_PATTERNS_H",
        "#define XHSBYPASS_PATTERNS_H",
        "#include <stdint.h>",
        "#include <stddef.h>",
        "",
        "typedef struct { uint32_t word; uint32_t mask; } XHSBypassWord;",
        "typedef struct {",
        "    const char *name;",
        "    const XHSBypassWord *words;",
        "    uint32_t count;",
        "    uint32_t siteIndex;",
        "} XHSBypassPattern;",
        "",
    ]
    for site in sites:
        words = site["words"]
        masks = site["masks"]
        assert len(words) == len(masks) == pre + post + 1, site["name"]
        lines.append("static const XHSBypassWord kXHSBypassWords_%s[] = {" % site["name"])
        for w, m in zip(words, masks):
            lines.append("    { %s, %s }," % (w, m))
        lines.append("};")
        lines.append("")
    lines.append("static const XHSBypassPattern kXHSBypassPatterns[] = {")
    for site in sites:
        lines.append('    { "%s", kXHSBypassWords_%s, %d, %d },'
                     % (site["name"], site["name"], len(site["words"]), int(data["siteIndex"])))
    lines += [
        "};",
        "",
        "#define XHSBYPASS_PATTERN_COUNT %d" % len(sites),
        "#define XHSBYPASS_WINDOW_BEFORE %d" % pre,
        "#define XHSBYPASS_WINDOW_AFTER %d" % post,
        "#define XHSBYPASS_SITE_INDEX %d" % int(data["siteIndex"]),
        "",
        "#endif",
        "",
    ]
    os.makedirs(os.path.dirname(DST), exist_ok=True)
    with open(DST, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))
    print("wrote", DST)


if __name__ == "__main__":
    sys.exit(main())
