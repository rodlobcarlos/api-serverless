# Build a minimal Python 3.12 image with required dependencies
FROM python:3.12-slim as builder

WORKDIR /app


#RUN apt-get update && apt-get install -y --no-install-recommends \
#    gcc=* \
#    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

# Create a final image with only the necessary files and dependencies
FROM python:3.12-slim as final

# Actualizar paquetes de seguridad
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*

# Create a non-root user and group for running the application
RUN apt-get update && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd -g 10001 appgroup \
    && useradd -u 10001 -g appgroup -s /usr/sbin/nologin -m appuser

WORKDIR /app

# Copy the installed dependencies from the builder stage and the application code
COPY --from=builder /home/appuser/.local /home/appuser/.local
COPY --chown=10001:10001 . .

# Configure enviroment variables and path
ENV PATH="/home/appuser/.local/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

# Change to user without root permissions
USER 10001

EXPOSE 8000

CMD [ "uvicorn", "app.src.main", "--host", "0.0.0.0", "--port", "8000" ]