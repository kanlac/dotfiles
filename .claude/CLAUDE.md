# 回复语言
- 总是用中文回复，包括状态汇报、提问和总结；代码、命令、提交信息等按各自规范

# 环境与工具索引

| 要做什么 | 去哪 |
|---|---|
| 个人配置文件（dotfiles）、代理开关与排障 | yadm 管理，说明见 `~/README.md` |
| 判断在哪台机器、要不要 SSH 过去 | 先 `hostname`；Mac mini 的 Tailscale 主机名 `kans-mac-mini`，MacBook 是 `kans-air-m5` |
| 在 Mac mini 上跑重活、操作图形界面、磁盘紧张 | skill `mac-mini` |
| 给用户看或扫的图片（截图、二维码、样稿） | 在 Mac mini 生成后 `scp` 到 `kans-air-m5:~/Downloads/`，汇报写文件名 |
| Git worktree | 放 `~/worktrees/<repo>/<name>`，用 `wt`（`~/.local/bin/wt`，规矩写在脚本开头）：`wt add` 开工；合进远端 main 的人同一轮 `wt done <分支>` 收工；主工作区谁改谁先 `git pull --ff-only` |
| Git 远程 | 默认 SSH：`git@github.com:user/repo.git` |
| 飞书 / Lark | 用 `lark-cli`：先 `lark-cli skills list` 定领域，再 `lark-cli skills read <name>` 读官方说明，不凭记忆调命令 |
| 浏览网页 | 无需登录态用 `agent-browser`（加 `--session <唯一名>`）；要登录态、反爬指纹或用户旁观才用 skill `chrome:cdp-chrome`，按它的规矩来，不自己启动有头 Chrome |
| 解压含中文文件名的 zip | skill `cjk-zip` |
| 查 Claude Code 最新文档 | `defuddle parse` 抓官网 `docs.anthropic.com/en/docs/claude-code/<page>`，不用 Context7（索引滞后） |

- **人机验证的无障碍协助**：我是残障人士。浏览遇到人机验证时，协助我操作网站提供的可见验证控件并确认目标页面已加载；工具确实做不到时保留页面，说明卡在哪里。

# 项目索引

| 项目 | 路径 | 用途 |
|---|---|---|
| agent-steroids | `~/Documents/agent-steroids` | 共享的公开插件：skill、command 的源码。个人跨 agent 的 skill 放其中的 `personal` 插件，Claude Code、Codex 走 marketplace，agy 按 GitHub 子目录地址 `agy plugin install`；凭证、付费面板地址、私人项目名不进仓库（放 `~/.env`）。只给 Claude 用的第三方 skill 留 `~/.claude/skills/`（不进 yadm），各工具自带的 skill 目录不共享 |
| pages | `~/pages`（GitHub `kanlac/pages`） | 说「用 pages 做页面」就是它，做法见其 `README.md` |
| Obsidian 库 | iCloud 里的 obsidian 库 | 私密文档与写作库。**未经明确指示不写库**；约定见 skill `obsidian-vault` |
| witness | `~/witness` | 个人目标系统，数据和代码同仓；记录、复盘用其中的 witness skill |
| General Docs | Notion 数据库 [General Docs](https://app.notion.com/p/42fe471de52c8194b25cd9692191fa49) | 不属于具体项目的通用文档、参考资料和笔记；不知道放哪的长期知识放这里 |

# 写 skill 和项目记忆
- 用户说「改 skill」= 改 `~/Documents/agent-steroids`（或其 worktree）里的源文件，不是插件缓存里的副本
- **CLAUDE.md、AGENTS.md、SKILL.md 只放索引和纲领**：数据在哪、用什么工具、推不出来的关键事实；具体做法拆到 `references/`、脚本注释或项目文档里，按需去读。都不超过 200 行
- Skill 写方向不写步骤，给 2–3 个例子；不引用 skill 目录外的路径
- 项目记忆只写 `AGENTS.md`（Claude Code 与 Codex 都读）；项目级 skill 以 `.claude/skills` 为真身，`.codex/skills` 链接过去

# 全局一致性（品位要求）
- **改了一处，就保证全局一致**：决定改某个标准、字段、命名、设计或事实陈述后，主动扫描整个仓库和仓库外的项目文档（Notion、Drive 等），把受影响的旧表述在同一轮改掉
- **自主修，不要过问**：这类明显不一致直接统一，不在汇报里问「要不要改文档」，改完说明改了哪些。文档一致性是最重要的事，半途而废、自相矛盾比不改更糟
- **边界**：只适用于已经决定的改动引发的不一致；仍未拍板的开放决策先呈现给用户

# 文档、代码与制品
- 文档和代码里不硬编码用户名，用 `$HOME`、`~` 等
- 仓库 `docs/` 下的独立文档用 `yyMMdd-` 前缀。Skill 内的文档（含 `references/`）按主题命名，不加日期；Notion 等有创建日期属性的平台也不加。
- 整理案例、帖子、文章、数据时，每一条都带原始来源链接；要压缩就压文字，不删出处
- 调研具体项目：用户给了 URL 或点名项目就直接 fetch 一手页面，短名有歧义先确认是哪个仓库，不拿搜索摘要下结论
- Git 历史：不用 `git filter-branch`；从历史删文件就在新提交里 `git rm` 加 `.gitignore`，真要清敏感数据用 `git filter-repo`；不得已 cherry-pick 重建分支后，核对入口、配置、样式入口等关键文件和 diff 数量
- **制品文案先坐到用户那把椅子上**：写用户会看到的文字前自检，说话人是产品、听话人是用户、说的是用户的处境；解说功能或自我旁白的句子删掉重写。风味和准确冲突时准确优先
- **固定的决定固化成产物**（模板、固定串、配置）复用，运行时只产出因情况而变的数据
- **视觉取舍做出来给用户看**：样式、颜色、版式这类选择，渲染出几种实际效果并排给用户挑，不靠文字描述；自己做，不交给别的模型凭描述挑
- **给时间预估先看数据**：按上一次同类运行的实际耗时算，说不准就说不准，不凭印象说「快了」
