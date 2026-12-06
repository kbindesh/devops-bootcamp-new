# Lab 05: Jenkins Environment Variables and Parameterized Builds (Ubuntu 24.04 EC2 + JDK 21)

This lab teaches you how to make Jenkins jobs dynamic and reusable using **Built-in Environment Variables**, **Global Environment Variables**, and **Parameterized Builds** on your **Amazon EC2 (Ubuntu 24.04 + JDK 21)** server.

---

## Prerequisites

- A running **Jenkins LTS** instance on **Ubuntu 24.04 EC2 (JDK 21)** accessible via `http://<EC2_PUBLIC_IP>:8080`.
- Completed **Lab 03** or **Lab 04** (familiarity with creating Freestyle jobs and running shell build steps).

---

## Key Concepts Overview

| Variable Type              | Scope            | Defined By                          | Example Usage                                |
| :------------------------- | :--------------- | :---------------------------------- | :------------------------------------------- |
| **Built-in Env Variables** | Single Build     | Jenkins automatically               | `$BUILD_NUMBER`, `$JOB_NAME`, `$WORKSPACE`   |
| **Global Env Variables**   | All Jenkins Jobs | Admin (`Manage Jenkins` > `System`) | `$CLOUD_PROVIDER`, `$JAVA_HOME`              |
| **Build Parameters**       | Single Build     | User at build trigger time          | `$ENVIRONMENT`, `$APP_VERSION`, `$RUN_TESTS` |

---

## Part 1: Explore Built-in Environment Variables

Jenkins automatically injects metadata about the current build, node, and workspace into the shell environment.

### 1. Create a Variable Inspection Job

1. From the Jenkins Dashboard, click **+ New Item**, name it `env-variables-demo`, select **Freestyle project**, and click **OK**.
2. Scroll to **Build Steps**, click **Add build step** > **Execute shell**, and add:

```bash
echo "=== Common Jenkins Built-in Variables ==="
echo "Job Name       : $JOB_NAME"
echo "Build Number   : $BUILD_NUMBER"
echo "Build ID       : $BUILD_ID"
echo "Build URL      : $BUILD_URL"
echo "Workspace Path : $WORKSPACE"
echo "Jenkins URL    : $JENKINS_URL"
echo "Node Name      : $NODE_NAME"
echo "Java Version   : $(java -version 2>&1 | head -n 1)"

echo "=== Full Environment Dump ==="
env | sort
```

3. Click **Save**, then click **Build Now**.
4. Open **Build #1** > **Console Output** to view all available environment variables on your Ubuntu 24.04 EC2 node.

---

## Part 2: Configure Global Environment Variables

Define system-wide variables once so any job on your Jenkins server can reference them.

### 1. Add Global Properties

1. Navigate to **Manage Jenkins** > **System**.
2. Scroll down to the **Global properties** section and check **Environment variables**.
3. Click **Add** and enter:
   - **Name:** `CLOUD_PLATFORM`
   - **Value:** `AWS-EC2-Ubuntu24`
4. Click **Add** again and enter:
   - **Name:** `DEFAULT_JDK`
   - **Value:** `OpenJDK-21`
5. Click **Save** at the bottom of the page.

### 2. Verify Global Variables in a Job

1. Open `env-variables-demo` > **Configure**.
2. Append the following lines to your **Execute shell** script:

```bash
echo "=== Global Variables ==="
echo "Cloud Platform : $CLOUD_PLATFORM"
echo "Default JDK    : $DEFAULT_JDK"
```

3. Click **Save**, click **Build Now**, and verify the values appear in **Console Output**.

---

## Part 3: Create a Parameterized Build

Parameterized builds prompt users for input before execution, allowing a single job to deploy to multiple environments (`dev`, `qa`, `prod`) or toggle features dynamically.

### 1. Create the Parameterized Project

1. Return to the **Jenkins Dashboard**, click **+ New Item**, name it `parameterized-deploy-demo`, select **Freestyle project**, and click **OK**.
2. Under the **General** tab, check **This project is parameterized**.

