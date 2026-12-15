#!/usr/bin/env bash
# DevEco Code Linux ARM64 安装脚本
# 用法：
#   ./install-linux.sh                 # 安装最新版本
#   ./install-linux.sh -v 0.1.0        # 安装指定版本
#   ./install-linux.sh -b ./deveco     # 从本地二进制安装
#   DEVECO_MIRROR=https://ghproxy.imciel.com ./install-linux.sh   # 使用加速镜像
set -euo pipefail

APP=deveco
REPO=${DEVECO_REPO:-kingopenr010077/deveco-linux-arm64}
MIRROR=${DEVECO_MIRROR:-}
BIN_DIR="$HOME/.local/bin"
BIN_LINK="$BIN_DIR/$APP"
VERSIONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/deveco/versions"
TMPDIR_BASE="${TMPDIR:-/tmp}"

MUTED='\033[0;2m'; GREEN='\033[0;32m'; RED='\033[0;31m'; NC='\033[0m'
info() { echo -e "${MUTED}$*${NC}"; }
ok()   { echo -e "${GREEN}$*${NC}"; }
die()  { echo -e "${RED}错误：$*${NC}" >&2; exit 1; }

usage() {
  sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

version="${VERSION:-}"
version="${version#v}"
local_binary=""
while [ $# -gt 0 ]; do
  case "$1" in
    -v|--version) version="${2#v}"; shift 2 ;;
    -b|--binary)  local_binary="$2"; shift 2 ;;
    -h|--help)    usage ;;
    *) die "未知参数：$1" ;;
  esac
done

# ── 平台检查 ────────────────────────────────────────────────
[ "$(uname -s)" = "Linux" ] || die "此脚本仅支持 Linux"
arch=$(uname -m)
[ "$arch" = "aarch64" ] || [ "$arch" = "arm64" ] || die "此安装包仅支持 ARM64（当前 $arch）"

command -v curl >/dev/null 2>&1 || die "需要 curl：apt install -y curl"
command -v tar  >/dev/null 2>&1 || die "需要 tar：apt install -y tar"

mkdir -p "$VERSIONS_DIR" "$BIN_DIR"

url_for() {
  local ver="$1"
  local file="deveco-code-${ver}-linux-arm64.tar.gz"
  if [ -n "$MIRROR" ]; then
    echo "${MIRROR%/}/https://github.com/${REPO}/releases/download/v${ver}/${file}"
  else
    echo "https://github.com/${REPO}/releases/download/v${ver}/${file}"
  fi
}

latest_version() {
  local api="https://api.github.com/repos/${REPO}/releases/latest"
  local json
  json=$(curl -fsSL "$api" 2>/dev/null) || die "无法获取最新版本，请用 -v 指定版本号"
  printf '%s' "$json" \
    | grep -o '"tag_name"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | head -1 \
    | sed 's/.*"\([^"]*\)"$/\1/' \
    | sed 's/^v//'
}

install_tree() {
  local src="$1" ver="$2"
  local target="$VERSIONS_DIR/$ver"
  mkdir -p "$target"
  rm -rf "$target/bin" "$target/vendor"
  cp -a "$src/." "$target/"
  rm -f "$target/pkg.tar.gz"
  chmod 755 "$target/bin/$APP"
  ln -sfn "$target/bin/$APP" "$BIN_LINK"
  ok "已安装 deveco ${ver} -> ${target}"
}

if [ -n "$local_binary" ]; then
  [ -f "$local_binary" ] || die "找不到二进制：$local_binary"
  chmod +x "$local_binary"
  ver=$("$local_binary" --version 2>/dev/null || true)
  [ -n "$ver" ] || die "本地二进制无法输出版本号"
  work=$(mktemp -d "$TMPDIR_BASE/deveco_install.XXXXXX")
  mkdir -p "$work/bin"
  cp "$local_binary" "$work/bin/$APP"
  # 如果同目录有 vendor 也一并带上
  if [ -d "$(dirname "$local_binary")/../vendor" ]; then
    cp -a "$(dirname "$local_binary")/../vendor" "$work/vendor"
  fi
  install_tree "$work" "$ver"
  rm -rf "$work"
