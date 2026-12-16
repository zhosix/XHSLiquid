//
//  XHSLiquid.m
//  XHSLiquid
//
//  小红书液态玻璃底栏：iOS 27.1 版本检查绕过插件（独立 dylib）。
//  作者：zhosix
//  交流群：QQ 1045595997 / Telegram @sidekitezhosix
//
//  原理：
//  1. iOS 27 的 TXM 禁止运行时修改可执行代码页（向 __TEXT 申请写权限会永久丢失
//     执行权限并触发 CODESIGNING Invalid Page），因此本插件不写任何代码页。
//  2. 扫描主程序 __TEXT,__text 的 8 个安全检查特征码，得到 8 个版本检查调用点的
//     返回地址白名单（等效于把 8 个 bl 改成 mov w0,#1，但只读代码）。
//  3. 把主程序 __DATA_CONST,__got 中的 __availability_version_check 指针改为
//     包装函数（数据页可写，不涉及代码签名）。只有当调用方的返回地址命中白名单
//     时返回 true（iOS 27.1+），其余路径原样转发给系统实现，避免误触发
//     27.1-only UIKit API 路径。
//

#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach/mach.h>
#import <mach/vm_prot.h>
#import <dlfcn.h>
#import <stdint.h>
#import <pthread.h>
#import <string.h>

#import "XHSBypassPatterns.h"
#import "XHSBypassInfo.h"
#import "XHSBypassPanel.h"

#define XHS_CHECK_ARG0 0x52800040u  // mov w0, #2
#define XHS_CHECK_ARG1 0x52800361u  // mov w1, #0x1b (27)
#define XHS_CHECK_ARG2 0x52800022u  // mov w2, #1
#define XHS_CHECK_ARG3 0x52800003u  // mov w3, #0
#define XHS_BL_MASK    0xFC000000u
#define XHS_BL_VALUE   0x94000000u

typedef BOOL (*XHSAvailabilityCheckFn)(uint32_t, const void *);

static XHSAvailabilityCheckFn gOrigAvailabilityCheck = NULL;
static uintptr_t gWhitelist[XHSBYPASS_PATTERN_COUNT];
static uint32_t gWhitelistCount = 0;

#pragma mark - Version check hook

static inline uintptr_t XHSLoadWord(uintptr_t address) {
    uintptr_t value;
    __asm__ volatile("ldr %0, [%1]" : "=r"(value) : "r"(address) : "memory");
    return value;
}

static BOOL XHSIsWhitelistedCaller(void) {
    if (!gWhitelistCount) return NO;
    // _stdlib_isOSVersionAtLeast 入口没有建立 x29 帧指针，而是把调用方 LR
    // 保存在自身栈帧里；从当前栈向上有界扫描（不越过线程栈顶）查找白名单返回地址。
    volatile uintptr_t marker = 0;
    uintptr_t base = (uintptr_t)&marker;
    uintptr_t stackTop = (uintptr_t)pthread_get_stackaddr_np(pthread_self());
    if (stackTop <= base + 16) return NO;
    size_t scanBytes = 0x2000;
    size_t available = stackTop - base - 8;
    if (scanBytes > available) scanBytes = available;
    for (size_t i = 0; i < scanBytes / sizeof(uintptr_t); i++) {
        uintptr_t value = XHSLoadWord(base + i * sizeof(uintptr_t));
        if (!value) continue;
        uintptr_t masked = value & 0x0000FFFFFFFFFFFFULL;
        for (uint32_t j = 0; j < gWhitelistCount; j++) {
            if (value == gWhitelist[j] || masked == gWhitelist[j]) return YES;
        }
    }
    return NO;
}

static BOOL XHSHook_availability_version_check(uint32_t kind, const void *args) {
    if (XHSIsWhitelistedCaller()) return YES;
    return gOrigAvailabilityCheck ? gOrigAvailabilityCheck(kind, args) : NO;
}

#pragma mark - Mach-O helpers

typedef struct {
    const struct mach_header_64 *header;
    intptr_t slide;
    uintptr_t textAddress;
    size_t textSize;
} XHSImageInfo;

