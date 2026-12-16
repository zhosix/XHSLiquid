//
//  XHSBypassPanel.m
//  双指长按 2 秒显示/隐藏的本地配置面板：作者 zhosix，交流群同液态玻璃助手。
//

#import "XHSBypassPanel.h"
#import "XHSBypassInfo.h"
#import "XHSConfigCore.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSArray<UIWindow *> *XHSAllApplicationWindows(void) {
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        for (UIWindow *window in windowScene.windows) {
            if (window) [windows addObject:window];
        }
    }
    return windows;
}

static BOOL XHSSystemSupportsLiquidGlass(void) {
    NSOperatingSystemVersion version = NSProcessInfo.processInfo.operatingSystemVersion;
    return version.majorVersion > 27 ||
        (version.majorVersion == 27 && version.minorVersion >= 1);
}

static NSString *XHSSystemVersionText(void) {
    NSOperatingSystemVersion version = NSProcessInfo.processInfo.operatingSystemVersion;
    return [NSString stringWithFormat:@"iOS %ld.%ld.%ld",
            (long)version.majorVersion, (long)version.minorVersion, (long)version.patchVersion];
}

static UILabel *XHSMakeLabel(NSString *text, UIFont *font, UIColor *color) {
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = font;
    label.textColor = color;
    label.numberOfLines = 0;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    return label;
}

static UIButton *XHSMakeLinkButton(NSString *title, id target, SEL action) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
    configuration.title = title;
    configuration.image = [UIImage systemImageNamed:@"chevron.right"];
    configuration.imagePlacement = NSDirectionalRectEdgeTrailing;
    configuration.imagePadding = 8;
    configuration.baseForegroundColor = UIColor.labelColor;
    configuration.baseBackgroundColor = UIColor.secondarySystemFillColor;
    configuration.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    configuration.contentInsets = NSDirectionalEdgeInsetsMake(8, 12, 8, 12);
    button.configuration = configuration;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

#pragma mark - Panel view controller

@interface XHSBypassPanelController : UIViewController
@property (nonatomic, assign) BOOL runtimeReady;
@property (nonatomic, assign) NSUInteger matchedCount;
@property (nonatomic, assign) NSUInteger expectedCount;
@property (nonatomic, copy, nullable) void (^closeHandler)(void);

@property (nonatomic, strong) UILabel *adaptLabel;
@property (nonatomic, strong) UILabel *configLabel;
@property (nonatomic, strong) UILabel *deviceLabel;
@property (nonatomic, strong) UILabel *noteLabel;
@property (nonatomic, strong) UILabel *messageLabel;
@property (nonatomic, strong) UISwitch *toggle;
@property (nonatomic, assign) BOOL busy;
@property (nonatomic, assign) BOOL readOK;
@property (nonatomic, assign) BOOL canToggle;
@end

