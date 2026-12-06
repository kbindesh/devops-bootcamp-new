# Lab 03: Environment Variables & Shell Configuration (1 Hour)

Applications, Docker containers, Jenkins pipelines, and AWS CLI tools rely heavily on **Environment Variables** to pass configuration (like database URLs, API keys, and region settings) without hardcoding them into source code.

---

## Part 1: Viewing & Creating Temporary Environment Variables

Connect to your Ubuntu EC2 instance and explore existing environment variables:

```bash
# 1. Print all active environment variables
printenv

# 2. Print specific built-in variables using \$
echo "Current User: \$USER"
echo "Home Directory: \$HOME"
echo "Default Shell: \$SHELL"
echo "Executable Search Path: \$PATH"
```

### Local Shell Variables vs. Exported Environment Variables

```bash
# 1. Set a local shell variable (NO spaces around the '=' sign!)
APP_ENV="development"
echo \$APP_ENV

# 2. Check if child processes (like a subshell or script) can see it:
bash -c 'echo "Inside child process: \$APP_ENV"'
# Output is empty! Local variables are NOT inherited by child processes.

# 3. Use 'export' to promote it to a true Environment Variable
export APP_ENV="production"
bash -c 'echo "Inside child process: \$APP_ENV"'
# Now it prints: Inside child process: production

# 4. Remove an environment variable
unset APP_ENV
```

---

## Part 2: Understanding the `$PATH` Variable

When you type `ls`, `mkdir`, or `python3`, how does Linux know where that program lives? It searches the directories listed inside `$PATH` from left to right.

```bash
# 1. Inspect your current PATH (directories separated by colons ':')
echo \$PATH

# 2. Check where a specific command binary is stored
which ls
which python3

# 3. Create a custom script inside a personal ~/bin folder
mkdir -p ~/bin
cat << 'EOF' > ~/bin/sysinfo
#!/bin/bash
echo "Host: \((hostname) \vert{} Uptime:\)(uptime -p)"
EOF
chmod +x ~/bin/sysinfo

# 4. Try running 'sysinfo' directly without typing ~/bin/sysinfo:
sysinfo
# Fails with "command not found" because ~/bin is not in \$PATH yet!

# 5. Append ~/bin to your \$PATH and run it again:
export PATH="PATH:HOME/bin"
sysinfo
```

---

## Part 3: Making Variables Permanent (`~/.bashrc` vs. `~/.profile`)

Any variable created with `export` in your terminal disappears as soon as you log out or close your SSH session. To make variables permanent, add them to your shell startup files:

| File                                    | When It Runs                                                 | Best Used For                                                                        |
| :-------------------------------------- | :----------------------------------------------------------- | :----------------------------------------------------------------------------------- |
| **`~/.bashrc`**                         | Every time you open an interactive Bash terminal or subshell | Command `alias` shortcuts, shell prompt styling, tool completions                    |
| **`~/.profile`** (or `~/.bash_profile`) | Once when you first log in to the server (e.g., via SSH)     | Permanent environment variables (`JAVA_HOME`, `AWS_DEFAULT_REGION`, `$PATH` updates) |

> 💡 **Note on Ubuntu:** Ubuntu's default `~/.profile` automatically loads `~/.bashrc` if it exists, so engineers frequently place custom exports and aliases at the bottom of `~/.bashrc` for convenience.

### Hands-On: Persisting Variables & DevOps Aliases

1. Open `~/.bashrc` in `nano` or `vi`:
   ```bash
   nano ~/.bashrc
   ```
2. Scroll to the very bottom of the file and add these lines:

   ```bash
   # --- Custom DevOps Bootcamp Settings ---
   export APP_ENV="staging"
   export AWS_DEFAULT_REGION="ap-south-1"
   export PATH="PATH:HOME/bin"

   # Helpful DevOps Aliases
   alias ll='ls -alF'
   alias ports='sudo ss -tulpn'
   alias update='sudo apt update && sudo apt upgrade -y'
   ```

3. Save and exit (`Ctrl+O`, `Enter`, `Ctrl+X`).
4. **Apply changes immediately** without logging out using `source`:
   ```bash
   source ~/.bashrc
   ```
5. Test your permanent setup:
   ```bash
   echo \$APP_ENV
   echo \$AWS_DEFAULT_REGION
   sysinfo
   ports
   ```
6. **Verify Persistence:** Type `exit` to close your SSH session, reconnect via `ssh` from your laptop, and run `echo $APP_ENV` and `sysinfo`—they still work!
