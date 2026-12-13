# spine-ai-sandbox

把你自己的一份 **Spine** 副本，隔离成「AI / 自动化专用」，跟你天天用的那份**互不干扰**。

> **本仓库不含任何 Esoteric Software 的二进制、也不含任何授权数据。**
> 它只是一个"搬运 + 隔离"的脚本：从你自己机器上已经有的那份 Spine 复制文件、从你自己的注册表导出授权。
> 你需要自行合法获得 Spine。

**作者：elyoncat · DeepSeek**

---

## 它解决什么问题

Spine 启动器把**运行数据和许可证**放在用户级公共位置，而不是安装目录里：

| 东西 | 位置 |
|---|---|
| 运行数据（版本指针、编辑器构建、prefs、日志、最近文件） | `%USERPROFILE%\Spine` |
| 许可证 / 偏好 | 注册表 `HKCU\Software\JavaSoft\Prefs\com\esotericsoftware\spine\editor*` |

所以**两份拷贝天然共用同一份状态**：谁改了 `version.txt` 或激活一次，另一边立刻跟着变 —— 表现为"用着用着就不能用了"。

本脚本用两个 JVM 参数把这套状态钉死在隔离目录里：

```
_JAVA_OPTIONS = -Duser.home=<隔离目录>\home  -Djava.util.prefs.userRoot=<隔离目录>\javaprefs
```

- `user.home` → 数据目录变成 `<隔离目录>\home\Spine`
- `java.util.prefs.userRoot` → 许可证变成 `<隔离目录>\javaprefs\...\prefs.xml`，**不再读写注册表**

> ⚠️ 必须用 `_JAVA_OPTIONS`，不能用 `JAVA_TOOL_OPTIONS`。
> Spine 的启动器是 Launch4j 式内嵌 JVM，只有 `_JAVA_OPTIONS` 会被 JVM 自己解析。

---

## 三个坑（发之前必须知道，用之前更必须知道）

**1）千万别在隔离副本里跑 `绿化.bat` / `install.bat` / `spine.reg`**
它们执行的是全局动作：
```
reg import spine.reg                     → 写公共注册表
xcopy Spine %USERPROFILE%\Spine /e /y    → 写公共数据目录
```
一旦跑，**你自己那份也会被覆盖**，"隔离"瞬间打穿。激活请只在**你自己那份**上做一次，然后跑本脚本把授权**导出**到隔离区。

**2）授权不能打包**
脚本不携带任何许可文件。它做的是：读**你本机**注册表里**你自己**已有的授权字段 → 写成隔离区的 `prefs.xml`。
换机器、换 Windows 用户，都要重新跑一次（因为授权在你自己的用户配置里）。

**3）多版本并存 ≠ 需要第二份拷贝**
Spine 启动器本来就按 `updates\<版本>` 放多个编辑器构建、由 `version.txt` 选一个启动。
只是想同时用 3.8.75 和 2.1.27，把对应构建丢进 `updates\` 再切版本即可，不需要复制整个软件。
第二份拷贝的**唯一价值**是「和人的那份物理隔离」，给自动化/AI 用。

---

## 快速开始（Windows）

前置：你本机已有一份**已激活**的 Spine（比如 `D:\Spine`）。

```powershell
:: 0) 先干看一遍：会复制什么、用哪个版本、从哪找编辑器构建（不动任何文件）
powershell -ExecutionPolicy Bypass -File install-isolated.ps1 -Source "D:\Spine" -DryRun
```

```bat
:: 1) 一键建立隔离副本（默认放到 %USERPROFILE%\SpineAISandbox）
setup.cmd "D:\Spine"

:: 或者指定目标目录
setup.cmd "D:\Spine" "D:\SpineAISandbox"
```

之后：

```bat
:: 给 AI / 脚本用（命令行导入导出、批量处理）
D:\SpineAISandbox\spine-sandbox-cli.cmd -i in.spine -o out_dir -e export_template.json

:: 你自己要开界面看，也可以用它（同样隔离）
D:\SpineAISandbox\spine-sandbox.cmd
```

校验「隔离副本有没有碰我自己的 Spine」：

```powershell
powershell -ExecutionPolicy Bypass -File check-isolation.ps1          # 建基线
powershell -ExecutionPolicy Bypass -File check-isolation.ps1 -Verify  # 比对
```

输出 `OK: ... 没有任何改动` 才算干净。

---

## 产物结构（隔离目录）

```
<隔离目录>\
├── Spine.exe / Spine.com / launcher\ / scripts\ / runtimes\   ← 从你那份复制来的运行文件
├── Spine\updates\<版本>                                        ← 编辑器构建
├── home\Spine\                                                ← 隔离后的「用户数据」（版本指针、日志、缓存）
├── javaprefs\...\prefs.xml                                    ← 隔离后的「许可证/偏好」
├── spine-sandbox.cmd                                          ← GUI 启动器
├── spine-sandbox-cli.cmd                                      ← CLI 启动器（给 AI 用）
└── _baseline_userdir.json                                     ← 你那份的快照基线
```

启动器里用 `%~dp0`，所以**整个隔离目录可以整体搬走/改名**，脚本不用改。

---

## 已知限制

- 只测过 **Windows**（Spine 3.8.75）。macOS 上 Spine 的数据目录和 pref 机制不同，`_JAVA_OPTIONS` 的等价写法需要另测，本仓库未覆盖。
- 只测过**单机单用户、同一 Windows 账户**下的隔离（即"同一台机器、同一个用户，两份副本不打架"）。跨用户/跨机器不适用。
- **脚本不假设你的安装路径**，也**不假设只有绿色包一种布局**：
  - 版本号依次探测：`-Version` → `<安装>\Spine\version.txt` → `%USERPROFILE%\Spine\version.txt` → 注册表
  - 编辑器构建依次探测：`<安装>\Spine\updates` → `%USERPROFILE%\Spine\updates`；都不对就用 `-BuildPath` 指定
  - 你的 Spine 数据目录不在 `%USERPROFILE%\Spine` 时，校验脚本用 `-UserDir` 指定（否则会拒绝建基线，避免假 OK）
- 不处理 `examples` 里的素材授权；`-SkipExamples` 可跳过复制示例。

---

## 免责声明

- 本项目是**中立的本地隔离工具**，不提供、不下载、不破解 Spine。
- 使用前请确认你对所复制的 Spine 副本拥有合法授权，并遵守 Esoteric Software 的许可协议。
- 本仓库不含任何授权数据；`.gitignore` 已排除运行期产生的 `javaprefs/`、`home/`、`_baseline_userdir.json`。

## License

MIT（脚本部分）。Spine 本身是 Esoteric Software LLC 的商业软件，不在本仓库授权范围内。
