; test/kernel/winproc.l -- winrun.l as a process: its paper, pixels and events through the
; calls a process makes, the frame shown in bands of rows
(: st (proc-main ["/love/test/kernel/winrun.l"])
   (puts ("winproc: status " + show st + "\n"), flush out, reset ()))
