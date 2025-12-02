# ===== Config (override on the CLI if you want) =====
NAMESPACE ?= default
KDIR      ?= k8s
DEPLOYMENT_NAME ?= miniapp-deployment
SERVICE_NAME    ?= miniapp-service
APP_LABEL       ?= miniapp

KUBECTL  ?= kubectl
MINIKUBE ?= minikube

# ===== Helpers =====
define ensure_minikube
	@echo ">> Checking Minikube status..."
	@if [ "$$($(MINIKUBE) status --format='{{.Host}}')" != "Running" ]; then \
		echo ">> Minikube not running. Starting..."; \
		$(MINIKUBE) start; \
	else \
		echo ">> Minikube already running."; \
	fi
endef

define ensure_namespace
	@if ! $(KUBECTL) get ns $(NAMESPACE) >/dev/null 2>&1; then \
		echo ">> Creating namespace $(NAMESPACE)"; \
		$(KUBECTL) create namespace $(NAMESPACE); \
	fi
endef

.PHONY: help up deploy open pods logs scale down undeploy stop start status ctx

help:
	@echo ""
	@echo "Targets:"
	@echo "  make up             - Start Minikube (if needed) and deploy all manifests"
	@echo "  make deploy         - Apply k8s manifests in $(KDIR)/ to $(NAMESPACE)"
	@echo "  make open           - Open $(SERVICE_NAME) in your browser (NodePort via Minikube)"
	@echo "  make pods           - Watch pods with label app=$(APP_LABEL)"
	@echo "  make logs           - Tail logs from the first $(APP_LABEL) pod"
	@echo "  make scale R=3      - Scale $(DEPLOYMENT_NAME) to R replicas (default 3)"
	@echo "  make undeploy       - Delete all manifests from $(KDIR)/"
	@echo "  make stop           - Stop Minikube"
	@echo "  make down           - Undeploy and stop Minikube"
	@echo "  make status         - Show Minikube + basic cluster status"
	@echo "  make ctx            - Show current kubectl context"
	@echo ""
	@echo "Variables (override like NAMESPACE=dev APP_LABEL=miniapp):"
	@echo "  NAMESPACE=$(NAMESPACE)  KDIR=$(KDIR)  DEPLOYMENT_NAME=$(DEPLOYMENT_NAME)  SERVICE_NAME=$(SERVICE_NAME)  APP_LABEL=$(APP_LABEL)"
	@echo ""

# Start Minikube and deploy
up: start deploy

# Start Minikube if not running
start:
	$(call ensure_minikube)
	@echo ">> Minikube IP: $$($(MINIKUBE) ip)"

# Apply manifests (uses kustomize if kustomization.yaml exists)
deploy:
	$(call ensure_minikube)
	$(call ensure_namespace)
	@if [ -f "$(KDIR)/kustomization.yaml" ]; then \
		echo ">> Applying kustomize in $(KDIR)/ to namespace $(NAMESPACE)"; \
		$(KUBECTL) apply -k $(KDIR)/ -n $(NAMESPACE); \
	else \
		echo ">> Applying YAMLs in $(KDIR)/ to namespace $(NAMESPACE)"; \
		$(KUBECTL) apply -f $(KDIR)/ -n $(NAMESPACE); \
	fi
	@$(KUBECTL) rollout status deployment/$(DEPLOYMENT_NAME) -n $(NAMESPACE)

# Open the NodePort service in your browser
open:
	$(MINIKUBE) service $(SERVICE_NAME) -n $(NAMESPACE)

# Watch pods for this app label
pods:
	$(KUBECTL) get pods -n $(NAMESPACE) -l app=$(APP_LABEL) -w

# Tail logs from the first matching pod
logs:
	@POD_NAME=`$(KUBECTL) get pods -n $(NAMESPACE) -l app=$(APP_LABEL) -o jsonpath='{.items[0].metadata.name}'`; \
	echo ">> Tailing logs for $$POD_NAME"; \
	$(KUBECTL) logs -n $(NAMESPACE) -f $$POD_NAME

# Scale the deployment (usage: make scale R=5)
R ?= 3
scale:
	$(KUBECTL) scale deployment/$(DEPLOYMENT_NAME) -n $(NAMESPACE) --replicas=$(R)
	@$(KUBECTL) get deploy/$(DEPLOYMENT_NAME) -n $(NAMESPACE)

# Remove resources
undeploy:
	@if [ -f "$(KDIR)/kustomization.yaml" ]; then \
		echo ">> Deleting kustomize resources in $(KDIR)/ from namespace $(NAMESPACE)"; \
		$(KUBECTL) delete -k $(KDIR)/ -n $(NAMESPACE) || true; \
	else \
		echo ">> Deleting YAMLs in $(KDIR)/ from namespace $(NAMESPACE)"; \
		$(KUBECTL) delete -f $(KDIR)/ -n $(NAMESPACE) || true; \
	fi

# Stop Minikube
stop:
	$(MINIKUBE) stop

# Undeploy then stop cluster
down: undeploy stop

# Status helpers
status:
	@$(MINIKUBE) status || true
	@$(KUBECTL) get nodes
	@$(KUBECTL) get svc -n $(NAMESPACE) | grep $(SERVICE_NAME) || true
ctx:
	@$(KUBECTL) config current-context
