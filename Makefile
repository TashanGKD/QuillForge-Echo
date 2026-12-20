.PHONY: help setup-py setup-echo check-arch lint test-engine test-harness test-echo smoke test engine echo fusion clean

PYTHON ?= $(if $(wildcard .venv/bin/python),$(CURDIR)/.venv/bin/python,$(if $(wildcard .venv/Scripts/python.exe),$(CURDIR)/.venv/Scripts/python.exe,python3))
NODE ?= node
PNPM ?= pnpm

help:
	@echo "QuillForge-Echo 常用命令:"
	@echo "  make setup-py      安装 Python 引擎与开发测试依赖到 .venv"
	@echo "  make setup-echo    安装 ECHO 前端依赖 (pnpm install --frozen-lockfile)"
	@echo "  make check-arch    运行全仓架构与边界门禁检查"
	@echo "  make lint          运行 ruff 静态检查"
	@echo "  make test-engine   运行引擎 pytest（排除 live 用例）"
	@echo "  make test-harness  运行接入层 pytest 与 JS 测试"
	@echo "  make test-echo     运行 ECHO 仓库级检查与测试"
	@echo "  make smoke         运行跨模块集成冒烟"
	@echo "  make test          运行跨平台全量测试入口 (scripts/test-all.mjs)"
	@echo "  make engine        独立启动引擎"
	@echo "  make echo          独立启动 ECHO"
	@echo "  make fusion        融合模式启动"
	@echo "  make clean         清理临时测试目录 var-smoke"

setup-py:
	python3 -m venv .venv
	$(PYTHON) -m pip install --upgrade pip
	$(PYTHON) -m pip install -r engine/requirements-dev.txt

setup-echo:
	cd projects/echo && $(PNPM) install --frozen-lockfile

check-arch:
	$(PYTHON) scripts/check_architecture.py

lint:
	$(PYTHON) -m ruff check engine harness scripts

test-engine:
	cd engine && "$(PYTHON)" -m pytest quillforge/tests -q -m "not live"

test-harness:
	$(PYTHON) -m pytest harness/projects/echo/tests -q
	$(NODE) --test harness/projects/echo/tests_js/*.cjs

test-echo:
	cd projects/echo && $(NODE) --test tests/*.test.mjs && $(NODE) scripts/check-repository.mjs && $(NODE) scripts/check-content-manifest.mjs

smoke:
	$(NODE) scripts/integration-smoke.mjs

test:
	$(NODE) scripts/test-all.mjs

engine:
	sh scripts/engine.sh

echo:
	sh scripts/echo.sh

fusion:
	sh scripts/fusion.sh

clean:
	$(NODE) -e "const fs = require('node:fs'); fs.rmSync('var-smoke', { recursive: true, force: true });"
