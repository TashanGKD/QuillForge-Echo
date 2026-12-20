# 贡献指南

感谢参与 `QuillForge-Echo` 的开发与维护。提交 PR 前请先阅读 [AGENTS.md](AGENTS.md) 了解三段式架构与不可破坏的边界。

## 开发环境

- **Python**：3.11+（引擎与接入层共用仓库根 `.venv`）
- **Node.js**：24 LTS（ECHO 与跨模块冒烟使用）
- **pnpm**：9+（可通过 `corepack enable` 启用）

### 初始化

```bash
# Python 依赖（包含测试、ruff 与 pre-commit）
python -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r engine/requirements-dev.txt
# Windows PowerShell 使用 .venv\Scripts\pip.exe

# ECHO 前端依赖
cd projects/echo
corepack enable
pnpm install --frozen-lockfile
cd ..

# 环境变量模板（如需本地运行或调用模型）
cp .env.example .env
cp projects/echo/.env.example projects/echo/.env
```

### 启用 pre-commit

```bash
.venv/bin/pre-commit install
# 手动全量检查
.venv/bin/pre-commit run --all-files
```

## 不可破坏的架构边界

1. **引擎保持项目无关**：`engine/quillforge/src/` 不得导入 `harness`，也不得出现 `echo_host`、`echo_launcher`、`minigame_generator`、`debate_generator`、`echo_beats` 等专有引用。
2. **ECHO 保持引擎无关**：`projects/echo/` 内任何文本文件不得出现 `quillforge` 字样（大小写不敏感）。引擎地址只通过 `NARRATIVE_ENGINE_HOST/PORT/URL` 注入。
3. **单向导入与唯一事实源**：导入方向仅允许 `harness -> engine`；存档、任务状态、Flags 只能由 ECHO 写入。
4. **编码与换行**：`engine/quillforge/src/` 下非 `__init__.py` 的 `.py` 文件首行必须是 `# -*- coding: utf-8 -*-`；脚本与源码统一使用 LF（`*.bat` 除外）。
5. **文档规范**：以中文为主，命令与路径保持原样，不使用 emoji。不要修改 `engine/docs/` 下的历史审查报告原文。

## 提交规范

使用 Conventional Commits 格式：

- `feat:` 新功能
- `fix:` 缺陷修复
- `ci:` CI 工作流与自动化门禁
- `chore:` 构建、依赖、工具链与仓库配置
- `docs:` 文档与治理文件
- `test:` 测试增补与修复
- `refactor:` 不改变行为的重构

提交前请确认未暂存 `.env`、`var/`、`var-smoke/`、`projects/echo/.run/` 或临时生成的剧本目录。

## 本地验证

```bash
# 全仓架构与边界门禁
python scripts/check_architecture.py

# Ruff 静态检查
ruff check engine harness scripts

# 跨平台一键全量（推荐）
node scripts/test-all.mjs

# POSIX shell 一键全量
sh scripts/test-all.sh

# Makefile 快捷目标（支持 make 的环境）
make test
```

## 新增接入项目

新增游戏或前端项目时，无需修改 `engine/` 核心代码：

1. 在 `harness/projects/<name>/` 新建包，并实现 `register(registry)`。
2. 如需配置文件与测试，放在该目录下的 `config/`、`tests/` 或 `tests_js/`。
3. 将模块名 `harness.projects.<name>` 追加到 `QUILLFORGE_PROJECTS` 环境变量（逗号分隔）。
4. 补充对应接入层测试与跨模块冒烟断言，确认 `python scripts/check_architecture.py` 通过。
