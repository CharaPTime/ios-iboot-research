#!/bin/bash
# Patch helper: adapt the tree copy for GNU/clang-GNU assembler syntax.
# NOTE: only touches the WSL copy ($HOME/iboot), never the pristine repo.
set -e
cd "$HOME/iboot"

# 1) assembler.h uses Apple cctools' $0 macro-argument syntax; rewrite to GNU as style.
cat > arch/arm/include/arch/arm/assembler.h <<'EOF'
/*
 * Copyright (c) 2011 Apple Inc.  All rights reserved.
 *
 * This document is the property of Apple Inc.
 * It is considered confidential and proprietary.
 *
 * This document may not be reproduced or transmitted in any form,
 * in whole or in part, without the express written permission of
 * Apple Inc.
 */

/* [wsl-patch] rewritten from cctools "$0" macro syntax to GNU as "\arg" */

.macro ARM_FUNCTION name
	.text
	.arm
	.balign 4
	.global \name
\name:
.endmacro

.macro THUMB_FUNCTION name
	.text
	.thumb_func \name
	.balign 2
	.global \name
\name:
.endmacro
EOF
echo "patched assembler.h"
