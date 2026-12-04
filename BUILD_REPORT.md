# 微信液态玻璃 v1.0.0 — 构建与静态验证记录

- 日期：2026-12-04
- 目标：微信 8.0.81+，真系统液态玻璃，路线 A（只做 iOS 26/27 的 Duo 解锁）
- 源码：`WeChatLiquidGlass.m`（纯 ObjC + 运行时 swizzle，不依赖 Substrate / ElleKit / Logos）+ theos rootless 工程（Makefile / control / Filter plist）
- 交付形式：**只给源码，不发 deb**。下面列出的 deb 只为本地验证编出来的，留在构建机上，不交付。
- **版本已升到 1.0.7**：2026-12-04 起版本号自动更新，不用 Suzuki 定，每次有改动的新构建自动升一位补丁号（1.0.6 → 1.0.7）；control 的 `Version` 和源码 `kSZLGVersion` 都已改成 1.0.7。

## 2026-12-04 v1.0.7：安装机制审计 + 三处重修（右划 / 搜索页对齐 / 底栏后置 hook）

**已确认的区分证据（Suzuki 17:23 截图 + 17:26 截图，1.0.6）：** 底栏还是玻璃——插件在加载、门控解锁和老 hook（灰色点按色、底栏 tint）都生效；单是 1.0.5/1.0.6 新加的 hook（右划、搜索页对齐、标题边效、底栏后置改色）全没起作用。底栏发白在 1.0.6 的 1:1 单聊“小七”里又出现了（17:26 截图），不再是“群聊堆叠布局才出问题”——1.0.5 给底栏加的后置 hook（`layoutSplitGlassInput` / `applyPendingSplitGlassLayout` / `updateSplitGlassSendContentAnimated:` / `setInputMode:animated:` / `didMoveToWindow` 后面跟的改色）跟右划 / 对齐 / 标题那几个一样，很可能根本没装上。三处新功能同时全灭，指向安装机制，不是三处各自的头文件错误。

### JOB 0 — 安装机制审计（主任务，读完全部 2,509 行源码）

**先说没有的那条：没有“标记先置上”这个 bug。** 九个安装函数（`SZLGInstallGateUnlock`、`SZLGInstallGrayPressColor`、`SZLGInstallChatTitleGlass`、`SZLGInstallChatTitleOverlapFix`、`SZLGInstallChatNavBarEdgeEffect`、`SZLGInstallInputBarGlassFix`、`SZLGInstallMainTabSearchGlass`、`SZLGInstallSearchPageAlign`、`SZLGInstallSwipeBack`）全都是先查类、再 swizzle、成功了才置自己的“已装”标记；类找不到时标记根本不置，重试循环下次会再试。旧报告里“1.0.5 的安装时机修法没生效，3 秒那次用户可能还在主页”那条推断是错的——问题不在时机。

**真正找到的结构缺陷：组标记位把主 hook 和次要 hook 混成一个位。** 一个安装函数管一组 hook，组里只要主 hook 成功、标记一置，重试循环就再也不进这个组，组里其他 hook 的返回值直接被丢掉——次要 hook 悄悄没装上，没人知道。源码证据（v1.0.6 版 `WeChatLiquidGlass.m`）：

- `SZLGInstallInputBarGlassFix`：`layoutSplitGlassInput` / `applyPendingSplitGlassLayout` / `updateSplitGlassSendContentAnimated:` / `setInputMode:animated:` / `didMoveToWindow` 五个后置 hook 的返回值全丢掉，只凭 `layoutSubviews` 一个 hook 置标记，日志还无条件写“layoutSubviews + split-glass re-apply hooks”——1.0.5 的底栏修法（状态驱动 + 这几个入口后补改色）里，主 hook（layoutSubviews 的 tint）在跑、五个后置 hook 没装上，微信在 layout 之后重刷按钮颜色的那一下没人再改回来。这就对得上 1.0.6 单聊“小七”又白回来：layoutSubviews 的 tint 还在跑，但按钮的浅色是 `applySplitGlassButtonLayout:` 那步落快照时刷的，之前根本没挂它。
- `SZLGInstallMainTabSearchGlass`：`setUnactiveStyle` / `setUnactiveStyleWithEnableRestore` / `setUnactiveStyleWithEnableRestoreNoRightBarButton` / `restore` / `updateMainFrameSearchAppearance` 五个样式重刷入口的返回值全丢掉。
- `SZLGInstallSwipeBack`：五个导航 hook 的结果 OR 成一个位（`any |= …`）——`UINavigationController.viewDidLoad` 是 UIKit 的类、永远找得到，所以这个位永远是 1，`MMUINavigationController.viewDidLoad` / `MMTabBarBaseNavigationController.viewDidLoad` / `pushViewController:animated:` / `setViewControllers:` 四个微信导航类的 hook 一次没装上也永远不再重试。
- `SZLGInstallChatTitleOverlapFix`：标记是 `okLayout || okApply || okTitle`——三个 hook 里一个成了就算整组装好。

**swizzle helper 本身是对的**（`class_addMethod` 优先的写法：继承来的方法挂在子类自己身上，类自己的方法走 `method_setImplementation`），**重试循环的结构也是对的**（`dispatch_after` 2 秒 × 60 次 = 120 秒）。问题只在组标记位。

**修法：全部 hook 改成一张安装表，每个 hook 自己一个 state。** `gSZLGHookSpecs`（31 项，`SZLGHookSpec`：日志名 / 类名 / 方法名 / 新实现 / 原实现指针 / 是不是类方法 / state），state：0 = 待装，1 = 已装，-1 = 方法不存在、永久跳过。`SZLGInstallPendingHooks()` 每轮只重试 state == 0 的，类用 `objc_getClass` 每次现查（类可能后加载）；每个 hook 的成败都记一条日志（类还没加载的不记，免得 2 秒一次刷屏；120 秒放弃时汇总一次哪些还挂着）。三态 helper `SZLGHookClassMethodTri` / `SZLGHookInstanceMethodTri` 返回 1 = 装上（记一次成功日志）、0 = 类不在（静默、等重试）、-1 = 方法不在（记一次、永久跳过）。表的前两项必须是门控的两个 hook（`SZLGInstallPendingHooks` 靠索引 0、1 判断门控装没装上，好立刻把 sharedState 置 YES）。九个 `SZLGInstall*` 函数、九个组标记位、两个旧 BOOL helper 全删了。另加回到前台再给一次机会：`UIApplicationDidBecomeActiveNotification` 回来时，没装全、又没在重试，就把重试计数清零再跑一轮（用户 120 秒后才打开聊天 / 搜索页，那个类那时才加载进来）。

**一个编译教训：** `@selector(...)` 在静态初始化里不是编译期常量（theos clang 11.1.0，`initializer element is not a compile-time constant`），表里存的是方法名字符串，安装时 `NSSelectorFromString` 现解析。

### JOB 1 — 全屏右划没作用（1.0.6，Suzuki 17:23 截图）

**诊断重排（安装审计之后）：**
1. **【最可能】右划的安装点 hook 本身就没装上。** 上面 JOB 0 的证据：`SZLGInstallSwipeBack` 的 OR 位让 `UINavigationController.viewDidLoad` 一个 UIKit hook 永远把位顶成 1，四个微信导航类的 hook 一次没装上也永远不再重试——`viewDidLoad` / `push` / `setViewControllers:` 兜底全是微信导航类，右划的手势根本没人装。1.0.7 的安装表把这五个安装点拆成各自的 state，逐个重试。
2. **【可能，独立于安装】以前的 `shouldBegin` 还要求系统返回手势是 enabled 的。** 微信自己实现了一套交互式返回（`MMUINavigationController.h`：`-shouldInteractivePop`、`-navigationController:interactionControllerForAnimationController:`、`-DispatchPopViewControllerAnimated:`、`-navigationController:animationControllerForOperation:fromViewController:toViewController:`），系统手势在微信的导航栏控制器上很可能就是关着的——那我们自己的手势也被这行一起拦住了，全屏右划永远不启动。`SZLGEnsureSwipeBackInstalled` 里“系统手势没开就不装”那行也是同一个错。1.0.7 两处都删了：系统手势关不关，跟我们自己的手势能不能启动没关系。
3. **【可能】KVC `targets` 在 iOS 27 上拿不到内部 target。** 以前拿不到就直接 return、不装手势。1.0.7 先试 `targets`，再试 `_targets`（iOS 27 可能改了内部字段名）；两个都拿不到就走兜底——我们自己的 pan + `UIPercentDrivenInteractiveTransition` 驱动（`SZLGSwipeBackFallbackDriver`，FDFullscreenPopGesture 那套业界标准做法）：Began 时调 `[nav popViewControllerAnimated:YES]`，UIKit 在开始过渡时问导航栏控制器的 delegate 要 interaction controller——`MMUINavigationController` 自己就是自己的 delegate（它实现 `-navigationController:interactionControllerForAnimationController:`，头文件里声明），我们把那个方法 hook 住，只有当我们自己的 pan 正在驱动一次返回时才返回我们自己的过渡，其余时候原样调原实现。微信自己的动画控制器（`animationControllerForOperation:…`，我们不碰）照常工作，过渡还是交互式的（跟手、可取消），不是 gesture 结束时直接 `popViewControllerAnimated:`。pop 被顶页拦住（`shouldInteractivePop` 返回 NO 等）时过渡根本不开始，`transitionVended` 还是 NO，后面什么都不做、直接清理，不会卡住一个半截过渡。**边界：** 如果微信的 delegate 根本不是导航栏控制器自己，这个 hook 永远不会跑，兜底驱动就静默不工作——KVC 那条主路不受影响；日志里能看到兜底驱动装没装上。
4. **【已排除】delegate 的别的条件。** `requires-system-gesture-to-fail` + `scroll-pan-to-fail` + `UIControl`  decline 是三个独立的判断，不是“全都要过才启动”的叠加；竖向列表的 pan 在横划时会快速失败，返回能启动。`shouldBegin` 里只剩栈深、顶页是不是看图 / 看视频页、方向是不是往右的横划。
5. **【已排除】看图 / 看视频页的排除太宽。** 类名兜底（`ImageBrowse` / `VideoBrowse` / …）只对类名做子串匹配，普通聊天页、列表页的类名里没有这些子串；`topViewController` 是 nil 时保守返回 YES（不启动）——聊天页 VC 拿得到，不会误拦。

**修法（全屏右划规格不动：全屏任意位置往右划都返回，所有页面，图片 / 视频页除外，没有开关）：** (a) 安装表逐个重试五个安装点；(b) 删掉两处“系统返回手势 enabled”门；(c) KVC 先 `targets` 再 `_targets`，拿不到走兜底交互式驱动；(d) 兜底驱动的 interaction-controller hook 只在我们自己的 pan 激活时返回自己的过渡。

### JOB 2 — 搜索页依旧错位（1.0.6，Suzuki 17:23 截图）

**诊断重排（安装审计之后）：**
1. **【最可能】搜索页对齐的 hook 本身就没装上。** `SZLGInstallSearchPageAlign` 在 v1.0.6 里也是组标记位那套（JOB 0 同款问题）——`viewDidLayoutSubviews` / `refreshSearchBarContainerLayout` 两个 hook 里一个成了就算整组装好，另一个没装上也不再重试。
2. **【可能，独立于安装】对齐基准拿错了。** 1.0.6 拿 `searchBoxGlassContainer`（玻璃底容器，背景视图）当 pill 对中心；它的 frame 未必跟可见 pill（`searchBox`，`UIStackView`，就是屏幕上那条 pill 本身）一样大 / 一样高——容器比 pill 高一点、中心就偏一点，返回按钮对到容器中心上，看着还是错的。1.0.7 改成优先用 `searchBox`，容器只当退路。
3. **【可能】微信的约束那一下在我们对齐之后跑。** 搜索框的位置是 `-updateSearchBarConstraints`（`WCSearchViewController.h:198`）管的，它跑完才定搜索框的最终位置；只在 `viewDidLayoutSubviews` / `refreshSearchBarContainerLayout` 后面对齐，约束那一下可能还没跑，对齐会被它盖掉。1.0.7 新 hook `-updateSearchBarConstraints`，跑完原实现再跟一次对齐。
4. **【未排除，但加了诊断】`backIconView` 是不是屏幕上那个“<”。** `MMUIButton *_backIconView` 在 `WCSearchViewController.h` 里是声明的，但可见的“<”也可能是 bar-button item 的 custom view。1.0.7 在 `backIcon` / `searchBar` 是 nil 时每个搜索页记一次诊断日志（`search page back align: backIcon=nil searchBar=yes, skipped`），下次真机验证看这条日志就能定，不用再猜。
5. **【已排除】坐标换算。** 两个中心都换算到 `navBarContainerView` 同一个坐标系里再比，`convertPoint:fromView:` 用的是各自的 superview，换算本身是对的。

**修法（只修对齐，不猜像素）：** (a) 安装表逐个重试三个对齐 hook；(b) 对齐基准改成 `searchBox` 优先、容器退路；(c) 新 hook `-updateSearchBarConstraints`，跑完原实现再对齐一次；(d) `backIcon` / `searchBar` 为 nil 时记一次诊断日志。

### JOB 3 — 聊天页标题依旧重叠（1.0.6，Suzuki 17:23 截图；17:26 小七截图里标题还是透着、跟贴纸重叠）