@implementation XHSBypassPanelController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    UIControl *backdrop = [[UIControl alloc] init];
    backdrop.backgroundColor = [UIColor colorWithWhite:0 alpha:0.38];
    backdrop.translatesAutoresizingMaskIntoConstraints = NO;
    [backdrop addTarget:self action:@selector(backdropTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:backdrop];
    [NSLayoutConstraint activateConstraints:@[
        [backdrop.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [backdrop.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [backdrop.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [backdrop.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    UIVisualEffectView *card = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = 26;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.layer.borderWidth = 0.8;
    card.layer.borderColor = UIColor.separatorColor.CGColor;
    [self.view addSubview:card];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.alignment = UIStackViewAlignmentFill;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card.contentView addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-20],
        [stack.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:18],
        [stack.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor constant:-18],
    ]];
    NSLayoutConstraint *width = [card.widthAnchor constraintEqualToConstant:340];
    width.priority = 999;
    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [card.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor constant:-32],
        [card.heightAnchor constraintLessThanOrEqualToAnchor:self.view.heightAnchor constant:-80],
        width,
    ]];

    // 顶部标题栏
    UILabel *title = XHSMakeLabel(@"小红书 · 液态玻璃", [UIFont systemFontOfSize:20 weight:UIFontWeightBold], UIColor.labelColor);
    UILabel *subtitle = XHSMakeLabel([NSString stringWithFormat:@"%@ %@",
                                      XHS_BYPASS_NAME, XHS_BYPASS_VERSION],
                                     [UIFont systemFontOfSize:11 weight:UIFontWeightRegular], UIColor.secondaryLabelColor);
    UIStackView *titleStack = [[UIStackView alloc] initWithArrangedSubviews:@[title, subtitle]];
    titleStack.axis = UILayoutConstraintAxisVertical;
    titleStack.spacing = 2;

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    close.tintColor = UIColor.secondaryLabelColor;
    close.translatesAutoresizingMaskIntoConstraints = NO;
    [close addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [close.widthAnchor constraintEqualToConstant:32],
        [close.heightAnchor constraintEqualToConstant:32],
    ]];
    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[titleStack, close]];
    header.axis = UILayoutConstraintAxisHorizontal;
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 8;
    [titleStack setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [stack addArrangedSubview:header];

    UIView *divider = [[UIView alloc] init];
    divider.backgroundColor = UIColor.separatorColor;
    divider.translatesAutoresizingMaskIntoConstraints = NO;
    [divider.heightAnchor constraintEqualToConstant:0.5].active = YES;
    [stack addArrangedSubview:divider];

    self.adaptLabel = XHSMakeLabel(@"", [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold], UIColor.labelColor);
    self.configLabel = XHSMakeLabel(@"", [UIFont systemFontOfSize:14 weight:UIFontWeightMedium], UIColor.labelColor);
    self.deviceLabel = XHSMakeLabel(@"", [UIFont systemFontOfSize:12 weight:UIFontWeightRegular], UIColor.secondaryLabelColor);
    UIStackView *statusStack = [[UIStackView alloc] initWithArrangedSubviews:@[self.adaptLabel, self.configLabel, self.deviceLabel]];
    statusStack.axis = UILayoutConstraintAxisVertical;
    statusStack.spacing = 4;
    [stack addArrangedSubview:statusStack];

    // 开关行
    UIView *toggleBox = [[UIView alloc] init];
    toggleBox.backgroundColor = UIColor.secondarySystemBackgroundColor;
    toggleBox.layer.cornerRadius = 14;
    toggleBox.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *toggleTitle = XHSMakeLabel(@"开启液态玻璃底栏", [UIFont systemFontOfSize:15 weight:UIFontWeightMedium], UIColor.labelColor);
    self.toggle = [[UISwitch alloc] init];
    self.toggle.translatesAutoresizingMaskIntoConstraints = NO;
    [self.toggle addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
    [toggleBox addSubview:toggleTitle];
    [toggleBox addSubview:self.toggle];
    [NSLayoutConstraint activateConstraints:@[
        [toggleTitle.leadingAnchor constraintEqualToAnchor:toggleBox.leadingAnchor constant:14],
        [toggleTitle.centerYAnchor constraintEqualToAnchor:toggleBox.centerYAnchor],
        [toggleTitle.trailingAnchor constraintLessThanOrEqualToAnchor:self.toggle.leadingAnchor constant:-8],
        [self.toggle.trailingAnchor constraintEqualToAnchor:toggleBox.trailingAnchor constant:-12],
        [self.toggle.centerYAnchor constraintEqualToAnchor:toggleBox.centerYAnchor],
        [toggleBox.topAnchor constraintEqualToAnchor:self.toggle.topAnchor constant:-10],
        [toggleBox.bottomAnchor constraintEqualToAnchor:self.toggle.bottomAnchor constant:10],
    ]];
    [stack addArrangedSubview:toggleBox];

    self.noteLabel = XHSMakeLabel(@"切换后需彻底退出小红书并重新打开生效。",
                                  [UIFont systemFontOfSize:12 weight:UIFontWeightRegular], UIColor.secondaryLabelColor);
    [stack addArrangedSubview:self.noteLabel];

    self.messageLabel = XHSMakeLabel(@"", [UIFont systemFontOfSize:12 weight:UIFontWeightMedium], UIColor.secondaryLabelColor);
    self.messageLabel.hidden = YES;
    [stack addArrangedSubview:self.messageLabel];

    UIButton *qqButton = XHSMakeLinkButton([NSString stringWithFormat:@"QQ 群  %@", XHS_BYPASS_QQ_GROUP], self, @selector(openQQGroup));
    UIButton *tgButton = XHSMakeLinkButton([NSString stringWithFormat:@"Telegram  %@", XHS_BYPASS_TG_HANDLE], self, @selector(openTelegram));
    UIButton *githubButton = XHSMakeLinkButton([NSString stringWithFormat:@"GitHub  %@", XHS_BYPASS_GITHUB_HANDLE], self, @selector(openGitHub));
    [stack addArrangedSubview:qqButton];
    [stack addArrangedSubview:tgButton];
    [stack addArrangedSubview:githubButton];

    UILabel *footer = XHSMakeLabel([NSString stringWithFormat:@"%@ · 双指长按 2 秒显示/隐藏",
                                    XHS_BYPASS_COPYRIGHT],
                                   [UIFont systemFontOfSize:11 weight:UIFontWeightRegular], UIColor.tertiaryLabelColor);
    footer.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:footer];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStatus];
}

