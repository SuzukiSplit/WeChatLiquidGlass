// WeChatLiquidGlass v1.0.7 — 微信液态玻璃（微信 8.0.81+，开门控 + 灰色点按色 + 原生玻璃标题 + 输入栏去白 + 主页搜索栏玻璃版 + 聊天页标题重叠修复 + 底栏间歇发白修复 + 全屏右划返回 + 搜索页返回对齐 + 聊天页顶栏边效开关 + 安装机制审计）
// ============================================================================
// 插件现在只做八件事（选项 B + 2026-12-04 Suzuki 决定的灰色点按色
//   + 2026-12-04 Suzuki 决定的聊天页标题玻璃小胶囊
//   + 2026-12-04 Suzuki 决定的聊天页底栏发白修复
//   + 2026-12-04 Suzuki 决定的主页搜索栏玻璃（“接上”）
//   + 2026-12-04 Suzuki 决定的全屏右划返回
//   + 2026-12-04 Suzuki 决定的搜索页返回对齐（1.0.5 搜索页返回和搜索框不在一行）
//   + 聊天页顶栏边效开关（1.0.5 标题还是透的，v1.0.6 新路）；版本号自动升，
//   Suzuki 2026-12-04 改的规矩：不用他定，每版自动升一位补丁号）：
//   (1) 开门控（选项 B，2026-12-04 Suzuki 决定）：
//       让 WCUIConfig +isLiquidGlassRedesignEnabled 返回 YES，并把
//       WCLiquidGlassRedesignState.sharedState.enabled / initialized 置 YES，
//       微信自己的玻璃组件自己跑起来。微信没玻璃的那一面就保持原样，
//       插件不再自己挂任何玻璃。
//   (2) 列表点按色改回老微信灰色（2026-12-04 Suzuki 决定）：
//       改版后列表点按时那行变浅绿、松手就没了（Suzuki 在 iPhone 17 Pro
//       Max / iOS 27.0.1 上实测）；把点按 / 选中色换成老微信灰色。
//       灰色值是[猜]：[UIColor colorWithWhite:0.90 alpha:1.0]
//       （RGB 230,230,230，#E6E6E6）。头文件里没有绿色的色值、也没有
//       老微信灰色的色值（颜色在 .m / 主题里），这个数只是按“老微信
//       列表点按灰”猜的，Suzuki 看截图觉得不对再改。
//
// 边界（写清楚，免得以后又把兜底加回来）：
//   - 本插件不创建任何玻璃视图（不调 WCLiquidGlassTabBarView -setupGlass，
//     不调 UIView+GlassEffect 的玻璃工厂）：门控开了之后，微信自己的
//     代码在它决定调的时候自己调。例外只有下面 (3)(4)(5) 三项，而且
//     它们也只用微信原生的玻璃组件 / 原生方法，不创建玻璃：
//   (3) 聊天页标题玻璃小胶囊（2026-12-04 Suzuki 决定，形状 A：
//       只包住名字的玻璃小胶囊，跟左右两个圆按钮一套，不铺整条顶栏）：
//       把微信自己的 MMLiquidGlassAdaptiveTitleView 设为聊天页
//       navigationItem.titleView（只换 titleView 属性，不向视图
//       层级里插视图、不创建 UIVisualEffectView / UIGlassEffect，
//       不用 UIBlurEffect）。详见下面“聊天页标题玻璃胶囊”一节的
//       路线排序——(a) 整条栏的 updateLiquidGlassMaterial、
//       (c) MMLiquidGlassNavBarProvider 都没用，原因写在那里。
//   (4) 聊天页底栏发白修复（2026-12-04 Suzuki 决定）：只调微信
//       自己的分体玻璃入口（liquidGlassPillEnabled、
//       setupSplitGlassContainer、scheduleSplitGlassItemsUpdate），
//       让微信自己的分体玻璃布局跑起来；兜底只改三个按钮已有的
//       tintColor 属性（近白才改回系统 labelColor），不贴遮罩、
//       不改按钮图片、不新建玻璃层。详见“聊天页底栏发白修复”一节。
//       v1.0.2 修了 1.0.1 的两处死路：(a) 1.0.1 把全部逻辑（含 tint
//       兜底）都挡在只读开关 usesLiquidGlassInputStyle 后面，它是 NO
//       就一次都不跑——v1.0.2 兜底每次 layout 都做，流水线直接跑，
//       不再等那个开关；(b) 1.0.1 只调了 scheduleSplitGlassItemsUpdate
//       一个调度，没跑真正的流水线——v1.0.2 把 request / apply /
//       host / layout / sync / shadow 整串都跑了（三个按钮各调一次
//       applySplitGlassButtonLayout: 那步 v1.0.3 已删，2026-12-04 崩溃，
//       见下面删除点注释），玻璃容器活了、body 托管了才藏
//       fakeTextBackgroundView。
//   (5) 主页搜索栏玻璃（2026-12-04 Suzuki 决定，“接上”）：只调微信
//       自己的主 Tab 搜索栏玻璃入口（WCSearchBar
//       -applyLiquidGlassRedesignMainTabStyle，玻璃底容器没有就调
//       -searchBoxGlassContainerIfNeeded 再调
//       -updateSearchBoxGlassBackdropLayout）。v1.0.4：不再“只做一次”，
//       玻璃底没生效就每次 layout 都重调（微信自己会刷回未激活样式），
//       先置 Duo 两个样式开关、调完把底衬进度 / 玻璃可见 / 淡入全推满。
//       详见“主页搜索栏玻璃”一节。
//   (6) 全屏右划返回（2026-12-04 Suzuki 决定：全屏任意位置往右划都返回，
//       所有页面都能划，图片 / 视频这些页面不加返回、只在普通页面加）：
//       用系统自己的交互式返回过渡（从 interactivePopGestureRecognizer
//       上拿 handleNavigationTransition:，建全屏 pan 手势驱动它），
//       不自己算 pop 动画；图片 / 视频查看页按头文件里钉死的类名排除。
//       详见“全屏右划返回”一节。
//   (7) 搜索页返回对齐 + 聊天页顶栏边效开关（2026-12-04，v1.0.6）：
//       (7a) 搜索页（WCSearchViewController）左上角返回按钮和搜索框
//       不在同一条中心线上（Suzuki 2026-12-04 17:05 截图，1.0.5）：
//       只调 Duo 统一样式盒子改搜索框高度的那步，不再对搜索页那个
//       WCSearchBar 实例做（presentingViewController 是
//       WCSearchViewController 就是搜索页实例）；再在搜索页 VC 的
//       layout 后把返回按钮的 centerY 对齐到搜索框中心，逐 layout 重算。
//       详见“搜索页返回对齐”一节。
//       (7b) 聊天页顶栏边效开关：聊天页 VC 自己有个原生开关
//       BaseMsgContentViewController
//       -shouldShowLiquidGlassNavigationBarEdgeEffect（头文件里声明），
//       管它顶栏的液态玻璃边效显不显；直板机上它是 NO，顶栏的边效视图
//       根本不建，整条栏退路调的材质方法也就没东西可更新。
//       本插件让它返回 YES（只读 BOOL getter，跟门控解锁同一套路），
//       微信自己的代码自己把边效建起来。详见“聊天页标题重叠修复”一节
//       末尾的 v1.0.6 重查。
//   (8) 安装机制审计 + 三处重修（2026-12-04，v1.0.7）：
//       1.0.6 三处新加的 hook 全灭（搜索页依旧错位、右划没作用、
//       标题依旧重叠），老 hook 全生效。审计读完全部源码：组标记位
//       把主 hook 和次要 hook 混成一个位，主 hook 一成功就再也不
//       重试组里其他 hook，次要 hook 的返回值还直接丢掉——
//       这就是新 hook 悄悄没装上的结构原因。修法：全部 hook 改成
//       一张安装表，每个 hook 自己一个 state，逐个重试、逐个记日志。
//       另外三处各修一个真因：右划不再要求系统返回手势是 enabled 的
//       （微信自己实现了一套交互式返回，系统手势很可能关着），
//       KVC 拿不到 target 时走兜底交互式驱动；搜索页对齐改拿
//       searchBox（可见 pill）当基准，不再拿玻璃底容器；底栏补挂
//       applySplitGlassButtonLayout: 的后置改色（只 hook、不调它）。
//       详见“安装表”一节和下面各节的 v1.0.7 重查。
//   插件 = 门控解锁 + 灰色点按色 + (3) + (4) + (5) + (6) 全屏右划返回 + (7)，别无其他。
//   v1.0.2 修复（2026-12-04 Suzuki 实测：装了 1.0.1，聊天页标题还是
//   重叠、一个胶囊都没有）：1.0.1 的 (3) 走 navigationItem.titleView，
//   但聊天页标题根本不在 titleView 里——它在顶栏内容视图
//   WCCustomNavigationBarItemContentView 自己的 titleLabel 里，
//   titleView 是 nil，(3) 的代码在 nil 检查那步就直接返回、什么
//   都没做。详见下面“聊天页标题重叠修复（v1.0.2）”一节的诊断排序。
//   v1.0.2 在内容视图那一层找真标题，用微信自己的
//   +[UIView attachCapsuleGlassBackgroundToEntryView:] 给它贴胶囊
//   玻璃底；贴不上才退回整条栏的 updateLiquidGlassMaterial。
//   (3) 的老 titleView 路径原样留着（有的页面 titleView 是有的），
//   不删。版本号 1.0.2，Suzuki 选 A。
//   v1.0.4 修复（2026-12-04 Suzuki 实测：装了 1.0.3，主页截图 16:38，
//   搜索栏还是灰色 pill、聊天页“Tina”还是透着重叠；但同一张截图里
//   底栏三个按钮变深色、看得清了——插件在跑，坏的是下面两处）：
//   (a) 标题：两条标题路都在拿 displayedViewController 去对
//       BaseMsgContentLogicController 做 isKindOfClass——但它是 MMObject
//       逻辑控制器，displayedViewController 是聊天页 VC
//       （BaseMsgContentViewController），永远是 NO，两条路一次都没跑过。
//       v1.0.4 改成对 BaseMsgContentViewController 检查。
//   (b) 搜索栏：类没找错（主页 VC 直接持有 WCSearchBar），错的是
//       “只调一次”——微信自己会刷回未激活样式，而且玻璃可见度开关
//       （底衬进度 / setGlassVisible: / setGlassFadeProgress:）一个都没
//       调、Duo 两个样式开关也没置。v1.0.4 改成按状态重调 + 三个可见度
//       开关全推满 + Duo 开关先置 YES。详见下面两节的诊断。
//   - 点按色只改“点按 / 选中”那一瞬的颜色，不改静态卡片底色：
//     不 hook MMTableViewCellRedesignSelectionBackgroundView
//     -setBackgroundColor:（它也可能管静态卡片底色，改了整行会一直灰），
//     不碰 MMTableViewCell -configureRedesignCard…backgroundColor:
//     （静态卡片底色）。范围是全部 MMTableViewCell 改版列表行
//     （发现页、设置页等都走同一套 cell），不只限发现页——头文件里
//     没有按页区分的 hook 点。
//   - 不伪造 Duo 机型：DeviceInfo +isiPhoneDuo 不碰（GateHunt 报告 §5：
//     直板机上铰链是 nil、Reserved Regions 是空的，伪造机型可能让
//     Duo 布局分支错乱）。
//   - 不用毛玻璃仿：文件里没有任何 UIBlurEffect / 仿玻璃代码。
//
// 为什么删掉自己挂玻璃（崩溃记录）：
//   2026-12-04 15:39，Suzuki 的 iPhone 17 Pro Max（iPhone18,2，
//   iOS 27.0.1）上微信 8.0.81（8.0.81.35）闪退，.ips incident
//   866604F8-8656-4791-8C7D-3997ACF93DF0，主线程 EXC_CRASH / SIGABRT，
//   abort() called，NSAssertionHandler，
//   -[UIVisualEffectView _addSubview:positioned:relativeTo:]。
//   符号化后本插件 dylib 里的两帧：0x99c0 = WeChatLiquidGlass.m:343
//   SZLGApplyGlassToView 里把玻璃层加进宿主；0x8e68 = line 880
//   SZLGDiscoveredGlass_layout 的无按钮 fallback 分支。
//   根因：被发现的玻璃组件宿主本身就是一个 UIVisualEffectView
//   （如 WCGlassEffectView : UIVisualEffectView）。守卫只查了宿主的
//   子视图里有没有 UIVisualEffectView，从没查宿主本身是不是一个，
//   于是把一个 UIVisualEffectView 直接加进了另一个
//   UIVisualEffectView 里，触发了 UIKit 在 _addSubview 里的断言。
//   修法不是给守卫再补一层判断，而是按选项 B 把自己挂玻璃整条路
//   删掉——没有玻璃层可加，就没有这条崩溃路。
//
// 已确认需求（2026-12-04，Suzuki 决定）：
//   1. 只支持微信 8.0.81 及以上；81 以下没有系统接口，就不装 hook，
//      微信原样运行。
//   2. 液态玻璃接口现在只在苹果折叠手机 iPhone Duo 上生效，插件要让
//      微信 8.0.81 以上在所有能越狱的 iPhone 上都接入系统接口。
//   3. 用真系统接口，不用毛玻璃仿。路线 A：只做 iOS 26/27 的 Duo 解锁，
//      不做 iOS 17 仿真，不等 Dopamine。
//   4. 不要开关，装上就生效。交付只给源码，不发 deb，本地编一遍验过再给。
//
// 硬矛盾（不要藏起来，也不要用仿真去绕，写进注释和报告）：
//   真玻璃 UIGlassEffect 只在 iOS 26+ 存在。14/15 越狱机是 iOS 17.2.1，
//   上面根本没有这个类，按本插件的启动门控，会每次回滚，等于没装。
//   有真接口的 iOS 26/27 机器又基本没越狱（除 A12/A13 的 Dopamine 3.0
//   iOS 26.0-26.0.1 窄窗口）。这是 iOS 版本和越狱版本两条线错开，
//   换 hook 点解决不了。等 Dopamine 出 14/15 的 iOS 26/27 支持，
//   这份源码不用改就能生效——门一开，同一份代码就走通。
//
// 启动门控（不过就一个 hook 都不装，微信原样 = 回滚）：
//   (a) iOS < 26，或 NSClassFromString(@"UIGlassEffect") 为 nil → 不装；
//   (b) 微信版本 < 8.0.81 → 不装。
//   注意：(a) 里的 UIGlassEffect 只用来判断“系统玻璃接口在不在”
//   （本插件自己不再创建任何玻璃视图，只是微信自己的玻璃要它在）；
//   编译期绝不直接写 UIGlassEffect 符号（SDK 16.5 里没有，写了就
//   编不过，而且在 iOS 17 上启动就崩）：只用 NSClassFromString
//   运行时查找。
//
// 门控出处（[来源: 8.0.81头文件]）：
//   总开关 WCUIConfig +isLiquidGlassRedesignEnabled（WCUIConfig.h），
//   状态单例 WCLiquidGlassRedesignState.sharedState.enabled /
//   initialized（WCLiquidGlassRedesignState.h），写入时机
//   WCUIConfig +updateLiquidGlassRedesignForAccountLogin:
//   （登录时算一次）。
//   仍未钉死（必须拿解密后的 8.0.81 二进制反编译才能定）：
//   (1) +isLiquidGlassRedesignEnabled 的实现到底读了什么——机型、iOS 版本
//       还是服务端下发的灰度配置（update…ForAccountLogin: 这个名字暗示
//       登录时可能拉取服务端配置）；如果值来自服务端灰度，hook 返回 YES
//       能覆盖读它的方法，但直接读 sharedState.enabled 的地方要靠
//       登录后强制置 YES 那一步兜底。
//   (2) 微信到底调没调真系统接口——UIGlassEffect /
//       UIGlassContainerEffect 在全部 48,210 个头文件里出现 0 次，
//       头文件证实不了它调的是真系统接口还是自己的仿真效果。
//       所以本插件不声称“微信调系统接口”。
//
// MMTabBar.liquidGlassRedesignEnabled 为什么不单独置：
//   它是微信自己在读门控后给底栏实例设的属性（MMTabBar.h，8.0.81
//   头文件）。门控 hook 在插件 constructor 里就装好了，微信创建
//   底栏、读门控时读到的就是 YES，不需要插件再去找实例逐个置。
//   底栏是懒加载创建的，启动时一次扫描窗口也扫不到它，留一个
//   layout hook 只为置这一个属性不值得——所以选项 B 里这一步删掉，
//   不留任何 layout hook。如果将来真机验证发现底栏没变玻璃，
//   再回来查是不是这个属性没被微信自己置上。
//
// 依赖：只用 Foundation / UIKit / ObjC runtime，不依赖
//   CydiaSubstrate / ElleKit / Logos。入口是
//   __attribute__((constructor)) + method swizzling（跟防撤回同一套路）。
//
// 隐根转换（写在注释里，不单独写说明）：源码按无根写（theos rootless，
//   安装路径 /var/jb/Library/MobileSubstrate/DynamicLibraries/，
//   Filter Bundles com.tencent.xin）。转隐根时照 SuzukiSplit v1.4.43
//   的做法手工重打：从无根 deb 里把 var/jb/Library/ 挪成 Library/，
//   control 用 Architecture iphoneos-arm64e + Pre-Depends rootless-compat，
//   Depends 里不要 libroothide，建 var/mobile/Library/pkgmirror/ 镜像，
//   dylib 旁挂 .roothidepatch 软链 →
//   /usr/lib/DynamicPatches/AutoPatches.dylib；dylib 保持 thin arm64，
//   不要改成 fat（1.4.45 教训：dylib 的 arm64e 切片进 SpringBoard 会
//   触发安全模式；但本插件只进微信进程，不进 SpringBoard，thin 仍是
//   安全选择）。不要手动改 install name、不要重签。
// ============================================================================

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

#pragma mark - 常量

static NSString * const kSZLGVersion = @"1.0.7";
static const NSInteger kSZLGMinWeChatMajor = 8;
static const NSInteger kSZLGMinWeChatMinor = 0;
static const NSInteger kSZLGMinWeChatPatch = 81;

#pragma mark - 门控状态

// 启动门控的评估结果（启动时算一次，之后只读）
static BOOL gSZLGGateChecked = NO;
static BOOL gSZLGGatePassed = NO;
static NSString *gSZLGGateFailReason = nil;

static void SZLGSetGateFail(NSString *reason) {
    gSZLGGatePassed = NO;
    gSZLGGateFailReason = reason;
    NSLog(@"[WeChatLiquidGlass] GATE FAIL: %@", reason);
}

#pragma mark - 版本比较

// "8.0.81" / "8.0.81.35" 这类版本号按段比大小，段数不够补 0
static NSComparisonResult SZLGCompareVersion(NSString *a, NSString *b) {
    NSArray *pa = [a componentsSeparatedByString:@"."];
    NSArray *pb = [b componentsSeparatedByString:@"."];
    NSUInteger n = MAX(pa.count, pb.count);
    for (NSUInteger i = 0; i < n; i++) {
        NSInteger va = i < pa.count ? [pa[i] integerValue] : 0;
        NSInteger vb = i < pb.count ? [pb[i] integerValue] : 0;
        if (va < vb) return NSOrderedAscending;
        if (va > vb) return NSOrderedDescending;
    }
    return NSOrderedSame;
}

static NSString *SZLGWeChatVersion(void) {
    NSString *v = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    return v ?: @"0";
}

#pragma mark - 启动门控：iOS 版本 + 系统玻璃类在不在 + 微信版本

// iOS 26+ 才有 UIGlassEffect。用 NSProcessInfo 的 operatingSystemVersion
// 查系统版本，再用 NSClassFromString 查类，两项都过才算过。
// 注意：@available(iOS 26.0, *) 在本工程里不能用来守 UIGlassEffect——
// SDK 16.5 里根本没有这个符号，写了就编不过。只能运行时查类。
// 这里只查类在不在，不创建任何玻璃视图（选项 B：本插件不挂玻璃）。
static BOOL SZLGSystemGlassAvailable(NSString **outReason) {
    NSOperatingSystemVersion v = [[NSProcessInfo processInfo] operatingSystemVersion];
    if (v.majorVersion < 26) {
        if (outReason) *outReason = [NSString stringWithFormat:
            @"iOS %ld.%ld < 26，没有系统玻璃接口", (long)v.majorVersion, (long)v.minorVersion];
        return NO;
    }
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    if (!glassCls) {
        if (outReason) *outReason = @"iOS >= 26 但 UIGlassEffect 类不存在";
        return NO;
    }
    return YES;
}

static BOOL SZLGWeChatVersionOK(NSString **outReason) {
    NSString *v = SZLGWeChatVersion();
    NSString *min = [NSString stringWithFormat:@"%ld.%ld.%ld",
        (long)kSZLGMinWeChatMajor, (long)kSZLGMinWeChatMinor, (long)kSZLGMinWeChatPatch];
    if (SZLGCompareVersion(v, min) == NSOrderedAscending) {
        if (outReason) *outReason = [NSString stringWithFormat:
            @"微信 %@ < %@，没有系统接口", v, min];
        return NO;
    }
    return YES;
}

