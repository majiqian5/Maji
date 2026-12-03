// PetDFY Menu Plus — 功能菜单扩展（rootless fat · v3 · 2026-12-03）
// 目标包: com.rein.petdfyvoice 1.2.1-3（大肥鱼，注入 SpringBoard，本 tweak 同样注入 SpringBoard）
//
// v3 在 v2（13 项原菜单动作骨架）基础上，补入原作者已实现、但 hover 面板未直接暴露的功能：
//   配色 scheme / 自主活动 roam / 双击手势 / 长按手势 / 角色大小 / 帧率 / 触摸互动 / 增强响应
//   / 对话声音 / 主题 / 气泡大小 / 设备工具(截图·前台App·已装应用)。
//   依据 class-dump-clean.json 坐实的 PDPreferences / PDPetView ivar 走 KVC，CFPreferences 兜底。
//
// ⚠️ kAct* 仍是 pd.* 占位串：跑 verify-classes.js 点一遍菜单，把真实 accessibilityIdentifier
//    填进常量即可。新增的扩展按钮需要在 hover 面板构建方法里插入项（签名待设备头文件确认），
//    本包先把 action 分支与运行时探测备好。

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>
#import <spawn.h>
#import <unistd.h>

extern char **environ;

// ========================== 偏好域（主：本体 bundle id；次：旧猜测域兜底） ==========================
static NSString *const kPrefDomainPrimary = @"com.rein.petdfyvoice";
static NSString *const kPrefDomainFallback = @"com.susudear.petdfyprefs";

static id PDGet(id key, id def) {
    id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                       (__bridge CFStringRef)kPrefDomainPrimary));
    if (!v) v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                             (__bridge CFStringRef)kPrefDomainFallback));
    return v ?: def;
}
static void PDSet(id key, id val) {
    for (NSString *dom in @[kPrefDomainPrimary, kPrefDomainFallback]) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)val,
                                 (__bridge CFStringRef)dom);
        CFPreferencesAppSynchronize((__bridge CFStringRef)dom);
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:@"com.susudear.petdfyprefs/saved"
                                                        object:nil userInfo:@{@"key": key}];
}

// ========================== 安全 KVC（直连已坐实的 ivar） ==========================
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

// ========================== selector 调用助手 ==========================
static id PDCallRet(id obj, NSString *selName) {
    SEL sel = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    NSMethodSignature *sig = [obj methodSignatureForSelector:sel];
    if (!sig || sig.numberOfArguments != 2) return nil;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    [inv setSelector:sel];
    [inv invokeWithTarget:obj];
    if (sig.methodReturnLength > 0 && sig.methodReturnType[0] == '@') {
        __unsafe_unretained id ret = nil;
        [inv getReturnValue:&ret];
        return ret;
    }
    return nil;
}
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

// ========================== 运行时对象图（依据坐实的 ivar 链） ==========================
static id sOverlay = nil;

static id PDOverlay(void) {
    if (sOverlay) return sOverlay;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (![NSStringFromClass(w.class) isEqualToString:@"PDWindow"]) continue;
        id owner = PDKVCGet(w.rootViewController, @"owner");
        if ([NSStringFromClass([owner class]) isEqualToString:@"PDOverlayController"]) { sOverlay = owner; break; }
    }
    return sOverlay;
}
static id PDPrefs(void) { return PDKVCGet(PDOverlay(), @"preferences"); }
static id PDAI(void)    { return PDKVCGet(PDOverlay(), @"ai"); }
static id PDPet(void)   { return PDKVCGet(PDOverlay(), @"pet"); }
static id PDTools(void) {
    id ai = PDAI();
    id tools = PDKVCGet(ai, @"deviceTools");
    return tools ?: PDKVCGet(ai, @"deviceToolHandler");
}

