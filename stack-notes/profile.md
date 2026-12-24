# coroutine-churn: where the time goes (main e57b5f7d, x64-linux, kernel 6.18, 4 cores, Go 1.27)

Paths: CO = a checkout of main at e57b5f7d, S = a scratch directory, whose probes are in `probes/`, T = CO/temp/churn. Load average during the runs was 1.8 to 4.5
on 4 cores (other work); the medians are of 5 interleaved runs unless said otherwise. `vm.max_map_count` was raised to
2,000,000 for counts over 30,000 and put back to 65,530.

## 1. Result in short

1. **On Linux the program is linear.** Exponent of wall time 0.95 to 1.01 from 2,000 to 320,000 coroutines. The growth reported on
   Windows does not appear here, so the runtime code that both systems share is not what grows (within the counts measured).
2. On Linux the constant is the trouble: 14 to 15 us per coroutine at one processor and about 20 us at four, where Go takes about 2.2
   and 1.0. The cost is the system's work for one private 256 MiB mapping per stack, made and unmade for each coroutine.
   A scratch build that carves stacks from shared mappings takes 3.4 to 3.5 us, so the per-stack mapping is about 75 % of the time.
3. The cause of the growth on Windows is **not proven**. What is left after (1) is the Windows-only part: `VirtualAlloc` x3 and
   `VirtualFree` per stack (runtime/green.maxon:1634-1654). Section 7 has the commands that settle it.
4. **A million parked green threads cannot exist with a 256 MiB reserve**, whatever is done about guards: 2^47 / 2^28 = 524,288.
   Measured: mmap number 524,273 of that size was the last tried, answered ENOMEM.

## 2. Growth

`python3 S/meas.py m1=MAXON_MAX_PROCS=1:T/churn m4=MAXON_MAX_PROCS=4:T/churn go1=GOMAXPROCS=1:T/gochurn go4=GOMAXPROCS=4:T/gochurn -- <counts>`

