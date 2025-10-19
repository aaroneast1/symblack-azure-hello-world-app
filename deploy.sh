#!/bin/bash

set -e

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Azure Hello World Deployment Script ===${NC}"

# Configuration
PROJECT_NAME=${PROJECT_NAME:-"helloworld"}
ENVIRONMENT=${ENVIRONMENT:-"dev"}
IMAGE_NAME="hello-world-app"
IMAGE_TAG=${IMAGE_TAG:-"latest"}

# Check if Azure CLI is installed
if ! command -v az &> /dev/null; then
    echo -e "${RED}Error: Azure CLI is not installed${NC}"
    exit 1
fi

# Check if logged in to Azure
if ! az account show &> /dev/null; then
    echo -e "${RED}Error: Not logged in to Azure. Run 'az login' first${NC}"
    exit 1
fi

# Detect container runtime (Docker or Podman)
if command -v docker &> /dev/null; then
    CONTAINER_CMD="docker"
elif command -v podman &> /dev/null; then
    CONTAINER_CMD="podman"
else
    echo -e "${RED}Error: Neither Docker nor Podman is installed${NC}"
    exit 1
fi

echo -e "${BLUE}Using container runtime: ${CONTAINER_CMD}${NC}"

echo -e "${GREEN}Step 1: Building container image...${NC}"
${CONTAINER_CMD} build -t ${IMAGE_NAME}:${IMAGE_TAG} .

# Get ACR credentials from Terraform output
cd terraform
ACR_LOGIN_SERVER=$(terraform output -raw container_registry_login_server 2>/dev/null || echo "")
ACR_USERNAME=$(terraform output -raw container_registry_admin_username 2>/dev/null || echo "")
ACR_PASSWORD=$(terraform output -raw container_registry_admin_password 2>/dev/null || echo "")

if [ -z "$ACR_LOGIN_SERVER" ]; then
    echo -e "${RED}Error: Could not get ACR login server from Terraform. Run 'terraform apply' first${NC}"
    exit 1
fi

echo -e "${GREEN}Step 2: Logging in to Azure Container Registry...${NC}"
${CONTAINER_CMD} login ${ACR_LOGIN_SERVER} -u ${ACR_USERNAME} -p ${ACR_PASSWORD}

echo -e "${GREEN}Step 3: Tagging container image...${NC}"
${CONTAINER_CMD} tag ${IMAGE_NAME}:${IMAGE_TAG} ${ACR_LOGIN_SERVER}/${IMAGE_NAME}:${IMAGE_TAG}

echo -e "${GREEN}Step 4: Pushing container image to ACR...${NC}"
${CONTAINER_CMD} push ${ACR_LOGIN_SERVER}/${IMAGE_NAME}:${IMAGE_TAG}

echo -e "${GREEN}Step 5: Updating Container App...${NC}"
CONTAINER_APP_NAME="${PROJECT_NAME}-${ENVIRONMENT}-app"
RESOURCE_GROUP=$(terraform output -raw resource_group_name)

az containerapp update \
    --name ${CONTAINER_APP_NAME} \
    --resource-group ${RESOURCE_GROUP} \
    --image ${ACR_LOGIN_SERVER}/${IMAGE_NAME}:${IMAGE_TAG}

cd ..

APP_URL=$(cd terraform && terraform output -raw container_app_url)

echo -e "${GREEN}=== Deployment Complete! ===${NC}"
echo -e "${BLUE}Application URL: ${APP_URL}${NC}"
echo -e "\nTest the endpoint with:"
echo -e "  curl ${APP_URL}"