// ========================== action 标识（⚠️ 占位串，待设备替换） ==========================
// —— v2 原 13 项 ——
static NSString *const kActHistoryClipboard = @"pd.history_clipboard";
static NSString *const kActMute            = @"pd.mute";
static NSString *const kActEdgeSnap        = @"pd.edge_snap";
static NSString *const kActHistoryChat     = @"pd.history_chat";
static NSString *const kActSwitchOutfit    = @"pd.switch_outfit";
static NSString *const kActHidePet         = @"pd.hide_pet";
static NSString *const kActSwitchModel     = @"pd.switch_model";
static NSString *const kActCleanSpace      = @"pd.clean_space";
static NSString *const kActCleanBackground = @"pd.clean_background";
static NSString *const kActSettings        = @"pd.settings";
static NSString *const kActConfirmBefore   = @"pd.confirm_before";
static NSString *const kActTouchTrack      = @"pd.touch_track";
static NSString *const kActUnregister      = @"pd.unregister";
// —— v3 扩展：原作者已有、面板未暴露的功能 ——
static NSString *const kActCycleScheme     = @"pd.cycle_scheme";
static NSString *const kActCycleRoam      = @"pd.cycle_roam";
static NSString *const kActCycleDoubleTap = @"pd.cycle_double_tap";
static NSString *const kActCycleLongPress = @"pd.cycle_long_press";
static NSString *const kActSizeUp         = @"pd.size_up";
static NSString *const kActSizeDown       = @"pd.size_down";
static NSString *const kActCycleFPS       = @"pd.cycle_fps";
static NSString *const kActToggleInteractive = @"pd.toggle_interactive";
static NSString *const kActToggleResponsive  = @"pd.toggle_responsive";
static NSString *const kActToggleChatSound   = @"pd.toggle_chat_sound";
static NSString *const kActCycleTheme     = @"pd.cycle_theme";
static NSString *const kActCycleBubbleSize= @"pd.cycle_bubble_size";
static NSString *const kActShotScreen     = @"pd.tool_screenshot";
static NSString *const kActFrontmostApp   = @"pd.tool_frontmost";
static NSString *const kActListApps       = @"pd.tool_list_apps";

static NSArray *PDAllActions(void) {
    return @[kActHistoryClipboard, kActMute, kActEdgeSnap, kActHistoryChat, kActSwitchOutfit,
             kActHidePet, kActSwitchModel, kActCleanSpace, kActCleanBackground,
             kActSettings, kActConfirmBefore, kActTouchTrack, kActUnregister,
             kActCycleScheme, kActCycleRoam, kActCycleDoubleTap, kActCycleLongPress,
             kActSizeUp, kActSizeDown, kActCycleFPS, kActToggleInteractive,
             kActToggleResponsive, kActToggleChatSound, kActCycleTheme, kActCycleBubbleSize,
             kActShotScreen, kActFrontmostApp, kActListApps];
}

static void PDHandleAction(NSString *act, id owner);

// ========================== UI 小工具 ==========================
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

// 字符串列表循环：返回下一个值
static NSString *PDCycle(NSArray *list, NSString *cur) {
    NSUInteger idx = [list indexOfObject:cur];
    return list[((idx == NSNotFound ? 0 : idx + 1)) % list.count];
}

// ========================== 运行时找持有 hover ivar 的类（验证用） ==========================
static Class PDFindHoverOwner(void) {
    int n = objc_getClassList(NULL, 0);
    Class *buf = (Class *)malloc(sizeof(Class) * (n + 8));
    n = objc_getClassList(buf, n);
    Class found = Nil;
    for (int i = 0; i < n; i++) {
        unsigned int ic = 0;
        Ivar *ivs = class_copyIvarList(buf[i], &ic);
        for (unsigned int j = 0; j < ic; j++) {
            const char *nm = ivar_getName(ivs[j]);
            if (nm && (strstr(nm, "hoverButtons") || strstr(nm, "hoverActions"))) { found = buf[i]; break; }
        }
        free(ivs);
        if (found) break;
    }
    free(buf);
    return found;
}

