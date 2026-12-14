# DevEco Code for Linux ARM64

基于 [openharmony-sig/deveco-code](https://gitcode.com/openharmony-sig/deveco-code)（opencode.ai / `anomalyco/opencode` 的 DevEco 分支）源码，为 **Linux ARM64 (glibc)** 构建的安装包，可在 proot Ubuntu / Termux proot-distro 等 ARM64 Linux 环境中使用。

## 为什么需要这个仓库

上游 `deveco-code` 的构建脚本只声明了 macOS 与 Windows 目标（`packages/opencode/script/build.ts` 的 `allTargets`），安装脚本也只允许 `darwin-*`。本仓库通过最小补丁恢复 Linux 构建支持，并用 GitHub Actions 的官方 ARM64 运行器原生编译，避免交叉编译带来的原生模块架构问题。

## 构建

工作流：`.github/workflows/build-linux-arm64.yml`

- 运行器：`ubuntu-24.04-arm`（GitHub 官方 ARM64）
- Bun：`1.4.2`（与 `packageManager` 一致）
- 目标：`bun-linux-arm64`（glibc）

手动触发：

```bash
gh workflow run build-linux-arm64.yml -f version=0.1.0
```

产物：

- `deveco-code-<version>-linux-arm64.tar.gz`
- `deveco-code-<version>-linux-arm64.tar.gz.sha256`
- 同时自动创建 `v<version>` Release 并附上以上文件

## 安装（proot Ubuntu ARM64）

```bash
# 1) 依赖
apt update && apt install -y curl tar

# 2) 安装（直连）
curl -fsSL -o install-linux.sh https://raw.githubusercontent.com/kingopenr010077/deveco-linux-arm64/main/install-linux.sh
bash install-linux.sh -v 0.1.0

# 网络受限时走镜像
DEVECO_MIRROR=https://ghproxy.imciel.com bash install-linux.sh -v 0.1.0

# 3) PATH
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc

# 4) 使用
cd ~/your-project && deveco
```

安装布局（与上游一致）：

```
~/.local/share/deveco/versions/<version>/bin/deveco
~/.local/share/deveco/versions/<version>/vendor/ripgrep/rg
~/.local/bin/deveco -> .../versions/<version>/bin/deveco
```

## 相对上游的改动

1. `packages/opencode/script/build.ts`
   - `allTargets` 增加 `linux-arm64`、`linux-x64`
   - `rgArchiveMap` 增加 Linux 的 ripgrep 归档名
2. `packages/opencode/script/postinstall.ts`
   - `supportedPlatforms` / `rgNpmMap` 增加 `linux-arm64`、`linux-x64`（`@vscode/ripgrep-linux-arm64`）
3. 新增 `install-linux.sh`、`.github/workflows/build-linux-arm64.yml`

其余代码与上游保持一致。

## 升级

安装 0.2.6 及以上版本后，`deveco upgrade` 会自动走本仓库的 Release（Linux 分支），不再请求上游只发布 macOS/Windows 的 GitCode 安装脚本：

```bash
deveco upgrade            # 升级到本仓库最新版
deveco upgrade 0.3.0      # 指定版本
```

> 0.1.0 是首次构建，代码里还没有 Linux 升级分支，需手动跑一次 `install-linux.sh -v 0.2.6` 跨过来。

`Sync Upstream Release` 工作流每天 04:00 检查上游 gitcode 最新 Release，发现新版本会自动用「上游源码 + `patches/linux-arm64.patch`」构建并发布，因此升级链路可长期自维持。

### install-linux.sh 支持的调用约定

| 方式 | 说明 |
|------|------|
| `-v 0.2.6` | 指定版本 |
| `-b ./deveco` | 从本地二进制安装 |
| `VERSION=0.2.6` | 环境变量指定版本（`deveco upgrade` 内部使用） |
| `DEVECO_MIRROR=https://ghproxy.imciel.com` | 走加速镜像 |
| `DEVECO_REPO=owner/repo` | 覆盖 Release 仓库 |

## 验证结果（proot Ubuntu 26.04 / ARM64）

| 项目 | 结果 |
|------|------|
| `deveco --version` | `0.1.0` |
| `deveco --help` | 全部子命令正常 |
| `deveco serve --port 4096` | HTTP 200，内嵌 Web UI 正常返回 |
| TUI 启动（pty） | 正常渲染 banner 与安全确认界面（opentui 原生库加载成功） |
| 内置 ripgrep | `ripgrep 15.0.0` |
| 安装脚本（镜像 + aria2c 多线程） | ~7.9 MB/s，安装成功 |

### 0.2.6 追加验证

| 项目 | 结果 |
|------|------|
| `deveco upgrade`（已是新版） | `0.2.6 is not newer than 0.2.6` ✅ |
| `latest()` 走 GitHub 而非 GitCode | 用不存在的 `DEVECO_LINUX_REPO` 得到 `404 https://api.github.com/...` ✅ |
| `VERSION=v0.2.6` 环境变量安装 | 与 `deveco upgrade` 的调用约定一致，安装成功 ✅ |

## 登录（华为账号）

DevEco Code 的内置模型需要「Sign in with HUAWEI ID」，登录是浏览器 OAuth：程序在 `127.0.0.1:10101`（占用则 34567-34570）起本地回调服务器，拿到华为返回的 `tempToken` 后换取 JWT。

从 **0.2.7** 起，Linux 下会依次尝试：

1. `termux-open-url`（Termux/proot 环境，直接调起手机浏览器）
2. `xdg-open`（有桌面环境时）
3. 都失败也不影响登录继续，登录链接会写到 `~/.local/share/deveco/login-url.txt`

浏览器没自动弹出来时，开另一个终端：

```bash
cat ~/.local/share/deveco/login-url.txt
```

把链接复制到手机/电脑浏览器打开。因为 proot 与 Android 共享网络命名空间，登录成功后浏览器跳转的 `http://127.0.0.1:10101/callback?...` 能直接打到 proot 内的回调服务器。

注意事项：

- 等待超时为 10 分钟，超时后重新触发登录即可（旧的 `login-url.txt` 会被覆盖）
- 仅支持中国区华为账号，非中国区会返回 451 / 「仅支持中国区账号」
- 内置模型请求会先做实名/协议校验，未实名时 TUI 会引导

## 已知限制

- **权限沙箱在 Linux 上不可用**：`@bitfun-ai/sandbox` 只提供 darwin / win32 原生包。上游代码对非 macOS 是 fail-closed（懒加载时抛 `UnsupportedPlatform`），因此 Linux 上以完全访问模式运行，不影响主流程。
- 仅发布 glibc 构建；musl（Alpine）请自行用同一工作流添加 `abi: "musl"` 目标。
- 产物为单文件二进制（Bun 编译），内嵌 Web UI、opentui 原生库与 ripgrep，除 `vendor/ripgrep` 外无需外部依赖。
