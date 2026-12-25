#!/usr/bin/env bash
# Runs on the CI server as ubuntu. Sets up SonarQube and Jenkins completely from code.
# Expects ~/secrets/app.env and ~/secrets/demo.sql. Passwords are written to ~/credentials.txt.
set -euo pipefail
APP_HOST=10.30.1.10
REPO=git@github.com:DBxHamza/CampusSched-DevOps-Muntaha.git
cred() { grep "^$1=" ~/credentials.txt | cut -d= -f2-; }
touch ~/credentials.txt; chmod 600 ~/credentials.txt
for k in JENKINS_ADMIN_PASSWORD SONAR_ADMIN_PASSWORD; do
  cred $k >/dev/null || echo "$k=Cs1!$(openssl rand -hex 10)" >> ~/credentials.txt
done

echo "== SonarQube"
for _ in $(seq 1 60); do curl -fs localhost:9000/api/system/status | grep -q '"UP"' && break; sleep 3; done
curl -s -u admin:admin -X POST localhost:9000/api/users/change_password \
  --data-urlencode login=admin --data-urlencode previousPassword=admin \
  --data-urlencode "password=$(cred SONAR_ADMIN_PASSWORD)" >/dev/null || true
TOKEN=$(curl -fs -u "admin:$(cred SONAR_ADMIN_PASSWORD)" -X POST localhost:9000/api/user_tokens/generate \
  -d name="jenkins-$(date +%s)" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
test -n "$TOKEN"

echo "== Keys"
[ -f ~/secrets/github_deploy ] || ssh-keygen -q -t ed25519 -N "" -C jenkins-github -f ~/secrets/github_deploy
[ -f ~/secrets/app_ssh ] || ssh-keygen -q -t ed25519 -N "" -C jenkins-deploy -f ~/secrets/app_ssh
ssh -o StrictHostKeyChecking=accept-new ubuntu@$APP_HOST \
  "grep -qF '$(cat ~/secrets/app_ssh.pub)' ~/.ssh/authorized_keys || echo '$(cat ~/secrets/app_ssh.pub)' >> ~/.ssh/authorized_keys"

echo "== Jenkins plugins"
sudo systemctl stop jenkins
[ -f ~/plugin-manager.jar ] || curl -fsSL -o ~/plugin-manager.jar \
  "$(curl -fs https://api.github.com/repos/jenkinsci/plugin-installation-manager-tool/releases/latest | grep -o 'https://[^"]*\.jar' | head -1)"
sudo java -jar ~/plugin-manager.jar --war /usr/share/java/jenkins.war -d /var/lib/jenkins/plugins --plugins \
  workflow-aggregator git configuration-as-code job-dsl credentials-binding plain-credentials \
  ssh-agent ssh-credentials junit timestamper pipeline-stage-view >/dev/null

echo "== Jenkins configuration"
indent() { sed 's/^/              /' "$1"; }
CASC=$(mktemp)
cat > "$CASC" <<YAML
jenkins:
  securityRealm:
    local:
      allowsSignup: false
      users:
        - id: admin
          password: "$(cred JENKINS_ADMIN_PASSWORD)"
  authorizationStrategy:
    loggedInUsersCanDoAnything:
      allowAnonymousRead: false
  numExecutors: 2
security:
  gitHostKeyVerificationConfiguration:
    sshHostKeyVerificationStrategy: acceptFirstConnectionStrategy
credentials:
  system:
    domainCredentials:
      - credentials:
          - string: { id: sonar-token, secret: "$TOKEN" }
          - file: { id: app-env, fileName: app.env, secretBytes: "$(base64 -w0 ~/secrets/app.env)" }
          - file: { id: demo-sql, fileName: demo.sql, secretBytes: "$(base64 -w0 ~/secrets/demo.sql)" }
          - usernamePassword:
              id: test-login
              username: "demo@example.com"
              password: "$(cred TEST_PASSWORD || true)"
          - basicSSHUserPrivateKey:
              id: github
              username: git
              privateKeySource:
                directEntry:
                  privateKey: |
$(sed 's/^/                    /' ~/secrets/github_deploy)
          - basicSSHUserPrivateKey:
              id: app-ssh
              username: ubuntu
              privateKeySource:
                directEntry:
                  privateKey: |
$(sed 's/^/                    /' ~/secrets/app_ssh)
jobs:
  - script: |
      pipelineJob('campussched') {
        definition {
          cpsScm {
            scm {
              git {
                remote { url('$REPO'); credentials('github') }
                branch('*/main')
              }
            }
            scriptPath('Jenkinsfile')
          }
        }
      }
YAML
sudo install -o jenkins -g jenkins -m 600 "$CASC" /var/lib/jenkins/casc.yaml; rm "$CASC"
sudo mkdir -p /etc/systemd/system/jenkins.service.d
printf '[Service]\nEnvironment="CASC_JENKINS_CONFIG=/var/lib/jenkins/casc.yaml"\nEnvironment="JAVA_OPTS=-Djava.awt.headless=true -Djenkins.install.runSetupWizard=false -Xmx1g"\n' \
  | sudo tee /etc/systemd/system/jenkins.service.d/override.conf >/dev/null
sudo chown -R jenkins:jenkins /var/lib/jenkins/plugins
sudo systemctl daemon-reload
sudo systemctl restart jenkins
for _ in $(seq 1 60); do curl -fs -o /dev/null localhost:8080/login && break; sleep 3; done
curl -s -u "admin:$(cred JENKINS_ADMIN_PASSWORD)" localhost:8080/job/campussched/api/json | head -c 200; echo