- (void)refreshStatus {
    BOOL enabled = NO;
    NSString *error = nil;
    self.readOK = XHSConfigReadEnabled(&enabled, &error);
    if (self.readOK) {
        self.configLabel.text = enabled ? @"当前配置：已开启" : @"当前配置：已关闭";
        self.configLabel.textColor = enabled ? UIColor.systemGreenColor : UIColor.secondaryLabelColor;
    } else {
        self.configLabel.text = [NSString stringWithFormat:@"当前配置：读取失败（%@）", error ?: @"未知错误"];
        self.configLabel.textColor = UIColor.systemRedColor;
    }
    self.toggle.on = self.readOK ? enabled : NO;

    self.adaptLabel.text = self.runtimeReady
        ? [NSString stringWithFormat:@"插件适配：%lu/%lu 已适配", (unsigned long)self.matchedCount, (unsigned long)self.expectedCount]
        : [NSString stringWithFormat:@"插件适配：%lu/%lu 未完全适配", (unsigned long)self.matchedCount, (unsigned long)self.expectedCount];
    self.adaptLabel.textColor = self.runtimeReady ? UIColor.systemGreenColor : UIColor.systemRedColor;

    NSString *model = XHSConfigDeviceModelName() ?: @"未知机型";
    self.deviceLabel.text = [NSString stringWithFormat:@"%@ · %@", model, XHSSystemVersionText()];

    BOOL systemOK = XHSSystemSupportsLiquidGlass();
    self.canToggle = (self.runtimeReady || systemOK) && self.readOK;
    self.toggle.enabled = self.canToggle && !self.busy;
    if (self.runtimeReady || systemOK) {
        self.noteLabel.text = @"切换后需彻底退出小红书并重新打开生效。";
        self.noteLabel.textColor = UIColor.secondaryLabelColor;
    } else {
        self.noteLabel.text = @"当前小红书版本未完全适配，请先更新插件特征码后再开启。";
        self.noteLabel.textColor = UIColor.systemOrangeColor;
    }
}

- (void)setMessage:(NSString *)text color:(UIColor *)color {
    self.messageLabel.text = text;
    self.messageLabel.textColor = color;
    self.messageLabel.hidden = text.length == 0;
}

