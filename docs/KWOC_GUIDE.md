# AuralisOS × KWoC 2026: Beginner's Contribution Guide

**Never contributed to open source before? Start here.** This guide takes you from zero to your first merged pull request (PR) in AuralisOS during Kharagpur Winter of Code 2026, one step at a time.

| | |
| :--- | :--- |
| **Project** | [AuralisOS](https://github.com/Swatikantamishra8/AuralisOS), a lightweight Debian 13 based Linux distribution for older and low memory computers |
| **Mentors** | Subham Sahu (Co-Founder, Maintainer, KWoC Mentor) · Prof. Swatikanta Mishra (Founder, Project Owner, Co-Mentor) |
| **KWoC registration** | [kwoc.kossiitkgp.org](https://kwoc.kossiitkgp.org) |
| **Discord** | [discord.gg/FN86undGS3](https://discord.gg/FN86undGS3) |
| **Issues** | [github.com/Swatikantamishra8/AuralisOS/issues](https://github.com/Swatikantamishra8/AuralisOS/issues) |

---

## Contents

1. [What is KWoC?](#1-what-is-kwoc)
2. [Important dates](#2-important-dates)
3. [What you need to pass KWoC](#3-what-you-need-to-pass-kwoc)
4. [Step 1: Register as a KWoC student](#step-1-register-as-a-kwoc-student)
5. [Step 2: Set up your computer](#step-2-set-up-your-computer)
6. [Step 3: Join the Discord](#step-3-join-the-discord)
7. [Step 4: Get to know AuralisOS](#step-4-get-to-know-auralisos)
8. [Step 5: Pick an issue](#step-5-pick-an-issue)
9. [Step 6: Fork, clone and create a branch](#step-6-fork-clone-and-create-a-branch)
10. [Step 7: Build and test your change](#step-7-build-and-test-your-change)
11. [Step 8: Commit and push](#step-8-commit-and-push)
12. [Step 9: Open a pull request](#step-9-open-a-pull-request)
13. [Step 10: Handle review comments](#step-10-handle-review-comments)
14. [Fixing common Git problems](#fixing-common-git-problems)
15. [Do's and don'ts](#dos-and-donts)
16. [Writing your KWoC blog report](#writing-your-kwoc-blog-report)
17. [Need help?](#need-help)

---

## 1. What is KWoC?

**Kharagpur Winter of Code (KWoC)** is a 5 week online program run by the **Kharagpur Open Source Society (KOSS), IIT Kharagpur**, for students who are new to open source.

- It is **free** and **fully online**. You can join from any college. You do **not** need to be an IIT student.
- There is **no selection round**. You are in as soon as you register.
- It is **not an internship**. It is a guided way to learn how real open source projects work, and good practice for programs like Google Summer of Code.
- You need about **1 to 2 hours a day**.
- Finish the program and you get a **KWoC completion certificate**, and every merged PR shows up on your GitHub profile forever.

You do **not** need to know operating systems already. If you know a little **C, Go, shell scripting or Markdown**, or are simply willing to learn, there is work for you here.

## 2. Important dates

| Date | What happens |
| :--- | :--- |
| 5 December 2026 | Student registration opens |
| **10 December 2026** | **Coding period starts.** Only PRs opened from this date count |
| **31 December 2026** | **Mid evaluation** |
| **15 January 2027** | **End evaluation** |
| 20 January 2027 | Report (blog) submission deadline |
| 31 January 2027 | Results and certificates |

Always check [kwoc.kossiitkgp.org](https://kwoc.kossiitkgp.org) for the latest official dates.

## 3. What you need to pass KWoC

According to the official KWoC FAQ:

| Checkpoint | Requirement |
| :--- | :--- |
| Mid evaluation (31 Dec) | **At least 1 merged PR** |
| End evaluation (15 Jan) | **At least 1 more merged PR** after the mid evaluation |
| Report (20 Jan) | **A blog post** describing how you contributed |

Some rules that catch people out:

- **Only merged PRs count.** An open or closed PR does not count.
- Open your PRs from the **same GitHub account** you used to register on KWoC.
- **Do not change your GitHub username** during the program, or your contributions will not be tracked.
- KWoC suggests aiming for **at least one merged PR per week**. Do not leave everything for the last few days, because reviews take time.
- You need to clear **both** evaluations to get the certificate.

## Step 1: Register as a KWoC student

1. Go to **[kwoc.kossiitkgp.org](https://kwoc.kossiitkgp.org)**.
2. Click **Register** (or **Login**), choose **Student**, and sign in with **GitHub**.
3. Fill in the student form (name, college, email).
4. After registering, open the **Projects** page and find **AuralisOS**.

Register as early as possible. Your contribution chart starts tracking from registration.

## Step 2: Set up your computer

### 2.1 Create a GitHub account

If you do not have one, sign up at [github.com](https://github.com). Use a professional username. Recruiters will see it.

### 2.2 Get a Linux environment

AuralisOS is a Linux distribution, so you work on Linux. Pick one:

| Your computer | What to do |
| :--- | :--- |
| Already on Linux (Ubuntu, Mint, Debian, Fedora) | You are ready |
| Windows 10 or 11 | Install **WSL2** with Ubuntu: open PowerShell as admin and run `wsl --install`, then restart |
| Windows or Mac and you prefer a full desktop | Install Ubuntu or Linux Mint inside **VirtualBox** |

### 2.3 Install Git and tell it who you are

```bash
sudo apt update
sudo apt install git
git config --global user.name "Your Name"
git config --global user.email "your-github-email@example.com"
```

**Tip:** to keep your personal email private, use the "noreply" address shown at GitHub → Settings → Emails.

### 2.4 Learn the Git basics (1 to 2 hours)

If Git is new to you, spend an evening here first:

- [KOSS Git and GitHub workshop material](https://github.com/kossiitkgp/events/tree/main/2023/Spring/Git-github)
- [Git Immersion](https://gitimmersion.com/index.html) (hands-on practice)
- [opensource.guide](https://opensource.guide) (how open source works)

## Step 3: Join the Discord

Join **[discord.gg/FN86undGS3](https://discord.gg/FN86undGS3)** and say hello.

| Channel | Use it for |
| :--- | :--- |
| `#announcements` | Important updates from mentors |
| `#kwoc-2026` | Anything about KWoC (dates, evaluations, which issue to pick) |
| `#help` | Build and setup problems |
| `#dev` | Code and pull request discussion |

A good first message looks like this:

> Hi everyone, I'm Riya, a 2nd year B.Tech CSE student from ABC College. I've registered for KWoC 2026 and I know some C and Python. I'm reading the CONTRIBUTING guide and looking at the good first issues. Excited to learn!

Ask questions in **public channels**, not in DMs, so others with the same doubt can learn too.

## Step 4: Get to know AuralisOS

Spend 30 minutes reading these before you touch any code:

1. **[README.md](https://github.com/Swatikantamishra8/AuralisOS/blob/main/README.md)**: what the project is and how it is built
2. **[CONTRIBUTING.md](https://github.com/Swatikantamishra8/AuralisOS/blob/main/CONTRIBUTING.md)**: the official rules for contributing (this guide is the beginner friendly version)
3. **[BRANDING.md](https://github.com/Swatikantamishra8/AuralisOS/blob/main/BRANDING.md)**: colors and design rules, if you work on UI

### Where things live

| Folder | What it contains | Language |
| :--- | :--- | :--- |
| `src/auralis-shell` | Taskbar, launcher, Control Center | C, GTK4 |
| `src/auralis-taskmgr` | Task manager | C, GTK4 |
| `src/auralis-store` | App store | C, GTK4 |
| `src/auralis-dashboard` | System dashboard | C, GTK4 |
| `src/auralis-welcome` | First boot welcome screen | C, GTK4 |
| `src/auralis-installer` | Graphical installer | C, GTK4, shell |
| `src/auralis-router` | Multi-world binary router | Go |
| `build/debian` | Debian 13 ISO build configuration | Shell, config |
| `scripts` | Build scripts and the QEMU test runner | Shell |
| `.github/workflows` | CI that builds the ISOs on every PR | YAML |

**No C experience?** Documentation, shell scripts, build and CI issues are a great way in.

## Step 5: Pick an issue

1. Open the **[issue list](https://github.com/Swatikantamishra8/AuralisOS/issues)**.
2. Filter by label:

| Label | Meaning |
| :--- | :--- |
| `good first issue`, `easy` | Small, well described. **Start here** |
| `moderate` | Needs some C, GTK4, shell or Linux knowledge |
| `KWoC` | Reserved for KWoC 2026 participants |

3. Open an issue and **read all of it, including every comment**. If someone is already assigned or working on it, choose another one.
4. **Comment to ask for it.** Show you understood the problem:

> Hi, I'm a KWoC 2026 participant and I'd like to work on this. My plan is to update `make clean` so it also removes the `dist/` folder and the built app binaries, then test it by running a build followed by `make clean`. Could you please assign this to me?

5. **Wait until a mentor assigns you** before you start coding. This prevents two people doing the same work.

**Rules for issues**

- Work on **one issue at a time**. Once your PR is merged, pick the next one.
- If you are assigned and cannot continue, comment and say so, so someone else can take it.
- Found a bug or have an idea? Open a **new issue** with the Bug report or Feature request template.

## Step 6: Fork, clone and create a branch

**Fork:** open the [AuralisOS repository](https://github.com/Swatikantamishra8/AuralisOS) and click **Fork** (top right). This creates your own copy at `github.com/<your-username>/AuralisOS`.

**Clone your fork and link the original repository:**

```bash
git clone https://github.com/<your-username>/AuralisOS.git
cd AuralisOS
git remote add upstream https://github.com/Swatikantamishra8/AuralisOS.git
git remote -v        # you should see both origin and upstream
```

- `origin` is **your fork**, where you push
- `upstream` is the **original project**, where you get the latest changes

**Create a new branch for every issue.** Never work directly on `main`.

```bash
git fetch upstream
git switch -c fix-make-clean upstream/main
```

## Step 7: Build and test your change

### Install the tools (Debian, Ubuntu, Linux Mint)

```bash
sudo apt install git make docker.io qemu-system-x86 ovmf
sudo apt install build-essential pkg-config libgtk-4-dev libgtk4-layer-shell-dev golang
sudo usermod -aG docker "$USER"    # then log out and log back in
```

### Building one desktop app (fastest)

```bash
make help                            # lists every build target
make -C src/auralis-taskmgr          # builds the task manager
./src/auralis-taskmgr/auralis-taskmgr
```

### Building the full ISO (only when your issue needs it)

```bash
make builder-debian    # one time only: builds the Docker build image
make iso-debian        # output: dist/auralis-os-debian-x86_64.iso
```

The first ISO build downloads many packages and can take **15 to 40 minutes**. You do **not** need an ISO for documentation changes or most app changes.

### ⚠️ Test only inside a virtual machine

> **Never run the AuralisOS installer, `Auralis-Installer.exe` or `iso-metal` images on your own computer.** The installer writes to disks and can erase your data.

The project's test script boots the ISO from a virtual CD-ROM with **no virtual hard disk attached**, so nothing can be overwritten:

```bash
bash scripts/test-qemu.sh dist/auralis-os-debian-x86_64.iso
bash scripts/test-qemu.sh dist/auralis-os-debian-x86_64.iso --uefi
```

### Before you commit

- C code compiles **without new warnings**, uses **4 space indentation** and **GTK4** APIs (no old GTK3 calls)
- Shell scripts keep `set -euo pipefail` and quote variables. Run `shellcheck` on them if you can
- UI changes follow [BRANDING.md](https://github.com/Swatikantamishra8/AuralisOS/blob/main/BRANDING.md). Take a **screenshot** for your PR

## Step 8: Commit and push

**See what changed:**

```bash
git status
git diff
```

**Add only the files you meant to change** (never built binaries or ISO files):

```bash
git add Makefile
git commit -m "fix(build): remove dist and app binaries in make clean"
```

AuralisOS uses **Conventional Commits**: `type(scope): short summary`

| Type | Use it for | Example |
| :--- | :--- | :--- |
| `feat` | New feature | `feat(store): show download progress` |
| `fix` | Bug fix | `fix(taskmgr): keep sort order after refresh` |
| `docs` | Documentation only | `docs(readme): add Debian build steps` |
| `ci` | GitHub Actions | `ci: add shellcheck workflow` |
| `refactor` | Cleanup with no behavior change | `refactor(shell): split launcher code` |
| `chore` | Maintenance | `chore: update .gitignore` |

**Push your branch to your fork:**

```bash
git push -u origin fix-make-clean
```

## Step 9: Open a pull request

1. Open your fork on GitHub. A banner will say **"Compare & pull request"**. Click it.
2. Check that the PR goes **from** `your-username:fix-make-clean` **into** `Swatikantamishra8:main`.
3. Write a clear title, the same style as your commit message.
4. In the description:

```markdown
Fixes #12

## What this PR does
`make clean` now also removes the `dist/` folder and the built app binaries.

## How I tested it
1. Ran `make -C src/auralis-taskmgr` to build the app
2. Ran `make clean`
3. Checked that `dist/` and `src/auralis-taskmgr/auralis-taskmgr` are gone

## Screenshots
(for UI changes only)
```

`Fixes #12` links the issue and closes it automatically when the PR is merged.

**PR checklist**

- [ ] Links the issue (`Fixes #N`)
- [ ] Focused on one issue, with no unrelated files or binaries
- [ ] Builds, and you tested it
- [ ] Screenshots for visible UI changes
- [ ] CI checks are green (they run automatically)

## Step 10: Handle review comments

A mentor will review your PR. **Being asked for changes is normal.** It happens to everyone, including experienced developers.

1. Read each comment carefully. If something is unclear, ask in the PR.
2. Make the changes on the **same branch**:

```bash
git add <files>
git commit -m "fix(build): address review comments"
git push
```

The PR updates automatically. **Do not open a new PR** for the same issue.

3. Reply to each comment ("Done, thanks!"), or explain politely if you disagree.
4. Be patient. Mentors review in their free time. If there is no reply for 2 to 3 days, post **one** polite reminder in the PR or in `#kwoc-2026`.

## Fixing common Git problems

**"My fork is behind the main project"**

```bash
git fetch upstream
git switch main
git merge upstream/main
git push origin main
```

**"My PR has merge conflicts"**

```bash
git switch your-branch
git fetch upstream
git rebase upstream/main
# open each conflicted file, keep the correct lines, delete the <<<<<<< ======= >>>>>>> markers
git add <fixed-files>
git rebase --continue
git push --force-with-lease
```

**"I committed on main by mistake"**

```bash
git switch -c my-new-branch      # your commit moves with you to the new branch
git switch main
git reset --hard upstream/main   # resets your local main to match the project
```

**"I made a typo in my last commit message"** (before pushing)

```bash
git commit --amend -m "fix(build): correct message"
```

Stuck for more than 30 minutes? Ask in `#help` with the **exact command** you ran and the **full error**.

## Do's and don'ts

**✅ Do**

- Read the issue **and all its comments** before asking for it
- Explain **how** you plan to solve the issue when you ask for it
- Keep each PR small and focused on **one** issue
- Test your change and say **how** you tested it
- **Understand every line** you submit. If you use AI tools, make sure you can explain the code yourself, because mentors will ask
- Help other beginners on Discord. Reviewing others' PRs is a contribution too

**❌ Don't**

- Comment "assign me" on many issues at once
- Start coding before you are assigned
- Open a PR for an issue someone else is working on
- Submit generated changes you cannot explain
- Ping or DM mentors again and again
- Run the installer or `iso-metal` images on your real computer
- Change your GitHub username during KWoC

## Writing your KWoC blog report

The final report is a **blog post** about your journey. Publish it on [Medium](https://medium.com), [Hashnode](https://hashnode.com), [dev.to](https://dev.to) or your own site.

A good structure:

1. **Introduction**: who you are and why you joined KWoC
2. **About AuralisOS**: what the project does, in 2 or 3 lines
3. **What I worked on**: each issue and PR, with links
4. **Challenges**: what went wrong and how you fixed it
5. **What I learned**: Git, C, GTK4, Linux, open source etiquette
6. **Thanks**: to your mentors and the KOSS team
7. **What's next**: how you plan to keep contributing

Add screenshots of your work and links to your merged PRs. Honest stories about what you struggled with are much better than polished summaries.

## Need help?

| Question about | Where to ask |
| :--- | :--- |
| Setup or build errors | Discord `#help` |
| KWoC rules, dates, which issue to pick | Discord `#kwoc-2026` |
| A specific issue or PR | Comment on that issue or PR on GitHub |
| KWoC program problems (registration, evaluation) | KOSS via the [KWoC website](https://kwoc.kossiitkgp.org) |

**Mentors**

- **Subham Sahu**, Co-Founder, Maintainer and KWoC Mentor ([@subham-sahu06](https://github.com/subham-sahu06))
- **Prof. Swatikanta Mishra**, Founder, Project Owner and Co-Mentor ([@Swatikantamishra8](https://github.com/Swatikantamishra8))

---

Everyone was a beginner once. Your first PR does not have to be big. It just has to be yours. Welcome to AuralisOS 🐧
