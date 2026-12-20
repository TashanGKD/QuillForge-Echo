## 变更说明

请简要说明本次 PR 解决的问题、设计思路与主要改动。

## 关联 Issue

- Closes #

## 变更范围

- [ ] `engine/`（通用叙事引擎）
- [ ] `harness/`（项目接入层）
- [ ] `projects/echo/`（ECHO 游戏本体）
- [ ] `scripts/` / `.github/`（脚本、CI 与工程配置）
- [ ] `docs/` / 根文档

## 架构边界自检

- [ ] `engine/quillforge/src/` 未导入 `harness`，也未引入任何 ECHO 专有符号
- [ ] `projects/echo/` 内未出现 `quillforge` 字样（大小写不敏感）
- [ ] 引擎与接入层未直接写入 ECHO 存档、任务状态或 Flags
- [ ] 未提交 `.env`、真实 API Key 或运行期生成产物（`var/`、`var-smoke/`、`.run/` 等）
- [ ] 若改动 `engine/quillforge/src/` 下 `.py` 文件，首行保持 `# -*- coding: utf-8 -*-`

## 本地验证

- [ ] `python scripts/check_architecture.py` 通过
- [ ] `ruff check engine harness scripts` 通过
- [ ] 相关测试套件通过（请注明实际命令与结果）
- [ ] 若改动跨模块契约、端口或运行脚本，已跑通 `node scripts/test-all.mjs` 或 `sh scripts/test-all.sh`
