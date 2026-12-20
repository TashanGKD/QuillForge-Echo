#!/usr/bin/env node
// 跨平台全量测试与门禁入口（兼容 Windows PowerShell / macOS / Linux）。
//
//   node scripts/test-all.mjs

import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync, rmSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');

function resolveCandidate(paths) {
  for (const candidate of paths) {
    if (existsSync(candidate)) return candidate;
  }
  return null;
}

const python =
  resolveCandidate([
    join(root, '.venv', 'Scripts', 'python.exe'),
    join(root, '.venv', 'bin', 'python'),
  ]) ?? (process.platform === 'win32' ? 'python' : 'python3');

const ruff = resolveCandidate([
  join(root, '.venv', 'Scripts', 'ruff.exe'),
  join(root, '.venv', 'bin', 'ruff'),
]);

const node = process.execPath;
const env = { ...process.env, PYTHONUTF8: '1' };

let failed = false;

function section(title) {
  console.log(`\n════════ ${title} ════════`);
}

function runCommand(cmd, args, { cwd = root, extraEnv = null } = {}) {
  const result = spawnSync(cmd, args, {
    cwd,
    env: extraEnv ? { ...env, ...extraEnv } : env,
    stdio: 'inherit',
  });
  if (result.error) {
    console.error(`  [FAIL] ${result.error.message}`);
    failed = true;
    return false;
  }
  if (result.status !== 0) {
    console.error(`  [FAIL] exit code=${result.status}`);
    failed = true;
    return false;
  }
  return true;
}

section('1/8 仓库架构与边界门禁（scripts/check_architecture.py）');
runCommand(python, [join(root, 'scripts', 'check_architecture.py')]);

section('2/8 Ruff 静态检查（engine / harness / scripts）');
if (ruff) {
  runCommand(ruff, ['check', 'engine', 'harness', 'scripts']);
} else {
  const checkRuffModule = spawnSync(python, ['-m', 'ruff', '--version'], { env, stdio: 'ignore' });
  if (checkRuffModule.status === 0) {
    runCommand(python, ['-m', 'ruff', 'check', 'engine', 'harness', 'scripts']);
  } else {
    console.log('  SKIP 未找到 ruff（可运行 pip install -r engine/requirements-dev.txt 安装）');
  }
}

section('3/8 引擎 pytest（engine/quillforge/tests）');
runCommand(python, ['-m', 'pytest', 'quillforge/tests', '-q', '-m', 'not live'], {
  cwd: join(root, 'engine'),
});

section('4/8 接入层 pytest（harness/projects/echo/tests）');
runCommand(python, ['-m', 'pytest', 'harness/projects/echo/tests', '-q']);

section('5/8 接入层 JS 测试（harness/projects/echo/tests_js）');
const harnessJsDir = join(root, 'harness', 'projects', 'echo', 'tests_js');
const harnessJsTests = readdirSync(harnessJsDir)
  .filter((name) => name.endsWith('.cjs'))
  .sort()
  .map((name) => join(harnessJsDir, name));
runCommand(node, ['--test', ...harnessJsTests]);

section('6/8 ECHO 仓库级测试与策略检查（projects/echo）');
const echoRoot = join(root, 'projects', 'echo');
const echoRepoTests = readdirSync(join(echoRoot, 'tests'))
  .filter((name) => name.endsWith('.test.mjs'))
  .sort()
  .map((name) => join(echoRoot, 'tests', name));
runCommand(node, ['--test', ...echoRepoTests], { cwd: echoRoot });
runCommand(node, ['scripts/check-repository.mjs'], { cwd: echoRoot });
runCommand(node, ['scripts/check-content-manifest.mjs'], { cwd: echoRoot });

section('7/8 ECHO app 级与 narrative-core 测试');
const echoAppDir = join(echoRoot, 'apps', 'echo');
if (!existsSync(join(echoAppDir, 'node_modules'))) {
  console.log('  SKIP 未安装依赖：cd projects/echo && pnpm install');
} else {
  const appTests = readdirSync(join(echoAppDir, 'scripts'))
    .filter((name) => name.startsWith('test-') && name.endsWith('.ts'))
    .sort();
  let pass = 0;
  let fail = 0;
  for (const scriptName of appTests) {
    const res = spawnSync(node, ['--import', 'tsx', join('scripts', scriptName)], {
      cwd: echoAppDir,
      env,
      stdio: 'pipe',
    });
    if (res.status === 0) {
      pass += 1;
    } else {
      fail += 1;
      console.error(`  FAIL scripts/${scriptName}`);
    }
  }
  console.log(`  通过 ${pass} / 失败 ${fail}`);
  if (fail > 0) failed = true;
  runCommand(node, ['scripts/test-narrative.mjs'], { cwd: echoRoot });
}

section('8/8 跨模块集成冒烟（scripts/integration-smoke.mjs）');
runCommand(node, [join(root, 'scripts', 'integration-smoke.mjs')]);
try {
  rmSync(join(root, 'var-smoke'), { recursive: true, force: true });
} catch {
  /* 忽略临时目录清理失败 */
}

console.log('');
if (failed) {
  console.log('TEST_ALL=FAIL');
  process.exit(1);
}
console.log('TEST_ALL=PASS');
