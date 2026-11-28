#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
cat > scons/Git.SConscript <<'EOF'
import subprocess

def GetGitCommit():
    try:
        out = subprocess.run('git log | head -n1 | cut -b8-14', shell=True,
                             capture_output=True, text=True).stdout.strip()
        if not out:
            out = 'tarball'
        return out
    except Exception:
        return 'tarball'
Export('GetGitCommit')
EOF
echo "patched scons/Git.SConscript"
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | tail -30
