# API Serverless (Azure Container Apps + Terraform)

Proyecto de aprendizaje/portfolio **DevOps junior**: una API ligera en **FastAPI** empaquetada en Docker y desplegada en **Azure Container Apps** con infraestructura como código en **Terraform**.

La app expone endpoints de salud, métricas y validación de secretos para demostrar un flujo realista de despliegue cloud (serverless, escala a cero y gestión de secretos con Key Vault).

## Qué demuestra este proyecto

- API en Python con **FastAPI**
- Contenedor **Docker** multi-stage (usuario no root)
- Métricas con **Prometheus** (`prometheus_client`)
- Despliegue serverless en **Azure Container Apps** (`min_replicas = 0`)
- Gestión de secretos con **Azure Key Vault**
- Infraestructura como código con **Terraform**
- CI/CD con **GitHub Actions + OIDC** (tests, scan, push a GHCR y deploy a Azure Container Apps sin secretos estáticos)

## Estructura del repositorio

```text
.
├── app/
│   ├── src/
│   │   └── main.py              # API FastAPI (/healthz, /metrics, /secret-check)
│   └── tests/
│       └── test_main.py         # Tests con pytest
├── infra/
│   ├── versions.tf              # Versiones de Terraform/providers
│   ├── variables.tf             # Variables de entrada
│   ├── main.tf                  # Recursos de Azure
│   ├── outputs.tf               # Outputs útiles (URLs, nombres)
│   └── terraform.tfvars.example # Ejemplo de variables (sin secretos reales)
├── Dockerfile
├── requirements.txt
└── README.md
```

## Endpoints de la API

- `GET /healthz`: estado de salud y versión de la app (`APP_VERSION`)
- `GET /metrics`: métricas en formato Prometheus
- `GET /secret-check`: valida que `API_SECRET_KEY` está cargada (sin exponer el secreto)

## Ejecutar en local (Python)

### 1) Instalar dependencias

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 2) Ejecutar tests

```bash
python -m pytest -v
```

### 3) Levantar la API

```bash
export API_SECRET_KEY="demo-local-secret"
export APP_VERSION="1.0.0"
uvicorn app.src.main:app --host 0.0.0.0 --port 8000
```

### 4) Probar endpoints

```bash
curl http://localhost:8000/healthz
curl http://localhost:8000/metrics
curl http://localhost:8000/secret-check
```

## Ejecutar con Docker

```bash
docker build -t api-serverless:local .
docker run --rm -p 8000:8000 \
  -e API_SECRET_KEY="demo-local-secret" \
  -e APP_VERSION="1.0.0" \
  api-serverless:local
```

## Desplegar infraestructura con Terraform (Azure)

La infraestructura está en `infra/` y crea:

- Resource Group
- Log Analytics Workspace
- Container App Environment
- Azure Key Vault + secreto (`api-secret-key`)
- User Assigned Identity (UAI) para la Container App
- Role Assignment RBAC (`Key Vault Secrets User`) para leer el secreto
- Azure Container App (ingress público, puerto 8000, `min_replicas = 0`)

### Prerrequisitos

- Azure CLI (`az`) autenticado
- Terraform instalado
- Una imagen publicada en GHCR (en este proyecto se asume imagen **pública**)

Ejemplo de imagen:

```text
ghcr.io/<tu-owner>/api-serverless:latest
```

### 1) Login en Azure

```bash
az login
az account show
```

Si tienes varias suscripciones, selecciona la correcta:

```bash
az account set --subscription "<SUBSCRIPTION_ID>"
```

### 2) Preparar variables

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars
```

Edita `terraform.tfvars` y pon tu imagen real y un valor para `api_secret_value`.

### 3) Inicializar y desplegar

```bash
terraform init
terraform plan
terraform apply
```

### 4) Obtener URLs y probar la API

```bash
terraform output
terraform output -raw healthz_url
terraform output -raw metrics_url
terraform output -raw secret_check_url
```

Prueba rápida:

```bash
curl "$(terraform output -raw healthz_url)"
curl "$(terraform output -raw secret_check_url)"
```

### 5) Destruir recursos (recomendado al terminar)

```bash
terraform destroy
```

## Notas de seguridad y aprendizaje (importante)

- La imagen de GHCR se asume **pública** para simplificar el despliegue (no se configuran credenciales de registry en Terraform).
- El secreto `API_SECRET_KEY` se guarda en **Key Vault** y la Container App lo lee mediante una **identidad administrada (UAI)** con permiso RBAC `Key Vault Secrets User`.
- En este proyecto, el valor del secreto se pasa como variable `api_secret_value` para facilitar el aprendizaje. **Importante:** ese valor puede quedar guardado en el `terraform.tfstate`.
- No subas a Git archivos sensibles o de estado local:
  - `infra/terraform.tfvars`
  - `infra/.terraform/`
  - `*.tfstate` / `*.tfstate.*`

## CI/CD (GitHub Actions + OIDC)

El workflow está en `.github/workflows/ci_cd.yml` y hace:

- **PR / Push a `main`**: ejecuta tests (`pytest`)
- **Push a `main`**: construye la imagen Docker, la escanea con Trivy y la publica en GHCR
- **Push a `main` (deploy)**: inicia sesión en Azure con **OIDC** y actualiza la Container App con la imagen del commit (`sha-<commit>`)

### Configuración necesaria en GitHub (para deploy)

En `Settings > Secrets and variables > Actions` configura:

**Secrets**
- `AZURE_CLIENT_ID`
- `AZURE_TENANT_ID`
- `AZURE_SUBSCRIPTION_ID`

**Variables (opcional, si usas otros nombres)**
- `AZURE_RESOURCE_GROUP` (default: `rg-api-serverless-dev`)
- `AZURE_CONTAINERAPP_NAME` (default: `ca-api-serverless-dev`)

> Nota: para OIDC debes crear una identidad/app en Azure con federated credentials para GitHub Actions y darle permisos sobre el Resource Group/Container App.

## Siguientes pasos (ideas)

- Añadir entorno de staging/prod con variables separadas
- Mejorar observabilidad (alertas, dashboards, logs)
- Añadir validaciones de formato/lint (ruff/black) en CI