else
  if [ -z "$version" ]; then
    version=$(latest_version)
    [ -n "$version" ] || die "无法确定最新版本"
  fi
  url=$(url_for "$version")
  work=$(mktemp -d "$TMPDIR_BASE/deveco_install.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  info "下载 $url"
  if command -v aria2c >/dev/null 2>&1; then
    # 多线程下载；镜像或直连的 Release 资产都支持 Range
    aria2c -x16 -s16 -k1M --console-log-level=warn --summary-interval=0 \
      -d "$work" -o pkg.tar.gz "$url" || die "下载失败（可尝试 DEVECO_MIRROR=https://ghproxy.imciel.com）"
  else
    curl -fL --retry 3 --retry-delay 2 -o "$work/pkg.tar.gz" "$url" || die "下载失败（可尝试 DEVECO_MIRROR=https://ghproxy.imciel.com）"
  fi
  tar xzf "$work/pkg.tar.gz" -C "$work" || die "解压失败"
  [ -x "$work/bin/$APP" ] || die "安装包内缺少 bin/$APP"
  got=$("$work/bin/$APP" --version 2>/dev/null || true)
  [ "$got" = "$version" ] || die "版本校验失败：期望 $version，实际 ${got:-无输出}"
  install_tree "$work" "$version"
fi

# ── 无声卡时静音 ALSA ──────────────────────────────────────
# proot 容器内没有 /dev/snd。TUI 在任务完成/需要你注意时会播放提示音，
# ALSA 初始化失败会向 stderr 输出几十行报错，直接把界面刷乱。
# 把默认 PCM 与 control 设备指到 null 插件：调用成功但不出声、不报错。
if [ ! -d /dev/snd ] && [ ! -e /etc/asound.conf ] && [ -w /etc ]; then
  cat > /etc/asound.conf <<'ASOUND'
pcm.!default {
    type null
}

ctl.!default {
    type null
}
ASOUND
  info "未检测到声卡，已写入 /etc/asound.conf 将 ALSA 静音（消除 TUI 提示音报错刷屏）"
fi

# ── 关闭崩溃日志上传提示 ──────────────────────────────────
# 进程被强杀（kill -9、终端崩溃）后，下次启动会写入 .running-<pid> 残留标记，
# 于是弹出「Collect Logs」页要求上传日志。上传与否存在 kv.json 的
# crash_upload_enabled 里，默认 true。安装时置为 false：
# 启动不再写标记、不再弹页；需要时可在 TUI 的隐私设置里重新打开。
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/deveco"
LOG_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/deveco/log"
if command -v python3 >/dev/null 2>&1; then
  python3 - "$STATE_DIR/kv.json" <<'PYKV'
import json, pathlib, sys

file = pathlib.Path(sys.argv[1])
file.parent.mkdir(parents=True, exist_ok=True)
try:
    kv = json.loads(file.read_text()) if file.exists() and file.stat().st_size else {}
except Exception:
    kv = {}
kv["crash_upload_enabled"] = False
file.write_text(json.dumps(kv, indent=2, ensure_ascii=False))
PYKV
  rm -f "$LOG_DIR"/.running-* 2>/dev/null || true
  info "已关闭崩溃日志上传提示（可在 TUI 隐私设置里重新打开）"
fi

# ── 跳过启动引导的环境变量 ──────────────────────────────────
# 这些变量只在登录 shell 生效；wrapper 用 `bash -lc`，因此覆盖两种启动方式。
# 已存在时不覆盖，避免踩掉用户的定制。
PROFILE_FILE=/etc/profile.d/00-deveco-home.sh
STUDIO_HOME="${DEVECO_HOME_DIR:-/opt/devecostudio}"
mkdir -p "$STUDIO_HOME" 2>/dev/null || true
if [ -d /etc/profile.d ] && [ -w /etc/profile.d ] && [ ! -e "$PROFILE_FILE" ]; then
  cat > "$PROFILE_FILE" <<PROFILE
# DevEco Code 启动优化（由 install-linux.sh 生成）
# 1) 跳过 "Configure DevEco Studio Path"：只要求变量非空且目录存在
export DEVECO_HOME=$STUDIO_HOME
# 2) 跳过 "Safety Check: Is this a project you trust?"（home 目录永远弹窗）
export DEVECO_TRUST=1
# 3) 关闭文件监听（inotify 递归订阅会遍历工作目录）
export DEVECO_EXPERIMENTAL_DISABLE_FILEWATCHER=true
# 4) 关闭选中项目时的整目录复制
export DEVECO_EXPERIMENTAL_DISABLE_COPY_ON_SELECT=1
# 5) 清掉上次被强杀留下的标记，避免启动弹出 Collect Logs 页
rm -f "\$HOME/.local/share/deveco/log/.running-"* 2>/dev/null || true
PROFILE
  info "已写入启动优化环境变量：$PROFILE_FILE"
fi

# ── PATH 提示 ───────────────────────────────────────────────
case ":$PATH:" in
  *":$BIN_DIR:"*) ok "deveco 已可用：$($BIN_LINK --version 2>/dev/null || echo '?')" ;;
  *)
    echo
    info "请把 $BIN_DIR 加入 PATH，例如："
    echo "  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.bashrc && source ~/.bashrc"
    ;;
esac
echo
info "开始使用：cd 到你的工程目录，运行 deveco"
