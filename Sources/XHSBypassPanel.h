//
//  XHSBypassPanel.h
//  双指长按 2 秒呼出的液态玻璃配置面板。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 在 dylib 初始化完成后调用；会异步在主线程安装双指长按手势与悬浮面板。
void XHSBypassInstallPanel(BOOL runtimeReady, NSUInteger matchedCount, NSUInteger expectedCount);

NS_ASSUME_NONNULL_END
