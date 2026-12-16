//
//  XHSConfigCore.m
//  小红书配置读写核心：JSON 快照 + MMKV v3 + .crc 同步写入、回读校验与回滚。
//  MMKV 编解码参考 RedGlassSwitch（GPL-3.0）与「液态玻璃助手」XHSConfig.m。
//

#import "XHSConfigCore.h"
#import <CoreFoundation/CoreFoundation.h>
#import <zlib.h>
#import <sys/stat.h>
#import <sys/sysctl.h>
#import <unistd.h>
#import <fcntl.h>
#import <errno.h>
#import <string.h>

static NSString *const kXHSConfigDomain = @"XHSBypass.Config";
static NSString *const kXHSRepresentationRelative =
    @"Documents/XYStorageCoreRoot/Infra/storage.infra.configCenter/Files/storage.infra.configCenter.representation";
static NSString *const kXHSSpecialRelative =
    @"Documents/XYStorageCoreRoot/Infra/storage.infra.configCenter/KVPairs/specialCharacter";
static NSString *const kXHSKnownKVName = @"c79ecfc23ec6bfdefa17a0faa8d3e7aa";
static NSString *const kXHSModelKey = @"ios_device_foldable_arr";
static NSString *const kXHSCacheKey = @"ios_device_foldable_use_once";

static NSError *XHSConfigError(NSString *message) {
    return [NSError errorWithDomain:kXHSConfigDomain code:1
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

#pragma mark - File helpers

static BOOL XHSFileExists(NSString *path) {
    return path.length > 0 && [NSFileManager.defaultManager fileExistsAtPath:path];
}

static NSData *XHSReadFile(NSString *path) {
    if (!XHSFileExists(path)) return nil;
    return [NSData dataWithContentsOfFile:path options:0 error:nil];
}

static BOOL XHSWriteFile(NSData *data, NSString *path) {
    int fd = open(path.fileSystemRepresentation, O_WRONLY | O_TRUNC | O_CLOEXEC);
    if (fd < 0) return NO;
    const uint8_t *bytes = data.bytes;
    NSUInteger remaining = data.length;
    NSUInteger offset = 0;
    BOOL ok = YES;
    while (remaining > 0) {
        ssize_t written = write(fd, bytes + offset, remaining);
        if (written <= 0) {
            if (errno == EINTR) continue;
            ok = NO;
            break;
        }
        offset += (NSUInteger)written;
        remaining -= (NSUInteger)written;
    }
    if (ok) fsync(fd);
    close(fd);
    return ok;
}

static BOOL XHSFlagsLocked(NSString *path) {
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) != 0) return NO;
    return (st.st_flags & UF_IMMUTABLE) != 0;
}

static void XHSSetLock(NSString *path, BOOL locked) {
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) != 0) return;
    uint32_t flags = st.st_flags;
    if (locked) flags |= UF_IMMUTABLE;
    else flags &= ~(uint32_t)UF_IMMUTABLE;
    chflags(path.fileSystemRepresentation, flags);
}

#pragma mark - Profile / device mapping

