"""repeat zunk's two loopback tests that fail at times on macOS, and record how long each took.

usage: zunk.py <zunk checkout> <minutes> <workers>
"""
import collections, glob, os, shutil, subprocess, sys, threading, time

root, minutes, workers = sys.argv[1], float(sys.argv[2]), int(sys.argv[3])
NAMES = ["mcp__http_streamable_json_and_sse", "doctor__checks_only_the_requested_loopback_model"]
program = {}
for n in NAMES:
    # a program built for one test has it at 0
    subprocess.run(["mach", "test", ".", "-p", "debug", "--filter", n], cwd=root)
    built = [p for p in glob.glob(root + "/out/*/debug/test/zunk/zunk")][0]
    program[n] = os.path.join(os.path.dirname(os.path.abspath(built)), n)
    shutil.copy(built, program[n])
stop, lock = time.time() + minutes * 60, threading.Lock()
times, codes = collections.defaultdict(list), collections.Counter()


def work(k):
    while time.time() < stop:
        name = NAMES[k % 2]
        k += 1
        began = time.monotonic()
        try:
            done = subprocess.run([program[name], "0"], cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
            code, text = done.returncode, done.stdout.decode(errors="replace")
        except subprocess.TimeoutExpired as e:
            code, text = "timeout", (e.stdout or b"").decode(errors="replace")
        took = time.monotonic() - began
        with lock:
            times[name].append(took)
            codes[(name, code)] += 1
            if code != 0 and codes[(name, code)] <= 20:
                print(f"FAILED {name} code {code} after {took:.2f} s\n{text[-1500:]}", flush=True)


threads = [threading.Thread(target=work, args=(k,)) for k in range(workers)]
[t.start() for t in threads]
[t.join() for t in threads]
for n in NAMES:
    t = sorted(times[n])
    print(f"RESULT {n} runs {len(t)} median {t[len(t)//2]:.2f} p99 {t[int(len(t)*.99)]:.2f} max {t[-1]:.2f}",
          {str(c): v for (m, c), v in codes.items() if m == n}, flush=True)
