# Lab 14: Creating a Jenkins-Based Multibranch CI/CD Pipeline (PR Validation & EC2 Deployment)

In a standard single-branch pipeline, Jenkins only watches one hardcoded branch (such as `main`). In real-world teams, developers work across short-lived `feature/*` branches and submit **Pull Requests (PRs)** into an `integration` branch.

This lab teaches you how to configure a **Jenkins Multibranch Pipeline** on your **Ubuntu 24.04 EC2 (JDK 21)** infrastructure that automatically discovers branches and Pull Requests, enforces **SonarQube Cloud Quality Gates** and **GitHub Branch Protection** before merging, and deploys the `.jar` artifact to your **Test EC2 Server** only after a PR is approved and merged into `integration`.

---

## Multibranch CI/CD Workflow Architecture

```text
[Developer pushes to feature/login] ---> [Opens PR -> integration]
                                                |
                                     (Webhook triggers PR Job)
                                                v
                           +-----------------------------------------+

                           | JENKINS PR PIPELINE (No Deployment)     |
                           |  - Merged-Preview Checkout              |
                           |  - Maven Compile & JUnit + JaCoCo       |
                           |  - SonarQube PR Analysis & Quality Gate |
                           +-----------------------------------------+
                                                |
                                  (Posts Status Check to GitHub)
                                                v
                       [Peer Reviewer Approves & Merges PR -> integration]
                                                |
                                    (Webhook triggers Branch Job)
                                                v
                           +-----------------------------------------+

                           | JENKINS INTEGRATION PIPELINE (Full CD)  |
                           |  - Full SonarQube Branch Analysis       |
                           |  - Package Maven JAR Artifact           |
                           |  - Deploy JAR to Test EC2 via SSH       |
                           +-----------------------------------------+
```

---

## Prerequisites

- **Jenkins Controller & Agent:** Ubuntu 24.04 EC2 with JDK 21 (`JDK-21`) and Maven (`Maven-System`) configured _(from Labs 02, 07, and 10)_.
- **SonarQube Cloud Setup:** Organization (`<YOUR_SONARCLOUD_ORG_KEY>`), Project (`simple-maven-app`), `SonarCloud` system configuration, and SonarQube Webhook (`http://<JENKINS_PUBLIC_IP>:8080/sonarqube-webhook/`) _(from Lab 12)_.
- **Test EC2 Instance:** Ubuntu 24.04 EC2 (`<TEST_EC2_PUBLIC_IP>`) with OpenJDK 21 JRE, `/home/ubuntu/app-deploy` directory, and `test-ec2-ssh-key` credential in Jenkins _(from Labs 09 and 12)_.
- **GitHub Repository:** `private-maven-ci-demo` with `pom.xml` configured for JaCoCo (`0.8.12`) and GitHub PAT credential (`github-pat-cred`) _(from Labs 07 and 12)_.

---

## Part 1: Prepare the `integration` Branch & Multibranch `Jenkinsfile`

### 1. Create the `integration` Branch in GitHub

1. Open your repository (`private-maven-ci-demo`) on **GitHub**.
2. Click the branch selector dropdown (currently showing **`main`**) in the top-left corner of the file list.
3. Type **`integration`** in the text box and click **Create branch: integration from 'main'**.

### 2. Commit the Conditional `Jenkinsfile` to `integration`

Ensure you are currently viewing the **`integration`** branch on GitHub, open **`Jenkinsfile`**, and update it with the following multibranch pipeline definition. _(Update `SONAR_ORG`, `SONAR_PROJECT_KEY`, and `TEST_EC2_IP` with your values)._