static BOOL XHSFindMainImage(XHSImageInfo *info) {
    uint32_t imageCount = _dyld_image_count();
    for (uint32_t idx = 0; idx < imageCount; idx++) {
        const struct mach_header *raw = _dyld_get_image_header(idx);
        if (!raw || raw->magic != MH_MAGIC_64 || raw->filetype != MH_EXECUTE) continue;
        const struct mach_header_64 *header = (const struct mach_header_64 *)raw;
        const struct load_command *lc = (const struct load_command *)(header + 1);
        const struct segment_command_64 *textSeg = NULL;
        const struct section_64 *textSect = NULL;
        for (uint32_t i = 0; i < header->ncmds; i++) {
            if (lc->cmd == LC_SEGMENT_64) {
                const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
                if (strncmp(seg->segname, "__TEXT", 16) == 0) {
                    textSeg = seg;
                    const struct section_64 *sects = (const struct section_64 *)(seg + 1);
                    for (uint32_t j = 0; j < seg->nsects; j++) {
                        if (strncmp(sects[j].sectname, "__text", 16) == 0) {
                            textSect = &sects[j];
                            break;
                        }
                    }
                }
            }
            lc = (const struct load_command *)((const uint8_t *)lc + lc->cmdsize);
        }
        if (textSeg && textSect) {
            info->header = header;
            info->slide = _dyld_get_image_vmaddr_slide(idx);
            info->textAddress = (uintptr_t)header + (uintptr_t)(textSect->addr - textSeg->vmaddr);
            info->textSize = (size_t)textSect->size;
            return YES;
        }
    }
    return NO;
}

static NSString *XHSHex(uintptr_t value) {
    return [NSString stringWithFormat:@"0x%lx", (unsigned long)value];
}

static NSString *XHSProtString(uintptr_t address) {
    vm_address_t addr = (vm_address_t)address;
    vm_size_t size = 0;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t object = MACH_PORT_NULL;
    kern_return_t kr = vm_region_64(mach_task_self(), &addr, &size,
                                    VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info,
                                    &count, &object);
    if (kr != KERN_SUCCESS) return [NSString stringWithFormat:@"?%d", kr];
    NSMutableString *s = [NSMutableString string];
    if (info.protection & VM_PROT_READ) [s appendString:@"r"];
    if (info.protection & VM_PROT_WRITE) [s appendString:@"w"];
    if (info.protection & VM_PROT_EXECUTE) [s appendString:@"x"];
    [s appendString:@"/"];
    if (info.max_protection & VM_PROT_READ) [s appendString:@"r"];
    if (info.max_protection & VM_PROT_WRITE) [s appendString:@"w"];
    if (info.max_protection & VM_PROT_EXECUTE) [s appendString:@"x"];
    return s;
}

#pragma mark - Pattern scanning

static void XHSScanPatterns(const XHSImageInfo *image, NSMutableArray<NSString *> *log) {
    const uint32_t *words = (const uint32_t *)image->textAddress;
    size_t wordCount = image->textSize / sizeof(uint32_t);
    uint32_t matchCount[XHSBYPASS_PATTERN_COUNT] = {0};
    size_t matchOffset[XHSBYPASS_PATTERN_COUNT] = {0};

    for (size_t i = 4; i < wordCount; i++) {
        if (words[i - 4] != XHS_CHECK_ARG0 ||
            words[i - 3] != XHS_CHECK_ARG1 ||
            words[i - 2] != XHS_CHECK_ARG2 ||
            words[i - 1] != XHS_CHECK_ARG3) {
            continue;
        }
        if ((words[i] & XHS_BL_MASK) != XHS_BL_VALUE) continue;
        for (uint32_t p = 0; p < XHSBYPASS_PATTERN_COUNT; p++) {
            const XHSBypassPattern *pat = &kXHSBypassPatterns[p];
            int64_t relStart = -(int64_t)pat->siteIndex;
            int64_t relEnd = (int64_t)pat->count - 1 - (int64_t)pat->siteIndex;
            if ((int64_t)i + relStart < 0 || (int64_t)i + relEnd >= (int64_t)wordCount) continue;
            BOOL ok = YES;
            for (uint32_t k = 0; k < pat->count; k++) {
                if (k == pat->siteIndex) continue;
                uint32_t mask = pat->words[k].mask;
                if (!mask) continue;
                uint32_t word = words[(size_t)((int64_t)i + (int64_t)k - (int64_t)pat->siteIndex)];
                if ((word & mask) != (pat->words[k].word & mask)) {
                    ok = NO;
                    break;
                }
            }
            if (ok) {
                if (matchCount[p] == 0) {
                    matchOffset[p] = (size_t)((uintptr_t)&words[i] - image->textAddress);
                }
                matchCount[p]++;
            }
        }
    }

    gWhitelistCount = 0;
    for (uint32_t p = 0; p < XHSBYPASS_PATTERN_COUNT; p++) {
        const char *name = kXHSBypassPatterns[p].name;
        if (matchCount[p] == 1) {
            uintptr_t callSite = image->textAddress + matchOffset[p];
            if (gWhitelistCount < XHSBYPASS_PATTERN_COUNT) {
                // bl 指令执行后的返回地址为调用点 + 4。
                gWhitelist[gWhitelistCount++] = callSite + 4;
            }
            [log addObject:[NSString stringWithFormat:@"MATCH %s @ %@", name, XHSHex(callSite)]];
        } else if (matchCount[p] == 0) {
            [log addObject:[NSString stringWithFormat:@"MISS %s (no match)", name]];
        } else {
            [log addObject:[NSString stringWithFormat:@"SKIP %s (ambiguous=%u)", name, matchCount[p]]];
        }
    }
    [log addObject:[NSString stringWithFormat:@"patterns matched: %u/%u",
                    gWhitelistCount, (unsigned)XHSBYPASS_PATTERN_COUNT]];
}

