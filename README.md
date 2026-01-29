# SaltStack Ansible Playbook

Ansible playbook that installs and configures a SaltStack infrastructure with one master and one minion node.

```
┌─────────────────┐         ┌─────────────────┐
│   Salt Master   │◄────────│   Salt Minion   │
│  192.168.127.128│  4505/  │  192.168.127.129│
│                 │  4506   │                 │
└─────────────────┘         └─────────────────┘
```

## Prerequisites

### Target OS

- RHEL / Rocky / CentOS 8+
- Ubuntu 22.04+
- Debian 12+

### Ansible Collections

```bash
ansible-galaxy collection install ansible.posix community.general
```

### SSH Access

Ansible connects to target hosts via SSH. You must configure key-based authentication before running the playbook.

1. **Generate an SSH key** (skip if you already have one):

   ```bash
   ls ~/.ssh/id_*.pub || ssh-keygen -t ed25519
   ```

2. **Copy your key to both hosts** (you will be prompted for a password):

   ```bash
   ssh-copy-id reidlin@192.168.127.128
   ssh-copy-id reidlin@192.168.127.129
   ```

3. **Verify passwordless SSH works**:

   ```bash
   ssh reidlin@192.168.127.128 'hostname'
   ssh reidlin@192.168.127.129 'hostname'
   ```

### Sudo Access

The remote user (`reidlin`) must have passwordless sudo on both hosts. On each target machine, run:

```bash
echo 'reidlin ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/reidlin
```

If passwordless sudo is not possible, append `--ask-become-pass` to all `ansible-playbook` commands.

## Project Structure

```
saltstack-ansible/
├── ansible.cfg                                 # Ansible settings (user, sudo, host key checking)
├── site.yml                                    # Main playbook entry point
├── inventory/
│   └── hosts.yml                               # Host inventory (master + minion)
├── group_vars/
│   ├── salt_master.yml                         # Master configuration variables
│   └── salt_minion.yml                         # Minion configuration variables
└── roles/
    ├── common/
    │   └── tasks/main.yml                      # SaltProject repo setup (RedHat + Debian)
    ├── salt_master/
    │   ├── tasks/main.yml                      # Install, configure, firewall, service
    │   ├── handlers/main.yml                   # Restart on config change
    │   └── templates/master.conf.j2            # /etc/salt/master.d/custom.conf
    └── salt_minion/
        ├── tasks/main.yml                      # Install, configure, service
        ├── handlers/main.yml                   # Restart on config change
        └── templates/minion.conf.j2            # /etc/salt/minion.d/custom.conf
```

## Usage

```bash
# Syntax check
ansible-playbook site.yml --syntax-check

# Dry run (shows what would change)
ansible-playbook site.yml --check --diff

# Deploy
ansible-playbook site.yml
```

## Post-Installation Verification

Run these commands on the Salt Master:

```bash
# List pending minion keys
sudo salt-key -L

# Accept the minion key
sudo salt-key -a salt-minion

# Verify connectivity
sudo salt '*' test.ping

# Check Salt version
sudo salt '*' test.version
```

## Configuration

### Salt Master (`group_vars/salt_master.yml`)

| Variable                 | Default       | Description                              |
|--------------------------|---------------|------------------------------------------|
| `salt_master_interface`  | `0.0.0.0`    | Interface the master listens on          |
| `salt_worker_threads`    | `5`           | Worker threads (1 per 200 minions)       |
| `salt_auto_accept`       | `false`       | Auto-accept minion keys (security risk)  |
| `salt_minion_data_cache` | `true`        | Cache minion grains/pillar data          |
| `salt_file_roots`        | `/srv/salt`   | State file directories by environment    |
| `salt_pillar_roots`      | `/srv/pillar` | Pillar data directories by environment   |

### Salt Minion (`group_vars/salt_minion.yml`)

| Variable                    | Default           | Description                            |
|-----------------------------|-------------------|----------------------------------------|
| `salt_master_address`       | `192.168.127.128` | IP or hostname of the Salt Master      |
| `salt_random_startup_delay` | `5`               | Random delay (seconds) on startup      |

### Inventory (`inventory/hosts.yml`)

Update `ansible_host` values to match your environment:

```yaml
all:
  children:
    salt_master:
      hosts:
        salt-master:
          ansible_host: 192.168.127.128    # <-- your master IP
    salt_minion:
      hosts:
        salt-minion:
          ansible_host: 192.168.127.129    # <-- your minion IP
```

### SSH User

The remote user is set in `ansible.cfg`. Change `remote_user` if your hosts use a different account:

```ini
[defaults]
remote_user = reidlin
```

## Troubleshooting

### SSH: Host key verification failed

The playbook ships with `host_key_checking = False` in `ansible.cfg`. If you see this error, ensure `ansible.cfg` is in your working directory when running the playbook.

### SSH: Permission denied

- Verify the SSH key is copied: `ssh-copy-id <user>@<host>`
- Verify you can connect: `ssh <user>@<host> 'whoami'`

### Sudo: password is required

Either configure passwordless sudo (see [Sudo Access](#sudo-access)) or run with:

```bash
ansible-playbook site.yml --ask-become-pass
```

### Minion not appearing in `salt-key -L`

- Verify the minion service is running: `systemctl status salt-minion`
- Verify the master address in `/etc/salt/minion.d/custom.conf`
- Check minion logs: `journalctl -u salt-minion -f`
- Verify firewall ports 4505/4506 are open on the master
