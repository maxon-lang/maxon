# To run on Windows: a stop in 512 bytes of a green thread's stack, and frames told by their distance from a stack's end

Not for main. Two changes, on top of "A library's code runs on the worker thread's stack": the two commits under this one. On x64-windows
neither ran on the real system: under wine no thread is ever preempted, and the debugger cannot run.

```powershell
.\tools\gate.ps1 build
$m = '.\maxon-bin\.maxon\maxon.exe'

# the stops
& $m corpus (Get-ChildItem tests\runtime\*.maxon | Where-Object Name -match '^(stack-switch|green-preempt|green-deep|a-stop|an-ask|a-return-that|a-nearer|a-walk-through|a-green-thread-with-less)').FullName
& $m test maxon-bin/backend --filter=stackdepth.maxtest --filter=codemap.maxtest --filter=workerstack.maxtest

# the debugger and the profiler
& $m test maxon-bin/debugger
& $m test maxon-bin/driver --filter=panictrace.maxtest --filter=heapprofile.maxtest --filter=profile.maxtest

# many stops: three builds of the compiler by one that is stopped often must be the same, byte for byte
& $m build maxon-bin --fast-preemption --output=fast.exe
1..3 | ForEach-Object { .\fast.exe build maxon-bin --output="fast$_.exe"; (Get-FileHash "fast$_.exe").Hash }
```

What matters most: a stopped green thread switches off its stack at once and its worker judges the ask, so a mistake shows as a hang, a lost
register or a wrong sum under many stops. The vector case (`whichever-thread-the-green-thread-goes-on`) and the last block look for that.

`green-deep-preempt` takes about 80 seconds by itself.
