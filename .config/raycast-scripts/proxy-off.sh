#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Proxy Off
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🔴
# @raycast.packageName Proxy
# @raycast.description 关闭 Clash Verge 系统代理与 TUN 模式，并退出 Tailscale

source "$(dirname "$0")/_proxy-lib.sh"

# 防误触：弹窗确认，默认按钮是「取消」，回车或 Esc 都不会执行
if ! osascript >/dev/null 2>&1 <<'APPLESCRIPT'
tell application "System Events"
  activate
  display dialog "关闭 Clash Verge 的系统代理和 TUN，并退出 Tailscale？" with title "Proxy Off" buttons {"取消", "关闭代理"} default button "取消" cancel button "取消" with icon caution
end tell
APPLESCRIPT
then
  echo "已取消"
  exit 0
fi

msgs=()
fail=0

if verge_running; then
  out=$(set_verge_switch enable_tun_mode "$KEYCODE_TUN" false "TUN") || fail=1; msgs+=("$out")
  out=$(set_verge_switch enable_system_proxy "$KEYCODE_SYSTEM_PROXY" false "系统代理") || fail=1; msgs+=("$out")
else
  msgs+=("Clash Verge：未在运行")
fi

out=$(quit_tailscale) || fail=1; msgs+=("$out")

out=$(printf '%s；' "${msgs[@]}"); echo "${out%；}"
exit $fail
