# Lab 11: Creating a Simple Jenkins Declarative Pipeline for a Maven App

In previous labs, you configured builds through the Jenkins web UI using Freestyle jobs. In this lab, you will transition to **Pipeline-as-Code** by writing a **`Jenkinsfile`**—a text file stored directly inside your GitHub repository that defines your CI build process.

This lab covers the core building blocks of a **Declarative Pipeline** (`pipeline`, `agent`, `tools`, `environment`, `stages`, `steps`, and `post`) to checkout, compile, test, and package a **Java 21 Maven** application. _(Code quality analysis and deployment stages are intentionally excluded here and will be added in the next lab)._

---

## Anatomy of a Declarative `Jenkinsfile`

| Block              | Purpose                                                                   | Simple Analogy                        |
| :----------------- | :------------------------------------------------------------------------ | :------------------------------------ |
| **`pipeline { }`** | The root wrapper containing the entire pipeline definition                | The blueprint of the factory          |
| **`agent`**        | Specifies **where** the pipeline runs (any node, or a specific label)     | Which workstation builds the product  |
| **`tools`**        | Auto-configures pre-installed tools like Maven and JDK                    | Laying out wrenches and hammers       |
| **`environment`**  | Defines key-value variables accessible across all stages                  | Labeling boxes on the workbench       |
| **`stages { }`**   | Groups the sequential phases of your build (`Checkout`, `Build`, `Test`)  | The assembly line stations            |
| **`steps { }`**    | Contains the actual shell/Maven commands executed inside a stage          | The exact task done at each station   |
| **`post { }`**     | Actions that run **after** stages finish (`always`, `success`, `failure`) | Cleanup, archiving, and notifications |

---

## Prerequisites

- A running **Jenkins LTS** instance on **Ubuntu 24.04 EC2 (JDK 21)** with **Git** and **Maven** installed.
- **JDK (`JDK-21`)** and **Maven (`Maven-System`)** registered under **Manage Jenkins** > **Tools** _(configured in Lab 07)_.
- Your existing Maven GitHub repository (`private-maven-ci-demo` or `simple-maven-ci-demo`) and GitHub PAT credential (`github-pat-cred`) _(from Lab 07)_.
- _(Optional)_ Your Ubuntu 24.04 EC2 Build Agent (`maven-jdk21-agent`) online _(from Lab 10)_.

---

## Part 1: Add a `Jenkinsfile` to Your GitHub Repository

1. Open your Maven repository on **GitHub** (`private-maven-ci-demo`).
2. In the **root directory** of the repository (right next to `pom.xml`), click **Add file** > **Create new file**.
3. Name the file **`Jenkinsfile`** _(exact capitalization, no file extension)_.
4. Paste the following beginner-friendly Declarative Pipeline script:

```groovy
pipeline {
    // 1. AGENT: Specify where this pipeline should execute
    // Use 'agent any' to run on any available node, or target your EC2 agent label:
    agent {
        label 'maven-jdk21-agent'
    }

    // 2. TOOLS: Reference tool names configured in Manage Jenkins > Tools
    tools {
        jdk 'JDK-21'
        maven 'Maven-System'
    }

    // 3. ENVIRONMENT: Define custom variables usable in any stage
    environment {
        APP_NAME    = 'simple-maven-app'
        APP_VERSION = '1.0.0'
    }

    // 4. STAGES: Define the sequential CI build workflow
    stages {
        stage('1. Checkout & Verify') {
            steps {
                echo "Starting CI Pipeline for ${APP_NAME} v${APP_VERSION}"
                echo "Build Number: ${env.BUILD_NUMBER}"
                sh 'java -version'
                sh 'mvn -version'
            }
        }

        stage('2. Compile Source Code') {
            steps {
                echo 'Compiling Java 21 source code...'
                sh 'mvn clean compile'
            }
        }

        stage('3. Run Unit Tests') {
            steps {
                echo 'Executing JUnit 5 test suite...'
                sh 'mvn test'
            }
        }

        stage('4. Package JAR Artifact') {
            steps {
                echo 'Packaging application into an executable JAR...'
                sh 'mvn package -DskipTests'
            }
        }
    }

    // 5. POST: Actions that run after all stages complete
    post {
        always {
            echo 'Publishing JUnit test results...'
            junit 'target/surefire-reports/*.xml'
        }
        success {
            echo 'Pipeline Succeeded! Archiving the compiled JAR artifact...'
            archiveArtifacts artifacts: 'target/*.jar', fingerprint: true
        }
        failure {
            echo 'Pipeline Failed! Check the Stage View and Console Output for errors.'
        }
        cleanup {
            echo 'Cleaning up workspace temporary files...'
            cleanWs()
        }
    }
}
```

5. Click **Commit changes...** directly to the `main` branch.

_(Note: If you are running on a single Jenkins server without an external agent node from Lab 10, replace the `agent { label 'maven-jdk21-agent' }` block with `agent any`)._

---

## Part 2: Create the Pipeline Job in Jenkins

1. Return to your **Jenkins Dashboard** (`http://<JENKINS_PUBLIC_IP>:8080`) and click **+ New Item**.
2. Enter `maven-declarative-pipeline` as the item name.
3. Select **Pipeline** _(not Freestyle project)_ and click **OK**.

### 1. Configure Build Triggers _(Optional)_

- Under **Triggers**, check **GitHub hook trigger for GITScm polling** so commits to your `Jenkinsfile` or Java code automatically trigger the pipeline.

### 2. Point the Pipeline to Your GitHub `Jenkinsfile`

1. Scroll down to the **Pipeline** section at the bottom of the page.
2. Set **Definition** to **Pipeline script from SCM**.
3. Set **SCM** to **Git**.
4. Enter your **Repository URL**:
   ```text
   https://github.com<YOUR_USERNAME>/private-maven-ci-demo.git
   ```
5. Select your GitHub PAT credential (`github-pat-cred`) under **Credentials**.
6. Under **Branches to build**, set **Branch Specifier** to `*/main`.
7. Confirm **Script Path** is set to `Jenkinsfile`.
8. Click **Save**.

---

## Part 3: Run & Inspect the Stage View

1. On the `maven-declarative-pipeline` project page, click **Build Now**.
2. Watch the **Stage View** matrix render on the dashboard, showing individual execution times and green/red status boxes for each stage:
   - `Declarative: Checkout SCM`
   - `Declarative: Tool Install`
   - `1. Checkout & Verify`
   - `2. Compile Source Code`
   - `3. Run Unit Tests`
   - `4. Package JAR Artifact`
   - `Declarative: Post Actions`
3. Once **Build #1** finishes, verify:
   - **Build Artifacts:** `simple-maven-app-1.0.0.jar` is archived and downloadable on the build summary page.
   - **Test Result:** JUnit test counts appear cleanly in the left sidebar.
   - **Pipeline Syntax Helper:** Click **Pipeline Syntax** in the left menu of the job page to explore Jenkins' built-in Snippet Generator for future `Jenkinsfile` steps.

---

## Troubleshooting Quick Tips

- **Tool Name Mismatch (`ERROR: Tool type "maven" does not have an install of "Maven-System"`):** Ensure the strings inside the `tools { }` block (`'JDK-21'` and `'Maven-System'`) match the exact names defined in **Manage Jenkins** > **Tools**.
- **Pipeline Hangs on Agent Label:** If the build says `Waiting for next available executor`, confirm your agent node `ubuntu24-maven-agent` is online with label `maven-jdk21-agent`, or switch to `agent any`.
- **`cleanWs()` Not Found:** If the Workspace Cleanup plugin is disabled, remove the `cleanup { cleanWs() }` block from `post`.