**诊断重排（安装审计之后）：**
1. **【最可能】边效开关的 hook 本身就没装上。** `SZLGInstallChatNavBarEdgeEffect` 在 v1.0.6 里也是组标记位那套——边效开关 hook 和标题胶囊 hook 混在一个安装函数里，主 hook 一成功就再也不重试组里其他 hook。1.0.7 的安装表把边效开关拆成独立的一项，逐个重试。安装审计修完之后，这条是第一嫌疑。
2. **【仍未证实】微信根本不在直板机上读这个 getter。** 头文件只能证明 `shouldShowLiquidGlassNavigationBarEdgeEffect` 这个方法存在（`BaseMsgContentViewController.h:772`，`MMUIViewController.h:565` 也声明了它，26 个头文件里有这个声明），**证明不了谁调它、调它的调用点前面有没有先判 `isiPhoneDuo` / 服务端灰度**——头文件里没有调用点。如果调用点先判 Duo，那我们把 getter 返回 YES 也没用。**这条如果属实就是阻塞项：** 修它要动调用点的门，而 `DeviceInfo +isiPhoneDuo` 还是不碰（没有 Suzuki 明确说可以碰，绝不碰），所以这里只写结论、不修。下一条能钉死的路还是拿解密后的 8.0.81 二进制反编译 `shouldShowLiquidGlassNavigationBarEdgeEffect` 的调用点。
3. **【仍未证实】边效条盖不住标题中间。** `MMNavigationBarEdgeEffectView.h`：渐变条，`edgeEffectHeight` / `solidFraction` / `usesLinearGradient` / `gradientDirection` / `effectColor` / `effectView` / `refreshBlurEffect`——它有高度（`edgeEffectHeight`），高度是 VC 的 `-navigationBarLiquidGlassEdgeEffectHeight` 给的，头文件给不出这个数；如果它只是顶栏底边一条细渐变，标题中间还是透的，那边效这条路就修不了标题。胶囊那条路（`attachCapsuleGlassBackgroundToEntryView:`）在结构上已经是死的（`UIView+GlassEffect.h` 里玻璃组机制全是围着 `barButtonItem` 转的，标题 label 不是 `barButtonItem`）——如果边效条也盖不住，**原生标题玻璃这条路在头文件层面就没有活口了**，要如实写，不编第三条路。下一条能钉死的路还是拿解密后的 8.0.81 二进制反编译 `attachCapsuleGlassBackgroundToEntryView:` 和 `updateLiquidGlassMaterial`，看它们内部到底检查了什么。

**修法（1.0.7 只做安装审计这一件）：** 边效开关 hook 拆成独立的安装表项，逐个重试；退路（整条栏材质）不再被饿死（1.0.6 已做）；每个 early return 都有日志（1.0.6 已做）。(b)(c) 两条头文件定不了，如实写，不编新调用。

### 底栏发白（1.0.6 单聊也复现，Suzuki 17:26 截图“小七”）

**诊断更新：** “群聊堆叠布局才出问题”这个解释被 1:1 单聊也白回来削弱了。更可能的是 JOB 0 同款：1.0.5 给底栏加的五个后置 hook（`layoutSplitGlassInput` / `applyPendingSplitGlassLayout` / `updateSplitGlassSendContentAnimated:` / `setInputMode:animated:` / `didMoveToWindow`）跟右划 / 对齐 / 标题那几个一样，根本没装上——`layoutSubviews` 的 tint 还在跑（16:38 Tina 截图图标深色就是它），但微信在 layout 之后重刷按钮颜色的那一下没人再改回来。

**修法（1.0.7，两件）：** (a) 安装表把这五个后置 hook 拆成各自的 state，逐个重试；(b) 新 hook `MMInputToolView -applySplitGlassButtonLayout:` 的**后置**改色——只 hook、不调它。按钮的浅色就是微信自己排按钮的那一步（落布局快照时）刷的，之前没挂它，改色只在 `layoutSubviews` 里做，被这一步盖掉之后再也没人改回来。**跟 2026-12-04 崩溃的区别：** 那次是插件自己调它，还传错了参数（UIButton，不是布局快照）；这次是 hook 它，只在微信自己调它（传的一定是真的 `MMInputGlassLayoutSnapshot`）之后跑一次改色，我们自己一个字都没调它。原实现照跑（参数原样转发），崩溃那条路碰不到。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：第一次编不过，修了一个编译错：`@selector(...)` 在静态初始化里不是编译期常量（`initializer element is not a compile-time constant`），安装表里改存方法名字符串，安装时 `NSSelectorFromString` 现解析；改完一次编过，零编译错
- 验证 deb（构建机上，不交付、**不拷进 `~/workspace/WeChatLiquidGlass/packages/`**——1.0.7 改完用 GitHub 打包，走公共仓库，由父代理做那步）：`com.suzuki.wechatliquidglass_1.0.7_iphoneos-arm64.deb`，**19,722 字节**，sha256 `d80e77bcb6f7192a2534e30d14117b8f458e39b6d60ba89670eb5c12952fceeb`（v1.0.6 验证版是 18,678 字节）
- dylib（包内，已 strip + 签名）：**105,280 字节**，sha256 `c171575380766693f83c35f26a299356017ffe4e66f547ec1bf390d2c71b9319`（v1.0.6 是 104,384 字节）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 **1.0.7**（自动升补丁号，不用 Suzuki 定），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）
- 源码：`WeChatLiquidGlass.m`，2,602 行（v1.0.6 是 2,509 行）；安装表 31 项（门控 2、灰色点按 2、标题胶囊 1、标题重叠 3、边效开关 1、输入栏 7、主页搜索栏 6、搜索页对齐 3、右划 6）
- 静态检查全过：`lipo` thin arm64 非 fat；`otool -L` 只链 Foundation / CoreFoundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem（+ 自身 `@rpath`）；`nm -u` 含 Glass 的符号 0，`isDuo` / `isFoldable` / `shouldUseGlass` 0；dylib 字符串：`UIBlurEffect` 0、`insertSubview` 0、`setupGlass` 0；`applySplitGlassButtonLayout` **3**（这次是预期内的变化——1.0.7 新加了它的后置 hook，方法名字符串必然进二进制：安装表里的日志名、安装表里的方法名、后置 hook 里那条日志；源码 grep 确认：没有一行代码直接调它，只有 hook 注册 + 替换函数定义 + 注释，1.0.3–1.0.6 的“0 次”要求已不适用，改成“不直接调它”）；`UIVisualEffectView` 3（全是守卫 / 日志字符串，跟 1.0.2 一样）；新 hook 名在列（`navigationController:interactionControllerForAnimationController:`、`updateSearchBarConstraints`、`applySplitGlassButtonLayout:`、`targets` / `_targets` 日志）

### 真机验证清单（1.0.7 装机后，先看日志、再看效果）

**先看日志（装机后打开微信、等 10 秒、再打开一个聊天页、再进一次搜索页，拉日志搜 `[WeChatLiquidGlass]`）：**
- `all hooks installed/resolved`——31 项全装上 / 全跳过，安装表没有挂着的。
- 每条 `installed:` 日志——重点是这几条在不在：`MMUINavigationController viewDidLoad`、`MMTabBarBaseNavigationController viewDidLoad`、`WCTabBarBaseNavigationController pushViewController:animated:`、`MMUINavigationController setViewControllers:`（右划的安装点）、`WCSearchViewController viewDidLayoutSubviews` / `refreshSearchBarContainerLayout` / `updateSearchBarConstraints`（对齐）、`BaseMsgContentViewController shouldShowLiquidGlassNavigationBarEdgeEffect`（边效开关）、`MMInputToolView layoutSplitGlassInput` / `applyPendingSplitGlassLayout` / `updateSplitGlassSendContentAnimated:` / `applySplitGlassButtonLayout:`（底栏后置）。
- `method absent, skipped permanently`——哪个 hook 记了这条，就是它的方法在 8.0.81 里根本不存在（头文件声明 ≠ 二进制里真有），如实报回来。
- `install retry gave up after 120s; still pending`——哪个 hook 还挂着，就是它的类 120 秒都没加载进来（或 constructor 时还没注册），如实报回来。
- `swipe-back installed on … (KVC driver, key=targets)` 还是 `(fallback interactive driver)`——KVC 那条主路走没走通，日志里直接写了；如果是 fallback，右划的过渡还是交互式的（跟手、可取消），但要多测几遍松手一半取消回弹。
- `search page back align: backIcon=nil …`——如果出现这条，说明屏幕上那个“<”不是 `backIconView` 这个 ivar，对齐无从谈起，报回来。

**再看效果：**
- 右划：聊天页、列表页、发现页、设置页右划跟手、松手一半取消回弹；点开聊天里的图片 / 视频后右划不返回（还是看图自己的手势）；聊天列表左滑删除还好不好使；输入框里右划、滑块页面右划不误触。
- 搜索页：返回箭头和搜索框在同一行，聚焦、键盘升起、转屏之后还齐不齐。
- 标题：聊天页顶部现在有没有玻璃底、名字还透不透、点标题还进不进资料页、打字中提示还更不更新。
- 底栏：切聊天（1:1 ↔ 群聊）后底栏还白不白、键盘升降后、语音↔键盘切换后、输入框里打字出现发送按钮后，图标清不清晰、输入框胶囊还白不白。
- 回归：灰色点按色、底栏玻璃、启动不崩（1.0.2 崩溃场景：装上 4 秒后进聊天页）。


## 2026-12-04 v1.0.6：搜索页返回和搜索框对齐 + 聊天页标题新路（边效开关）

两件事都在这一版里。

### JOB 1 — 搜索页返回和搜索框不在一行（Suzuki 实测：装了 1.0.5，搜索页截图 17:05——搜索出来了，但左上角返回“<”和搜索框不在同一条中心线上）

**诊断排序（头文件证据）：**
1. **【最可能】我们改了搜索框的高度，返回按钮没跟着动。** `WCSearchBar.h` 里 Duo 统一样式盒子有自己的高度约束 `_duoUnifiedBoxHeightConstraint`，`-updateDuoUnifiedBoxLayout` 会排它；1.0.4–1.0.5 对全部 `WCSearchBar` 实例都调它，搜索页那个实例的搜索框也被改高了。而搜索页 VC（`WCSearchViewController.h`）是按原来那套顶栏行高排返回按钮的（`MMUIButton *_backIconView`，`-layoutDuoCardNavigationItems` / `-duoApplyTopRowLeftSlotIfNeeded` / `-duoTopNavRowHeight` / `-duoSearchBarBackIconOffset`），直板机上它走 legacy 布局，返回按钮还定在旧行高中心上——一边动了、一边没动，中心线错开。
2. **【同根】实例没分清。** 以前的注释说“只限主 Tab 在头文件里区分不出来”是错的——`WCSearchBar` 的 `presentingViewController` 在搜索页实例上就是 `WCSearchViewController` 本身（`WCSearchBar.h`：`WCSearchViewController *_presentingViewController`），主 Tab 那个实例没有它，这就是区分点。
3. **【不太可能】玻璃容器的内边距把输入框顶歪了。** 容器是背景视图，动的是搜索框内部的文字位置，不是搜索框外框的中心，解释不了返回按钮和整个搜索框错开。

**是不是微信自己本来就错开：不是。** 微信自己有对齐机制，头文件里一整套就是干这个的：`-isNavigationAlignedSearchRowActive`、`-navigationContentBandCenterY`、`-searchRowCenterOffsetInSearchBar`、`-navigationAlignedSearchBarTop`、`-shouldAlignSearchRowWithNavigationBar`——这行天生就是对齐的，错开是我们改出来的。设备上的反证也很便宜：关掉插件再进搜索页，返回和搜索框应该回到同一行（没做这步对照，写在这里备查）。

**修法（两步，都是原生布局，不猜像素）：**
- (a) `SZLGApplyMainTabSearchGlassInner` 里先认实例：`presentingViewController` 是 `WCSearchViewController` 就是搜索页实例——它不再做 Duo 盒子高度那步（`duoUnifiedBoxEnabled` 不置、`updateDuoUnifiedBoxLayout` 不调）；玻璃那步（入口 + 容器 + 可见度）照旧做。主 Tab 实例照旧。`duoCardCapsuleStyleEnabled` 两边都留着（它改的是胶囊样式——圆角 / 颜色，不是高度）。
- (b) 新 hook：`WCSearchViewController -viewDidLayoutSubviews` + `-refreshSearchBarContainerLayout`（都在头文件里声明），跑完原实现后把返回按钮（`backIconView`）的 `centerY` 对齐到搜索框（`searchBoxContainer`，没有就用 `searchBox`，再没有用搜索栏自己）的中心，两个中心都换算到 `navBarContainerView` 同一个坐标系里再比，差 0.5pt 以上才动；动的是返回按钮，不动搜索框（搜索框的位置是 `-updateSearchBarConstraints` 管的，动它会跟约束打架）；返回按钮自己的玻璃（`duoBackGlassView`，微信自己建的，直板机上一般没有）如果在，一起平移同样的差值；每次 layout 都重算——转屏 / 键盘升降 / 聚焦都会再走 layout，对齐一直跟得上。
- 没用的两条：`-duoApplySearchBarTopOffset:`（语义没钉死——是加到当前 top 上、还是设绝对 top、Duo 场景外给什么值才对，头文件定不了），直接设 `centerY` 语义是确定的；那几个对齐 getter（`-navigationContentBandCenterY` 等）是只读的计算值，没有对应的 setter，调不动。

### JOB 2 — 聊天页标题还是透着重叠（Suzuki 实测：装了 1.0.5，标题依旧没变——1.0.5 的安装时机修法没生效）

**事实：** 1.0.5 已装，标题还是透的、跟消息气泡重叠。1.0.5 的修法（2 秒重试、守卫分流、过渡页查找、`updateTitleForNavigationItem:` 挂点）没起作用。

