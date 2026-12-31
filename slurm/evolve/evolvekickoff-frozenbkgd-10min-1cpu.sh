#!/bin/bash

################################################################################
echo
echo "running evolvekickoff-frozenbkgd-10min-1cpu.sh"
echo "----------------------------------------------"
################################################################################

# fail on error
set -e
# adapted from https://unix.stackexchange.com/a/504829
printerr() {
    echo "Error occurred:"
    awk 'NR>L-4 && NR<L+4 { printf "%-5d%3s%s\n",NR,(NR==L?">>>":""),$0 }' L=$1 $0
}
trap 'printerr $LINENO' ERR

if (( "$#" < 8 )); then
  echo "USAGE: [read_bucket] [write_bucket] [configpack] [container_tag] [repo_sha] [source_stint] [max_stint] [series...]"
  echo "  source_stint: stint in read_bucket to load source population from"
  echo "  runs source_stint + 1 through max_stint, or until 3h elapse"
  exit 1
fi

READ_BUCKET="${1}"
echo "READ_BUCKET ${READ_BUCKET}"
shift

WRITE_BUCKET="${1}"
echo "WRITE_BUCKET ${WRITE_BUCKET}"
shift

CONFIGPACK="${1}"
echo "CONFIGPACK ${CONFIGPACK}"
shift

CONTAINER_TAG="${1}"
echo "CONTAINER_TAG ${CONTAINER_TAG}"
shift

REPO_SHA="${1}"
echo "REPO_SHA ${REPO_SHA}"
shift

SOURCE_STINT="${1}"
echo "SOURCE_STINT ${SOURCE_STINT}"
shift

MAX_STINT="${1}"
echo "MAX_STINT ${MAX_STINT}"
shift

SERIES="${@}"
echo "SERIES ${SERIES}"

# set up and jump into temporary work directory
cd "$(mktemp -d)"

# curl repro_runner.sh script into to a temporary file
REPRO_RUNNER="$(mktemp)"
curl -o "${REPRO_RUNNER}" "https://raw.githubusercontent.com/mmore500/dishtiny/${REPO_SHA}/script/repro_runner.sh"
chmod +x "${REPRO_RUNNER}"

################################################################################
echo
echo "Run Job with repro_runner.sh"
echo "--------------------------------"
################################################################################

"${REPRO_RUNNER}" \
  -p "${WRITE_BUCKET}" -u mmore500 -s dishtiny \
  --repo_sha "${REPO_SHA}" --container_tag "${CONTAINER_TAG}" \
  << REPRO_RUNNER_HEREDOC_EOF

# fail on error
set -e
# adapted from https://unix.stackexchange.com/a/504829
printerr() {
    echo "Error occurred:"
    awk 'NR>L-4 && NR<L+4 { printf "%-5d%3s%s\n",NR,(NR==L?">>>":""),\$0 }' L=\$1 \$0
}
trap 'printerr \$LINENO' ERR

################################################################################
echo
echo "running evolvekickoff-frozenbkgd-10min-1cpu.sh"
echo "----------------------------------------------"
################################################################################

echo "READ_BUCKET ${READ_BUCKET}"
echo "WRITE_BUCKET ${WRITE_BUCKET}"
echo "CONFIGPACK ${CONFIGPACK}"
echo "CONTAINER_TAG ${CONTAINER_TAG}"
echo "REPO_SHA ${REPO_SHA}"
echo "SOURCE_STINT ${SOURCE_STINT}"
echo "MAX_STINT ${MAX_STINT}"
echo "SERIES ${SERIES}"

source ~/.secrets.sh || :

for just_one_series in ${SERIES}; do

  JOB_SCRIPT="\$(mktemp)"

  echo "series \${just_one_series}"
  echo "JOB_SCRIPT \${JOB_SCRIPT}"

  j2 --format=yaml -o "\${JOB_SCRIPT}" "dishtiny/slurm/evolve/evolvejob-frozenbkgd-10min-1cpu.slurm.sh.jinja" << J2_HEREDOC_EOF
read_bucket: "${READ_BUCKET}"
write_bucket: "${WRITE_BUCKET}"
configpack: "${CONFIGPACK}"
container_tag: "${CONTAINER_TAG}"
repo_sha: "${REPO_SHA}"
series: "\${just_one_series}"
source_stint: "${SOURCE_STINT}"
max_stint: "${MAX_STINT}"
J2_HEREDOC_EOF

  # adapted from https://superuser.com/a/689340
  # and https://stackoverflow.com/a/4642975
  wget --retry-connrefused --waitretry=1 --read-timeout=20 --timeout=15 -t 10 -qO- "https://raw.githubusercontent.com/mmore500/dishtiny/${REPO_SHA}/script/host_sbatch.sh" | bash -s "\${JOB_SCRIPT}"


done

################################################################################
echo
echo "Done! (SUCCESS)"
echo "---------------"
################################################################################

REPRO_RUNNER_HEREDOC_EOF