// 遍历本体 hover 面板按钮数组，dump 每个按钮的 identifier/title/action（采集用）
static void PDDumpHoverButtons(id overlay) {
    if (!overlay) { PDLogLine(@"[dump] overlay 为空，未取到面板"); return; }
    NSArray *btns = PDKVCGet(overlay, @"_hoverButtons");
    NSArray *acts = PDKVCGet(overlay, @"_hoverActions");
    PDLogLine([NSString stringWithFormat:@"[dump] _hoverButtons count=%lu _hoverActions count=%lu",
               (unsigned long)btns.count, (unsigned long)acts.count]);
    for (NSUInteger i = 0; i < btns.count; i++) {
        id b = btns[i];
        NSString *aid = [b respondsToSelector:@selector(accessibilityIdentifier)]
                        ? [b accessibilityIdentifier] : nil;
        NSString *title = [b respondsToSelector:@selector(titleForState:)]
                        ? [b titleForState:0] : nil;
        id act = i < acts.count ? acts[i] : nil;
        PDLogLine([NSString stringWithFormat:@"[dump] #%lu btnClass=%@ identifier=%@ title=%@ action=%@",
                   (unsigned long)i, NSStringFromClass([b class]), aid ?: @"nil",
                   title ?: @"nil", act ? [act description] : @"nil"]);
    }
}

// ========================== 设备工具统一入口 executeTool:arguments:completion: ==========================
static void PDExecTool(NSString *tool, NSDictionary *args) {
    id tools = PDTools();
    if (!tools) { PDAlert(@"设备工具", @"未找到 PDDeviceTools（待确认）"); return; }
    SEL sel3 = NSSelectorFromString(@"executeTool:arguments:completion:");
    SEL sel2 = NSSelectorFromString(@"executeTool:arguments:");
    if ([tools respondsToSelector:sel3]) {
        NSMethodSignature *sig = [tools methodSignatureForSelector:sel3];
        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
        [inv setSelector:sel3];
        NSString *t = tool; NSDictionary *a = args ?: @{}; id block = nil;
        [inv setArgument:&t atIndex:2];
        [inv setArgument:&a atIndex:3];
        [inv setArgument:&block atIndex:4];
        [inv invokeWithTarget:tools];
    } else if ([tools respondsToSelector:sel2]) {
        NSMethodSignature *sig = [tools methodSignatureForSelector:sel2];
        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
        [inv setSelector:sel2];
        NSString *t = tool; NSDictionary *a = args ?: @{};
        [inv setArgument:&t atIndex:2];
        [inv setArgument:&a atIndex:3];
        [inv invokeWithTarget:tools];
    } else {
        PDAlert(@"设备工具", @"executeTool: 未找到（待确认）");
    }
}

// 前向声明：日志/落盘助手定义在文件尾部探测段
static void PDWriteProbeMarker(NSString *msg);
static void PDLogLine(NSString *line);

// ============================================================
// hook: hoverPressed: —— 拦截动作并分发
// ============================================================
static BOOL PDActionRecognized(NSString *act) {
    if (act.length == 0) return NO;
    return [PDAllActions() containsObject:act];
}

%hook PDOverlayController
- (void)hoverPressed:(id)sender {
    sOverlay = self;
    NSString *aid = [sender respondsToSelector:@selector(accessibilityIdentifier)]
                    ? [sender accessibilityIdentifier] : nil;
    NSString *title = [sender respondsToSelector:@selector(titleForState:)]
                    ? [sender titleForState:0] : nil;
    PDLogLine([NSString stringWithFormat:@"[hoverPressed] senderClass=%@ identifier=%@ title=%@",
               NSStringFromClass([sender class]), aid ?: @"nil", title ?: @"nil"]);
    if (PDActionRecognized(aid)) { PDHandleAction(aid, self); return; }
    %orig;
}

// 采集本体构建按钮时传入的 icon/label/action，以及返回按钮的 identifier/title
- (id)hoverIcon:(id)icon label:(id)label action:(id)action {
    id btn = %orig;
    NSString *btnAid = [btn respondsToSelector:@selector(accessibilityIdentifier)]
                    ? [btn accessibilityIdentifier] : nil;
    NSString *btnTitle = [btn respondsToSelector:@selector(titleForState:)]
                    ? [btn titleForState:0] : nil;
    PDLogLine([NSString stringWithFormat:@"[hoverIcon] icon=%@ label=%@ action=%@ | btnClass=%@ identifier=%@ title=%@",
               icon ? [icon description] : @"nil",
               label ? [label description] : @"nil",
               action ? [action description] : @"nil",
               btn ? NSStringFromClass([btn class]) : @"nil",
               btnAid ?: @"nil", btnTitle ?: @"nil"]);
    return btn;
}
%end

