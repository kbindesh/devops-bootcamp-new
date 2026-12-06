# Lab 01: Understanding the Maven Build Lifecycle

## Overview

Before configuring automated build pipelines in Jenkins, it is essential to understand how Maven builds, tests, and packages Java applications. In this lab, you will explore the standard Maven build lifecycle phases and verify how Jenkins executes these commands under the hood.

## Objectives

- Understand the default Maven build lifecycle (`validate`, `compile`, `test`, `package`, `verify`, `install`, `deploy`).
- Execute Maven lifecycle phases manually via the CLI.
- Inspect the generated build artifacts inside the `target/` directory.
- Configure a basic Jenkins Freestyle job to execute a Maven build lifecycle phase.

## Prerequisites

- **Java Development Kit (JDK):** Version 21 or above (`java -version`).
- **Apache Maven:** Version 3.9+ installed (`mvn -version`).
- **Jenkins:** A running Jenkins instance with Maven configured under **Manage Jenkins > Tools**.
- **Sample Project:** A basic Maven project (e.g., generated via `maven-archetype-quickstart` or cloned from your repository).

---

## Part 1: Exploring the Maven Lifecycle via CLI

### Step 1: Generate or Clone a Sample Project

If you do not already have a sample project, generate a quickstart Java application:

```bash
mvn archetype:generate -DgroupId=com.example.ci -DartifactId=maven-lifecycle-demo -DarchetypeArtifactId=maven-archetype-quickstart -DarchetypeVersion=1.4 -DinteractiveMode=false


cd maven-lifecycle-demo
```

### Step 2: Run Individual Lifecycle Phases

Maven phases execute sequentially. Running a phase executes all preceding phases in order.

1. **Validate & Compile:**
   Validates the project structure and compiles the source code into `target/classes`.

   ```bash
   mvn compile
   ```

2. **Test:**
   Compiles test sources and runs unit tests using the Surefire plugin.

   ```bash
   mvn test
   ```

   > **Note:** Check `target/surefire-reports/` to view the generated XML and text test reports.

3. **Package:**
   Packages the compiled code into its distributable format (e.g., JAR or WAR) inside the `target/` directory.

   ```bash
   mvn package
   ```

4. **Clean & Install:**
   Removes the `target/` directory from previous builds (`clean`), runs through the entire build lifecycle, and installs the artifact into your local repository (`~/.m2/repository`).
   ```bash
   mvn clean install
   ```

### Lifecycle Reference Summary

| Phase      | Purpose                                   | Output Location           |
| :--------- | :---------------------------------------- | :------------------------ |
| `validate` | Verifies project structure and `pom.xml`  | N/A                       |
| `compile`  | Compiles main source code                 | `target/classes`          |
| `test`     | Runs unit tests                           | `target/surefire-reports` |
| `package`  | Bundles compiled code into JAR/WAR        | `target/*.jar`            |
| `verify`   | Runs integration tests and quality checks | `target/`                 |
| `install`  | Copies artifact to local `.m2` cache      | `~/.m2/repository`        |

---

## Part 2: Executing the Maven Lifecycle in Jenkins

### Step 1: Create a Freestyle Project

1. Log in to your Jenkins dashboard and click **New Item**.
2. Enter the item name: `01-maven-build-lifecycle`.
3. Select **Freestyle project** and click **OK**.

### Step 2: Configure Source Code Management (SCM)

1. Under the **Source Code Management** section, select **Git**.
2. Enter your sample repository URL and specify the branch (e.g., `*/main`).

### Step 3: Add a Maven Build Step

1. Scroll down to the **Build Steps** section.
2. Click **Add build step** and select **Invoke top-level Maven targets**.
3. Select your configured **Maven Version** from the dropdown.
4. In the **Goals** field, enter:
   ```text
   clean package
   ```
5. Click **Save**.

### Step 4: Trigger and Verify the Build

1. Click **Build Now** on the left menu.
2. Open the build number under **Build History** and select **Console Output**.
3. Confirm that Jenkins successfully executes the phases in order (`clean` → `resources` → `compile` → `test` → `package`) and ends with:
   ```text
   [INFO] BUILD SUCCESS
   Finished: SUCCESS
   ```

---

## Troubleshooting & Common Issues

- **`mvn: command not found`:** Ensure Maven is added to the system `PATH` or properly configured under **Manage Jenkins > Tools > Maven installations**.
- **Test Failures Halting Build:** By default, a failing unit test in the `test` phase stops the lifecycle before `package` runs. To test packaging behavior temporarily, pass `-DskipTests` (e.g., `mvn package -DskipTests`).

## Next Steps

Proceed to **Lab 02: Configuring Declarative Jenkinsfiles for Maven Builds** to transition from Freestyle jobs to Pipeline-as-Code.