**新鲜诊断排名（带头文件 / 源码证据）：**
1. **【最可能，新证据】胶囊那条路在结构上就是死的 + 退路被饿死，两条一起没跑出可见效果。** 证据在 `UIView+GlassEffect.h`：整个玻璃组机制全是围着 `barButtonItem` 转的——`+glassGroupForSourceView:barButtonItem:itemLists:barRoot:`、`+glassGroupInBarHierarchy:sourceView:barButtonItem:`、`+enclosingSystemBarGlassGroupForSourceView:barButtonItem:`、`+glassItemListsForNavigationItem:`、`+glassViewForBarButtonItem:inWindow:`。标题 label 不是 `barButtonItem`，也不在任何玻璃物品清单里，`attachCapsule…` 内部找顶栏层级里的玻璃组大概率找不到，返回 nil。退路这边：`MMUINavigationBar` 的 `-updateLiquidGlassMaterial` / `-refreshLiquidGlassEdgeEffect` 刷的是 `_liquidGlassEdgeEffectView`，而这个边效视图是聊天页 VC 自己的开关 `BaseMsgContentViewController -shouldShowLiquidGlassNavigationBarEdgeEffect` 造出来的（`BaseMsgContentViewController.h`：`bottomEdgeEffectView`、`navigationBarLiquidGlassEdgeEffectHeight`、`navigationBarLiquidGlassEdgeEffectTintColor`、`initCustomNavigationBar`）；直板机上这个开关是 NO，边效视图根本没建，材质方法调了也没东西可刷，等于空操作。两条路死在同一个根上：顶栏玻璃的源头开关没开。
2. **【可能】退路被前面 early return 一起拦住。** v1.0.5 之前退路只在 attach 返回 nil 或守卫触发时才跑，标题入口那一步（`currentContentView` / `titleLabel` / frame / 文字）任何一个没拿到，退路也跟着一次都没跑过；而且那些 early return 全是静默的，设备上哪一步断了根本看不出来。
3. **【已排除】安装时机。** 主二进制里的类在启动时就全注册进 runtime，`objc_getClass` 在 constructor 里就能找到，2 秒重试跑 120 秒更是兜底——1.0.5 的 hook 装得上，问题不在装不上。
4. **【已排除】子类重写 `layoutSubviews` 不调 super。** 头文件里 `WCCustomNavigationBarContentView` / `WCCustomNavigationBarItemContentView` / `WCCustomNavigationBar` 全都没有子类。
5. **【已排除】类检查。** 头文件里能找到的 `BaseMsgContentViewController` 子类全是品牌 / 企业 / 机器人这类特殊聊天，1:1 / 群聊没有单独的子类——聊天页 VC 就是基类本身或其子类，`isKindOfClass` 能过。

**修法（原生优先）：**
- (a) **新路：开聊天页 VC 自己的边效开关。** hook `BaseMsgContentViewController -shouldShowLiquidGlassNavigationBarEdgeEffect`，让这个只读 BOOL getter 返回 YES（跟门控解锁同一套路：不调原实现、不传参、不碰别的；`SZLGHookInstanceMethod`，类方法不是元类方法）。hook 在插件启动时就装好，聊天页 VC 是之后才创建的，微信自己的代码在建顶栏时读到的就是 YES，自己把边效视图建起来、自己显示。**不碰的两个方法：** `-shouldShowLiquidGlassBottomEdgeEffect`（头文件里看不出它管的是哪条边，目标不明，不碰）；`-navigationBarLiquidGlassEdgeEffectHeight`（只给高度，头文件给不出该是多少，编一个数就是猜，不碰）。
- (b) **退路不再被饿死。** `SZLGApplyChatTitleCapsuleGlass` 里确认是聊天页后，先跑一次整条栏材质退路（每个顶栏一次，关联标记守卫），再去找标题贴胶囊；退路里多了 `-updateLiquidGlassEdgeEffect`（`MMUINavigationBar.h` 里声明的），三个方法一起调（刷材质 + 刷边效视图 + 重建边效视图）。
- (c) **每个 early return 都记一条日志**（顶栏 nil、VC nil / 不是聊天页——含 VC 类名、`currentContentView` nil、标题入口 nil、文字为空、frame 为空），下次真机验证能从日志里看出断在哪一步，不用再猜。
- **评估过、没做的路：** `titleView` 是 nil 时硬造一个 `MMLiquidGlassAdaptiveTitleView` 设上去——它没有 `_glassView` 这类 ivar（相册那个有），玻璃是不是自己画头文件定不了；而且它会顶掉活的 `titleLabel`，打字中提示（`-updateTitleForNavigationItem:` 直接改 label）可能跟不上。先不开这条，等边效开关这版的结果。

**仍未证实（头文件定不了，如实写，不猜）：** 边效视图（`MMNavigationBarEdgeEffectView`，渐变条，`edgeEffectHeight` / `solidFraction` / `usesLinearGradient` / `effectColor` / `refreshBlurEffect`）到底盖不盖得住标题那一块——它的高度是 VC 的 `-navigationBarLiquidGlassEdgeEffectHeight` 给的，头文件给不出这个数；如果它只是顶栏底边一条细渐变，标题中间还是透的，那就得再想别的路。`attach…` 到底返不返 nil、退路三个方法到底跑没跑，这次加了日志，真机验证时看日志才能定。如果 1.0.6 标题还是透的，**下一条能钉死的路还是拿解密后的 8.0.81 二进制反编译** `attachCapsuleGlassBackgroundToEntryView:`、`shouldShowLiquidGlassNavigationBarEdgeEffect` 的调用点、`updateLiquidGlassMaterial`，看它们内部到底检查了什么。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.6_iphoneos-arm64.deb`，**18,678 字节**，sha256 `27c7abdcdb5a87fdcf3b4f7402f754a4b2857a80f3663985d88410ae2b474001`（v1.0.5 验证版是 17,122 字节）
- dylib（包内，已 strip + 签名）：**104,384 字节**，sha256 `72e7a3b9700650a437a9d3c812b799c45783ef93fe62e5a9d5bf0764966dee74`（v1.0.5 是 104,288 字节）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 **1.0.6**（自动升补丁号，不用 Suzuki 定），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）
- 源码：`WeChatLiquidGlass.m`，2,509 行（v1.0.5 是 2,182 行）
- 静态检查全过：`lipo` thin arm64 非 fat；`otool -L` 只链 Foundation / CoreFoundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem（+ 自身 `@rpath`）；`nm -u` 含 Glass 的符号 0，`isDuo` / `isFoldable` / `shouldUseGlass` 0；dylib 字符串：`UIBlurEffect` 0、`insertSubview` 0、`setupGlass` 0、`applySplitGlassButtonLayout` **0**（仍删干净）；新原生名在列（`shouldShowLiquidGlassNavigationBarEdgeEffect` 3、`updateLiquidGlassEdgeEffect` 1、`backIconView` 1、`searchBoxContainer` 1、`presentingViewController` 1、`setDuoUnifiedBoxEnabled:` 1、`updateDuoUnifiedBoxLayout` 1、`duoBackGlassView` 1）；门控名在列（`isLiquidGlassRedesignEnabled` 2）；源码 grep `applySplitGlassButtonLayout` = 7 处，全是 `//` 注释。

三件事都在这一版里。

### JOB 1 — 底栏发白间歇出现（Suzuki 实测：16:38 截图 1:1 聊天图标深色、看得清了，16:46 截图 456人群聊又整条发白，随机出现）

**诊断排序（头文件证据）：**
1. **【最可能】微信自己的分体玻璃布局在我们的 tint 修复之后又把按钮刷回浅色。** `applyPendingSplitGlassLayout` / `layoutSplitGlassInput` 是微信自己在键盘升降、切输入模式、换聊天、发消息时调的，内部落布局快照、按玻璃样式重排按钮，浅色是玻璃模式的配色；我们的 tint 只在 `layoutSubviews` 里跑一次，微信后刷的那一下没人再改回来。v1.0.2 把 tint 放流水线前面，等于先改色、再让微信重刷盖掉。
2. **【可能】once 标记。** 输入栏在切聊天 / 键盘升降 / 语音↔键盘切换时被微信重排、重建槽位（`setInputMode:animated:`、`updateSplitGlassSendContentAnimated:`、stacked 布局 `refreshStackedLayoutIfNeeded` / `updateSplitGlassTextInsetsForStacked:`），流水线一次跑完就再也不补；群聊里还有未办事项栏（`WCGroupUndoneActionBar`）和 stacked 布局（`splitGlassStackedLayoutActive`），1:1 聊天没有——这就解释了为什么 Tina 那页好了、456人群聊那页还是白的。
3. **【可能】假底只藏一次。** `fakeTextBackgroundView` 只在 once 分支里、且 `bodySlotContentView` 非空时才藏；stacked 布局下 body 槽可能还没托管内容、或微信把它重新显示出来，白底就回来了。
4. **【不太可能单独成立】`usesLiquidGlassInputStyle` 按聊天 / 场景翻转**（只读，算什么头文件定不了）：它要是 NO，微信自己的流水线方法可能是空操作；但 tint 兜底不依赖它，图标白成这样单靠它解释不了——得跟 (1) 叠加才说得通。

**修法（原生优先）：** 顺序倒过来——流水线先跑，tint 最后改（微信重刷盖不掉我们）；流水线按状态重跑，不再 once（容器没了、pill 开关掉了、微信还挂着待更新、假底又露出来了就再跑一遍，平稳时不跑，只改 tint）；假底每 layout 都检查（容器在 + body 已托管就藏）；微信重排按钮的那几个入口（`layoutSplitGlassInput`、`applyPendingSplitGlassLayout`、`updateSplitGlassSendContentAnimated:`）后面都跟一次 tint + 假底刷新，切输入模式（`setInputMode:animated:`）和进出窗口（`didMoveToWindow`）后面跑完整修复；tint 多管一个按钮 `sendButton`（有字才出现，头文件里有 `sendButton` 属性）。`applySplitGlassButtonLayout:` 还是不调（2026-12-04 崩溃）。防重入标记还在（流水线里再调 layout 方法只做 tint + 假底刷新，不递归）。

### JOB 2 — 全屏右划返回（Suzuki 决定，2026-12-04 16:41–16:43 三问定下：全屏任意位置往右划都返回；所有页面都能划；图片、视频这些页面不加返回，只在普通页面加）

**做法：** 不自己算 pop 动画、不直接调 `popViewControllerAnimated:`（那样丢了拖动跟手的过程）。用系统自己的交互式返回过渡：从导航栏控制器的 `interactivePopGestureRecognizer` 上 KVC 拿内部 target/action（`handleNavigationTransition:`，UIKit 私有但多版本稳定的入口），建一个全屏 `UIPanGestureRecognizer` 挂在导航栏控制器 view 上，驱动同一个过渡——手势跟手、可取消、动画跟系统边缘返回完全一致。target/action 拿不到、或 target 不响应，就不装（系统边缘返回原样保留）。

**排除图片 / 视频页（头文件钉死的类，`isKindOfClass` 查，子类都算）：** 聊天里点图片 `MsgImageBrowseViewController`（`: MMUIViewController`）；通用看图 / 看视频 `MMImageBrowserViewController` / `MMVideoBrowserViewController`，都是 `MMMediaBrowserViewController`（`: MMUIViewController`）的子类，查父类一个就全盖住；`MMImagePreviewViewController`、`MMImagePreviewFullScreenViewController`、`CommonImageBrowseViewController`；拖关闭的 `MMImagePreviewBrowserController`（`WCDragToCloseViewController` 子类，查父类盖住这族）；短视频全屏 `WCSightFullPlayViewController`（`: MMUIViewController`）、`WCSightViewController`（`: FullScreenViewController`）；收藏 / 朋友圈 / 网页看图 `FavSightFullScreenViewController`、`FavFullScreenImageViewController`、`WCFinderFullScreenImageBrowseViewController`、`WCWebImageBrowserViewController`、`CardImageBrowseViewController`、`WCCardImageBrowserViewController`、`WAMediaPreviewViewController`、`EcsPreviewMediaViewController`、`WCFinderImageBrowserViewController`。再加类名兜底：类名里带 `ImageBrowse` / `VideoBrowse` / `MediaBrowser` / `ImagePreview` / `SightFullPlay` / `SightViewController` / `FullScreenImage` / `MediaPreview` / `DragToClose` 的都算（头文件里没见过的同类查看器也拦住；`FullScreenViewController` 这个父类本身没直接查——它也可能被别的非媒体全屏页用，只查上面钉死的子类）。

**别的保护：** 栈里只剩一页、或系统返回手势被关了，就不启动；只认往右的横划（`translation.x > 0` 且横向占优），竖滑、往左滑不动；要求系统边缘返回手势先失败（同一个过渡不被两个手势同时驱动）；要求 `UIScrollView` 的 pan 先失败（横向滚动的视图自己吃掉横划，竖向列表的横划会让它的 pan 快速失败；列表左滑删是往左，本来也不会触发；长按菜单不是 pan，不受影响）；落在 `UIControl` 上的触摸不接（滑块、开关这类横向控件自己用）；模态弹出的页不在导航栏控制器的 view 上，手势收不到触摸，天然排除。

**挂手势的时机：** 导航栏控制器 `viewDidLoad`（`UINavigationController`、`MMUINavigationController`、`MMTabBarBaseNavigationController` 三处都挂——微信的导航栏控制器重写了 `viewDidLoad`，`MMUINavigationController.h:29` / `MMTabBarBaseNavigationController.h:11` 都有声明，单挂一处可能收不到 super 调用）+ `WCTabBarBaseNavigationController -pushViewController:animated:`（`WCTabBarBaseNavigationController.h:17`，主框架导航栏控制器重写了 push，viewDidLoad 链万一断了这里兜底）+ `MMUINavigationController -setViewControllers:`（`MMUINavigationController.h:25`，整栈替换时兜底）。每个导航栏控制器只装一次（关联对象记一次）。`MMUINavigationController` 还重写了 `-popViewControllerAnimated:`，但那是出栈用的，不影响装手势的时机。

**仍未钉死：** `handleNavigationTransition:` 是 UIKit 私有入口，iOS 27.0.1 上是这套机制（`_UINavigationParallaxTransition` 在 1.0.2 崩溃栈里出现过），以后 iOS 大版本改了内部结构就拿不到 target，到时只装不上、不崩；图片 / 视频页的排除靠头文件里钉死的类名 + 类名兜底，头文件里没见过的同类查看器也可能被兜底拦住、或反过来漏掉。

