# syntax=docker/dockerfile:1
# =============================================================================
# SeatSurge booking-service - small multi-arch image (linux/amd64, linux/arm64)
# Same recipe as event-service:
#   Stage 1 build : compile the jar (runs on the build machine's own CPU)
#   Stage 2 jre   : jlink -> minimal Java runtime with only the modules we need
#   Stage 3 final : distroless base + minimal runtime + app (no shell, non-root)
# =============================================================================

# ---- Stage 1: build the jar -------------------------------------------------
FROM --platform=$BUILDPLATFORM maven:3.9-eclipse-temurin-25 AS build
WORKDIR /src

COPY pom.xml .
RUN --mount=type=cache,target=/root/.m2 mvn -B -q dependency:go-offline

COPY src ./src
RUN --mount=type=cache,target=/root/.m2 mvn -B -q package -DskipTests \
 && cp target/*.jar app.jar

RUN java -Djarmode=tools -jar app.jar extract --layers --launcher --destination /extracted


# ---- Stage 2: minimal Java runtime (jlink) ----------------------------------
FROM eclipse-temurin:25-jdk AS jre

# java.net.http: the HTTP client used to call event-service
RUN jlink \
      --add-modules java.base,java.compiler,java.desktop,java.instrument,java.logging,java.management,java.naming,java.net.http,java.prefs,java.rmi,java.scripting,java.security.jgss,java.security.sasl,java.sql,java.xml,jdk.charsets,jdk.jfr,jdk.management,jdk.unsupported,jdk.zipfs \
      --strip-debug \
      --no-man-pages \
      --no-header-files \
      --compress=zip-6 \
      --output /javaruntime


# ---- Stage 3: final image ---------------------------------------------------
FROM gcr.io/distroless/java-base-debian12:nonroot

ENV JAVA_HOME=/opt/java
COPY --from=jre /javaruntime /opt/java

WORKDIR /app
COPY --from=build /extracted/dependencies/          ./
COPY --from=build /extracted/spring-boot-loader/    ./
COPY --from=build /extracted/snapshot-dependencies/ ./
COPY --from=build /extracted/application/           ./

EXPOSE 8080 9090

ENTRYPOINT ["/opt/java/bin/java", \
            "-XX:MaxRAMPercentage=75", \
            "-XX:+ExitOnOutOfMemoryError", \
            "org.springframework.boot.loader.launch.JarLauncher"]
