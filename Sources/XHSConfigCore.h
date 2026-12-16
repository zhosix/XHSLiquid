//
//  XHSConfigCore.h
//  插件内直接读写小红书液态玻璃配置（JSON 快照 + MMKV v3 + .crc）。
//  逻辑与「液态玻璃助手」的 XHS.swift / XHSConfig.m 保持一致，写入后回读校验、失败回滚。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 读取当前小红书液态玻璃总开关（ios_liquid_glass_enable）。
BOOL XHSConfigReadEnabled(BOOL *enabled, NSString *_Nullable *_Nullable errorMessage);

/// 开启/关闭液态玻璃配置（57 个布尔键 + 机型名单 + 缓存键，同步 JSON/MMKV/CRC）。
BOOL XHSConfigApply(BOOL enabled, NSString *_Nullable *_Nullable errorMessage);

/// 当前设备的小红书机型名称（如 "iPhone 17 Pro Max"）；无法识别时返回 nil。
NSString *_Nullable XHSConfigDeviceModelName(void);

NS_ASSUME_NONNULL_END