### JOB 3 — 1.0.4 标题 / 搜索栏失效重查（Suzuki 确认：装的是 1.0.4，重启过微信，两处依旧没变）

**事实：** 1.0.4 已装、微信已重启，搜索栏还是原来那条灰胶囊，聊天页标题还是透的、跟消息气泡重叠。1.0.4 的两个修法都没在真机上起作用。

**标题诊断排名（带头文件 / 源码证据）：**
1. **【最可能】安装时机。** hook 只在插件启动 + 3 秒后重试一次时装；`WCCustomNavigationBarContentView` 只在打开聊天页时才创建，3 秒那次重试时用户可能还在主页，之后再也没人重试，hook 就永远没装上。**v1.0.5 改成每 2 秒重试一次没装上的、直到全部装上或 120 秒**（入口处 `SZLGRetryPendingInstalls` / `SZLGScheduleInstallRetry`，每个安装函数都是幂等的）。这个改动同时惠及全部 hook（门控、灰色点按、底栏、搜索栏、右划返回）。
2. **【可能】守卫把两条路一起断了。** 入口链上有 `UIVisualEffectView` 祖先时，v1.0.4 在 `SZLGApplyChatTitleCapsuleGlass` 里直接 return——胶囊没贴，整条栏退路（`updateLiquidGlassMaterial` / `refreshLiquidGlassEdgeEffect`）也没跑。v1.0.5 改成胶囊不贴、退路照样跑（退路不插视图，只让顶栏自己刷新材质，崩溃教训不适用它）。
3. **【可能】标题在 push 过渡那一页。** `currentContentView` 还是上一页的，真标题在 `transitionToContentView` 里；v1.0.5 拿不到就再去过渡那一页找（`WCCustomNavigationBarContentView.h` 有 `transitionToContentView` 属性）。
4. **【可能】标题文字是 `-updateTitleForNavigationItem:` 里重写的**（`WCCustomNavigationBarItemContentView.h`），新 label 建出来没人再贴；v1.0.5 挂了这个入口，原实现跑完后沿 superview 找到容器 contentView 再贴一次。
5. **已排除：类名 / 类检查。** `WCCustomNavigationBarContentView` 这个类头文件里确实存在（`layoutSubviews` / `applyNavigationItem:` / `navigationBar` / `currentContentView` 全有，`WCCustomNavigationBarContentView.h`）；聊天页 VC 的子类头文件里有（如 `BrandTemplateMsgContentViewController` 等 10 个 `: BaseMsgContentViewController` 的类），`BaseMsgContentViewController` 的 `isKindOfClass` 检查能过——1.0.4 那条修法本身是对的，病根在上面几条。

**搜索栏诊断排名：**
1. **【最可能】安装时机。** 跟标题同一条——hook 只在启动 + 3 秒后重试一次时装，`WCSearchBar` 所在的类如果那时还没加载就永远没装上；v1.0.5 的 2 秒循环重试同样覆盖它。
2. **【可能】样式是被刷回样式的入口刷回去的，而且刷的那一下不一定再走 `layoutSubviews`**——`WCSearchBar -setUnactiveStyle` / `-restore`、主页 VC 的 `-updateMainFrameSearchAppearance`（都在头文件里声明）；只靠 layout 里重调追不上。v1.0.5 把 `-setUnactiveStyle` / `-setUnactiveStyleWithEnableRestore` / `-setUnactiveStyleWithEnableRestoreNoRightBarButton` / `-restore` 和 `-updateMainFrameSearchAppearance` 都挂了，原实现跑完再跟一次玻璃重调，并给重调加了防重入标记（`apply…MainTabStyle` 内部也可能再调 `setUnactiveStyle`，没有标记会递归）。
3. **【可能】容器建出来但材质没建起来。** `WCSearchBoxGlassBackgroundView` 的 `materialView` / `materialEffect` 可能要调 `-updateWithCornerRadius:cornerCurve:` 才建出来，1.0.4 没调过；v1.0.5 在容器建好后调它（半径取容器高度一半，`cornerCurve` 是 `id` 类型、头文件没给值，传 nil 用默认曲线——**[猜]**，包在 `@try` 里）。
4. **已排除：类没找错。** 主页 VC（`NewMainFrameViewController`）直接持有 `WCSearchBar *_searchBar`（头文件已证实），hook 类是对的。

**仍未证实（头文件定不了，如实写，不猜）：** `applyLiquidGlassRedesignMainTabStyle` 在直板机上是不是内部直接 no-op（读 Duo 折叠状态、服务端灰度、还是别的开关）；`+[UIView attachCapsuleGlassBackgroundToEntryView:]` 内部到底要不要顶栏里先有玻璃组；`updateLiquidGlassMaterial` / `refreshLiquidGlassEdgeEffect` 在直板机上是不是空操作。如果 1.0.5 两处还是没变，**下一条能钉死的路是拿解密后的 8.0.81 二进制反编译** `applyLiquidGlassRedesignMainTabStyle`、`attachCapsuleGlassBackgroundToEntryView:`、这两个材质方法，看它们内部到底检查了什么——不要为了交差再猜一个开关上去。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.5_iphoneos-arm64.deb`，**17,122 字节**，sha256 `0dec000009ee331dfd019c81b5f69e2227571c8bb81dac0e7d175673b9620e63`（v1.0.4 验证版是 12,216 字节）
- dylib（包内，已 strip + 签名）：**104,288 字节**，sha256 `b10ccd6b95d70c607bb87bb3d2d417b423b7b48a501fe5184e1282616f3b423f`（v1.0.4 是 86,576 字节）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 **1.0.5**（自动升补丁号，不用 Suzuki 定），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）
- 源码：`WeChatLiquidGlass.m`，2,182 行（v1.0.4 是 1,535 行）
- 静态检查全过：`lipo` thin arm64 非 fat；`otool -L` 只链 Foundation / CoreFoundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem（+ 自身 `@rpath`）；`nm -u` 含 Glass 的符号 0，`isDuo` / `isFoldable` / `shouldUseGlass` 0；dylib 字符串：`UIBlurEffect` 0、`insertSubview` 0、`setupGlass` 0、`applySplitGlassButtonLayout` **0**（仍删干净）；新原生名在列（`handleNavigationTransition:` 1、`attachCapsuleGlassBackgroundToEntryView` 4、`applyLiquidGlassRedesignMainTabStyle` 1、`setUnactiveStyle` 6、`updateMainFrameSearchAppearance` 2、`updateTitleForNavigationItem:` 2、`layoutSplitGlassInput` 3、`setGlassVisible` 1、`updateWithCornerRadius:` 1、`setInputMode:` 2、`didMoveToWindow` 2）；门控名在列（`isLiquidGlassRedesignEnabled` 2）；源码 grep `applySplitGlassButtonLayout` = 7 处，全是 `//` 注释；`kSZLGInputGlassFixedKey`（v1.0.2 的 once 标记）已删，源码里 0 处。

## 2026-12-04 v1.0.4：标题 VC 类检查修错 + 搜索栏按状态重调（Suzuki 实测 1.0.3 两处依旧没变）

### 背景（真机实测）

- Suzuki 在 iPhone 17 Pro Max（iPhone18,2，iOS 27.0.1）上装了 v1.0.3，主页截图 16:38：主页搜索栏还是原来那个灰色 pill（“微信”标题和 + 号也是原样），聊天页顶部“Tina”还是透着、跟消息气泡“还有白白的鸡胸肉馅”重叠。两处依旧没变。
- 同一张截图里也有好消息：**插件在跑**——底栏三个按钮（语音 / 表情 / +）变深色、看得清了，16:24 那张还是白底白字。所以这两处不是“插件没加载 / 门控没过”（底栏玻璃胶囊也在，门控过了），是这两处各自的 hook 没起作用。诊断只查这两处，不重查加载和门控。

### （1）聊天页标题——诊断：类检查错了，两条路被同一行拦住（头文件已证实）

- v1.0.1 的 `SZLGApplyChatTitleGlass` 和 v1.0.2 的 `SZLGApplyChatTitleCapsuleGlass` 都在拿 `displayedViewController` 去对 `BaseMsgContentLogicController` 做 `isKindOfClass`。
- 头文件已证实这是错的：`BaseMsgContentLogicController : MMObject`（`BaseMsgContentLogicController.h` 第一行），那是**逻辑控制器**，不是 VC；`WCCustomNavigationBar.displayedViewController` 是 `UIViewController *`（`WCCustomNavigationBar.h:45`），聊天页上它是 `BaseMsgContentViewController`（`: MMUIViewController`）。一个 VC 永远不可能是 `MMObject` 逻辑控制器的实例，所以那行 `isKindOfClass` **永远 NO**——胶囊路和整条栏退路（`updateLiquidGlassMaterial` / `refreshLiquidGlassEdgeEffect`）都在这行之后，全被拦住，标题一次都没动过。截图“Tina 还是透的”就是它。
- 之前的诊断把这条排成“不太可能”（v1.0.2 报告第 4 条写“`WeixinContentLogicController` 在头文件里就是 `BaseMsgContentLogicController` 的子类，isKindOfClass 该过”）——那句话本身没错（逻辑控制器确实是逻辑控制器的子类），但用错了地方：`displayedViewController` 返回的是 VC，不是逻辑控制器。v1.0.2 那条已在此勘误，不要再信。
- 修法：两处函数都改成对 `BaseMsgContentViewController` 做 `isKindOfClass`（源码注释里写清了为什么，README 的 hook 表和“仍未钉死”第 5 条同步改了）。别的没动：找真标题（`currentContentView` → `hostedTitleView` / `titleLabel`）、`attachCapsuleGlassBackgroundToEntryView:` 贴胶囊、贴不上退回整条栏材质、`UIVisualEffectView` 祖先守卫，全部原样。
- 附带说明：`GetUsrTitle` / `getSubTitle` 在 `BaseMsgContentLogicController.h`（:365/368）上，不在 VC 上——v1.0.1 那条路里拿 `displayedViewController` 去调它们，`respondsToSelector` 是 NO，同步那步本来就没起作用；v1.0.2 那条路不走这两个方法（标题 label 留在原地），不受影响。

### （2）主页搜索栏——诊断：类没找错，死的是“只调一次”+ 可见度开关一个没调

1. **类没找错，已证实。** `NewMainFrameViewController.h` 里主页 VC 直接持有 `WCSearchBar *_searchBar`（属性 `searchBar`），所以主页搜索栏就是 `WCSearchBar`，1.0.2 的 hook 类是对的。`WAMainFrameTaskBarSearchBar` 是另一套东西（mini program 任务栏那边的搜索栏，入口是它自己的 `-applyLiquidGlassCapsuleStyle`），不是主页这个——不要把它当 fallback。
2. **“只做一次”是死路。** `WCSearchBar` 有 `-setUnactiveStyle` / `-restore`，闲置的搜索栏就是“未激活样式”（灰色 pill）；主页 VC 还有 `-updateMainFrameSearchAppearance` / `-applyContactListSearchBarStyle`，会在出现 / 搜索结束时重刷搜索栏样式。1.0.2 只调一次入口，微信后刷的那一下就把玻璃样式盖回灰色 pill，而且 once 标记让插件再也不补调。
3. **玻璃底建出来也可能是隐形的。** 1.0.2 一个可见度开关都没调：`WCSearchBoxGlassBackgroundView` 的 `-setGlassVisible:` / `-setGlassFadeProgress:`、`WCSearchBar` 的 `-setSearchBoxGlassBackdropProgress:` / `_searchBoxGlassProgressValue`。容器建了、进度停在 0、玻璃没显示，栏还是灰的。
4. **Duo 样式开关可能把入口挡住。** `WCSearchBar` 头文件里玻璃相关的两个样式开关就叫 `duoCardCapsuleStyleEnabled` / `duoUnifiedBoxEnabled`（都有 setter），`applyLiquidGlassRedesignMainTabStyle` 很可能先读它们——直板机上它们默认是 NO。
- 修法（原生优先，全部是微信自己的方法 / 属性）：hook 还是 `WCSearchBar -layoutSubviews`，但改成按状态做——先把搜索栏自己的两个 Duo 样式开关置 YES 再调入口（置的是目标视图自己的样式属性，跟输入栏 `liquidGlassPillEnabled = YES` 一个做法；**不碰 `DeviceInfo +isiPhoneDuo`，不伪造机型**），调完入口调 `-updateDuoUnifiedBoxLayout`；容器没有就调 `-searchBoxGlassContainerIfNeeded`；底衬进度推到 1.0（`-setSearchBoxGlassBackdropProgress:`）、容器设可见（`-setGlassVisible: YES`）加淡入 1.0（`-setGlassFadeProgress:`），再调 `-updateSearchBoxGlassBackdropLayout`；`searchBoxGlassBackdropActive` 已是 YES 就只做几何同步；正在输入（`textField` 是 firstResponder）时不重调样式，只等下一次 layout——别在编辑中途跟微信自己的激活样式打架。没用 `beginSearchBoxBackgroundStyleUpdate` / `endSearchBoxBackgroundStyleUpdate` 包起来（头文件只给了方法名，没写清是不是必须配对用，留半开状态有风险，写进 README 仍未钉死第 7 条也不提它——不猜）。
- 仍未钉死：`apply…MainTabStyle` 内部到底先读哪个开关、Duo 两个开关是不是它要的全部前置条件、滚动 / 聚焦时玻璃稳不稳，都得真机验证；如果主页栏还是灰的，下一步就得拿解密后的 8.0.81 二进制反编译 `applyLiquidGlassRedesignMainTabStyle`，看它内部到底检查了什么。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.4_iphoneos-arm64.deb`，**12,216 字节**，sha256 `8a332a922183a5d7c04a37c5c35af0876fa021d2acbb7aa96639417957ef75b0`（v1.0.3 验证版是 11,968 字节）
- dylib（包内，已 strip + 签名）：**86,576 字节**，sha256 `e5837c2dcf286cdbf89f3d5d22d58f04d677a9f3f07f25f6ebe735f1c6f5996c`（v1.0.3 是 86,576 字节同大小、哈希不同；大小一样是定长对齐的巧合）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 **1.0.4**（自动升补丁号，不用 Suzuki 定），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）
- 源码：`WeChatLiquidGlass.m`，1,535 行（v1.0.3 是 1,420 行）
- 静态检查全过：`lipo` thin arm64 非 fat；`otool -L` 只链 Foundation / CoreFoundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem（+ 自身 `@rpath`）；`nm -u` 含 Glass 的符号 0，`isDuo` / `isFoldable` / `shouldUseGlass` 0；dylib 字符串：`UIBlurEffect` 0、`insertSubview` 0、`setupGlass` 0、`applySplitGlassButtonLayout` **0**（仍删干净）；新原生名在列（`attachCapsuleGlassBackgroundToEntryView` 4、`applyLiquidGlassRedesignMainTabStyle` 1、`setGlassVisible` 1、`setGlassFadeProgress` 1、`setSearchBoxGlassBackdropProgress` 1、`setDuoCardCapsuleStyleEnabled` 1、`setDuoUnifiedBoxEnabled` 1、`updateDuoUnifiedBoxLayout` 1、`BaseMsgContentViewController` 1）；门控名在列（`isLiquidGlassRedesignEnabled` 2、`WCLiquidGlassRedesignState` 3）；源码 grep `applySplitGlassButtonLayout` = 6 处，全是 `//` 注释。

