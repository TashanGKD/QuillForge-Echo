# 安全策略

## 漏洞报告

如果发现本仓库存在安全漏洞（如密钥泄露路径、路径穿越、未授权写入、命令注入、XSS 或依赖高危漏洞），请勿在公开 Issue 或 PR 中直接披露复现细节或利用代码。

请通过以下方式私下报告：

1. 在 GitHub 仓库页面使用 **Security -> Advisories -> Report a vulnerability** 提交私密报告。
2. 若需进一步协调，可通过组织联系邮箱 `tashanxkjc@163.com` 沟通，邮件标题注明 `[Security] QuillForge-Echo`。

报告中请尽量提供：

- 受影响的模块与文件位置
- 复现步骤或最小概念验证
- 潜在影响范围与建议修复思路

我们会在确认收到后尽快评估并协调修复与披露节奏。

## 密钥与运行期安全约定

- **禁止提交私密配置**：`.env`、`.env.local` 与 `.env.*.local` 仅限本地使用，`.gitignore`、`scripts/check_architecture.py` 与 `projects/echo/scripts/check-repository.mjs` 均会检查并拦截。
- **模板占位符**：`.env.example` 中的 `*_API_KEY`、`*_TOKEN`、`*_SECRET`、`*_PASSWORD` 只能留空、引用 `${VAR}` 或使用 `replace-with-*` 占位值。
- **按请求 Key 隔离**：引擎通过 `X-Provider-Key` 写入请求级 context 变量，不在全局状态中跨用户持久化第三方 Key。
- **剧本路径可信边界**：生成剧本注册由 `engine/quillforge/src/script_registry.py` 强制校验 32 位十六进制 `script_id`，并拒绝越界路径与符号链接/junction。
- **CI 无密钥原则**：根级 `.github/workflows/ci.yml` 与 `projects/echo/.github/workflows/ci.yml` 均不得引用 `secrets.*`，并采用最小权限 `permissions: contents: read`。
