# Lab 12: Extending the Jenkins Pipeline with SonarQube Cloud Quality Gates, JaCoCo Coverage & EC2 Deployment

This lab upgrades your Declarative Pipeline (`Jenkinsfile`) into a true **DevSecOps CI/CD Quality Gate Pipeline**. You will configure **JaCoCo** in `pom.xml` to calculate Java 21 test coverage, push analysis results to **SonarQube Cloud**, pause the pipeline with **`waitForQualityGate()`** until SonarQube Cloud sends back a pass/fail webhook verdict, and deploy the `.jar` to your **Test EC2 Server** only if the Quality Gate passes.

---

## Enhanced Pipeline Flow with Quality Gate

```text
[GitHub Repo] --(Webhook)--> [Jenkins Pipeline]
                                    |
                                    v
                   1. Checkout & Verify Environment
                                    |
                                    v
                   2. Compile, JUnit Tests & JaCoCo Coverage Report
                                    |
                                    v
                   3. SonarQube Cloud Static & Coverage Analysis
                                    |
                                    v
                   4. Quality Gate Check (waitForQualityGate) <--- [SonarCloud Webhook]

                        |                               |
                     (FAILED)                        (PASSED)

                        |                               |
                        v                               v
              [Abort Pipeline!]            5. Package JAR Artifact
                                                        |
                                                        v
                                           6. Deploy to Test EC2 via SSH
```

---

## Prerequisites

- **Jenkins Controller & Agent:** Ubuntu 24.04 EC2 with JDK 21 (`JDK-21`) and Maven (`Maven-System`) configured _(from Labs 02, 07, and 10)_.
- **Port `8080` Inbound Access:** Your Jenkins Controller EC2 Security Group must allow inbound TCP traffic on **Port `8080`** from `0.0.0.0/0` so SonarQube Cloud's webhook can reach Jenkins.
- **Test EC2 Instance:** Ubuntu 24.04 EC2 (`<TEST_EC2_PUBLIC_IP>`) with OpenJDK 21 JRE and `/home/ubuntu/app-deploy` ready _(from Lab 09)_.

---

## Part 1: Configure JaCoCo Code Coverage in `pom.xml` _(NEW)_

SonarQube Cloud does not run unit tests itself—it reads XML coverage reports generated during your Maven build. Add the **JaCoCo Maven Plugin** to `pom.xml` so `mvn test` generates `target/site/jacoco/jacoco.xml`.

Update your repository's **`pom.xml`** with the following configuration:

```xml
<project xmlns="http://apache.org"
         xmlns:xsi="http://w3.org"
         xsi:schemaLocation="http://apache.org http://apache.org">
    <modelVersion>4.0.0</modelVersion>

    <groupId>com.example.ci</groupId>
    <artifactId>simple-maven-app</artifactId>
    <version>1.0.0</version>

    <properties>
        <maven.compiler.source>21</maven.compiler.source>
        <maven.compiler.target>21</maven.compiler.target>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
        <!-- Tell SonarQube Cloud where to find the JaCoCo XML report -->
        <sonar.coverage.jacoco.xmlReportPaths>${project.basedir}/target/site/jacoco/jacoco.xml</sonar.coverage.jacoco.xmlReportPaths>
    </properties>

    <dependencies>
        <dependency>
            <groupId>org.junit.jupiter</groupId>
            <artifactId>junit-jupiter</artifactId>
            <version>5.10.2</version>
            <scope>test</scope>
        </dependency>
    </dependencies>

    <build>
        <plugins>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-surefire-plugin</artifactId>
                <version>3.2.5</version>
            </plugin>

            <!-- JaCoCo Plugin for Java 21 Code Coverage -->
            <plugin>
                <groupId>org.jacoco</groupId>
                <artifactId>jacoco-maven-plugin</artifactId>
                <version>0.8.12</version>
                <executions>
                    <execution>
                        <id>prepare-agent</id>
                        <goals>
                            <goal>prepare-agent</goal>
                        </goals>
                    </execution>
                    <execution>
                        <id>report</id>
                        <phase>test</phase>
                        <goals>
                            <goal>report</goal>
                        </goals>
                    </execution>
                </executions>
            </plugin>
        </plugins>
    </build>
</project>
```

_(Note: JaCoCo `0.8.12` or newer is required for full Java 21 bytecode support)._

---

## Part 2: Set Up SonarQube Cloud Organization, Project, Token & Webhook

### 1. Create Organization, Project & Access Token

