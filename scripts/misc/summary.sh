#!/bin/bash
cd "$HOME/iboot" || exit 1
echo "== build-fw (ELF armv7) =="
echo "objects: $(find build-fw/build/ipad2-LLB-DEBUG -name '*.o' | wc -l)"
echo "libs:    $(find build-fw/build -name '*.a' | wc -l)"
echo "== build-macho (Mach-O armv7) =="
echo "objects: $(find build-macho/build/ipad2-LLB-DEBUG -name '*.o' | wc -l)"
echo "libs:    $(find build-macho/build -name '*.a' | wc -l)"
echo "sample:  $(file -b $(find build-macho/build/ipad2-LLB-DEBUG -name 'main.o' | head -1))"
echo "== library list contents =="
cat build-macho/build/library_list | cut -d'~' -f1 | sort
echo "== total object bytes =="
du -sb build-fw/build/ipad2-LLB-DEBUG build-macho/build/ipad2-LLB-DEBUG 2>/dev/null
echo "== tool versions =="
clang --version | head -1; ld64.lld-14 --version; arm-none-eabi-gcc --version | head -1
