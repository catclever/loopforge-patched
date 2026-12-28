# loopforge-patched

Build repository for compiling patched **official release** images of [`Tencent/LoopForge`](https://github.com/Tencent/LoopForge) without tracking unreleased `main` commits.

## Included Upstream PRs

- `#2112` — `fix(gitwork)`: 仓库缓存刷新增加瞬时网络重试并在鉴权失败时快速中断
- `#2163` — `fix(engine,repo)`: 消除后台轮询与活跃运行检查中的 `runs` 全表扫描及 N+1 查询
- `#2174` — `fix(engine,runner)`: use repository cache and observe progress for cold borrowed checkouts
- `#2198` — `feat(runtime)`: exclude build/dist/target build output directories from workspace checkpoints (based on #2029)
- `#2209` — `fix`: 完善工作区归属、失败快照名额释放与助手轮询诊断（包含 `#2200`）
- `#2221` — `fix(repo)`: 避免 runs 汇总查询触发 MySQL 排序缓冲耗尽

`patches/v0.4.5/*.patch` holds the verified backport patches for `v0.4.5`. For `v0.4.6` and newer releases, the workflow automatically:
1. Skips any PR whose merge commit is already an ancestor of that release tag.
2. Applies `patches/<tag>/<pr>.patch` if present, otherwise fetches `pull/<pr>.diff` directly from `Tencent/LoopForge` and verifies it cleanly with `git apply --check`.

The `prs` input is one ordered, space-separated list. Plain numbers refer to upstream `Tencent/LoopForge`; fork PRs use `fork#<number>` and are queried only from `catclever/LoopForge`:

```text
2112 2163 2174 2198 2209 2221 fork#1 fork#3 fork#4
```

Fork patches are preferred from `patches/<tag>/fork/<number>.patch`; if absent, the workflow downloads that fork PR's diff. Every patch is checked and applied in list order, with immediate failure on invalid entries, API failures, duplicate/already-applied patches, or failed checks. Upstream PRs retain the merge-commit ancestor skip behavior.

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