## 2026-12-04 v1.0.3：删掉 applySplitGlassButtonLayout: 调用（v1.0.2 装机 4 秒后崩微信）

### 崩溃（真机实测）

- Suzuki 在 iPhone 17 Pro Max（iPhone18,2，iOS 27.0.1）上装了 v1.0.2，微信 8.0.81（8.0.81.35）启动后 4 秒闪退，主线程 EXC_CRASH / SIGABRT，abort() called。.ips：`~/workspace/user/files/WeChat-2026-12-04-163158.ips`，incident F001482F-C04C-4E2A-BE87-AD108067E8B7，capture 2026-12-04 16:31:55，procLaunch 16:31:51。
- 异常：NSInvalidArgumentException，`-[%s buttons]: unrecognized selector sent to instance 0x5083bf100`。崩溃栈：objc_exception_throw → __cxa_throw → std::__terminate → _objc_terminate → abort，经 ___forwarding___ / _CF_forwarding_prep_0 → 微信偏移 65643048 → 本插件 dylib 偏移 37272（0x9198），在 `_UINavigationParallaxTransition`（导航 push/pop 过渡）里的 layoutSublayers / layoutBelowIfNeeded。dSYM 符号化（llvm-addr2line，1.0.2 dSYM）：0x9198 = WeChatLiquidGlass.m:1156，正是 `SZLGApplyInputBarGlassFix` 里那个 for 循环调 `-[MMInputToolView applySplitGlassButtonLayout:btns[i]]` 的地方。
- 根因（头文件证明）：`MMInputGlassLayoutSnapshot.h` 有 `@property (copy, nonatomic) NSArray *buttons`——`applySplitGlassButtonLayout:` 要的是一个布局快照（`MMInputGlassLayoutSnapshot`），实现里给参数发 `buttons` 消息；v1.0.2 传的是 UIButton（inputModeChangeButton / attachmentButton / expressionButton），UIButton 没有 `buttons` 方法 → doesNotRecognizeSelector → 异常 → abort。
- `@try/@catch` 为什么没救回来：那个调用包在 `@try/@catch` 里还是崩了。异常以 C++ 异常的形式穿过 UIKit / C++ 布局帧传播（栈：__cxa_throw → failed_throw → std::__terminate → _objc_terminate → abort），根本没被 catch 到。**教训：给微信私有方法传错类型参数时，`@try/@catch` 兜不住——唯一安全的修法是不调这个错调用，不是在外面再包一层 `@try`。** 这条写进了源码删除点注释。
- 修法：整个 for 循环删掉（`id btns[3]` 数组、三个按钮 getter、调 `applySplitGlassButtonLayout:` 的循环全删）。**不改成传快照**：传 `pendingSplitGlassLayout` / `appliedSplitGlassLayout` 是从头文件推断的，类型没被证明过，猜错了还是同一个崩法。头文件里没有任何 `applySplitGlassButtonLayout:` 的调用点（只有方法声明 + 快照类），微信自己在哪里用快照调它、头文件看不出来。剩下的流水线（`applyPendingSplitGlassLayout`、`hostSplitGlassBodyContentsIfNeeded`、`layoutSplitGlassContainer`、`layoutSplitGlassInput`、`syncSplitGlassGeometry`、`updateLiquidGlassPillShadowPath`）已经在内部用快照排按钮布局，不需要这一步。

### 全文件同类传参审计（2026-12-04，逐个核对头文件）

删掉崩溃调用后，把全文件里每一个给微信方法传参的调用都核对了一遍——传的参数类型只在头文件里写 `id` 的地方，重点查“传了个视图/按钮、方法要的可能是快照/模型”的模式。结果：**除已删的那一处外，全部对得上，没有第二处要删的。**

| 调用 | 传的参数 | 头文件依据 | 结论 |
|---|---|---|---|
| `MMTableViewCell -setRedesignSelectedBackgroundColor:` / `MMTableViewCellRedesignSelectionBackgroundView -applySelectionColor:`（灰色点按，原实现） | `UIColor`（`colorWithWhite:0.90`） | 方法名就是“设选中背景颜色 / 上选中颜色”，参数是颜色 | ✓ 对 |
| `WCLiquidGlassRedesignState -setEnabled:` / `-setInitialized:` | `BOOL` YES | `WCLiquidGlassRedesignState.h`：`@property bool enabled` / `bool initialized` | ✓ 对 |
| `WCUIConfig +updateLiquidGlassRedesignForAccountLogin:`（原实现） | `BOOL`（原参数原样传） | `WCUIConfig.h`：`+ (void)updateLiquidGlassRedesignForAccountLogin:(bool)arg1` | ✓ 对 |
| `MMLiquidGlassAdaptiveTitleView -initWithFrame:` / `-setMainLabel:` / `-setSubtitleLabel:` | `CGRect` / `UILabel*`（`SZLGCopyChatTitleLabel` 返回的，nil-safe） | `UIView -initWithFrame:`；头文件属性 `UILabel *mainLabel` / `*subtitleLabel` | ✓ 对 |
| `UINavigationItem -setTitleView:` | `MMLiquidGlassAdaptiveTitleView`（`UIView` 子类） | `titleView` 是 `UIView*` | ✓ 对 |
| `+[UIView attachCapsuleGlassBackgroundToEntryView:]`（标题胶囊） | `hostedTitleView`（`UIView*`）或 `titleLabel`（`UILabel*`） | `WCCustomNavigationBarItemContentView.h`：`@property UIView *hostedTitleView` / `UILabel *titleLabel`；方法名就是“给入口视图贴胶囊玻璃底” | ✓ 对；另有 `UIVisualEffectView` 祖先守卫 |
| `MMInputToolView -setLiquidGlassPillEnabled:` | `BOOL` YES | `MMInputToolView.h`：`@property (nonatomic) bool liquidGlassPillEnabled` | ✓ 对 |
| `MMInputToolView -requestSplitGlassUpdateAnimated:` | `BOOL` NO | `MMInputToolView.h:621`：`- (void)requestSplitGlassUpdateAnimated:(bool)arg1` | ✓ 对 |
| 其余流水线 / 搜索栏调用（`applyPendingSplitGlassLayout`、`hostSplitGlassBodyContentsIfNeeded`、`layoutSplitGlassContainer`、`layoutSplitGlassInput`、`syncSplitGlassGeometry`、`updateLiquidGlassPillShadowPath`、`applyLiquidGlassRedesignMainTabStyle`、`searchBoxGlassContainerIfNeeded`、`updateSearchBoxGlassBackdropLayout`） | 无参 | 无参方法，没有传错类型的可能 | ✓ 对 |
| `GetUsrTitle` / `getSubTitle` 返回值 | 用前先 `isKindOfClass:[NSString class]` 检查 | 返回值类型头文件没写死，代码里先验类型再用 | ✓ 对 |

## 2026-12-04 v1.0.2：聊天页标题重叠修复 + 底栏发白再修（Suzuki 实测 1.0.1 两处都没生效）

### 背景（真机实测）

- Suzuki 在 iPhone 17 Pro Max（iPhone18,2，iOS 27.0.1）上装了 v1.0.1：聊天页顶部名字“小七”还是跟底下消息的时间“昨天 23:09”重叠，名字后面一个胶囊都没有（16:20 截图）；底部输入栏还是整条发白，左边语音按钮图标和右边 + 号几乎看不见，只有表情按钮还清楚，跟修之前一模一样（16:24 截图）。两处修复在真机上都没生效。Suzuki 选版本号 A = 1.0.2。

### （1）标题重叠——诊断排序

1. **最可能，头文件已证实：聊天页标题根本不在 `navigationItem.titleView` 里。** `WCCustomNavigationBarItemContentView.h`：顶栏内容视图自己就有 `UILabel *_titleLabel`（属性 `titleLabel`）和 `UIView *_hostedTitleView`，方法 `-updateTitleForNavigationItem:` / `-attachHostedView:` / `-hostContainerForView:createIfNeeded:`。标题是内容视图自己用 `titleLabel` 画的；聊天页 VC 只设 `navigationItem.title`（字符串），`titleView` 是 nil——1.0.1 的代码在 nil 检查那步就直接返回、什么都没做。截图跟这条完全吻合：标题在（`titleLabel` 画的），胶囊没有。
2. **第二，独立故障：`MMLiquidGlassAdaptiveTitleView` 未必画得出胶囊。** 头文件里它的 ivar 只有 `mainLabel` / `subtitleLabel` 和几个 CGRect / double，没有 `_glassView` 这类玻璃层（相册那个有）；全树没有任何别的头文件引用它。所以光把真标题找出来换上它还不够，还得给它一个微信自己的玻璃底。(1) 和 (2) 任一条成立，截图都长一个样，所以两条一起修。
3. **可能，是帮凶：时序 / 顶栏自己重刷标题。** 顶栏监听 navigationItem（`observeValueForKeyPath:` / `refreshNavigationItemIfNeeded` / `applyNavigationItem:`），内容视图有 hosted 视图替换机制（`hostedViewReplacementGeneration` / `scheduleReclaimDetachedHostedView`）。排在 (1)(2) 之后，因为只凭它解释不了“一次都没出现过胶囊”。
4. **不太可能：`displayedViewController` 的类检查失败。** `WeixinContentLogicController` 在头文件里就是 `BaseMsgContentLogicController` 的子类。**【勘误，v1.0.4】这条错了。** `WeixinContentLogicController` 是逻辑控制器子类没错，但 `displayedViewController` 返回的是 VC（聊天页上是 `BaseMsgContentViewController`），不是逻辑控制器——VC 去对 `BaseMsgContentLogicController` 做 `isKindOfClass` 永远 NO。v1.0.1–v1.0.3 的两条标题路全被这一行拦住了，这才是 2026-12-04 16:38 截图“Tina 还是透的”的主因。v1.0.4 已改成对 `BaseMsgContentViewController` 检查，见上面 v1.0.4 节。
5. **不太可能：`WCCustomNavigationBar -layoutSubviews` 的 hook 没跑。** 方法在头文件里声明，hook 是类级别的，没有任何头文件证据说顶栏不走 layout；(1) 一条就足够解释截图。

### （1）标题重叠——修法（原生优先）

- 找真标题：hook `WCCustomNavigationBarContentView -layoutSubviews` 和 `-applyNavigationItem:`（都在头文件里声明），跑完原实现后，只在所属顶栏的 `displayedViewController` 是聊天页 VC（`BaseMsgContentViewController` 子类；**v1.0.4 勘误**：v1.0.2 原文写的是 `BaseMsgContentLogicController` 子类，那是错的——它是 `MMObject` 逻辑控制器，VC 永远不是它的实例，见上面 v1.0.4 节）时，从 `currentContentView` 里拿标题：`hostedTitleView` 有就用它，没有就用 `titleLabel`。标题不动位置、不挪手势。
- 贴胶囊玻璃底：调微信自己的 `+[UIView attachCapsuleGlassBackgroundToEntryView:]`（`UIView+GlassEffect` 分类里的方法，名字就写着“给入口视图贴胶囊玻璃底”，跟左右两个圆按钮的玻璃是一个机制），每个标题视图只贴一次；入口本身或往上到内容视图这一路有 `UIVisualEffectView` 就跳过（2026-12-04 崩溃教训）；frame 没排好、标题文字为空就等下一次 layout / apply。
- 没用工厂 `+glassEffectViewWithContentView:…` 包真标题的原因：要把活的 `titleLabel` 从内容视图的布局 / 点按机制里拆出来，标题的布局、点标题进资料页、打字中改文字全都可能断。
- 退路：贴不上（方法不在、返回 nil）才调顶栏自己的 `-updateLiquidGlassMaterial` / `-refreshLiquidGlassEdgeEffect`（每个顶栏只调一次，日志里写清这是退路，铺的是整条栏不是小胶囊）。
- 1.0.1 的老 titleView 路径原样留着（有的页面 `titleView` 是有的），不删。

### （2）底栏发白——诊断排序

