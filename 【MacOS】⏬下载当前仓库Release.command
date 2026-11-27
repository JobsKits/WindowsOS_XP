#!/bin/zsh
# shell: zsh
# 快捷入口：以自身目录为基准，通过相对路径转交功能包。
SHORTCUT_SOURCE="${(%):-%x}"
TARGET_SCRIPT="./MacOS/【MacOS】⏬下载当前仓库Release.command/【MacOS】⏬下载当前仓库Release.command"
# 定位并校验本仓的功能包，保留调用方工作目录与参数。
launch_download_entry() {
  setopt NO_NOMATCH
  local shortcut_directory="${SHORTCUT_SOURCE:A:h}"
  local platform_directory="$shortcut_directory/MacOS"
  local target_script="$shortcut_directory/${TARGET_SCRIPT#./}"
  local target_directory="${target_script:h}"
  if [[ ! -d "$platform_directory" || -L "$platform_directory" || ! -d "$target_directory" ||
        -L "$target_directory" || ! -f "$target_script" || -L "$target_script" ]]; then
    print -u2 -r -- "✖ 找不到有效的下载脚本：$target_script；请保留本仓完整目录结构。"
    return 1
  fi
  exec /bin/zsh "$target_script" "$@"
}
# 只转交本平台入口，由实施脚本统一确认。
main() {
  launch_download_entry "$@" # 保留调用者工作目录、参数与真实退出码。
}
main "$@"
