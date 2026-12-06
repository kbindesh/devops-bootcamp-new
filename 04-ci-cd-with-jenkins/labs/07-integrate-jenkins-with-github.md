# Lab 07: Integrating Jenkins with a Private GitHub Repo (PAT) & Building a Maven App

This lab guides you through authenticating **Jenkins** with a **private GitHub repository** using a **GitHub Personal Access Token (PAT)** and building a **Java 21 Maven** application via a **Freestyle Project** on your **Amazon EC2 (Ubuntu 24.04 + JDK 21)** instance.

---

## Prerequisites

- A running **Jenkins LTS** instance on **Ubuntu 24.04 EC2 (JDK 21)** accessible via `http://<EC2_PUBLIC_IP>:8080`.
- SSH access to your EC2 instance.
- A **GitHub account** to create a private repository and generate a Personal Access Token.

---

## Lab Architecture Overview

| Stage                   | Tool / Jenkins Feature          | Action Performed                                                    |
| :---------------------- | :------------------------------ | :------------------------------------------------------------------ |
| **1. Server Setup**     | `git` & `maven` on Ubuntu 24.04 | Installs Git CLI and Apache Maven on the EC2 host                   |
| **2. Tool Config**      | **Manage Jenkins > Tools**      | Registers JDK 21 and Maven system paths in Jenkins                  |
| **3. GitHub Security**  | **Fine-grained / Classic PAT**  | Generates a scoped GitHub token with repository read access         |
| **4. Credential Store** | **Username with password**      | Stores the GitHub PAT securely inside Jenkins Credentials           |
| **5. Build & Archive**  | **Maven + JUnit + Artifacts**   | Clones private repo, runs `mvn clean test package`, archives `.jar` |

---

## Part 1: Install Git and Maven on Ubuntu 24.04 EC2

Connect to your EC2 instance via SSH and install **Git** and **Apache Maven**:

```bash
sudo apt update
sudo apt install -y git maven
```

Verify both tools and check your exact `JAVA_HOME` path:

```bash
git --version
mvn -version
dirname $(dirname $(readlink -f $(which javac)))
```

_(Note: On Ubuntu 24.04, `JAVA_HOME` is typically `/usr/lib/jvm/java-21-openjdk-amd64` and `MAVEN_HOME` is `/usr/share/maven`)._

---

## Part 2: Register JDK 21 and Maven in Jenkins

1. From the Jenkins Dashboard, navigate to **Manage Jenkins** > **Tools**.
2. Under **JDK installations**, click **Add JDK**:
   - **Name:** `JDK-21`
   - Uncheck **Install automatically**
   - **JAVA_HOME:** `/usr/lib/jvm/java-21-openjdk-amd64`
3. Under **Maven installations**, click **Add Maven**:
   - **Name:** `Maven-System`
   - Uncheck **Install automatically**
   - **MAVEN_HOME:** `/usr/share/maven`
4. Click **Save**.

---

## Part 3: Create a Private GitHub Repository & Generate a PAT

### 1. Create the Private Repository

1. Log into GitHub and click **+** > **New repository**.
2. Set the repository name to `private-maven-ci-demo`.
3. Select **Private** visibility, check **Add a README file**, and click **Create repository**.
4. Add the following three Maven project files to your `main` branch:

#### `pom.xml`

```xml
<project xmlns="http://apache.org"
         xmlns:xsi="http://w3.org"
         xsi:schemaLocation="http://apache.org http://apache.org">
    <modelVersion>4.0.0</modelVersion>

    <groupId>com.example.ci</groupId>
    <artifactId>private-maven-app</artifactId>
    <version>1.0.0</version>

    <properties>
        <maven.compiler.source>21</maven.compiler.source>
        <maven.compiler.target>21</maven.compiler.target>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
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
        </plugins>
    </build>
</project>
```

#### `src/main/java/com/example/ci/App.java`

```java
package com.example.ci;

public class App {
    public String getMessage() {
        return "Private Repo Build Succeeded on JDK 21!";
    }

    public int multiply(int a, int b) {
        return a * b;
    }

    public static void main(String[] args) {
        System.out.println(new App().getMessage());
    }
}
```

#### `src/test/java/com/example/ci/AppTest.java`

```java
package com.example.ci;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

class AppTest {
    @Test
    void testMessage() {
        App app = new App();
        assertEquals("Private Repo Build Succeeded on JDK 21!", app.getMessage());
    }

    @Test
    void testMultiply() {
        App app = new App();
        assertEquals(24, app.multiply(6, 4));
    }
}
```

