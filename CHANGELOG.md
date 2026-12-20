# 变更日志

本文件遵循 Keep a Changelog 格式记录仓库主要变更。

## [Unreleased]

### 新增

- 迁移仓库至 `TashanGKD/QuillForge-Echo`，保留完整上游提交历史并设置 `upstream` 指向 `TongJX614/QuillForge-Echo`。
- 新增根目录 `.github/workflows/ci.yml`（包含 `governance`、`python-tests`、`harness-js`、`echo-workspace`、`integration-smoke` 五个任务）以及 PR/Issue 模板。
- 新增根目录治理文件：`LICENSE`（MIT）、`NOTICE.md`（代码 MIT / 内容 CC BY-NC-SA 4.0）、`CONTRIBUTING.md`、`SECURITY.md` 与 `CHANGELOG.md`。
- 新增根目录工程配置：`.editorconfig`、`.gitattributes`、`pyproject.toml`（ruff 与 pytest 配置）、`.pre-commit-config.yaml`、`Makefile` 以及 `engine/requirements-dev.txt`。
- 新增全仓架构与边界门禁脚本 `scripts/check_architecture.py`（检查引擎内部约束、引擎与 ECHO 双向隔离、`scripts/*.sh` LF 换行、环境变量模板脱敏与 Git 跟踪文件安全）。
- 新增跨平台全量测试入口 `scripts/test-all.mjs`。

### 修复

- 修复 `scripts/test-all.sh` 中 `| tail` 与 `| grep` 管道吞掉非零退出码的问题，确保测试失败时正确返回非零并输出 `TEST_ALL=FAIL`。
- 修复 `scripts/integration-smoke.mjs` 在 Windows 上的跨平台兼容性（移除对外部 `grep` 的依赖，兼容 `.venv/Scripts/python.exe`，使用 `path.delimiter` 拼接 `PYTHONPATH`，并在结束后清理 `var-smoke`）。
- 修复 `scripts/_common.sh` 与 `scripts/fusion.sh` 在 Windows Git Bash / MSYS 下的 Python 路径探测与 `PYTHONPATH` 分隔符兼容问题。
- 固定 `engine/requirements.txt` 中的 `openai>=2.45.0,<3.0.0`（避免安装切换到 `httpx2` 的 `openai 3.x` 导致 `httpx.Timeout` 兼容性错误），并在 `engine/requirements-dev.txt` 中固定 `pytest>=8.0.0,<9.0.0`。
- 修复两处 `ruff` `F821` 未定义名称问题：`engine/quillforge/src/quillforge/core.py` 补充 `TYPE_CHECKING` 导入，`engine/quillforge/src/quillforge/observer.py` 的 `MetricsObserver` 记录并使用 `self._current_name`。

### 变更

- 更新 `engine/pyproject.toml` 声明 `live` pytest 标记，消除未注册标记警告。
- 扩展根目录 `.gitignore`，覆盖覆盖率产物、IDE 目录、`.run/` 与 `dist-server/`，同时保留内置示例剧本例外规则。
- 同步更新 `README.md`、`AGENTS.md`、`docs/README.md` 与 `scripts/README.md` 中的工程门禁与维护文档入口。

## [0.1.0] - 2026-11-16

### 基线

- 上游 `TongJX614/QuillForge-Echo`（提交 `93cdb02`）三段式融合仓库基线：
  - `engine/` 基于 `TongJX614/QuillForge`（`675c63a`）。
  - `projects/echo/` 基于 `TongJX614/gewuzaojing-echo`（`e1ce5b9`）。
  - `harness/` 接入 ECHO 的节拍、路由、世界编织视图、小游戏中断态与启动器。
  - 包含内置示例剧本包 `回响-DEMO` 与 `索尔维0801`、真实运行截图与测试套件。
