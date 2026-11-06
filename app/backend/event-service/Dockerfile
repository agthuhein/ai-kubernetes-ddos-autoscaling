# syntax=docker/dockerfile:1
# =============================================================================
# SeatSurge event-service - small multi-arch image (linux/amd64, linux/arm64)
#   Stage 1 build : compile the jar (runs on the build machine's own CPU)
#   Stage 2 jre   : jlink -> minimal Java runtime with only the modules we need
#   Stage 3 final : distroless base + minimal runtime + app (no shell, non-root)
# =============================================================================

# ---- Stage 1: build the jar -------------------------------------------------
# --platform=$BUILDPLATFORM: Java bytecode is the same on every CPU, so build
# natively once instead of under emulation for each target architecture.
FROM --platform=$BUILDPLATFORM maven:3.9-eclipse-temurin-25 AS build
WORKDIR /src

# 1) dependencies first -> cached until pom.xml changes
COPY pom.xml .
RUN --mount=type=cache,target=/root/.m2 mvn -B -q dependency:go-offline

# 2) then the source code
COPY src ./src
RUN --mount=type=cache,target=/root/.m2 mvn -B -q package -DskipTests \
 && cp target/*.jar app.jar

# 3) split the jar into Spring Boot layers (dependencies / loader / app code)
RUN java -Djarmode=tools -jar app.jar extract --layers --launcher --destination /extracted


# ---- Stage 2: minimal Java runtime (jlink) ----------------------------------
# Runs once per target architecture (amd64 / arm64).
FROM eclipse-temurin:25-jdk AS jre

# Only the Java modules Spring Boot, Hibernate, MySQL driver and Micrometer use.
RUN jlink \
      --add-modules java.base,java.compiler,java.desktop,java.instrument,java.logging,java.management,java.naming,java.net.http,java.prefs,java.rmi,java.scripting,java.security.jgss,java.security.sasl,java.sql,java.xml,jdk.charsets,jdk.jfr,jdk.management,jdk.unsupported,jdk.zipfs \
      --strip-debug \
      --no-man-pages \
      --no-header-files \
      --compress=zip-6 \
      --output /javaruntime


# ---- Stage 3: final image ---------------------------------------------------
# distroless/java-base: glibc, zlib, CA certificates, timezone data - no shell,
# no package manager. ":nonroot" = runs as an unprivileged user (uid 65532).
FROM gcr.io/distroless/java-base-debian12:nonroot

ENV JAVA_HOME=/opt/java
COPY --from=jre /javaruntime /opt/java

WORKDIR /app
# Layers ordered from "changes least" to "changes most" -> better caching
COPY --from=build /extracted/dependencies/          ./
COPY --from=build /extracted/spring-boot-loader/    ./
COPY --from=build /extracted/snapshot-dependencies/ ./
COPY --from=build /extracted/application/           ./

EXPOSE 8080 9090

# MaxRAMPercentage: size the heap from the container's memory limit
# ExitOnOutOfMemoryError: crash fast -> Kubernetes restarts the pod
ENTRYPOINT ["/opt/java/bin/java", \
            "-XX:MaxRAMPercentage=75", \
            "-XX:+ExitOnOutOfMemoryError", \
            "org.springframework.boot.loader.launch.JarLauncher"]
