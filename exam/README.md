# CKA practice exam

A killer.sh-style exam for this lab, in three levels:

| Level | Questions | Points | Suggested time | Topics |
|---|---|---|---|---|
| [Easy](questions-easy.md) | E1–E8 | 32 | 35 min | pods, deployments, services, configmaps, labels, SAs, rollbacks |
| [Medium](questions-medium.md) | M1–M8 | 56 | 60 min | RBAC, NetworkPolicy, PV/PVC, sidecars, taints/affinity, etcd backup, HPA, service debugging |
| [Hard](questions-hard.md) | H1–H8 | 80 | 90 min | cluster upgrade, broken kubelet, broken control plane, Gateway API, CSR users, static pods, CoreDNS, Kustomize |

Pass mark, as in the real exam: **66 %**.

## What's public, what's private

| Path | In git? | Contents |
|---|---|---|
| `exam/questions-*.md`, `exam/exam.sh`, `exam/lib.sh` | ✅ | questions, scenario setup and cleanup |
| `exam/private/answers.md` | ❌ | worked solutions |
| `exam/private/check.sh` | ❌ | auto-grader |
| `exam/private/sabotage.sh` | ❌ | fault injection for the troubleshooting questions (spoilers) |

`exam/private/` is gitignored and the pre-commit hook refuses it. **Back it up yourself**
(it only exists on the machine where it was created). Without it, setup skips M8, H2 and H3,
and `check` won't run.

## Where things run

| Machine | What |
|---|---|
| **cka-cp1** (user `cka`) | runner + grader in `~/cka-exam/`. You solve the tasks here too, as in the exam. |
| laptop | the repo, `exam/private/answers.md` (never copied to the cluster), `deploy-to-cp1.sh` |
| gmk | snapshots / reverts (`scripts/lab.sh`) |

The runner refuses to run anywhere except cka-cp1, so every run grades from the same place.

## One-time setup

1. Let **cka-cp1 ssh to the workers** without a password. The runner needs this, and so do you: the exam has you hop between nodes.
   ```bash
   # from the laptop
   ssh cka-cp1 'test -f ~/.ssh/id_ed25519 || ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519 -q; cat ~/.ssh/id_ed25519.pub' > /tmp/cp1.pub
   for w in cka-w1 cka-w2 cka-w3; do ssh $w 'cat >> ~/.ssh/authorized_keys' < /tmp/cp1.pub; done
   ssh cka-cp1 'for w in cka-w1 cka-w2 cka-w3; do ssh -o StrictHostKeyChecking=accept-new $w hostname; done'
   ```
2. Copy the runner and grader to cka-cp1. Re-run this whenever you change the exam files:
   ```bash
   exam/deploy-to-cp1.sh
   ```

## Running an exam

```bash
# 0. snapshot first (on gmk). Required before HARD, which upgrades the cluster.
./scripts/lab.sh stop all && ./scripts/lab.sh snapshot pre-exam && ./scripts/lab.sh start all

# everything below runs on cka-cp1
ssh cka-cp1

# 1. set up a level (starts the clock)
~/cka-exam/exam.sh setup easy            # or medium | hard | all

# 2. solve the questions in ~/cka-exam/questions-easy.md (or read them on GitHub)
#    Use kubernetes.io/docs only, like the real exam.

# 3. grade
~/cka-exam/exam.sh check easy

# 4. read exam/private/answers.md ON YOUR LAPTOP for what you missed, then reset
~/cka-exam/exam.sh cleanup easy          # or revert the snapshot on gmk
```

`~/cka-exam/exam.sh status` shows which levels are running and for how long.

> `~/cka-exam/private/` on cka-cp1 contains the grader and the fault injection, which are spoilers.
> Don't read it before the troubleshooting questions.

Re-run a level as often as you like: `cleanup` and then `setup` again. Aim to finish each level
in **under 70 % of the suggested time** before you sit the real exam.