static NSDictionary<NSString *, NSNumber *> *XHSProfileBooleans(void) {
    static NSDictionary<NSString *, NSNumber *> *profile;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        profile = @{
            @"ios_applet_liquid_glass_adapter": @YES,
            @"ios_base_vc_liquid_glass_adapter_enable": @NO,
            @"ios_bcim_duo_glass_enable": @YES,
            @"ios_board_profile_liquid_glass_adapter_0730": @YES,
            @"ios_cmt_feedback_panel_duo_liquid_glass_enable": @NO,
            @"ios_comment_at_vc_adapt_liquid_glass": @NO,
            @"ios_con_profile_private_notes_liquid_glass_adapter": @YES,
            @"ios_dots_liquid_glass_enabled": @YES,
            @"ios_follow_requests_adapt_liquid_glass": @YES,
            @"ios_hybrid_liquid_glass_adapt_enable": @YES,
            @"ios_im_duo_glass_viewport_reentrancy_fix": @YES,
            @"ios_im_duo_input_glass_enable": @YES,
            @"ios_interact_follow_adapt_liquid_glass": @NO,
            @"ios_like_and_collect_adapt_liquid_glass": @NO,
            @"ios_liquid_glass_enable": @YES,
            @"ios_live_enable_liquid_glass_opt": @YES,
            @"ios_live_liquid_glass_adapt_enable": @YES,
            @"ios_live_push_bottom_glass_duo": @YES,
            @"ios_live_vod_slide_liquid_glass_opt": @YES,
            @"ios_message_box_comment_adapt_liquid_glass": @YES,
            @"ios_message_center_disable_liquid_glass": @NO,
            @"ios_note_duo_layout_v2_enable": @NO,
            @"ios_note_duo_toolbar_background_layout_fix_enable": @NO,
            @"ios_note_duo_toolbar_share_capsule_enable": @NO,
            @"ios_note_liquid_glass_adapter_enable": @NO,
            @"ios_relation_following_batch_manage_adapt_liquid_glass": @YES,
            @"ios_relation_vc_adapt_liquid_glass": @YES,
            @"ios_social_liquid_glass_disable_glass_navbar_button": @NO,
            @"ios_social_liquid_glass_fix_create_group_uiswitch_size": @YES,
            @"ios_social_liquid_glass_fix_transparent_keyboard": @YES,
            @"ios_tabbar_adapt_liquid_glass": @YES,
            @"ios_vf_duo_glass_background_style_enable": @NO,
            @"ios_vf_duo_glass_cancel_exit_fix_enable": @NO,
            @"ios_xyqrcode_adapt_liquid_glass": @YES,
            @"ios_search_duo_adapt_enabled": @NO,
            @"ios_search_pre_resizable_ui_enabled": @NO,
            @"ios_video_feed_foldable_enable": @NO,
            @"ios_video_detail_foldable_enable": @NO,
            @"ios_vf_foldable_enable": @NO,
            @"ios_live_rn_container_duo_adapt_enable": @NO,
            @"ios_live_duo_play_control_adapt_enable": @NO,
            @"ios_live_enable_iphone_duo_gift_opti": @NO,
            @"ios_live_duo_landscape_gift_adapt": @NO,
            @"ios_live_prep_close_btn_duo_size": @NO,
            @"ios_live_prep_duo_trait_change_relayout": @NO,
            @"ios_live_push_share_btn_duo_relayout": @NO,
            @"ios_live_push_close_btn_left_duo": @NO,
            @"ios_live_duo_bottom_bar_item_filter_enable": @NO,
            @"ios_live_duo_bottom_bar_comment_width_adapt_enable": @NO,
            @"ios_live_duo_bottom_bar_spacing_adapt_enable": @NO,
            @"ios_live_shopping_iphone_duo_switch": @NO,
            @"ios_live_enable_fix_top_safe_area": @NO,
            @"ios_live_enable_fix_top_safe_area_v2": @NO,
            @"ios_live_enable_fullscreen_status_bar": @NO,
            @"ios_live_duo_status_bar_safe_area_inset_enable": @NO,
            @"ios_live_duo_loop_banner_status_bar_adapt_enable": @NO,
            @"ios_live_safe_current_window_scene": @NO,
        };
    });
    return profile;
}

