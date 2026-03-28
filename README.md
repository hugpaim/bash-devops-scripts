# 💻 bash-devops-scripts

> A curated collection of Bash scripts for everyday DevOps automation — system management, Docker operations, Git workflows, AWS tasks, and general utilities.

![Bash](https://img.shields.io/badge/Bash-4EAA25?style=flat-square&logo=gnubash&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-FCC624?style=flat-square&logo=linux&logoColor=black)
![Docker](https://img.shields.io/badge/Docker-2496ED?style=flat-square&logo=docker&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-FF9900?style=flat-square&logo=amazonaws&logoColor=white)

---

## 📁 Structure

```
bash-devops-scripts/
├── system/
│   ├── sysinfo.sh          # System resource overview
│   ├── disk-cleanup.sh     # Safe disk space cleanup
│   └── user-setup.sh       # Provision new Linux user
├── docker/
│   ├── prune-all.sh        # Remove unused Docker resources
│   ├── container-stats.sh  # Live container resource usage
│   └── backup-volume.sh    # Backup a Docker volume to tar.gz
├── git/
│   ├── repo-init.sh        # Init repo with best-practice structure
│   └── cleanup-branches.sh # Delete merged local + remote branches
├── aws/
│   ├── ec2-list.sh         # List all EC2 instances across regions
│   └── s3-sync.sh          # Sync local dir to S3 with progress
└── utils/
    ├── log-rotate.sh       # Log rotation with compression
    └── port-check.sh       # Check if port is open on remote host
```

## 🚀 Usage

```bash
# Clone
git clone https://github.com/hugpaim/bash-devops-scripts.git
cd bash-devops-scripts

# Make a script executable
chmod +x system/sysinfo.sh

# Run it
./system/sysinfo.sh
```

## 📋 Scripts

| Script | Category | Description |
|--------|----------|-------------|
| `sysinfo.sh` | System | CPU, memory, disk and load overview |
| `disk-cleanup.sh` | System | Remove logs, tmp files, apt cache safely |
| `user-setup.sh` | System | Create user, SSH key, sudo access |
| `prune-all.sh` | Docker | Remove stopped containers, dangling images, unused volumes |
| `container-stats.sh` | Docker | Live resource usage table for all containers |
| `backup-volume.sh` | Docker | Backup named volume to compressed archive |
| `repo-init.sh` | Git | Init repo with .gitignore, README, branch protection hints |
| `cleanup-branches.sh` | Git | Delete all merged branches locally and on remote |
| `ec2-list.sh` | AWS | List EC2 instances (name, state, type, IP) across regions |
| `s3-sync.sh` | AWS | Sync directory to S3 bucket with dry-run option |
| `log-rotate.sh` | Utils | Compress and archive logs older than N days |
| `port-check.sh` | Utils | Test TCP connectivity to host:port with timeout |

---

> Part of [@hugpaim](https://github.com/hugpaim) DevOps portfolio
