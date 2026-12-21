# Fenn Files

[English](README.md)

Fenn Files 是基于 Vitul、React 和 Rust 的桌面文件管理器。顶部是标签页、路径栏和筛选框，左侧是常用位置、收藏和磁盘，中央是列表或网格，右侧可切换预览、属性和 Agent。底部终端使用真实 PTY，可打开多个会话。界面采用 Tailwind CSS 4 和 Lucide 图标，支持中英文和浅色、深色主题。

## 本地开发

需要 Node.js 22.13 或以上、pnpm 12.4.2 和 Rust 工具链。macOS 需要 Xcode Command Line Tools。

```sh
pnpm install --frozen-lockfile
pnpm vitul dev
```

`pnpm build` 生成前端静态资源。`pnpm vitul build` 构建当前平台的桌面安装包，macOS 应用位于 `target/release/bundle/macos/Fenn Files.app`，磁盘映像位于 `target/release/bundle/dmg/`。

在 Windows 上配置[桌面构建依赖](https://v2.tauri.app/start/prerequisites/#windows)后，运行 `pnpm install --frozen-lockfile` 和 `pnpm vitul build --bundles nsis --ci`。使用默认的 x64 Rust 工具链时，安装包位于 `target/release/bundle/nsis/`。

## 文件浏览与数据

- 双击打开文件或目录。`⌘L` 编辑路径，`⌘F` 筛选当前目录，空格预览所选文件。右键菜单提供新建、复制、剪切、粘贴、重命名、废纸篓和系统打开方式。Windows 使用 Ctrl 组合键。
- 在列表或网格中直接输入 `a`，会按当前显示顺序选中名称以 `a` 开头的第一个文件或文件夹。1 秒内再输入 `b`，就会定位到以 `ab` 开头的第一项。匹配不区分大小写，停顿 1 秒后重新开始。
- 浏览文件时，Backspace 返回上一级目录，Enter（回车）打开所选文件或进入所选目录，F2 重命名。在 macOS 上也可用 ⌘↓ 打开所选项。
- Delete（向前删除键）将所选项移到废纸篓，Shift+Delete 永久删除。两种操作都会先弹出确认框。Mac 紧凑键盘可用 Fn+Backspace 代替向前删除键。
- macOS 用 `getattrlistbulk` 批量读取名称、大小、创建和修改时间。列表和网格只渲染可见行，文件系统事件按名称合并，手动刷新会重读整份目录。文件索引在后台写入 SQLite。
- 全局设置、收藏、各目录的视图和排序、文件索引和操作记录共用一个 SQLite 库。macOS 路径为 `~/Library/Application Support/com.litevar.fennFiles/app.db`。已有的 `.fenn` 保留原样，新版从默认设置开始，按实际文件建立索引。
- 界面和 Agent 共用原生目录监听。文件变化只更新相应目录内受影响的条目。首次访问、监听丢失事件或卷不支持监听时，会重新核对目录。

## 右侧 Agent

启动 AgentOS Desktop 后，Fenn Files 使用 Vitul 预置的 `agentos-sdk-ts` 注册 `com.litevar.fennFiles` 并订阅 Gateway，默认地址是 `http://localhost:8888`。助手可使用当前目录、文件和终端选区，支持流式回复、选择模型、图片附件和文件工具审批。文件管理器可以离线使用。

在侧栏用自然语言按名称、类型、大小或修改时间查找文件。可以就地预览和勾选结果，也可以在新标签页中打开结果列表。批量改名和移动会先列出每一项的原路径和目标，勾选后点击应用即可执行。结果卡片支持撤销该批操作，撤销记录保存在应用数据库中。

选中文件或文件夹，右键打开「附近传输」，点击接收设备即可发送。Fenn 使用设备级 DiscoveryKit 和 TransferKit，由对方的 AgentOS Desktop 接收。两端都需开启 AgentOS 附近传输。Gateway 返回可跟踪的会话后，Fenn 底部状态栏可显示进度。也可以点击「在本机 AgentOS 中选择…」打开本机设备选择器。

需要其他 Gateway 时，在 `.env.local` 设置 `VITE_AGENTOS_GATEWAY_URL`，并将对应来源加入 `vitul.conf.json` 的 `csp` 和 `devCsp` 中的 `connect-src`。前端配置会随应用分发。

## 验证

```sh
pnpm check
node --test tests/*.test.mjs
cargo test --workspace --locked
cargo bench -p fenn-core --bench directory --locked
```

基准在临时目录创建 1,000 和 10,000 个空文件，记录首次建索引并查询的时间。随后对索引过滤查询、枚举加名称排序、重命名后立即查询分别预热两次，取九次中位数。窗口耗时还包括 IPC 和 WebView 渲染。

## 代码位置

- `src/` 是 React 界面、目录监听和 Agent 会话。`src/lib/file-tools.json` 定义了 Agent 可调用的文件工具。
- `backend/src/tools/` 实现文件、索引、预览、终端和应用数据存储。`src-vitul/` 通过本机 IPC 暴露这些操作，桌面操作和 Agent 回调共用同一个 Rust 实现。
- 原 Flutter 工程归档在 Git 历史的 `vender/fenn-file-flutter/` 目录中。其中的本地 `chatkit_dart` 依赖指向与本仓库同级的检出目录。[Flutter 源码归档](https://gitlab.litevar.com:90/litevar/jan/fenn-files/-/tree/e8d6952e04c5445d6ef1865030eb7bc47ad6d345/vender/fenn-file-flutter)