static NSDictionary<NSString *, NSString *> *XHSDeviceNames(void) {
    static NSDictionary<NSString *, NSString *> *names;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        names = @{
            @"iPhone12,1": @"iPhone 11",
            @"iPhone12,3": @"iPhone 11 Pro",
            @"iPhone12,5": @"iPhone 11 Pro Max",
            @"iPhone12,8": @"iPhone SE 2",
            @"iPhone13,1": @"iPhone 12 mini",
            @"iPhone13,2": @"iPhone 12",
            @"iPhone13,3": @"iPhone 12 Pro",
            @"iPhone13,4": @"iPhone 12 Pro Max",
            @"iPhone14,4": @"iPhone 13 mini",
            @"iPhone14,5": @"iPhone 13",
            @"iPhone14,2": @"iPhone 13 Pro",
            @"iPhone14,3": @"iPhone 13 Pro Max",
            @"iPhone14,6": @"iPhone SE 3rd",
            @"iPhone14,7": @"iPhone 14",
            @"iPhone14,8": @"iPhone 14 Plus",
            @"iPhone15,2": @"iPhone 14 Pro",
            @"iPhone15,3": @"iPhone 14 Pro Max",
            @"iPhone15,4": @"iPhone 15",
            @"iPhone15,5": @"iPhone 15 Plus",
            @"iPhone16,1": @"iPhone 15 Pro",
            @"iPhone16,2": @"iPhone 15 Pro Max",
            @"iPhone17,1": @"iPhone 16 Pro",
            @"iPhone17,2": @"iPhone 16 Pro Max",
            @"iPhone17,3": @"iPhone 16",
            @"iPhone17,4": @"iPhone 16 Plus",
            @"iPhone18,3": @"iPhone 17",
            @"iPhone18,4": @"iPhone 17 Air",
            @"iPhone18,1": @"iPhone 17 Pro",
            @"iPhone18,2": @"iPhone 17 Pro Max",
            @"iPhone19,2": @"iPhone 18 Pro",
            @"iPhone19,3": @"iPhone 18 Pro Max",
            @"iPhone19,7": @"iPhone 18 Pro Max",
        };
    });
    return names;
}

static NSString *XHSMachineIdentifier(void) {
    size_t size = 0;
    if (sysctlbyname("hw.machine", NULL, &size, NULL, 0) != 0 || size == 0 || size > 128) return nil;
    char value[128] = {0};
    if (sysctlbyname("hw.machine", value, &size, NULL, 0) != 0) return nil;
    return [NSString stringWithUTF8String:value];
}

NSString *XHSConfigDeviceModelName(void) {
    NSString *machine = XHSMachineIdentifier();
    return machine ? XHSDeviceNames()[machine] : nil;
}

#pragma mark - MMKV v3 codec

static uint32_t XHSReadU32(NSData *data, NSUInteger at) {
    uint32_t value = 0;
    if (at + 4 <= data.length) memcpy(&value, (const uint8_t *)data.bytes + at, 4);
    return CFSwapInt32LittleToHost(value);
}

static void XHSPutU32(NSMutableData *data, NSUInteger at, uint32_t value) {
    uint32_t little = CFSwapInt32HostToLittle(value);
    [data replaceBytesInRange:NSMakeRange(at, 4) withBytes:&little];
}

static BOOL XHSReadVarint(NSData *data, NSUInteger *position, uint32_t *value) {
    uint32_t result = 0;
    const uint8_t *bytes = data.bytes;
    for (unsigned int shift = 0; shift <= 28; shift += 7) {
        if (*position >= data.length) return NO;
        uint8_t byte = bytes[(*position)++];
        if (shift == 28 && byte > 15) return NO;
        result |= (uint32_t)(byte & 127) << shift;
        if (!(byte & 128)) {
            *value = result;
            return YES;
        }
    }
    return NO;
}

static void XHSAppendVarint(NSMutableData *data, uint32_t value) {
    do {
        uint8_t byte = value & 127;
        value >>= 7;
        if (value) byte |= 128;
        [data appendBytes:&byte length:1];
    } while (value);
}