Full output:

    uptime 1.76 1.26 1.60 5/173 15079
    arm                   n   wall ms      min     user      sys   faults   rss MB   us/co   nvcsw
    m1                 2000      32.5     26.0      7.3     25.1     2401      9.8   16.23      63
    m4                 2000      42.4     39.2      8.0     31.9     2405      9.8   21.18     510
    go1                2000       7.0      6.1      3.3      3.3      784      9.8    3.51      22
    go4                2000       6.2      4.4      5.4      2.5      626      9.8    3.10      47
    m1                 4000      55.9     52.4      4.0     47.8     4508     18.9   13.96      66
    m4                 4000      78.6     66.9     16.5     61.8     4517     18.9   19.64     706
    go1                4000      10.4      9.4      4.9      4.8     1136     12.3    2.60      63
    go4                4000       5.9      5.2      8.3      0.0      558      9.8    1.46      56
    m1                 8000     110.1    102.2     15.4     84.7     8714     37.7   13.76      74
    m4                 8000     166.6    145.6     16.4    159.5     8719     37.8   20.82    2042
    go1                8000      19.8     17.7     13.7      4.6     1895     22.7    2.48      65
    go4                8000       9.0      7.1      8.6      5.7      695      9.8    1.12      87
    m1                16000     203.2    195.2     27.1    170.8    17123     75.2   12.70      93
    m4                16000     314.4    309.8     41.4    285.7    17131     75.2   19.65    4198
    go1               16000      41.6     34.9     28.2     12.6     3330     43.4    2.60      67
    go4               16000      20.0     12.4     26.0      3.6     1348     14.3    1.25     184
    m1                30000     431.9    375.5     71.6    332.6    31834    140.8   14.40     126
    m4                30000     593.8    568.8     65.4    540.6    31844    140.8   19.79    7122
    go1               30000      69.1     62.9     52.6     15.6     4442     59.1    2.30      69
    go4               30000      35.8     26.3     47.9     11.8     1778     19.7    1.19     334
    exponent m1             wall 0.95 cpu 0.94 ; last doubling wall 1.20
    exponent m4             wall 0.98 cpu 1.01 ; last doubling wall 1.01
    exponent go1            wall 0.88 cpu 0.90 ; last doubling wall 0.81
    exponent go4            wall 0.69 cpu 0.78 ; last doubling wall 0.93
    uptime 2.18 1.37 1.63 2/174 15474
    uptime 2.18 1.37 1.63 4/174 15477
    arm                   n   wall ms      min     user      sys   faults   rss MB   us/co   nvcsw
    m1                10000     149.7    130.7     19.3    124.4    10820     47.0   14.97      80
    m4                10000     208.3    167.7     26.2    185.3    10831     47.0   20.83    2476
    go1               10000      23.4     19.8     14.1      8.3     2263     27.8    2.34      65
    go4               10000      10.1      9.2     16.2      0.0      704      9.7    1.01     120
    m1                20000     293.2    268.3     38.3    239.7    21328     93.9   14.66     108
    m4                20000     421.9    407.6     69.4    368.1    21336     93.9   21.09    4534
    go1               20000      53.0     47.9     35.8     12.7     3803     50.5    2.65      68
    go4               20000      23.2     18.4     30.3      6.5      999     10.0    1.16     187
    m1                40000     554.0    494.9     98.6    422.6    42348    187.7   13.85     150
    m4                40000     813.4    720.8    133.4    715.6    42357    187.7   20.33   10324
    go1               40000      92.5     87.7     71.6     21.1     4740     63.3    2.31      72
    go4               40000      40.6     32.8     66.2     16.5     1084     10.0    1.02     545
    m1                80000    1186.4    983.4    204.3    910.1    84391    375.0   14.83     255
    m4                80000    1571.1   1488.7    234.5   1448.9    84403    375.2   19.64   19182
    go1               80000     173.0    167.2    134.5     36.1     7023     96.0    2.16      79
    go4               80000      74.1     68.8    112.8     21.6     2185     25.5    0.93     794
    m1               160000    2360.2   2079.4    426.5   1843.8   168483    749.9   14.75     448
    m4               160000    3537.8   2962.6    549.3   3058.9   168497    749.9   22.11   40252
    go1              160000     345.8    284.5    282.7     39.9     8867    123.4    2.16      99
    go4              160000     166.7    107.8    227.4     43.1     2484     29.3    1.04    2430
    m1               320000    4993.2   4539.7    793.3   3868.1   336658   1499.7   15.60     907
    m4               320000    6563.8   6166.2    969.5   5275.0   336669   1499.7   20.51   70782
    go1              320000     626.0    608.9    561.5     47.2    11204    156.8    1.96     130
    go4              320000     427.3    241.1    514.0     64.9     3413     42.5    1.34    3172
    exponent m1             wall 1.01 cpu 1.01 ; last doubling wall 1.08
    exponent m4             wall 1.00 cpu 0.99 ; last doubling wall 0.89
    exponent go1            wall 0.93 cpu 0.94 ; last doubling wall 0.86
    exponent go4            wall 1.04 cpu 1.00 ; last doubling wall 1.36
    uptime 4.54 2.45 2.00 7/199 18886

At 40,000 with the default limit it panics at posix.maxon:661 ("cannot guard a green thread's stack") at coroutine id 32,755.
More processors do not bring growth either (S/procs.txt, median of 3; slab4 is the scratch build of section 4 at four processors):

    uptime 3.43 2.72 2.19 5/182 27079
    arm                   n   wall ms      min     user      sys   faults   rss MB   us/co   nvcsw
    m4                10000     206.5    189.0     37.3    165.1    10830     47.2   20.65    2207
    m16               10000     218.7    194.1     30.9    154.4    10834     47.2   21.87    2442
    m32               10000     198.0    189.3     22.0    162.6    10832     47.0   19.80    2067
    slab4             10000      48.3     45.4     12.0     28.2    10829     47.0    4.83     283
    m4                20000     441.7    386.5     68.5    273.7    21341     93.9   22.08    4476
    m16               20000     421.5    417.6     74.2    313.7    21337     93.9   21.07    4089
    m32               20000     394.0    373.4     57.4    314.8    21340     93.9   19.70    4649
    slab4             20000      92.8     78.6     32.9     46.6    21333     93.9    4.64     642
    m4                40000     708.8    684.0    109.2    555.5    42353    187.7   17.72    7909
    m16               40000     728.8    727.8    121.3    597.0    42354    187.6   18.22    8521
    m32               40000     714.8    655.6    107.4    568.5    42355    187.6   17.87    8868
    slab4             40000     167.2    151.9     79.2     71.7    42353    187.6    4.18    1061
    m4                80000    1593.9   1535.6    192.8   1418.6    84401    375.2   19.92   20264
    m16               80000    1461.9   1454.3    265.7   1213.1    84399    375.2   18.27   14530
    m32               80000    1556.4   1404.6    252.1   1312.5    84402    375.0   19.45   15619
    slab4             80000     310.9    300.0    128.9    195.2    84397    375.2    3.89    2410
    exponent m4             wall 0.95 cpu 0.99 ; last doubling wall 1.17
    exponent m16            wall 0.90 cpu 0.99 ; last doubling wall 1.00
    exponent m32            wall 0.98 cpu 1.01 ; last doubling wall 1.12
    exponent slab4          wall 0.89 cpu 0.99 ; last doubling wall 0.89
    uptime 4.17 2.97 2.29 10/190 27445

