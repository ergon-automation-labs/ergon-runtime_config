SCRIPTS_DIRECTORY ?= $(abspath $(CURDIR)/../scripts)
# Toolchain locations are machine-specific, so they are resolved per machine by
# the versioned resolver in the shared scripts dir (scripts/bot-helpers/portable.mk).
SCRIPTS_DIRECTORY ?= $(abspath $(CURDIR)/../scripts)
PORTABLE_MK := $(SCRIPTS_DIRECTORY)/portable.mk
ifneq ($(wildcard $(PORTABLE_MK)),)
include $(PORTABLE_MK)
else ifeq ($(strip $(MIX)),)
HELP_TITLE := Runtime Config Bot
$(error mix: no portable resolver at $(PORTABLE_MK) and no MIX set — run `make install-helpers` in the elixir_bots monorepo, or pass MIX=/path/to/mix)
else
$(warning no portable resolver at $(PORTABLE_MK) — using MIX=$(MIX) as-is; run `make install-helpers` for portable resolution)
endif

.PHONY: setup help deps test credo dialyzer coverage check format clean release publish-release setup-hooks setup-db reset-db logs push-and-publish bump-version


##@ Setup commands
setup: init deps setup-hooks ## Set up project (deps.get + install git hooks + setup database)
	@echo "✓ Setup complete!"
	@echo ""
	@echo "Next steps:"
	@echo "  1. Optional: configure .env (NATS_HOST, NATS_PORT, BOT_ARMY_TENANT_ID)"
	@echo "  2. Run: make test"
	@echo "  3. Start developing!"
	@echo ""

setup-hooks: ## Install git hooks for pre-push validation
	@git config core.hooksPath git-hooks
	@echo "✓ Git hooks installed (core.hooksPath = git-hooks)"

setup-db: ## Create and migrate test database (required for testing)
	@echo "This bot has no database (ETS in memory). Nothing to do."

reset-db: ## Drop and recreate test database (useful for troubleshooting)
	@echo "This bot has no database (ETS in memory). Nothing to do."

init:
	@if [ ! -d .git ]; then git init; echo "Git initialized."; else echo "Git already initialized."; fi

deps:
	$(MIX) deps.get

_compile-impl:
	$(MIX) compile

##@ Development commands
test: ## Run all tests
	$(MIX) test

credo: ## Run linter
	$(MIX) credo --only warning

dialyzer: deps ## Run static analysis
	$(MIX) dialyzer

coverage: ## Run tests with coverage
	$(MIX) coveralls

check: test credo ## Run all checks (test, credo, dialyzer)
	@echo "All checks passed!"

format: ## Format Elixir code
	$(MIX) format

clean: ## Clean build artifacts
	$(MIX) clean
	rm -rf _build cover

##@ Release commands
release: check ## Build OTP release locally
	@echo "==============================================="
	@echo "Building OTP release"
	@echo "==============================================="
	rm -rf _build/prod/rel/runtime_config_bot
	MIX_ENV=prod $(MIX) release
	@echo ""
	@echo "✓ Release built successfully"
	@echo "Location: _build/prod/rel/runtime_config_bot/"
	@echo ""

publish-release: release ## Build, package, and publish to GitHub
	@echo "==============================================="
	@echo "Publishing release to GitHub"
	@echo "==============================================="
	@echo ""

	# Get version from release metadata
	VERSION=$$(cat _build/prod/rel/runtime_config_bot/releases/RELEASES | tail -1 | cut -d' ' -f2); \
	echo "Version: $$VERSION"; \
	\
	# Create tarball
	echo "Creating release tarball..."; \
	tar -czf runtime_config_bot-$$VERSION.tar.gz -C _build/prod/rel runtime_config_bot/; \
	echo "✓ Tarball created: runtime_config_bot-$$VERSION.tar.gz"; \
	echo ""; \
	\
	# Create GitHub release
	echo "Creating GitHub release v$$VERSION..."; \
	gh release create v$$VERSION runtime_config_bot-$$VERSION.tar.gz \
		--title "Release v$$VERSION" \
		--notes "Runtime Config Bot Elixir release v$$VERSION." \
		--draft=false

	@$(MAKE) publish-deploy-event TARGET=air
##@ Normal workflow
push-and-publish: ## Push then publish release asset
	@git push && $(MAKE) publish-release

##@ Operations (deployed server logs)
logs: ## Tail server log with grc (auto-detected by repo name; make -C .. install-grc)
	@$(SCRIPTS_DIRECTORY)/tail_bot_log.sh

# Shared targets (push, credo, pre-push-cleanup, bump-version, git-push, compile).
# Defined once in bot_army_infra so they cannot drift per repo.
BOT_ARMY_COMMON_MK := $(abspath $(CURDIR)/../bot_army_infra/make/common.mk)
ifeq ($(wildcard $(BOT_ARMY_COMMON_MK)),)
$(warning bot_army_infra not found at $(BOT_ARMY_COMMON_MK) - shared targets unavailable)
else
include $(BOT_ARMY_COMMON_MK)
endif