// ============================================================
// 动作实现
// ============================================================
static void PDHandleAction(NSString *act, id owner) {
    id prefs = PDPrefs();
    id ai = PDAI();
    id pet = PDPet();

    // 1. 历史粘贴板
    if ([act isEqualToString:kActHistoryClipboard]) {
        id res = PDCallRet(%c(PDNative_ClipboardManager), @"readClipboard");
        if ([res isKindOfClass:[NSString class]] && [res length]) {
            [UIPasteboard generalPasteboard].string = res;
            PDAlert(@"历史粘贴板", @"已复制到系统粘贴板");
        } else if (res) {
            PDAlert(@"历史粘贴板", [res description]);
        } else {
            PDAlert(@"历史粘贴板", @"readClipboard 无返回（selector 待设备确认）");
        }
    }
    // 2. 宠物静音 —— ✅ PDPreferences._soundEnabled
    else if ([act isEqualToString:kActMute]) {
        NSNumber *cur = PDKVCGet(prefs, @"soundEnabled");
        if (cur) {
            BOOL nv = ![cur boolValue];
            PDKVCSet(prefs, @"soundEnabled", @(nv));
            PDAlert(@"宠物静音", nv ? @"已静音" : @"已恢复声音");
        } else {
            BOOL nv = ![PDGet(@"SoundEnabled", PDGet(@"Sound", @YES)) boolValue];
            PDSet(@"SoundEnabled", @(nv));
            PDSet(@"Sound", @(nv));
            PDSet(@"AIChatSound", @(nv));
            PDAlert(@"宠物静音", nv ? @"已静音（fallback 键）" : @"已恢复声音（fallback 键）");
        }
    }
    // 3. 吸边状态 —— ❌ 零依据，待设备确认
    else if ([act isEqualToString:kActEdgeSnap]) {
        BOOL cur = [PDGet(@"EdgeSnap", @NO) boolValue];
        PDSet(@"EdgeSnap", @(!cur));
        PDAlert(@"吸边状态", !cur ? @"开 ⚠️键名待确认" : @"关 ⚠️键名待确认");
    }
    // 4. 历史对话 —— ✅ PDChatService
    else if ([act isEqualToString:kActHistoryChat]) {
        id svc = PDKVCGet(ai, @"service");
        BOOL done = NO;
        if (PDCall0(svc, @"clearHistory")) done = YES;
        if (!done) {
            NSMutableArray *h = PDKVCGet(svc, @"mutableHistory");
            if (h) { [h removeAllObjects]; done = YES; }
        }
        NSURL *url = PDKVCGet(svc, @"historyURL");
        if (url) {
            NSError *err = nil;
            if ([[NSFileManager defaultManager] removeItemAtURL:url error:&err]) done = YES;
        }
        PDAlert(@"历史对话", done ? @"已清空对话历史" : @"未找到历史存储（待确认）");
    }
    // 5. 切换服装 —— ✅ PDPreferences._outfit
    else if ([act isEqualToString:kActSwitchOutfit]) {
        NSArray *outfits = @[@"default", @"maid", @"cape", @"crew", @"sailor", @"whale", @"yxengram-gpt-chan"];
        NSString *cur = PDKVCGet(prefs, @"outfit") ?: PDGet(@"Outfit", @"default");
        NSString *next = PDCycle(outfits, cur);
        if (!PDKVCSet(prefs, @"outfit", next)) PDSet(@"Outfit", next);
        PDKVCSet(pet, @"outfit", next);
        PDAlert(@"切换服装", next);
    }
    // 6. 隐藏桌宠 —— ✅ PDAIPetRuntime._visible
    else if ([act isEqualToString:kActHidePet]) {
        NSNumber *cur = PDKVCGet(ai, @"visible");
        BOOL nv = cur ? ![cur boolValue] : YES;
        if (cur) PDKVCSet(ai, @"visible", @(nv));
        PDKVCSet(pet, @"hidden", @(nv));
        if (owner) PDCall0(owner, @"updateVisibility");
        PDAlert(@"隐藏桌宠", nv ? @"已隐藏" : @"已显示");
    }
    // 7. 切换模型 —— ❌ 零依据，待设备确认
    else if ([act isEqualToString:kActSwitchModel]) {
        NSArray *models = @[@"deepseek-flash", @"gpt-4o-mini"];
        NSString *cur = PDGet(@"AIModel", @"");
        NSString *next = PDCycle(models, cur);
        PDSet(@"AIModel", next);
        PDAlert(@"切换模型", [NSString stringWithFormat:@"%@ ⚠️键名待确认", next]);
    }
    // 8. 清理空间
    else if ([act isEqualToString:kActCleanSpace]) {
        id tools = PDKVCGet(ai, @"deviceTools");
        id exec = PDKVCGet(tools, @"executor");
        BOOL done = (exec && PDCall0(exec, @"clean_workspace"));
        if (!done) done = PDCall0(%c(PDDeviceNativeExecutor), @"clean_workspace");
        if (!done) done = PDCall0(tools, @"clean_workspace");
        if (!done) done = PDCall0(owner, @"clean_workspace");
        PDAlert(@"清理空间", done ? @"已执行" : @"clean_workspace 未找到（待确认）");
    }
    // 9. 清理后台 —— PDNative_AppManager killApp:error:
    else if ([act isEqualToString:kActCleanBackground]) {
        BOOL done = NO;
        id am = %c(PDNative_AppManager);
        SEL s = NSSelectorFromString(@"killApp:error:");
        if (am && [am respondsToSelector:s]) {
            NSMethodSignature *sig = [am methodSignatureForSelector:s];
            NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
            [inv setSelector:s];
            NSError *__autoreleasing err = nil;
            NSError *__autoreleasing *errp = &err;
            [inv setArgument:&errp atIndex:3];
            [inv invokeWithTarget:am];
            done = YES;
        }
        if (!done) done = PDCall0(am, @"killApp");
        if (!done) done = PDCall0(owner, @"killApp");
        PDAlert(@"清理后台", done ? @"已清理后台应用" : @"killApp 未找到（待确认）");
    }
    // 10. 插件设置
    else if ([act isEqualToString:kActSettings]) {
        NSURL *u = [NSURL URLWithString:@"prefs:root=PetDFY"];
        UIApplication *app = [UIApplication sharedApplication];
        if ([app canOpenURL:u]) [app openURL:u options:@{} completionHandler:nil];
    }
    // 11. 命令前确认 —— ⚠️ 待确认
    else if ([act isEqualToString:kActConfirmBefore]) {
        BOOL cur = [PDGet(@"CommandConfirmBefore", @NO) boolValue];
        PDSet(@"CommandConfirmBefore", @(!cur));
        PDAlert(@"命令前确认", !cur ? @"开 ⚠️键名待确认" : @"关 ⚠️键名待确认");
    }
    // 12. 触摸跟踪 —— ✅ PDAIPetRuntime._touchEnabled
    else if ([act isEqualToString:kActTouchTrack]) {
        NSNumber *cur = PDKVCGet(ai, @"touchEnabled");
        if (cur) {
            BOOL nv = ![cur boolValue];
            PDKVCSet(ai, @"touchEnabled", @(nv));
            PDAlert(@"触摸跟踪", nv ? @"开" : @"关");
        } else {
            BOOL nv = ![PDGet(@"TouchTracking", @NO) boolValue];
            PDSet(@"TouchTracking", @(nv));
            PDAlert(@"触摸跟踪", nv ? @"开（fallback 键）" : @"关（fallback 键）");
        }
    }
    // 13. 一键注销
    else if ([act isEqualToString:kActUnregister]) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"PetDFY"
            message:@"确定注销？此操作会卸载插件。" preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *_) {
            pid_t pid;
            char *args[] = {(char *)"dpkg", (char *)"-r", (char *)"com.rein.petdfyvoice", NULL};
            posix_spawn(&pid, "/usr/bin/dpkg", NULL, NULL, args, environ);
        }]];
        UIViewController *top = nil;
        for (UIWindow *w in [UIApplication sharedApplication].windows) {
            if (w.isKeyWindow) { top = w.rootViewController; break; }
        }
        while (top.presentedViewController) top = top.presentedViewController;
        [top presentViewController:a animated:YES completion:nil];
    }

    // ==================== v3 扩展功能 ====================
    // 14. 配色 scheme 循环 —— ✅ PDPreferences._scheme
    else if ([act isEqualToString:kActCycleScheme]) {
        NSArray *schemes = @[@"deepseek", @"harness", @"chatgpt", @"claude", @"gemini", @"qwen", @"kimi", @"minimax"];
        NSString *cur = PDKVCGet(prefs, @"scheme") ?: PDGet(@"Scheme", @"deepseek");
        NSString *next = PDCycle(schemes, cur);
        if (!PDKVCSet(prefs, @"scheme", next)) PDSet(@"Scheme", next);
        PDAlert(@"配色", next);
    }
    // 15. 自主活动 roam 循环 —— ✅ PDPreferences._roam（free/calm/off）
    else if ([act isEqualToString:kActCycleRoam]) {
        NSArray *roams = @[@"free", @"calm", @"off"];
        NSString *cur = PDKVCGet(prefs, @"roam") ?: PDGet(@"Roam", @"free");
        NSString *next = PDCycle(roams, cur);
        if (!PDKVCSet(prefs, @"roam", next)) PDSet(@"Roam", next);
        PDAlert(@"自主活动", next);
    }
    // 16. 双击手势循环 —— ✅ PDPreferences._doubleTapAction（none/voice/chat）
    else if ([act isEqualToString:kActCycleDoubleTap]) {
        NSArray *acts = @[@"none", @"voice", @"chat"];
        NSString *cur = PDKVCGet(prefs, @"doubleTapAction") ?: PDGet(@"DoubleTapAction", @"none");
        NSString *next = PDCycle(acts, cur);
        if (!PDKVCSet(prefs, @"doubleTapAction", next)) PDSet(@"DoubleTapAction", next);
        PDKVCSet(pet, @"doubleTapAction", next);
        PDAlert(@"双击手势", next);
    }
    // 17. 长按手势循环 —— ✅ PDPreferences._longPressAction（menu/voice/chat/none）
    else if ([act isEqualToString:kActCycleLongPress]) {
        NSArray *acts = @[@"menu", @"voice", @"chat", @"none"];
        NSString *cur = PDKVCGet(prefs, @"longPressAction") ?: PDGet(@"LongPressAction", @"menu");
        NSString *next = PDCycle(acts, cur);
        if (!PDKVCSet(prefs, @"longPressAction", next)) PDSet(@"LongPressAction", next);
        PDKVCSet(pet, @"longPressAction", next);
        PDAlert(@"长按手势", next);
    }
    // 18. 角色变大 —— ✅ PDPreferences._size (d)
    else if ([act isEqualToString:kActSizeUp]) {
        double cur = [PDKVCGet(prefs, @"size") doubleValue] ?: [PDGet(@"Size", @128) doubleValue];
        double nv = MIN(cur + 16, 256);
        PDKVCSet(prefs, @"size", @(nv)); PDSet(@"Size", @(nv));
        PDAlert(@"角色大小", [NSString stringWithFormat:@"%.0f", nv]);
    }
    // 19. 角色变小
    else if ([act isEqualToString:kActSizeDown]) {
        double cur = [PDKVCGet(prefs, @"size") doubleValue] ?: [PDGet(@"Size", @128) doubleValue];
        double nv = MAX(cur - 16, 64);
        PDKVCSet(prefs, @"size", @(nv)); PDSet(@"Size", @(nv));
        PDAlert(@"角色大小", [NSString stringWithFormat:@"%.0f", nv]);
    }
    // 20. 帧率循环 —— ✅ PDPreferences._framesPerSecond (q)
    else if ([act isEqualToString:kActCycleFPS]) {
        NSArray *fps = @[@30, @60, @120];
        NSNumber *cur = PDKVCGet(prefs, @"framesPerSecond") ?: PDGet(@"FPS", @60);
        NSUInteger ci = [fps indexOfObject:cur];
        NSNumber *next = fps[((ci == NSNotFound ? 1 : ci + 1)) % fps.count];
        PDKVCSet(prefs, @"framesPerSecond", next); PDSet(@"FPS", next);
        PDAlert(@"帧率", [NSString stringWithFormat:@"%@ FPS", next]);
    }
    // 21. 触摸互动开关 —— ✅ PDPreferences._interactive
    else if ([act isEqualToString:kActToggleInteractive]) {
        NSNumber *cur = PDKVCGet(prefs, @"interactive");
        BOOL nv = cur ? ![cur boolValue] : YES;
        PDKVCSet(prefs, @"interactive", @(nv)); PDSet(@"Interactive", @(nv));
        PDAlert(@"触摸互动", nv ? @"开" : @"关");
    }
    // 22. 增强拖动响应 —— ✅ PDPreferences._responsive
    else if ([act isEqualToString:kActToggleResponsive]) {
        NSNumber *cur = PDKVCGet(prefs, @"responsive");
        BOOL nv = cur ? ![cur boolValue] : YES;
        PDKVCSet(prefs, @"responsive", @(nv)); PDSet(@"Responsive", @(nv));
        PDAlert(@"增强响应", nv ? @"开" : @"关");
    }
    // 23. 对话声音开关 —— Speech.plist AIChatSound（CFPreferences）
    else if ([act isEqualToString:kActToggleChatSound]) {
        BOOL nv = ![PDGet(@"AIChatSound", @YES) boolValue];
        PDSet(@"AIChatSound", @(nv));
        PDAlert(@"对话声音", nv ? @"开" : @"关");
    }
    // 24. 深浅色主题循环 —— Provider.plist Theme（auto/dark/light）
    else if ([act isEqualToString:kActCycleTheme]) {
        NSArray *themes = @[@"auto", @"dark", @"light"];
        NSString *cur = PDGet(@"Theme", @"auto");
        NSString *next = PDCycle(themes, cur);
        PDSet(@"Theme", next);
        PDAlert(@"主题", next);
    }
    // 25. 气泡大小循环 —— Provider.plist BubbleSize（0.75/1/1.25/1.5/2）
    else if ([act isEqualToString:kActCycleBubbleSize]) {
        NSArray *sizes = @[@0.75, @1, @1.25, @1.5, @2];
        NSNumber *cur = PDGet(@"BubbleSize", @1);
        NSUInteger ci = [sizes indexOfObject:cur];
        NSNumber *next = sizes[((ci == NSNotFound ? 1 : ci + 1)) % sizes.count];
        PDSet(@"BubbleSize", next);
        PDAlert(@"气泡大小", [NSString stringWithFormat:@"%@×", next]);
    }
    // 26. 设备工具·截图
    else if ([act isEqualToString:kActShotScreen]) {
        PDExecTool(@"screenshot", @{});
        PDAlert(@"截图", @"已调用截图工具（结果以桌宠返回为准）");
    }
    // 27. 设备工具·前台 App
    else if ([act isEqualToString:kActFrontmostApp]) {
        PDExecTool(@"get_frontmost_app", @{});
        PDAlert(@"前台应用", @"已调用读取前台应用");
    }
    // 28. 设备工具·已装应用
    else if ([act isEqualToString:kActListApps]) {
        PDExecTool(@"list_apps", @{});
        PDAlert(@"应用列表", @"已调用读取已装应用");
    }
}

