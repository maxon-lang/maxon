# To run on Windows: a library's code on the worker thread's stack

Not for main. The change is the commit below this one. On x64-windows it ran under wine only, on arm64-macos never. The other arm is c3530a5e.

```powershell
.\tools\gate.ps1 build
$m = '.\maxon-bin\.maxon\maxon.exe'
& $m test maxon-bin/backend
& $m test maxon-bin/debugger
& $m test maxon-bin/driver --filter=panictrace

# the cases of the change, and those of preemption, the switch of stacks and a fault in a DLL
$cases = @(git diff --name-only HEAD~2 HEAD~1 -- tests/runtime) + (Get-ChildItem tests/runtime/green-*preempt*.maxon, tests/runtime/stack-switch.maxon, tests/runtime/a-fault-a-dll*.maxon).FullName
& $m corpus @cases

# the cost of a call: in this tree and in one of c3530a5e, five runs each
Copy-Item stack-notes\cost.maxon.txt tests\runtime\zz-cost.maxon
& $m build tests/runtime/zz-cost.maxon --output=cost.exe
1..5 | ForEach-Object { .\cost.exe }
Remove-Item tests\runtime\zz-cost.maxon, cost.exe
```

What matters most, since wine cannot show it:

- `an-ask-to-stop-that-comes-...` and `green-preempt*`: wine gives a stopped thread's context without its flags, so no thread is ever stopped there and these time out, on main too.
- The TEB's bounds: `a-library-s-code-has-the-bounds-...`.
- A fault in a DLL's code: `a-fault-in-a-library-s-code-...`. On main it could end with no trace.
- The foreign stubs, which backend's tests run: they were not run again after the last change to the way back from the worker's stack.
- `tests/runtime/a-blocking-call-that-ends-with-every-processor-busy*`: it loses its output in some runs under wine, 9 of 12 on main and 7 of 12 here. Whether real Windows does so is not known: please run it 20 times in both arms.

Under wine a host call cost about 4 ns more. The program prints units of 1/1024 ns.

macOS: the same with `./tools/gate.sh build` and `./maxon-bin/.maxon/maxon`, and `tests/runtime/a-quit-signal-on-macos-*.maxon` beside the cases.
