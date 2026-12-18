"""Compare clean full profiles in the same offline Ubuntu container."""
import os
import statistics
import subprocess
import tempfile
import time

version = subprocess.check_output(["dpkg-query", "-W", "-f=${Version}", "zsh-pro"], text=True)
env = dict(PATH="/usr/bin:/bin", HOME=os.environ["HOME"], SHELL="/usr/bin/zsh",
           TERM="xterm-256color", LC_ALL="C.UTF-8", ZSH_NO_BRIEF="1", ZSH_NO_WELCOME="1")


def launch(command, capture=False):
    return subprocess.run(["zsh", "-ic", command], check=True, env=env,
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE if capture else subprocess.DEVNULL,
                          text=True).stdout


def sample():
    start = time.perf_counter_ns()
    launch("(( $+functions[zshtime] && $+functions[enable-fzf-tab] )) || exit 1")
    return (time.perf_counter_ns() - start) / 1e6


with tempfile.TemporaryDirectory() as cache:
    env["XDG_CACHE_HOME"] = cache
    cold = sample()
    warm = [sample() for _ in range(15)]
    median = statistics.median(warm)
    print(f"STARTUP v{version} cold_ms={cold:.2f} warm_median_ms={median:.2f} "
          f"target_ms=100 samples_ms={','.join(f'{v:.2f}' for v in warm)}", flush=True)
    print(launch("zshtime 2>&1; zshprof 15", capture=True))