## 3. Profile

`maxon profile run --rate=1000 T/churn 160000`, MAXON_MAX_PROCS=1, 2,308 samples, 2.324 s CPU. Times are share x CPU / 160,000:

| Function | Self | ns per coroutine | What |
|---|---|---|---|
| unmapBlock (linux_green.maxon:52, from releaseStack posix.maxon:684) | 30.7 % | 4,460 | munmap |
| stackRecord (green.maxon:1675) | 22.4 % | 3,250 | first write to the stack: page fault, zeroed page, new page table |
| unusedPages (linux.maxon:289, from releaseStackPages posix.maxon:670) | 20.7 % | 3,010 | madvise(DONTNEED) |
| mapReserve (linux_green.maxon:44) | 12.3 % | 1,790 | mmap |
| guardPage (linux_green.maxon:48) | 8.5 % | 1,230 | mprotect |
| listPublish | 1.1 % | 160 | |
| everything else | 4.3 % | 620 | |

`perf record -F 4999 -e cpu-clock -g` at 20,000 and 160,000 gives the same kernel functions at about the same shares
(unmap_page_range 15.1 % and 15.9 %, clear_page_erms 4.3 % and 4.6 %). Of the listed functions only _raw_spin_unlock_irqrestore gains much (1.5 % to 3.7 %), and the total per coroutine stays flat. The host gives no hardware
counters (cycles, instructions not supported). perf 6.8 was installed by apt (linux-tools-6.8.0-31-generic).

System calls, `strace -f -c`:

| Count, processors | mmap | mprotect | madvise | munmap | futex | nanosleep |
|---|---|---|---|---|---|---|
| 20,000, 1 | 20,272 | 20,005 | 19,984 | 19,921 | 12 | 803 |
| 80,000, 1 | 81,014 | 80,005 | 79,984 | 79,921 | - | 3,320 |
| 20,000, 4 | 20,281 | 20,009 | 19,986 | 19,905 | 7,353 | 1,888 |
| 80,000, 4 | 81,022 | 80,009 | 79,996 | 79,905 | 20,058 | 6,636 |

Four calls per coroutine at every count. No stack is used again, because every coroutine parks before the first one ends, and at the
end all but about 80 stacks go back to the system (freeStacksKept 16, schedStacksKept 64, green.maxon:61-63).

## 4. Proof by removal

Copies of the runtime under T/lib-*, each with one change (S/arms.py), the same program and compiler. An unchanged copy (ctl) builds the
byte-identical executable. MAXON_MAX_PROCS=1, us per coroutine, wall:

| Arm | 20,000 | 40,000 | 80,000 | 160,000 | Change |
|---|---|---|---|---|---|
| ctl | 13.5 | 14.5 | 13.8 | 13.8 | none |
| noguard | 9.4 | 10.7 | 10.4 | 10.5 | no mprotect; neighbours merge into one mapping |
| small | 9.2 | 10.2 | 9.7 | 10.4 | 256 KiB reserve in place of 256 MiB |
| nomadv | 11.8 | 13.3 | 12.9 | 13.7 | no madvise |
| keep | 9.9 | 10.8 | 10.2 | 10.6 | no madvise, no munmap (stacks stay pooled) |
| slab | 3.5 | 3.5 | 3.4 | 3.5 | 256 KiB slots of shared mappings, no guard, never given back |
| Go | 2.5 | 2.2 | 1.9 | 2.0 | GOMAXPROCS=1 |