1. **最可能：1.0.1 的代码只在 `usesLiquidGlassInputStyle` 返回 YES 时才跑。** 这个开关是只读属性（`MMInputToolView.h:290`），头文件里没有 setter、算什么也定不了；它跟门控总开关不是同一个东西。如果它是 NO，1.0.1 的修复（含 tint 兜底，全被挡在 early return 后面）就是一个完整的空操作，跟截图“跟修之前一模一样”完全吻合。
2. **第二：就算开关是 YES，1.0.1 也只调了 `scheduleSplitGlassItemsUpdate` 一个调度。** 真正的流水线是 `requestSplitGlassUpdateAnimated:` → `applyPendingSplitGlassLayout` → `hostSplitGlassBodyContentsIfNeeded` → `layoutSplitGlassContainer` → `layoutSplitGlassInput` → `applySplitGlassButtonLayout:` → `syncSplitGlassGeometry` → `updateLiquidGlassPillShadowPath`，1.0.1 一个都没调。（`applySplitGlassButtonLayout:` 这一步 v1.0.3 已删，见上节——它要布局快照不是按钮。）
3. **第三：tint 兜底没命中。** 被 (1) 挡住了是一条；就算跑了，图标发白也未必走 `UIButton.tintColor`（模板图的 tint 可能在 `imageView` 上，或者图标图片本身就是白的）也是一条；头文件里三个按钮没有任何设图 / 设 tint 的属性。
4. **不太可能：hook 没装上。** `MMInputToolView` 在主二进制里，启动时就注册，`objc_getClass` 找得到；聊天输入栏就是这个类，头文件里没有别的聊天输入栏类。

### （2）底栏发白——修法（原生优先）

- 对比度兜底不再等开关：每次 layout 都做，三个按钮的 `tintColor` 和 `imageView.tintColor`，近白（白分量 > 0.85）才改成系统 `labelColor`；按钮图片本身不动。
- 流水线完整跑一遍（每个输入栏一次，关联标记防重入；之后 `splitGlassUpdateScheduled` 还是 YES 就再跑 apply + layout 两步）：`liquidGlassPillEnabled` 置 YES → `slotGlassContainerView` 为空就调 `setupSplitGlassContainer` → `requestSplitGlassUpdateAnimated:NO` + `scheduleSplitGlassItemsUpdate` → `applyPendingSplitGlassLayout` → `hostSplitGlassBodyContentsIfNeeded` → `layoutSplitGlassContainer` → `layoutSplitGlassInput` → `syncSplitGlassGeometry` → `updateLiquidGlassPillShadowPath`（三个按钮各调一次 `applySplitGlassButtonLayout:` 那步 v1.0.3 已删，见上节）。流水线不再以 `usesLiquidGlassInputStyle` 为条件（只读开关，等它就是 1.0.1 的死路；跑微信自己的方法，不行它们自己就是空操作）。
- 假底：只有当玻璃容器已经在了、而且 body 槽里已经托管了内容（`bodySlotContentView` 非空）时，才把 `fakeTextBackgroundView` 藏起来（`hidden = YES`，微信已有的属性）；两个条件缺一个都不藏。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.2_iphoneos-arm64.deb`，**12,170 字节**，sha256 `dc34efd74ce16d245084ea70985bdc0a075a24a2097f63d0286f5cd5e3d7e8c2`（带搜索栏的 1.0.1 那版是 9,868 字节；+2,302 字节是标题重叠修复 + 底栏流水线）
- dylib（包内，已 strip + 签名）：**86,576 字节**，sha256 `b8fba9506b759801b89c222edd4b3afc13b63049754e3191e0272440184354d1`（带搜索栏的 1.0.1 那版是 70,064 字节）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 **1.0.2**（Suzuki 选 A），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）
- 源码：`WeChatLiquidGlass.m` 1,403 行

### 本次静态验证（全部通过）

- `lipo -info`：Non-fat，thin arm64
- `otool -L`：只链 Foundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem（另有 CoreFoundation，系统框架），无 Substrate / Cydia / ElleKit
- `nm -u`：含 Glass 的未定义符号 0；`isDuo` / `isFoldable` / `shouldUseGlass` 0
- 二进制字符串（包内 dylib）：`UIBlurEffect` 0、`insertSubview` 0、`setupGlass` 0；`UIVisualEffectView` 3——三处全是字符串 / 比较，没有创建的视图：1 处是 `NSClassFromString(@"UIVisualEffectView")` 的守卫字符串（两个调用点共用一个字符串常量），另 2 处是两条守卫日志的文案（“titleView is a UIVisualEffectView, skipped” / “title entry has UIVisualEffectView ancestor, capsule glass skipped”）；新原生名在列：`attachCapsuleGlassBackgroundToEntryView` 4、`WCCustomNavigationBarContentView` 3、`MMLiquidGlassAdaptiveTitleView` 2、`applyPendingSplitGlassLayout` 2、`layoutSplitGlassInput` 2、`hostSplitGlassBodyContentsIfNeeded` 2、`fakeTextBackgroundView` 1、`applyLiquidGlassRedesignMainTabStyle` 1；门控名在列：`isLiquidGlassRedesignEnabled` 2、`WCLiquidGlassRedesignState` 3；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）
- 源码 `grep`：`insertSubview` 代码行 0 处；`UIBlurEffect` 只出现在注释里，代码行 0 处

### 仍需真机验证

- 标题：名字后面到底有没有出现玻璃小胶囊、胶囊跟左右两个圆按钮齐不齐、消息时间还透不透出来、上下滑消息时标题还稳不稳、点标题还进不进资料页、打字中提示还更不更新；如果胶囊还是没有、但时间也不透了，说明走的是整条栏材质的退路，要在日志里看是哪一条（`attachCapsule…` 返回 nil 还是方法不在）。
- 底栏：语音 / + / 表情三个按钮的图标清不清晰、输入框胶囊还白不白、点进输入框 / 弹键盘后还白不白；如果还白，下一步就得拿解密后的 8.0.81 二进制反编译，看 `usesLiquidGlassInputStyle` 到底算什么、分体玻璃的材质到底是哪一层白的。
- 上版遗留：灰色点按那行是不是真变灰、主页搜索栏是不是玻璃的。

## 2026-12-04 主页搜索栏玻璃接上（Suzuki 已确认“接上”，版本号不动，仍是 1.0.1，等 Suzuki 定下一个号）

### 背景

Suzuki 问主页搜索栏 8.0.81 有没有原生接口——有（`WCSearchBar -applyLiquidGlassRedesignMainTabStyle`，见下），他说“接上”，就是把这个原生入口接上。

### 改了什么（`WeChatLiquidGlass.m`，README 同步改了）

- **主页搜索栏玻璃（只调微信自己的主 Tab 搜索栏玻璃入口）**：hook `WCSearchBar -layoutSubviews`（头文件里声明的方法），跑完原实现后每个搜索栏只做一次：`searchBoxGlassBackdropActive` 已是 YES 就不动，否则调 `-applyLiquidGlassRedesignMainTabStyle`；调完 `searchBoxGlassContainer` 还是 nil，就调 `-searchBoxGlassContainerIfNeeded` 再调 `-updateSearchBoxGlassBackdropLayout`；之后每次 layout 容器在就调一次 `updateSearchBoxGlassBackdropLayout` 保持几何同步（微信自己的排布方法，不建视图、不叠层）。每个搜索栏只做一次用关联对象记（`kSZLGMainTabSearchGlassAppliedKey`）；类 / 方法不在就记日志、不做事、不崩；只在启动门控通过后装，3 秒重试也补上了。
- **出处（8.0.81 头文件，`WCSearchBar.h` / `WCSearchBoxGlassBackgroundView.h`）**：`-applyLiquidGlassRedesignMainTabStyle`（方法名里就写着 MainTab）、`+liquidGlassRedesignMainTabHeight`、`-searchBoxGlassContainerIfNeeded`、`-updateSearchBoxGlassBackdropLayout`、`-setSearchBoxGlassBackdropProgress:`、`searchBoxGlassContainer` / `searchBoxGlassBackdropActive`；玻璃底容器 `WCSearchBoxGlassBackgroundView` 内有微信自己的 `UIVisualEffectView *_materialView`，本插件不创建它。
- **刻意没做的**：`MMUISearchBar`（老搜索栏类，不当 fallback）；不调 `WCSearchBoxGlassBackgroundView` 的 `-setGlassVisible:` / `-setGlassFadeProgress:`（玻璃显隐和淡入进度是微信自己按滚动 / 聚焦算的）；不新建玻璃层、不插视图、不用 `UIBlurEffect`；别的搜索栏类（`WCFinderCommonSearchBar`、`FavSearchBar` 等）一个都不碰。
- **作用域钉不死**：`WCSearchBar` 头文件里没有任何指向主 Tab / 主框架的属性（`presentingViewController` 是搜索页自己，`searchBarDelegate` 是协议），“只限主 Tab”在头文件里区分不出来，所以对全部 `WCSearchBar` 实例都做这一步。仍未钉死：主 Tab 搜索栏到底调不调这个入口、调完玻璃起不起、滚动 / 聚焦时稳不稳——都要真机验证；如果主 Tab 搜索栏本来就不是 `WCSearchBar`，这一步就白调，真机上看不到变化时先查这个。
- **版本号不动**：control 的 `Version` 和源码 `kSZLGVersion` 仍是 1.0.1（Suzuki 还没定下一个号）；这次只加搜索栏这一项。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.1_iphoneos-arm64.deb`，**9,868 字节**，sha256 `01f9eb9ff71335245a2bdddf05fbae78650de915ce75bf6e05bb06a8aa9c8676`（v1.0.1 那版是 9,364 字节；+504 字节是搜索栏这一项）
- dylib（包内，已 strip + 签名）：**70,064 字节**，sha256 `fb50cae71ec521aede85f0dad364c6574e9a4230128341329ea41f760d976ee1`（v1.0.1 那版也是 70,064 字节，sha 不同——大小撞上是巧合，哈希和新字符串证明是新二进制）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 1.0.1（没升号），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）

### 本次静态验证（全部通过）

- `lipo -info`：Non-fat，thin arm64
- `otool -L`：只链 Foundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem（另有 CoreFoundation，系统框架），无 Substrate / Cydia / ElleKit
- `nm -u`：含 Glass 的未定义符号 0；`isDuo` / `isFoldable` / `shouldUseGlass` 0
- 二进制字符串（包内 dylib）：`UIBlurEffect` 0、`insertSubview` 0、`setupGlass` 0；新原生名在列：`applyLiquidGlassRedesignMainTabStyle` 1、`WCSearchBar` 4、`searchBoxGlassContainerIfNeeded` 1、`updateSearchBoxGlassBackdropLayout` 1；门控名在列：`isLiquidGlassRedesignEnabled` 2、`WCLiquidGlassRedesignState` 3；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）
- 源码 `grep`：`insertSubview`、`UIBlurEffect`、`setupGlass` 代码行 0 处；`applyLiquidGlassRedesignMainTabStyle` 只在新加的搜索栏一节（注释 + 一次调用）

### 仍需真机验证

- 主页搜索栏现在是不是玻璃的、上下滑消息列表时还稳不稳、点进搜索聚焦时占位文字还清不清楚；如果看不到变化，先查主 Tab 搜索栏是不是 `WCSearchBar`。

## 2026-12-04 v1.0.1：聊天页标题玻璃小胶囊 + 底栏发白修复（Suzuki 已确认，版本号 Suzuki 选 B = 1.0.1）

### 背景（真机实测）

- Suzuki 在 iPhone 17 Pro Max（iPhone18,2，iOS 27.0.1）上装了灰色点按那版：聊天页顶部左右两个圆按钮（返回 / …）已经是玻璃了，中间名字（“小七”）是透的，底下消息的时间透出来叠在一起；底部输入栏整个发白，左边语音按钮图标和右边 + 号几乎看不见（白底白字），中间输入框胶囊白得发虚，只有表情按钮还看得清。
- Suzuki 的命令：“所有接口都用原生的，然后打包给我”——两处都只用微信原生的玻璃组件 / 原生方法。

### （1）标题玻璃小胶囊——用的原生入口

- 用的：`MMLiquidGlassAdaptiveTitleView`（8.0.81 头文件，`MMLiquidGlassAdaptiveTitleView.h`：`mainLabel` / `subtitleLabel`、`centerOffset`、`intrinsicContentSize` / `sizeThatFits:` / `layoutSubviews`；头文件里它没有自己的 init，用继承来的 UIView `-initWithFrame:`）。做法：hook `WCCustomNavigationBar -layoutSubviews`（头文件里声明的方法；聊天页顶栏是 `WCCustomNavigationBar : MMUINavigationBar`，有 `displayedNavigationItem` / `displayedViewController`），只在聊天页（`BaseMsgContentLogicController` 子类）时把 `navigationItem.titleView` 换成它：文字 / 字体 / 颜色从原标题视图里的 UILabel 抄过来（第一个是主标题，第二个是副标题；没有 label 就用 `navigationItem.title`），原标题视图上的手势原样挪过去（点标题进资料页 / `onClickTitleView` 不丢）；换过之后每次 layout 只同步标题 / 副标题文字（`GetUsrTitle` / `getSubTitle`）。只换 titleView 属性，不向视图层级里插视图，不创建任何玻璃视图，不用 `UIBlurEffect`。
- 刻意没用的原生入口：`MMUINavigationBar -updateLiquidGlassMaterial` / `-refreshLiquidGlassEdgeEffect`（整条栏级别，会跟“只包名字的小胶囊”冲突，在聊天页顶栏上到底起什么作用头文件也定不了）；`MMLiquidGlassNavBarProvider` / `MMLiquidGlassWeChatNavBarProvider`（注册 / 路由用，没有给标题装玻璃的入口）；`MMLiquidGlassNavBarBridge` / `MMLiquidGlassRouteNavigationController`（带 Flutter 通道，看着是 Flutter 页面）；`MMAlbumLiquidGlassTitleView`（相册页的，带下拉箭头）。
- 守卫：只在启动门控通过后装；类 / 方法不在就记日志、不做事、不崩；`titleView` 已经是 `MMLiquidGlassAdaptiveTitleView` 就跳过（只同步文字）；`titleView` 本身是 `UIVisualEffectView` 就跳过（2026-12-04 崩溃教训）；`titleView` 是 nil 就什么都不做、只记一次日志（标题可能走顶栏自己的内容视图渲染）；拿不到标题文字就不装。全部包在 `@try/@catch` 里。
- 仍未钉死：`MMLiquidGlassAdaptiveTitleView` 的玻璃是不是自己画（头文件里它没有 `_glassView` 这类 ivar，相册那个有）；全树没有任何别的头文件引用它，头文件里看不到是谁创建它、谁给它供玻璃；聊天页的标题到底走 `titleView` 还是走 `WCCustomNavigationBarItemContentView`（`applyNavigationItem:`）。真机上要看：名字后面到底有没有出现玻璃小胶囊、胶囊跟左右两个圆按钮齐不齐、上下滑消息时标题还稳不稳、打字中提示还更不更新。