1. Log into [SonarQube Cloud](https://sonarcloud.io) using **With GitHub**.
2. Create a new organization (**`+`** > **Create new organization** > Free plan) and note your **Organization Key** (`<YOUR_SONARCLOUD_ORG_KEY>`).
3. Create a project manually (**`+`** > **Analyze new project** > **create a project manually**):
   - **Project display name:** `simple-maven-app`
   - **Project key:** `simple-maven-app`
   - **Visibility:** `Public`
4. Generate an access token under **My Account** (top-right avatar) > **Security** > **Generate Tokens** (name it `jenkins-sonarcloud-token`) and copy it.

### 2. Configure the SonarQube Cloud Webhook _(Required for `waitForQualityGate`)_

To notify Jenkins immediately when background analysis finishes, add a webhook in SonarQube Cloud:

1. Open your project **`simple-maven-app`** in SonarQube Cloud.
2. In the left sidebar, navigate to **Administration** > **Webhooks**.
3. Click **Create** and configure:
   - **Name:** `Jenkins Quality Gate Webhook`
   - **URL:**
     ```text
     http://<JENKINS_PUBLIC_IP>:8080/sonarqube-webhook/
     ```
     _(Important: Include the trailing slash `/` after `sonarqube-webhook`)_
   - **Secret:** _(Leave blank unless configuring webhook secrets in Jenkins)_
4. Click **Create**.

---

## Part 3: Configure Plugins & Credentials in Jenkins

### 1. Install Plugins

Under **Manage Jenkins** > **Plugins** > **Available plugins**, install:

- **`SonarQube Scanner`**
- **`SSH Agent`**

### 2. Add Credentials

Under **Manage Jenkins** > **Credentials** > **System** > **Global credentials**, ensure you have:

- **`sonarcloud-token`** (`Secret text` containing your SonarQube Cloud token)
- **`test-ec2-ssh-key`** (`SSH Username with private key` for username `ubuntu` and your Test EC2 `.pem` key)

### 3. Configure SonarQube Server in Jenkins System Settings

1. Navigate to **Manage Jenkins** > **System** > **SonarQube servers**.
2. Check **Environment variables**, click **Add SonarQube**, and enter:
   - **Name:** `SonarCloud`
   - **Server URL:** `https://sonarcloud.io`
   - **Server authentication token:** Select `sonarcloud-token`
3. Click **Save**.

---

## Part 4: Update `Jenkinsfile` with Quality Gate & EC2 Deployment

Replace the contents of **`Jenkinsfile`** in your GitHub repository with the complete pipeline below. Update **`SONAR_ORG`**, **`SONAR_PROJECT_KEY`**, and **`TEST_EC2_IP`** with your specific values:

```groovy
pipeline {
    // Run on your Ubuntu 24.04 EC2 Build Agent (or use 'agent any')
    agent {
        label 'maven-jdk21-agent'
    }

    tools {
        jdk 'JDK-21'
        maven 'Maven-System'
    }

    environment {
        APP_NAME          = 'simple-maven-app'
        APP_VERSION       = '1.0.0'
        // SonarQube Cloud Configuration
        SONAR_ORG         = '<YOUR_SONARCLOUD_ORG_KEY>'
        SONAR_PROJECT_KEY = 'simple-maven-app'
        // Target Test EC2 Configuration
        TEST_EC2_USER     = 'ubuntu'
        TEST_EC2_IP       = '<TEST_EC2_PUBLIC_IP>'
        DEPLOY_DIR        = '/home/ubuntu/app-deploy'
    }

    stages {
        stage('1. Checkout & Verify') {
            steps {
                echo "Starting DevSecOps Pipeline for ${APP_NAME} v${APP_VERSION} (Build #${env.BUILD_NUMBER})"
                sh 'java -version'
                sh 'mvn -version'
            }
        }

        stage('2. Unit Tests & JaCoCo Coverage') {
            steps {
                echo 'Running JUnit 5 tests and generating JaCoCo XML coverage report...'
                // 'mvn clean test' triggers both Surefire tests and JaCoCo report generation
                sh 'mvn clean test'
            }
        }

        stage('3. SonarQube Cloud Analysis') {
            steps {
                echo 'Uploading source code, JUnit results, and JaCoCo coverage to SonarQube Cloud...'
                withSonarQubeEnv('SonarCloud') {
                    sh """
                        mvn org.sonarsource.scanner.maven:sonar-maven-plugin:sonar \
                          -Dsonar.organization=${SONAR_ORG} \
                          -Dsonar.projectKey=${SONAR_PROJECT_KEY}
                    """
                }
            }
        }

        stage('4. Quality Gate Verification') {
            steps {
                echo 'Waiting for SonarQube Cloud Quality Gate result via webhook...'
                // Pauses pipeline safely without consuming heavy agent threads until webhook arrives
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('5. Package JAR Artifact') {
            steps {
                echo 'Quality Gate PASSED! Packaging JAR artifact...'
                sh 'mvn package -DskipTests'
            }
        }

        stage('6. Deploy to Test EC2 Server') {
            steps {
                echo "Deploying \${APP_NAME}-\({APP_VERSION}.jar to Test EC2 (\){TEST_EC2_IP})..."
                sshagent(credentials: ['test-ec2-ssh-key']) {
                    sh """
                        ssh -o StrictHostKeyChecking=no \${TEST_EC2_USER}@\({TEST_EC2_IP} 'mkdir -p\){DEPLOY_DIR}'
                        scp -o StrictHostKeyChecking=no target/*.jar \${TEST_EC2_USER}@\({TEST_EC2_IP}:\){DEPLOY_DIR}/
                        ssh -o StrictHostKeyChecking=no \({TEST_EC2_USER}@\){TEST_EC2_IP} '
                            cd \${DEPLOY_DIR}
                            pkill -f "\({APP_NAME}-\){APP_VERSION}.jar" || true
                            java -jar \({APP_NAME}-\){APP_VERSION}.jar > app.log 2>&1
                            cat app.log
                        '
                    """
                }
            }
        }
    }

    post {
        always {
            junit 'target/surefire-reports/*.xml'
        }
        success {
            archiveArtifacts artifacts: 'target/*.jar', fingerprint: true
            echo 'DevSecOps CI/CD Pipeline Passed Quality Gate and Deployed Successfully!'
        }
        failure {
            echo 'Pipeline Aborted or Failed! Check SonarQube Quality Gate status or Console Output.'
        }
        cleanup {
            cleanWs()
        }
    }
}
```

Commit and push both `pom.xml` and `Jenkinsfile` to your `main` branch.

---

## Part 5: Run & Verify Coverage, Quality Gate, and Deployment

1. **Trigger the Pipeline:** Run **Build Now** on `maven-declarative-pipeline` (or let your GitHub Webhook trigger it automatically).
2. **Observe Stage 4 (`Quality Gate Verification`):**
   - In Jenkins **Console Output**, notice how `waitForQualityGate` pauses with `Checking status of SonarQube task '...' on server 'SonarCloud'` and resumes immediately once SonarQube Cloud sends the webhook payload (`Quality gate status: OK`).
3. **Inspect JaCoCo Coverage in SonarQube Cloud:**
   - Open your project **`simple-maven-app`** on SonarQube Cloud.
   - Verify the **Coverage** metric now displays an exact percentage (e.g., `66.7%` or `80.0%`) rather than `-` or `0.0%`, and click into `App.java` under the **Code** tab to see green/red line-by-line coverage highlights.
4. **Verify Live Deployment:**
   - Confirm Stages 5 and 6 completed in Jenkins and verify `/home/ubuntu/app-deploy/app.log` on your Test EC2 instance.

---

## Part 6: Test Quality Gate Failure Blocking _(Optional Experiment)_

Verify that bad code cannot reach your Test EC2 server:

1. Add a new untested method with a deliberate bug/code smell (such as hardcoded credentials or an empty `catch` block) in `App.java` without writing a corresponding unit test in `AppTest.java`.
2. Push the commit to GitHub.
3. Observe **Stage 4 (`Quality Gate Verification`)** turn **Red** (`Quality gate status: ERROR`), aborting the pipeline before Stage 5 (`Package`) and Stage 6 (`Deploy to Test EC2`) ever execute.

---

## Troubleshooting

- **`waitForQualityGate` Hangs Until Timeout:**
  - Verify your Jenkins Controller EC2 Security Group allows inbound TCP **Port `8080`** from `0.0.0.0/0`.
  - Check **SonarQube Cloud** > **Administration** > **Webhooks** > **Recent Deliveries** to ensure the URL ends with `/sonarqube-webhook/` (including trailing slash) and returned `200 OK`.
- **Coverage Shows `0.0%` in SonarQube Cloud:**
  - Ensure `mvn clean test` runs _before_ `mvn ... sonar:sonar` so `target/site/jacoco/jacoco.xml` exists on disk when the scanner runs.
  - Confirm `jacoco-maven-plugin` version is `0.8.12` or higher for JDK 21 compatibility.