Slab is a measuring device, not a design: it has no guard. It still takes the same page faults (84,389 at 80,000) and the same resident
memory. The nomadv gain is close to the noise at 160,000. At four processors slab takes 3.9 to 4.8 us where the ordinary build takes about 20,
so most of the extra cost of more processors is also the mapping work (perf at four processors shows the
cross-processor calls smp_call_function_many_cond 8.0 % and native_write_msr 10.4 %); how much is TLB shootdown and how much is
waking threads was not separated.

A C program that makes only these calls (S/probe.c, median of 5) costs 13.2, 11.8, 11.4 and 11.9 us per stack at 2,000, 20,000, 80,000
and 320,000. So the kernel accounts for most of the 14 us, and its cost does not grow with the mappings:

    n 2000 reserve 262144K guard 1 ns/stack: mmap 1423 mprotect 951 touch 3369 madvise 3255 munmap 4189 total 13188
    n 20000 reserve 262144K guard 1 ns/stack: mmap 1166 mprotect 1039 touch 3200 madvise 2227 munmap 4205 total 11836
    n 80000 reserve 262144K guard 1 ns/stack: mmap 1272 mprotect 1074 touch 3057 madvise 2198 munmap 3834 total 11436
    n 320000 reserve 262144K guard 1 ns/stack: mmap 1540 mprotect 1032 touch 3137 madvise 2122 munmap 4028 total 11859
    n 80000 reserve 256K guard 1 ns/stack: mmap 1040 mprotect 723 touch 1719 madvise 524 munmap 2364 total 6370
    n 80000 reserve 256K guard 1 ns/stack: mmap 1255 mprotect 831 touch 1836 madvise 527 munmap 2728 total 7177
    n 80000 reserve 256K guard 1 ns/stack: mmap 1298 mprotect 1123 touch 2034 madvise 654 munmap 3438 total 8547
    n 80000 reserve 262144K guard 0 ns/stack: mmap 353 mprotect 27 touch 2540 madvise 1984 munmap 3230 total 8134
    n 80000 reserve 262144K guard 0 ns/stack: mmap 475 mprotect 32 touch 2867 madvise 2445 munmap 3813 total 9632
    n 80000 reserve 262144K guard 0 ns/stack: mmap 496 mprotect 31 touch 2661 madvise 2343 munmap 3810 total 9340

(The last six rows are single runs; "guard 0" has no mprotect call.)

## 5. One coroutine at 20,000

S/split.maxon and S/gosplit/main.go stamp the clock in each phase; one processor; median of 7 (Maxon) and 5 (Go), ns per coroutine.

    split y=0 ns/coroutine: async 304 start+park 519 between -518 resume+end 518 collect 90 total 923
    split-slab y=0 ns/coroutine: async 329 start+park 504 between -503 resume+end 503 collect 90 total 914
    split y=1 ns/coroutine: async 277 start+park 5542 between 0 resume+end 7180 collect 94 total 13347
    split-slab y=1 ns/coroutine: async 272 start+park 1939 between 0 resume+end 1100 collect 66 total 3332
    split y=2 ns/coroutine: async 281 start+park 5507 between 1024 resume+end 8406 collect 90 total 15331
    split-slab y=2 ns/coroutine: async 278 start+park 1932 between 847 resume+end 1178 collect 88 total 4296
    split y=101 ns/coroutine: async 273 start+park 5701 between 114052 resume+end 8798 collect 79 total 128209
    split-slab y=101 ns/coroutine: async 274 start+park 1987 between 74032 resume+end 1227 collect 70 total 77480

| Step | Maxon ns | Slab build ns | Go ns | Maxon system calls |
|---|---|---|---|---|
| async call (record, queue) | 277 | 272 | in the next row | 0 |
| start and first park | 5,542 | 1,939 | see below | mmap, mprotect, 1 page fault on the stack |
| one more yield (park and resume), 20,000 parked | 1,140 | 740 | 447 | 0 |
| the same with 100 coroutines | 207 to 277 | 184 to 227 | 84 to 116 | 0 |
| resume and end | 7,180 | 1,100 | see below | madvise, munmap |
| await in main | 94 | 66 | - | 0 |
| total, one yield | 13,347 | 3,332 | 2,119 | 4 |
| total, no yield (stacks used again) | 923 | 914 | 1,425 | 0 |

