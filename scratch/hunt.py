"""repeat `mach dep update <copy> std` and record what a slow run waits on.

usage: hunt.py <template project> <out dir> <runs> <workers> <pause seconds> <minutes>
"""
import json, os, queue, shutil, subprocess, sys, tempfile, threading, time

template, out, runs, workers, pause, minutes = (
    sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5]), float(sys.argv[6]))
SLOW = 6.0
os.makedirs(out, exist_ok=True)
stop_at = time.time() + minutes * 60
lock = threading.Lock()
results = []
jobs = queue.Queue()
for i in range(runs):
    jobs.put(i)


def say(text):
    with lock:
        print(time.strftime("%H:%M:%S", time.gmtime()), text, flush=True)


def shell(command, limit=20):
    try:
        done = subprocess.run(command, shell=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limit)
        return done.stdout.decode(errors="replace")
    except subprocess.TimeoutExpired:
        return "(timed out)\n"


def threads_of(pid, name):
    """one look at every thread. it stops the process for a moment, so it comes late and once"""
    with open(os.path.join(out, name + ".threads.txt"), "w") as log:
        log.write(shell(f"sudo lldb -p {pid} --batch -o 'thread list' -o 'thread backtrace all' -o 'register read' -o detach", 120))


def watch(child, name, began):
    """once a second until the run ends: its sockets with their queues, its event queues and its threads"""
    pid, beat = child.pid, 0
    with open(os.path.join(out, name + ".watch.txt"), "w") as log:
        while child.returncode is None:
            log.write(f"\n===== {time.time():.3f} after {time.monotonic() - began:.1f} s\n")
            for line in shell("netstat -anv -p tcp; netstat -anv -p udp").splitlines():
                if "Recv-Q" in line or ".443 " in line or ".8443 " in line or f" {pid} " in line or f":{pid} " in line:
                    log.write(line + "\n")
            for line in shell(f"sudo lsof -nP -p {pid} -T qs").splitlines():
                if "TCP" in line or "UDP" in line or "KQUEUE" in line or "COMMAND" in line or "lsof:" in line:
                    log.write(line + "\n")
            log.write(shell(f"ps -M -p {pid}"))
            log.flush()
            if beat == 8:
                threading.Thread(target=threads_of, args=(pid, name)).start()
            beat += 1
            time.sleep(1)
        log.write(f"\n===== ended, seen {time.time():.3f}, code {child.returncode}\n")


def work():
    while time.time() < stop_at:
        try:
            i = jobs.get_nowait()
        except queue.Empty:
            return
        name = f"run{i:04d}"
        room = tempfile.mkdtemp(prefix="hunt-")
        copy = os.path.join(room, "mach")
        shutil.copytree(template, copy, symlinks=True)
        subprocess.run(["mach", "project", "set", copy, "dep.std.version==11.17.0"], check=True, stdout=subprocess.DEVNULL)
        output = os.path.join(room, "output")
        with open(output, "wb") as sink:
            at, began = time.time(), time.monotonic()
            child = subprocess.Popen(["mach", "dep", "update", copy, "std"], stdout=sink, stderr=subprocess.STDOUT)
            try:
                child.wait(SLOW)
            except subprocess.TimeoutExpired:
                say(f"SLOW {name} pid {child.pid} is past {SLOW:.0f} s")
                watcher = threading.Thread(target=watch, args=(child, name, began))
                watcher.start()
                child.wait()
            took = time.monotonic() - began
            if took > SLOW:
                say(f"SLOW {name} ended at {time.time():.3f} after {took:.2f} s with {child.returncode}")
                watcher.join()
        text = open(output, errors="replace").read()
        with lock:
            results.append({"run": i, "at": at, "seconds": round(took, 3), "code": child.returncode,
                            "output": text if child.returncode or took > SLOW else ""})
        if child.returncode and sum(1 for r in results if r["code"]) == 20 and len(results) < 25:
            say("every run fails, so this measures nothing")
            os._exit(1)
        if child.returncode:
            say(f"FAILED {name} after {took:.1f} s with {child.returncode}: {text.strip()[-400:]}")
        shutil.rmtree(room, ignore_errors=True)
        time.sleep(pause)


threads = [threading.Thread(target=work) for _ in range(workers)]
for t in threads:
    t.start()
while any(t.is_alive() for t in threads):
    time.sleep(1)
    if int(time.time()) % 60 == 0:
        say(f"{len(results)} runs done")
with open(os.path.join(out, "results.json"), "w") as f:
    json.dump(results, f, indent=1)
took = sorted(r["seconds"] for r in results)
bad = [r for r in results if r["code"]]
if took:
    say(f"RESULT runs {len(took)} failed {len(bad)} median {took[len(took)//2]} p99 {took[int(len(took)*.99)]} max {took[-1]} "
        f"past 3 s {sum(t > 3 for t in took)} past 10 s {sum(t > 10 for t in took)}")
