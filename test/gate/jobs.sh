# a lane's cases run side by side, as many as half the cores and as free memory allows at MB a
# case past a 4 GB floor, at least one; TEST_JOBS sets it outright. sourced after `set -u`:
#   . test/gate/jobs.sh; jobs_for MB      sets jobs_j
#   jobs_each CMD ARGS..                  runs CMD in the background, jobs_j at a time
#   wait                                  after the loop, for the last of them
jobs_n=0 jobs_j=1
jobs_for() {
  if [ -n "${TEST_JOBS:-}" ]; then jobs_j=$TEST_JOBS; return; fi
  jobs_c=$(nproc 2> /dev/null || echo 2)
  jobs_j=$((jobs_c / 2))
  jobs_a=$(awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo 2> /dev/null)
  if [ -n "$jobs_a" ]; then
    jobs_m=$(((jobs_a - 4096) / $1))
    [ "$jobs_m" -lt "$jobs_j" ] && jobs_j=$jobs_m
  fi
  [ "$jobs_j" -lt 1 ] && jobs_j=1
  return 0
}
jobs_each() {
  "$@" &
  jobs_n=$((jobs_n + 1))
  [ $((jobs_n % jobs_j)) -eq 0 ] && wait
  return 0
}
