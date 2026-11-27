#!/bin/zsh
# 脚本自述：
# - 快捷入口：相对路径转交同平台功能包，保留参数与退出码。
# - 运行提示：整仓移动后仍可使用；由实施脚本展示自述并确认。
# shell: zsh

SHORTCUT_SOURCE="${(%):-%x}"
TARGET_SCRIPT="./【MacOS】⏬下载当前仓库Release.command/【MacOS】⏬下载当前仓库Release.command"

# 先以快捷入口为基准定位，再使用相对路径访问功能包。
launch_companion() {
  setopt NO_NOMATCH
  local shortcut_directory="${SHORTCUT_SOURCE:A:h}"
  local target_script="$shortcut_directory/${TARGET_SCRIPT#./}"
  local target_directory="${target_script:h}"
  if [[ ! -d "$target_directory" || -L "$target_directory" || ! -f "$target_script" || -L "$target_script" ]]; then
    print -u2 -r -- "✖ 找不到有效的配套脚本：$target_script；请保留本仓完整目录结构。"
    return 1
  fi
  exec /bin/zsh "$target_script" "$@"
}

# 快捷入口只转交实施脚本，不重复业务和确认。
main() {
  launch_companion "$@" # 原工作目录、参数与退出码随进程转交。
}

main "$@"