// 启动门控总评估：(a) iOS + 系统玻璃类，(b) 微信版本。
static void SZLGEvaluateGate(void) {
    if (gSZLGGateChecked) return;
    gSZLGGateChecked = YES;
    NSString *reason = nil;
    if (!SZLGSystemGlassAvailable(&reason)) { SZLGSetGateFail(reason); return; }
    if (!SZLGWeChatVersionOK(&reason)) { SZLGSetGateFail(reason); return; }
    gSZLGGatePassed = YES;
    NSLog(@"[WeChatLiquidGlass] GATE PASS: iOS >= 26, UIGlassEffect 在，微信 %@ >= 8.0.81",
          SZLGWeChatVersion());
}

#pragma mark - swizzle（v1.0.7：三态返回值，安装审计的修法）
// v1.0.7 安装审计（2026-12-04，1.0.5/1.0.6 新加的 hook 全灭，
//   老 hook 全生效）：旧 helper 只返回 BOOL，装 hook 的函数把一组
//   hook 的结果混成一个组标记位——主 hook 一成功就把位打上，重试
//   循环再也不碰这组里其他 hook；而且好几个次要 hook 的返回值
//   直接丢掉，日志还照写“已装上”。组标记位就是 1.0.5/1.0.6
//   新 hook 悄悄没装上的结构原因（见下面安装表一节）。
// 新 helper 返回三态，调用方按态处理：
//   1 = 已装上（记一条日志）；0 = 类还没出现（稍后重试，不记日志，
//       免得 2 秒一次刷屏；重试放弃时汇总一次）；
//   -1 = 类在、方法不在（本版微信没有这个方法，永久跳过，记一条日志，
//       不再重试——重试也装不上）。
// class_addMethod 优先的套路不变：类自己没有实现时先加一个，
// 不动父类实现；继承来的方法就挂在子类自己身上。
// 类方法版：对 meta-class 做；实例方法版：对类本身做。
static int SZLGHookClassMethodTri(Class cls, SEL sel, IMP newIMP, IMP *origOut, const char *logName) {
    if (!cls) return 0;
    Class meta = object_getClass(cls);
    if (!meta) return 0;
    Method m = class_getInstanceMethod(meta, sel);
    if (!m) {
        NSLog(@"[WeChatLiquidGlass] hook %s: method absent, skipped permanently", logName);
        return -1;
    }
    IMP orig = method_getImplementation(m);
    if (origOut) *origOut = orig;
    if (!class_addMethod(meta, sel, newIMP, method_getTypeEncoding(m))) {
        method_setImplementation(m, newIMP);
    }
    NSLog(@"[WeChatLiquidGlass] hook %s: installed", logName);
    return 1;
}

static int SZLGHookInstanceMethodTri(Class cls, SEL sel, IMP newIMP, IMP *origOut, const char *logName) {
    if (!cls) return 0;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) {
        NSLog(@"[WeChatLiquidGlass] hook %s: method absent, skipped permanently", logName);
        return -1;
    }
    IMP orig = method_getImplementation(m);
    if (origOut) *origOut = orig;
    if (!class_addMethod(cls, sel, newIMP, method_getTypeEncoding(m))) {
        method_setImplementation(m, newIMP);
    }
    NSLog(@"[WeChatLiquidGlass] hook %s: installed", logName);
    return 1;
}

#pragma mark - 列表点按色改回老微信灰色（8.0.81 头文件已钉死方法名）
// 出处：MMTableViewCell.h（-setRedesignSelectedBackgroundColor:）、
// MMTableViewCellRedesignSelectionBackgroundView.h（-applySelectionColor:）。
// 机制：改版列表 cell 点按时，微信把浅绿传进这两个方法当选中色；
// 本插件把传进来的颜色丢掉、换成下面这个灰色再调原实现。
// 灰色值是[猜]：[UIColor colorWithWhite:0.90 alpha:1.0]
// （RGB 230,230,230，#E6E6E6）。头文件里没有绿色色值、也没有老微信
// 灰色色值，这个数只是按“老微信列表点按灰”猜的，Suzuki 看截图
// 觉得不对再改。仍未钉死：绿色到底是哪个值、老灰到底是哪个值，
// 都必须拿解密后的 8.0.81 二进制反编译（找这两个方法的调用点）
// 或截图对比才能定。
// 不碰的两个方法（写死，免得以后有人顺手改错）：
//   - MMTableViewCellRedesignSelectionBackgroundView -setBackgroundColor:
//     （它也可能管静态卡片底色，改了整行会一直灰，不只点按那一瞬）；
//   - MMTableViewCell -configureRedesignCard…backgroundColor:
//     （静态卡片底色，不是点按态）。

static UIColor *SZLGPressGrayColor(void) {
    return [UIColor colorWithWhite:0.90 alpha:1.0];
}

static IMP gOrigMMTableViewCellSetSelectedBGColor = NULL;
static IMP gOrigRedesignSelectionBGApplyColor = NULL;

// MMTableViewCell -setRedesignSelectedBackgroundColor: → 灰色再调原实现
static void SZLGMMTableViewCell_setRedesignSelectedBackgroundColor(id self, SEL _cmd, id color) {
    (void)color; // 传进来的浅绿丢掉
    @try {
        if (gOrigMMTableViewCellSetSelectedBGColor) {
            ((void (*)(id, SEL, id))gOrigMMTableViewCellSetSelectedBGColor)(self, _cmd, SZLGPressGrayColor());
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] press color (cell) threw: %@", e);
    }
}

// MMTableViewCellRedesignSelectionBackgroundView -applySelectionColor: → 灰色再调原实现
static void SZLGRedesignSelectionBG_applySelectionColor(id self, SEL _cmd, id color) {
    (void)color; // 传进来的浅绿丢掉
    @try {
        if (gOrigRedesignSelectionBGApplyColor) {
            ((void (*)(id, SEL, id))gOrigRedesignSelectionBGApplyColor)(self, _cmd, SZLGPressGrayColor());
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] press color (background view) threw: %@", e);
    }
}


#pragma mark - 门控解锁（本插件做的第一件事，8.0.81 头文件已钉死）
// 只开玻璃总开关，不伪造 Duo 机型：DeviceInfo 的机型判断不碰。
// 强制点：(1) +[WCUIConfig isLiquidGlassRedesignEnabled] 返回 YES；
// (2) +updateLiquidGlassRedesignForAccountLogin: 跑完原实现后，把
// WCLiquidGlassRedesignState.sharedState.enabled / initialized 置 YES；
// (3) 装 hook 时立刻置一次（登录可能已经发生过，update… 不会再跑）。
// 每一步都守 respondsToSelector / NSClassFromString / @try/@catch；
// WCUIConfig / WCLiquidGlassRedesignState 类不在，就记日志、
// 不装门控解锁（本插件不再有自己挂玻璃的 fallback 路，类不在
// 就等于什么都不做，微信原样运行，不崩）。
static void SZLGForceGlassStateEnabled(void) {
    Class stateCls = NSClassFromString(@"WCLiquidGlassRedesignState");
    if (!stateCls) {
        NSLog(@"[WeChatLiquidGlass] WCLiquidGlassRedesignState absent, state not forced");
        return;
    }
    @try {
        if (![stateCls respondsToSelector:@selector(sharedState)]) return;
        id state = ((id (*)(Class, SEL))objc_msgSend)(stateCls, @selector(sharedState));
        if (!state) return;
        if ([state respondsToSelector:@selector(setEnabled:)]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(state, @selector(setEnabled:), YES);
        }
        if ([state respondsToSelector:@selector(setInitialized:)]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(state, @selector(setInitialized:), YES);
        }
        NSLog(@"[WeChatLiquidGlass] WCLiquidGlassRedesignState.enabled=YES forced");
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] forcing glass state threw: %@", e);
    }
}

static IMP gOrigWCUIConfigIsGlassEnabled = NULL;
static IMP gOrigWCUIConfigUpdateForLogin = NULL;

// +[WCUIConfig isLiquidGlassRedesignEnabled] → YES（全树唯一的玻璃总开关，
// 8.0.81 头文件 WCUIConfig.h）。原实现不跑：返回值就是门控本身，
// 跑它只会按 Duo 机型 / iOS 版本 / 服务端配置再算回 NO。
static BOOL SZLGWCUIConfig_isLiquidGlassRedesignEnabled(Class self, SEL _cmd) {
    (void)self; (void)_cmd;
    return YES;
}

// +[WCUIConfig updateLiquidGlassRedesignForAccountLogin:]：先跑原实现，
// 再把 sharedState 强制置回 YES——原实现跑完可能会按它自己的输入
// 把 enabled 重新算回 NO。
static void SZLGWCUIConfig_updateForLogin(Class self, SEL _cmd, BOOL arg1) {
    if (gOrigWCUIConfigUpdateForLogin) {
        ((void (*)(Class, SEL, BOOL))gOrigWCUIConfigUpdateForLogin)(self, _cmd, arg1);
    }
    SZLGForceGlassStateEnabled();
}


#pragma mark - 聊天页标题玻璃小胶囊（只用微信原生的玻璃标题视图）
// 需求（2026-12-04 Suzuki 决定，形状 A）：聊天页顶部，左右两个圆按钮
//   （返回 / …）已经是玻璃了，中间名字（比如“小七”）是透的，底下消息
//   的时间都透出来叠在一起。只在名字后面加一个玻璃小胶囊，跟两个圆
//   按钮一套，不铺整条顶栏，不用半透明底。
//
// 头文件调查（8.0.81 头文件，只写查到的，不猜）：
//   - 聊天页顶栏是 WCCustomNavigationBar : MMUINavigationBar
//     （WCCustomNavigationBar.h），有 displayedNavigationItem /
//     displayedViewController 两个属性；displayedViewController 是
//     聊天页 VC 本身（BaseMsgContentViewController : MMUIViewController）。
//     注意不要搞混：WeixinContentLogicController 是
//     BaseMsgContentLogicController : MMObject 的子类，那是逻辑控制器，
//     不是 VC——v1.0.1–v1.0.3 拿 displayedViewController 去对它做
//     isKindOfClass，永远是 NO（v1.0.4 已修正，见下面两处函数）。
//   - 原生玻璃标题视图 MMLiquidGlassAdaptiveTitleView : UIView
//     （MMLiquidGlassAdaptiveTitleView.h）：mainLabel / subtitleLabel、
//     centerOffset、centeredContentBounds、buttonAdjustedContentBounds，
//     有 intrinsicContentSize / sizeThatFits: / layoutSubviews。
//     头文件里它没有自己的 init 方法——用继承来的 UIView
//     -initWithFrame:（真 UIKit 方法，不是编的）。
//   - 全树没有任何别的头文件引用 MMLiquidGlassAdaptiveTitleView，
//     头文件里看不到是谁创建它、谁给它供玻璃。也就是说：它的玻璃
//     是不是自己画、还是要靠顶栏的玻璃宿主给，头文件定不了；
//     聊天页到底走不走它，也定不了。仍未钉死，见本节末尾。
// 路线排序（按“原生驱动”排，Suzuki 的命令是“所有接口都用原生的”）：
//   (a) MMUINavigationBar -updateLiquidGlassMaterial /
//       -refreshLiquidGlassEdgeEffect：没用。它们是整条栏级别的，
//       调了可能把整个顶栏都变玻璃，跟 Suzuki 选的“只包名字的小
//       胶囊”冲突；它在聊天页顶栏上到底起什么作用，头文件也定不了。
//   (b) 把 MMLiquidGlassAdaptiveTitleView 设为聊天页
//       navigationItem.titleView：用了。这就是唯一一个原生玻璃
//       标题组件，形状就是包住主标题 / 副标题的小胶囊；只换
//       titleView 属性，不向视图层级里插视图（本文件代码里没有任何
//       插视图的调用），不创建任何玻璃视图，玻璃由微信自己的这个
//       视图自己画。
//   (c) MMLiquidGlassNavBarProvider / MMLiquidGlassWeChatNavBarProvider
//       （liquidGlassConfigureNavigationBar: 等）：没用。它是给导航栏
//       提供方 / 路由注册用的，头文件里没有“给某个标题装玻璃”的
//       入口；MMLiquidGlassNavBarBridge / MMLiquidGlassRouteNavigationController
//       带 FlutterMethodChannel / Flutter 路由，看着是 Flutter 页面的，
//       不驱动原生聊天页。
//   (d) MMAlbumLiquidGlassTitleView：没用。它是相册页的标题
//       （带下拉箭头、onClick、setIsEnable），不是聊天页的。
// 做法：hook WCCustomNavigationBar -layoutSubviews（头文件里声明的方法），
//   跑完原实现后，只在 displayedViewController 是聊天页 VC
//   （BaseMsgContentViewController 子类）时，把它的 titleView 换成
//   微信自己的 MMLiquidGlassAdaptiveTitleView：文字 / 字体 / 颜色从原
//   标题视图里的 UILabel 抄过来（第一个 label 是主标题，第二个是副标题；
//   没有 label 就用 navigationItem.title），原标题视图上的手势原样
//   挪过去（点标题进资料页 / onClickTitleView 不丢）。换过之后再
//   layout，只同步主标题 / 副标题文字（GetUsrTitle / getSubTitle，
//   聊天页 VC 头文件里声明的方法；打字中、改名都会变），不重复换。
// 守卫：只在启动门控通过后装；类 / 方法不在就记日志、不做事、不崩；
//   titleView 已经是 MMLiquidGlassAdaptiveTitleView 就跳过；
//   titleView 本身是 UIVisualEffectView 就跳过（2026-12-04 崩溃教训）；
//   拿不到标题文字就不装。全部包在 @try/@catch 里。
// 仍未钉死（必须拿解密后的 8.0.81 二进制反编译 / 真机验证才能定）：
//   (1) MMLiquidGlassAdaptiveTitleView 的玻璃是不是自己画——头文件里
//       它没有 _glassView 这类 ivar（相册那个有），它的玻璃可能要靠
//       顶栏的玻璃宿主；如果聊天页顶栏不给它供玻璃，换上去可能只
//       剩两个 label、没有胶囊。真机上看不见胶囊就是这个原因，
//       下一步就得反编译它的 layoutSubviews 看玻璃从哪来。
//   (2) 聊天页的 titleView 到底是不是我们换的这个——WCCustomNavigationBar
//       有自己的内容视图（WCCustomNavigationBarItemContentView，
//       applyNavigationItem:），标题也可能从那里渲染；如果
//       displayedNavigationItem.titleView 是 nil，本节什么都不做、
//       只记日志（代码里就是这么写的），不会硬造一个标题。
//   (3) 打字中提示（updateTypingTitle:）是直接改原标题视图的，换了
//       标题视图之后它可能不再更新——同步只从 GetUsrTitle / getSubTitle
//       取，打字中那一下可能跟不上，真机验证时要看。
static IMP gOrigWCCustomNavBarLayoutSubviews = NULL;
static BOOL gSZLGChatTitleNilLogged = NO;

// 递归收一个视图子树里的全部 UILabel（按出现顺序，最多 8 个，防病态层级）
static void SZLGCollectLabelsFromView(id view, NSMutableArray *out) {
    if (!view || !out || out.count >= 8) return;
    @try {
        if ([view isKindOfClass:[UILabel class]]) {
            [out addObject:view];
            return;
        }
        if (![view isKindOfClass:[UIView class]]) return;
        for (UIView *sub in ((UIView *)view).subviews) {
            SZLGCollectLabelsFromView(sub, out);
            if (out.count >= 8) return;
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] chat title label scan threw: %@", e);
    }
}

static UILabel *SZLGCopyChatTitleLabel(UILabel *src) {
    UILabel *l = [[UILabel alloc] init];
    if (!src) return l;
    l.text = src.text;
    l.font = src.font;
    l.textColor = src.textColor;
    l.textAlignment = src.textAlignment;
    l.numberOfLines = src.numberOfLines;
    return l;
}

// 已装过玻璃标题时，只同步主标题 / 副标题文字（改名、打字中都会变）
static void SZLGSyncAdaptiveTitleText(id adaptive, id vc) {
    @try {
        if ([vc respondsToSelector:@selector(GetUsrTitle)]) {
            id t = ((id (*)(id, SEL))objc_msgSend)(vc, @selector(GetUsrTitle));
            if ([t isKindOfClass:[NSString class]] && [(NSString *)t length] > 0) {
                id mainLabel = nil;
                if ([adaptive respondsToSelector:@selector(mainLabel)]) {
                    mainLabel = ((id (*)(id, SEL))objc_msgSend)(adaptive, @selector(mainLabel));
                }
                if ([mainLabel isKindOfClass:[UILabel class]] &&
                    ![(NSString *)((UILabel *)mainLabel).text isEqualToString:(NSString *)t]) {
                    ((UILabel *)mainLabel).text = (NSString *)t;
                }
            }
        }
        if ([vc respondsToSelector:@selector(getSubTitle)]) {
            id s = ((id (*)(id, SEL))objc_msgSend)(vc, @selector(getSubTitle));
            if ([s isKindOfClass:[NSString class]] && [(NSString *)s length] > 0) {
                id subLabel = nil;
                if ([adaptive respondsToSelector:@selector(subtitleLabel)]) {
                    subLabel = ((id (*)(id, SEL))objc_msgSend)(adaptive, @selector(subtitleLabel));
                }
                if ([subLabel isKindOfClass:[UILabel class]] &&
                    ![(NSString *)((UILabel *)subLabel).text isEqualToString:(NSString *)s]) {
                    ((UILabel *)subLabel).text = (NSString *)s;
                }
            }
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] chat title sync threw: %@", e);
    }
}

