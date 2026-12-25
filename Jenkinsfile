// Full pipeline: scan code, build, scan images, test, push to ECR, deploy.
pipeline {
  agent any
  options { disableConcurrentBuilds(); timestamps() }
  triggers { pollSCM('H/2 * * * *') }
  environment {
    ACCOUNT_ID = sh(returnStdout: true, script: 'docker run --rm --network host amazon/aws-cli sts get-caller-identity --query Account --output text').trim()
    REGISTRY_HOST = "${ACCOUNT_ID}.dkr.ecr.ap-southeast-1.amazonaws.com"
    REGISTRY = "${REGISTRY_HOST}/campussched"
    APP_HOST = '10.30.1.10'
    SONAR_URL = 'http://10.30.1.20:9000'
    TAG = "${BUILD_NUMBER}"
  }
  stages {
    stage('SonarQube scan') {
      steps {
        withCredentials([string(credentialsId: 'sonar-token', variable: 'SONAR_TOKEN')]) {
          sh '''docker run --rm -u "$(id -u):$(id -g)" -e SONAR_HOST_URL="$SONAR_URL" -e SONAR_TOKEN \
                -e SONAR_USER_HOME=/usr/src/.sonar -v "$PWD:/usr/src" sonarsource/sonar-scanner-cli -Dsonar.working.directory=/usr/src/.scannerwork'''
        }
      }
    }
    stage('Build images') {
      steps {
        withCredentials([file(credentialsId: 'app-env', variable: 'ENV_FILE')]) {
          sh 'install -m 600 "$ENV_FILE" .env && docker compose build'
        }
      }
    }
    stage('Trivy scan') {
      steps {
        sh '''for image in app solver; do
                docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy_cache:/root/.cache \
                  aquasec/trivy image --scanners vuln --severity CRITICAL --ignore-unfixed --exit-code 1 "$REGISTRY/$image:$TAG"
              done'''
      }
    }
    stage('UI tests') {
      steps {
        withCredentials([file(credentialsId: 'demo-sql', variable: 'DEMO_SQL'),
                         usernamePassword(credentialsId: 'test-login', usernameVariable: 'TEST_EMAIL', passwordVariable: 'TEST_PASSWORD')]) {
          sh '''HTTP_PORT=8088 docker compose -p citest up -d --no-build
                sleep 15
                docker compose -p citest exec -T db psql -q -U campussched -d campussched < "$DEMO_SQL"
                BASE_URL=http://localhost:8088 bash tests/run.sh'''
        }
      }
      post {
        always {
          sh 'HTTP_PORT=8088 docker compose -p citest down -v || true'
          junit allowEmptyResults: true, testResults: 'tests/results/*.xml'
        }
      }
    }
    stage('Push to ECR') {
      steps {
        sh '''docker run --rm --network host amazon/aws-cli ecr get-login-password --region ap-southeast-1 \
                | docker login -u AWS --password-stdin "$REGISTRY_HOST"
              for image in app solver migrate; do
                docker tag "$REGISTRY/$image:$TAG" "$REGISTRY/$image:latest"
                docker push -q "$REGISTRY/$image:$TAG"
                docker push -q "$REGISTRY/$image:latest"
              done'''
      }
    }
    stage('Deploy') {
      steps {
        sshagent(['app-ssh']) {
          sh '''git archive HEAD | ssh -o StrictHostKeyChecking=accept-new ubuntu@$APP_HOST 'tar -x -C ~/campussched'
                ssh ubuntu@$APP_HOST "cd ~/campussched && REGISTRY_HOST=$REGISTRY_HOST bash deploy/pull-and-run.sh"'''
        }
      }
    }
  }
  post { always { sh 'rm -f .env' } }
}