### （2）底栏发白修复——用的原生入口 / 兜底

- 用的原生入口（`MMInputToolView.h`，全部头文件里有）：hook `MMInputToolView -layoutSubviews`，只在 `usesLiquidGlassInputStyle` 返回 YES 时：`liquidGlassPillEnabled` 是 NO 就置 YES（微信自己的开关）；`slotGlassContainerView` 是 nil 就调 `setupSplitGlassContainer`（微信自己的建容器方法）；调 `scheduleSplitGlassItemsUpdate`（微信自己的排布入口），让微信自己的分体玻璃布局跑起来。这三步每个输入栏只做一次（关联对象记一次）；之后每次 layout 只做兜底检查。
- 兜底（只改微信已有的属性）：语音（`inputModeChangeButton`）、+（`attachmentButton`）、表情（`expressionButton`）三个按钮的 `tintColor`——只有当它是近白（白分量 > 0.85）时才改成系统 `labelColor`（随浅色 / 深色模式自适应，不写死 RGB）；不是近白就不动。按钮图片本身不动，不贴遮罩、不新建玻璃层。
- 根因在头文件里**钉不死**：没有底栏白底的色值、没有按钮图标的 tint 值、没有“谁把图标变白”的方法。最合理的推断（推断，不是结论）：分体玻璃模式开了（图标按玻璃模式配了浅色），但分体玻璃容器 / 布局没跑起来，底栏剩一块素白底，浅色图标落上去就是白底白字；表情按钮的图标本身是深色描边，所以还看得清。真机上要看：语音 / + / 表情三个按钮的图标清不清晰、输入框胶囊还白不白、底栏是不是恢复了玻璃质感；如果还白，下一步就得拿解密后的 8.0.81 二进制反编译，看分体玻璃布局到底在哪一步停了、图标的 tint 到底从哪来。
- 别的什么都没动：门控解锁原样，灰色点按原样，`DeviceInfo +isiPhoneDuo` 仍不碰，仍不创建任何玻璃视图，仍无 `UIBlurEffect`。

### （3）版本号 1.0.1

- control 的 `Version` 从 1.0.0 改成 1.0.1，源码里 `kSZLGVersion` 同步改成 `@"1.0.1"`（Suzuki 选 B）。这次只改号、不升别的东西。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.1_iphoneos-arm64.deb`，**9,364 字节**，sha256 `7b23f46e9a02216ce21399b2364306f54c5963d894eeabe2f96cd2540049214c`（灰色点按那版是 5,710 字节）
- dylib（包内，已 strip + 签名）：**70,064 字节**，sha256 `5425958629c8fe37942e1a44384c1ff35d448771fa21e77ee1113b1830b61728`（灰色点按那版是 68,848 字节）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 1.0.1，架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）

### 本次静态验证（全部通过）

- `lipo -info`：Non-fat，thin arm64
- `otool -L`：只链 Foundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem，无 Substrate / Cydia / ElleKit
- `nm -u`：含 Glass 的未定义符号 0；`isDuo` / `isFoldable` / `shouldUseGlass` 0
- 二进制字符串（包内 dylib）：`UIVisualEffectView` 2（两处都是字符串，不是创建的视图：一处是守卫 `NSClassFromString(@"UIVisualEffectView")`，一处是守卫触发时的日志文案 `chat titleView is a UIVisualEffectView, skipped`）、`UIBlurEffect` 0、`insertSubview` 0、`setupGlass` 0；新原生名在列：`MMLiquidGlassAdaptiveTitleView` 2、`WCCustomNavigationBar` 4、`MMInputToolView` 4、`liquidGlassPillEnabled` 1、`setupSplitGlassContainer` 1、`scheduleSplitGlassItemsUpdate` 1、`usesLiquidGlassInputStyle` 1；门控名在列：`isLiquidGlassRedesignEnabled` 2、`WCLiquidGlassRedesignState` 3
- 源码 grep（`WeChatLiquidGlass.m`）：插视图调用（`insertSubview` / `addSubview`）代码行 0 处；`UIVisualEffectView` 代码行只有守卫那 1 处，其余全在头部注释（崩溃记录 + 边界说明）

### 仍需真机验证

- 标题：名字后面到底有没有出现玻璃小胶囊、胶囊跟左右两个圆按钮齐不齐、上下滑消息时标题还稳不稳、打字中提示还更不更新。
- 底栏：语音 / + / 表情三个按钮的图标清不清晰、输入框胶囊还白不白、底栏是不是恢复了玻璃质感。
- 灰色点按（上版遗留）：点按时那行是不是真变灰，这个灰跟老微信的灰像不像。

## 2026-12-04 列表点按色改回老微信灰色（Suzuki 已确认）

### 背景（真机实测）

- 2026-12-04，Suzuki 在 iPhone 17 Pro Max（iPhone18,2，iOS 27.0.1）上装了选项 B 的包：门控解锁生效，底栏变玻璃胶囊；发现页列表点按时那行变浅绿、松手就没了——只是点按那一下的高亮态，不是常驻底色。
- 头文件机制已钉死：列表 cell 是 `MMTableViewCell`（改版卡片，`usesRedesignSelectionStyle`），点按选中背景是单独的视图 `MMTableViewCellRedesignSelectionBackgroundView`，颜色由 `setRedesignSelectedBackgroundColor:` / `applySelectionColor:` 传进去。绿色是微信自己的改版选中色，选项 B 的插件里没有任何颜色代码。

### 改了什么（`WeChatLiquidGlass.m`，README 同步改了）

- 新增实例方法 swizzle 助手 `SZLGHookInstanceMethod`（`SZLGHookClassMethod` 的类版本，之前选项 B 里已删，重新加了一个最小版）。
- 新增两个 hook（都只在启动门控通过后装，3 秒后重试没装上的；类或方法不在就记日志、什么都不做，不崩）：
  1. `MMTableViewCell -setRedesignSelectedBackgroundColor:` → 把传进来的颜色丢掉，换成灰色再调原实现。
  2. `MMTableViewCellRedesignSelectionBackgroundView -applySelectionColor:` → 同上，换成同一个灰色再调原实现（盖住背景视图直接上色的那条路）。
- 灰色值是 **[猜]**：`[UIColor colorWithWhite:0.90 alpha:1.0]`（RGB 230,230,230，#E6E6E6）。头文件里没有绿色色值、也没有老微信灰色色值，这个数只是按“老微信列表点按灰”猜的，Suzuki 看截图觉得不对再改。
- 刻意不碰的：`MMTableViewCellRedesignSelectionBackgroundView -setBackgroundColor:`（也可能管静态卡片底色，改了整行会一直灰）；`MMTableViewCell -configureRedesignCard…backgroundColor:`（静态卡片底色）。范围是全部 `MMTableViewCell` 改版列表行（发现页、设置页等都走同一套 cell），不只限发现页——头文件里没有按页区分的 hook 点。
- 别的什么都没动：门控解锁原样，`DeviceInfo +isiPhoneDuo` 仍不碰，仍不创建任何玻璃视图、不调 `setupGlass` / `applyLiquidGlassRedesignMainTabStyle`，仍无 `UIBlurEffect`。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.0_iphoneos-arm64.deb`，**5,710 字节**，sha256 `1b15220bbc2db2bf26c2e1b19eaa750728761c4cbaaef6feed98dbb9fb4b390f`（选项 B 是 5,104 字节，多了 606 字节——两个 hook 的代码）
- dylib（包内，已 strip + 签名）：**68,848 字节**，sha256 `eeaf919f6340dbbabc94e4d00099d431f87e3bb2c25046b7d3751ef3cb9c6c5a`（选项 B 是 68,720 字节）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 1.0.0（没升号），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）

### 本次静态验证（全部通过）

- `lipo -info`：Non-fat，thin arm64
- `otool -L`：只链 Foundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem，无 Substrate / Cydia / ElleKit
- `nm -u`：含 Glass 的未定义符号 0；`isDuo` / `isFoldable` / `shouldUseGlass` 0
- 二进制字符串（包内 dylib）：`UIVisualEffectView` 0、`UIBlurEffect` 0、`setBackgroundColor` 0、`setupGlass` 0；新 hook 名在列：`setRedesignSelectedBackgroundColor` 1、`applySelectionColor` 1、`MMTableViewCellRedesignSelectionBackgroundView` 2；门控名在列：`isLiquidGlassRedesignEnabled` 2、`WCLiquidGlassRedesignState` 3
- 源码 grep（`WeChatLiquidGlass.m`，435 行，选项 B 是 324 行）：`setBackgroundColor` / `configureRedesignCard` 只有头部注释里讲“不碰”的 4 行，代码行 0 处——两个禁碰的方法确实没 hook

### 仍需真机验证

- 点按时那行是不是真变灰、松手是不是恢复原样，以及这个灰跟老微信的灰像不像、要不要调（色值是猜的）。
- 仍未钉死：改版浅绿到底是哪个 RGB、老微信灰到底是哪个 RGB——头文件里都没有，必须拿解密后的 8.0.81 二进制反编译找这两个方法的调用点，或 Suzuki 截图对比再调。

## 2026-12-04 删自己挂玻璃，只留门控解锁（选项 B，Suzuki 已确认）

### 崩溃根因（这次改动的直接原因）

- 2026-12-04 15:39，Suzuki 的 iPhone 17 Pro Max（iPhone18,2，iOS 27.0.1）上微信 8.0.81（8.0.81.35）闪退：`~/workspace/user/files/WeChat-2026-12-04-153917.ips`，incident `866604F8-8656-4791-8C7D-3997ACF93DF0`，主线程 EXC_CRASH / SIGABRT，`abort() called`，`-[UIVisualEffectView _addSubview:positioned:relativeTo:]`。
- 符号化（llvm-addr2line 对当时新鲜编出的 .theos/obj dSYM）：0x99c0 = 旧版 `WeChatLiquidGlass.m:343`，`SZLGApplyGlassToView` 里把玻璃层加进宿主；0x8e68 = line 880，`SZLGDiscoveredGlass_layout` 的无按钮 fallback 分支。
- 根因：被发现的玻璃组件宿主本身就是一个 `UIVisualEffectView`（如 `WCGlassEffectView : UIVisualEffectView`）。`SZLGDiscoveredGlass_layout` 的守卫只查了宿主的子视图里有没有 `UIVisualEffectView`，从没查宿主本身是不是一个，于是把一个 `UIVisualEffectView` 直接加进了另一个 `UIVisualEffectView` 里，触发了 UIKit 在 `_addSubview` 里的断言。修法不是给守卫再补一层判断，而是把自己挂玻璃整条路删掉——没有玻璃层可加，就没有这条崩溃路。

### 改了什么（`WeChatLiquidGlass.m` 从 1,106 行重写为 324 行，README 同步重写）

删掉的（代码里 grep 证据：全部 0 处，只剩头部注释里讲崩溃和边界的 13 行提及）：
- `SZLGMakeGlassEffect`、`SZLGMakeGlassContainerEffect`、`SZLGApplyGlassToView`、`SZLGApplyGlassContainerToViews`、`SZLGApplyWeChatFactoryGlassToView`（选项 A 加的微信工厂玻璃路——它还是创建并挂玻璃视图，所以也删）、`SZLGSaveOriginalBackground` / `SZLGRestoreOriginalBackground` / `SZLGRollbackView` / `SZLGRollbackAll`、`SZLGStyleTabBarView`、`SZLGStyleNavBarView`、`SZLGFindCustomNavButtons`、`SZLGStyleVisibleSurfaces`、`SZLGDiscoveredGlass_layout` + `SZLGDiscoverGlassComponents` + 探测扫描 hook 循环、全部底栏 / 导航栏 / 输入栏 / 控制器 layout hook、`kSZLGGlassTag` / `kSZLGGlassContainerTag`、每面 hook-installed 标志。
- 另删：直接调 `-setupGlass`（`WCLiquidGlassTabBarView`）和 `-applyLiquidGlassRedesignMainTabStyle`（`WCSearchBar`）——选项 B 下微信自己的代码在门控开了之后自己调，插件不再代调。
- `MMTabBar.liquidGlassRedesignEnabled` 不再单独置：它是微信自己在读门控后给底栏实例设的属性，门控 hook 在 constructor 里就装好了，微信创建底栏、读门控时读到的就是 YES；底栏是懒加载创建的，启动时一次扫描窗口也扫不到它，留一个 layout hook 只为置这一个属性不值得。如果将来真机验证发现底栏没变玻璃，再回来查是不是这个属性没被微信自己置上。