```groovy
pipeline {
    // Run on your Ubuntu 24.04 EC2 Build Agent (or switch to 'agent any')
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
        // =========================================================================
        // COMMON STAGES: Run on BOTH Pull Requests (feature/*) AND 'integration'
        // =========================================================================
        stage('1. Checkout & Verify') {
            steps {
                script {
                    if (env.CHANGE_ID) {
                        echo "Running PR Validation Build for PR #${env.CHANGE_ID} (${env.CHANGE_BRANCH} -> ${env.CHANGE_TARGET})"
                    } else {
                        echo "Running Branch Build for '${env.BRANCH_NAME}' (Build #${env.BUILD_NUMBER})"
                    }
                }
                sh 'java -version'
                sh 'mvn -version'
            }
        }

        stage('2. Unit Tests & JaCoCo Coverage') {
            steps {
                echo 'Compiling Java 21 code, running JUnit tests, and generating JaCoCo report...'
                sh 'mvn clean test'
            }
        }

        // =========================================================================
        // SONARQUBE ANALYSIS: Splits automatically between PR Scan vs. Branch Scan
        // =========================================================================
        stage('3A. SonarQube PR Analysis') {
            when {
                // Executes ONLY when building a Pull Request
                changeRequest()
            }
            steps {
                echo "Analyzing Pull Request #${env.CHANGE_ID} changes against '${env.CHANGE_TARGET}'..."
                withSonarQubeEnv('SonarCloud') {
                    sh """
                        mvn org.sonarsource.scanner.maven:sonar-maven-plugin:sonar \
                          -Dsonar.organization=${SONAR_ORG} \
                          -Dsonar.projectKey=${SONAR_PROJECT_KEY} \
                          -Dsonar.pullrequest.key=${env.CHANGE_ID} \
                          -Dsonar.pullrequest.branch=${env.CHANGE_BRANCH} \
                          -Dsonar.pullrequest.base=${env.CHANGE_TARGET}
                    """
                }
            }
        }

        stage('3B. SonarQube Integration Branch Analysis') {
            when {
                // Executes ONLY after code is merged into 'integration'
                branch 'integration'
            }
            steps {
                echo 'Running full SonarQube branch analysis on integration...'
                withSonarQubeEnv('SonarCloud') {
                    sh """
                        mvn org.sonarsource.scanner.maven:sonar-maven-plugin:sonar \
                          -Dsonar.organization=${SONAR_ORG} \
                          -Dsonar.projectKey=${SONAR_PROJECT_KEY} \
                          -Dsonar.branch.name=integration
                    """
                }
            }
        }

        stage('4. Quality Gate Verification') {
            when {
                // Enforces Quality Gate on BOTH PRs and the integration branch
                anyOf {
                    changeRequest()
                    branch 'integration'
                }
            }
            steps {
                echo 'Waiting for SonarQube Cloud Quality Gate verdict...'
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        // =========================================================================
        // RELEASE & DEPLOYMENT STAGES: Run ONLY after PR is approved & merged
        // =========================================================================
        stage('5. Package JAR Artifact') {
            when {
                branch 'integration'
            }
            steps {
                echo 'Packaging verified integration build into JAR artifact...'
                sh 'mvn package -DskipTests'
            }
        }

        stage('6. Deploy to Test EC2 Server') {
            when {
                branch 'integration'
            }
            steps {
                echo "Deploying ${APP_NAME}-${APP_VERSION}.jar to Test EC2 (${TEST_EC2_IP})..."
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
            script {
                if (env.BRANCH_NAME == 'integration') {
                    archiveArtifacts artifacts: 'target/*.jar', fingerprint: true
                    echo 'Integration Build Packaged & Deployed to Test EC2 Successfully!'
                } else {
                    echo 'PR Validation Passed! Ready for human peer review and merge.'
                }
            }
        }
        failure {
            echo 'Pipeline Failed! Check SonarQube Quality Gate or Jenkins Console Output.'
        }
        cleanup {
            cleanWs()
        }
    }
}
```

---

## Part 2: Create the Multibranch Pipeline Job in Jenkins

### 1. Verify Required Plugins

1. Navigate to **Manage Jenkins** > **Plugins** > **Installed plugins**.
2. Ensure **`GitHub Branch Source`** and **`Pipeline: Multibranch`** are installed _(included in Suggested Plugins)_.

### 2. Configure the Multibranch Pipeline

1. From the **Jenkins Dashboard**, click **+ New Item**.
2. Enter **`maven-multibranch-cd`** as the item name, select **Multibranch Pipeline**, and click **OK**.
3. Scroll down to **Branch Sources**, click **Add source**, and select **GitHub**.
4. Configure the GitHub Branch Source:
   - **Credentials:** Select `github-pat-cred`
   - **Repository HTTPS URL:** `https://github.com<YOUR_USERNAME>/private-maven-ci-demo.git`
   - Click **Validate** to verify Jenkins authenticates successfully with your GitHub repository.
5. Under **Behaviors** (within the GitHub source section), ensure the following three behaviors are present:
   - **Discover branches:** Set Strategy to **Exclude branches that are also filed as PRs** _(prevents duplicate builds when a feature branch has an open PR)_.
   - **Discover pull requests from origin:** Set Strategy to **Merging the pull request with the current target branch revision** _(simulates the exact merge result before approving)_.
   - **Filter by name (with regular expression)** _(Optional)_: Click **Add** > **Filter by name (with regular expression)** and set Regular expression to `^(integration|PR-.*)$` so Jenkins only builds `integration` and open Pull Requests.
6. Under **Build Configuration**:
   - **Mode:** `by Jenkinsfile`
   - **Script Path:** `Jenkinsfile`
7. Under **Scan Multibranch Pipeline Triggers**:
   - Check **Periodically if not otherwise run** and set **Interval** to `15 minutes` _(acts as a safety fallback alongside instant GitHub Webhooks)_.
8. Click **Save**.

### 3. Verify Initial Repository Scan & GitHub Webhook Events

