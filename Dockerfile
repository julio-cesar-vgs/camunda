# syntax=docker/dockerfile:1.4

# Stage 1: Construir a aplicação com gradle
FROM eclipse-temurin:21-jdk-alpine AS builder
WORKDIR /app

# 1. Copia apenas os arquivos necessários para baixar as dependências primeiro.
COPY gradle/ gradle/
COPY gradlew build.gradle.kts settings.gradle.kts ./
RUN sed -i 's/\r$//' gradlew

# 2. Baixa dependências com cache do BuildKit (muito mais rápido em rebuilds)
RUN --mount=type=cache,target=/root/.gradle \
    ./gradlew dependencies --no-daemon || true

# 3. Copia o código fonte e faz o build final
COPY src/ src/
RUN --mount=type=cache,target=/root/.gradle \
    ./gradlew bootJar --no-daemon -x test

# Stage 2: Rodar a aplicação usando uma imagem JRE Alpine (mais leve e rápida)
FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY --from=builder /app/build/libs/*.jar app.jar
EXPOSE 8080

# 3. Adiciona flags na JVM para otimizar a velocidade de inicialização:
# -XX:TieredStopAtLevel=1 : Reduz o tempo de compilação JIT no start (excelente para ambiente local)
# -noverify : Pula a verificação de bytecode (descontinuado em versões recentes mas ajuda se suportado)
# -Djava.security.egd=file:/dev/./urandom : Gera entropia mais rápido, evitando travamentos no start
ENTRYPOINT ["java", "-XX:TieredStopAtLevel=1", "-Xverify:none", "-Djava.security.egd=file:/dev/./urandom", "-jar", "app.jar"]