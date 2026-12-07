# Git worktree 管理
# 规范：所有 worktree 统一放在 $WORKTREE_ROOT/<repo>/<name>（默认 ~/worktrees），
# 并为每个有 worktree 的仓库维护 $WORKTREE_ROOT/<repo>.code-workspace（VS Code 多根
# workspace，方便 Remote-SSH 打开）。folders 由 git worktree list 自动生成，勿手改；
# settings 段会在重生成时原样保留（如 foam.files.ignore 等工作区级设置写在这里）。
#
# 用法：
#   wt add <name>   在当前仓库建分支 <name> 的 worktree（分支已存在则复用），重生成 workspace
#   wt rm  <name>   删除该 worktree（分支和 workspace 文件保留），重生成 workspace
#   wt ls           列出当前仓库的所有 worktree，并重生成 workspace
#
# 各仓库 .git/hooks/post-checkout 在任何 git worktree add 之后调用 _wt_gen_workspace，
# 所以不经 wt 建的 worktree 也会进 workspace。
# 新仓库第一次建 worktree 时，把 ~/.config/zsh-custom/git-hooks/post-checkout 复制进该仓库的 .git/hooks/。
#
# 每个 worktree 自己安装依赖（node_modules 等），可复用 npm 下载缓存；不要把依赖目录链接到主仓库：
# npm ci 会顺着链接清空目标。Claude Code 的 isolation: "worktree" 默认放 .claude/worktrees/，与本规范不符，用 wt。

: ${WORKTREE_ROOT:="$HOME/worktrees"}

# 从当前所在的 git 仓库（主 worktree 或任一 worktree 内）定位主 worktree 的绝对路径
_wt_main() {
  local common
  common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 1
  print -r -- "${common:h}"
}

# 依据 git worktree list 重新生成某仓库的 .code-workspace
_wt_gen_workspace() {
  local main=$1
  local repo=${main:t}
  local ws="$WORKTREE_ROOT/$repo.code-workspace"
  local -a paths
  local line
  mkdir -p "$WORKTREE_ROOT"
  # 保留已有 workspace 的 settings，避免重生成时把手工配置清空
  local settings='{}'
  [[ -f $ws ]] && settings=$(jq -c '.settings // {}' "$ws" 2>/dev/null) || true
  [[ -z $settings ]] && settings='{}'
  while IFS= read -r line; do
    paths+=("${line#worktree }")
  done < <(git -C "$main" worktree list --porcelain | grep '^worktree ')
  {
    print -- '{'
    print -- '  "folders": ['
    local i
    for i in {1..$#paths}; do
      local comma=','
      [[ $i -eq $#paths ]] && comma=''
      print -- "    { \"path\": \"${paths[$i]}\" }$comma"
    done
    print -- '  ],'
    print -- "  \"settings\": $settings"
    print -- '}'
  } > "$ws"
  print -- "workspace: $ws"
}

wt() {
  local cmd=$1
  shift 2>/dev/null
  case $cmd in
    add)
      local name=$1
      [[ -z $name ]] && { print -u2 "用法: wt add <name>"; return 1; }
      local main; main=$(_wt_main) || { print -u2 "不在 git 仓库内"; return 1; }
      local dir="$WORKTREE_ROOT/${main:t}/$name"
      if git -C "$main" show-ref --verify --quiet "refs/heads/$name"; then
        git -C "$main" worktree add "$dir" "$name" || return 1
      else
        # 新分支从远端默认分支拉（先 fetch），不从可能落后的本地分支拉；没有 origin 时用当前 HEAD
        local base=HEAD
        if git -C "$main" remote get-url origin >/dev/null 2>&1 && git -C "$main" fetch -q origin; then
          base=$(git -C "$main" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || print origin/main)
        fi
        git -C "$main" worktree add "$dir" -b "$name" "$base" || return 1
      fi
      _wt_gen_workspace "$main"
      print -- "已创建: $dir"
      ;;
    rm|remove)
      local name=$1
      [[ -z $name ]] && { print -u2 "用法: wt rm <name>"; return 1; }
      local main; main=$(_wt_main) || { print -u2 "不在 git 仓库内"; return 1; }
      local worktree_dir="$WORKTREE_ROOT/${main:t}"
      local dir="$worktree_dir/$name"
      git -C "$main" worktree remove "$dir" || return 1
      _wt_gen_workspace "$main" || return 1
      # 只清理已经为空的 worktree 容器目录。不要清理 WORKTREE_ROOT；同级的
      # <repo>.code-workspace 即使没有剩余的附加 worktree 也必须保留。
      rmdir "$worktree_dir" 2>/dev/null || true
      print -- "已删除: $dir（分支 $name 保留，如需删除: git -C \"$main\" branch -d $name）"
      ;;
    ls|list)
      local main; main=$(_wt_main) || { print -u2 "不在 git 仓库内"; return 1; }
      git -C "$main" worktree list
      # 用 git worktree remove 等绕过 wt rm 删掉的，在这里从 workspace 里清掉
      _wt_gen_workspace "$main" >/dev/null
      ;;
    *)
      print -- "用法: wt add <name> | wt rm <name> | wt ls"
      ;;
  esac
}
