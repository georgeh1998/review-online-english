#!/usr/bin/env bash
#
# Downloads にある最新の audio_*.txt を取得し、
# claude -p で eikaiwa-review スキルを実行してレポートを生成する。
# 処理後、リポジトリルートに移動した audio ファイルは削除する。

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOWNLOADS_DIR="$HOME/Downloads"

# 1. Downloads から audio*.txt のうち最新のものを探す
latest_file=""
latest_mtime=-1

for f in "$DOWNLOADS_DIR"/audio*.txt; do
  [ -e "$f" ] || continue
  mtime=$(stat -f "%m" "$f")
  if [ "$mtime" -gt "$latest_mtime" ]; then
    latest_mtime="$mtime"
    latest_file="$f"
  fi
done

if [ -z "$latest_file" ]; then
  echo "エラー: $DOWNLOADS_DIR に audio*.txt ファイルが見つかりません。" >&2
  exit 1
fi

filename="$(basename "$latest_file")"
dest_path="$REPO_ROOT/$filename"

mv "$latest_file" "$dest_path"
echo "移動しました: $latest_file -> $dest_path"

# 2. claude -p で eikaiwa-review スキルを実行
#    - acceptEdits: ファイル書き込み(HTML生成)を自動承認
#    - allowedTools: スキルが使う Read/Write/Bash を明示許可
#    - append-system-prompt: Artifact公開はスキップし、ローカルHTML保存のみで完了させる
cd "$REPO_ROOT"

claude -p "/eikaiwa-review $filename" \
  --permission-mode acceptEdits \
  --allowedTools "Read,Write,Bash" \
  --append-system-prompt "このタスクはバッチ実行のため、Artifactツールでの公開は行わないこと。HTMLレポートをリポジトリ直下に保存した時点で完了とする。"

claude_status=$?

if [ "$claude_status" -ne 0 ]; then
  echo "エラー: claude の実行に失敗しました (exit $claude_status)。$dest_path は削除せずに残します。" >&2
  exit "$claude_status"
fi

# 3. claude が正常終了したら、リポジトリルートに移動した audio ファイルを削除
if [ -f "$dest_path" ]; then
  rm "$dest_path"
  echo "削除しました: $dest_path"
fi