- (void)toggleChanged:(UISwitch *)sender {
    if (!self.canToggle || self.busy) {
        [self refreshStatus];
        return;
    }
    BOOL requested = sender.isOn;
    self.busy = YES;
    sender.enabled = NO;
    [self setMessage:@"正在写入配置…" color:UIColor.secondaryLabelColor];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *error = nil;
        BOOL ok = XHSConfigApply(requested, &error);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            [self refreshStatus];
            if (ok) {
                [self setMessage:(requested
                    ? @"已开启：请彻底退出小红书后重新打开生效。"
                    : @"已关闭：请彻底退出小红书后重新打开生效。")
                           color:UIColor.systemGreenColor];
            } else {
                [self setMessage:[NSString stringWithFormat:@"写入失败：%@", error ?: @"未知错误"]
                           color:UIColor.systemRedColor];
            }
        });
    });
}

- (void)closeTapped {
    if (self.closeHandler) self.closeHandler();
}

- (void)backdropTapped {
    if (self.closeHandler) self.closeHandler();
}

- (void)openURLString:(NSString *)string {
    NSURL *url = [NSURL URLWithString:string];
    if (!url) return;
    UIApplication *application = UIApplication.sharedApplication;
    [application openURL:url options:@{} completionHandler:^(BOOL success) {
        if (!success) {
            UIPasteboard.generalPasteboard.string = string;
            dispatch_async(dispatch_get_main_queue(), ^{
                [self setMessage:@"链接打开失败，已复制到剪贴板。" color:UIColor.systemOrangeColor];
            });
        }
    }];
}

- (void)openQQGroup {
    [self openURLString:XHS_BYPASS_QQ_URL];
}

- (void)openTelegram {
    [self openURLString:XHS_BYPASS_TG_URL];
}

- (void)openGitHub {
    [self openURLString:XHS_BYPASS_GITHUB_URL];
}

@end

#pragma mark - Overlay window / three-finger gesture manager

@interface XHSBypassPanelManager : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, assign) BOOL runtimeReady;
@property (nonatomic, assign) NSUInteger matchedCount;
@property (nonatomic, assign) NSUInteger expectedCount;
@property (nonatomic, assign) BOOL installed;
@property (nonatomic, strong, nullable) UIWindow *overlayWindow;
@property (nonatomic, strong, nullable) UIWindow *previousKeyWindow;
@property (nonatomic, strong, nullable) XHSBypassPanelController *panelController;
@end

@implementation XHSBypassPanelManager

+ (instancetype)sharedManager {
    static XHSBypassPanelManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [[XHSBypassPanelManager alloc] init];
    });
    return manager;
}

- (void)installWithReady:(BOOL)ready matched:(NSUInteger)matched expected:(NSUInteger)expected {
    self.runtimeReady = ready;
    self.matchedCount = matched;
    self.expectedCount = expected;
    if (self.installed) return;
    self.installed = YES;

    __weak typeof(self) weakSelf = self;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    NSOperationQueue *mainQueue = NSOperationQueue.mainQueue;
    [center addObserverForName:UIWindowDidBecomeVisibleNotification object:nil queue:mainQueue
                    usingBlock:^(NSNotification *note) {
        if ([note.object isKindOfClass:UIWindow.class]) [weakSelf attachToWindow:(UIWindow *)note.object];
    }];
    [center addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:mainQueue
                    usingBlock:^(NSNotification *note) {
        if ([note.object isKindOfClass:UIWindow.class]) [weakSelf attachToWindow:(UIWindow *)note.object];
    }];
    [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:mainQueue
                    usingBlock:^(NSNotification *note) {
        [weakSelf attachToAllWindows];
    }];
    [self attachToAllWindows];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf attachToAllWindows];
    });
}

- (void)attachToAllWindows {
    for (UIWindow *window in XHSAllApplicationWindows()) {
        [self attachToWindow:window];
    }
}