#pragma mark - Availability GOT hook

static BOOL XHSDecodeADRP(uint32_t word, uintptr_t pc, uint8_t *rdOut, uintptr_t *pageOut) {
    if ((word & 0x9F000000u) != 0x90000000u) return NO;
    uint8_t rd = (uint8_t)(word & 0x1F);
    uint64_t immlo = (word >> 29) & 0x3;
    uint64_t immhi = (word >> 5) & 0x7FFFF;
    int64_t imm = (int64_t)((immhi << 2) | immlo);
    if (imm & (1 << 20)) imm |= ~((1LL << 21) - 1);
    imm <<= 12;
    if (rdOut) *rdOut = rd;
    if (pageOut) *pageOut = (uintptr_t)((int64_t)(pc & ~(uintptr_t)0xFFF) + imm);
    return YES;
}

static uintptr_t XHSDecodeBLTarget(uintptr_t pc) {
    uint32_t word = *(const uint32_t *)pc;
    if ((word & XHS_BL_MASK) != XHS_BL_VALUE) return 0;
    int32_t imm26 = (int32_t)(word & 0x03FFFFFFu);
    if (imm26 & 0x02000000) imm26 |= (int32_t)0xFC000000u;
    return (uintptr_t)((int64_t)pc + ((int64_t)imm26 << 2));
}

static uintptr_t XHSFollowBranchThunk(uintptr_t addr, const XHSImageInfo *image) {
    uintptr_t start = image->textAddress;
    uintptr_t end = start + image->textSize;
    for (int depth = 0; depth < 8; depth++) {
        if (addr < start || addr + 4 > end || (addr & 3)) return addr;
        uint32_t word = *(const uint32_t *)addr;
        if ((word & 0xFC000000u) != 0x14000000u) return addr;
        int32_t imm26 = (int32_t)(word & 0x03FFFFFFu);
        if (imm26 & 0x02000000) imm26 |= (int32_t)0xFC000000u;
        uintptr_t next = (uintptr_t)((int64_t)addr + ((int64_t)imm26 << 2));
        if (next == addr || next < start || next >= end) return addr;
        addr = next;
    }
    return addr;
}

// 解码 adrp x16, page; ldr x16, [x16, #imm]; br x16 形式的 GOT stub。
static BOOL XHSDecodeGOTStub(uintptr_t stub, uintptr_t *slotOut) {
    uint32_t w0 = *(const uint32_t *)stub;
    uint32_t w1 = *(const uint32_t *)(stub + 4);
    uint32_t w2 = *(const uint32_t *)(stub + 8);
    uint8_t rd = 0;
    uintptr_t page = 0;
    if (!XHSDecodeADRP(w0, stub, &rd, &page) || rd != 16) return NO;
    if ((w1 & 0xFFC00000u) != 0xF9400000u) return NO;
    if ((w1 & 0x1F) != 16 || ((w1 >> 5) & 0x1F) != 16) return NO;
    uint32_t imm12 = (w1 >> 10) & 0xFFF;
    if (w2 != 0xD61F0200u) return NO; // br x16
    if (slotOut) *slotOut = page + ((uintptr_t)imm12 << 3);
    return YES;
}

