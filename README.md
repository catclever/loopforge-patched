# loopforge-patched

Build repository for compiling patched **official release** images of [`Tencent/LoopForge`](https://github.com/Tencent/LoopForge) without tracking unreleased `main` commits.

## Included Upstream PRs

- `#2112` — `fix(gitwork)`: 仓库缓存刷新增加瞬时网络重试并在鉴权失败时快速中断
- `#2163` — `fix(engine,repo)`: 消除后台轮询与活跃运行检查中的 `runs` 全表扫描及 N+1 查询
- `#2174` — `fix(engine,runner)`: use repository cache and observe progress for cold borrowed checkouts
- `#2198` — `feat(runtime)`: exclude build/dist/target build output directories from workspace checkpoints (based on #2029)
- `#2209` — `fix`: 完善工作区归属、失败快照名额释放与助手轮询诊断（包含 `#2200`）
- `#2221` — `fix(repo)`: 避免 runs 汇总查询触发 MySQL 排序缓冲耗尽
- `#2372` — `fix(repo): lock parent runs top-down and retry MySQL deadlocks in writeRun`
- `#2346` — `fix(gitwork)`: 限制 Git push 网络操作并持久化诊断
- `#2322` — `fix(approval)`: 通过 `parentRunId` 关联 child run 与父级 Issue，并按同一 Issue 标记/分组被更新 Run 取代的旧历史审批项

`patches/v0.4.5/*.patch` holds the verified backport patches for `v0.4.5`. For `v0.4.6` and newer releases, the workflow automatically:
1. Skips any PR whose merge commit is already an ancestor of that release tag.
2. Applies `patches/<tag>/<pr>.patch` if present, otherwise fetches `pull/<pr>.diff` directly from `Tencent/LoopForge` and verifies it cleanly with `git apply --check`.

The `prs` input defaults to the following ordered, space-separated list. Plain numbers refer to upstream `Tencent/LoopForge`; fork PRs use `fork#<number>` and are queried only from `catclever/LoopForge`:

```text
2112 2163 2174 2198 2209 2221 2372 fork#1 fork#3 fork#4 2322 fork#7 fork#6 fork#8 2346 fork#9 fork#10 fork#11
```

The storage fork additions preserve dependency order (#2322 sits between fork#4 and fork#7): `fork#1` (external checkpoint/artifact storage), `fork#3` (migration, validation and SQL payload retirement; depends on #1), then `fork#4` (manual checkpoint/artifact reclamation; depends on #3). `fork#7` (workspace artifact editing with history and restore) depends on #1 and requires the history reclaim guard in #4. `fork#6` (shared child owner workspace restore) is based directly on v0.4.6 and is appended independently after #7. `fork#8` (artifact text editing UI) depends on #7. `fork#9` (backend-aware bounded large checkpoints and manual checkpoint API) and `fork#10` (manual storage compact/optimize) are independent increments on the same v0.4.6 + preceding patch-chain baseline; neither depends on the other. #10 extends the existing maintenance CLI without replacing migration/reclaim actions. New patches are appended in order of addition unless dependencies require otherwise. To build with upstream patches only, supply `2112 2163 2174 2198 2209 2221 2322` as `prs`.

Fork patches are preferred from `patches/<tag>/fork/<number>.patch`; if absent, the workflow downloads that fork PR's diff. Every patch is checked and applied in list order, with immediate failure on invalid entries, API failures, duplicate/already-applied patches, or failed checks. Upstream PRs retain the merge-commit ancestor skip behavior.

For `v0.4.6`, [patch-chain-manifest.json](patch-chain-manifest.json) is the authoritative ordered provenance and scope record. Each entry records the full source/base SHA, dependencies, patch SHA256, file list, hunk fingerprints and introduced functions. `Base-commit` describes the source diff baseline; application uses v0.4.6 plus every preceding chain item. Intentional backports (#2163, fork#1/#3/#4/#7) must retain their documented adaptations rather than being replaced by a smaller current PR diff.

#2322 pins the complete ten-file diff `e66fbac189bbf11379da13cd62c5954df6e6687c..657adfd9a607d9401394d5e3411d2b0ecb0af2ac`. Production hunks are unchanged; the parallel-run test normalizes a cross-VM array with `structuredClone` before strict comparison. This includes the parent-chain issue model, `mergeRunList`, notification/card resolvers and approval race tests.

fork#8 pins `72b6e118a229927407857cdf12ed7fbaa166f418..22c4affc40848502859e6f29824855de9459f325`. Its three files (`runs.js`, `artifacts.css`, `runs-actions.test.mjs`) all match that head after chain application. The CSS and save/preview test hunks are in fork#8, not fork#7. fork#7 supplies the backend edit/history API; fork#8 includes dirty-close/Escape/backdrop confirmation. No source branch refresh was needed.

`tests/test_pinned_chain.sh` now runs `tests/test_chain_semantics.mjs` after all 18 patches, checking manifest hashes, actual parent-chain behavior, production resolver callers, merge behavior, CSS/test coverage and unsaved-edit close handlers. Node.js is required.

## 1. Check Your Server Architecture

Run on your deployment server:

```bash
uname -m
# or if Docker is installed:
docker info --format '{{.Architecture}}'
```

- `x86_64` / `amd64` → choose **`linux/amd64`**
- `aarch64` / `arm64` → choose **`linux/arm64`**

## 2. Trigger a Build

1. Open **Actions → Build patched LoopForge image → Run workflow**.
2. Leave `tag` empty (resolves latest official release, currently `v0.4.6`) or enter e.g. `v0.4.6`.
3. Select `platforms` matching your server (`linux/amd64` by default).
4. Run the workflow and wait for it to push `ghcr.io/catclever/loopforge-patched:<version>-patched`.

## 3. Deploy on Your LoopForge Server

Once the GHCR container package (`ghcr.io/catclever/loopforge-patched`) is set to **Public** in GitHub Packages settings, servers can pull it directly with **no `docker login` or PAT required**. (If you keep the package Private, run `echo "<PAT>" | docker login ghcr.io -u catclever --password-stdin` once on the server.)

1. In your LoopForge installation directory, set `LOOPFORGE_IMAGE` in `.env` (no changes to `compose.yaml` needed):

   ```env
   LOOPFORGE_IMAGE=ghcr.io/catclever/loopforge-patched:0.4.6-patched
   ```

2. Pull and restart via LoopForge's upgrade script:

   ```bash
   ./start.sh pull
   ```

   *(If the package is Private, use `MIRROR=ghcr.io ./start.sh pull` to skip public mirror probing.)*

### Checkpoint and compact development lines

Both fork PRs use `codex/phase-a-patched-base` as their review base (v0.4.6 plus the existing chain through #2346). #9 is [`codex/phase-a-large-checkpoint`](https://github.com/catclever/LoopForge/pull/9); #10 is [`codex/phase-a-storage-compact`](https://github.com/catclever/LoopForge/pull/10). Their pinned patches contain only their respective increments, preserving the existing fork#8 and all previous patches. Generated frontend assets are excluded.

The checkpoint API is `POST /api/runs/{id}/workspace/checkpoint`, requires project workspace write permission, and refuses active/cleaned/shared child workspaces. Verified external stores default to 4 GiB compressed / 16 GiB expanded / 500000 entries; SQL and unnegotiated Runner compatibility remain bounded by legacy limits. Matching Runner capabilities are required for the large policy.

`agentflow-storage compact` previews table sizes by default. Applying OPTIMIZE additionally requires `--apply`, `--backup-id`, `--database`, `AGENTFLOW_STORAGE_COMPACT=true`, and a free-space check against `--data-dir` on the actual database filesystem. It only targets checkpoint/artifact chunk tables and checks MySQL's per-table status. This integration does not execute it, run migrations, build images, or deploy.

Local validation (no GitHub API, image build, or deployment):

```sh
bash tests/test_apply_patches.sh
bash tests/test_pinned_chain.sh /path/to/LoopForge v0.4.6
```

### Sidebar ordering and task grouping (fork#11)

`fork/11.patch` pins PR #11 head `6c24f9dc321201ba2939cd5a99afe91c2795cf5c`, including the App sidebar run-history integration fix. The source diff is against parent `86bcbcd7cc033f259ff92d69694b8f1561e48445`. It adds actionable sidebar ordering, expandable run history, and latest pending run grouping by task with supporting lane/requirement fields. It applies after the preceding 17 pinned patches on v0.4.6 without conflict or context adaptations. fork#11 is followed by upstream #1521 in the default chain; PR #2322 carries the former fork#12/fork#13 approval semantics.

### Approval issue #90 race fix

The former fork#12/fork#13 approval changes are carried by the complete upstream #2322 patch. They are not separate default chain entries.

### Upstream #1521

`patches/v0.4.6/1521.patch` pins upstream PR #1521 commit `dc99f9215beb3d5d8965cd52a68eeb3801569a8a` against v0.4.6 base `86bcbcd7cc033f259ff92d69694b8f1561e48445`. It adds `excludeTurns: true` only to `thread/resume`; `thread/start` remains unchanged, and the resumed thread continues with `turn/start`.
