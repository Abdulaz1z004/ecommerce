# E-commerce REST API

Production-style e-commerce backend built step by step with Spring Boot.

**Stack (so far):** Java 25 · Spring Boot 4.2 · PostgreSQL 18 · Docker Compose · Maven

## Run locally

Prerequisites: JDK 25, Docker Desktop.

1. Create your local env file and set a password:
   ```bash
   cp .env.example .env              # Windows PowerShell: Copy-Item .env.example .env
   ```
2. Start PostgreSQL:
   ```bash
   docker compose up -d
   ```
3. Run the application:
   ```bash
   ./mvnw spring-boot:run            # Windows: .\mvnw spring-boot:run
   ```
4. Check health: http://localhost:8080/actuator/health → `{"status":"UP"}`