#!/bin/zsh
# Run from Finder/Terminal on the Mac to publish this project to the requested repo.
set -euo pipefail
city_git_root="${0:A:h:h}"
city_git_url='git@github.com-personal:tyty301299/City-Builder.git'
city_git_https='https://github.com/tyty301299/City-Builder.git'
cd "$city_git_root"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  git init -b main
fi

city_existing_origin="$(git remote get-url origin 2>/dev/null || true)"
if [[ -z "$city_existing_origin" ]]; then
  git remote add origin "$city_git_url"
elif [[ "$city_existing_origin" == "$city_git_https" || "$city_existing_origin" == 'git@github.com:tyty301299/City-Builder.git' ]]; then
  git remote set-url origin "$city_git_url"
elif [[ "$city_existing_origin" != "$city_git_url" ]]; then
  print -u2 -r -- "Origin hiện tại khác repo yêu cầu: $city_existing_origin"
  print -u2 -r -- 'Dừng để giữ cấu hình hiện có.'
  exit 1
fi

# Use the personal commit identity only for this repository.
# Keep work/global Git configuration unchanged.
git config --local user.name 'tyty301299'
git config --local user.email 'tyty301299@users.noreply.github.com'

city_current_branch="$(git symbolic-ref --short HEAD)"
if [[ "$city_current_branch" != main ]]; then
  if git show-ref --verify --quiet refs/heads/main; then
    print -u2 -r -- 'Đã có nhánh main khác. Dừng để giữ lịch sử các nhánh.'
    exit 1
  fi
  git branch -M main
fi

# Reuse the prepared first commit when publishing from the original folder.
# A mixed reset imports the index without replacing files in the working tree.
city_git_bundle="$city_git_root/build/publish/City-Builder.bundle"
if ! git rev-parse --verify HEAD >/dev/null 2>&1 && [[ -f "$city_git_bundle" ]]; then
  git bundle verify "$city_git_bundle"
  git fetch "$city_git_bundle" main
  git reset --mixed FETCH_HEAD
fi

# Existing .gitignore excludes build outputs, Godot caches and local signing files.
git add .
if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
  git commit -m 'first commit'
elif ! git diff --cached --quiet; then
  git commit -m 'Update City-Builder project'
fi

# Never force-push: an existing remote history is preserved on rejection.
git push -u origin main
git status --short --branch
print -r -- "Đã push thành công bằng tài khoản personal: $city_git_https"
