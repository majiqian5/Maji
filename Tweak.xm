// PetDFY Menu Plus — 0.2.2 长按桌宠弹偏好菜单（rootless fat · 2026-12-03）
// 注入 SpringBoard（与本体一致）。定位到桌宠视图后挂一个自定义长按手势，
// 长按弹出偏好切换菜单；读写优先走本体已坐实 ivar，兜底 CFPreferences。
// 不 hook 本体内部 selector，不依赖本体按钮 identifier。

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// ========================== 偏好域 ==========================
static NSString *const kPrefDomain  = @"com.susudear.petdfyprefs";
static NSString *const kPrefNotify   = @"com.susudear.petdfyprefs/saved";

// ========================== 前向声明 ==========================
static void PDWriteProbeMarker(NSString *msg);
static void PDLogLine(NSString *line);

// ========================== 安全 KVC（只读/写） ==========================
static id PDKVCGet(id obj, NSString *key) {
    if (!obj) return nil;
    @try { return [obj valueForKey:key]; }
    @catch (NSException *e) { return nil; }
}
static BOOL PDKVCSet(id obj, NSString *key, id val) {
    if (!obj) return NO;
    @try { [obj setValue:val forKey:key]; return YES; }
    @catch (NSException *e) { return NO; }
}

// ========================== CFPreferences 读写兜底 ==========================
static id PDGetPref(id key, id def) {
    id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                       (__bridge CFStringRef)kPrefDomain));
    return v ?: def;
}
static void PDSetPref(id key, id val) {
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)val,
                              (__bridge CFStringRef)kPrefDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)kPrefDomain);
    [[NSNotificationCenter defaultCenter] postNotificationName:kPrefNotify object:nil
                                                      userInfo:@{@"key": key}];
}

// ========================== 无参 selector 调用助手 ==========================
static BOOL PDCall0(id obj, NSString *selName) {
    SEL sel = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:sel]) return NO;
    NSMethodSignature *sig = [obj methodSignatureForSelector:sel];
    if (!sig || sig.numberOfArguments != 2) return NO;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    [inv setSelector:sel];
    [inv invokeWithTarget:obj];
    return YES;
}

// ========================== 运行时对象定位 ==========================
static id sOverlay = nil;

static NSArray<UIWindow *> *PDAllWindows(void) {
    NSMutableArray *ws = [NSMutableArray array];
    UIApplication *app = [UIApplication sharedApplication];
    @try {
        if (app.windows) [ws addObjectsFromArray:app.windows];
        id priv = [app valueForKey:@"_windows"];
        if ([priv isKindOfClass:[NSArray class]]) {
            for (id w in priv) { if (![ws containsObject:w]) [ws addObject:w]; }
        }
    } @catch (NSException *e) {}
    return ws;
}

static UIViewController *PDFindVC(UIViewController *vc, NSString *clsName) {
    if (!vc) return nil;
    if ([NSStringFromClass(vc.class) isEqualToString:clsName]) return vc;
    for (UIViewController *c in vc.childViewControllers) {
        UIViewController *r = PDFindVC(c, clsName);
        if (r) return r;
    }
    if (vc.presentedViewController) {
        UIViewController *r = PDFindVC(vc.presentedViewController, clsName);
        if (r) return r;
    }
    return nil;
}

static id PDFindOverlay(void) {
    if (sOverlay) return sOverlay;
    for (UIWindow *w in PDAllWindows()) {
        UIViewController *root = w.rootViewController;
        UIViewController *rc = PDFindVC(root, @"PDRootController");
        if (rc) {
            id owner = PDKVCGet(rc, @"owner");
            if (owner && [NSStringFromClass([owner class]) isEqualToString:@"PDOverlayController"]) {
                sOverlay = owner; return sOverlay;
            }
        }
        if ([NSStringFromClass(w.class) isEqualToString:@"PDWindow"]) {
            id owner = PDKVCGet(root, @"owner");
            if (owner) { sOverlay = owner; return sOverlay; }
        }
    }
    return nil;
}

static id PDPrefs(void) { return PDKVCGet(sOverlay, @"_preferences"); }
static id PDAI(void)    { return PDKVCGet(sOverlay, @"_ai"); }
static id PDPet(void)   { return PDKVCGet(sOverlay, @"_pet"); }

// 字符串列表循环：返回下一个值
static NSString *PDCycle(NSArray *list, NSString *cur) {
    NSUInteger idx = [list indexOfObject:cur];
    return list[((idx == NSNotFound ? 0 : idx + 1)) % list.count];
}

