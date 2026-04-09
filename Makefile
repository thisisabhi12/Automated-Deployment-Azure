###############################################################################
# Makefile — Developer convenience targets for Blue-Green Azure Deployment
###############################################################################

# ── Config (override via environment or CLI) ──────────────────────────────────
ACR_NAME        ?= $(shell terraform -chdir=terraform output -raw acr_login_server 2>/dev/null)
IMAGE_NAME      ?= blue-green-app
IMAGE_TAG       ?= local
FULL_IMAGE      := $(ACR_NAME)/$(IMAGE_NAME):$(IMAGE_TAG)
APP_PORT        ?= 3000
TF_DIR          := terraform
SMOKE_BASE_URL  ?= http://localhost:$(APP_PORT)

.DEFAULT_GOAL := help

.PHONY: help tf-init tf-plan tf-apply tf-destroy docker-build docker-run \
        docker-push docker-clean smoke lint-tf validate-tf

# ── Help ──────────────────────────────────────────────────────────────────────
help:
	@echo ""
	@echo "╔════════════════════════════════════════════════════════════╗"
	@echo "║         Blue-Green Azure Deployment — Make Targets         ║"
	@echo "╚════════════════════════════════════════════════════════════╝"
	@echo ""
	@echo "  Terraform:"
	@echo "    make tf-init       terraform init (first time setup)"
	@echo "    make tf-plan       terraform plan (preview changes)"
	@echo "    make tf-apply      terraform apply (provision/update Azure)"
	@echo "    make tf-destroy    terraform destroy (tear down everything)"
	@echo "    make validate-tf   terraform validate + format check"
	@echo ""
	@echo "  Docker:"
	@echo "    make docker-build  Build Docker image locally"
	@echo "    make docker-run    Run container on port $(APP_PORT)"
	@echo "    make docker-push   Tag and push to ACR"
	@echo "    make docker-clean  Remove local image"
	@echo ""
	@echo "  Testing:"
	@echo "    make smoke         Run smoke tests against SMOKE_BASE_URL"
	@echo "                       Default: http://localhost:$(APP_PORT)"
	@echo ""

# ── Terraform ─────────────────────────────────────────────────────────────────
tf-init:
	@echo "▶ Initializing Terraform..."
	terraform -chdir=$(TF_DIR) init

tf-plan:
	@echo "▶ Running Terraform plan..."
	terraform -chdir=$(TF_DIR) plan -out=tfplan

tf-apply:
	@echo "▶ Applying Terraform configuration..."
	terraform -chdir=$(TF_DIR) apply tfplan

tf-apply-auto:
	@echo "▶ Applying Terraform (auto-approve)..."
	terraform -chdir=$(TF_DIR) apply -auto-approve

tf-destroy:
	@echo "⚠  Destroying all Azure resources..."
	terraform -chdir=$(TF_DIR) destroy

validate-tf:
	@echo "▶ Validating Terraform..."
	terraform -chdir=$(TF_DIR) fmt -check -recursive
	terraform -chdir=$(TF_DIR) validate
	@echo "✅ Terraform configuration is valid"

# ── Docker ────────────────────────────────────────────────────────────────────
docker-build:
	@echo "▶ Building Docker image: $(IMAGE_NAME):$(IMAGE_TAG)"
	docker build \
	  --build-arg APP_VERSION=$(IMAGE_TAG) \
	  -t $(IMAGE_NAME):$(IMAGE_TAG) \
	  -t $(IMAGE_NAME):latest \
	  ./app

docker-run: docker-build
	@echo "▶ Running container on http://localhost:$(APP_PORT)"
	docker run --rm -it \
	  -p $(APP_PORT):3000 \
	  -e APP_COLOR=green \
	  -e APP_VERSION=$(IMAGE_TAG) \
	  $(IMAGE_NAME):$(IMAGE_TAG)

docker-push: docker-build
	@echo "▶ Tagging and pushing to ACR: $(FULL_IMAGE)"
	docker tag $(IMAGE_NAME):$(IMAGE_TAG) $(FULL_IMAGE)
	docker push $(FULL_IMAGE)

docker-clean:
	@echo "▶ Removing local Docker images..."
	docker rmi $(IMAGE_NAME):$(IMAGE_TAG) $(IMAGE_NAME):latest 2>/dev/null || true

# ── Smoke Tests ───────────────────────────────────────────────────────────────
smoke:
	@echo "▶ Running smoke tests against $(SMOKE_BASE_URL)"
	BASE_URL=$(SMOKE_BASE_URL) bash tests/smoke_test.sh

# ── Outputs helper ────────────────────────────────────────────────────────────
outputs:
	@echo "▶ Terraform outputs:"
	terraform -chdir=$(TF_DIR) output
