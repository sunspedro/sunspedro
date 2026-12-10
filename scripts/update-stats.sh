#!/usr/bin/env bash
# Updates the PR / contributions / repos badges in README.md using the GitHub API.
set -euo pipefail
USER_LOGIN="${1:-sunspedro}"

prs=$(gh api "search/issues?q=author:${USER_LOGIN}+type:pr" --jq .total_count)

# Total contributions since the account was created (the API allows 1 year per query)
created=$(gh api "users/${USER_LOGIN}" --jq .created_at)
start_year=${created:0:4}
end_year=$(date -u +%Y)
contributions=0
for year in $(seq "$start_year" "$end_year"); do
  n=$(gh api graphql \
    -f query='query($login:String!,$from:DateTime!,$to:DateTime!){user(login:$login){contributionsCollection(from:$from,to:$to){contributionCalendar{totalContributions}}}}' \
    -f login="$USER_LOGIN" -f from="${year}-01-01T00:00:00Z" -f to="${year}-12-31T23:59:59Z" \
    --jq '.data.user.contributionsCollection.contributionCalendar.totalContributions')
  contributions=$((contributions + n))
done

# Repositories contributed to, including organization repositories
repos=$(gh api graphql \
  -f query='query($login:String!){user(login:$login){repositoriesContributedTo(first:1,includeUserRepositories:true,contributionTypes:[COMMIT,PULL_REQUEST,PULL_REQUEST_REVIEW,ISSUE,REPOSITORY]){totalCount}}}' \
  -f login="$USER_LOGIN" --jq '.data.user.repositoriesContributedTo.totalCount')

echo "PRs=$prs contributions=$contributions repos=$repos"

sed -i -E \
  -e "s/(PULL%20REQUESTS-)[0-9]+(-)/\1${prs}\2/" \
  -e "s/(CONTRIBUTIONS-)[0-9]+(-)/\1${contributions}\2/" \
  README.md

# The default workflow token cannot see private organization repositories, so it
# undercounts. Only update REPOS when a personal token (STATS_TOKEN) is in use.
if [ "${FULL_ACCESS:-}" = "true" ]; then
  sed -i -E "s/(REPOS-)[0-9]+(-)/\1${repos}\2/" README.md
else
  echo "Skipping REPOS (no STATS_TOKEN configured)"
fi
