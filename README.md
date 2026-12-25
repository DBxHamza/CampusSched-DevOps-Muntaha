# CampusSched DevOps: demo edition

DevOps semester project built around **CampusSched AI**, a university timetable application. This archive contains the **complete DevOps setup** and a **reduced demo version of the application**: the sign-in page and a small backend that checks the login against the PostgreSQL database. The full timetable application is not included.

## What the demo application contains
| Tier | Included | Not included |
|---|---|---|
| Presentation | Sign-in page and a signed-in page (Next.js) | All other pages |
| Application | `POST /api/auth/login` (checks the database), `POST /api/auth/logout` | All other API routes |
| Data | PostgreSQL with one `User` table and one demo user | All other tables and data |
| Solver service | A stub with `/health` | The timetable solver |

**Demo login:** `demo@example.com` / `DemoLogin2026` (created by `app/prisma/constraints.sql`).
Passwords are stored as scrypt hashes, and the session is a signed, HTTP-only cookie.

The DevOps files (Docker, Kubernetes, Terraform, Ansible, Jenkins, tests, monitoring) are the same ones used for the real application.

## Flow
```
Laptop --git push--> GitHub --> GitHub Actions (build, Trivy, UI tests)
  |                      |
  | terraform            | Jenkins polls main every 2 minutes
  v                      v
3 EC2 servers       CI server: SonarQube -> build -> Trivy -> UI tests -> push to Amazon ECR
                           |                                                     |
                           | ssh + deploy script                                  | pulled by
                           v                                                      v
                     App server: Docker Compose + Minikube                   ECS Fargate
                           ^
                           | metrics every 15 s
                     Monitoring server: Prometheus + Grafana
```

## Run it on one machine (needs Docker)
Create a file `.env` next to `docker-compose.yml`:
```
POSTGRES_PASSWORD=choose-a-password
AI_SERVICE_KEY=choose-a-key
FIELD_ENCRYPTION_KEY=choose-a-long-random-string
NEXT_PUBLIC_SUPABASE_URL=
NEXT_PUBLIC_SUPABASE_ANON_KEY=
HTTP_PORT=8080
```
(The two Supabase lines belong to the full application; leave them empty.) Then:
```
docker compose up -d --build
```
Open http://localhost:8080 and sign in with the demo login.

## Tools and files
| Area | Tools | Files |
|---|---|---|
| Containers | Docker, Docker Compose, Nginx | `docker-compose.yml`, `app/Dockerfile`, `app/ai-service/Dockerfile`, `proxy/nginx.conf` |
| Orchestration | Kubernetes, Minikube | `k8s/`, `deploy/pull-and-run.sh` |
| Cloud and infrastructure as code | AWS EC2, ECR, ECS, Terraform | `terraform/` |
| Configuration management | Ansible | `ansible/setup.yml` |
| CI/CD | Jenkins, GitHub Actions | `Jenkinsfile`, `ci/`, `.github/workflows/ci.yml` |
| Testing | Playwright, Selenium, Pylenium | `tests/` |
| DevSecOps | SonarQube, Trivy | `sonar-project.properties`, `Jenkinsfile` |
| Monitoring | Prometheus, Grafana, cAdvisor, Nginx exporter | `monitoring/` |