static NSDictionary<NSString *, NSData *> *XHSDecodeMMKV(NSData *data, NSData *crc, NSError **error) {
    NSString *failure = nil;
    if (data.length < 8 || data.length > 32 * 1024 * 1024 || crc.length < 112 || crc.length > 65536) {
        failure = @"MMKV 文件大小不受支持";
    }
    if (!failure && XHSReadU32(crc, 4) != 3) failure = @"仅支持已验证的 MMKV v3";
    uint32_t size = failure ? 0 : XHSReadU32(data, 0);
    if (!failure && (size < 1 || size > data.length - 4 || XHSReadU32(crc, 28) != size)) {
        failure = @"MMKV 长度或元数据不一致";
    }
    NSData *payload = failure ? nil : [data subdataWithRange:NSMakeRange(4, size)];
    if (!failure && (uint32_t)crc32(0, payload.bytes, (uInt)payload.length) != XHSReadU32(crc, 0)) {
        failure = @"MMKV CRC 不匹配，请先彻底退出小红书";
    }
    if (failure) {
        if (error) *error = XHSConfigError(failure);
        return nil;
    }
    NSUInteger position = 0;
    uint32_t ignored = 0;
    if (!XHSReadVarint(payload, &position, &ignored)) {
        if (error) *error = XHSConfigError(@"MMKV 容器头无效");
        return nil;
    }
    NSMutableDictionary<NSString *, NSData *> *values = [NSMutableDictionary dictionary];
    NSUInteger count = 0;
    BOOL valid = YES;
    while (position < payload.length) {
        uint32_t keySize = 0, valueSize = 0;
        if (++count > 200000 ||
            !XHSReadVarint(payload, &position, &keySize) ||
            !keySize || keySize > 4096 || keySize > payload.length - position) {
            valid = NO;
            break;
        }
        NSString *key = [[NSString alloc] initWithData:[payload subdataWithRange:NSMakeRange(position, keySize)]
                                               encoding:NSUTF8StringEncoding];
        position += keySize;
        if (!key || !XHSReadVarint(payload, &position, &valueSize) || valueSize > payload.length - position) {
            valid = NO;
            break;
        }
        if (valueSize) {
            values[key] = [payload subdataWithRange:NSMakeRange(position, valueSize)];
        } else {
            [values removeObjectForKey:key];
        }
        position += valueSize;
    }
    if (!valid || position != payload.length || count > 200000) {
        if (error) *error = XHSConfigError(@"MMKV 结构解析失败，拒绝写入");
        return nil;
    }
    return [values copy];
}

