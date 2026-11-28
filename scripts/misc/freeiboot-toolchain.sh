#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== ARMEnvironment.SConscript =="
cat scons/ARMEnvironment.SConscript 2>/dev/null | head -50
echo
echo "== 是否装了 scons =="
command -v scons || echo "(无 scons)"
python3 -c "import SCons; print('SCons', SCons.__version__)" 2>/dev/null || echo "(python 无 SCons)"
