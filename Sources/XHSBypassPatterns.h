// 由 tools/gen_patterns_header.py 根据 patterns/patterns.json 自动生成，请勿手改。
#ifndef XHSBYPASS_PATTERNS_H
#define XHSBYPASS_PATTERNS_H
#include <stdint.h>
#include <stddef.h>

typedef struct { uint32_t word; uint32_t mask; } XHSBypassWord;
typedef struct {
    const char *name;
    const XHSBypassWord *words;
    uint32_t count;
    uint32_t siteIndex;
} XHSBypassPattern;

static const XHSBypassWord kXHSBypassWords_useLiquidGlass[] = {
    { 0x910043fd, 0xffffffff },
    { 0xaa0003f3, 0xffffffff },
    { 0xb002d6a8, 0x00000000 },
    { 0xb9836914, 0xffc003ff },
    { 0xf8746800, 0xffffffff },
    { 0xb5000360, 0x00000000 },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x946d4a19, 0x00000000 },
    { 0x34000140, 0x00000000 },
    { 0xb002d368, 0x00000000 },
    { 0xf9451500, 0xffc003ff },
    { 0x947a15ad, 0x00000000 },
    { 0x340000c0, 0x00000000 },
};

static const XHSBypassWord kXHSBypassWords_viewIsAppearing[] = {
    { 0xf940a901, 0xffc003ff },
    { 0x910003e0, 0xffffffff },
    { 0x94487794, 0x00000000 },
    { 0xaa1303e0, 0xffffffff },
    { 0x9447cb7f, 0x00000000 },
    { 0x340003a0, 0x00000000 },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x94465c12, 0x00000000 },
    { 0x340002e0, 0x00000000 },
    { 0xaa1303e0, 0xffffffff },
    { 0x9447350e, 0x00000000 },
    { 0xaa1303e0, 0xffffffff },
    { 0x94477c50, 0x00000000 },
};

static const XHSBypassWord kXHSBypassWords_selectedContentController[] = {
    { 0xf945c908, 0xffffffff },
    { 0x8b080280, 0xffffffff },
    { 0x9470f14d, 0x00000000 },
    { 0xb4001600, 0x00000000 },
    { 0xaa0003f4, 0xffffffff },
    { 0x52800033, 0xffffffff },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x946d3309, 0x00000000 },
    { 0x34003fe0, 0x00000000 },
    { 0xb90027f6, 0xffffffff },
    { 0xf90017f4, 0xffffffff },
    { 0xaa1903f4, 0xffffffff },
    { 0x97fffc07, 0x00000000 },
};

static const XHSBypassWord kXHSBypassWords_setPublishLongPress[] = {
    { 0x9470f3b4, 0x00000000 },
    { 0x17ffffc4, 0x00000000 },
    { 0xaa1303e0, 0xffffffff },
    { 0x940017e7, 0x00000000 },
    { 0x36001080, 0x00000000 },
    { 0xf90003f9, 0xffffffff },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x946d3595, 0x00000000 },
    { 0x34000fa0, 0x00000000 },
    { 0xaa1603e0, 0xffffffff },
    { 0x9470ee4f, 0x00000000 },
    { 0xaa0003f6, 0xffffffff },
    { 0x947a5eb8, 0x00000000 },
};

static const XHSBypassWord kXHSBypassWords_adapterActivateHelper[] = {
    { 0xa9035ff8, 0xffffffff },
    { 0xa90457f6, 0xffffffff },
    { 0xa9054ff4, 0xffffffff },
    { 0xa9067bfd, 0xffffffff },
    { 0x910183fd, 0xffffffff },
    { 0xaa1403f3, 0xffffffff },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x946d2f12, 0x00000000 },
    { 0x34001be0, 0x00000000 },
    { 0xd0034c48, 0x00000000 },
    { 0xf945c908, 0xffffffff },
    { 0x8b080260, 0xffffffff },
    { 0x9470ed49, 0x00000000 },
};

static const XHSBypassWord kXHSBypassWords_adapterActivate[] = {
    { 0xaa0003f5, 0xffffffff },
    { 0x9487d05d, 0x00000000 },
    { 0xaa1d03fd, 0xffffffff },
    { 0x9470e1e9, 0x00000000 },
    { 0xb4000340, 0x00000000 },
    { 0x9470e1d8, 0x00000000 },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x946d291c, 0x00000000 },
    { 0x34000260, 0x00000000 },
    { 0xaa1303e0, 0xffffffff },
    { 0x94825c71, 0x00000000 },
    { 0xaa1503e0, 0xffffffff },
    { 0x94825c6f, 0x00000000 },
};

static const XHSBypassWord kXHSBypassWords_refreshAppearance[] = {
    { 0xd280001c, 0xffffffff },
    { 0xd2800019, 0xffffffff },
    { 0x1400005a, 0x00000000 },
    { 0xaa1403f3, 0xffffffff },
    { 0x52800028, 0xffffffff },
    { 0x38366a88, 0xffffffff },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x946d28a8, 0x00000000 },
    { 0x34000980, 0x00000000 },
    { 0x9002d328, 0x00000000 },
    { 0xf9451500, 0xffc003ff },
    { 0x9470e155, 0x00000000 },
    { 0x9479f43b, 0x00000000 },
};

static const XHSBypassWord kXHSBypassWords_forwardingTarget[] = {
    { 0xaa1603e0, 0xffffffff },
    { 0x9470cca7, 0x00000000 },
    { 0xb4000517, 0x00000000 },
    { 0xaa1703e0, 0xffffffff },
    { 0x9470cca4, 0x00000000 },
    { 0x52800036, 0xffffffff },
    { 0x52800040, 0xffffffff },
    { 0x52800361, 0xffffffff },
    { 0x52800022, 0xffffffff },
    { 0x52800003, 0xffffffff },
    { 0x946d13e7, 0x00000000 },
    { 0x340003e0, 0x00000000 },
    { 0x38386a96, 0xffffffff },
    { 0x97ffdfc0, 0x00000000 },
    { 0xaa0003f7, 0xffffffff },
    { 0x94865412, 0x00000000 },
};

static const XHSBypassPattern kXHSBypassPatterns[] = {
    { "useLiquidGlass", kXHSBypassWords_useLiquidGlass, 16, 10 },
    { "viewIsAppearing", kXHSBypassWords_viewIsAppearing, 16, 10 },
    { "selectedContentController", kXHSBypassWords_selectedContentController, 16, 10 },
    { "setPublishLongPress", kXHSBypassWords_setPublishLongPress, 16, 10 },
    { "adapterActivateHelper", kXHSBypassWords_adapterActivateHelper, 16, 10 },
    { "adapterActivate", kXHSBypassWords_adapterActivate, 16, 10 },
    { "refreshAppearance", kXHSBypassWords_refreshAppearance, 16, 10 },
    { "forwardingTarget", kXHSBypassWords_forwardingTarget, 16, 10 },
};

#define XHSBYPASS_PATTERN_COUNT 8
#define XHSBYPASS_WINDOW_BEFORE 10
#define XHSBYPASS_WINDOW_AFTER 5
#define XHSBYPASS_SITE_INDEX 10

#endif
