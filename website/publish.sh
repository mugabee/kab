#!/bin/bash
# Builds the website and publishes it on GitHub Pages (kabshare.com): bash website/publish.sh
# The built pages go to the branch gh-pages, which holds only them. Run it after changing
# website/ or the legal documents in app/assets/legal/.
set -euo pipefail
cd "$(dirname "$0")/.."
remote=$(git remote get-url origin)
name=$(git config user.name)
email=$(git config user.email)
version=$(git rev-parse --short HEAD)
python3 website/build.py
cd website/_site
echo "kabshare.com" > CNAME   # the site's own address
touch .nojekyll               # plain files, nothing to process
git init -q -b gh-pages
git add -A
git -c user.name="$name" -c user.email="$email" commit -q -m "Publish the website from $version"
git push -q --force "$remote" gh-pages
rm -rf .git
echo "Published. It shows within a few minutes."