- Go preempts its main while it starts goroutines, so its phases overlap and only its totals and the yield are sound.
- Park and resume were not timed apart: a park is always followed by another member's resume. The yield row is their sum, so
  "start" is about 5,542 less a part of 1,140, and "end" about 7,180 less the rest. The yield row is (y=101 less y=1) / 100.
- With no yield Maxon is faster than Go: starting and ending are cheap once a stack is in the pool.

Memory of one parked coroutine (S/mem.py: /proc/pid/status, slope between 10,000 and 40,000 parked, one run each):

| | Resident KB | Page tables KB | Mappings | Kernel slab KB (host-wide, rough) |
|---|---|---|---|---|
| Maxon | 4.81 | 5.00 | 2 | 0.6 |
| Slab build | 4.81 | 0.50 | 0 | 0 |
| Go | 2.58 | 0.01 | 0 | 0.15 |

Page tables are not part of resident memory. Each stack is alone in its 256 MiB, so it needs a page-table page of its own
and a quarter of one on the level above: 5 KB. A million would need about 9.8 GB, if the address space allowed them.

## 6. Windows: READ, not measured

Present on Windows too:
- One reserve of 256 MiB per stack (green.maxon:1635, layout_gen.maxon:2200), so the 524,288 ceiling and one page-table page per stack.
- No reuse while all are parked, and the same small pools (green.maxon:61-63), so each stack is made and released.

Windows' own:
- newStack makes three VirtualAlloc calls: reserve, commit of the top page (:1639), guard pages (:1643, 2 or more pages, sized by the host). releaseStack
  makes one VirtualFree (:1651). There is no madvise: releaseStackPages is empty (:1665).
- There is no max_map_count, so no panic at 32,000.

I found nothing in the Windows runtime code of this path that walks all stacks or all green threads. The walks of
schedAllGreensOffset are in dump.maxon:388 and waitchain.maxon:106, 208, which serve reports. I did not read every Windows branch of the scheduler.

The reported figures per coroutine are 49.8, 55.2, 80.0 and 141.3 us at 10, 20, 40 and 80 thousand. The last two fit 18.7 us + 1.53 us per
thousand coroutines, that is about 3 ns for each stack live on average. That is the shape of something walked once per stack made or
released. SUSPECTED, in this order: the kernel's search for a free 256 MiB range when VirtualAlloc is given address 0; the
release; the guard commit. None is shown.

## 7. Commands for a colleague on Windows

Built here by cross-compile, not run: T/win-churn.exe, T/win-split.exe (with .mxdbg beside each), T/vaprobe.exe (source S/vaprobe/main.go). To rebuild:

    maxon build bench/concurrency/coroutine-churn.maxon --output=churn.exe
    maxon build split.maxon --output=split.exe
    go build -o vaprobe.exe .          (in vaprobe/)

A. Which function's time grows. Compare samples x CPU / count between the counts, not percentages:

    set MAXON_MAX_PROCS=1
    maxon profile run --rate=1000 --json churn.exe 10000
    maxon profile run --rate=1000 --json churn.exe 20000
    maxon profile run --rate=1000 --json churn.exe 40000
    maxon profile run --rate=1000 --json churn.exe 80000

Expected if the suspicion holds: newStack or releaseStack (or the system DLL under them) carries the growth.

B. Which phase grows. Six stamps t0 t1 lastStarted firstResumed lastResumed t2; start is lastStarted - t1, end is lastResumed - firstResumed:

    split.exe 10000 1
    split.exe 20000 1
    split.exe 40000 1
    split.exe 80000 1

C. Which call grows, without Maxon. It prints ns per stack for reserve, commit, guard, touch and release, in eight batches as the live count rises.
Arguments: count, reserve KiB, guard KiB, release order, 1 = the caller names the address:

    vaprobe.exe 80000 262144 8 fifo 0      what newStack does (use 16 on a host with AMX)
    vaprobe.exe 80000 262144 8 lifo 0      release order
    vaprobe.exe 80000 262144 8 fifo 1      no search for a free address
    vaprobe.exe 80000 262144 0 fifo 0      no guard
    vaprobe.exe 80000 1024 8 fifo 0        small reserve

If `reserve` rises with the live count in the first and not in the third, the address search is the cause. If it rises in the first and not in the
last, it is the size of the reserve. If nothing rises here, the growth is in the runtime and A names it. Run each five times and take the median.