// ========================== 弹提示 ==========================
static void PDAlert(NSString *title, NSString *msg) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    UIViewController *top = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.isKeyWindow) { top = w.rootViewController; break; }
    }
    if (!top) top = [UIApplication sharedApplication].windows.firstObject.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (top) [top presentViewController:a animated:YES completion:nil];
}

// ========================== 菜单动作 ==========================
static void ActToggleSound(void) {
    id prefs = PDPrefs();
    NSNumber *cur = PDKVCGet(prefs, @"soundEnabled");
    BOOL nv = cur ? ![cur boolValue] : ![PDGetPref(@"Sound", @YES) boolValue];
    PDKVCSet(prefs, @"soundEnabled", @(nv));
    PDSetPref(@"Sound", @(nv));
    PDAlert(@"声音", nv ? @"已开启" : @"已静音");
}

static void ActCycleScheme(void) {
    NSArray *schemes = @[@"deepseek", @"harness", @"chatgpt", @"claude", @"gemini", @"qwen", @"kimi", @"minimax"];
    id prefs = PDPrefs();
    NSString *cur = PDKVCGet(prefs, @"scheme") ?: PDGetPref(@"Scheme", @"deepseek");
    NSString *next = PDCycle(schemes, cur);
    PDKVCSet(prefs, @"scheme", next); PDSetPref(@"Scheme", next);
    PDAlert(@"配色", next);
}

static void ActCycleRoam(void) {
    NSArray *roams = @[@"free", @"calm", @"off"];
    id prefs = PDPrefs();
    NSString *cur = PDKVCGet(prefs, @"roam") ?: PDGetPref(@"Roam", @"free");
    NSString *next = PDCycle(roams, cur);
    PDKVCSet(prefs, @"roam", next); PDSetPref(@"Roam", next);
    PDAlert(@"自主活动", next);
}

static void ActCycleOutfit(void) {
    NSArray *outfits = @[@"maid", @"cape", @"crew", @"sailor"];
    NSDictionary *titles = @{@"maid": @"女仆装", @"cape": @"冬装", @"crew": @"店员装", @"sailor": @"JK 水手服"};
    id prefs = PDPrefs();
    NSString *cur = PDKVCGet(prefs, @"outfit") ?: PDGetPref(@"Outfit", @"maid");
    NSString *next = PDCycle(outfits, cur);
    PDKVCSet(prefs, @"outfit", next); PDSetPref(@"Outfit", next);
    PDAlert(@"换装", titles[next] ?: next);
}

static void ActCycleDoubleTap(void) {
    NSArray *acts = @[@"none", @"voice", @"chat"];
    id prefs = PDPrefs();
    NSString *cur = PDKVCGet(prefs, @"doubleTapAction") ?: PDGetPref(@"DoubleTapAction", @"none");
    NSString *next = PDCycle(acts, cur);
    PDKVCSet(prefs, @"doubleTapAction", next); PDSetPref(@"DoubleTapAction", next);
    PDAlert(@"双击手势", next);
}

static void ActCycleLongPress(void) {
    NSArray *acts = @[@"menu", @"voice", @"chat", @"none"];
    id prefs = PDPrefs();
    NSString *cur = PDKVCGet(prefs, @"longPressAction") ?: PDGetPref(@"LongPressAction", @"menu");
    NSString *next = PDCycle(acts, cur);
    PDKVCSet(prefs, @"longPressAction", next); PDSetPref(@"LongPressAction", next);
    PDAlert(@"长按手势", next);
}

static void ActResize(BOOL bigger) {
    id prefs = PDPrefs();
    double cur = [PDKVCGet(prefs, @"size") doubleValue];
    if (!cur) cur = [PDGetPref(@"Size", @1.0) doubleValue];
    double nv = bigger ? MIN(2.0, cur + 0.1) : MAX(0.5, cur - 0.1);
    PDKVCSet(prefs, @"size", @(nv)); PDSetPref(@"Size", @(nv));
    PDAlert(@"角色大小", [NSString stringWithFormat:@"%.2f", nv]);
}

static void ActCycleTheme(void) {
    NSArray *themes = @[@"auto", @"dark", @"light"];
    NSString *cur = PDGetPref(@"Theme", @"auto");
    NSString *next = PDCycle(themes, cur);
    PDSetPref(@"Theme", next);
    PDAlert(@"主题", next);
}

static void ActToggleHide(void) {
    id ai = PDAI();
    NSNumber *cur = PDKVCGet(ai, @"visible");
    BOOL nv = cur ? ![cur boolValue] : YES;
    PDKVCSet(ai, @"visible", @(nv));
    if (sOverlay) PDCall0(sOverlay, @"updateVisibility");
    PDAlert(@"桌宠显隐", nv ? @"已隐藏" : @"已显示");
}

