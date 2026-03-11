# OTel Tracing Demo

Zero-code OpenTelemetry instrumentation for Java Spring Boot apps on Kubernetes.

## Architecture

```
curl ──→ Consumer (SB2/JDK8) ──WebClient──→ Provider (SB3/JDK21)
               │                                    │
          OTel Agent                            OTel Agent
               │                                    │
               ▼                                    ▼
             OTel Collector ◄───────────────────────┘
               │
               ▼
           Jaeger UI
```

**Consumer** (Spring Boot 2 / JDK 8) calls **Provider** (Spring Boot 3 / JDK 21) via WebFlux `WebClient`. Both services are instrumented with the OTel Java Agent — zero application code changes required.

## Prerequisites

- [Docker](https://docs.docker.com/get-docker/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [k3d](https://k3d.io/) (lightweight Kubernetes in Docker)

## Quick Start

```bash
./deploy.sh
```

This will:
1. Create a k3d cluster (`otel-demo`)
2. Build and import Docker images
3. Deploy all services to Kubernetes
4. Set up port-forwarding
5. Run a test request

## How to Test

### Send a request

```bash
curl http://localhost:8080/api/greet?name=OpenTelemetry
```

Expected response:

```json
{
  "message": "Greeting from consumer for OpenTelemetry",
  "from": "consumer",
  "provider_response": {
    "message": "Hello, OpenTelemetry!",
    "from": "provider",
    "timestamp": "2024-01-01T00:00:00Z"
  }
}
```

### View traces in Jaeger

1. Open [http://localhost:16686](http://localhost:16686)
2. Select service **consumer** or **provider**
3. Click **Find Traces**
4. Click on a trace to see the full distributed call chain

## Dockerfile Comparison: Before vs After OTel

The entire point of this demo is how minimal the change is. Here's the diff:

### Before (`Dockerfile.original`)

```dockerfile
FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=build /app/target/*.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
```

### After (`Dockerfile`)

```dockerfile
FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=build /app/target/*.jar app.jar

# --- OTel Java Agent (the ONLY difference) ---
ADD https://github.com/open-telemetry/opentelemetry-java-instrumentation/releases/download/v2.12.0/opentelemetry-javaagent.jar /opt/otel/opentelemetry-javaagent.jar
ENV JAVA_TOOL_OPTIONS="-javaagent:/opt/otel/opentelemetry-javaagent.jar"
# --- End OTel ---

EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
```

**That's it.** Two lines added. No application code changes. The OTel Java Agent automatically instruments Spring Boot, WebClient, and HTTP frameworks.

## Cleanup

```bash
./cleanup.sh
```

## Key Points: OTel Java Agent Zero-Code Instrumentation

- **Zero application code changes** — tracing is added entirely at the infrastructure level
- **Java Agent mechanism** — the OTel agent uses `-javaagent` JVM flag to instrument bytecode at class load time
- **Automatic context propagation** — trace context is automatically propagated across HTTP calls (including WebClient)
- **Configuration via environment variables** — service name, exporter endpoint, and pipeline config are all set in K8s manifests
- **Works across Java versions** — same agent works with both JDK 8 (Consumer) and JDK 21 (Provider)
- **Works across Spring Boot versions** — automatically detects and instruments Spring Boot 2.x and 3.x
- **Minimal Dockerfile diff** — the only change is downloading the agent JAR and setting `JAVA_TOOL_OPTIONS`
