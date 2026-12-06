# Module 02: Git & GitHub Collaboration (4 Hours)

In DevOps, **everything is stored as code**—application source code, Dockerfiles, Kubernetes manifests, Jenkinsfiles, and Terraform configurations. **Git** tracks every change made to those files, and **GitHub** allows teams to collaborate, review code, and trigger automated CI/CD pipelines.

In this module, we will install **Git for Windows** on your **Windows 11 laptop**, learn how Git tracks changes under the hood, and practice real-world team collaboration workflows on GitHub.

---

## 🎯 Objectives

By the end of this 4-hour module, you will be able to:

1. Explain the difference between **Git** (local version control) and **GitHub** (cloud hosting & collaboration).
2. Install and configure Git on **Windows 11** and track changes using the three Git areas (**Working Directory → Staging Area → Repository**).
3. Connect your Windows 11 machine securely to GitHub using **SSH keys**.
4. Create feature branches, merge changes, and resolve **merge conflicts** cleanly in VS Code.
5. Fork repositories, open **Pull Requests (PRs)**, write `.gitignore` rules, and undo mistakes safely (`git restore`, `git reset`, `git revert`).

---

## 🗓️ 4-Hour Lab Breakdown

| Lab                                                             | Topic                                              | Duration | Key Commands & Concepts                                                                                       |
| :-------------------------------------------------------------- | :------------------------------------------------- | :------: | :------------------------------------------------------------------------------------------------------------ |
| **[Lab 01](./labs/01-git-basics-and-local-workflow.md)**        | **Git Fundamentals & Local Workflow (Windows 11)** |   1 Hr   | Git for Windows setup, `git config`, `git init`, `git status`, `git add`, `git commit`, `git log`, `git diff` |
| **[Lab 02](./labs/02-github-remotes-and-ssh.md)**               | **Connecting Windows 11 to GitHub via SSH**        |   1 Hr   | `ssh-keygen`, GitHub SSH keys, `git remote add`, `git push`, `git pull`, `git clone`                          |
| **[Lab 03](./labs/03-branching-merging-and-conflicts.md)**      | **Branching, Merging & Conflict Resolution**       |   1 Hr   | `git branch`, `git switch -c`, `git merge`, resolving conflicts in VS Code                                    |
| **[Lab 04](./labs/04-pull-requests-and-git-best-practices.md)** | **Pull Requests, `.gitignore` & Undoing Mistakes** |   1 Hr   | Fork & PR workflow, `.gitignore`, `git restore`, `git revert`                                                 |

---

## ✅ Module 02 Completion Checklist

- [ ] Installed **Git for Windows** and opened **Git Bash** on Windows 11
- [ ] Configured `user.name`, `user.email`, and VS Code as your default Git editor
- [ ] Connected Windows 11 to your GitHub account via SSH (`ssh -T git@github.com`)
- [ ] Created a local repository, committed changes, and pushed to GitHub
- [ ] Intentionally created and resolved a merge conflict on a feature branch
- [ ] Forked this bootcamp repository and opened a practice Pull Request
