# loopforge-patched

Private build repository for compiling patched **official release** images of [`Tencent/LoopForge`](https://github.com/Tencent/LoopForge) without tracking unreleased `main` commits.

## Included Upstream PRs

- `#2112` — `fix(gitwork)`: 仓库缓存刷新增加瞬时网络重试并在鉴权失败时快速中断
- `#2163` — `fix(engine,repo)`: 消除后台轮询与活跃运行检查中的 `runs` 全表扫描及 N+1 查询
- `#2174` — `fix(engine,runner)`: use repository cache and observe progress for cold borrowed checkouts

`patches/v0.4.5/*.patch` holds the verified backport patches for `v0.4.5`. When upstream cuts a newer release (e.g. `v0.4.6`), the workflow automatically:
1. Skips any PR whose merge commit is already an ancestor of that release tag.
2. Applies `patches/<tag>/<pr>.patch` if present, otherwise fetches `pull/<pr>.diff` directly from `Tencent/LoopForge` and verifies it cleanly with `git apply --check`.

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
2. Leave `tag` empty (resolves latest official release, currently `v0.4.5`) or enter e.g. `v0.4.5`.
3. Select `platforms` matching your server (`linux/amd64` by default).
4. Run the workflow and wait for it to push `ghcr.io/catclever/loopforge-patched:<version>-patched`.

## 3. Deploy on Your LoopForge Server

Because `catclever/loopforge-patched` is a **private** repository, its GHCR package is private by default.

1. Log in to GHCR once on your server using a GitHub Personal Access Token (classic) with `read:packages` scope (or fine-grained PAT with Packages read access):

   ```bash
   echo "<YOUR_GITHUB_PAT>" | docker login ghcr.io -u catclever --password-stdin
   ```

2. In your LoopForge installation directory, set `LOOPFORGE_IMAGE` in `.env` (no changes to `compose.yaml` needed):

   ```env
   LOOPFORGE_IMAGE=ghcr.io/catclever/loopforge-patched:0.4.5-patched
   ```

3. Pull and restart via LoopForge's upgrade script (`MIRROR=ghcr.io` avoids probing public Chinese mirrors for a private package):

   ```bash
   MIRROR=ghcr.io ./start.sh pull
   ```
