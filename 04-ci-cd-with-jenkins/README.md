# Module 04: Build Automation & Continuous Integration with `Maven`, `SonarQube` & `Jenkins` (11 Hours)

Before application code can be deployed to a server, packaged into a Docker container, or rolled out to Kubernetes, it must be **compiled, tested, and packaged** into a deployable artifact (such as a `.jar` or `.war` file).

In this module, you will master **Apache Maven** for Java build automation and set up a **Jenkins CI server on an AWS Ubuntu EC2 instance** to automate builds, unit tests, and artifact archiving whenever code is pushed to GitHub.

---

## 🎯 Objectives

By the end of this 8-hour module, you will be able to:

1. Explain **Continuous Integration (CI)** and how build tools fit into the DevOps lifecycle.
2. Understand the structure of a Maven project (`pom.xml`) and run core Maven lifecycle phases (`validate`, `compile`, `test`, `package`, `clean`).
3. Install and configure **Jenkins** on an AWS Ubuntu EC2 instance (`t3.small` or `t3.medium`).
4. Build both **Freestyle Jobs** and **Declarative Pipelines (`Jenkinsfile`)** stored in GitHub.
5. Configure **GitHub Webhooks** to automatically trigger Jenkins pipelines on every `git push` and archive `.jar` build artifacts.

---

## 🗓️ 8-Hour Lab Breakdown

| Lab                                                         | Topic                                             | Duration | Key Commands & Concepts                                                                                              |
| :---------------------------------------------------------- | :------------------------------------------------ | :------: | :------------------------------------------------------------------------------------------------------------------- |
| **[Lab 01](./labs/01-maven-build-lifecycle.md)**            | **Apache Maven & Build Lifecycle**                |  2 Hrs   | `pom.xml`, dependencies, `mvn compile`, `mvn test`, `mvn clean package`, `.jar` artifacts                            |
| **[Lab 02](./labs/02-jenkins-installation-and-setup.md)**   | **Installing & Securing Jenkins on AWS EC2**      | 0.5 Hrs  | Java 17 + Jenkins setup on Ubuntu EC2, Security Group port `8080`, plugins, tool configuration                       |
| **[Lab 03](./labs/03-create-freestyle-job.md)**             | **Freestyle Jobs**                                | 0.5 Hrs  | Create Freestyle jenkins jobs                                                                                        |
| **[Lab 04](./labs/04-jenkins-triggers.md)**                 | **Jenkins Triggers**                              |  1 Hrs   | GitHub Webhooks, Trigger Jenkins jobs/pipelines automatically                                                        |
| **[Lab 05](./labs/05-manage-plugins.md)**                   | **Manage Jenkins Plugins**                        | 0.5 Hrs  | Jenkins plugins used in various use-cases                                                                            |
| **[Lab 06](./labs/06-manage-credentials.md)**               | **Manage Credentials**                            | 0.5 Hrs  | Storing sensitive information on Jenkins using `credential manager`                                                  |
| **[Lab 07](./labs/07-integrate-jenkins-with-github.md)**    | **Integrate Jenkins with GitHub**                 |  1 Hrs   | Securely connect Jenkins with your GitHub account using PAT, private repository                                      |
| **[Lab 08](./labs/08-github-webhook-trigger.md)**           | **GitHub Webhook Trigger**                        | 0.5 Hrs  | Automate Jenkins job trigger based on GitHub events using `webhook`                                                  |
| **[Lab 09](./labs/09-freestyle-project-for-mvn-app.md)**    | **Create a Freestyle Job Maven App**              | 0.5 Hrs  | Create an end-to-end Jenkins freestyle job for Maven application                                                     |
| **[Lab 10](./labs/10-configure-jenkins-with-agents.md)**    | **Configure Jenkins with Agents**                 |  1 Hrs   | Distributed Architecture, Create Jenkins with an Agent/Node and assign a task to it                                  |
| **[Lab 11](./labs/11-create-jenkins-pipeline.md)**          | **Jenkins Pipelines & Declarative `Jenkinsfile`** |  1 Hrs   | `pipeline`, `agent`, `stages`, `steps`, `post` actions, storing `Jenkinsfile` in Git                                 |
| **[Lab 12](./labs/12-integrate-sonarqube-with-jenkins.md)** | **Integrate Jenkins with SonarQube**              |  1 Hrs   | Static Code Analysis, Setup SonarQube, quality gates, quality profiles, integrate sonarqube with Jenkins CI pipeline |
| **[Lab 13](./labs/13-troubleshooting.md)**                  | **Troubleshooting Jenkins**                       | 0.5 Hrs  | Common Jenkins issues, errors messages, troubleshooting                                                              |
| **[Lab 14](./labs/15-post-action-sending-email-alerts.md)** | **Post-build Actions**                            |  0 Hrs   | Various Post-build actions in Jenkins pipelines                                                                      |

---

## ⚠️ Important AWS Instance & Cost Notes

- **Instance Sizing:** Jenkins requires at least **2 GB RAM** to run smoothly alongside Maven builds. Use **`t3.small`** (2 vCPU, 2 GB RAM) or **`t3.medium`** (2 vCPU, 4 GB RAM) rather than `t2.micro`.
- **Cost Hygiene:** **Stop** your Jenkins EC2 instance at the end of each day so you only pay for active lab hours (~$0.02–$0.04/hr).

---

## ✅ Module 04 Completion Checklist

- [ ] Built and tested `sample-java-app` using `mvn clean package` and executed the resulting `.jar`
- [ ] Installed Jenkins on an Ubuntu EC2 server and accessed the dashboard on port `8080`
- [ ] Created a Declarative `Jenkinsfile` inside your GitHub repository
- [ ] Configured a **GitHub Webhook** so pushing a commit automatically triggers a Jenkins build