// 从主程序里任意一个已命中的检查点反查 _stdlib_isOSVersionAtLeast，
// 再解析它调用 __availability_version_check 的 GOT stub。
static uintptr_t XHSFindAvailabilityGOTSlot(const XHSImageInfo *image,
                                            uintptr_t checkCallSite,
                                            NSMutableArray<NSString *> *log) {
    uintptr_t wrapper = XHSFollowBranchThunk(XHSDecodeBLTarget(checkCallSite), image);
    if (wrapper < image->textAddress || wrapper + 0x40 > image->textAddress + image->textSize) {
        [log addObject:@"MISS version wrapper target invalid"];
        return 0;
    }
    [log addObject:[NSString stringWithFormat:@"version wrapper=%@", XHSHex(wrapper)]];

    uintptr_t wrapperEnd = wrapper + 0x80;
    uintptr_t lastSlot = 0;
    for (uintptr_t pc = wrapper; pc + 4 <= wrapperEnd; pc += 4) {
        uintptr_t blTarget = XHSDecodeBLTarget(pc);
        if (!blTarget) continue;
        blTarget = XHSFollowBranchThunk(blTarget, image);
        uintptr_t slot = 0;
        if (!XHSDecodeGOTStub(blTarget, &slot)) continue;
        if (slot < 0x100000000ULL) continue;
        uintptr_t val = *(uintptr_t *)slot;
        Dl_info dl = {0};
        const char *sym = (dladdr((void *)val, &dl) && dl.dli_sname) ? dl.dli_sname : "?";
        [log addObject:[NSString stringWithFormat:@"wrapper BL @%@ stub=%@ got=%@ val=%@ sym=%s",
                        XHSHex(pc), XHSHex(blTarget), XHSHex(slot), XHSHex(val), sym]];
        if (strstr(sym, "availability_version_check") != NULL) {
            return slot;
        }
        lastSlot = slot;
    }
    if (lastSlot) {
        [log addObject:@"fallback: 使用 wrapper 内最后一个 GOT stub"];
    }
    return lastSlot;
}

static BOOL XHSInstallAvailabilityHook(const XHSImageInfo *image,
                                       uintptr_t checkCallSite,
                                       NSMutableArray<NSString *> *log) {
    uintptr_t slot = XHSFindAvailabilityGOTSlot(image, checkCallSite, log);
    if (!slot) {
        [log addObject:@"MISS __availability_version_check GOT slot not found"];
        return NO;
    }
    uintptr_t orig = *(uintptr_t *)slot;
    if (!orig) {
        [log addObject:@"MISS GOT slot value is NULL"];
        return NO;
    }
    gOrigAvailabilityCheck = (XHSAvailabilityCheckFn)orig;

    vm_address_t page = (vm_address_t)(slot & ~(uintptr_t)(vm_page_size - 1));
    vm_size_t length = vm_page_size;
    NSString *before = XHSProtString(slot);
    kern_return_t kr = vm_protect(mach_task_self(), page, length, FALSE,
                                  VM_PROT_READ | VM_PROT_WRITE);
    NSString *mid = XHSProtString(slot);
    if (kr != KERN_SUCCESS) {
        [log addObject:[NSString stringWithFormat:@"FAIL GOT vm_protect(RW)=%d prot=%@->%@",
                        kr, before, mid]];
        return NO;
    }
    *(void **)slot = (void *)&XHSHook_availability_version_check;
    kern_return_t rk = vm_protect(mach_task_self(), page, length, FALSE, VM_PROT_READ);
    NSString *after = XHSProtString(slot);
    BOOL hooked = (*(void **)slot == (void *)&XHSHook_availability_version_check);
    [log addObject:[NSString stringWithFormat:@"HOOK GOT @ %@ orig=%@ new=%p prot=%@->%@->%@ restore=%d ok=%d",
                    XHSHex(slot), XHSHex(orig), &XHSHook_availability_version_check,
                    before, mid, after, rk, hooked]];
    return hooked;
}

#pragma mark - Marker / log

