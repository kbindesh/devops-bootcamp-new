# # Module 00: Prerequisites & Accounts Setup (2 Hours)

Welcome to the bootcamp! You do **not** need prior experience with Linux, Git, or cloud platforms to start. In this initial session, we will set up the basic accounts and terminal application you need to connect to our AWS cloud servers later.

> 💡 **Note:** We will install and learn individual DevOps tools (`git`, `aws`, `docker`, `kubectl`, `terraform`, etc.) step-by-step on our cloud servers inside their respective modules.

---

## 🎯 Objectives

By the end of this setup session, you will have:

1. A working terminal application with an SSH client on your laptop.
2. A free **GitHub** account (for storing and submitting your lab work).
3. A secured **AWS Free Tier** account with a **$5 USD Billing Alarm** (where we will launch our Ubuntu/Amazon Linux VMs).
4. A code editor (**VS Code**) installed on your laptop.

---

## 💻 Step 1: Prepare Your Terminal & Code Editor

You only need a basic terminal with SSH to connect to your AWS Linux VM:

- **Windows Users:** Open the built-in **PowerShell**.
- **macOS Users:** Open the built-in **Terminal** app (`Cmd + Space` → type `Terminal`).
- **Linux Users:** Open your built-in **Terminal** app.

### Install a Code Editor (VS Code)

- Download and install **[Visual Studio Code (VS Code)](https://visualstudio.com)** for your operating system.
- It will make reading and editing code, scripts, and YAML files much easier throughout the course.

---

## 🐙 Step 2: Create a Free GitHub Account

We use GitHub to host all course materials and review your lab exercises.

1. Go to [github.com](https://github.com) and click **Sign up**.
2. Create a free personal account using your email address.
3. Verify your email address and bookmark this bootcamp repository.

---

## ☁️ Step 3: Set Up Your AWS Free Tier Account

Follow the beginner-friendly, click-by-click guide in **[`01-aws-cloud-infrastructure/setup-aws-account.md`](../01-aws-cloud-infrastructure/setup-aws-account.md)** to:

1. Sign up for a free AWS account.
2. Enable Multi-Factor Authentication (MFA) to keep your account safe.
3. Set up a **$5 USD Billing Alert** so you never get surprised by unexpected charges.

_(Skip the CLI/access key section of the AWS guide for now—we will set that up together in AWS Module!)_

---

## ✅ Module 00 Completion Checklist

Before starting Module 01, make sure you have checked off these four items:

- [ ] Terminal app opens on your laptop and `ssh -V` prints a version number
- [ ] **VS Code** is installed
- [ ] **GitHub** account created and logged in
- [ ] **AWS Free Tier** account created with MFA and a **$5 Billing Alarm** active
