# Contributing to Linux Audio Optimizer

Thank you for your interest in improving the **Linux Audio Optimizer**! This project is community-focused, and we welcome contributions ranging from bug fixes and installer enhancements to custom hardware EQ presets.

---

## 🛡️ Branch Protection Guide

To maintain repository stability and ensure all changes are automatically validated by the GitHub Actions CI suite, **direct pushes to the `main` branch are restricted.** All contributors, including maintainers, must submit changes via Pull Requests (PRs).

### How to Configure Branch Protection on GitHub:
As the repository owner, you must enable these rules on github.com:

1. Open your repository page on GitHub: [github.com/swadhinbiswas/HiFiLinux](https://github.com/swadhinbiswas/HiFiLinux)
2. Click on the **Settings** tab in the top navigation bar.
3. Under the **Code and automation** section on the left sidebar, click on **Branches**.
4. Click the **Add branch protection rule** button.
5. In the **Branch name pattern** field, type: `main` (or `master` if using master).
6. Enable the following settings:
    *   ☑ **Require a pull request before merging**: This prevents direct pushes and requires a Pull Request.
        *   *(Optional)* Check **Require approvals** if you want to require code review.
    *   ☑ **Require status checks to pass before merging**: This prevents merging if tests fail.
        *   ☑ **Require branches to be up to date before merging**.
        *   In the search box below, search for and select: `validate` (this matches our GitHub Actions job in `.github/workflows/ci.yml`).
7. Click the **Create** button at the bottom of the page (you may need to input your GitHub password).

---

## 🎧 How to Contribute Custom Headset Presets

If you have optimized the frequency response for a specific headset using EasyEffects and want to share it with the community:

### 1. Export the Preset from EasyEffects
1. Configure your Equalizer (and optional Limiter) filters in the EasyEffects GUI.
2. Go to **Presets** (top right) -> Name your preset using lowercase and hyphens (e.g., `sony-wh-1000xm4`) -> Click **Save**.
3. Locate the saved `.json` file:
    *   **Native:** `~/.config/easyeffects/output/sony-wh-1000xm4.json`
    *   **Flatpak:** `~/.var/app/com.github.wwmm.easyeffects/config/easyeffects/output/sony-wh-1000xm4.json`

### 2. Add the Preset to the Repository
1. Copy your `.json` file into the `presets/headset/` directory of your cloned repository.
2. Ensure the JSON is formatted and clean:
    ```bash
    jq . presets/headset/your-headset.json > temp.json && mv temp.json presets/headset/your-headset.json
    ```

### 3. Update the Installer and Diagnostic Scripts
To make your profile auto-detectable:
1. **`install.sh`**:
   Ensure the copy loop includes your new preset. (Currently, the copier automatically mirrors all files inside the `presets/` folder, but double-check your path).
2. **`scripts/benchmark.sh`**:
   Add detection rules for your hardware. For example:
   ```bash
   if grep -qi "Sony\|WH-1000XM4" /proc/asound/cards; then
       echo "[SUCCESS] Sony WH-1000XM4 detected!"
       echo "          -> Apply the preset 'headset/sony-wh-1000xm4' in EasyEffects."
   fi
   ```
3. **`README.md`**:
   List your headset under the supported profiles section.

---

## 💻 Code & Scripting Guidelines

### Shell Scripting Standards
*   Always include `set -euo pipefail` at the top of your scripts to catch errors early.
*   Avoid using `cat` to pipe file contents to commands like `sed` or `grep` (ShellCheck style warning `SC2002`). Use direct redirection or argument files:
    *   **Bad:** `cat file.txt | grep "pattern"`
    *   **Good:** `grep "pattern" file.txt`
*   Use `awk` for floating-point calculations instead of `bc` to keep dependencies to a minimum.

### Pull Request Workflow
1. Create a descriptive local feature branch:
   ```bash
   git checkout -b feature/add-headset-sony-xm4
   ```
2. Make your additions and verify code syntax locally:
   ```bash
   bash -n install.sh scripts/*.sh
   find presets -name "*.json" -exec jq . {} +
   ```
3. Commit your changes following conventional commits formatting:
   ```bash
   git commit -m "feat(presets): add Sony WH-1000XM4 calibration profile"
   ```
4. Push to your fork/branch and open a **Pull Request** on GitHub.
5. Wait for the automated CI run to complete. Correct any lint or syntax issues flagged by the workflow.