1. Immediately after saving, Jenkins runs **Scan Multibranch Pipeline** and discovers the **`integration`** branch under the **Branches** tab.
2. In your GitHub repository (**Settings** > **Webhooks** > edit your `http://<JENKINS_PUBLIC_IP>:8080/github-webhook/` webhook):
   - Under **Which events would you like to trigger this webhook?**, select **Let me select individual events**.
   - Check both **Pushes** and **Pull requests**, then click **Update webhook**.

---

## Part 3: Enforce GitHub Branch Protection on `integration`

Lock the `integration` branch in GitHub so no developer can bypass Jenkins PR checks or push unreviewed code directly:

1. Open your GitHub repository > **Settings** > **Branches** (under _Code and automation_).
2. Click **Add branch ruleset** (or **Add classic branch protection rule**):
   - **Branch name pattern:** `integration`
   - Check **Require a pull request before merging** _(set Required approvals to `1` in team environments; leave `0` if testing solo on a single GitHub account)_.
   - Check **Require status checks to pass before merging**:
     - Search for and select **`continuous-integration/jenkins/pr-merge`** _(appears automatically once your first PR runs)_ and **`SonarCloud Code Analysis`**.
   - Check **Do not allow bypassing the above settings**.
3. Click **Create** / **Save changes**.

---

## Part 4: Test Scenario A — Feature Branch & Pull Request Validation

Simulate a developer implementing a new feature and submitting a PR:

1. **Create a Feature Branch:**
   - On GitHub, switch to the **`integration`** branch, click the branch dropdown, type **`feature/greeting-update`**, and click **Create branch: feature/greeting-update from 'integration'**.
2. **Make a Code Change & Push:**
   - Edit `src/main/java/com/example/ci/App.java` (and its corresponding test in `AppTest.java`) on `feature/greeting-update`, then commit your changes.
3. **Open a Pull Request:**
   - Click **Compare & pull request** on GitHub.
   - Set **base:** `integration` `<-` **compare:** `feature/greeting-update` and click **Create pull request**.
4. **Observe PR Validation in Jenkins & GitHub:**
   - In Jenkins (`maven-multibranch-cd`), switch to the **Pull Requests** tab—you will see **`PR-1`** running automatically.
   - Open **`PR-1`** > **Stage View** and confirm:
     - Stages `1`, `2`, `3A (SonarQube PR Analysis)`, and `4 (Quality Gate)` **execute**.
     - Stages `3B`, `5 (Package JAR)`, and `6 (Deploy to Test EC2)` are **skipped** (grayed out).
   - Return to the GitHub PR page and verify green checkmarks (`✓`) appear next to **Jenkins** and **SonarCloud Code Analysis**.

---

## Part 5: Test Scenario B — Approve & Merge PR to Trigger Test EC2 Deployment

1. **Approve & Merge the PR:**
   - On the GitHub Pull Request page (`PR-1`), review the green checks and click **Merge pull request** > **Confirm merge**.
2. **Observe Post-Merge CD Pipeline in Jenkins:**
   - Merging creates a new commit on `integration`, immediately triggering the **`integration`** job under the **Branches** tab in `maven-multibranch-cd`.
   - Open the **`integration`** build and verify:
     - Stage `3A` is skipped, while `3B (SonarQube Integration Branch Analysis)` and `4 (Quality Gate)` pass.
     - Stages **`5. Package JAR Artifact`** and **`6. Deploy to Test EC2 Server`** execute and turn green.
3. **Verify Live Application on Test EC2:**
   - SSH into your Test EC2 instance (`app-test-server`) and verify the newly merged feature is live:

```bash
ssh -i "test-server-key.pem" ubuntu@<TEST_EC2_PUBLIC_IP>
cat /home/ubuntu/app-deploy/app.log
```

---

## Troubleshooting & AWS Cost Cleanup

- **PR Not Discovered by Jenkins:** Ensure your GitHub Webhook is configured to send **both `Pushes` and `Pull requests`** events, and verify **Discover pull requests from origin** is enabled under **Branch Sources** in Jenkins.
- **Duplicate Builds Running for Both `feature/*` and `PR-1`:** Under **Branch Sources** > **Behaviors** > **Discover branches**, verify the strategy is set to **Exclude branches that are also filed as PRs**.
- **SonarQube Branch Analysis Fails on Free Tier:** Note that SonarQube Cloud's free plan supports single-branch analysis (`main`) plus Pull Request decoration; multi-branch tracking (`-Dsonar.branch.name=integration`) requires a paid SonarQube Cloud plan or self-hosted SonarQube Community/Developer Edition. If using SonarQube Cloud Free Tier, omit `-Dsonar.branch.name=integration` in Stage `3B` and set `integration` as your default branch in SonarQube Cloud.
