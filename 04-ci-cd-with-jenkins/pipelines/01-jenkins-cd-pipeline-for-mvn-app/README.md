# Lab: End-to-End Jenkins CD Pipeline — Maven Build Agent, SonarQube Cloud Review & Test EC2 Deployment

This lab guides you through building a complete **Continuous Integration & Continuous Deployment (CI/CD)** pipeline on **Amazon EC2 (Ubuntu 24.04 + JDK 21)**. You will register a dedicated **EC2 Build Agent** to handle **Apache Maven** compilation and testing, integrate **SonarQube Cloud** for automated static code analysis and Quality Gate enforcement, and automatically deploy the packaged `.jar` artifact over **SSH** to a separate **Test EC2 Instance**.

---

## Multi-Node Architecture Overview

```text
[GitHub Repo] --(Webhook)--> [EC2 #1: Jenkins Controller]
                                      |
                         (SSH Agent Connection)
                                      v
                        [EC2 #2: Maven Build Agent]  <-- Runs Git, Maven & SonarScanner
                                      |
                        (SonarQube Cloud Quality Gate)
                                      |
                         (SSH / SCP Deployment)
                                      v
                        [EC2 #3: Test Environment]   <-- Runs Packaged JAR (JRE 21)
```

---

## Prerequisites

- **EC2 #1 (`jenkins-controller`):** Running Ubuntu 24.04 + OpenJDK 21 + Jenkins LTS (`http://<CONTROLLER_PUBLIC_IP>:8080`) with **Port `8080`** open to `0.0.0.0/0` in its Security Group.
- **GitHub Account:** With a repository (`maven-cd-pipeline-demo`) and a Personal Access Token stored in Jenkins Credentials (`github-pat-cred`).
- **SonarQube Cloud Account:** Free account connected to GitHub.
- **AWS Console Access:** Permissions to launch two additional Ubuntu 24.04 EC2 instances (**EC2 #2** for the Build Agent and **EC2 #3** for the Test Environment).

---

## Part 1: Provision & Add the Maven Build Agent (EC2 #2)

Offload CPU- and memory-intensive Maven builds from the Jenkins Controller onto a dedicated worker node.

### 1. Launch the Agent EC2 Instance

1. In the **AWS Management Console**, go to **EC2** > **Launch instances**.
2. Configure the instance:
   - **Name:** `jenkins-maven-agent`
   - **AMI:** `Ubuntu Server 24.04 LTS (HVM)`
   - **Instance type:** `t3.medium` (2 vCPUs, 4 GB RAM)
   - **Key pair:** Select or create an SSH key pair (`maven-agent-key.pem`)
   - **Security Group:** Allow inbound **SSH (Port 22)** from `0.0.0.0/0` (or your Controller's IP)
3. Click **Launch instance** and note its **Public IPv4 Address** (`<AGENT_PUBLIC_IP>`).

### 2. Install OpenJDK 21, Git & Maven on the Agent

Connect to `jenkins-maven-agent` via SSH and install the required build tools:

```bash
chmod 400 maven-agent-key.pem
ssh -i "maven-agent-key.pem" ubuntu@<AGENT_PUBLIC_IP>

sudo apt update
sudo apt install -y fontconfig openjdk-21-jdk git maven

java -version
mvn -version
git --version

mkdir -p /home/ubuntu/jenkins-agent
```

### 3. Store Agent SSH Key & Register Node in Jenkins

1. On the **Jenkins Controller** (`http://<CONTROLLER_PUBLIC_IP>:8080`), go to **Manage Jenkins** > **Credentials** > **System** > **Global credentials** > **+ Add Credentials**:
   - **Kind:** `SSH Username with private key`
   - **ID:** `maven-agent-ssh-key`
   - **Username:** `ubuntu`
   - **Private Key:** Select **Enter directly**, click **Add**, and paste the entire contents of `maven-agent-key.pem`.
   - Click **Create**.
2. Navigate to **Manage Jenkins** > **Nodes** > **+ New Node**:
   - **Node name:** `ubuntu24-maven-agent`
   - Select **Permanent Agent** and click **Create**.
3. Configure the node fields:
   - **Number of executors:** `2`
   - **Remote root directory:** `/home/ubuntu/jenkins-agent`
   - **Labels:** `maven-agent`
   - **Usage:** `Only build jobs with label expressions matching this node`
   - **Launch method:** `Launch agents via SSH`
     - **Host:** `<AGENT_PUBLIC_IP>`
     - **Credentials:** `ubuntu (maven-agent-ssh-key)`
     - **Host Key Verification Strategy:** `Non verifying Verification Strategy`
4. Click **Save**, open **`ubuntu24-maven-agent`** > **Log**, and verify it reports **`Agent successfully connected and online`**.

---

## Part 2: Provision the Test Environment Server (EC2 #3)

Launch a lightweight runtime server where Jenkins will deploy and execute the compiled `.jar`.

### 1. Launch the Test EC2 Instance

1. In the **AWS Management Console**, launch a third EC2 instance:
   - **Name:** `app-test-server`
   - **AMI:** `Ubuntu Server 24.04 LTS (HVM)`
   - **Instance type:** `t3.micro`
   - **Key pair:** Select or create `test-env-key.pem`
   - **Security Group:** Allow inbound **SSH (Port 22)** (and **Port 8081** if testing a web endpoint)
2. Note its **Public IPv4 Address** (`<TEST_EC2_PUBLIC_IP>`).

### 2. Install JRE 21 & Create Deployment Folder

SSH into `app-test-server` and set up the runtime directory:

```bash
chmod 400 test-env-key.pem
ssh -i "test-env-key.pem" ubuntu@<TEST_EC2_PUBLIC_IP>

sudo apt update
sudo apt install -y openjdk-21-jre-headless
java -version

mkdir -p /home/ubuntu/app-deploy
```

### 3. Store Test Server SSH Key in Jenkins

1. Go to **Manage Jenkins** > **Credentials** > **System** > **Global credentials** > **+ Add Credentials**:
   - **Kind:** `SSH Username with private key`
   - **ID:** `test-ec2-ssh-key`
   - **Username:** `ubuntu`
   - **Private Key:** Paste the full contents of `test-env-key.pem`.
2. Click **Create**.

---

## Part 3: Set Up SonarQube Cloud & Jenkins Plugins

### 1. Configure SonarQube Cloud

1. Log into [SonarQube Cloud](https://sonarcloud.io) using GitHub and create an **Organization** (Free plan). Copy your **Organization Key** (`<YOUR_SONARCLOUD_ORG_KEY>`).
2. Click **`+`** > **Analyze new project** > **create a project manually**:
   - **Project display name:** `maven-cd-demo`
   - **Project key:** `maven-cd-demo`
   - **Visibility:** `Public`
3. Generate an Access Token under **My Account** (top-right avatar) > **Security** > **Generate Tokens** (name: `jenkins-token`) and copy it.
4. Configure the **SonarQube Webhook** inside your project (`maven-cd-demo` > **Administration** > **Webhooks** > **Create**):
   - **Name:** `Jenkins Webhook`
   - **URL:** `http://<CONTROLLER_PUBLIC_IP>:8080/sonarqube-webhook/` _(include trailing slash)_

### 2. Install Required Plugins & Configure SonarQube in Jenkins

1. Go to **Manage Jenkins** > **Plugins** > **Available plugins** and install:
   - **`SonarQube Scanner`**
   - **`SSH Agent`**
2. Add your SonarQube token under **Manage Jenkins** > **Credentials** > **System** > **Global credentials**:
   - **Kind:** `Secret text`
   - **Secret:** `<PASTE_YOUR_SONARQUBE_TOKEN>`
   - **ID:** `sonarcloud-token`
3. Register the server under **Manage Jenkins** > **System** > **SonarQube servers**:
   - Check **Environment variables**
   - Click **Add SonarQube**:
     - **Name:** `SonarCloud`
     - **Server URL:** `https://sonarcloud.io`
     - **Server authentication token:** `sonarcloud-token`
   - Click **Save**.

---

## Part 4: Prepare the Maven Project & `Jenkinsfile` on GitHub

Add the following four files to your GitHub repository (`maven-cd-pipeline-demo`):

### 1. `pom.xml` (Configured for JDK 21 & JaCoCo Coverage)

```xml
<project xmlns="http://apache.org"
         xmlns:xsi="http://w3.org"
         xsi:schemaLocation="http://apache.org http://apache.org">
    <modelVersion>4.0.0</modelVersion>

    <groupId>com.example.ci</groupId>
    <artifactId>maven-cd-app</artifactId>
    <version>1.0.0</version>

    <properties>
        <maven.compiler.source>21</maven.compiler.source>
        <maven.compiler.target>21</maven.compiler.target>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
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

### 2. `src/main/java/com/example/ci/App.java`

```java
package com.example.ci;

public class App {
    public String getGreeting() {
        return "Maven CD Pipeline Deployed Successfully on Test EC2!";
    }

    public int add(int a, int b) {
        return a + b;
    }

    public static void main(String[] args) {
        System.out.println(new App().getGreeting());
    }
}
```

### 3. `src/test/java/com/example/ci/AppTest.java`

```java
package com.example.ci;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

class AppTest {
    @Test
    void testGreeting() {
        App app = new App();
        assertEquals("Maven CD Pipeline Deployed Successfully on Test EC2!", app.getGreeting());
    }

    @Test
    void testAdd() {
        App app = new App();
        assertEquals(30, app.add(12, 18));
    }
}
```

### 4. `Jenkinsfile` (Update `SONAR_ORG` and `TEST_EC2_IP`)

```groovy
pipeline {
    // Execute all build & test tasks on the dedicated Maven EC2 Agent
    agent {
        label 'maven-agent'
    }

    environment {
        APP_NAME          = 'maven-cd-app'
        APP_VERSION       = '1.0.0'
        // SonarQube Cloud Details
        SONAR_ORG         = '<YOUR_SONARCLOUD_ORG_KEY>'
        SONAR_PROJECT_KEY = 'maven-cd-demo'
        // Test EC2 Deployment Details
        TEST_EC2_USER     = 'ubuntu'
        TEST_EC2_IP       = '<TEST_EC2_PUBLIC_IP>'
        DEPLOY_DIR        = '/home/ubuntu/app-deploy'
    }

    stages {
        stage('1. Checkout & Environment Check') {
            steps {
                echo "Running Build #${env.BUILD_NUMBER} on Node: ${env.NODE_NAME}"
                sh 'java -version'
                sh 'mvn -version'
            }
        }

        stage('2. Compile, Unit Test & Coverage') {
            steps {
                echo 'Compiling Java 21 source code and generating JaCoCo coverage report...'
                sh 'mvn clean test'
            }
        }

        stage('3. SonarQube Cloud Code Review') {
            steps {
                echo 'Submitting source code and coverage report to SonarQube Cloud...'
                withSonarQubeEnv('SonarCloud') {
                    sh """
                        mvn org.sonarsource.scanner.maven:sonar-maven-plugin:sonar \
                          -Dsonar.organization=${SONAR_ORG} \
                          -Dsonar.projectKey=${SONAR_PROJECT_KEY}
                    """
                }
            }
        }

        stage('4. Quality Gate Check') {
            steps {
                echo 'Waiting for SonarQube Cloud Quality Gate verdict...'
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('5. Package JAR Artifact') {
            steps {
                echo 'Quality Gate passed! Packaging JAR artifact...'
                sh 'mvn package -DskipTests'
            }
        }

        stage('6. Deploy to Test EC2 Instance') {
            steps {
                echo "Transferring ${APP_NAME}-${APP_VERSION}.jar to Test EC2 (${TEST_EC2_IP})..."
                sshagent(credentials: ['test-ec2-ssh-key']) {
                    sh """
                        ssh -o StrictHostKeyChecking=no ${TEST_EC2_USER}@${TEST_EC2_IP} 'mkdir -p ${DEPLOY_DIR}'
                        scp -o StrictHostKeyChecking=no target/*.jar ${TEST_EC2_USER}@${TEST_EC2_IP}:${DEPLOY_DIR}/
                        ssh -o StrictHostKeyChecking=no ${TEST_EC2_USER}@${TEST_EC2_IP} '
                            cd ${DEPLOY_DIR}
                            pkill -f "${APP_NAME}-${APP_VERSION}.jar" || true
                            java -jar ${APP_NAME}-${APP_VERSION}.jar > app.log 2>&1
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
            echo 'CD Pipeline Completed: Code Reviewed, Packaged, and Deployed to Test EC2!'
        }
        failure {
            echo 'CD Pipeline Failed! Check SonarQube Quality Gate or Jenkins Console Output.'
        }
        cleanup {
            cleanWs()
        }
    }
}
```

---

## Part 5: Create & Run the Jenkins CD Pipeline

1. On the **Jenkins Controller Dashboard**, click **+ New Item**, name it **`maven-cd-pipeline`**, select **Pipeline**, and click **OK**.
2. Under **Triggers**, check **GitHub hook trigger for GITScm polling** _(ensure your GitHub repository webhook points to `http://<CONTROLLER_PUBLIC_IP>:8080/github-webhook/`)_.
3. Under **Pipeline**:
   - **Definition:** `Pipeline script from SCM`
   - **SCM:** `Git`
   - **Repository URL:** `https://github.com<YOUR_USERNAME>/maven-cd-pipeline-demo.git`
   - **Credentials:** `github-pat-cred`
   - **Branch Specifier:** `*/main`
   - **Script Path:** `Jenkinsfile`
4. Click **Save**, then click **Build Now**.

---

## Part 6: Verify Execution Across All Three Nodes

1. **Verify Build Agent Execution (EC2 #2):**
   - Open **Console Output** in Jenkins and confirm the top line reads:

```text
Running on ubuntu24-maven-agent in /home/ubuntu/jenkins-agent/workspace/maven-cd-pipeline
```

2. **Verify SonarQube Cloud Review & Quality Gate:**
   - Open your project **`maven-cd-demo`** on [SonarQube Cloud](https://sonarcloud.io) and inspect the **Quality Gate (`Passed`)**, **Coverage percentage**, and **Issues** tabs.
3. **Verify Live Deployment on Test EC2 (EC2 #3):**
   - SSH into `app-test-server` and confirm the artifact arrived and executed cleanly:

```bash
ssh -i "test-env-key.pem" ubuntu@<TEST_EC2_PUBLIC_IP>
ls -lh /home/ubuntu/app-deploy/
cat /home/ubuntu/app-deploy/app.log
```

---

## Troubleshooting & AWS Cost Cleanup

- **Agent Offline / Connection Refused:** Confirm OpenJDK 21 is installed on `jenkins-maven-agent` (`java -version`) and inbound **Port 22** is open in its Security Group.
- **`waitForQualityGate` Times Out:** Ensure your Jenkins Controller Security Group allows inbound **Port 8080** from `0.0.0.0/0` and your SonarQube webhook URL ends with `/sonarqube-webhook/`.
- **AWS Cost Cleanup:** Remember to **Stop** or **Terminate** all three EC2 instances (`jenkins-controller`, `jenkins-maven-agent`, and `app-test-server`) from the AWS Console once you finish the lab.