### 2. Add Four Parameter Types

Click **Add Parameter** four times to configure each of the following types:

1. **String Parameter** (Free-text input):
   - **Name:** `APP_VERSION`
   - **Default Value:** `1.0.0`
   - **Description:** `Release version tag to deploy`

2. **Choice Parameter** (Dropdown list):
   - **Name:** `TARGET_ENV`
   - **Choices** _(enter one per line)_:
     ```text
     dev
     staging
     production
     ```
   - **Description:** `Select target deployment environment`

3. **Boolean Parameter** (Checkbox toggle):
   - **Name:** `RUN_INTEGRATION_TESTS`
   - **Default Value:** Checked (`true`)
   - **Description:** `Run integration test suite before deployment`

4. **Password Parameter** (Masked sensitive input):
   - **Name:** `DEPLOY_API_KEY`
   - **Default Value:** `default-secret-000`
   - **Description:** `Temporary deployment key (masked in console logs)`

### 3. Use Parameters in the Build Script

1. Scroll to **Build Steps**, click **Add build step** > **Execute shell**, and paste:

```bash
echo "=========================================="
echo "Starting Deployment for Build #\$BUILD_NUMBER"
echo "Infrastructure : \(CLOUD_PLATFORM (\)DEFAULT_JDK)"
echo "App Version    : \$APP_VERSION"
echo "Environment    : \$TARGET_ENV"
echo "API Key Used   : \$DEPLOY_API_KEY"
echo "=========================================="

if [ "\$RUN_INTEGRATION_TESTS" = "true" ]; then
  echo "[STEP 1] Running integration tests..."
  sleep 2
  echo "[STEP 1] All tests passed!"
else
  echo "[STEP 1] Skipping integration tests as requested."
fi

if [ "\$TARGET_ENV" = "production" ]; then
  echo "[STEP 2] Applying production safety checks for v\$APP_VERSION..."
else
  echo "[STEP 2] Deploying v\(APP_VERSION to\)TARGET_ENV sandbox..."
fi

echo "Deployment Complete!"
```

2. Click **Save**.

---

## Part 4: Run and Test Parameterized Builds

1. Notice that **Build Now** has changed to **Build with Parameters** in the left menu—click **Build with Parameters**.
2. Test a custom configuration:
   - **APP_VERSION:** `2.4.1`
   - **TARGET_ENV:** `production`
   - **RUN_INTEGRATION_TESTS:** Unchecked (`false`)
   - **DEPLOY_API_KEY:** `PROD-SECRET-999`
3. Click **Build**.
4. Open **Build #1** > **Console Output** and verify:
   - Conditional shell logic executed the `production` branch and skipped tests.
   - `DEPLOY_API_KEY` is automatically masked (`****`).
5. Click **Parameters** in the left sidebar of **Build #1** to review the exact inputs recorded for that build run.

---

## Part 5: Trigger Parameterized Builds via API (Bonus)

You can pass parameters externally using Jenkins' `buildWithParameters` endpoint from your EC2 terminal (replace `<USER>`, `<API_TOKEN>`, and `<EC2_PUBLIC_IP>`):

```bash
curl -X POST "http://<USER>:<API_TOKEN>@<EC2_PUBLIC_IP>:8080/job/parameterized-deploy-demo/buildWithParameters?APP_VERSION=3.0.0&TARGET_ENV=staging&RUN_INTEGRATION_TESTS=true"
```

---

## Key Takeaways & Best Practices

- **Case Sensitivity:** Linux shell variables are case-sensitive—always reference `$APP_VERSION` in uppercase matching the parameter name.
- **Security:** Never use a standard **String Parameter** for passwords or tokens; always use **Password Parameter** or **Credentials Parameter** so values are masked in console output and build history.
- **Auditability:** Jenkins permanently records the parameter values used for every historical build under the **Parameters** tab.
