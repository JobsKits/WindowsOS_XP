# WindowsOS 下载、分拆与合并工具

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、功能与目录](#jobs-toc-heading-2)
- [二、格式、保护与旧模式](#jobs-toc-heading-3)
- [三、验证与日志](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：25（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

最低支持系统：目标 [**Windows**](https://www.microsoft.com/windows) 10 x64，最低 build 与完整兼容性仍待验证；需要 Windows PowerShell 5.1 或更新版本。镜像仓库名称中的 XP、2003、7、8.1 不代表工具能在对应旧系统运行。返回[仓库总览](../README.md)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、功能与目录 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 入口 | 当前能力 |
| --- | --- |
| [【WindowsOS】⏬下载Release.cmd](<./【WindowsOS】⏬下载Release.cmd>) · [说明](<./【WindowsOS】⏬下载当前仓库Release.cmd/README.md>) | 转交功能包中的 CMD／PowerShell 实施脚本，选择本仓 Release 与附件，下载到仓库根 `Releases/<编码标签>/`；版本根的 `【WindowsOS】⏬下载当前仓库Release.cmd` 同样转交本功能包。 |
| [【WindowsOS】源文件压缩分卷.cmd](<./【WindowsOS】源文件压缩分卷.cmd>) · [说明](<./【WindowsOS】源文件压缩分卷/README.md>) | 单文件或本层目录选择；50 / 100 / 1900 MiB、自定义或 `-LimitMiB` 上限；默认原始二进制 `.chunks` 分卷。 |
| [【WindowsOS】子卷合并.cmd](<./【WindowsOS】子卷合并.cmd>) · [说明](<./【WindowsOS】子卷合并/README.md>) | 本层及一级子目录按组选择，检查完整连续卷号，数字排序无覆盖还原。 |
| [Common](./Common/README.md) | 路径 / 交互 / 日志、流式分卷内核和 fzf 工作流。复制本包时必须保留目录相邻关系。 |

平台外层的三个 `.cmd` 快捷入口从自身位置按相对路径转发到对应功能包，保留参数与退出码；真正 CMD／PowerShell 脚本及专属 README 留在功能包内，不复制实施逻辑。完整移动仓库仍可运行，版本根下载快捷入口也继续保留。下载入口与分卷工具独立，不加载 Common；普通模式确认后自动补装或更新 Git，交互选择需 fzf，`-Help` / `-List` 用法及下载确认见[下载说明](<./【WindowsOS】⏬下载当前仓库Release.cmd/README.md>)。以下 `YES` 写入确认、`-Path`、`-LimitMiB`、`-Check` 和旧清单模式均属于分卷 / 合并工具。

双击本目录的平台前缀快捷入口，或从本目录运行以下命令；仍可进入功能包直接运行同名 `.cmd` 或 `.ps1`：

```powershell
& '.\【WindowsOS】源文件压缩分卷.cmd' `
    -Path 'D:\镜像\大文件.iso' `
    -LimitMiB 100
& '.\【WindowsOS】子卷合并.cmd' `
    -Path 'D:\镜像\大文件.iso.chunks'
& '.\【WindowsOS】⏬下载Release.cmd' -List
```

正常运行先显示自述并回车，默认用 [**fzf**](https://github.com/junegunn/fzf) 选择上限，文件与分卷组用 Enter 勾选，Space 确认，Ctrl+A 全选，Ctrl+D 清空。拆分目录选择可用 `←` 返回上限。Ctrl+C、Esc、空选或 EOF 停止。旧清单模式仍须输入全大写 `YES`。依赖仅检查，不自动安装。`.cmd` 仅为本次 PowerShell 进程设置执行策略，不持久改变系统策略。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、格式、保护与旧模式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

原始卷名称为 `完整原文件名@序号of总数`，支持补零和名称内的 `@`，与 [MacOS 工具](../MacOS/README.md) 互通。Windows 分卷目录为 `完整文件名.chunks`；macOS 使用去扩展名的目录，但卷内容与名称格式相同。直接输入分卷目录时在父目录还原；输入父目录选择子组时在所输入目录还原。下载已选多卷 ISO 全部校验后进入合并选择，并在本次 Release 目录内输出。

固定 1 MiB 缓冲区，输入只读共享锁及大小 / SHA-256 / 源状态检查后无覆盖发布。Windows 始终保留源文件和分卷；失败保留候选并显示位置。复制一致性校验不能替代可信原始镜像摘要。

`-LegacyManifest` 保留 `JobsSplit-1` 清单与可选 gzip 压缩流程，两端 Windows 入口均需显式使用它；不能与 `-Path` / `-LimitMiB` 混传，也不能与 macOS 原始卷合并混用。只读依赖检查可使用 `-Check`，不会执行业务。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、验证与日志 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

macOS + PowerShell 7 隔离内核已通过 264192 字节随机二进制文件、中文 `@` 文件名、11 卷的双向格式互通（两端重建 SHA-256 相同）。PowerShell 源码采用 UTF-8 BOM，CMD 保留 CRLF。已有原始卷 / 清单流程的隔离回归、源码复核及 PowerShell 7 语法检查通过；外层快捷入口仅完成相对目标、参数尾调用与 CRLF 静态核对；本轮 PowerShell 7 隔离夹具已核对多选计划、补零卷号、原位合并、历史回执与下载后转交。Windows PowerShell 5.1、真实 CMD 双击、fzf 和目标文件系统仍需 Windows 实机验收。日志在确认自述后显示实际临时路径，原始卷无需安装额外压缩软件。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