static void XHSWriteLogAndMarker(NSArray<NSString *> *logLines,
                                 BOOL complete,
                                 NSUInteger patched,
                                 NSUInteger expected,
                                 NSArray<NSString *> *sites,
                                 NSDictionary<NSString *, id> *extra) {
    NSMutableDictionary *marker = [NSMutableDictionary dictionary];
    marker[@"schema"] = @1;
    marker[@"name"] = XHS_BYPASS_NAME;
    marker[@"version"] = XHS_BYPASS_VERSION;
    marker[@"author"] = XHS_BYPASS_AUTHOR;
    marker[@"copyright"] = XHS_BYPASS_COPYRIGHT;
    marker[@"qqGroup"] = XHS_BYPASS_QQ_GROUP;
    marker[@"qqGroupURL"] = XHS_BYPASS_QQ_URL;
    marker[@"telegram"] = XHS_BYPASS_TG_HANDLE;
    marker[@"telegramURL"] = XHS_BYPASS_TG_URL;
    marker[@"bundleId"] = NSBundle.mainBundle.bundleIdentifier ?: @"";
    marker[@"complete"] = @(complete);
    marker[@"patched"] = @(patched);
    marker[@"expected"] = @(expected);
    marker[@"sites"] = sites;
    if (extra) [marker addEntriesFromDictionary:extra];

    NSString *home = NSHomeDirectory();
    NSString *markerPath = [home stringByAppendingPathComponent:XHS_BYPASS_MARKER_REL];
    NSString *logPath = [home stringByAppendingPathComponent:XHS_BYPASS_LOG_REL];
    NSFileManager *fm = NSFileManager.defaultManager;
    [fm createDirectoryAtPath:[markerPath stringByDeletingLastPathComponent]
  withIntermediateDirectories:YES attributes:nil error:nil];
    [fm createDirectoryAtPath:[logPath stringByDeletingLastPathComponent]
  withIntermediateDirectories:YES attributes:nil error:nil];
    BOOL markerOK = [marker writeToFile:markerPath atomically:YES];
    NSMutableArray<NSString *> *wrapped = [logLines mutableCopy];
    [wrapped addObject:[NSString stringWithFormat:@"marker=%@ write=%@",
                        markerPath, markerOK ? @"ok" : @"failed"]];
    NSString *logText = [[wrapped componentsJoinedByString:@"\n"] stringByAppendingString:@"\n"];
    [logText writeToFile:logPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    for (NSString *line in wrapped) {
        NSLog(@"[%@] %@", XHS_BYPASS_NAME, line);
    }
}

#pragma mark - Entry

static void XHSRunBypass(void) {
    NSMutableArray<NSString *> *log = [NSMutableArray array];
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier ?: @"";
    [log addObject:[NSString stringWithFormat:@"%@ %@ | %@ | %@",
                    XHS_BYPASS_NAME, XHS_BYPASS_VERSION, XHS_BYPASS_AUTHOR, XHS_BYPASS_COPYRIGHT]];
    [log addObject:[NSString stringWithFormat:@"community: QQ %@ | Telegram %@",
                    XHS_BYPASS_QQ_GROUP, XHS_BYPASS_TG_HANDLE]];
    [log addObject:[NSString stringWithFormat:@"bundle=%@ system=%@ mode=got-whitelist",
                    bundleID, NSProcessInfo.processInfo.operatingSystemVersionString]];

    XHSImageInfo image = {0};
    BOOL imageOK = XHSFindMainImage(&image);
    if (imageOK) {
        [log addObject:[NSString stringWithFormat:@"main __text=0x%lx size=0x%lx slide=0x%lx",
                        (unsigned long)image.textAddress,
                        (unsigned long)image.textSize,
                        (unsigned long)image.slide]];
    } else {
        [log addObject:@"ERROR: main executable __TEXT,__text not found"];
    }

    uintptr_t checkSite = 0;
    if (imageOK) {
        XHSScanPatterns(&image, log);
        if (gWhitelistCount > 0) checkSite = gWhitelist[0] - 4;
    }

    BOOL gotOK = imageOK && checkSite != 0 && XHSInstallAvailabilityHook(&image, checkSite, log);
    BOOL complete = gotOK && gWhitelistCount == XHSBYPASS_PATTERN_COUNT;
    [log addObject:[NSString stringWithFormat:@"result: %u/%u sites whitelisted, availabilityHooked=%d complete=%d",
                    gWhitelistCount, (unsigned)XHSBYPASS_PATTERN_COUNT, gotOK, complete]];

    NSMutableArray<NSString *> *siteNames = [NSMutableArray array];
    for (uint32_t i = 0; i < XHSBYPASS_PATTERN_COUNT; i++) {
        [siteNames addObject:[NSString stringWithUTF8String:kXHSBypassPatterns[i].name]];
    }
    NSDictionary *extra = @{
        @"mode": @"got-whitelist",
        @"gotHooked": @(gotOK),
        @"matched": @(gWhitelistCount),
    };
    XHSWriteLogAndMarker(log, complete, gWhitelistCount, XHSBYPASS_PATTERN_COUNT, siteNames, extra);
    XHSBypassInstallPanel(complete, gWhitelistCount, XHSBYPASS_PATTERN_COUNT);
}

__attribute__((constructor))
static void XHSBypassConstructor(void) {
    @autoreleasepool {
        XHSRunBypass();
    }
}