static NSArray<NSData *> *XHSEncodeMMKV(NSDictionary<NSString *, NSData *> *values,
                                        NSData *oldData,
                                        NSData *oldCRC,
                                        NSError **error) {
    if (!XHSDecodeMMKV(oldData, oldCRC, error)) return nil;
    if (XHSReadU32(oldCRC, 8) == UINT32_MAX) {
        if (error) *error = XHSConfigError(@"MMKV 序列号溢出");
        return nil;
    }
    NSMutableData *payload = [NSMutableData data];
    XHSAppendVarint(payload, 0xFFFFFF);
    for (NSString *key in [[values allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
        NSData *name = [key dataUsingEncoding:NSUTF8StringEncoding];
        NSData *value = values[key];
        if (!name.length || name.length > 4096 || ![value isKindOfClass:NSData.class] ||
            !value.length || value.length > UINT32_MAX) {
            if (error) *error = XHSConfigError(@"无效的 MMKV 键或数据");
            return nil;
        }
        XHSAppendVarint(payload, (uint32_t)name.length);
        [payload appendData:name];
        XHSAppendVarint(payload, (uint32_t)value.length);
        [payload appendData:value];
    }
    if (payload.length + 4 > oldData.length) {
        if (error) *error = XHSConfigError(@"MMKV 容量不足，拒绝调整原文件容量");
        return nil;
    }
    NSMutableData *output = [NSMutableData dataWithLength:oldData.length];
    [output replaceBytesInRange:NSMakeRange(4, payload.length) withBytes:payload.bytes];
    XHSPutU32(output, 0, (uint32_t)payload.length);
    NSMutableData *metadata = [oldCRC mutableCopy];
    uint32_t digest = (uint32_t)crc32(0, payload.bytes, (uInt)payload.length);
    if (XHSReadU32(oldCRC, 104) == XHSReadU32(oldData, 0) && XHSReadU32(oldCRC, 108) == XHSReadU32(oldCRC, 0)) {
        XHSPutU32(metadata, 104, (uint32_t)payload.length);
        XHSPutU32(metadata, 108, digest);
    }
    XHSPutU32(metadata, 0, digest);
    XHSPutU32(metadata, 8, XHSReadU32(oldCRC, 8) + 1);
    XHSPutU32(metadata, 28, (uint32_t)payload.length);
    XHSPutU32(metadata, 32, (uint32_t)payload.length);
    XHSPutU32(metadata, 36, digest);
    NSDictionary *roundtrip = XHSDecodeMMKV(output, metadata, error);
    if (![roundtrip isEqualToDictionary:values]) {
        if (error) *error = XHSConfigError(@"MMKV 写入前往返校验失败");
        return nil;
    }
    return @[output, metadata];
}

#pragma mark - NSKeyedArchiver helpers

static NSArray<NSString *> *XHSModelArrayFromArchive(NSData *encoded, NSError **error) {
    if (!encoded.length) return @[];
    NSSet *classes = [NSSet setWithObjects:NSArray.class, NSMutableArray.class,
                      NSString.class, NSMutableString.class, nil];
    id object = [NSKeyedUnarchiver unarchivedObjectOfClasses:classes fromData:encoded error:error];
    if (![object isKindOfClass:NSArray.class]) {
        if (error && !*error) *error = XHSConfigError(@"机型列表不是已验证的 NSArray 编码");
        return nil;
    }
    for (id item in (NSArray *)object) {
        if (![item isKindOfClass:NSString.class]) {
            if (error) *error = XHSConfigError(@"机型列表包含非字符串项");
            return nil;
        }
    }
    return object;
}

static NSData *XHSArchiveModelArray(NSArray<NSString *> *models, NSError **error) {
    return [NSKeyedArchiver archivedDataWithRootObject:models requiringSecureCoding:NO error:error];
}

#pragma mark - Path resolution

@interface XHSPathsBox : NSObject
@property (nonatomic, copy) NSString *jsonPath;
@property (nonatomic, copy) NSString *kvPath;
@property (nonatomic, copy) NSString *crcPath;
@end

@implementation XHSPathsBox
@end

static XHSPathsBox *XHSResolvePaths(NSString **errorMessage) {
    NSString *home = NSHomeDirectory();
    NSString *json = [home stringByAppendingPathComponent:kXHSRepresentationRelative];
    NSString *special = [home stringByAppendingPathComponent:kXHSSpecialRelative];
    NSString *kv = [special stringByAppendingPathComponent:kXHSKnownKVName];
    if (!(XHSFileExists(kv) && XHSFileExists([kv stringByAppendingString:@".crc"]))) {
        NSArray<NSString *> *items = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:special error:nil];
        kv = nil;
        for (NSString *name in [items sortedArrayUsingSelector:@selector(compare:)]) {
            if ([name hasSuffix:@".crc"]) continue;
            NSString *candidate = [special stringByAppendingPathComponent:name];
            if (XHSFileExists(candidate) && XHSFileExists([candidate stringByAppendingString:@".crc"])) {
                kv = candidate;
                break;
            }
        }
    }
    if (!json.length || !kv.length) {
        if (errorMessage) *errorMessage = @"未找到小红书配置文件或 MMKV";
        return nil;
    }
    XHSPathsBox *box = [[XHSPathsBox alloc] init];
    box.jsonPath = json;
    box.kvPath = kv;
    box.crcPath = [kv stringByAppendingString:@".crc"];
    return box;
}

#pragma mark - Public API

BOOL XHSConfigReadEnabled(BOOL *enabled, NSString **errorMessage) {
    NSString *msg = nil;
    XHSPathsBox *paths = XHSResolvePaths(&msg);
    if (!paths) {
        if (errorMessage) *errorMessage = msg;
        return NO;
    }
    NSData *data = XHSReadFile(paths.jsonPath);
    if (!data.length) {
        if (errorMessage) *errorMessage = @"未找到小红书配置快照";
        return NO;
    }
    id object = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![object isKindOfClass:NSDictionary.class]) {
        if (errorMessage) *errorMessage = @"小红书配置 JSON 结构异常";
        return NO;
    }
    if (enabled) {
        id value = ((NSDictionary *)object)[@"ios_liquid_glass_enable"];
        *enabled = [value isKindOfClass:NSNumber.class] ? [value boolValue] : NO;
    }
    return YES;
}

