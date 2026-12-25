; src/apps/helm/sample.l -- a helm config, and the whole language in one page.
; run it: love -l src/apps/helm/unit.l -l src/apps/helm/sup.l -l src/apps/helm/moor.l \
;              -l src/apps/helm/helm.l -e "(helm-main [\"check\" \"-c\" \"src/apps/helm/sample.l\"])"

(sup root (strategy one-for-one) (intensity 5 30)
  (oneshot clock
    (exec "/bin/sh" "-c" "date +%s > /tmp/helm-boot-stamp"))
  ; the ticker and its reader: when the ticker dies, the reader after it comes back with it
  (sup pair (strategy rest-for-one) (intensity 3 10)
    (worker ticker
      (exec "/bin/sh" "-c" "while :; do echo tick; sleep 1; done")
      (log "/tmp/helm-ticker.log"))
    (worker reader
      (exec "/bin/sh" "-c" "tail -f /tmp/helm-ticker.log > /dev/null")
      (shutdown 1000)))
  ; a failure it gets three tries at; then its sup gives up, and being temporary, stays down
  (sup flaky (restart temporary) (intensity 2 10)
    (worker flapper
      (exec "/bin/sh" "-c" "exit 1")
      (restart transient)))
  ; up once it writes a line on fd 3
  (worker announcer
    (exec "/bin/sh" "-c" "echo ready >&3; exec sleep 1000")
    (ready 3) (start 2000)))
