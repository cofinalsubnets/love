; test/kernel/ksh.l -- its word run by the kernel's own shell, a task, where the kernel's doors
; are (the fetch door off the page, /proc/lift): -l test/kernel/ksh.l CMD
(wait (spawn ["sh" "-c" (argv 2)]))
