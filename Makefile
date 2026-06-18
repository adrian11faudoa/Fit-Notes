# FitForge — Makefile
# Usage: make <target>

.PHONY: help dev-up dev-down migrate seed test-backend test-flutter build-android deploy-dev deploy-prod tf-init tf-plan-dev tf-apply-dev tf-plan-prod tf-apply-prod bootstrap-tfstate

# ── Colors ────────────────────────────────────────────────────
GREEN  = \033[0;32m
YELLOW = \033[0;33m
RESET  = \033[0m

help:
	@echo ""
	@echo "$(GREEN)FitForge — Available Commands$(RESET)"
	@echo ""
	@echo "$(YELLOW)Development:$(RESET)"
	@echo "  make dev-up         Start local Docker stack (Postgres + Redis + API)"
	@echo "  make dev-down       Stop local Docker stack"
	@echo "  make migrate        Run database migrations"
	@echo "  make seed           Seed exercise library"
	@echo ""
	@echo "$(YELLOW)Testing:$(RESET)"
	@echo "  make test-backend   Run NestJS unit + e2e tests"
	@echo "  make test-flutter   Run Flutter widget + unit tests"
	@echo "  make test-all       Run all tests"
	@echo ""
	@echo "$(YELLOW)Build:$(RESET)"
	@echo "  make build-android  Build Android AAB"
	@echo "  make build-ios      Build iOS IPA"
	@echo ""
	@echo "$(YELLOW)Deploy:$(RESET)"
	@echo "  make deploy-dev     Deploy to dev AWS environment"
	@echo "  make deploy-prod    Deploy to production AWS environment"
	@echo ""
	@echo "$(YELLOW)Terraform:$(RESET)"
	@echo "  make bootstrap-tfstate  Create S3 + DynamoDB for Terraform state"
	@echo "  make tf-init        Initialize Terraform"
	@echo "  make tf-plan-dev    Plan dev environment changes"
	@echo "  make tf-apply-dev   Apply dev environment"
	@echo "  make tf-plan-prod   Plan production changes"
	@echo "  make tf-apply-prod  Apply production"
	@echo ""

# ── Development ───────────────────────────────────────────────
dev-up:
	@echo "$(GREEN)Starting local dev stack...$(RESET)"
	docker-compose up -d postgres redis
	@echo "$(GREEN)Waiting for Postgres to be ready...$(RESET)"
	@sleep 3
	$(MAKE) migrate
	cd backend && npm run start:dev

dev-down:
	docker-compose down

migrate:
	@echo "$(GREEN)Running database migrations...$(RESET)"
	cd backend && npm run build && npm run migration:run

seed:
	@echo "$(GREEN)Seeding exercise library...$(RESET)"
	cd backend && npx ts-node src/scripts/seed-exercises.ts

# ── Testing ───────────────────────────────────────────────────
test-backend:
	@echo "$(GREEN)Running backend tests...$(RESET)"
	cd backend && npm run test:cov
	cd backend && npm run test:e2e

test-flutter:
	@echo "$(GREEN)Running Flutter tests...$(RESET)"
	cd flutter_app && flutter test --coverage

test-all: test-backend test-flutter
	@echo "$(GREEN)All tests passed!$(RESET)"

# ── Build ─────────────────────────────────────────────────────
build-android:
	@echo "$(GREEN)Building Android AAB...$(RESET)"
	cd flutter_app && \
	flutter pub get && \
	flutter pub run build_runner build --delete-conflicting-outputs && \
	flutter build appbundle --release \
		--dart-define=API_BASE_URL=$(API_BASE_URL) \
		--dart-define=REVENUECAT_API_KEY=$(REVENUECAT_API_KEY_ANDROID)
	@echo "$(GREEN)AAB: flutter_app/build/app/outputs/bundle/release/app-release.aab$(RESET)"

build-ios:
	@echo "$(GREEN)Building iOS IPA...$(RESET)"
	cd flutter_app && \
	flutter pub get && \
	flutter pub run build_runner build --delete-conflicting-outputs && \
	flutter build ipa --release \
		--dart-define=API_BASE_URL=$(API_BASE_URL) \
		--dart-define=REVENUECAT_API_KEY=$(REVENUECAT_API_KEY_IOS)

# ── AWS Deploy ────────────────────────────────────────────────
deploy-dev:
	@echo "$(GREEN)Deploying to dev...$(RESET)"
	chmod +x infra/scripts/deploy.sh
	./infra/scripts/deploy.sh dev us-east-1

deploy-prod:
	@echo "$(YELLOW)Deploying to PRODUCTION — are you sure? (Ctrl+C to cancel)$(RESET)"
	@sleep 5
	chmod +x infra/scripts/deploy.sh
	./infra/scripts/deploy.sh prod us-east-1

# ── Terraform ─────────────────────────────────────────────────
bootstrap-tfstate:
	chmod +x infra/scripts/bootstrap-tfstate.sh
	./infra/scripts/bootstrap-tfstate.sh

tf-init:
	cd infra/terraform && terraform init

tf-plan-dev:
	cd infra/terraform && terraform plan \
		-var-file=environments/dev/terraform.tfvars \
		-out=tfplan-dev

tf-apply-dev:
	cd infra/terraform && terraform apply tfplan-dev

tf-plan-prod:
	cd infra/terraform && terraform plan \
		-var-file=environments/prod/terraform.tfvars \
		-out=tfplan-prod

tf-apply-prod:
	@echo "$(YELLOW)Applying PRODUCTION infrastructure — are you sure? (Ctrl+C to cancel)$(RESET)"
	@sleep 5
	cd infra/terraform && terraform apply tfplan-prod

tf-destroy-dev:
	@echo "$(YELLOW)DESTROYING dev environment...$(RESET)"
	cd infra/terraform && terraform destroy \
		-var-file=environments/dev/terraform.tfvars

# ── Utilities ─────────────────────────────────────────────────
logs-dev:
	aws logs tail /ecs/fitforge-dev-api --follow

logs-prod:
	aws logs tail /ecs/fitforge-prod-api --follow --filter-pattern "ERROR"

clean:
	cd flutter_app && flutter clean
	cd backend && rm -rf dist node_modules
	@echo "$(GREEN)Cleaned build artifacts$(RESET)"