- (void)attachToWindow:(UIWindow *)window {
    if (!window) return;
    static char kAttachedKey;
    if (objc_getAssociatedObject(window, &kAttachedKey)) return;
    objc_setAssociatedObject(window, &kAttachedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UILongPressGestureRecognizer *gesture =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                      action:@selector(handleTwoFingerLongPress:)];
    gesture.numberOfTouchesRequired = 2;
    gesture.minimumPressDuration = 2.0;
    gesture.allowableMovement = 30.0;
    gesture.cancelsTouchesInView = NO;
    gesture.delaysTouchesBegan = NO;
    gesture.delaysTouchesEnded = NO;
    gesture.delegate = self;
    [window addGestureRecognizer:gesture];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

- (void)handleTwoFingerLongPress:(UILongPressGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer.state != UIGestureRecognizerStateBegan) return;
    UIImpactFeedbackGenerator *feedback = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [feedback impactOccurred];
    [self togglePanel];
}

- (void)togglePanel {
    if (self.overlayWindow && !self.overlayWindow.hidden) {
        [self hidePanel];
    } else {
        [self showPanel];
    }
}

- (UIWindowScene *)activeWindowScene {
    UIWindowScene *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        if (windowScene.activationState == UISceneActivationStateForegroundActive) return windowScene;
        if (!fallback && windowScene.activationState != UISceneActivationStateBackground) fallback = windowScene;
    }
    if (!fallback) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if ([scene isKindOfClass:UIWindowScene.class]) return (UIWindowScene *)scene;
        }
    }
    return fallback;
}

- (UIWindow *)currentKeyWindowExcludingOverlay {
    NSArray<UIWindow *> *windows = XHSAllApplicationWindows();
    for (UIWindow *window in windows) {
        if (window == self.overlayWindow || window.hidden) continue;
        if (window.isKeyWindow) return window;
    }
    for (UIWindow *window in windows) {
        if (window == self.overlayWindow || window.hidden) continue;
        if (window.rootViewController) return window;
    }
    return nil;
}

- (void)showPanel {
    if (self.overlayWindow && !self.overlayWindow.hidden) {
        [self.panelController refreshStatus];
        return;
    }
    UIWindowScene *scene = [self activeWindowScene];
    if (!scene) return;
    if (!self.overlayWindow) {
        UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
        window.windowLevel = UIWindowLevelAlert + 10;
        window.backgroundColor = UIColor.clearColor;
        XHSBypassPanelController *controller = [[XHSBypassPanelController alloc] init];
        controller.runtimeReady = self.runtimeReady;
        controller.matchedCount = self.matchedCount;
        controller.expectedCount = self.expectedCount;
        __weak typeof(self) weakSelf = self;
        controller.closeHandler = ^{ [weakSelf hidePanel]; };
        window.rootViewController = controller;
        self.overlayWindow = window;
        self.panelController = controller;
        [self attachToWindow:window];
    } else {
        self.panelController.runtimeReady = self.runtimeReady;
        self.panelController.matchedCount = self.matchedCount;
        self.panelController.expectedCount = self.expectedCount;
    }
    self.previousKeyWindow = [self currentKeyWindowExcludingOverlay];
    [self.overlayWindow makeKeyAndVisible];
    [self.panelController refreshStatus];
}

- (void)hidePanel {
    if (!self.overlayWindow || self.overlayWindow.hidden) return;
    self.overlayWindow.hidden = YES;
    UIWindow *previous = self.previousKeyWindow;
    self.previousKeyWindow = nil;
    if (previous && !previous.hidden) [previous makeKeyWindow];
}

@end

void XHSBypassInstallPanel(BOOL runtimeReady, NSUInteger matchedCount, NSUInteger expectedCount) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[XHSBypassPanelManager sharedManager] installWithReady:runtimeReady
                                                         matched:matchedCount
                                                        expected:expectedCount];
    });
}
