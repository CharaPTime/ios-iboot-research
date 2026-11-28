#!/bin/bash
# FMI：按版本选择页大小（A6X = 16384+64），并放大页缓冲
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

# 1) 放大页缓冲
s = s.replace('uint8_t  page[2112];', 'uint8_t  page[16448];', 1)

# 2) DATA_SIZE 按版本
old = '''    case R_FMI_DATA_SIZE:
        return 0x00000200u;           /* 512 B 数据区 */'''
new = '''    case R_FMI_DATA_SIZE:
        return (s->version >= 5) ? 0x00004000u : 0x00000200u;'''
assert old in s, 'datasize anchor'
s = s.replace(old, new, 1)

# 3) 命令取页：按版本决定 stride
old2 = '''        case 0x30: {   /* READ START：按页号从假 NAND 取数据 */
            uint32_t page = s->regs[R_FMC_ADDR0 >> 2];
            uint64_t src = 0x81000000ull + (uint64_t)page * 2112ull;
            address_space_read(&address_space_memory, src, MEMTXATTRS_UNSPECIFIED,
                               s->page, 2112);
            break;
        }'''
new2 = '''        case 0x30: {   /* READ START：按页号从假 NAND 取数据 */
            uint32_t page = s->regs[R_FMC_ADDR0 >> 2];
            uint32_t stride = (s->version >= 5) ? 16448u : 2112u;
            uint64_t src = 0x81000000ull + (uint64_t)page * stride;
            address_space_read(&address_space_memory, src, MEMTXATTRS_UNSPECIFIED,
                               s->page, stride);
            break;
        }'''
assert old2 in s, 'page read anchor'
s = s.replace(old2, new2, 1)
open(p, 'w').write(s)
print('FMI: page size by version (A6X 16384+64)')
PY
cd build
make -j"$(nproc)" > /tmp/qb85.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb85.log; exit 1; }
echo build OK
