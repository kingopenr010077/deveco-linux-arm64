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

## 跳过启动引导与加速启动

每次启动 TUI 都要过一遍「Configure DevEco Studio Path → 同意条款」，且大目录下启动要几分钟。原因与解法：

| 卡点 | 触发条件 | 解法 |
|---|---|---|
| `Configure DevEco Studio Path` | `hasConfiguredDevEcoHome()` 为假（`DEVECO_HOME` 为空且没有已保存路径） | 设 `DEVECO_HOME` 为任意存在的目录 |
| 产品协议页 | `productAgreementDetails().accepted` 为假 | 接受一次即写入 `~/.local/state/deveco/product-agreement.json`，之后永久生效 |
| `review_required` 协议页 | 服务端要求新版本协议 | 只能重新接受，属正常合规提示 |
| `Collect Logs` 日志上传页 | 上次进程被强杀，`~/.local/share/deveco/log/.running-<pid>` 残留，且 `kv.json` 的 `crash_upload_enabled` 为 `true` | 置 `crash_upload_enabled: false` |
| `Safety Check: Is this a project you trust?` | 未信任的目录；home 目录永远弹窗且不落盘 | `DEVECO_TRUST=1` |
| 启动递归遍历目录 | `FileWatcher` 用 inotify 递归订阅工作目录 | `DEVECO_EXPERIMENTAL_DISABLE_FILEWATCHER=true` |
| `project copy refresh` 整目录复制 | 选中项目时复制快照 | `DEVECO_EXPERIMENTAL_DISABLE_COPY_ON_SELECT=1` |
| 在超大目录里启动 | deveco 启动时扫描工作目录，文件越多越慢 | 换到一个只有少量文件的目录启动（见下节） |

写入 `/etc/profile.d/00-deveco-home.sh`（对 wrapper 的 `bash -lc` 和登录 shell 都生效）：

```bash
export DEVECO_HOME=/opt/devecostudio
export DEVECO_TRUST=1
export DEVECO_EXPERIMENTAL_DISABLE_FILEWATCHER=true
export DEVECO_EXPERIMENTAL_DISABLE_COPY_ON_SELECT=1
```

先建好目录：`mkdir -p /opt/devecostudio`。`hasConfiguredDevEcoHome()` 只看 `DEVECO_HOME` 是否非空，不校验内容，但指向存在的目录可避免 `shell`/`skill` 两个工具在拼接 PATH 与探测内置技能时报路径不存在。

验证：

```bash
cd <repo>/packages/opencode
DEVECO_HOME=/opt/devecostudio bun -e '
import { hasConfiguredDevEcoHome } from "./src/tool/lib/env"
import { productAgreementDetails } from "./src/cli/deveco-product-agreement"
console.log("studio:", await hasConfiguredDevEcoHome())
const p = await productAgreementDetails()
console.log("accepted:", p.accepted, "upload:", p.upload.state)
'
# studio: true
# accepted: true upload: pending
```

副作用：关闭 file watcher 后编辑文件不会实时触发刷新（LSP 诊断、依赖变更提示不自动更新）；关闭 copy-on-select 后不再生成项目工作副本。proot 下 `fs.inotify.max_user_watches` 只有 4096，监听本来就不完整，因此这份取舍通常划算。

### 关掉「Collect Logs」日志上传页

现象：启动时先出现一页 `Collect Logs`，列出 `deveco.log` / MCP 日志，要求选文件后 `Upload` 或 `Skip`，按 Esc 或 `Skip` 才能继续。

原因在 `packages/opencode/src/cli/crash-detect.ts`：

1. 每次启动往 `~/.local/share/deveco/log/` 写 `.running-<pid>` 标记
2. 正常退出会删掉自己的标记；被 `kill -9`、崩溃或被终端带走则留下
3. 下次启动扫描到死 PID 的标记 → 判定「上次崩溃」→ 弹 `Collect Logs`

所以频繁强杀进程（改配置、调试时很常见）就会反复看到这一页。

彻底关掉：

```bash
python3 - <<'PY'
import json, pathlib

file = pathlib.Path.home() / ".local/state/deveco/kv.json"
file.parent.mkdir(parents=True, exist_ok=True)
kv = json.loads(file.read_text()) if file.exists() and file.stat().st_size else {}
kv["crash_upload_enabled"] = False
file.write_text(json.dumps(kv, indent=2, ensure_ascii=False))
PY
rm -f ~/.local/share/deveco/log/.running-*
```

