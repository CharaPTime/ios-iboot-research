#!/bin/bash
# 取 iBoot(RELEASE) 构建的 ALL_OBJS（即链接顺序），写到 build-iboot-rel/link_order.txt
cd "$HOME/iboot" || exit 1
OBJROOT="$PWD/build-iboot-rel"
mkdir -p "$OBJROOT"
make -f makefiles/main.mk \
  APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=iBoot BUILD=RELEASE CONFIG= \
  CONFIG_FILE="$PWD/apps/iBoot/config/ipad2-config-base.mk" \
  IMAGE_TYPE=ibot IMAGE_FORMAT=img3 CRYPTO_HASH=sha1 \
  OBJROOT="$OBJROOT" SYMROOT="$OBJROOT" TOOLS_BIN="$OBJROOT/build/tools" \
  XBS_BUILD_TAG='"x"' DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL \
  -p 2>/dev/null > /tmp/mk.db
grep -E '^ALL_OBJS' /tmp/mk.db | tail -1 | sed 's/^ALL_OBJS *= *//' | tr ' ' '\n' | grep -v '^$' > "$OBJROOT/link_order.txt"
echo "entries: $(wc -l < "$OBJROOT/link_order.txt")"
head -8 "$OBJROOT/link_order.txt"
echo ...
tail -4 "$OBJROOT/link_order.txt"