// ============================================================
// %ctor —— 运行时探测
// ============================================================
// 注入落盘标志：SpringBoard 进程身份运行，尝试多个 rootless 可写目录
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

// 同时打系统日志并落盘到标志文件（手机端 cat 文件即可回收探测结果）
static void PDLogLine(NSString *line) {
    NSLog(@"[PetDFYMenuPlus] %@", line);
    PDWriteProbeMarker(line);
}

static void PDProbeSelector(Class cls, NSString *selName) {
    SEL sel = NSSelectorFromString(selName);
    Method m = cls ? class_getInstanceMethod(cls, sel) : NULL;
    if (m) {
        PDLogLine([NSString stringWithFormat:@"✅ -[%@ %@] encoding=%s",
                   NSStringFromClass(cls), selName, method_getTypeEncoding(m) ?: "?"]);
        return;
    }
    Class meta = cls ? object_getClass((id)cls) : Nil;
    Method cm = meta ? class_getInstanceMethod(meta, sel) : NULL;
    if (cm) {
        PDLogLine([NSString stringWithFormat:@"✅ +[%@ %@] encoding=%s",
                   NSStringFromClass(cls), selName, method_getTypeEncoding(cm) ?: "?"]);
    } else {
        PDLogLine([NSString stringWithFormat:@"❌ [%@ %@] 不存在",
                   NSStringFromClass(cls), selName]);
    }
}
static void PDProbeIvar(Class cls, NSString *ivarName) {
    Ivar iv = cls ? class_getInstanceVariable(cls, [ivarName UTF8String]) : NULL;
    PDLogLine([NSString stringWithFormat:@"%@ ivar %@ on %@",
               iv ? @"✅" : @"❌", ivarName, NSStringFromClass(cls)]);
}