`crash_upload_enabled: false` 后 `checkOnStartup()` 直接返回，既不写标记也不再弹页；残留标记顺手删掉即可。`install-linux.sh` 已包含这一步。需要恢复时在 TUI 隐私设置里重新打开。


### 不要拿 home 目录当启动目录

deveco 启动时会扫描工作目录。Termux 的 home 是重灾区：

```bash
cd /data/data/com.termux/files/home
time find . -type f | wc -l
# 715614
# real 2m19.283s
```

七十多万个文件，单是遍历一遍就要 **139 秒**，TUI 在这段时间里既不显示界面也不响应。实测同一台机器、同一份二进制：

| 启动目录 | 进入 `Ask anything` 耗时 |
|---|---|
| `/data/data/com.termux/files/home`（71.5 万文件） | 78 ~ 121 秒 |
| `/tmp/emptydir`（空） | 1 ~ 5 秒完成初始化，22 秒进对话 |
| `/root/deveco-work`（1 个文件） | **20.2 秒** |

所以推荐固定一个干净目录当默认工作目录：

```bash
mkdir -p /root/deveco-work
```

Termux 包装脚本（`termux-deveco.sh`）默认就切到 `/root/deveco-work`，从任何目录敲 `deveco` 都不再扫描 home。需要改目录时：

```bash
DEVECO_WORKDIR=/root/work/myproject deveco   # 指定容器内目录
DEVECO_HERE=1 deveco                         # 沿用当前目录（当前目录很大时不要用）
```

要在某个真实项目里工作时指定该项目目录即可；只是随便问问题时留在干净目录最省时间。


## 在 Termux 里一条命令启动（推荐）

不想每次敲 `proot-distro login ubuntu` 再进容器，就在 **Termux 原生环境**装一个透传命令：

```bash
curl -fsSL https://raw.githubusercontent.com/kingopenr010077/deveco-linux-arm64/main/termux-deveco.sh | bash
```

之后在 Termux 任意目录：

```bash
deveco                 # 直接进 TUI
deveco run "问题"       # 单次问答
deveco upgrade         # 升级
```

包装脚本做的事：

- `proot-distro login ubuntu --shared-tmp -- /bin/bash -lc ...`
- 默认进入容器内的 `/root/deveco-work`（只有一个说明文件的干净目录），避免扫描巨大的 home 目录
- `DEVECO_WORKDIR=/路径` 指定其他目录，`DEVECO_HERE=1` 才沿用当前 Termux 目录
- 参数原样透传给容器内的 `/root/.local/bin/deveco`
- 容器内没装 deveco 时给出安装提示并非零退出

换发行版：`DEVECO_DISTRO=debian deveco`。卸载：`rm "${PREFIX}/bin/deveco"`。

注意必须在 Termux 原生环境执行安装脚本；在容器里执行会因 `proot-distro` 拒绝嵌套而报错。

## 用 OpenRouter 免费模型（不需要华为实名）

内置 `deveco/*` 模型要求华为账号完成实名认证（`realName: false` 时 CLI 会在发起请求前拦截）。如果不想实名，可以改用 OpenRouter 的 `:free` 模型，完全免费且不需要实名。

### 接入

```bash
deveco auth login openrouter     # 交互粘贴 sk-or-v1-... 开头的 key
```

key 也可由 `OPENROUTER_API_KEY` 环境变量提供。凭据存入 `~/.local/share/deveco/auth.json`（`LocalCrypto` 加密，`type: api`）。

验证：

```bash
deveco models | grep ':free'
```

### 设为默认模型