留下的（只剩门控解锁）：
- 启动门控（iOS >= 26 且 `NSClassFromString(@"UIGlassEffect")` 非空，且微信 >= 8.0.81，否则一个 hook 都不装）——没放宽；iOS 17.2.1 上仍每次回滚。
- `SZLGHookClassMethod` + `SZLGInstallGateUnlock`：`+[WCUIConfig isLiquidGlassRedesignEnabled]` 返回 YES；`+updateLiquidGlassRedesignForAccountLogin:` 跑原实现后把 `WCLiquidGlassRedesignState.sharedState.enabled / initialized` 置 YES；装 hook 时也立刻置一次。全部守卫（`NSClassFromString` / `respondsToSelector` / `@try/@catch`）都在。`DeviceInfo +isiPhoneDuo` 仍不碰。
- `__attribute__((constructor))` 入口、版本比较、日志；门控解锁 3 秒后重试一次（`WCUIConfig` 是懒加载的类，constructor 时可能还没加载）。
- `SZLGDuoLayoutAPIAvailable` 也删了（只服务于挂玻璃那条路）。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`（umask 0022 必须加，见选项 A 记录）
- 结果：一次编过，零编译错
- 验证 deb（构建机上，不交付、不拷进 `~/workspace/WeChatLiquidGlass/packages/`）：`com.suzuki.wechatliquidglass_1.0.0_iphoneos-arm64.deb`，**5,104 字节**，sha256 `b74cc3698b23d4ed33136cc8ed56ab608ca6706551a269dd23007986416f5320`（比选项 A 的 12,908 字节小了一大截——玻璃代码全删了）
- dylib（包内，已 strip + 签名）：**68,720 字节**，sha256 `79611f3661e5928f03d59687047f1046edc3203a539e29f1f5ae4d2413636fdb`（选项 A 是 87,328 字节）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 1.0.0（没升号），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）

### 本次静态验证（全部通过）

- `lipo -info`：Non-fat，thin arm64
- `otool -L`：只链 Foundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem，无 Substrate / Cydia / ElleKit
- `nm -u`：含 Glass 的未定义符号 0；`isDuo` / `isFoldable` / `shouldUseGlass` 0
- 二进制字符串（包内 dylib）：`UIVisualEffectView` 0、`UIBlurEffect` 0、`insertSubview` 0、`glassEffectViewWithContentView` 0、`SZLGApplyGlass` 0、`SZLGMakeGlass` 0、`kSZLGGlassTag` 0；门控名在列：`isLiquidGlassRedesignEnabled` 2、`WCLiquidGlassRedesignState` 3、`updateLiquidGlassRedesignForAccountLogin:` 1、`UIGlassEffect` 1（只作运行时存在性判断的字符串）
- 源码 grep（`WeChatLiquidGlass.m`，324 行）：`UIVisualEffectView` / `SZLGApplyGlassToView` / `SZLGDiscoveredGlass_layout` / `UIBlurEffect` / `setupGlass` / `applyLiquidGlassRedesignMainTabStyle` 的全部命中都在头部注释（崩溃记录 + 边界说明），代码行 0 处；`insertSubview`、`SZLGMakeGlass`、`glassEffectViewWithContentView`、`SZLGStyleTabBarView`、`SZLGStyleNavBarView`、`SZLGFindCustomNavButtons`、`SZLGStyleVisibleSurfaces`、`SZLGSaveOriginalBackground`、`SZLGRollback`、`SZLGApplyWeChatFactoryGlass`、`kSZLGGlassTag` 全文件 0 处
- dSYM 核查（`llvm-nm` + `llvm-dwarfdump`，`.theos/obj/arm64/WeChatLiquidGlass.dylib.dSYM`）：旧崩溃函数 `SZLGApplyGlassToView` / `SZLGDiscoveredGlass_layout` 已不存在；门控函数在列：`SZLGInstallGateUnlock`、`SZLGForceGlassStateEnabled`、`SZLGHookClassMethod`、`SZLGWCUIConfig_isLiquidGlassRedesignEnabled`、`SZLGWCUIConfig_updateForLogin`、`SZLGInit`
- 选项 A 的旧限制里关于挂玻璃的几条（`MMUISearchBar` fallback、`cornerConfiguration` 定形、`-setupGlass` 行为、工厂 `style` 传 0 的含义）不再是插件的事——微信自己的代码决定，插件不挂玻璃、不调这些入口。

## 2026-12-04 补门控（选项 A，Suzuki 已确认）

改了什么（4 项，全部在 `WeChatLiquidGlass.m`，README 同步改了）：

1. **门控解锁（新，主路）**：类方法 swizzle `+[WCUIConfig isLiquidGlassRedesignEnabled]` 返回 YES；hook `+updateLiquidGlassRedesignForAccountLogin:`，跑完原实现后把 `WCLiquidGlassRedesignState.sharedState.enabled / initialized` 置 YES；装 hook 时也立刻置一次（登录可能已经发生过）。`DeviceInfo +isiPhoneDuo` **没碰**——只开玻璃总开关，不伪造 Duo 机型。每一步都守 `respondsToSelector` / `NSClassFromString` / `@try/@catch`；类不在就记日志、只走自己挂玻璃那条路。
2. **真玻璃底栏（直接 hook）**：`WCLiquidGlassTabBarView -layoutSubviews` 直接 hook（头文件里它没有自己的 `layoutSubviews`，layout 走继承的 `WCTabBarView -layoutSubviews`；`layoutItemViews` 是内部步骤，不另 hook，免得一次 layout 触发两次；子类 hook 在父类 hook 之前装，抓到的原实现才是真正的父类实现）。先调 `-setupGlass`，`glassGroup` / `platterView` 非空说明微信自己的玻璃已生效、不叠层；没起来才走通用底栏路。`MMTabBar.liquidGlassRedesignEnabled` 挂玻璃时一并置 YES。另修了一个直接 hook 引入的冲突：探测层扫到 `WCLiquidGlassTabBarView` 时会再 hook 它一次、用通用 discovered 实现换掉直接 hook 的实现（子类上已有我们加的方法，`class_addMethod` 加不上就走 `method_setImplementation`），已在探测循环里跳过这个类。
3. **搜索栏（直接入口）**：`WCSearchBar` 先调 `-applyLiquidGlassRedesignMainTabStyle`，再看 `searchBoxGlassContainer` 起没起来，没起来才由我们挂系统玻璃；`MMUISearchBar`（8.0.81 头文件里仍在）保留作 fallback。
4. **cornerConfiguration**：`UICornerConfiguration` 是 Swift 结构体，不是 ObjC 类，`NSClassFromString` 永远查不到，没硬编混淆后的 Swift 符号名。折中：底栏先试微信自己的工厂 `+glassEffectViewWithContentView:style:cornerConfiguration:tintColor:interactive:`，`cornerConfiguration` 传 nil（微信选默认形状）、`contentView` 传 nil（只要一块空玻璃背景层，不 reparent 宿主）；工厂不在 / 造不出来才走 `UIGlassEffect` + `layer.cornerRadius`。`style` 传 0 的含义未核实。旧注释里“拿到 iOS 26 SDK 后再改成 cornerConfiguration”已按实际做法改写。

### 本次构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统；中途服务重启丢过一次 /root/build，按 AGENTS.md 的教训：/root 不持久，源码在 ~/workspace 里没丢，重拷重编）
- 命令：`umask 0022 && make package FINALPACKAGE=1 ARCHS=arm64`（umask 0022 必须加：默认 umask 0007 时 theos 新建的 staging `DEBIAN/` 目录是 770，dpkg-deb 报 `control directory has bad permissions 770` 打包失败；编译本身一次就过）
- 结果：一次编过，零编译错（最后一轮改完探测层跳过 `WCLiquidGlassTabBarView` 的 guard 后重编，同样一次过）
- 验证 deb：`com.suzuki.wechatliquidglass_1.0.0_iphoneos-arm64.deb`，**12,908 字节**，sha256 `93236b1878815d5fd49128237a692ceaaacef213006d970574722f50abe27c9b`
- dylib（包内，已 strip + 签名）：**87,328 字节**，sha256 `9e9825d39438d128fabe255b11747bc88f35485fec0b0196ad5a99d71f12bb88`
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 1.0.0（没升号），架构 iphoneos-arm64；Filter 只进 `com.tencent.xin`（deb 内 plist 已核对）

### 本次静态验证（全部通过）

- `lipo -info`：Non-fat，thin arm64（包内 dylib 和 .theos/obj dylib 同一 sha256）
- `otool -L`：只链 Foundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem，无 Substrate / Cydia / ElleKit
- `nm -u`：含 Glass 的未定义符号 0；`isDuo` / `isFoldable` / `shouldUseGlass` 0
- 二进制里 `UIBlurEffect` 0 次；源码里 `UIBlurEffect` / `CAGradientLayer` 只出现在全局规则注释的 3 行说明文字里，没有一行仿真代码
- 新门控名以运行时字符串在二进制里：`isLiquidGlassRedesignEnabled`、`WCLiquidGlassRedesignState`、`WCLiquidGlassTabBarView`、`setupGlass`、`applyLiquidGlassRedesignMainTabStyle`、`glassEffectViewWithContentView`、`updateLiquidGlassRedesignForAccountLogin:`、`setLiquidGlassRedesignEnabled:` 全部在列；`UICornerConfiguration` 0 次（没假装能 NSClassFromString 查它）
- 头部注释的 `[待砸包]` 门控行已删，门控项全部标 `[来源: 8.0.81头文件]`；README 的“门控待钉死”一节已改成“门控已钉死”+“仍未钉死”两节

## 构建

- 工具链：theos 自带 clang 11.1.0，SDK iPhoneOS16.5.sdk
- 构建位置：/root/build/WeChatLiquidGlass（overlay 文件系统，ldid 签名在 btrfs 工作区上会失败）
- 命令：`make package FINALPACKAGE=1 ARCHS=arm64`
- 结果：一次编过，修了两个编译错：
  1. `topItem.leftBarButtonItems ?: @[]` —— 老 clang 不认 `?:` 后面直接跟 `@[]` 字面量，改成显式判空后 `addObjectsFromArray:`。
  2. `SZLGRollbackAll` 未被调用，theos 把未用函数当错 —— 加 `__attribute__((used))` 留住这个全量回滚统一出口。

## 交付物（验证用，不发）

- 验证 deb：`com.suzuki.wechatliquidglass_1.0.0_iphoneos-arm64.deb`，**11,306 字节**，sha256 `0fb38cec882ce1c17dfadc16694069123b3e149a8da12df4e5ebad2f2759fe6a`
- dylib（包内，已 strip + 签名）：**86,096 字节**，sha256 `e46b15b505a480288a2705ee98d59086de9328bc93c335196e00c2a2a336aef4`
- dylib（.theos/obj，未 strip）：sha256 `8704ddbdbc67972b428ab5e953db1a93794b3dd50a66276821fea9064f1dd539`（与包内不同是正常的：打包时 strip + 签名）

## 静态验证（全部通过）

- `lipo -info`：Non-fat，thin arm64
- `otool -L`：只链 Foundation / UIKit / CoreGraphics / QuartzCore / libobjc / libSystem，无 Substrate / Cydia / ElleKit
- `__mod_init_func` 在 `__DATA_CONST`，constructor 在
- Filter：只进 `com.tencent.xin`（deb 内 plist 已核对）
- control：包名 `com.suzuki.wechatliquidglass`（猜的），版本 1.0.0，架构 iphoneos-arm64
- **无直接玻璃符号引用**：`nm -u` 里没有任何含 Glass 的未定义符号；`UIGlassEffect` / `UIGlassContainerEffect` 只以字符串形式出现在二进制里（`NSClassFromString` 运行时查找），编译期零引用——在 iOS 17 上不会因缺符号启动就崩
- **零仿真代码**：二进制里 `UIBlurEffect` 出现 0 次；源码里 `UIBlurEffect` 只出现在全局规则注释的 2 行说明文字里，没有一行仿真代码
- **没编造门控方法名**：二进制里 `isDuo` / `isFoldable` / `shouldUseGlass` 出现 0 次
- 源码 `grep -i "UIBlurEffect|SystemMaterial|CAGradientLayer"`：只有注释里的说明，没有代码

## 已知限制（真机未验证，本机无 iOS 26/27 越狱真机）

- **选项 B（2026-12-04，最新）已取代下面几条关于挂玻璃的旧限制**：`MMUISearchBar` fallback、`cornerConfiguration` 定形、`-setupGlass` 行为、工厂 `style` 传 0 的含义不再是插件的事——插件不挂玻璃、不调这些入口，微信自己的代码在门控开了之后自己决定。保留的未钉死项：(1) `+isLiquidGlassRedesignEnabled` 的实现到底读了什么（机型 / iOS 版本 / 服务端灰度）；(2) 微信自己的玻璃工厂内部是不是真调系统 `UIGlassEffect`（头文件里 0 次）；(3) 门控强制 YES 后微信自己的玻璃在真机上到底跑不跑、跑起来什么样——插件不再挂玻璃兜底，微信自己的玻璃没起来，那一面就是原样。
- 硬矛盾：14/15 越狱机是 iOS 17.2.1，没有 `UIGlassEffect`，插件在这些机器上每次都会回滚（等于没装）；有真接口的 iOS 26/27 机器又基本没越狱。这份源码要等 Dopamine 出 14/15 的 iOS 26/27 支持才能真正跑起来验证。
- 门控已钉死（2026-12-04 补门控后）：`WCUIConfig +isLiquidGlassRedesignEnabled` / `WCLiquidGlassRedesignState.sharedState` 全部来自 8.0.81 头文件。仍未钉死、必须拿解密后的 8.0.81 二进制反编译才能定：(1) `+isLiquidGlassRedesignEnabled` 的实现到底读了什么（机型 / iOS 版本 / 服务端灰度）；(2) 微信自己的玻璃工厂内部是不是真调系统 `UIGlassEffect`（头文件里 0 次）。
- 崩溃已修（选项 B）：2026-12-04 15:39 的闪退（.ips incident `866604F8-8656-4791-8C7D-3997ACF93DF0`，`UIVisualEffectView _addSubview` 断言，旧版 `WeChatLiquidGlass.m:343` / `:880`）根因是把玻璃层加进了本身就是 `UIVisualEffectView` 的宿主；选项 B 删掉了全部自己挂玻璃的代码，dSYM 里旧崩溃函数已不存在。