### 2. Generate a GitHub Personal Access Token (PAT)

GitHub no longer accepts account passwords for Git HTTPS authentication; you must generate a PAT:

1. On GitHub, click your **Profile Picture** (top-right) > **Settings**.
2. Scroll down the left sidebar and click **Developer settings**.
3. Expand **Personal access tokens** and select **Fine-grained tokens** _(or **Tokens (classic)**)_.
4. Click **Generate new token** and configure:
   - **Token name:** `jenkins-ec2-ci-token`
   - **Expiration:** `30 days`
   - **Repository access:** Select **Only select repositories** > choose `private-maven-ci-demo` _(if using Classic tokens, check the **`repo`** scope)_
   - **Permissions (Fine-grained):** Expand **Repository permissions** > set **Contents** to **Read-only** _(set **Webhooks** to **Read and write** if automating webhooks)_.
5. Click **Generate token** and **copy the token immediately** (you will not be able to view it again).

---

## Part 4: Add the GitHub PAT to Jenkins Credentials

Store your GitHub username and PAT inside Jenkins' encrypted credential manager:

1. In Jenkins, go to **Manage Jenkins** > **Credentials**.
2. Click **System** > **Global credentials (unrestricted)** > **+ Add Credentials**.
3. Fill in the credential details:
   - **Kind:** `Username with password`
   - **Scope:** `Global`
   - **Username:** `<YOUR_GITHUB_USERNAME>`
   - **Password:** `<PASTE_YOUR_GITHUB_PAT_HERE>`
   - **ID:** `github-pat-cred`
   - **Description:** `GitHub PAT for private repository access`
4. Click **Create**.

---

## Part 5: Create and Configure the Maven Freestyle Job

1. Return to the **Jenkins Dashboard**, click **+ New Item**, name it `private-maven-github-build`, select **Freestyle project**, and click **OK**.

### 1. General & JDK Settings

1. Under **General**, check **GitHub project** and enter: `https://github.com<YOUR_USERNAME>/private-maven-ci-demo/`
2. Select **JDK:** `JDK-21`.

### 2. Source Code Management (Authenticated Git)

1. Under **Source Code Management**, select **Git**.
2. Enter your private repository's HTTPS URL:

```text
https://github.com<YOUR_USERNAME>/private-maven-ci-demo.git
```

3. In the **Credentials** dropdown, select **`<YOUR_GITHUB_USERNAME>/\*\*\*\*** (GitHub PAT for private repository access)`\*_.
   _(Notice that any red authentication error message immediately disappears once valid credentials are selected).\*
4. Set **Branch Specifier** to `*/main`.

### 3. Build Steps (Maven Goals)

1. Scroll to **Build Steps**, click **Add build step** > **Invoke top-level Maven targets**.
2. Set **Maven Version** to `Maven-System`.
3. In **Goals**, enter:

```text
clean test package
```

### 4. Post-Build Actions (JUnit Report & Artifact Archiving)

1. Click **Add post-build action** > **Publish JUnit test result report**:
   - **Test report XMLs:**
     ```text
     target/surefire-reports/*.xml
     ```
2. Click **Add post-build action** > **Archive the artifacts**:
   - **Files to archive:**
     ```text
     target/*.jar
     ```
3. Click **Save**.

---

## Part 6: Run and Verify the Private Repo Build

1. Click **Build Now** in the left menu.
2. Click **Build #1** > **Console Output** and verify:
   - Jenkins authenticates with GitHub using `github-pat-cred` without exposing the PAT in the logs.
   - Maven compiles the Java 21 code, runs `AppTest` (`Tests run: 2, Failures: 0`), and packages `private-maven-app-1.0.0.jar`.
3. Return to the **Build #1** summary page to confirm:
   - **Build Artifacts** lists `private-maven-app-1.0.0.jar`.
   - **Test Result** displays the JUnit execution summary.

---

## Troubleshooting & Security Best Practices

- **`Authentication failed` or `Repository not found`:** Ensure you pasted the **PAT** (not your GitHub login password) into the Jenkins Password field and that the token has **Contents: Read** access to `private-maven-ci-demo`.
- **Never Embed Tokens in URLs:** Avoid putting `https://<TOKEN>@https://github.com...` directly into the Repository URL field, as it exposes the token in plain text inside Jenkins configuration files. Always use the **Credentials** dropdown.
- **EC2 Memory Tip:** If Maven encounters an out-of-memory error on a small EC2 instance, set `MAVEN_OPTS=-Xmx512m` under **Manage Jenkins** > **System** > **Global properties** > **Environment variables**.