`~/.config/deveco/deveco.jsonc`：

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "model": "openrouter/nvidia/nemotron-3-ultra-550b-a55b:free",
  "small_model": "openrouter/nvidia/nemotron-3.5-lightning:free"
}
```

`small_model` 用于生成会话标题、压缩上下文等辅助调用。**不设置时它会落到 `anthropic/claude-haiku-4.5`，在中国大陆会返回 `403 This model is not available in your region.`**，标题生成失败并刷错误日志。用免费模型覆盖掉即可。

### 模型 ID 的写法陷阱

`openrouter/free` 这个自动路由模型，provider 是 `openrouter`，模型 ID 本身也叫 `openrouter/free`，因此完整标识要写两次：

```bash
deveco run --model "openrouter/openrouter/free" "..."   # ✅ 可用
deveco run --model "openrouter/free" "..."              # ❌ Model not found，请求不会发出
```

同理，TUI 的 `/models` 里如果看到 `openrouter/free` 并被选中，会静默失败——界面没有回复也没有报错，因为模型解析阶段就退出了。日志里表现为只有 `small=true` 的标题请求，没有主模型的 `small=false` 请求：

```
message=stream providerID=openrouter modelID=... small=true agent=title   ← 有
（缺失 small=false agent=build）                                          ← 主请求没发出去
```

### 实测可用的免费模型（2026-12）

| 模型 | 上下文 | 工具调用 | 备注 |
|---|---|---|---|
| `nvidia/nemotron-3-ultra-550b-a55b:free` | 1,000,000 | ✅ | 550B，综合最强，推荐做默认 |
| `nvidia/nemotron-3.5-lightning:free` | 1,000,000 | ✅ | 快，适合小任务 |
| `nvidia/nemotron-3.5-super-vl:free` | 1,000,000 | ✅ | 多模态 |
| `nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free` | 256,000 | ✅ | 轻量 |
| `recursive/flint-v1.1:free` | 262,144 | ✅ | |
| `liquid/lfm-3-1.7b:free` | 262,144 | ✅ | 太小，不建议 |
| `openrouter/free` | 200,000 | ✅ | 自动路由到可用免费模型 |

以下免费模型当前**不稳定**，别设为默认：`google/gemma-4-31b-it:free`、`google/gemma-4-26b-a4b-it:free`、`z-ai/glm-5.3:free`（上游 429 过载）、`meta/muse-ember-1.1:free`（`403 not available in your region`）、`scaledown/toolcall:free`（要求非空 `tools` 数组，普通对话 400）。

### 额度与限流

免费模型池是全站共享的，未充值账号约 **50 请求/天**，账户累计充值 $10 后升到 **1000 请求/天**。遇到 `429 Provider returned error ... temporarily rate-limited upstream` 不是配置问题，换一个免费模型即可：

```bash
deveco run --model "openrouter/nvidia/nemotron-3.5-lightning:free" "..."
```

TUI 内用 `/models` 切换。

## TUI 提示音导致 ALSA 报错刷屏（proot 无 /dev/snd）

现象：提交问题后，思考/处理过程中屏幕突然闪现几十行

```
ALSA lib confmisc.c:1342:(snd_func_refer) error evaluating name
ALSA lib pcm.c:2722:(snd_pcm_open_noupdate) Unknown PCM dmix:0,0
ALSA lib confmisc.c:165:(snd_config_get_card) Cannot get card index for 0
```

界面被冲掉、内容短暂消失，随后重绘恢复，不影响最终回答。

原因：TUI 的 attention 提示音走 `@opentui/core` 的音频引擎（`packages/tui/src/audio.ts`），`attention.sound` 默认为 `true`（`packages/tui/src/config/index.tsx`）。proot 容器没有 `/dev/snd`，音频引擎初始化 ALSA 失败，经 stderr 刷到终端上。

修复（安装脚本已自动执行，手动等价做法）：

```bash
cat > /etc/asound.conf <<'EOF'
pcm.!default {
    type null
}

ctl.!default {
    type null
}
EOF
```

音频调用仍然"成功"，但输出到 null 设备，不出声也不报错。

验证：

```bash
cd <repo>/packages/tui
echo 'import { Audio } from "@opentui/core"; const a = Audio.create({ autoStart: true }); console.log("started:", a.isStarted()); a.dispose()' > /tmp/t.ts
cp /tmp/t.ts ./t-tmp.ts && bun run ./t-tmp.ts; rm -f ./t-tmp.ts
# 修复前：几十行 ALSA lib 报错
# 修复后：started: true
```

也可在 TUI 内用 `/sound` 打开声音设置面板关闭提示音（存 KV，优先级高于配置文件）。注意 `attention` **只接受在 TUI 配置层**，写进项目级 `deveco.jsonc` 会报 `Unrecognized key: attention`。

## 已知限制

- **权限沙箱在 Linux 上不可用**：`@bitfun-ai/sandbox` 只提供 darwin / win32 原生包。上游代码对非 macOS 是 fail-closed（懒加载时抛 `UnsupportedPlatform`），因此 Linux 上以完全访问模式运行，不影响主流程。
- 仅发布 glibc 构建；musl（Alpine）请自行用同一工作流添加 `abi: "musl"` 目标。
- 产物为单文件二进制（Bun 编译），内嵌 Web UI、opentui 原生库与 ripgrep，除 `vendor/ripgrep` 外无需外部依赖。