%ctor {
    @autoreleasepool {
        PDWriteProbeMarker(@"PetDFYMenuPlus injected into SpringBoard");
        Class owner = PDFindHoverOwner();
        PDLogLine(@"=== 运行时探测开始 ===");
        PDLogLine([NSString stringWithFormat:@"hoverButtons/hoverActions ivar 持有类 = %@",
                   owner ? NSStringFromClass(owner) : @"NOT FOUND"]);

        Class ov = %c(PDOverlayController);
        Class pv = %c(PDPetView);
        Class pp = %c(PDPreferences);
        Class ai = %c(PDAIPetRuntime);
        Class svc = %c(PDChatService);
        PDLogLine([NSString stringWithFormat:@"类存在性: PDOverlayController=%@ PDPetView=%@ PDPreferences=%@ PDAIPetRuntime=%@ PDChatService=%@",
                   ov ? @"YES" : @"NO", pv ? @"YES" : @"NO", pp ? @"YES" : @"NO",
                   ai ? @"YES" : @"NO", svc ? @"YES" : @"NO"]);

        PDLogLine(@"-- 关键 selector --");
        PDProbeSelector(ov, @"hoverPressed:");
        PDProbeSelector(ov, @"hoverIcon:label:action:");
        PDProbeSelector(ov, @"updateVisibility");
        PDProbeSelector(pv, @"hoverPressed:");
        PDProbeSelector(svc, @"clearHistory");
        PDProbeSelector(pp, @"setOutfit:");
        PDProbeSelector(PDTools() ? [PDTools() class] : Nil, @"executeTool:arguments:completion:");
        PDProbeSelector(%c(PDNative_ClipboardManager), @"readClipboard");
        PDProbeSelector(%c(PDDeviceNativeExecutor), @"clean_workspace");
        PDProbeSelector(%c(PDNative_AppManager), @"killApp:error:");

        PDLogLine(@"-- 关键 ivar --");
        PDProbeIvar(ov, @"_hoverButtons");
        PDProbeIvar(ov, @"_hoverActions");
        PDProbeIvar(pp, @"_soundEnabled");
        PDProbeIvar(pp, @"_outfit");
        PDProbeIvar(pp, @"_scheme");
        PDProbeIvar(pp, @"_roam");
        PDProbeIvar(pp, @"_size");
        PDProbeIvar(pp, @"_doubleTapAction");
        PDProbeIvar(pp, @"_longPressAction");
        PDProbeIvar(ai, @"_visible");
        PDProbeIvar(ai, @"_touchEnabled");
        PDProbeIvar(ai, @"_service");
        PDProbeIvar(svc, @"_mutableHistory");
        PDLogLine(@"=== 探测结束 ===");
        PDWriteProbeMarker(@"probe finished");

        // 延迟遍历面板按钮数组，采集 identifier/title/action（面板启动后才存在）
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            PDDumpHoverButtons(sOverlay ?: PDOverlay());
        });
    }
}