static void ActClearHistory(void) {
    id ai = PDAI();
    id svc = PDKVCGet(ai, @"service");
    PDCall0(svc, @"clearHistory");
    NSMutableArray *h = PDKVCGet(svc, @"mutableHistory");
    if (h) [h removeAllObjects];
    PDAlert(@"对话历史", @"已清空");
}

// ========================== 菜单弹层 ==========================
static UIAlertAction *PDAct(NSString *title, void (^handler)(void)) {
    return [UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault
                                  handler:^(UIAlertAction *_){ handler(); }];
}

@interface PetPlusMenuHandler : NSObject
@end

@implementation PetPlusMenuHandler

- (void)showMenu {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"大肥鱼 菜单"
                                                                 message:nil
                                                          preferredStyle:UIAlertControllerStyleActionSheet];
    [menu addAction:PDAct(@"声音",         ^{ ActToggleSound(); })];
    [menu addAction:PDAct(@"配色",         ^{ ActCycleScheme(); })];
    [menu addAction:PDAct(@"自主活动",     ^{ ActCycleRoam(); })];
    [menu addAction:PDAct(@"换装",         ^{ ActCycleOutfit(); })];
    [menu addAction:PDAct(@"双击手势",     ^{ ActCycleDoubleTap(); })];
    [menu addAction:PDAct(@"长按手势",     ^{ ActCycleLongPress(); })];
    [menu addAction:PDAct(@"角色放大",     ^{ ActResize(YES); })];
    [menu addAction:PDAct(@"角色缩小",     ^{ ActResize(NO); })];
    [menu addAction:PDAct(@"主题",         ^{ ActCycleTheme(); })];
    [menu addAction:PDAct(@"隐藏/显示桌宠", ^{ ActToggleHide(); })];
    [menu addAction:PDAct(@"清空对话历史", ^{ ActClearHistory(); })];
    [menu addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];

    UIViewController *top = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.isKeyWindow) { top = w.rootViewController; break; }
    }
    if (!top) top = [UIApplication sharedApplication].windows.firstObject.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (top) [top presentViewController:menu animated:YES completion:nil];
}

- (void)longPress:(UIGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    dispatch_async(dispatch_get_main_queue(), ^{ [self showMenu]; });
}

@end

// 全局持有，避免手势 target 被 ARC 释放
static PetPlusMenuHandler *gHandler = nil;
static BOOL gAttached = NO;

static void PDAttachGesture(id pet) {
    if (!pet || gAttached) return;
    gHandler = [[PetPlusMenuHandler alloc] init];
    UILongPressGestureRecognizer *g = [[UILongPressGestureRecognizer alloc]
                                        initWithTarget:gHandler action:@selector(longPress:)];
    g.minimumPressDuration = 0.5;
    g.cancelsTouchesInView = NO;
    [pet addGestureRecognizer:g];
    gAttached = YES;
    PDLogLine(@"[gesture] 长按菜单手势已挂载到桌宠视图");
}

// ========================== %ctor：启动后轮询挂载 ==========================
%ctor {
    @autoreleasepool {
        PDWriteProbeMarker(@"PetDFYMenuPlus 0.2.2 injected into SpringBoard");

        for (int n = 0; n < 12; n++) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((1.5 * n + 1.5) * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                id ov = PDFindOverlay();
                if (ov) {
                    sOverlay = ov;
                    PDAttachGesture(PDPet());
                } else if (n == 11) {
                    PDLogLine(@"[ctor] 轮询结束仍未定位到 PDOverlayController");
                }
            });
        }
    }
}

// ========================== 标志文件落盘 ==========================
static void PDWriteProbeMarker(NSString *msg) {
    NSArray *paths = @[@"/var/mobile/petdfy_mp_probe.txt",
                       @"/var/jb/var/mobile/petdfy_mp_probe.txt"];
    NSDateFormatter *f = [[NSDateFormatter alloc] init];
    f.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [f stringFromDate:[NSDate date]], msg];
    for (NSString *p in paths) {
        @try {
            NSFileManager *fm = [NSFileManager defaultManager];
            if (![fm fileExistsAtPath:p]) {
                [line writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
            } else {
                NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:p];
                [h seekToEndOfFile];
                [h writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
                [h closeFile];
            }
        } @catch (NSException *e) {}
    }
}

static void PDLogLine(NSString *line) {
    NSLog(@"[PetDFYMenuPlus] %@", line);
    PDWriteProbeMarker(line);
}