BOOL XHSConfigApply(BOOL enabled, NSString **errorMessage) {
    NSString *msg = nil;
    XHSPathsBox *paths = XHSResolvePaths(&msg);
    if (!paths) {
        if (errorMessage) *errorMessage = msg;
        return NO;
    }
    NSData *originalJSON = XHSReadFile(paths.jsonPath);
    NSData *originalKV = XHSReadFile(paths.kvPath);
    NSData *originalCRC = XHSReadFile(paths.crcPath);
    if (!originalJSON.length || !originalKV.length || !originalCRC.length) {
        if (errorMessage) *errorMessage = @"未找到小红书配置快照或 MMKV 文件";
        return NO;
    }
    NSError *error = nil;
    id jsonObject = [NSJSONSerialization JSONObjectWithData:originalJSON
                                                   options:NSJSONReadingMutableContainers
                                                     error:&error];
    if (![jsonObject isKindOfClass:NSDictionary.class]) {
        if (errorMessage) *errorMessage = @"小红书配置 JSON 结构异常";
        return NO;
    }
    NSMutableDictionary *json = [jsonObject mutableCopy];
    NSDictionary<NSString *, NSData *> *decoded = XHSDecodeMMKV(originalKV, originalCRC, &error);
    if (!decoded) {
        if (errorMessage) *errorMessage = error.localizedDescription ?: @"MMKV 解析失败";
        return NO;
    }
    NSMutableDictionary<NSString *, NSData *> *map = [decoded mutableCopy];

    NSString *machine = XHSMachineIdentifier();
    if (!machine.length) {
        if (errorMessage) *errorMessage = @"无法读取本机硬件型号";
        return NO;
    }
    NSString *modelName = XHSDeviceNames()[machine];
    if (!modelName.length) {
        if (errorMessage) *errorMessage = [NSString stringWithFormat:@"尚未确认此硬件在小红书中的机型名称映射（%@）", machine];
        return NO;
    }

    id rawJSONModels = json[kXHSModelKey];
    NSArray *jsonModels = @[];
    if (rawJSONModels) {
        if (![rawJSONModels isKindOfClass:NSArray.class]) {
            if (errorMessage) *errorMessage = @"JSON 机型列表类型异常";
            return NO;
        }
        jsonModels = rawJSONModels;
    }
    NSArray<NSString *> *kvModels = @[];
    if (map[kXHSModelKey]) {
        kvModels = XHSModelArrayFromArchive(map[kXHSModelKey], &error);
        if (!kvModels) {
            if (errorMessage) *errorMessage = error.localizedDescription ?: @"MMKV 机型列表解析失败";
            return NO;
        }
    }

    NSMutableArray<NSString *> *combined = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    void (^appendModel)(id) = ^(id candidate) {
        if (![candidate isKindOfClass:NSString.class]) return;
        NSString *model = (NSString *)candidate;
        if (!model.length || model.length > 64) return;
        if (![seen containsObject:model]) {
            [seen addObject:model];
            [combined addObject:model];
        }
    };
    for (id model in jsonModels) {
        if (![model isKindOfClass:NSString.class] || [(NSString *)model length] == 0 ||
            [(NSString *)model length] > 64) {
            if (errorMessage) *errorMessage = @"JSON 机型列表包含不支持的值";
            return NO;
        }
        appendModel(model);
    }
    for (id model in kvModels) appendModel(model);
    appendModel(machine);
    appendModel(modelName);
    if (!enabled) {
        [combined removeAllObjects];
        for (NSString *model in jsonModels) {
            if (![model isKindOfClass:NSString.class]) continue;
            if ([model isEqualToString:machine] || [model isEqualToString:modelName]) continue;
            appendModel(model);
        }
        for (NSString *model in kvModels) {
            if ([model isEqualToString:machine] || [model isEqualToString:modelName]) continue;
            appendModel(model);
        }
    }
    if (combined.count > 64) {
        if (errorMessage) *errorMessage = @"小红书机型识别名单过长";
        return NO;
    }

    NSDictionary<NSString *, NSNumber *> *profile = XHSProfileBooleans();
    for (NSString *key in profile) {
        BOOL on = enabled ? profile[key].boolValue : NO;
        json[key] = @(on);
        uint8_t byte = on ? 1 : 0;
        map[key] = [NSData dataWithBytes:&byte length:1];
    }
    json[kXHSModelKey] = [combined copy];
    json[kXHSCacheKey] = @(enabled);
    NSData *archive = XHSArchiveModelArray([combined copy], &error);
    if (!archive) {
        if (errorMessage) *errorMessage = error.localizedDescription ?: @"机型列表归档失败";
        return NO;
    }
    map[kXHSModelKey] = archive;
    uint8_t cacheByte = enabled ? 1 : 0;
    map[kXHSCacheKey] = [NSData dataWithBytes:&cacheByte length:1];

    NSData *outputJSON = [NSJSONSerialization dataWithJSONObject:json
                                                         options:NSJSONWritingSortedKeys
                                                           error:&error];
    if (!outputJSON) {
        if (errorMessage) *errorMessage = [NSString stringWithFormat:@"小红书配置编码失败：%@",
                                           error.localizedDescription ?: @"未知错误"];
        return NO;
    }
    NSArray<NSData *> *encoded = XHSEncodeMMKV(map, originalKV, originalCRC, &error);
    if (encoded.count != 2) {
        if (errorMessage) *errorMessage = error.localizedDescription ?: @"MMKV 编码结果异常";
        return NO;
    }
    NSData *outputKV = encoded[0];
    NSData *outputCRC = encoded[1];

    BOOL wasLocked = XHSFlagsLocked(paths.jsonPath);
    if (wasLocked) XHSSetLock(paths.jsonPath, NO);
    void (^rollback)(void) = ^{
        XHSWriteFile(originalJSON, paths.jsonPath);
        XHSWriteFile(originalKV, paths.kvPath);
        XHSWriteFile(originalCRC, paths.crcPath);
        if (wasLocked) XHSSetLock(paths.jsonPath, YES);
    };
    if (!XHSWriteFile(outputJSON, paths.jsonPath) ||
        !XHSWriteFile(outputKV, paths.kvPath) ||
        !XHSWriteFile(outputCRC, paths.crcPath)) {
        rollback();
        if (errorMessage) *errorMessage = @"写入小红书配置失败（小红书可能正在运行或权限不足）";
        return NO;
    }

    // 回读校验：任何一项不一致都恢复写入前的三份文件。
    NSData *checkJSON = XHSReadFile(paths.jsonPath);
    NSData *checkKV = XHSReadFile(paths.kvPath);
    NSData *checkCRC = XHSReadFile(paths.crcPath);
    BOOL ok = [checkJSON isEqualToData:outputJSON] &&
              [checkKV isEqualToData:outputKV] &&
              [checkCRC isEqualToData:outputCRC];
    if (ok) {
        id checkObj = [NSJSONSerialization JSONObjectWithData:checkJSON options:0 error:nil];
        NSDictionary *checkDict = [checkObj isKindOfClass:NSDictionary.class] ? checkObj : nil;
        NSDictionary *checkMap = XHSDecodeMMKV(checkKV, checkCRC, nil);
        if (!checkDict || !checkMap) {
            ok = NO;
        } else {
            for (NSString *key in profile) {
                BOOL expected = enabled ? profile[key].boolValue : NO;
                uint8_t byte = expected ? 1 : 0;
                NSData *expectedData = [NSData dataWithBytes:&byte length:1];
                if ([checkDict[key] boolValue] != expected || ![checkMap[key] isEqualToData:expectedData]) {
                    ok = NO;
                    break;
                }
            }
            if (ok) {
                NSArray *checkJSONModels = [checkDict[kXHSModelKey] isKindOfClass:NSArray.class]
                    ? checkDict[kXHSModelKey] : nil;
                NSArray<NSString *> *checkKVModels = checkMap[kXHSModelKey]
                    ? XHSModelArrayFromArchive(checkMap[kXHSModelKey], nil) : nil;
                BOOL cacheJSON = [checkDict[kXHSCacheKey] boolValue] == enabled;
                uint8_t cacheExpected = enabled ? 1 : 0;
                NSData *cacheData = [NSData dataWithBytes:&cacheExpected length:1];
                if (![checkJSONModels isEqualToArray:combined] ||
                    ![checkKVModels isEqualToArray:combined] ||
                    !cacheJSON || ![checkMap[kXHSCacheKey] isEqualToData:cacheData]) {
                    ok = NO;
                }
            }
        }
    }
    if (!ok) {
        rollback();
        if (errorMessage) *errorMessage = @"小红书配置回读校验失败，已恢复写入前的配置";
        return NO;
    }
    // 不锁定 JSON：锁定会让配置中心无法写回新 hash，导致启动时覆盖 MMKV。
    return YES;
}