static void SZLGApplyChatTitleGlass(id bar) {
    // v1.0.4 修正：displayedViewController 是 UIViewController，不是逻辑控制器。
    // BaseMsgContentLogicController : MMObject（逻辑控制器，头文件已证实），
    // 而顶栏的 displayedViewController 是聊天页 VC 本身
    // （BaseMsgContentViewController : MMUIViewController）。
    // v1.0.1–v1.0.3 在这里拿 VC 去对逻辑控制器做 isKindOfClass，永远是 NO，
    // 所以两条标题路（本函数和下面的 capsule）一次都没跑过——
    // 2026-12-04 16:38 截图“Tina 还是透的”就是这个原因。
    Class chatBase = objc_getClass("BaseMsgContentViewController");
    if (!chatBase) return;
    id vc = nil;
    if ([bar respondsToSelector:@selector(displayedViewController)]) {
        vc = ((id (*)(id, SEL))objc_msgSend)(bar, @selector(displayedViewController));
    }
    if (!vc || ![vc isKindOfClass:chatBase]) return; // 只做聊天页
    id item = nil;
    if ([bar respondsToSelector:@selector(displayedNavigationItem)]) {
        item = ((id (*)(id, SEL))objc_msgSend)(bar, @selector(displayedNavigationItem));
    }
    if (!item) return;
    Class adaptiveCls = objc_getClass("MMLiquidGlassAdaptiveTitleView");
    if (!adaptiveCls) {
        NSLog(@"[WeChatLiquidGlass] MMLiquidGlassAdaptiveTitleView absent, chat title glass skipped");
        return;
    }
    id titleView = nil;
    if ([item respondsToSelector:@selector(titleView)]) {
        titleView = ((id (*)(id, SEL))objc_msgSend)(item, @selector(titleView));
    }
    if (!titleView) {
        // 聊天页标题可能走顶栏自己的内容视图渲染，titleView 是 nil
        // 就不硬造标题，只记一次日志。v1.0.2 已证实这就是聊天页的
        // 实际情况——真标题在 WCCustomNavigationBarItemContentView
        // 的 titleLabel 里，见下面“聊天页标题重叠修复（v1.0.2）”一节，
        // 那里在内容视图那一层找真标题、贴胶囊玻璃底。
        if (!gSZLGChatTitleNilLogged) {
            gSZLGChatTitleNilLogged = YES;
            NSLog(@"[WeChatLiquidGlass] chat titleView is nil, chat title glass skipped (title may render via custom content view)");
        }
        return;
    }
    if ([titleView isKindOfClass:adaptiveCls]) {
        SZLGSyncAdaptiveTitleText(titleView, vc);
        return;
    }
    // 崩溃教训守卫：宿主本身是 UIVisualEffectView 就不动。
    Class effectViewCls = NSClassFromString(@"UIVisualEffectView");
    if (effectViewCls && [titleView isKindOfClass:effectViewCls]) {
        NSLog(@"[WeChatLiquidGlass] chat titleView is a UIVisualEffectView, skipped");
        return;
    }
    NSMutableArray *labels = [NSMutableArray array];
    SZLGCollectLabelsFromView(titleView, labels);
    NSString *titleText = nil;
    if ([item respondsToSelector:@selector(title)]) {
        id t = ((id (*)(id, SEL))objc_msgSend)(item, @selector(title));
        if ([t isKindOfClass:[NSString class]]) titleText = (NSString *)t;
    }
    UILabel *mainSrc = labels.count > 0 ? labels[0] : nil;
    UILabel *subSrc = labels.count > 1 ? labels[1] : nil;
    if (!mainSrc && !titleText) return; // 拿不到标题文字，不装
    CGRect frame = [titleView frame];
    id adaptive = ((id (*)(id, SEL, CGRect))objc_msgSend)([adaptiveCls alloc], @selector(initWithFrame:), frame);
    if (!adaptive) return;
    UILabel *mainLabel = mainSrc ? SZLGCopyChatTitleLabel(mainSrc) : [[UILabel alloc] init];
    if (!mainSrc) {
        mainLabel.text = titleText;
        mainLabel.textAlignment = NSTextAlignmentCenter;
    }
    if ([adaptive respondsToSelector:@selector(setMainLabel:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(adaptive, @selector(setMainLabel:), mainLabel);
    }
    if (subSrc && [adaptive respondsToSelector:@selector(setSubtitleLabel:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(adaptive, @selector(setSubtitleLabel:), SZLGCopyChatTitleLabel(subSrc));
    }
    // 原标题视图上的手势原样挪过去（点标题进资料页 / onClickTitleView 不丢）。
    // 一个手势只能挂一个视图，挂到新视图上会自动从旧视图上下来。
    for (UIGestureRecognizer *g in [titleView gestureRecognizers]) {
        [adaptive addGestureRecognizer:g];
    }
    if ([item respondsToSelector:@selector(setTitleView:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(item, @selector(setTitleView:), adaptive);
        NSLog(@"[WeChatLiquidGlass] chat title glass installed (adaptive title view set as titleView)");
    }
}

static void SZLGWCCustomNavBar_layoutSubviews(id self, SEL _cmd) {
    if (gOrigWCCustomNavBarLayoutSubviews) {
        ((void (*)(id, SEL))gOrigWCCustomNavBarLayoutSubviews)(self, _cmd);
    }
    @try {
        SZLGApplyChatTitleGlass(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] chat title glass threw: %@", e);
    }
}


#pragma mark - 聊天页标题重叠修复（v1.0.2：1.0.1 的标题胶囊没起作用）
// 证据（2026-12-04 Suzuki 实测，聊天页截图 16:20）：装了 v1.0.1，
//   聊天页顶部名字“小七”还是跟底下消息的时间“昨天 23:09”重叠，
//   名字后面一个胶囊都没有——左右两个圆按钮（返回 / …）是玻璃，
//   名字还是透的。也就是说 1.0.1 的 (3) 在真机上等于没跑。
//
// 诊断排序（先查源码、再查头文件，每条都写为什么排这个位置）：
//   (1) 【最可能，头文件已证实】聊天页标题根本不在 navigationItem.titleView
//       里——1.0.1 的 (3) 在 titleView 是 nil 那步就直接返回了。
//       证据在 WCCustomNavigationBarItemContentView.h：顶栏内容视图
//       自己就有 UILabel *_titleLabel（属性 titleLabel）和
//       UIView *_hostedTitleView，方法 -updateTitleForNavigationItem: /
//       -attachHostedView: / -hostContainerForView:createIfNeeded:。
//       也就是说，标题是内容视图自己用 titleLabel 画的；只有当
//       navigationItem.titleView 被设过，标题才走 hostedTitleView。
//       聊天页 VC 只设 navigationItem.title（字符串），titleView
//       是 nil——1.0.1 的代码里这个分支就是“只记一次日志、什么都
//       不做”。截图跟这条完全吻合：标题在（titleLabel 画的），
//       胶囊没有（(3) 没跑到换 titleView 那步）。
//   (2) 【第二，跟 (1) 无关的独立故障】就算 titleView 换上去了，
//       MMLiquidGlassAdaptiveTitleView 也未必画得出胶囊。
//       证据在 MMLiquidGlassAdaptiveTitleView.h：它的 ivar 只有
//       mainLabel / subtitleLabel 和几个 CGRect / double，没有
//       _glassView 这类玻璃层（相册的 MMAlbumLiquidGlassTitleView
//       有）；全树没有任何别的头文件引用它，它的玻璃要靠谁供，
//       头文件定不了。所以光修 (1)、把 AdaptiveTitleView 装到真
//       标题上，还不够——还得给它一个微信自己的玻璃底（下面做法
//       的第 2 步）。(1) 和 (2) 任一条成立，截图都长一个样，
//       所以 v1.0.2 两条一起修。
//   (3) 【可能，是帮凶不是主因】时序 / 顶栏自己重刷标题。
//       WCCustomNavigationBar 监听 navigationItem（observeValueForKeyPath: /
//       refreshNavigationItemIfNeeded / applyNavigationItem:），内容视图
//       有 hosted 视图替换机制（hostedViewReplacementGeneration /
//       scheduleReclaimDetachedHostedView / finishHostedViewReplacement）。
//       就算 (3) 换过 titleView，顶栏下一次 applyNavigationItem 也
//       可能把它收回，而收回那一下不一定再走顶栏的 layoutSubviews。
//       排在 (1)(2) 之后，因为只凭它解释不了“一次都没出现过胶囊”——
//       我们的 hook 每次 layout 都跑，换上去又被收回的话，至少
//       有一瞬间该看得见。本节的新 hook 同时挂 layoutSubviews 和
//       applyNavigationItem: 两处，就是防这一条。
//   (4) 【v1.0.4 勘误：这条原来排错了，它就是主因】displayedViewController
//       的类检查失败。v1.0.2 写这条时以为“聊天页 VC 是逻辑控制器的子类，
//       isKindOfClass 该过”——错了。头文件已证实：
//       BaseMsgContentLogicController : MMObject（逻辑控制器），
//       WCCustomNavigationBar.displayedViewController 是 UIViewController *，
//       聊天页上它是 BaseMsgContentViewController（: MMUIViewController）。
//       一个 VC 永远不可能是 MMObject 逻辑控制器的实例，所以 v1.0.1 的
//       SZLGApplyChatTitleGlass 和 v1.0.2 的 SZLGApplyChatTitleCapsuleGlass
//       里那行 isKindOfClass 永远 NO，两条路（胶囊 + 整条栏退路）全被拦在
//       同一行，标题一次都没动过——2026-12-04 16:38 截图“Tina 还是透的”
//       就是它。v1.0.4 已改成对 BaseMsgContentViewController 检查。
//   (5) 【不太可能】WCCustomNavigationBar -layoutSubviews 的 hook
//       根本没装上 / 没跑。方法在头文件里声明，hook 是类级别的，
//       没有任何头文件证据说顶栏不走 layout。没设备日志，钉不死，
//       但排最后——(1) 一条就足够解释截图，不用再假设 hook 没跑。
//
// 做法（原生优先，顺序就是下面的 1-2-3）：
//   1. 找真标题：hook WCCustomNavigationBarContentView -layoutSubviews
//      和 -applyNavigationItem:（都在头文件里声明），跑完原实现后，
//      只在所属顶栏的 displayedViewController 是聊天页 VC
//      （BaseMsgContentViewController 子类，v1.0.4 修正）时，从 contentView 的
//      currentContentView 里拿标题：hostedTitleView 有就用它，
//      没有就用 titleLabel（属性，头文件里有）。这就是 1.0.1 漏掉
//      的那条真标题。标题不动位置、不挪手势——只给它贴玻璃底。
//   2. 贴胶囊玻璃底：调微信自己的
//      +[UIView attachCapsuleGlassBackgroundToEntryView:]（UIView+GlassEffect
//      分类里的方法，头文件里有；名字就写着“给入口视图贴胶囊玻璃底”，
//      跟左右两个圆按钮的玻璃是一个机制）。只贴在真标题那个视图上，
//      每个标题视图只贴一次（关联对象记一次）。
//      没用工厂 +glassEffectViewWithContentView:… 包真标题的原因：
//      工厂返回的是一个包着 contentView 的新玻璃视图，要把活的
//      titleLabel 从内容视图的布局 / 点按机制里拆出来包进去，
//      标题的布局、点按进资料页、打字中改文字全都可能断；
//      attachCapsule… 是微信自己给顶栏入口视图贴胶囊底的入口，
//      标题不用动地方。所以 (b) 这条路的首选是 attachCapsule…，
//      不是工厂。
//   3. 退路：如果 attachCapsule… 方法不在、或返回 nil（比如它在当前
//      顶栏层级里找不到玻璃组），就调顶栏自己的
//      -updateLiquidGlassMaterial / -refreshLiquidGlassEdgeEffect
//      （MMUINavigationBar 头文件里的方法），让整条顶栏拿到原生
//      玻璃材质——时间一样透不出来。每个顶栏只调一次。
//      这是退路，不是首选：它铺的是整条栏，不是只包名字的胶囊，
//      代码注释、README、BUILD_REPORT 里都写清。
// 守卫（跟前面几节一样，缺一不可）：只在启动门控通过后装；
//   入口视图本身是 UIVisualEffectView、或它往上到内容视图这一路
//   上有任何一个 UIVisualEffectView 祖先，就跳过（2026-12-04 崩溃
//   教训：玻璃层不能加进本身就是 UIVisualEffectView 的宿主；
//   attachCapsule… 内部会在入口视图的父视图里放玻璃底，父链上有
//   UIVisualEffectView 就不能调）；入口视图 frame 为空（宽或高
//   <= 0，还没排好）就等下一次 layout / apply，不硬贴；
//   标题文字为空就不贴；类 / 方法不在就记日志、不做事、不崩；
//   全部包在 @try/@catch 里。标题的点按（点标题进资料页）不动：
//   我们没动标题视图的位置、没挪手势、没换标题视图——点按机制
//   留在 WCCustomNavigationBarItemContentView（它本身就是 UIControl）
//   那边原样跑。打字中提示也不动：updateTitleForNavigationItem:
//   是直接改 titleLabel 的文字，玻璃底贴在 label 上，文字变了
//   玻璃还在；万一微信重建了 titleLabel，新 label 会在下一次
//   layout / apply 时重新贴上（关联标记是按 label 对象记的）。
// 仍未钉死：attachCapsule… 在聊天页标题上到底贴不贴得上、贴上
//   之后胶囊跟左右两个圆按钮齐不齐、它内部是不是按入口视图的
//   frame 实时跟随（标题改名、打字中变长时胶囊跟不跟得上），
//   头文件都定不了——必须真机验证；贴不上时退路 (3) 会让整条
//   顶栏变玻璃，时间不再透出来，但就不是“只包名字的小胶囊”了。
// v1.0.5 重查（2026-12-04 Suzuki 实测：装了 1.0.4、重启过微信，
//   聊天页标题还是透着重叠——1.0.4 的修法没生效）：
//   (1) 【最可能】安装时机：hook 只在插件启动 + 3 秒后重试一次时装，
//       WCCustomNavigationBarContentView 只在打开聊天页时才创建，
//       3 秒那次用户可能还在主页，之后再也没人重试，hook 永远没装上。
//       v1.0.5 改成每 2 秒重试一次没装上的、直到装上或 120 秒（见入口处）。
//   (2) 【可能】守卫把两条路一起断了：入口链上有 UIVisualEffectView
//       祖先时，v1.0.4 直接 return，胶囊没贴、整条栏退路也没跑；
//       v1.0.5 改成胶囊不贴、退路照样跑。
//   (3) 【可能】标题在 push 过渡那一页：currentContentView 还是上一页的，
//       真标题在 transitionToContentView 里；v1.0.5 拿不到就再去那一页找。
//   (4) 【可能】标题文字是 updateTitleForNavigationItem: 里重写的，
//       新 label 建出来没人再贴；v1.0.5 挂了这个入口，跑完原实现再贴一次。
//   (5) 类名 / 类检查已排除：WCCustomNavigationBarContentView 这个类
//       头文件里确实存在（layoutSubviews / applyNavigationItem: /
//       navigationBar / currentContentView 全有）；聊天页 VC 的子类
//       （如 BrandTemplateMsgContentViewController 等）头文件里有，
//       BaseMsgContentViewController 的 isKindOfClass 检查能过。
//   仍未钉死：attach… 内部到底要不要顶栏里先有玻璃组、
//   updateLiquidGlassMaterial / refreshLiquidGlassEdgeEffect 在直板机上
//   是不是空操作，头文件都定不了；如果 1.0.5 还是没胶囊，下一步就得
//   拿解密后的 8.0.81 二进制反编译 attachCapsuleGlassBackgroundToEntryView:
//   和这两个材质方法，看它们内部到底检查了什么。
// v1.0.6 重查（2026-12-04 Suzuki 实测：装了 1.0.5，聊天页标题还是透着
//   重叠——1.0.5 的修法没生效，安装时机那条嫌疑基本可以排除了）：
//   (1) 【最可能，新证据】胶囊那条路在结构上就是死的 + 退路被饿死，
//       两条一起没跑出可见效果。证据在 UIView+GlassEffect.h：
//       整个玻璃组机制全是围着 barButtonItem 转的——
//       +glassGroupForSourceView:barButtonItem:itemLists:barRoot:、
//       +glassGroupInBarHierarchy:sourceView:barButtonItem:、
//       +enclosingSystemBarGlassGroupForSourceView:barButtonItem:、
//       +glassItemListsForNavigationItem:、
//       +glassViewForBarButtonItem:inWindow:。标题 label 不是
//       barButtonItem，也不在任何玻璃物品清单里，attachCapsule… 内部
//       找顶栏层级里的玻璃组大概率找不到，返回 nil。退路这边：
//       MMUINavigationBar 的 -updateLiquidGlassMaterial /
//       -refreshLiquidGlassEdgeEffect 刷的是 _liquidGlassEdgeEffectView，
//       而这个边效视图是聊天页 VC 自己的开关
//       BaseMsgContentViewController
//       -shouldShowLiquidGlassNavigationBarEdgeEffect 造出来的
//       （BaseMsgContentViewController.h：bottomEdgeEffectView、
//       navigationBarLiquidGlassEdgeEffectHeight、
//       navigationBarLiquidGlassEdgeEffectTintColor、initCustomNavigationBar）；
//       直板机上这个开关是 NO，边效视图根本没建，材质方法调了也没东西
//       可刷，等于空操作。两条路死在同一个根上：顶栏玻璃的源头开关没开。
//       v1.0.6 的新路就是开这个开关（见下面聊天页顶栏边效开关一节）。
//   (2) 【可能】退路被前面 early return 一起拦住：v1.0.5 之前退路只在
//       attach 返回 nil 或守卫触发时才跑，标题入口那一步
//       （currentContentView / titleLabel / frame / 文字）任何一个
//       没拿到，退路也跟着一次都没跑过；而且那些 early return 全是
//       静默的，设备上哪一步断了根本看不出来。v1.0.6 改成：确认是聊天页
//       就先跑一次退路（每个顶栏一次），再去找标题贴胶囊；每个
//       early return 都记一条日志，下次真机验证能从日志里看出断在哪一步。
//   (3) 【已排除】安装时机：主二进制里的类在启动时就全注册进 runtime，
//       objc_getClass 在 constructor 里就能找到，2 秒重试跑 120 秒
//       更是兜底——1.0.5 的 hook 装得上，问题不在装不上。
//   (4) 【已排除】子类重写 layoutSubviews 不调 super：头文件里
//       WCCustomNavigationBarContentView /
//       WCCustomNavigationBarItemContentView / WCCustomNavigationBar
//       全都没有子类。
//   (5) 【已排除】类检查：头文件里能找到的 BaseMsgContentViewController
//       子类全是品牌 / 企业 / 机器人这类特殊聊天，1:1 / 群聊没有单独的
//       子类——聊天页 VC 就是基类本身或其子类，isKindOfClass 能过。
//   仍未钉死：边效视图（MMNavigationBarEdgeEffectView，渐变条，
//   edgeEffectHeight / solidFraction / usesLinearGradient /
//   effectColor / refreshBlurEffect）到底盖不盖得住标题那一块——
//   它的高度是 VC 的 -navigationBarLiquidGlassEdgeEffectHeight 给的，
//   头文件给不出这个数；如果它只是顶栏底边一条细渐变，标题中间
//   还是透的，那就得再想别的路。还有 attach… 到底返不返 nil、
//   退路三个方法到底跑没跑，这次加了日志，真机验证时看日志才能定。
//   评估过、没做的路：titleView 是 nil 时硬造一个
//   MMLiquidGlassAdaptiveTitleView 设上去——它没有 _glassView 这类
//   ivar（相册那个有），玻璃是不是自己画头文件定不了；而且它会
//   顶掉活的 titleLabel，打字中提示（updateTitleForNavigationItem:
//   直接改 label）可能跟不上。先不开这条，等边效开关这版的结果。
static IMP gOrigWCCustomNavBarContentViewLayoutSubviews = NULL;
static IMP gOrigWCCustomNavBarContentViewApplyNavItem = NULL;
static char kSZLGChatTitleCapsuleAttachedKey;
static char kSZLGChatTitleBarMaterialAppliedKey;

// 入口视图往上到 contentView 这一路上，有没有 UIVisualEffectView 祖先
// （含自己）。有就不能在它上面贴玻璃底——2026-12-04 崩溃教训。
static BOOL SZLGViewHasVisualEffectAncestor(id view, id stopAt) {
    Class effectViewCls = NSClassFromString(@"UIVisualEffectView");
    if (!effectViewCls) return NO;
    id cur = view;
    while (cur && cur != stopAt) {
        @try {
            if ([cur isKindOfClass:effectViewCls]) return YES;
            if (![cur isKindOfClass:[UIView class]]) return NO;
            cur = ((UIView *)cur).superview;
        } @catch (NSException *e) {
            NSLog(@"[WeChatLiquidGlass] chat title ancestor scan threw: %@", e);
            return YES; // 查不明白就按有算，宁可不贴
        }
    }
    return NO;
}

// 退路：让整条顶栏拿到微信自己的玻璃材质（MMUINavigationBar 的方法）。
// 只调一次（关联标记记在顶栏上）。名字透出来的问题一样解决，
// 只是铺的是整条栏，不是只包名字的小胶囊——调用处要记日志说清。
// v1.0.6：三个方法一起调——-updateLiquidGlassMaterial（刷材质）、
// -updateLiquidGlassEdgeEffect（刷边效视图）、
// -refreshLiquidGlassEdgeEffect（重建边效视图），都是 MMUINavigationBar
// 头文件里声明的；WCCustomNavigationBar : MMUINavigationBar，
// respondsToSelector 都过。边效视图本身是聊天页 VC 的开关
// shouldShowLiquidGlassNavigationBarEdgeEffect 造出来的（见本节末尾
// v1.0.6 重查），开关没开时这里调了也没东西可刷——那是开关的问题，
// 不是这三个方法的问题。
static void SZLGApplyChatTitleBarMaterialFallback(id bar) {
    if (!bar) return;
    if ([objc_getAssociatedObject(bar, &kSZLGChatTitleBarMaterialAppliedKey) boolValue]) return;
    @try {
        if ([bar respondsToSelector:@selector(updateLiquidGlassMaterial)]) {
            ((void (*)(id, SEL))objc_msgSend)(bar, @selector(updateLiquidGlassMaterial));
        }
        if ([bar respondsToSelector:@selector(updateLiquidGlassEdgeEffect)]) {
            ((void (*)(id, SEL))objc_msgSend)(bar, @selector(updateLiquidGlassEdgeEffect));
        }
        if ([bar respondsToSelector:@selector(refreshLiquidGlassEdgeEffect)]) {
            ((void (*)(id, SEL))objc_msgSend)(bar, @selector(refreshLiquidGlassEdgeEffect));
        }
        objc_setAssociatedObject(bar, &kSZLGChatTitleBarMaterialAppliedKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSLog(@"[WeChatLiquidGlass] chat title fallback: bar glass material applied (whole bar, not just title capsule)");
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] chat title bar-material fallback threw: %@", e);
    }
}

static void SZLGApplyChatTitleCapsuleGlass(id contentView) {
    if (!contentView) return;
    @try {
        // 所属顶栏 + 聊天页判断：contentView.navigationBar 是弱引用，
        // 拿到 WCCustomNavigationBar，再拿它的 displayedViewController。
        id bar = nil;
        if ([contentView respondsToSelector:@selector(navigationBar)]) {
            bar = ((id (*)(id, SEL))objc_msgSend)(contentView, @selector(navigationBar));
        }
        if (!bar) {
            NSLog(@"[WeChatLiquidGlass] chat title: contentView.navigationBar is nil, skipped");
            return;
        }
        // v1.0.4 修正：同上，displayedViewController 是聊天页 VC
        // （BaseMsgContentViewController），不是 MMObject 逻辑控制器。
        // v1.0.2–v1.0.3 在这里对 BaseMsgContentLogicController 做
        // isKindOfClass，永远 NO，胶囊和整条栏退路两条路全被这行拦住。
        Class chatBase = objc_getClass("BaseMsgContentViewController");
        if (!chatBase) {
            NSLog(@"[WeChatLiquidGlass] chat title: BaseMsgContentViewController class absent, skipped");
            return;
        }
        id vc = nil;
        if ([bar respondsToSelector:@selector(displayedViewController)]) {
            vc = ((id (*)(id, SEL))objc_msgSend)(bar, @selector(displayedViewController));
        }
        if (!vc) {
            NSLog(@"[WeChatLiquidGlass] chat title: displayedViewController is nil, skipped");
            return;
        }
        if (![vc isKindOfClass:chatBase]) {
            // 不是聊天页就什么都不做；只记一次类名，免得日志刷屏。
            static char kSZLGChatTitleNonChatLoggedKey;
            if (![objc_getAssociatedObject(bar, &kSZLGChatTitleNonChatLoggedKey) boolValue]) {
                objc_setAssociatedObject(bar, &kSZLGChatTitleNonChatLoggedKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                NSLog(@"[WeChatLiquidGlass] chat title: displayedViewController is %@, not a chat page, skipped", NSStringFromClass([vc class]));
            }
            return;
        }
        // v1.0.6：确认是聊天页，就先跑一次整条栏材质退路，不再让它
        // 被下面找标题入口的 early return 一起拦住——v1.0.5 之前退路
        // 只在 attach 返回 nil 或守卫触发时才跑，标题入口那一步
        // （currentContentView / titleLabel / frame / 文字）任何一个
        // 没拿到，退路也跟着一次都没跑过。
        SZLGApplyChatTitleBarMaterialFallback(bar);
        // 真标题：currentContentView 里的 hostedTitleView，没有就用 titleLabel。
        id itemView = nil;
        if ([contentView respondsToSelector:@selector(currentContentView)]) {
            itemView = ((id (*)(id, SEL))objc_msgSend)(contentView, @selector(currentContentView));
        }
        if (!itemView) {
            NSLog(@"[WeChatLiquidGlass] chat title: currentContentView is nil, capsule skipped (bar-material fallback already ran)");
            return;
        }
        id entry = nil;
        if ([itemView respondsToSelector:@selector(hostedTitleView)]) {
            entry = ((id (*)(id, SEL))objc_msgSend)(itemView, @selector(hostedTitleView));
        }
        if (!entry && [itemView respondsToSelector:@selector(titleLabel)]) {
            entry = ((id (*)(id, SEL))objc_msgSend)(itemView, @selector(titleLabel));
        }
        // push 过渡时当前这一页可能还在 transitionToContentView 里，
        // currentContentView 还是上一页的：拿不到标题就再去过渡那一页找。
        if (!entry && [contentView respondsToSelector:@selector(transitionToContentView)]) {
            id toView = ((id (*)(id, SEL))objc_msgSend)(contentView, @selector(transitionToContentView));
            if (toView && [toView respondsToSelector:@selector(hostedTitleView)]) {
                entry = ((id (*)(id, SEL))objc_msgSend)(toView, @selector(hostedTitleView));
            }
            if (!entry && toView && [toView respondsToSelector:@selector(titleLabel)]) {
                entry = ((id (*)(id, SEL))objc_msgSend)(toView, @selector(titleLabel));
            }
        }
        if (!entry) {
            NSLog(@"[WeChatLiquidGlass] chat title: no hostedTitleView/titleLabel in currentContentView, capsule skipped (bar-material fallback already ran)");
            return;
        }
        // 已贴过就不重复贴。
        if ([objc_getAssociatedObject(entry, &kSZLGChatTitleCapsuleAttachedKey) boolValue]) return;
        // 标题文字为空就不贴（标题还没来，等下一次 layout / apply）。
        if ([entry isKindOfClass:[UILabel class]]) {
            NSString *t = ((UILabel *)entry).text;
            if (!t || t.length == 0) {
                NSLog(@"[WeChatLiquidGlass] chat title: title label text empty, capsule skipped for now");
                return;
            }
        }
        // frame 还没排好就不贴（宽或高 <= 0），等下一次 layout。
        if ([entry isKindOfClass:[UIView class]]) {
            CGRect f = ((UIView *)entry).frame;
            if (f.size.width <= 0 || f.size.height <= 0) {
                NSLog(@"[WeChatLiquidGlass] chat title: title entry frame empty (%.1f x %.1f), capsule skipped for now", f.size.width, f.size.height);
                return;
            }
        }
        // 崩溃教训守卫：入口本身或往上到内容视图这一路有 UIVisualEffectView，
        // 胶囊不贴（往 UIVisualEffectView 里加玻璃层会断言，2026-12-04 崩溃），
        // 但整条栏的原生材质退路照样跑（它不插视图，只让顶栏自己刷新材质）。
        // v1.0.5 改：以前这里直接 return，胶囊和退路两条全断；现在退路还跑。
        if (SZLGViewHasVisualEffectAncestor(entry, contentView)) {
            NSLog(@"[WeChatLiquidGlass] chat title entry has UIVisualEffectView ancestor, capsule skipped, using bar-material fallback");
            SZLGApplyChatTitleBarMaterialFallback(bar);
            return;
        }
        // 首选：微信自己的胶囊玻璃底入口。
        Class uiViewCls = objc_getClass("UIView");
        id glass = nil;
        if (uiViewCls && [uiViewCls respondsToSelector:@selector(attachCapsuleGlassBackgroundToEntryView:)]) {
            glass = ((id (*)(id, SEL, id))objc_msgSend)(uiViewCls, @selector(attachCapsuleGlassBackgroundToEntryView:), entry);
        } else {
            NSLog(@"[WeChatLiquidGlass] attachCapsuleGlassBackgroundToEntryView: absent, using bar-material fallback");
        }
        if (glass) {
            objc_setAssociatedObject(entry, &kSZLGChatTitleCapsuleAttachedKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSLog(@"[WeChatLiquidGlass] chat title capsule glass attached (native attachCapsuleGlassBackgroundToEntryView:)");
            return;
        }
        // 贴不上：退路，整条顶栏拿原生玻璃材质。
        NSLog(@"[WeChatLiquidGlass] attachCapsuleGlassBackgroundToEntryView: returned nil, using bar-material fallback");
        SZLGApplyChatTitleBarMaterialFallback(bar);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] chat title capsule glass threw: %@", e);
    }
}

static void SZLGWCCustomNavBarContentView_layoutSubviews(id self, SEL _cmd) {
    if (gOrigWCCustomNavBarContentViewLayoutSubviews) {
        ((void (*)(id, SEL))gOrigWCCustomNavBarContentViewLayoutSubviews)(self, _cmd);
    }
    SZLGApplyChatTitleCapsuleGlass(self);
}

static void SZLGWCCustomNavBarContentView_applyNavigationItem(id self, SEL _cmd, id item) {
    if (gOrigWCCustomNavBarContentViewApplyNavItem) {
        ((void (*)(id, SEL, id))gOrigWCCustomNavBarContentViewApplyNavItem)(self, _cmd, item);
    }
    SZLGApplyChatTitleCapsuleGlass(self);
}

static IMP gOrigWCItemContentViewUpdateTitle = NULL;

// 微信每次重写标题文字都走这里（新建 / 换掉 titleLabel 都可能在这里发生）：
// 原实现跑完后，从 item 视图往上找到容器 contentView，再跑一次胶囊贴附，
// 新 label 也能贴上。v1.0.5 加：只靠 layoutSubviews / applyNavigationItem:
// 不够，标题文字是 updateTitleForNavigationItem: 里改的。
static void SZLGWCItemContentView_updateTitleForNavigationItem(id self, SEL _cmd, id item) {
    if (gOrigWCItemContentViewUpdateTitle) {
        ((void (*)(id, SEL, id))gOrigWCItemContentViewUpdateTitle)(self, _cmd, item);
    }
    @try {
        Class containerCls = objc_getClass("WCCustomNavigationBarContentView");
        id cur = self;
        while (cur && containerCls && ![cur isKindOfClass:containerCls]) {
            if (![cur isKindOfClass:[UIView class]]) { cur = nil; break; }
            cur = ((UIView *)cur).superview;
        }
        if (cur) SZLGApplyChatTitleCapsuleGlass(cur);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] chat title re-attach after updateTitle threw: %@", e);
    }
}


#pragma mark - 聊天页顶栏边效开关（v1.0.6 新路）
// 出处：BaseMsgContentViewController.h（-shouldShowLiquidGlassNavigationBarEdgeEffect、
// -navigationBarLiquidGlassEdgeEffectHeight、
// -navigationBarLiquidGlassEdgeEffectTintColor、bottomEdgeEffectView、
// -initCustomNavigationBar）。
// 机制：聊天页 VC 自己有个原生开关，管它顶栏的液态玻璃边效
// （MMNavigationBarEdgeEffectView）显不显。直板机上它是 NO，
// 边效视图根本不建，MMUINavigationBar 的材质方法
// （-updateLiquidGlassMaterial / -updateLiquidGlassEdgeEffect /
// -refreshLiquidGlassEdgeEffect）调了也没东西可刷——这就是 1.0.5
// 退路没跑出可见效果的最可能原因（见上面 v1.0.6 重查 (1)）。
// 做法：让这个只读 BOOL getter 返回 YES（跟门控解锁同一套路：
// 不调原实现、不传参、不碰别的）。hook 在插件启动时就装好，
// 聊天页 VC 是之后才创建的，微信自己的代码在建顶栏时读到的就是
// YES，自己把边效视图建起来、自己显示。不碰的两个方法：
// -shouldShowLiquidGlassBottomEdgeEffect（头文件里看不出它管的是
// 哪条边，目标不明，不碰）；-navigationBarLiquidGlassEdgeEffectHeight
// （只给高度，头文件给不出该是多少，编一个数就是猜，不碰）。

static BOOL SZLGBaseMsgContentVC_shouldShowLiquidGlassNavigationBarEdgeEffect(id self, SEL _cmd) {
    return YES;
}


#pragma mark - 聊天页底栏发白修复（只调微信自己的分体玻璃入口）
// 现象（2026-12-04 Suzuki 实测，聊天页截图 16:12）：底部输入栏整个发白，
//   左边语音按钮的图标和右边 + 号几乎看不见（白底白字），中间输入框
//   那条胶囊也白得发虚，只有表情按钮还看得清。修的目标：底栏不再发白，
//   语音 / + / 表情三个按钮的图标恢复能看清的对比度，输入框胶囊恢复正常。
//
// 头文件调查（8.0.81 头文件，只写查到的，不猜）：
//   - 输入栏是 MMInputToolView（MMInputToolView.h），它有一整套分体玻璃
//     （split glass）机制：_liquidGlassPillEnabled、_slotGlassContainerView、
//     _splitGlass* 状态，方法 -usesLiquidGlassInputStyle（只读，玻璃样式
//     的总开关）、-useLiquidGlassPill、-liquidGlassPillEnabled /
//     -setLiquidGlassPillEnabled:、-slotGlassContainerView、
//     -setupSplitGlassContainer、-layoutSplitGlassContainer、
//     -scheduleSplitGlassItemsUpdate、-requestSplitGlassUpdateAnimated:、
//     -applyPendingSplitGlassLayout、-layoutSplitGlassInput、
//     -syncSplitGlassGeometry、-updateLiquidGlassPillShadowPath；
//     三个按钮有公开 getter：inputModeChangeButton（语音）、
//     attachmentButton（+）、expressionButton（表情）；-layoutSubviews
//     在头文件里声明。
//   - 头文件里没有“底栏发白”这个现象对应的颜色值、没有按钮图标的
//     tint 值、也没有哪个方法负责把图标变白。根因在头文件里钉不死。
//     最合理的推断（推断，不是结论）：分体玻璃模式开了（图标按玻璃
//     模式配了浅色），但分体玻璃容器 / 布局没跑起来（slotGlassContainerView
//     没建起来、或者 split glass items 没排布），底栏就剩一块素白底，
//     浅色图标落在白底上就是白底白字；表情按钮的图标本身是深色描边，
//     所以还看得清。真机上是不是这个原因，要看下面“仍需真机验证”。
//
// v1.0.2 诊断（2026-12-04 Suzuki 实测：装了 1.0.1，底栏还是整条发白，
//   跟修之前一模一样——1.0.1 的底栏修复在真机上也没生效）：
//   (1) 【最可能】1.0.1 的代码只在 usesLiquidGlassInputStyle 返回 YES
//       时才跑——如果这页输入栏这个开关本身就是 NO，整段逻辑一次
//       都没跑过，连下面的 tint 兜底也被挡在 early return 后面，
//       一起没跑。证据：usesLiquidGlassInputStyle 是只读属性
//       （MMInputToolView.h:290，方法 -usesLiquidGlassInputStyle），
//       头文件里没有 setter、也没有谁置它的线索；它算的是什么
//       （场景 _scene？Duo 布局 isDuoFoldedLayout？还是别的灰度）
//       头文件定不了。它跟门控总开关不是同一个东西——门控开了
//       （底栏变玻璃了），它照样可以是 NO。如果它是 NO，1.0.1 的
//       修复就是一个完整的空操作，跟截图“跟修之前一模一样”完全吻合。
//   (2) 【第二】就算开关是 YES，1.0.1 也只调了 scheduleSplitGlassItemsUpdate
//       （只是一个调度、只置一个 flag），没跑真正干活的那串方法。
//       证据在 MMInputToolView.h：真正的流水线是
//       requestSplitGlassUpdateAnimated: → applyPendingSplitGlassLayout
//       → hostSplitGlassBodyContentsIfNeeded → layoutSplitGlassContainer
//       → layoutSplitGlassInput → syncSplitGlassGeometry
//       → updateLiquidGlassPillShadowPath，
//       1.0.1 一个都没调。只调度不执行，玻璃布局可能永远不落下来。
//       （流水线里本来还有 applySplitGlassButtonLayout:，2026-12-04
//       崩溃后已删——它要的是布局快照不是按钮，见下面删除点注释。）
//   (3) 【第三】tint 兜底没命中。两条原因叠加：(a) 它被 (1) 的 early
//       return 挡住了，可能一次都没跑过；(b) 就算跑了，图标发白也
//       未必走 UIButton.tintColor——图标可能是白色模板图，tint 在
//       按钮的 imageView 上，或者图标图片本身就是白的。头文件里
//       三个按钮没有任何设图 / 设 tint 的属性（设图在 .m 里），
//       定不了。表情按钮图标本身是深色描边所以还看得清，跟这条吻合。
//   (4) 【不太可能】hook 没装上、或这页输入栏不是 MMInputToolView。
//       MMInputToolView 在微信主二进制里，ObjC 类启动时就注册，
//       constructor 时 objc_getClass 就能找到它；聊天输入栏就是这个
//       类，头文件里没有别的聊天输入栏类；子类也会继承被 hook 的
//       layoutSubviews（除非子类重写了还不调 super，头文件里没证据）。
// v1.0.2 原生入口（只用微信自己的，不新建玻璃层、不贴遮罩、不改按钮图片）：
//   1. 对比度兜底不再被 (1) 的开关挡住：每次 layout 都做，三个按钮
//      的 tintColor 和 imageView.tintColor——近白（白分量 > 0.85）
//      才改成系统 labelColor（随浅色 / 深色模式自适应，不写死 RGB）。
//      按钮图片本身不动。
//   2. 分体玻璃流水线完整跑一遍（每个输入栏只跑一次，关联对象记一次；
//      每步都先 respondsToSelector、包在 @try/@catch 里）：
//      liquidGlassPillEnabled 置 YES（微信自己的属性，有 setter）→
//      slotGlassContainerView 为空就调 setupSplitGlassContainer →
//      requestSplitGlassUpdateAnimated:NO + scheduleSplitGlassItemsUpdate →
//      applyPendingSplitGlassLayout → hostSplitGlassBodyContentsIfNeeded →
//      layoutSplitGlassContainer → layoutSplitGlassInput →
//      syncSplitGlassGeometry → updateLiquidGlassPillShadowPath。
//      （applySplitGlassButtonLayout: 已删，2026-12-04 崩溃：
//      它要布局快照不是按钮，见下面删除点注释。）
//      之后每次 layout，只要微信自己的 splitGlassUpdateScheduled
//      还是 YES，就再跑 applyPendingSplitGlassLayout + layoutSplitGlassInput
//      保持同步。跑流水线时用关联标记防重入（layout 方法里再触发布局
//      也不会递归）。
//      注意：流水线不再以 usesLiquidGlassInputStyle 为条件——这个开关
//      是只读的、算什么头文件定不了，等它变 YES 再动手就是 1.0.1
//      的死路；直接跑微信自己的流水线方法，不行它们自己就是空操作，
//      不会崩。
//   3. 假底：只有当玻璃容器已经在了、而且 body 槽里已经托管了内容
//      （bodySlotContentView 非空，文字已经进了玻璃）时，才把
//      fakeTextBackgroundView（微信自己的假文字底，素白）藏起来
//      （hidden = YES，微信已有的属性）。两个条件缺一个都不藏——
//      玻璃没活、文字没进去时藏了它，输入框就剩一个透明洞。
// 原生入口（只用微信自己的，不新建玻璃层、不贴遮罩、不改按钮图片）：
//   1. hook MMInputToolView -layoutSubviews，跑完原实现后，只在
//      usesLiquidGlassInputStyle 返回 YES 时：
//      a. liquidGlassPillEnabled 是 NO 就置 YES（微信自己的开关）；
//      b. slotGlassContainerView 是 nil 就调 setupSplitGlassContainer
//         （微信自己的建容器方法）；
//      c. 调 scheduleSplitGlassItemsUpdate（微信自己的排布入口），
//         让微信自己的分体玻璃布局跑起来——按钮回到玻璃槽、
//         图标和输入框胶囊按微信自己的玻璃样式重排。
//      a/b/c 只对同一个输入栏做一次（关联对象记一次，免得每次 layout
//      都重复排布）；之后每次 layout 只做下面第 2 步的对比度检查。
//   2. 兜底（只改微信已有的属性）：三个按钮的 tintColor——只有当它
//      是近白（白分量 > 0.85）时才改成系统 labelColor（随浅色 / 深色
//      模式自适应，不写死 RGB）；不是近白就不动。按钮图片本身不动，
//      图片不是模板图的话 tintColor 本来就没用，改了也无害。
//      注意：如果图标发白的原因不是 tint（比如图标图片本身就是白色
//      的高亮图），这个兜底改了也没用，真机验证时要看。
// 守卫：只在启动门控通过后装；类 / 方法不在就记日志、不做事、不崩；
//   全部包在 @try/@catch 里。不要动门控解锁和灰色点按。
static IMP gOrigMMInputToolViewLayoutSubviews = NULL;
static char kSZLGInputGlassDrivingKey; // 跑流水线时防重入的标记

// 颜色是不是近白（白分量 > 0.85）。getWhite 拿不到就按 RGB 分量算亮度。
static BOOL SZLGColorIsNearWhite(UIColor *c) {
    if (!c) return NO;
    CGFloat w = 0, a = 0;
    if ([c getWhite:&w alpha:&a]) return w > 0.85;
    CGColorRef cg = c.CGColor;
    if (!cg) return NO;
    size_t n = CGColorGetNumberOfComponents(cg);
    const CGFloat *comp = CGColorGetComponents(cg);
    if (!comp || n < 3) return NO;
    CGFloat lum = 0.299 * comp[0] + 0.587 * comp[1] + 0.114 * comp[2];
    return lum > 0.85;
}

// 只改一个按钮：按钮自身的 tintColor 和 imageView.tintColor，
// 近白才改成系统 labelColor，否则不动。v1.0.2 加 imageView 那一路：
// 图标发白未必走 UIButton.tintColor，模板图的 tint 也可能挂在
// imageView 上；图片本身不动（图片不是模板图的话 tint 本来就没用）。
static void SZLGFixInputButtonTintIfNearWhite(id button) {
    if (!button || ![button isKindOfClass:[UIButton class]]) return;
    @try {
        UIButton *b = (UIButton *)button;
        UIColor *tint = b.tintColor;
        if (SZLGColorIsNearWhite(tint)) {
            [b setTintColor:[UIColor labelColor]];
        }
        UIImageView *iv = b.imageView;
        if (iv) {
            UIColor *ivTint = iv.tintColor;
            if (SZLGColorIsNearWhite(ivTint)) {
                [iv setTintColor:[UIColor labelColor]];
            }
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input button tint fix threw: %@", e);
    }
}

// 调一个无参方法：先看它在不在，再调，包在 @try 里。流水线里每一步都用它。
static void SZLGCallVoidMethodIfResponds(id obj, SEL sel, const char *step) {
    if (!obj || !sel) return;
    @try {
        if ([obj respondsToSelector:sel]) {
            ((void (*)(id, SEL))objc_msgSend)(obj, sel);
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar pipeline step %s threw: %@", step, e);
    }
}

// v1.0.5：每次 layout 都按状态来，不再“每个输入栏只跑一次”——
//   2026-12-04 16:46 截图（456人群聊）底栏又发白了，但 16:38 截图
//   （1:1 Tina，v1.0.3）同一个底栏图标是深色、看得清的：同一个修法
//   有时生效有时不生效，是时序 / 重刷问题，不是“一次都没跑过”。
//   诊断排序（头文件证据）：
//   (1) 【最可能】微信自己的分体玻璃布局在我们的 tint 修复之后
//       又把按钮刷回浅色。applyPendingSplitGlassLayout /
//       layoutSplitGlassInput（微信自己在键盘升降、切输入模式、
//       换聊天、发消息时调）内部落布局快照、按玻璃样式重排按钮，
//       浅色是玻璃模式的配色；我们的 tint 只在 layoutSubviews 里
//       跑一次，微信后刷的那一下没人再改回来。v1.0.2 把 tint 放
//       流水线前面，等于先改色、再让微信重刷盖掉。
//   (2) 【可能】once 标记：输入栏在切聊天 / 键盘升降 / 语音↔键盘
//       切换时被微信重排、重建槽位（setInputMode:animated:、
//       updateSplitGlassSendContentAnimated:、stacked 布局
//       refreshStackedLayoutIfNeeded / updateSplitGlassTextInsetsForStacked:），
//       流水线一次跑完就再也不补；群聊里还有未办事项栏
//       （WCGroupUndoneActionBar）和 stacked 布局
//       （splitGlassStackedLayoutActive），1:1 聊天没有——这就解释了
//       为什么 Tina 那页好了、456人群聊那页还是白的。
//   (3) 【可能】假底只藏一次：fakeTextBackgroundView 只在 once
//       分支里、且 bodySlotContentView 非空时才藏；stacked 布局下
//       body 槽可能还没托管内容、或微信把它重新显示出来，白底就回来了。
//   (4) 【不太可能单独成立】usesLiquidGlassInputStyle 按聊天 / 场景
//       翻转（只读，算什么头文件定不了）：它要是 NO，微信自己的
//       流水线方法可能是空操作；但 tint 兜底不依赖它，图标白成这样
//       单靠它解释不了——得跟 (1) 叠加才说得通。
//   修法（原生优先）：
//   a. 顺序倒过来——流水线先跑，tint 最后改（微信重刷盖不掉我们）；
//   b. 流水线按状态重跑，不再 once：容器没了、pill 开关掉了、
//      微信自己还挂着待更新、或假底又露出来了，就再跑一遍；
//      平稳时（容器在、pill 开着、假底藏着、没待更新）不跑，只改 tint；
//   c. 假底每 layout 都检查，容器在 + body 已托管就藏，不只藏一次；
//   d. 微信重排按钮的那几个入口（layoutSplitGlassInput、
//      applyPendingSplitGlassLayout、updateSplitGlassSendContentAnimated:）
//      后面都跟一次 tint + 假底刷新；切输入模式（setInputMode:animated:）
//      和进出窗口（didMoveToWindow）后面跑完整修复；
//   e. tint 多管一个按钮：sendButton（有字才出现，头文件里有
//      sendButton 属性，它的 tint 也会被玻璃样式刷白）。
//   守卫跟以前一样：防重入标记（流水线里再调 layout 方法也不会递归）；
//   每步 respondsToSelector + @try/@catch；applySplitGlassButtonLayout:
//   还是不调（2026-12-04 崩溃，见下面删除点注释）。
static void SZLGRefreshInputBarTintAndFakeBg(id toolView) {
    // tint：三个按钮 + sendButton，近白才改回系统 labelColor。
    @try {
        id buttons[4] = { nil, nil, nil, nil };
        if ([toolView respondsToSelector:@selector(inputModeChangeButton)]) {
            buttons[0] = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(inputModeChangeButton));
        }
        if ([toolView respondsToSelector:@selector(attachmentButton)]) {
            buttons[1] = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(attachmentButton));
        }
        if ([toolView respondsToSelector:@selector(expressionButton)]) {
            buttons[2] = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(expressionButton));
        }
        if ([toolView respondsToSelector:@selector(sendButton)]) {
            buttons[3] = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(sendButton));
        }
        for (int i = 0; i < 4; i++) {
            SZLGFixInputButtonTintIfNearWhite(buttons[i]);
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input button tint fix threw: %@", e);
    }
    // 假底：每 layout 都检查，玻璃容器在 + body 已托管就藏起来。
    @try {
        id liveContainer = nil;
        if ([toolView respondsToSelector:@selector(slotGlassContainerView)]) {
            liveContainer = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(slotGlassContainerView));
        }
        id bodySlot = nil;
        if ([toolView respondsToSelector:@selector(bodySlotContentView)]) {
            bodySlot = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(bodySlotContentView));
        }
        if (liveContainer && bodySlot && [toolView respondsToSelector:@selector(fakeTextBackgroundView)]) {
            id fakeBg = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(fakeTextBackgroundView));
            if ([fakeBg isKindOfClass:[UIView class]] && !((UIView *)fakeBg).hidden) {
                ((UIView *)fakeBg).hidden = YES;
            }
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar fake background hide threw: %@", e);
    }
}

static void SZLGApplyInputBarGlassFix(id toolView) {
    // 重入时（流水线里又调了 layout 方法）只做 tint + 假底刷新，不重跑流水线。
    if ([objc_getAssociatedObject(toolView, &kSZLGInputGlassDrivingKey) boolValue]) {
        SZLGRefreshInputBarTintAndFakeBg(toolView);
        return;
    }
    @try {
        objc_setAssociatedObject(toolView, &kSZLGInputGlassDrivingKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        // 按状态判断要不要重跑流水线（v1.0.5，不再 once）：
        // 容器没了、pill 开关掉了、微信还挂着待更新、假底又露出来了 → 重跑；
        // 平稳时不跑，只做最后的 tint + 假底刷新。
        BOOL needsDrive = NO;
        id container = nil;
        if ([toolView respondsToSelector:@selector(slotGlassContainerView)]) {
            container = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(slotGlassContainerView));
        }
        if (!container) {
            needsDrive = YES;
        } else {
            if ([toolView respondsToSelector:@selector(liquidGlassPillEnabled)]) {
                BOOL pill = ((BOOL (*)(id, SEL))objc_msgSend)(toolView, @selector(liquidGlassPillEnabled));
                if (!pill) needsDrive = YES;
            }
            if ([toolView respondsToSelector:@selector(splitGlassUpdateScheduled)]) {
                BOOL pending = ((BOOL (*)(id, SEL))objc_msgSend)(toolView, @selector(splitGlassUpdateScheduled));
                if (pending) needsDrive = YES;
            }
            if ([toolView respondsToSelector:@selector(fakeTextBackgroundView)] &&
                [toolView respondsToSelector:@selector(bodySlotContentView)]) {
                id fakeBg = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(fakeTextBackgroundView));
                id bodySlot = ((id (*)(id, SEL))objc_msgSend)(toolView, @selector(bodySlotContentView));
                if (bodySlot && [fakeBg isKindOfClass:[UIView class]] && !((UIView *)fakeBg).hidden) {
                    needsDrive = YES;
                }
            }
        }
        if (needsDrive) {
            // a. 微信自己的 pill 开关（有 setter 的属性）置 YES。
            if ([toolView respondsToSelector:@selector(liquidGlassPillEnabled)] &&
                [toolView respondsToSelector:@selector(setLiquidGlassPillEnabled:)]) {
                BOOL pill = ((BOOL (*)(id, SEL))objc_msgSend)(toolView, @selector(liquidGlassPillEnabled));
                if (!pill) {
                    ((void (*)(id, SEL, BOOL))objc_msgSend)(toolView, @selector(setLiquidGlassPillEnabled:), YES);
                }
            }
            // b. 玻璃容器没有就让微信自己建（container 是上面状态判断里读到的）。
            if (!container) {
                SZLGCallVoidMethodIfResponds(toolView, @selector(setupSplitGlassContainer), "setupSplitGlassContainer");
            }
            // c. 请求一次更新（带动画意图 NO）+ 调度一次。
            if ([toolView respondsToSelector:@selector(requestSplitGlassUpdateAnimated:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(toolView, @selector(requestSplitGlassUpdateAnimated:), NO);
            }
            SZLGCallVoidMethodIfResponds(toolView, @selector(scheduleSplitGlassItemsUpdate), "scheduleSplitGlassItemsUpdate");
            // d. 真正干活的流水线：落布局快照 → 把 body 内容托管进玻璃 →
            //    排容器 → 排输入栏 → 同步几何 → 更新阴影路径。
            SZLGCallVoidMethodIfResponds(toolView, @selector(applyPendingSplitGlassLayout), "applyPendingSplitGlassLayout");
            SZLGCallVoidMethodIfResponds(toolView, @selector(hostSplitGlassBodyContentsIfNeeded), "hostSplitGlassBodyContentsIfNeeded");
            SZLGCallVoidMethodIfResponds(toolView, @selector(layoutSplitGlassContainer), "layoutSplitGlassContainer");
            SZLGCallVoidMethodIfResponds(toolView, @selector(layoutSplitGlassInput), "layoutSplitGlassInput");
            // 【已删】applySplitGlassButtonLayout: 循环（2026-12-04 崩溃，见下）：
            //   v1.0.2 里这里有个 for 循环，给三个按钮（inputModeChangeButton /
            //   attachmentButton / expressionButton，UIButton）各调一次
            //   -[MMInputToolView applySplitGlassButtonLayout:btns[i]]。
            //   崩溃：2026-12-04 16:31:55，Suzuki 的 iPhone 17 Pro Max
            //   （iPhone18,2，iOS 27.0.1）上微信 8.0.81（8.0.81.35），
            //   启动后 4 秒，主线程 EXC_CRASH / SIGABRT，.ips incident
            //   F001482F-C04C-4E2A-BE87-AD108067E8B7。
            //   异常：NSInvalidArgumentException，
            //   -[%s buttons]: unrecognized selector sent to instance。
            //   dSYM 符号化：dylib 偏移 0x9198 = 本文件第 1156 行，正是
            //   那个 for 循环，发生在 _UINavigationParallaxTransition
            //   （导航 push/pop 过渡）里的 layoutSublayers / layoutBelowIfNeeded。
            //   参数错了：applySplitGlassButtonLayout: 的参数不是按钮。
            //   头文件证明：MMInputGlassLayoutSnapshot.h 有
            //   @property (copy, nonatomic) NSArray *buttons——这个方法
            //   要的是一个布局快照（MMInputGlassLayoutSnapshot），实现里
            //   给参数发 buttons 消息；我们传了个 UIButton，UIButton 没
            //   有 buttons 方法 → doesNotRecognizeSelector → 异常 → abort。
            //   @try/@catch 为什么没救回来：调用包在 @try/@catch 里还是崩了。
            //   异常以 C++ 异常的形式穿过 UIKit / C++ 布局帧传播
            //   （栈：__cxa_throw → failed_throw → std::__terminate →
            //   _objc_terminate → abort），根本没被 catch 到。教训：
            //   给微信私有方法传错类型参数时，@try/@catch 兜不住——唯一
            //   安全的修法是不调这个错调用，不是在外面再包一层 @try。
            //   不改成传快照：传 pendingSplitGlassLayout /
            //   appliedSplitGlassLayout 是从头文件推断的，类型没被证明过，
            //   猜错了还是同一个崩法。剩下的流水线（applyPendingSplitGlassLayout、
            //   hostSplitGlassBodyContentsIfNeeded、layoutSplitGlassContainer、
            //   layoutSplitGlassInput、syncSplitGlassGeometry、
            //   updateLiquidGlassPillShadowPath）已经在内部用快照排按钮布局，
            //   不需要这一步。
            SZLGCallVoidMethodIfResponds(toolView, @selector(syncSplitGlassGeometry), "syncSplitGlassGeometry");
            SZLGCallVoidMethodIfResponds(toolView, @selector(updateLiquidGlassPillShadowPath), "updateLiquidGlassPillShadowPath");
            NSLog(@"[WeChatLiquidGlass] input bar split-glass pipeline driven (state-driven re-drive)");
        }
        // 假底不在流水线里单独藏了——函数最后的刷新每 layout 都检查
        // （容器在 + body 已托管就藏），不只藏一次。
        objc_setAssociatedObject(toolView, &kSZLGInputGlassDrivingKey, @(NO), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar split-glass fix threw: %@", e);
        objc_setAssociatedObject(toolView, &kSZLGInputGlassDrivingKey, @(NO), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    // tint 最后改：流水线（微信自己的重排）可能刚把按钮刷回浅色。
    SZLGRefreshInputBarTintAndFakeBg(toolView);
}

static IMP gOrigMMInputToolViewLayoutSplitGlassInput = NULL;
static IMP gOrigMMInputToolViewApplyPendingSplitGlassLayout = NULL;
static IMP gOrigMMInputToolViewUpdateSplitGlassSendContent = NULL;
static IMP gOrigMMInputToolViewSetInputMode = NULL;
static IMP gOrigMMInputToolViewDidMoveToWindow = NULL;
static IMP gOrigMMInputToolViewApplySplitGlassButtonLayout = NULL;

// 微信重排按钮的那几个入口后面，跟一次 tint + 假底刷新（v1.0.5）：
// 它们内部落布局快照、按玻璃样式重排按钮，会把我们的 tint 盖回浅色。
static void SZLGMMInputToolView_layoutSplitGlassInput(id self, SEL _cmd) {
    if (gOrigMMInputToolViewLayoutSplitGlassInput) {
        ((void (*)(id, SEL))gOrigMMInputToolViewLayoutSplitGlassInput)(self, _cmd);
    }
    @try {
        SZLGRefreshInputBarTintAndFakeBg(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar refresh after layoutSplitGlassInput threw: %@", e);
    }
}

static void SZLGMMInputToolView_applyPendingSplitGlassLayout(id self, SEL _cmd) {
    if (gOrigMMInputToolViewApplyPendingSplitGlassLayout) {
        ((void (*)(id, SEL))gOrigMMInputToolViewApplyPendingSplitGlassLayout)(self, _cmd);
    }
    @try {
        SZLGRefreshInputBarTintAndFakeBg(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar refresh after applyPendingSplitGlassLayout threw: %@", e);
    }
}

static void SZLGMMInputToolView_updateSplitGlassSendContent(id self, SEL _cmd, BOOL animated) {
    if (gOrigMMInputToolViewUpdateSplitGlassSendContent) {
        ((void (*)(id, SEL, BOOL))gOrigMMInputToolViewUpdateSplitGlassSendContent)(self, _cmd, animated);
    }
    @try {
        SZLGRefreshInputBarTintAndFakeBg(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar refresh after updateSplitGlassSendContent threw: %@", e);
    }
}

// v1.0.7 加：微信自己排按钮的那一步（-applySplitGlassButtonLayout:）
//   后面也跟一次改色。注意跟 2026-12-04 崩溃的区别——那次是插件自己
//   调它，还传错了参数（UIButton，不是布局快照）；这里是 hook 它，
//   只在微信自己调它（传的一定是真的 MMInputGlassLayoutSnapshot）
//   之后跑一次改色，我们自己一个字都没调它。原实现照跑（参数原样
//   转发），崩溃那条路碰不到。1.0.6 单聊也白回来（2026-12-04 17:26
//   小七截图）最可能就是这一步：按钮的浅色就是这一步落快照时刷的，
//   之前没挂它，改色只在 layoutSubviews 里做，被这一步盖掉之后
//   再也没人改回来。
static void SZLGMMInputToolView_applySplitGlassButtonLayout(id self, SEL _cmd, id snapshot) {
    if (gOrigMMInputToolViewApplySplitGlassButtonLayout) {
        ((void (*)(id, SEL, id))gOrigMMInputToolViewApplySplitGlassButtonLayout)(self, _cmd, snapshot);
    }
    @try {
        SZLGRefreshInputBarTintAndFakeBg(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar refresh after applySplitGlassButtonLayout threw: %@", e);
    }
}

// 切输入模式（语音↔键盘）后面跑完整修复：按钮会重建 / 重排，流水线要按新状态重跑。
static void SZLGMMInputToolView_setInputMode(id self, SEL _cmd, unsigned long long mode, BOOL animated) {
    if (gOrigMMInputToolViewSetInputMode) {
        ((void (*)(id, SEL, unsigned long long, BOOL))gOrigMMInputToolViewSetInputMode)(self, _cmd, mode, animated);
    }
    @try {
        SZLGApplyInputBarGlassFix(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar fix after setInputMode threw: %@", e);
    }
}

// 进出窗口（切聊天、进出页面）后面跑完整修复：新聊天的新状态要重新按状态跑一遍。
static void SZLGMMInputToolView_didMoveToWindow(id self, SEL _cmd) {
    if (gOrigMMInputToolViewDidMoveToWindow) {
        ((void (*)(id, SEL))gOrigMMInputToolViewDidMoveToWindow)(self, _cmd);
    }
    @try {
        SZLGApplyInputBarGlassFix(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar fix after didMoveToWindow threw: %@", e);
    }
}

static void SZLGMMInputToolView_layoutSubviews(id self, SEL _cmd) {
    if (gOrigMMInputToolViewLayoutSubviews) {
        ((void (*)(id, SEL))gOrigMMInputToolViewLayoutSubviews)(self, _cmd);
    }
    @try {
        SZLGApplyInputBarGlassFix(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] input bar glass fix threw: %@", e);
    }
}


#pragma mark - 主页搜索栏玻璃（只调微信自己的主 Tab 搜索栏玻璃入口）
// 出处：WCSearchBar.h（-applyLiquidGlassRedesignMainTabStyle、
// +liquidGlassRedesignMainTabHeight、-searchBoxGlassContainerIfNeeded、
// -updateSearchBoxGlassBackdropLayout、-setSearchBoxGlassBackdropProgress:、
// searchBoxGlassContainer / searchBoxGlassBackdropActive 属性；
// WCSearchBoxGlassBackgroundView.h：玻璃底容器，内有 UIVisualEffectView
// *_materialView——那是微信自己的玻璃视图，本插件不创建它）。
// 背景（2026-12-04 Suzuki 问）：主页搜索栏有没有原生接口——有，就是
// 上面这套；方法名里就写着 MainTab。门控开了之后微信自己的代码在它
// 决定调的时候自己调，本插件现在主动调一次，等于替它把这一步接上。
// 做法（v1.0.4，1.0.2 的做法在真机上没起作用，见下面诊断）：
//   hook WCSearchBar -layoutSubviews（头文件里声明的方法），跑完原实现后
//   按状态做，不再“只做一次”：
//   a. 先把搜索栏自己的两个 Duo 样式开关置 YES
//      （duoCardCapsuleStyleEnabled / duoUnifiedBoxEnabled，都有 setter），
//      再调 -applyLiquidGlassRedesignMainTabStyle（微信自己的主 Tab
//      搜索栏玻璃入口），调完再调 -updateDuoUnifiedBoxLayout；
//   b. 玻璃底容器没有就调 -searchBoxGlassContainerIfNeeded
//      （微信自己建玻璃底容器），再把底衬进度推到 1.0
//      （-setSearchBoxGlassBackdropProgress:）、容器设可见
//      （-setGlassVisible: YES）加淡入 1.0（-setGlassFadeProgress:），
//      最后调 -updateSearchBoxGlassBackdropLayout 排布；
//   c. searchBoxGlassBackdropActive 已是 YES → 玻璃已生效，只做几何同步；
//   d. 正在输入（textField 是 firstResponder）时不重调样式，只等下一次
//      layout——别在编辑中途跟微信自己的激活样式打架。
// 诊断（2026-12-04 Suzuki 实测，装了 1.0.3，主页截图 16:38：搜索栏
//   还是原来那个灰色 pill，一点没变）：
//   (1) 主页搜索栏到底是不是 WCSearchBar——是。头文件已证实：
//       NewMainFrameViewController.h 里主页 VC 直接持有
//       WCSearchBar *_searchBar（属性 searchBar）。WAMainFrameTaskBarSearchBar
//       是另一套东西（mini program 任务栏那边的搜索栏，
//       -applyLiquidGlassCapsuleStyle 是它的入口），不是主页这个。
//       所以 1.0.2 的 hook 类没找错，问题在下面两条。
//   (2) 样式会被微信自己刷回去：WCSearchBar 有 -setUnactiveStyle /
//       -restore，主页 VC 还有 -updateMainFrameSearchAppearance /
//       -applyContactListSearchBarStyle。1.0.2 只调一次入口，微信后刷
//       的那一下就把玻璃样式盖回灰色 pill，而且 once 标记让我们再也
//       不补调。v1.0.4 改成玻璃底没生效就每次 layout 都重调。
//   (3) 玻璃底建出来也可能是隐形的：1.0.2 一个可见度开关都没调
//       （-setGlassVisible: / -setGlassFadeProgress: /
//       -setSearchBoxGlassBackdropProgress:），容器建了、进度停在 0，
//       栏还是灰的。v1.0.4 三个全推满。
//   仍未钉死：apply…MainTabStyle 内部到底先读哪个开关、Duo 两个开关
//   是不是它要的全部前置条件、滚动 / 聚焦时玻璃稳不稳，都得真机验证；
//   如果主页栏还是灰的，下一步就得拿解密后的 8.0.81 二进制反编译
//   applyLiquidGlassRedesignMainTabStyle，看它内部到底检查了什么。
// v1.0.5 重查（2026-12-04 Suzuki 实测：装了 1.0.4、重启过微信，
//   主页搜索栏还是原来那条灰胶囊——1.0.4 的修法没生效）：
//   (1) 【最可能】安装时机：跟标题同一条——hook 只在启动 + 3 秒后重试
//       一次时装，WCSearchBar 所在的类如果那时还没加载就永远没装上；
//       v1.0.5 改成每 2 秒重试一次没装上的、直到装上或 120 秒。
//   (2) 【可能】样式是被 setUnactiveStyle / restore /
//       updateMainFrameSearchAppearance 刷回去的，而且刷的那一下不一定
//       再走 layoutSubviews——只靠 layout 里重调追不上；v1.0.5 把这几个
//       刷回样式的入口都挂了，原实现跑完再跟一次玻璃重调（防重入标记防递归）。
//   (3) 【可能】容器建出来但材质没建起来：WCSearchBoxGlassBackgroundView
//       的 materialView / materialEffect 可能要调
//       -updateWithCornerRadius:cornerCurve: 才建出来，1.0.4 没调过；
//       v1.0.5 在容器建好后调它（半径取容器高度一半，cornerCurve 传 nil
//       用默认曲线——[猜]，头文件只给了 id 类型，没给值）。
//   (4) 类没找错：主页 VC（NewMainFrameViewController）直接持有
//       WCSearchBar *_searchBar（头文件已证实），hook 类是对的。
//   仍未钉死：apply…MainTabStyle 在直板机上是不是内部直接 no-op
//   （读 Duo 折叠状态、服务端灰度、还是别的开关），头文件定不了；
//   如果 1.0.5 还是灰的，下一步就得拿解密后的 8.0.81 二进制反编译
//   applyLiquidGlassRedesignMainTabStyle，看它内部到底检查了什么——
//   不要再猜一个开关上去。
// 作用域（v1.0.6 修正：以前说“区分不出来”是错的）：
//   WCSearchBar 的 presentingViewController 在搜索页实例上就是
//   WCSearchViewController 本身（WCSearchBar.h），主 Tab 那个实例
//   没有它——这就是区分点。玻璃那步（入口 + 容器 + 可见度）对全部
//   WCSearchBar 实例都做；Duo 盒子高度那步（duoUnifiedBoxEnabled +
//   updateDuoUnifiedBoxLayout）只对主 Tab 实例做，搜索页实例不做
//   （会改搜索框高度、把搜索页返回按钮的中心线错开，见下面
//   “搜索页返回对齐”一节）。别的搜索栏类（WCFinderCommonSearchBar、
//   FavSearchBar 等）一个都不碰——它们不是 WCSearchBar，hook 不到。
// 不碰的：MMUISearchBar（8.0.81 头文件里仍在，是老搜索栏类，不是主 Tab
//   那个，不当 fallback）；不新建玻璃层、不插视图、不用 UIBlurEffect。
static IMP gOrigWCSearchBarLayoutSubviews = NULL;
static char kSZLGMainTabSearchGlassAppliedKey;

static void SZLGApplyMainTabSearchGlassInner(id searchBar) {
    // v1.0.4：1.0.2 的做法（每个搜索栏只调一次 apply…MainTabStyle）
    // 在真机上等于没起作用（2026-12-04 16:38 主页截图：搜索栏还是原来
    // 那个灰色 pill）。头文件能钉死的三个死路，一起修：
    //   (a) 样式会被微信自己刷回去：WCSearchBar 有 -setUnactiveStyle /
    //       -restore，闲置的搜索栏就是“未激活样式”（灰色 pill）；
    //       主页 VC（NewMainFrameViewController）还有
    //       -updateMainFrameSearchAppearance / -applyContactListSearchBarStyle，
    //       会在出现 / 搜索结束时重刷搜索栏样式。我们只调一次的话，
    //       微信后刷的那一下就把玻璃样式盖掉了，而且 once 标记让我们
    //       再也不补调。所以改成按状态重调：玻璃底没生效就每次 layout
    //       都重调，生效了才只做几何同步。
    //   (b) 玻璃底建出来也可能是隐形的：WCSearchBoxGlassBackgroundView
    //       有 -setGlassVisible: / -setGlassFadeProgress:，WCSearchBar
    //       有 -setSearchBoxGlassBackdropProgress: / _searchBoxGlassProgressValue。
    //       1.0.2 一个都没调——容器建了、进度停在 0、玻璃没显示，栏还是灰的。
    //       v1.0.4 调完入口就把这三个微信自己的可见度开关都推满（进度 1.0、
    //       可见 YES、淡入 1.0）。这是微信自己的 setter，不是我们算的数。
    //   (c) Duo 样式开关可能把入口挡住：WCSearchBar 头文件里玻璃相关的
    //       两个样式开关就叫 duoCardCapsuleStyleEnabled /
    //       duoUnifiedBoxEnabled（都有 setter），apply…MainTabStyle 很可能
    //       先读它们——直板机上它们默认是 NO。v1.0.4 先把这两个搜索栏自己
    //       的属性置 YES 再调入口（跟输入栏的 liquidGlassPillEnabled = YES
    //       一个做法：置的是目标视图自己的样式属性，不碰 DeviceInfo
    //       +isiPhoneDuo、不伪造机型）。调完再调 -updateDuoUnifiedBoxLayout
    //       让微信自己排一次统一样式盒子。
    //   搜着的时候不重调样式：textField 正在输入（firstResponder）就只做
    //   几何同步，别在编辑中途跟微信自己的激活样式打架。
    // v1.0.6：搜索页实例和主 Tab 实例分开——WCSearchBar 的
    // presentingViewController 在搜索页实例上就是 WCSearchViewController
    // 本身（WCSearchBar.h：WCSearchViewController *_presentingViewController），
    // 主 Tab 那个实例没有它。以前的注释说“只限主 Tab 在头文件里区分
    // 不出来”是错的：这个属性就是区分点。
    // 为什么要分：Duo 统一样式盒子会改搜索框的高度
    // （duoUnifiedBoxHeightConstraint，WCSearchBar.h），搜索页 VC
    // （WCSearchViewController）是按原来那套顶栏行高排返回按钮的
    // （backIconView，layoutDuoCardNavigationItems /
    // duoApplyTopRowLeftSlotIfNeeded / duoTopNavRowHeight），搜索框
    // 一变高、返回按钮不动，两边的中心线就错开了——Suzuki
    // 2026-12-04 17:05 截图（1.0.5）就是它。主 Tab 实例照旧；
    // 搜索页实例只做玻璃（入口 + 容器 + 可见度），不动 Duo 盒子高度。
    BOOL isSearchPageBar = NO;
    if ([searchBar respondsToSelector:@selector(presentingViewController)]) {
        id pvc = ((id (*)(id, SEL))objc_msgSend)(searchBar, @selector(presentingViewController));
        Class searchVCCLs = objc_getClass("WCSearchViewController");
        if (pvc && searchVCCLs && [pvc isKindOfClass:searchVCCLs]) isSearchPageBar = YES;
    }
    @try {
        if ([searchBar respondsToSelector:@selector(setDuoCardCapsuleStyleEnabled:)]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(searchBar, @selector(setDuoCardCapsuleStyleEnabled:), YES);
        }
        if (!isSearchPageBar && [searchBar respondsToSelector:@selector(setDuoUnifiedBoxEnabled:)]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(searchBar, @selector(setDuoUnifiedBoxEnabled:), YES);
        }
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search duo flags threw: %@", e);
    }
    // 玻璃底容器在不在（微信自己的 searchBoxGlassContainer 属性）
    id container = nil;
    if ([searchBar respondsToSelector:@selector(searchBoxGlassContainer)]) {
        container = ((id (*)(id, SEL))objc_msgSend)(searchBar, @selector(searchBoxGlassContainer));
    }
    // 玻璃底已生效（微信自己的 searchBoxGlassBackdropActive 属性）→
    // 只做几何同步，不重复调入口
    BOOL backdropActive = NO;
    if ([searchBar respondsToSelector:@selector(searchBoxGlassBackdropActive)]) {
        backdropActive = ((BOOL (*)(id, SEL))objc_msgSend)(searchBar, @selector(searchBoxGlassBackdropActive));
    }
    if (backdropActive) {
        if (![objc_getAssociatedObject(searchBar, &kSZLGMainTabSearchGlassAppliedKey) boolValue]) {
            objc_setAssociatedObject(searchBar, &kSZLGMainTabSearchGlassAppliedKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSLog(@"[WeChatLiquidGlass] main-tab search glass live (backdrop active)");
        }
        if (container && [searchBar respondsToSelector:@selector(updateSearchBoxGlassBackdropLayout)]) {
            @try {
                ((void (*)(id, SEL))objc_msgSend)(searchBar, @selector(updateSearchBoxGlassBackdropLayout));
            } @catch (NSException *e) {
                NSLog(@"[WeChatLiquidGlass] main-tab search glass layout threw: %@", e);
            }
        }
        return;
    }
    // 玻璃底还没生效：正在输入就先不动（只等下一次 layout）
    if ([searchBar respondsToSelector:@selector(textField)]) {
        id tf = ((id (*)(id, SEL))objc_msgSend)(searchBar, @selector(textField));
        if ([tf isKindOfClass:[UIView class]] && ((UIView *)tf).isFirstResponder) return;
    }
    @try {
        if ([searchBar respondsToSelector:@selector(applyLiquidGlassRedesignMainTabStyle)]) {
            ((void (*)(id, SEL))objc_msgSend)(searchBar, @selector(applyLiquidGlassRedesignMainTabStyle));
        }
        // 搜索页实例不做 Duo 盒子布局（见上面 isSearchPageBar：
        // 它会改搜索框高度、把搜索页返回按钮的中心线错开）。
        if (!isSearchPageBar && [searchBar respondsToSelector:@selector(updateDuoUnifiedBoxLayout)]) {
            ((void (*)(id, SEL))objc_msgSend)(searchBar, @selector(updateDuoUnifiedBoxLayout));
        }
        if (!container && [searchBar respondsToSelector:@selector(searchBoxGlassContainerIfNeeded)]) {
            container = ((id (*)(id, SEL))objc_msgSend)(searchBar, @selector(searchBoxGlassContainerIfNeeded));
        }
        // 玻璃可见度推满（微信自己的 setter）：底衬进度 1.0，容器可见、淡入 1.0
        if ([searchBar respondsToSelector:@selector(setSearchBoxGlassBackdropProgress:)]) {
            ((void (*)(id, SEL, double))objc_msgSend)(searchBar, @selector(setSearchBoxGlassBackdropProgress:), 1.0);
        }
        // 容器自己的材质排布入口（WCSearchBoxGlassBackgroundView.h）：
        // materialView / materialEffect 可能要调了它才建出来。
        // 半径取容器自己的高度一半（胶囊）；cornerCurve 是 id 类型，
        // 头文件没给值，传 nil（让它用默认曲线）——[猜]，包在 @try 里。
        if (container && [container respondsToSelector:@selector(updateWithCornerRadius:cornerCurve:)]) {
            CGFloat r = 0;
            if ([container isKindOfClass:[UIView class]]) r = ((UIView *)container).bounds.size.height / 2.0;
            if (r <= 0 && [searchBar isKindOfClass:[UIView class]]) r = ((UIView *)searchBar).bounds.size.height / 2.0;
            @try {
                ((void (*)(id, SEL, double, id))objc_msgSend)(container, @selector(updateWithCornerRadius:cornerCurve:), (double)r, nil);
            } @catch (NSException *e) {
                NSLog(@"[WeChatLiquidGlass] main-tab search glass container layout threw: %@", e);
            }
        }
        if (container) {
            if ([container respondsToSelector:@selector(setGlassVisible:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(container, @selector(setGlassVisible:), YES);
            }
            if ([container respondsToSelector:@selector(setGlassFadeProgress:)]) {
                ((void (*)(id, SEL, double))objc_msgSend)(container, @selector(setGlassFadeProgress:), 1.0);
            }
            if ([searchBar respondsToSelector:@selector(updateSearchBoxGlassBackdropLayout)]) {
                ((void (*)(id, SEL))objc_msgSend)(searchBar, @selector(updateSearchBoxGlassBackdropLayout));
            }
        }
        NSLog(@"[WeChatLiquidGlass] main-tab search glass applied (container=%@)", container ? @"yes" : @"nil");
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search glass threw: %@", e);
    }
}

// 防重入包装：下面新 hook 的几个入口（setUnactiveStyle / restore /
// updateMainFrameSearchAppearance）都调这里，而 apply…MainTabStyle
// 内部也可能再调 setUnactiveStyle——没有这个标记会递归。
static char kSZLGMainTabSearchDrivingKey;
static void SZLGApplyMainTabSearchGlass(id searchBar) {
    if ([objc_getAssociatedObject(searchBar, &kSZLGMainTabSearchDrivingKey) boolValue]) return;
    objc_setAssociatedObject(searchBar, &kSZLGMainTabSearchDrivingKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try {
        SZLGApplyMainTabSearchGlassInner(searchBar);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search glass threw: %@", e);
    }
    objc_setAssociatedObject(searchBar, &kSZLGMainTabSearchDrivingKey, @(NO), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void SZLGWCSearchBar_layoutSubviews(id self, SEL _cmd) {
    if (gOrigWCSearchBarLayoutSubviews) {
        ((void (*)(id, SEL))gOrigWCSearchBarLayoutSubviews)(self, _cmd);
    }
    @try {
        SZLGApplyMainTabSearchGlass(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search glass threw: %@", e);
    }
}

static IMP gOrigWCSearchBarSetUnactiveStyle = NULL;
static IMP gOrigWCSearchBarSetUnactiveStyleWithEnableRestore = NULL;
static IMP gOrigWCSearchBarSetUnactiveStyleWithEnableRestoreNoRightBarButton = NULL;
static IMP gOrigWCSearchBarRestore = NULL;
static IMP gOrigNewMainFrameUpdateSearchAppearance = NULL;

// v1.0.5 加：微信把搜索栏刷回灰色 pill 的那几个入口后面，
// 再跟一次玻璃重调——只靠 layoutSubviews 不够，刷样式那一下
// 不一定再走 layout。原实现跑完再重调（不是拦住它）。
static void SZLGWCSearchBar_setUnactiveStyle(id self, SEL _cmd) {
    if (gOrigWCSearchBarSetUnactiveStyle) {
        ((void (*)(id, SEL))gOrigWCSearchBarSetUnactiveStyle)(self, _cmd);
    }
    @try {
        SZLGApplyMainTabSearchGlass(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search re-apply after setUnactiveStyle threw: %@", e);
    }
}

static void SZLGWCSearchBar_setUnactiveStyleWithEnableRestore(id self, SEL _cmd) {
    if (gOrigWCSearchBarSetUnactiveStyleWithEnableRestore) {
        ((void (*)(id, SEL))gOrigWCSearchBarSetUnactiveStyleWithEnableRestore)(self, _cmd);
    }
    @try {
        SZLGApplyMainTabSearchGlass(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search re-apply after setUnactiveStyleWithEnableRestore threw: %@", e);
    }
}

static void SZLGWCSearchBar_setUnactiveStyleWithEnableRestoreNoRightBarButton(id self, SEL _cmd) {
    if (gOrigWCSearchBarSetUnactiveStyleWithEnableRestoreNoRightBarButton) {
        ((void (*)(id, SEL))gOrigWCSearchBarSetUnactiveStyleWithEnableRestoreNoRightBarButton)(self, _cmd);
    }
    @try {
        SZLGApplyMainTabSearchGlass(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search re-apply after setUnactiveStyleWithEnableRestoreNoRightBarButton threw: %@", e);
    }
}

static void SZLGWCSearchBar_restore(id self, SEL _cmd) {
    if (gOrigWCSearchBarRestore) {
        ((void (*)(id, SEL))gOrigWCSearchBarRestore)(self, _cmd);
    }
    @try {
        SZLGApplyMainTabSearchGlass(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search re-apply after restore threw: %@", e);
    }
}

// 主页 VC 重刷搜索栏外观的入口（NewMainFrameViewController.h）：
// 原实现跑完后，对它持有的 searchBar 再调一次玻璃。
static void SZLGNewMainFrame_updateMainFrameSearchAppearance(id self, SEL _cmd) {
    if (gOrigNewMainFrameUpdateSearchAppearance) {
        ((void (*)(id, SEL))gOrigNewMainFrameUpdateSearchAppearance)(self, _cmd);
    }
    @try {
        id bar = nil;
        if ([self respondsToSelector:@selector(searchBar)]) {
            bar = ((id (*)(id, SEL))objc_msgSend)(self, @selector(searchBar));
        }
        if (bar) SZLGApplyMainTabSearchGlass(bar);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] main-tab search re-apply after updateMainFrameSearchAppearance threw: %@", e);
    }
}


#pragma mark - 搜索页返回对齐（v1.0.6：1.0.5 搜索页返回和搜索框不在一行）
// 现象（2026-12-04 Suzuki 实测，装了 1.0.5，搜索页截图 17:05）：
//   搜索页出来了（搜索框在），但左上角返回“<”和搜索框不在同一条
//   中心线上，返回箭头和搜索框上下错开。
// 诊断排序（头文件证据）：
//   (1) 【最可能】我们改了搜索框的高度，返回按钮没跟着动。
//       WCSearchBar.h 里 Duo 统一样式盒子有自己的高度约束
//       _duoUnifiedBoxHeightConstraint，-updateDuoUnifiedBoxLayout
//       会排它；我们 1.0.4–1.0.5 对全部 WCSearchBar 实例都调它，
//       搜索页那个实例的搜索框也被改高了。而搜索页 VC
//       （WCSearchViewController.h）是按原来那套顶栏行高排返回按钮的
//       （MMUIButton *_backIconView，-layoutDuoCardNavigationItems /
//       -duoApplyTopRowLeftSlotIfNeeded / -duoTopNavRowHeight /
//       -duoSearchBarBackIconOffset），直板机上它走 legacy 布局，
//       返回按钮还定在旧行高中心上——一边动了、一边没动，中心线错开。
//       修法见上面 SZLGApplyMainTabSearchGlassInner 的 isSearchPageBar：
//       搜索页实例不再做 Duo 盒子高度那步。
//   (2) 【同根，不同表现】实例没分清：以前注释说“只限主 Tab 在头文件里
//       区分不出来”，是错的——WCSearchBar 的 presentingViewController
//       在搜索页实例上就是 WCSearchViewController 本身
//       （WCSearchBar.h：WCSearchViewController *_presentingViewController），
//       主 Tab 那个实例没有它，这就是区分点。
//   (3) 【不太可能】玻璃容器的内边距把输入框顶歪了：容器是背景视图，
//       动的是搜索框内部的文字位置，不是搜索框外框的中心，解释不了
//       返回按钮和整个搜索框错开。
//   是不是微信自己本来就错开：不是——微信自己有对齐机制，头文件里
//   一整套就是干这个的：-isNavigationAlignedSearchRowActive、
//   -navigationContentBandCenterY、-searchRowCenterOffsetInSearchBar、
//   -navigationAlignedSearchBarTop、-shouldAlignSearchRowWithNavigationBar。
//   也就是说这行天生就是对齐的，错开是我们改出来的。设备上的反证也很便宜：
//   关掉插件再进搜索页，返回和搜索框应该回到同一行（没做这步对照，
//   写在这里备查）。
// 做法（原生布局，不猜像素）：搜索页 VC 的 -viewDidLayoutSubviews /
//   -refreshSearchBarContainerLayout 跑完原实现后，把返回按钮
//   （backIconView）的 centerY 对齐到搜索框（searchBoxContainer，
//   没有就用 searchBox，再没有用 searchBar 自己）的中心，两个中心
//   都换算到 navBarContainerView 同一个坐标系里再比，差 0.5pt 以上
//   才动；动的是返回按钮，不动搜索框（搜索框的位置是
//   -updateSearchBarConstraints 管的，动它会跟约束打架）。
//   返回按钮自己的玻璃（duoBackGlassView，微信自己建的，
//   直板机上一般没有）如果在，一起平移同样的差值，免得按钮和它
//   自己的玻璃错开。每次 layout 都重算——转屏 / 键盘升降 / 聚焦
//   都会再走 layout，对齐一直跟得上。没用微信的
//   -duoApplySearchBarTopOffset:：它语义没钉死（是加到当前 top 上、
//   还是设绝对 top、Duo 场景外给什么值才对，头文件定不了），
//   直接设 centerY 语义是确定的。
//   也没用那几个对齐 getter（-navigationContentBandCenterY 等）：
//   它们是只读的计算值，没有对应的 setter，调不动。
static IMP gOrigWCSearchVCViewDidLayoutSubviews = NULL;
static IMP gOrigWCSearchVCRefreshSearchBarContainerLayout = NULL;
static IMP gOrigWCSearchVCUpdateSearchBarConstraints = NULL;

static void SZLGAlignSearchPageBackIcon(id vc) {
    if (!vc) return;
    @try {
        id backIcon = nil;
        if ([vc respondsToSelector:@selector(backIconView)]) {
            backIcon = ((id (*)(id, SEL))objc_msgSend)(vc, @selector(backIconView));
        }
        id searchBar = nil;
        if ([vc respondsToSelector:@selector(searchBar)]) {
            searchBar = ((id (*)(id, SEL))objc_msgSend)(vc, @selector(searchBar));
        }
        if (!backIcon || !searchBar) {
            // 诊断用（每个搜索页只记一次）：如果 backIconView / searchBar
            // 是 nil，说明屏幕上那个“<”不是这个 ivar，对齐无从谈起——
            // 下次真机验证看这条日志就能定，不用再猜。
            static char kSZLGSearchAlignMissingLoggedKey;
            if (![objc_getAssociatedObject(vc, &kSZLGSearchAlignMissingLoggedKey) boolValue]) {
                objc_setAssociatedObject(vc, &kSZLGSearchAlignMissingLoggedKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                NSLog(@"[WeChatLiquidGlass] search page back align: backIcon=%@ searchBar=%@, skipped", backIcon ? @"yes" : @"nil", searchBar ? @"yes" : @"nil");
            }
            return;
        }
        if (![backIcon isKindOfClass:[UIView class]] || ![searchBar isKindOfClass:[UIView class]]) return;
        // v1.0.7 改：搜索框那块可见的 pill，优先用 searchBox（UIStackView，
        //   就是屏幕上那条 pill 本身）；玻璃底容器 searchBoxGlassContainer
        //   是背景视图，它的 frame 未必跟可见 pill 一样大 / 一样高——
        //   1.0.6 拿它当 pill 对中心，容器比 pill 高一点、中心就偏一点，
        //   返回按钮对到容器中心上，看着还是错的。容器只当退路。
        id pill = nil;
        if ([searchBar respondsToSelector:@selector(searchBox)]) {
            pill = ((id (*)(id, SEL))objc_msgSend)(searchBar, @selector(searchBox));
        }
        if (!pill && [searchBar respondsToSelector:@selector(searchBoxContainer)]) {
            pill = ((id (*)(id, SEL))objc_msgSend)(searchBar, @selector(searchBoxContainer));
        }
        if (!pill) pill = searchBar;
        if (![pill isKindOfClass:[UIView class]]) return;
        UIView *backView = (UIView *)backIcon;
        UIView *pillView = (UIView *)pill;
        if (backView.bounds.size.height <= 0 || pillView.bounds.size.height <= 0) return;
        // 共同坐标系：顶栏容器（navBarContainerView），没有就用 VC 的 view。
        UIView *host = nil;
        if ([vc respondsToSelector:@selector(navBarContainerView)]) {
            host = ((id (*)(id, SEL))objc_msgSend)(vc, @selector(navBarContainerView));
        }
        if (!host && [vc isKindOfClass:[UIViewController class]]) host = ((UIViewController *)vc).view;
        if (!host) return;
        CGPoint backCenter = [host convertPoint:backView.center fromView:backView.superview];
        CGPoint pillCenter = [host convertPoint:pillView.center fromView:pillView.superview];
        CGFloat delta = pillCenter.y - backCenter.y;
        if (fabs(delta) <= 0.5) return;
        backView.center = CGPointMake(backView.center.x, backView.center.y + delta);
        // 返回按钮自己的玻璃（duoBackGlassView）如果在，一起平移同样的差值。
        if ([vc respondsToSelector:@selector(duoBackGlassView)]) {
            id backGlass = ((id (*)(id, SEL))objc_msgSend)(vc, @selector(duoBackGlassView));
            if ([backGlass isKindOfClass:[UIView class]] && !((UIView *)backGlass).hidden) {
                UIView *g = (UIView *)backGlass;
                g.center = CGPointMake(g.center.x, g.center.y + delta);
            }
        }
        NSLog(@"[WeChatLiquidGlass] search page back icon aligned to search box (delta %.1fpt)", delta);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] search page back align threw: %@", e);
    }
}

static void SZLGWCSearchVC_viewDidLayoutSubviews(id self, SEL _cmd) {
    if (gOrigWCSearchVCViewDidLayoutSubviews) {
        ((void (*)(id, SEL))gOrigWCSearchVCViewDidLayoutSubviews)(self, _cmd);
    }
    SZLGAlignSearchPageBackIcon(self);
}

static void SZLGWCSearchVC_refreshSearchBarContainerLayout(id self, SEL _cmd) {
    if (gOrigWCSearchVCRefreshSearchBarContainerLayout) {
        ((void (*)(id, SEL))gOrigWCSearchVCRefreshSearchBarContainerLayout)(self, _cmd);
    }
    SZLGAlignSearchPageBackIcon(self);
}

// v1.0.7 加：搜索框的位置是 -updateSearchBarConstraints 管的
// （WCSearchViewController.h:198），它跑完之后才定搜索框的最终位置；
// 只在 viewDidLayoutSubviews / refreshSearchBarContainerLayout 后面对齐，
// 约束那一下可能还没跑，对齐会被它盖掉。在这里也跟一次对齐。
static void SZLGWCSearchVC_updateSearchBarConstraints(id self, SEL _cmd) {
    if (gOrigWCSearchVCUpdateSearchBarConstraints) {
        ((void (*)(id, SEL))gOrigWCSearchVCUpdateSearchBarConstraints)(self, _cmd);
    }
    SZLGAlignSearchPageBackIcon(self);
}


#pragma mark - 全屏右划返回（2026-12-04 Suzuki 决定：全屏任意位置往右划都返回，所有页面，图片/视频页除外）
// 做法：不用自己算 pop 动画、不直接调 popViewControllerAnimated:（那样丢了
//   拖动跟手的过程）。用系统自己的交互式返回过渡：从导航栏控制器的
//   interactivePopGestureRecognizer 上拿它内部的 target/action
//   （handleNavigationTransition:，UIKit 私有但多版本稳定的入口），
//   建一个全屏 UIPanGestureRecognizer 挂在导航栏控制器 view 上，
//   驱动同一个过渡——手势跟手、可取消、动画跟系统边缘返回完全一致。
//   target/action 是运行时从手势上 KVC 拿的（valueForKey:@"targets" →
//   第一个元素的 target），拿不到、或 target 不响应
//   handleNavigationTransition:，就不装（系统边缘返回原样保留）。
//   排除图片 / 视频页：shouldBegin 里看 topViewController 的类，
//   是下面这些头文件里钉死的看图 / 看视频页（或其子类）就不启动。
//   别的保护：
//   - 栈里只剩一页、或系统返回手势被关了，就不启动；
//   - 只认往右的横划（translation.x > 0 且横向占优），竖滑、往左滑不动；
//   - 要求系统边缘返回手势先失败（同一个过渡不被两个手势同时驱动）；
//   - 要求 UIScrollView 的 pan 先失败——横向滚动的视图（图片轮播、
//     横滑条）自己吃掉横划，竖向列表的横划会让它的 pan 快速失败，
//     于是返回能启动；列表左滑删（往左）本来也不会触发我们
//     （只认往右）；长按菜单不是 pan，不受影响；
//   - 落在 UIControl 上的触摸不接（滑块、开关这类横向控件自己用）；
//   - 模态弹出的页（图片查看器经常是模态的）不在导航栏控制器的 view
//     上，手势根本收不到触摸，天然排除。
//   挂手势的时机：导航栏控制器 viewDidLoad（UINavigationController、
//   MMUINavigationController、MMTabBarBaseNavigationController 三处都挂，
//   因为微信的导航栏控制器重写了 viewDidLoad，单挂一处可能收不到 super
//   调用）+ WCTabBarBaseNavigationController -pushViewController:animated:
//   （主框架导航栏控制器重写了 push，viewDidLoad 链万一断了这里兜底）
//   + MMUINavigationController -setViewControllers:（整栈替换时兜底）。
//   每个导航栏控制器只装一次（关联对象记一次）。
// 仍未钉死：handleNavigationTransition: 是 UIKit 私有入口，
//   iOS 27.0.1 上是这套机制（_UINavigationParallaxTransition 在 1.0.2
//   崩溃栈里出现过），以后 iOS 大版本改了内部结构就拿不到 target——
//   v1.0.7 起拿不到时走兜底交互式驱动（见下面
//   SZLGSwipeBackFallbackDriver），不是只装不上；真机上要看右划跟手、
//   松手一半取消回弹、跟列表滚动 / 顶栏玻璃不打架。
static char kSZLGSwipeBackInstalledKey;
static char kSZLGSwipeBackDelegateKey;

// 头文件里钉死的图片 / 视频查看页（及其子类都算）：
//   聊天里点图片：MsgImageBrowseViewController（: MMUIViewController）；
//   通用看图 / 看视频：MMImageBrowserViewController、MMVideoBrowserViewController，
//   都是 MMMediaBrowserViewController（: MMUIViewController）的子类，
//   查父类一个就全盖住；MMImagePreviewViewController、
//   MMImagePreviewFullScreenViewController、CommonImageBrowseViewController；
//   拖关闭的图片查看器：MMImagePreviewBrowserController，
//   它是 WCDragToCloseViewController（: MMUIViewController）的子类，
//   查 WCDragToCloseViewController 就盖住这族；
//   短视频全屏：WCSightFullPlayViewController（: MMUIViewController）、
//   WCSightViewController（: FullScreenViewController）；
//   收藏 / 朋友圈 / 网页看图：FavSightFullScreenViewController、
//   FavFullScreenImageViewController、WCFinderFullScreenImageBrowseViewController、
//   WCWebImageBrowserViewController、CardImageBrowseViewController、
//   WCCardImageBrowserViewController、WAMediaPreviewViewController、
//   EcsPreviewMediaViewController、WCFinderImageBrowserViewController。
//   再加类名兜底：类名里带 ImageBrowse / VideoBrowse / MediaBrowser /
//   ImagePreview / SightFullPlay / SightViewController / FullScreenImage /
//   MediaPreview / DragToClose 的都算（头文件里没见过的同类查看器也拦住）。
static BOOL SZLGViewControllerIsMediaViewer(UIViewController *vc) {
    if (!vc) return YES; // 拿不到顶页就保守：不启动
    static const char *kSZLGMediaViewerClasses[] = {
        "MMMediaBrowserViewController",
        "MsgImageBrowseViewController",
        "MMImagePreviewViewController",
        "MMImagePreviewFullScreenViewController",
        "CommonImageBrowseViewController",
        "WCDragToCloseViewController",
        "WCSightFullPlayViewController",
        "WCSightViewController",
        "FavSightFullScreenViewController",
        "FavFullScreenImageViewController",
        "WCFinderFullScreenImageBrowseViewController",
        "WCWebImageBrowserViewController",
        "CardImageBrowseViewController",
        "WCCardImageBrowserViewController",
        "WAMediaPreviewViewController",
        "EcsPreviewMediaViewController",
        "WCFinderImageBrowserViewController",
    };
    for (size_t i = 0; i < sizeof(kSZLGMediaViewerClasses) / sizeof(kSZLGMediaViewerClasses[0]); i++) {
        Class c = NSClassFromString([NSString stringWithUTF8String:kSZLGMediaViewerClasses[i]]);
        if (c && [vc isKindOfClass:c]) return YES;
    }
    NSString *name = NSStringFromClass([vc class]);
    static NSString * const kSZLGMediaViewerNameParts[] = {
        @"ImageBrowse", @"VideoBrowse", @"MediaBrowser", @"ImagePreview",
        @"SightFullPlay", @"SightViewController", @"FullScreenImage",
        @"MediaPreview", @"DragToClose",
    };
    for (NSUInteger i = 0; i < sizeof(kSZLGMediaViewerNameParts) / sizeof(kSZLGMediaViewerNameParts[0]); i++) {
        if ([name rangeOfString:kSZLGMediaViewerNameParts[i]].location != NSNotFound) return YES;
    }
    return NO;
}

@interface SZLGSwipeBackDelegate : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UINavigationController *navController;
@end

@implementation SZLGSwipeBackDelegate

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr {
    UINavigationController *nav = self.navController;
    if (!nav) return NO;
    if (nav.viewControllers.count <= 1) return NO;
    // v1.0.7 删：以前这里还要求系统返回手势是 enabled 的。微信自己
    // 实现了一套交互式返回（MMUINavigationController.h：
    // -shouldInteractivePop、-navigationController:
    // interactionControllerForAnimationController:、-DispatchPopViewControllerAnimated:），
    // 系统手势在微信的导航栏控制器上很可能就是关着的——那我们自己的
    // 手势也被这行一起拦住了，全屏右划永远不启动。系统手势关不关，
    // 跟我们自己的手势能不能启动没关系（KVC 驱动直接调过渡对象，
    // 兜底驱动自己建过渡），所以不查它。只查栈深、顶页是不是看图 /
    // 看视频页、方向是不是往右的横划。
    if (SZLGViewControllerIsMediaViewer(nav.topViewController)) return NO;
    if (![gr isKindOfClass:[UIPanGestureRecognizer class]]) return NO;
    CGPoint t = [(UIPanGestureRecognizer *)gr translationInView:nav.view];
    return t.x > 0 && fabs(t.x) > fabs(t.y);
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return NO;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldRequireFailureOfGestureRecognizer:(UIGestureRecognizer *)other {
    UINavigationController *nav = self.navController;
    if (!nav) return NO;
    // 系统边缘返回手势先失败：同一个过渡不被两个手势同时驱动。
    if (other == nav.interactivePopGestureRecognizer) return YES;
    // 横向滚动视图的 pan 先失败：它能吃掉横划就不返回；
    // 竖向列表的 pan 在横划时会快速失败，于是返回能启动。
    if ([other isKindOfClass:[UIPanGestureRecognizer class]] &&
        [other.view isKindOfClass:[UIScrollView class]]) return YES;
    return NO;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    // 落在 UIControl 上的触摸不接（滑块、开关、分段控件自己用横划）。
    if ([touch.view isKindOfClass:[UIControl class]]) return NO;
    return YES;
}

@end

// v1.0.7 兜底驱动：系统返回手势的内部 target 拿不到时用的第二条路。
// 做法（FDFullscreenPopGesture 那套业界标准做法）：我们自己的 pan 手势
// 在 Began 时调 [nav popViewControllerAnimated:YES]，UIKit 在开始过渡时
// 问导航栏控制器的 delegate 要 interaction controller——
// MMUINavigationController 自己就是自己的 delegate（它实现
// -navigationController:interactionControllerForAnimationController:，
// MMUINavigationController.h），我们把那个方法 hook 住：只有当我们
// 自己的 pan 正在驱动一次返回时，才返回我们自己的
// UIPercentDrivenInteractiveTransition，其余时候原样调原实现。
// 这样微信自己的动画控制器（animationControllerForOperation:…，我们
// 不碰）照常工作，过渡还是交互式的（跟手、可取消），只是驱动它的
// 手势从系统边缘手势换成了我们的全屏 pan。原实现返回的微信自己的
// interaction controller 只在我们的 pan 没激活时用，不会丢。
// 风险与边界：
//   - 如果微信的 delegate 根本不是导航栏控制器自己（而是另外一个对象），
//     这个 hook 永远不会跑，兜底驱动就静默不工作——KVC 那条主路不受影响；
//     日志里能看到兜底驱动装没装上、过渡发没发出来。
//   - pop 被顶页拦住（shouldInteractivePop 返回 NO 等）时，过渡根本
//     不开始，我们的 interaction controller 也不会被要走——
//     transitionVended 还是 NO，Changed / Ended 里什么都不做、直接清理，
//     不会卡住一个半截过渡。
static char kSZLGSwipeBackFallbackDriverKey;
static IMP gOrigMMUINavInteractionController = NULL;

@interface SZLGSwipeBackFallbackDriver : NSObject
@property (nonatomic, weak) UINavigationController *navController;
@property (nonatomic, strong) UIPercentDrivenInteractiveTransition *transition;
@property (nonatomic, assign) BOOL panActive;
@property (nonatomic, assign) BOOL transitionVended;
@property (nonatomic, assign) BOOL popStarted;
- (void)handlePan:(UIPanGestureRecognizer *)pan;
- (void)cleanup;
@end

@implementation SZLGSwipeBackFallbackDriver

- (void)cleanup {
    self.transition = nil;
    self.panActive = NO;
    self.transitionVended = NO;
    self.popStarted = NO;
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    UINavigationController *nav = self.navController;
    if (!nav) return;
    switch (pan.state) {
        case UIGestureRecognizerStateBegan: {
            if (nav.viewControllers.count <= 1 || SZLGViewControllerIsMediaViewer(nav.topViewController)) {
                self.popStarted = NO;
                return;
            }
            self.transition = [[UIPercentDrivenInteractiveTransition alloc] init];
            self.panActive = YES;
            self.transitionVended = NO;
            self.popStarted = YES;
            [nav popViewControllerAnimated:YES];
            // pop 被拦住时过渡不开始，transitionVended 还是 NO，
            // 后面 Changed / Ended 里什么都不做、直接清理。
            break;
        }
        case UIGestureRecognizerStateChanged: {
            if (!self.popStarted || !self.transitionVended || !self.transition) return;
            CGFloat progress = [pan translationInView:nav.view].x / nav.view.bounds.size.width;
            progress = fminf(fmaxf(progress, 0.0f), 1.0f);
            [self.transition updateInteractiveTransition:progress];
            break;
        }
        case UIGestureRecognizerStateEnded: {
            if (!self.popStarted) break;
            if (self.transitionVended && self.transition) {
                CGFloat progress = [pan translationInView:nav.view].x / nav.view.bounds.size.width;
                CGFloat velocity = [pan velocityInView:nav.view].x;
                if (progress > 0.5 || velocity > 300) [self.transition finishInteractiveTransition];
                else [self.transition cancelInteractiveTransition];
            }
            [self cleanup];
            break;
        }
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed: {
            if (self.transitionVended && self.transition) [self.transition cancelInteractiveTransition];
            [self cleanup];
            break;
        }
        default:
            break;
    }
}

@end

// MMUINavigationController -navigationController:
// interactionControllerForAnimationController:：只在我们的兜底 pan
// 正在驱动一次返回时返回我们自己的过渡，其余时候原样调原实现。
// self 就是导航栏控制器自己（它自己当自己的 delegate）。
static id SZLGMMUINav_interactionControllerForAnimationController(id self, SEL _cmd, id navController, id animationController) {
    SZLGSwipeBackFallbackDriver *driver = objc_getAssociatedObject(self, &kSZLGSwipeBackFallbackDriverKey);
    if (driver && driver.panActive && driver.transition && !driver.transitionVended) {
        driver.transitionVended = YES;
        return driver.transition;
    }
    if (gOrigMMUINavInteractionController) {
        return ((id (*)(id, SEL, id, id))gOrigMMUINavInteractionController)(self, _cmd, navController, animationController);
    }
    return nil;
}

static IMP gOrigUINavViewDidLoad = NULL;
static IMP gOrigMMUINavViewDidLoad = NULL;
static IMP gOrigMMTabBarBaseNavViewDidLoad = NULL;
static IMP gOrigWCTabBarBaseNavPush = NULL;
static IMP gOrigMMUINavSetViewControllers = NULL;

static void SZLGEnsureSwipeBackInstalled(UINavigationController *nav) {
    if (!nav || !nav.view) return;
    if ([objc_getAssociatedObject(nav, &kSZLGSwipeBackInstalledKey) boolValue]) return;
    @try {
        // v1.0.7 改：不再要求系统返回手势是 enabled 的——微信自己实现
        // 了一套交互式返回，系统手势在它的导航栏控制器上很可能关着；
        // 以前这里一关就直接 return，全屏右划永远装不上。系统手势
        // 关不关，跟我们能不能驱动过渡没关系。
        UIGestureRecognizer *sysPop = nav.interactivePopGestureRecognizer;
        // 主路：从系统返回手势上拿内部 target/action
        // （handleNavigationTransition:）。KVC 先试 "targets"，再试
        // "_targets"（iOS 27 可能改了内部字段名）；两个都拿不到就走兜底。
        id target = nil;
        const char *kvcKeyUsed = NULL;
        if (sysPop) {
            @try {
                NSArray *targets = [sysPop valueForKey:@"targets"];
                id first = targets.count > 0 ? targets[0] : nil;
                target = first ? [first valueForKey:@"target"] : nil;
                if (target) kvcKeyUsed = "targets";
            } @catch (NSException *e) {
                NSLog(@"[WeChatLiquidGlass] swipe-back: KVC 'targets' threw: %@", e);
            }
            if (!target) {
                @try {
                    NSArray *targets = [sysPop valueForKey:@"_targets"];
                    id first = targets.count > 0 ? targets[0] : nil;
                    target = first ? [first valueForKey:@"target"] : nil;
                    if (target) kvcKeyUsed = "_targets";
                } @catch (NSException *e) {
                    NSLog(@"[WeChatLiquidGlass] swipe-back: KVC '_targets' threw: %@", e);
                }
            }
        }
        SEL action = NSSelectorFromString(@"handleNavigationTransition:");
        SZLGSwipeBackDelegate *del = [[SZLGSwipeBackDelegate alloc] init];
        del.navController = nav;
        if (target && [target respondsToSelector:action]) {
            UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:target action:action];
            pan.maximumNumberOfTouches = 1;
            pan.delegate = del;
            objc_setAssociatedObject(nav, &kSZLGSwipeBackDelegateKey, del, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [nav.view addGestureRecognizer:pan];
            objc_setAssociatedObject(nav, &kSZLGSwipeBackInstalledKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSLog(@"[WeChatLiquidGlass] swipe-back installed on %@ (KVC driver, key=%s)", NSStringFromClass([nav class]), kvcKeyUsed ?: "?");
            return;
        }
        // 兜底：KVC 拿不到 target（iOS 27 改了内部结构，或系统手势
        // 根本不在）——用我们自己的 pan + UIPercentDrivenInteractiveTransition
        // 驱动（见上面 SZLGSwipeBackFallbackDriver），还是交互式的，
        // 不是 gesture 结束时直接 popViewControllerAnimated:。
        NSLog(@"[WeChatLiquidGlass] swipe-back: KVC target unavailable on %@, using fallback interactive driver", NSStringFromClass([nav class]));
        SZLGSwipeBackFallbackDriver *driver = [[SZLGSwipeBackFallbackDriver alloc] init];
        driver.navController = nav;
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:driver action:@selector(handlePan:)];
        pan.maximumNumberOfTouches = 1;
        pan.delegate = del;
        objc_setAssociatedObject(nav, &kSZLGSwipeBackDelegateKey, del, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(nav, &kSZLGSwipeBackFallbackDriverKey, driver, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [nav.view addGestureRecognizer:pan];
        objc_setAssociatedObject(nav, &kSZLGSwipeBackInstalledKey, @(YES), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSLog(@"[WeChatLiquidGlass] swipe-back installed on %@ (fallback interactive driver)", NSStringFromClass([nav class]));
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] swipe-back install threw: %@", e);
    }
}

static void SZLGUINav_viewDidLoad(id self, SEL _cmd) {
    if (gOrigUINavViewDidLoad) {
        ((void (*)(id, SEL))gOrigUINavViewDidLoad)(self, _cmd);
    }
    @try {
        SZLGEnsureSwipeBackInstalled(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] swipe-back install after viewDidLoad threw: %@", e);
    }
}

static void SZLGMMUINav_viewDidLoad(id self, SEL _cmd) {
    if (gOrigMMUINavViewDidLoad) {
        ((void (*)(id, SEL))gOrigMMUINavViewDidLoad)(self, _cmd);
    }
    @try {
        SZLGEnsureSwipeBackInstalled(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] swipe-back install after viewDidLoad threw: %@", e);
    }
}

static void SZLGMMTabBarBaseNav_viewDidLoad(id self, SEL _cmd) {
    if (gOrigMMTabBarBaseNavViewDidLoad) {
        ((void (*)(id, SEL))gOrigMMTabBarBaseNavViewDidLoad)(self, _cmd);
    }
    @try {
        SZLGEnsureSwipeBackInstalled(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] swipe-back install after viewDidLoad threw: %@", e);
    }
}

static void SZLGWCTabBarBaseNav_pushViewController(id self, SEL _cmd, id vc, BOOL animated) {
    if (gOrigWCTabBarBaseNavPush) {
        ((void (*)(id, SEL, id, BOOL))gOrigWCTabBarBaseNavPush)(self, _cmd, vc, animated);
    }
    @try {
        SZLGEnsureSwipeBackInstalled(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] swipe-back install after push threw: %@", e);
    }
}

static void SZLGMMUINav_setViewControllers(id self, SEL _cmd, id vcs) {
    if (gOrigMMUINavSetViewControllers) {
        ((void (*)(id, SEL, id))gOrigMMUINavSetViewControllers)(self, _cmd, vcs);
    }
    @try {
        SZLGEnsureSwipeBackInstalled(self);
    } @catch (NSException *e) {
        NSLog(@"[WeChatLiquidGlass] swipe-back install after setViewControllers threw: %@", e);
    }
}



#pragma mark - 安装表（v1.0.7：安装审计的修法，取代原来九个安装函数）
// 审计结论（2026-12-04，读完全部源码 2,509 行）：
// (1) “标记位先置上、重试直接跳过”这个 bug：原来九个安装
// 函数都是“至少一个 hook 成功才打组标记位”，没有哪一个是先打位
// 后装 hook。所以 1.0.5/1.0.6 的失败不是这个 bug。
// (2) 组标记位把主 hook 和次要 hook 混成一个位：
// 主 hook 一成功就把位打上，重试循环再也不碰这组里的次要 hook；
// 而且次要 hook 的返回值直接丢掉，日志还照写“已装上”。证据：
// - SZLGInstallInputBarGlassFix：layoutSplitGlassInput /
// applyPendingSplitGlassLayout / updateSplitGlassSendContentAnimated: /
// setInputMode:animated: / didMoveToWindow 五个 hook 的返回值
// 全丢掉，只凭 layoutSubviews 一个结果打位；
// - SZLGInstallMainTabSearchGlass：setUnactiveStyle /
// setUnactiveStyleWithEnableRestore /
// setUnactiveStyleWithEnableRestoreNoRightBarButton / restore /
// updateMainFrameSearchAppearance 五个返回值全丢掉；
// - SZLGInstallSwipeBack：any |= 把五个导航 hook 的结果 OR 成一个位，
// UINavigationController.viewDidLoad 一成功（UIKit 类，永远在），
// 其余四个再也不重试；
// - SZLGInstallChatTitleOverlapFix：okLayout || okApply || okTitle
// 任一成功就打位。
// 也就是说：一个组只要主 hook 装上，就算“装完了”，组里其他 hook
// 悄悄没装上也没人知道——这正好对得上真机证据：1.0.5/1.0.6
// 新加的 hook（右划、对齐、标题边效、底栏后置 hook）全无效果，
// 老 hook（门控、按压灰、底栏 layoutSubviews）全生效。
// 1.0.6 的底栏在 1:1 单聊里也白回来（2026-12-04 17:26 小七截图），
// 同样对得上：底栏 layoutSubviews 那个老 hook 还在跑 tint，
// 但 1.0.5 加的五个后置 hook 没装上，微信在 layout 之后重刷
// 按钮颜色的那一下没人再改回来。
// (3) swizzle helper 本身的问题：class_addMethod 优先的
// 写法是对的（继承来的方法挂在子类自己身上；类自己的方法走
// method_setImplementation），重试循环的结构也是对的
// （dispatch_after 2 秒 × 60 次）。问题只在上面 (2) 的组位。
// 修法：下面这张表是全部 hook 的唯一事实来源——每个 hook 自己一个
// state（0 = 待装，1 = 已装，-1 = 方法不存在、永久跳过），
// 重试循环按 hook 逐个重试，不再按组；每个 hook 的成败都记一条
// 日志（类还没加载的不记，免得 2 秒一次刷屏；放弃时汇总一次）。
// 表的前两项必须是门控的两个 hook（SZLGInstallPendingHooks 靠
// 索引 0、1 判断门控装没装上，好立刻把 sharedState 置 YES）。
typedef struct {
const char *name; // 日志名，如 "WCSearchBar layoutSubviews"
const char *className; // objc_getClass 每次现查（类可能后加载）
const char *selName; // 方法名（安装时 NSSelectorFromString 解析；@selector 在静态初始化里不是编译期常量）
IMP newIMP;
IMP *origOut; // 可为 NULL（边效开关那个不要原实现）
BOOL isClassMethod; // YES = 元类上的方法（门控两个 + 方法）
int state; // 0 待装，1 已装，-1 方法不存在（永久跳过）
} SZLGHookSpec;

static SZLGHookSpec gSZLGHookSpecs[] = {
// 门控（表头两项，索引 0、1，见上面注释）
{ "WCUIConfig isLiquidGlassRedesignEnabled", "WCUIConfig", "isLiquidGlassRedesignEnabled", (IMP)SZLGWCUIConfig_isLiquidGlassRedesignEnabled, &gOrigWCUIConfigIsGlassEnabled, YES, 0},
{ "WCUIConfig updateLiquidGlassRedesignForAccountLogin:", "WCUIConfig", "updateLiquidGlassRedesignForAccountLogin:", (IMP)SZLGWCUIConfig_updateForLogin, &gOrigWCUIConfigUpdateForLogin, YES, 0},
// 列表点按色改灰
{ "MMTableViewCell setRedesignSelectedBackgroundColor:", "MMTableViewCell", "setRedesignSelectedBackgroundColor:", (IMP)SZLGMMTableViewCell_setRedesignSelectedBackgroundColor, &gOrigMMTableViewCellSetSelectedBGColor, NO, 0},
{ "MMTableViewCellRedesignSelectionBackgroundView applySelectionColor:", "MMTableViewCellRedesignSelectionBackgroundView", "applySelectionColor:", (IMP)SZLGRedesignSelectionBG_applySelectionColor, &gOrigRedesignSelectionBGApplyColor, NO, 0},
// 聊天页标题玻璃胶囊（titleView 路）
{ "WCCustomNavigationBar layoutSubviews", "WCCustomNavigationBar", "layoutSubviews", (IMP)SZLGWCCustomNavBar_layoutSubviews, &gOrigWCCustomNavBarLayoutSubviews, NO, 0},
// 聊天页标题重叠修复（内容视图路）
{ "WCCustomNavigationBarContentView layoutSubviews", "WCCustomNavigationBarContentView", "layoutSubviews", (IMP)SZLGWCCustomNavBarContentView_layoutSubviews, &gOrigWCCustomNavBarContentViewLayoutSubviews, NO, 0},
{ "WCCustomNavigationBarContentView applyNavigationItem:", "WCCustomNavigationBarContentView", "applyNavigationItem:", (IMP)SZLGWCCustomNavBarContentView_applyNavigationItem, &gOrigWCCustomNavBarContentViewApplyNavItem, NO, 0},
{ "WCCustomNavigationBarItemContentView updateTitleForNavigationItem:", "WCCustomNavigationBarItemContentView", "updateTitleForNavigationItem:", (IMP)SZLGWCItemContentView_updateTitleForNavigationItem, &gOrigWCItemContentViewUpdateTitle, NO, 0},
// 聊天页顶栏边效开关
{ "BaseMsgContentViewController shouldShowLiquidGlassNavigationBarEdgeEffect", "BaseMsgContentViewController", "shouldShowLiquidGlassNavigationBarEdgeEffect", (IMP)SZLGBaseMsgContentVC_shouldShowLiquidGlassNavigationBarEdgeEffect, NULL, NO, 0},
// 聊天页底栏去白（layoutSubviews 是主路，后五个是 1.0.5 加的后置 hook，
// 最后一个 applySplitGlassButtonLayout: 是 1.0.7 加的，只在微信自己
// 调它之后跟一次改色——我们自己绝不调它，见那节注释）
{ "MMInputToolView layoutSubviews", "MMInputToolView", "layoutSubviews", (IMP)SZLGMMInputToolView_layoutSubviews, &gOrigMMInputToolViewLayoutSubviews, NO, 0},
{ "MMInputToolView layoutSplitGlassInput", "MMInputToolView", "layoutSplitGlassInput", (IMP)SZLGMMInputToolView_layoutSplitGlassInput, &gOrigMMInputToolViewLayoutSplitGlassInput, NO, 0},
{ "MMInputToolView applyPendingSplitGlassLayout", "MMInputToolView", "applyPendingSplitGlassLayout", (IMP)SZLGMMInputToolView_applyPendingSplitGlassLayout, &gOrigMMInputToolViewApplyPendingSplitGlassLayout, NO, 0},
{ "MMInputToolView updateSplitGlassSendContentAnimated:", "MMInputToolView", "updateSplitGlassSendContentAnimated:", (IMP)SZLGMMInputToolView_updateSplitGlassSendContent, &gOrigMMInputToolViewUpdateSplitGlassSendContent, NO, 0},
{ "MMInputToolView setInputMode:animated:", "MMInputToolView", "setInputMode:animated:", (IMP)SZLGMMInputToolView_setInputMode, &gOrigMMInputToolViewSetInputMode, NO, 0},
{ "MMInputToolView didMoveToWindow", "MMInputToolView", "didMoveToWindow", (IMP)SZLGMMInputToolView_didMoveToWindow, &gOrigMMInputToolViewDidMoveToWindow, NO, 0},
{ "MMInputToolView applySplitGlassButtonLayout:", "MMInputToolView", "applySplitGlassButtonLayout:", (IMP)SZLGMMInputToolView_applySplitGlassButtonLayout, &gOrigMMInputToolViewApplySplitGlassButtonLayout, NO, 0},
// 主页搜索栏玻璃（layoutSubviews 是主路，后五个是 1.0.5 加的样式重刷跟进）
{ "WCSearchBar layoutSubviews", "WCSearchBar", "layoutSubviews", (IMP)SZLGWCSearchBar_layoutSubviews, &gOrigWCSearchBarLayoutSubviews, NO, 0},
{ "WCSearchBar setUnactiveStyle", "WCSearchBar", "setUnactiveStyle", (IMP)SZLGWCSearchBar_setUnactiveStyle, &gOrigWCSearchBarSetUnactiveStyle, NO, 0},
{ "WCSearchBar setUnactiveStyleWithEnableRestore", "WCSearchBar", "setUnactiveStyleWithEnableRestore", (IMP)SZLGWCSearchBar_setUnactiveStyleWithEnableRestore, &gOrigWCSearchBarSetUnactiveStyleWithEnableRestore, NO, 0},
{ "WCSearchBar setUnactiveStyleWithEnableRestoreNoRightBarButton", "WCSearchBar", "setUnactiveStyleWithEnableRestoreNoRightBarButton", (IMP)SZLGWCSearchBar_setUnactiveStyleWithEnableRestoreNoRightBarButton, &gOrigWCSearchBarSetUnactiveStyleWithEnableRestoreNoRightBarButton, NO, 0},
{ "WCSearchBar restore", "WCSearchBar", "restore", (IMP)SZLGWCSearchBar_restore, &gOrigWCSearchBarRestore, NO, 0},
{ "NewMainFrameViewController updateMainFrameSearchAppearance", "NewMainFrameViewController", "updateMainFrameSearchAppearance", (IMP)SZLGNewMainFrame_updateMainFrameSearchAppearance, &gOrigNewMainFrameUpdateSearchAppearance, NO, 0},
// 搜索页返回对齐（updateSearchBarConstraints 是 1.0.7 加的：搜索框位置
// 是它管的，我们的对齐要在它跑完之后再跟一次）
{ "WCSearchViewController viewDidLayoutSubviews", "WCSearchViewController", "viewDidLayoutSubviews", (IMP)SZLGWCSearchVC_viewDidLayoutSubviews, &gOrigWCSearchVCViewDidLayoutSubviews, NO, 0},
{ "WCSearchViewController refreshSearchBarContainerLayout", "WCSearchViewController", "refreshSearchBarContainerLayout", (IMP)SZLGWCSearchVC_refreshSearchBarContainerLayout, &gOrigWCSearchVCRefreshSearchBarContainerLayout, NO, 0},
{ "WCSearchViewController updateSearchBarConstraints", "WCSearchViewController", "updateSearchBarConstraints", (IMP)SZLGWCSearchVC_updateSearchBarConstraints, &gOrigWCSearchVCUpdateSearchBarConstraints, NO, 0},
// 全屏右划返回（viewDidLoad 三处 + push/setVCs 兜底 + 1.0.7 加的
// interactionController 兜底驱动，见右划一节）
{ "UINavigationController viewDidLoad", "UINavigationController", "viewDidLoad", (IMP)SZLGUINav_viewDidLoad, &gOrigUINavViewDidLoad, NO, 0},
{ "MMUINavigationController viewDidLoad", "MMUINavigationController", "viewDidLoad", (IMP)SZLGMMUINav_viewDidLoad, &gOrigMMUINavViewDidLoad, NO, 0},
{ "MMTabBarBaseNavigationController viewDidLoad", "MMTabBarBaseNavigationController", "viewDidLoad", (IMP)SZLGMMTabBarBaseNav_viewDidLoad, &gOrigMMTabBarBaseNavViewDidLoad, NO, 0},
{ "WCTabBarBaseNavigationController pushViewController:animated:", "WCTabBarBaseNavigationController", "pushViewController:animated:", (IMP)SZLGWCTabBarBaseNav_pushViewController, &gOrigWCTabBarBaseNavPush, NO, 0},
{ "MMUINavigationController setViewControllers:", "MMUINavigationController", "setViewControllers:", (IMP)SZLGMMUINav_setViewControllers, &gOrigMMUINavSetViewControllers, NO, 0},
{ "MMUINavigationController navigationController:interactionControllerForAnimationController:", "MMUINavigationController", "navigationController:interactionControllerForAnimationController:", (IMP)SZLGMMUINav_interactionControllerForAnimationController, &gOrigMMUINavInteractionController, NO, 0},
};
static const int gSZLGHookSpecCount = sizeof(gSZLGHookSpecs) / sizeof(gSZLGHookSpecs[0]);
static BOOL gSZLGGlassStateForced = NO;

static void SZLGInstallPendingHooks(void) {
for (int i = 0; i < gSZLGHookSpecCount; i++) {
SZLGHookSpec *spec = &gSZLGHookSpecs[i];
if (spec->state!= 0) continue; // 已装上 / 已永久跳过的不再碰
Class cls = objc_getClass(spec->className);
if (!cls) continue; // 类还没加载，稍后重试（不记日志；放弃时汇总一次）
SEL sel = NSSelectorFromString([NSString stringWithUTF8String:spec->selName]);
int r = spec->isClassMethod
? SZLGHookClassMethodTri(cls, sel, spec->newIMP, spec->origOut, spec->name)
: SZLGHookInstanceMethodTri(cls, sel, spec->newIMP, spec->origOut, spec->name);
spec->state = r;
}
// 门控的两个 hook（表头索引 0、1）都装上了，立刻把 sharedState 置 YES
// （登录可能已经发生过，update…ForAccountLogin: 不会再跑）。
if (!gSZLGGlassStateForced && gSZLGHookSpecs[0].state == 1 && gSZLGHookSpecs[1].state == 1) {
gSZLGGlassStateForced = YES;
SZLGForceGlassStateEnabled();
}
}

static BOOL SZLGAllHooksResolved(void) {
for (int i = 0; i < gSZLGHookSpecCount; i++) {
if (gSZLGHookSpecs[i].state == 0) return NO;
}
return YES;
}

// 安装重试：每 2 秒重试一次没装上的（类还没加载的），直到全部
// 装上 / 永久跳过、或 120 秒后放弃。重试只按 hook 逐个来——
// 组标记位那套已经删了（见上面安装表注释）。
static int gSZLGInstallRetryCount = 0;
static BOOL gSZLGRetryScheduled = NO;
static id gSZLGActiveObserver = nil;

static void SZLGScheduleInstallRetry(void);

static void SZLGRetryPendingInstalls(void) {
    gSZLGRetryScheduled = NO;
    if (!gSZLGGatePassed) return;
    SZLGInstallPendingHooks();
    if (SZLGAllHooksResolved()) {
        NSLog(@"[WeChatLiquidGlass] all hooks installed/resolved (retry %d)", gSZLGInstallRetryCount);
        return;
    }
    gSZLGInstallRetryCount++;
    if (gSZLGInstallRetryCount >= 60) {
        NSMutableString *pending = [NSMutableString string];
        for (int i = 0; i < gSZLGHookSpecCount; i++) {
            if (gSZLGHookSpecs[i].state == 0) [pending appendFormat:@"%s; ", gSZLGHookSpecs[i].name];
        }
        NSLog(@"[WeChatLiquidGlass] install retry gave up after 120s; still pending (class not loaded yet): %@", pending);
        return;
    }
    SZLGScheduleInstallRetry();
}

static void SZLGScheduleInstallRetry(void) {
    if (gSZLGRetryScheduled) return;
    gSZLGRetryScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        SZLGRetryPendingInstalls();
    });
}

// 回到前台时再给一次机会：用户 120 秒后才打开聊天 / 搜索页，
// 那个类那时才加载进来——重试循环已经放弃了，这里重新计数再跑。
static void SZLGOnAppBecameActive(NSNotification *note) {
    (void)note;
    if (!gSZLGGatePassed) return;
    if (SZLGAllHooksResolved()) return;
    if (gSZLGRetryScheduled) return;
    gSZLGInstallRetryCount = 0;
    SZLGScheduleInstallRetry();
}

#pragma mark - 入口

__attribute__((constructor))
static void SZLGInit(void) {
    @autoreleasepool {
        NSLog(@"[WeChatLiquidGlass] v%@ loading, WeChat %@, iOS %@",
              kSZLGVersion, SZLGWeChatVersion(),
              [[UIDevice currentDevice] systemVersion]);
        // 启动门控：(a) iOS + 系统玻璃类，(b) 微信版本。
        // 不过：一个 hook 都不装，微信原样运行。
        SZLGEvaluateGate();
        if (!gSZLGGatePassed) {
            NSLog(@"[WeChatLiquidGlass] rolled back at launch: %@",
                  gSZLGGateFailReason ?: @"unknown");
            return;
        }
        // 全部 hook 按安装表装一遍（门控是第一件，其余都只在门控通过后装）。
        SZLGInstallPendingHooks();
        // 类还没加载的，每 2 秒重试一次没装上的，直到全部装上 / 跳过、
        // 或 120 秒后放弃；回到前台时再给一次机会。
        SZLGScheduleInstallRetry();
        gSZLGActiveObserver = [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            SZLGOnAppBecameActive(note);
        }];
    }
}
