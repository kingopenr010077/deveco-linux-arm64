#!/data/data/com.termux/files/usr/bin/bash
# 在 Termux 里安装 deveco 命令：
# 输入 deveco 即自动进入 proot 容器（默认 ubuntu）并运行 DevEco Code，
# 参数原样透传，工作目录保持为当前目录。
#
# 用法（在 Termux 原生环境，不要进容器后执行）：
#   bash termux-deveco.sh
#   DEVECO_DISTRO=debian bash termux-deveco.sh
#
# 卸载：
#   rm "${PREFIX:-/data/data/com.termux/files/usr}/bin/deveco"

set -euo pipefail

PREFIX_DIR="${PREFIX:-/data/data/com.termux/files/usr}"
TARGET="$PREFIX_DIR/bin/deveco"

if [ ! -d "$PREFIX_DIR/bin" ]; then
  echo "错误：找不到 $PREFIX_DIR/bin，请在 Termux 原生环境执行本脚本" >&2
  exit 1
fi

if [ -e "$TARGET" ]; then
  backup="$TARGET.bak.$(date +%s)"
  mv "$TARGET" "$backup"
  echo "已备份原有 $TARGET -> $backup"
fi

cat > "$TARGET" <<'WRAPPER'
#!/data/data/com.termux/files/usr/bin/bash
# 在 Termux 里直接启动 proot 容器中的 DevEco Code
#
#   deveco                # 进入 TUI
#   deveco run "问题"      # 单次问答
#   deveco upgrade        # 升级到最新版
#   deveco --version
#
# 工作目录保持为当前 Termux 目录，参数原样透传。
# 可用 DEVECO_DISTRO 覆盖发行版名（默认 ubuntu）。

set -euo pipefail

DISTRO="${DEVECO_DISTRO:-ubuntu}"

if ! command -v proot-distro >/dev/null 2>&1; then
  echo "错误：未找到 proot-distro，请先在 Termux 执行 pkg install proot-distro" >&2
  exit 1
fi

# --shared-tmp 让容器与 Termux 共用 /tmp（deveco 的临时文件与登录回调会用到）。
# 内层用登录 shell，保证 /root/.bashrc 里的 PATH 等环境生效；
# 再尝试切到 Termux 的当前目录，失败则留在容器默认目录，不影响启动。
exec proot-distro login "$DISTRO" --shared-tmp -- /bin/bash -lc '
  cd "$1" 2>/dev/null || true
  shift
  if [ ! -x /root/.local/bin/deveco ]; then
    echo "错误：容器内未安装 DevEco Code（缺少 /root/.local/bin/deveco）" >&2
    echo "安装说明：https://github.com/kingopenr010077/deveco-linux-arm64" >&2
    exit 127
  fi
  exec /root/.local/bin/deveco "$@"
' bash "$PWD" "$@"
WRAPPER

chmod 755 "$TARGET"
echo "已安装：$TARGET"
echo
echo "现在在 Termux 任意目录直接运行："
echo "  deveco"
echo
echo "指定其他发行版：DEVECO_DISTRO=debian deveco"
