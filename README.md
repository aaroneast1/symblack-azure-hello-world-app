# Azure Hello World App

A simple "Hello World" application deployed on Azure Container Apps with PostgreSQL database, built with Go, Docker, and Terraform.

## Purpose

This project will start to have known an CWE and CVEs in order to facilitate integration testing of the Symmetry Black Security Testing modules.

## Architecture

- **Go Application**: Simple HTTP server with `/` and `/health` endpoints
- **Azure Container Apps**: Serverless container hosting with auto-scaling
- **Azure Container Registry**: Private Docker image registry
- **Azure Database for PostgreSQL**: Managed PostgreSQL database
- **Infrastructure as Code**: Terraform for reproducible infrastructure

## Prerequisites

1. **Azure CLI**: [Install Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli)
2. **Terraform**: [Install Terraform](https://www.terraform.io/downloads) (>= 1.0)
3. **Docker or Podman**: [Install Docker](https://docs.docker.com/get-docker/) or [Install Podman](https://podman.io/getting-started/installation)
4. **Go**: [Install Go](https://golang.org/doc/install) (>= 1.21) - optional, for local development

## Quick Start

### 1. Login to Azure

```bash
az login
az account set --subscription <your-subscription-id>
```

### 2. Configure Terraform Variables

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
```

### 3. Initialize Terraform and Create Container Registry

```bash
# Initialize Terraform
terraform init

# Create Resource Group and Container Registry first
terraform apply -target=azurerm_resource_group.main -target=azurerm_container_registry.acr
```

### 4. Build and Push Container Image

```bash
cd ..

# Build the image with podman
docker build -t hello-world-app:latest .
# OR for Podman:
podman build -t hello-world-app:latest .

# Get ACR credentials and login server
ACR_LOGIN_SERVER=$(cd terraform && terraform output -raw container_registry_login_server)
ACR_USERNAME=$(cd terraform && terraform output -raw container_registry_admin_username)
ACR_PASSWORD=$(cd terraform && terraform output -raw container_registry_admin_password)

# For Docker:
docker login $ACR_LOGIN_SERVER -u $ACR_USERNAME -p $ACR_PASSWORD
docker tag hello-world-app:latest $ACR_LOGIN_SERVER/hello-world-app:latest
docker push $ACR_LOGIN_SERVER/hello-world-app:latest

# OR for Podman:
podman login $ACR_LOGIN_SERVER -u $ACR_USERNAME -p $ACR_PASSWORD
podman tag hello-world-app:latest $ACR_LOGIN_SERVER/hello-world-app:latest
podman push $ACR_LOGIN_SERVER/hello-world-app:latest
```

### 5. Complete Infrastructure Deployment

```bash
cd terraform

# Deploy remaining resources (PostgreSQL, Container Apps, etc.)
terraform apply
```

This will create:
- PostgreSQL Flexible Server + Database
- Container Apps Environment
- Container App (with your image)
- Log Analytics Workspace

### 6. Test the Application

```bash
# Get the application URL
cd terraform
terraform output container_app_url

# Test the hello world endpoint
curl https://<your-app-url>
# Expected: {"message":"Hello World!"}

# Test the health endpoint
curl https://<your-app-url>/health
# Expected: {"status":"healthy","database":"connected"}
```

## Manual Deployment Steps

### Build and Push Docker Image

```bash
# Build the image
docker build -t hello-world-app:latest .

# Get ACR login server
ACR_LOGIN_SERVER=$(cd terraform && terraform output -raw container_registry_login_server)

# Login to ACR
az acr login --name helloworlddevacr

# Tag the image
docker tag hello-world-app:latest $ACR_LOGIN_SERVER/hello-world-app:latest

# Push the image
docker push $ACR_LOGIN_SERVER/hello-world-app:latest

# Update Container App
az containerapp update \
    --name helloworld-dev-app \
    --resource-group rg-hello-world \
    --image $ACR_LOGIN_SERVER/hello-world-app:latest
```

## Local Development

### Run Locally

```bash
# Install dependencies
go mod download

# Run the application
go run main.go

# Test locally
curl http://localhost:8080
```

### Environment Variables

The application uses the following environment variables:

- `PORT`: HTTP server port (default: 8080)
- `DB_HOST`: PostgreSQL host
- `DB_PORT`: PostgreSQL port (default: 5432)
- `DB_USER`: PostgreSQL username
- `DB_PASSWORD`: PostgreSQL password
- `DB_NAME`: PostgreSQL database name

## Project Structure

```
.
├── main.go                          # Go application
├── go.mod                           # Go dependencies
├── go.sum                           # Go checksums
├── Dockerfile                       # Docker image definition
├── deploy.sh                        # Deployment script
├── README.md                        # This file
└── terraform/                       # Terraform configuration
    ├── providers.tf                 # Provider configuration
    ├── variables.tf                 # Input variables
    ├── main.tf                      # Main infrastructure
    ├── outputs.tf                   # Output values
    └── terraform.tfvars.example     # Example variables
```

## Endpoints

- `GET /`: Returns `{"message":"Hello World!"}`
- `GET /health`: Returns health status and database connection state

## Scaling

Azure Container Apps automatically scales based on HTTP traffic:
- **Min replicas**: 1
- **Max replicas**: 3
- **CPU**: 0.25 cores per replica
- **Memory**: 0.5Gi per replica

## Cleanup

To destroy all resources:

```bash
cd terraform
terraform destroy
```
