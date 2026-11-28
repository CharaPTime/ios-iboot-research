// ===== FUN_9ff10230 @ 9ff10230 =====

uint FUN_9ff10230(int param_1,int param_2,uint param_3,int param_4,int param_5)

{
  int iVar1;
  int iVar2;
  uint uVar3;
  uint uVar4;
  int iVar5;
  int iVar6;
  
  iVar2 = FUN_9ff0fe70();
  if (iVar2 == 0) {
    param_3 = 0xffffffff;
  }
  else {
    FUN_9ff0feac(param_1);
    FUN_9ff0fec0(param_1);
    iVar1 = DAT_9ff10334;
    iVar5 = param_1 * 0x54 + DAT_9ff10334;
    *(int *)(iVar5 + 0x1c) = param_2;
    iVar6 = param_1 * 0x54 + 0x38 + iVar1;
    uVar3 = param_3;
    if (7 < param_3) {
      uVar3 = 8;
    }
    *(uint *)(iVar5 + 0x20) = uVar3;
    *(uint *)(iVar5 + 0x24) = param_3;
    *(undefined4 *)(iVar5 + 0x4c) = 0;
    *(undefined4 *)(iVar5 + 0x28) = 0;
    *(undefined4 *)(iVar5 + 0x2c) = 0;
    *(undefined4 *)(iVar5 + 0x30) = 0;
    FUN_9ff185c0(iVar6);
    if (param_5 == 0) {
      **(undefined4 **)(iVar2 + 0x1c) = 0;
    }
    else {
      *(uint *)(iVar5 + 0x48) = *(uint *)(iVar5 + 0x48) | 0x80;
    }
    for (uVar3 = 0; uVar4 = DAT_9ff10338, iVar5 = param_1 * 0x54 + iVar1,
        uVar3 < *(uint *)(iVar5 + 0x20); uVar3 = uVar3 + 1) {
      **(uint **)(iVar2 + 0x10) = (uint)*(byte *)(param_2 + uVar3);
    }
    **(uint **)(iVar2 + 0x34) = param_3;
    uVar4 = *(uint *)(iVar5 + 0x48) | uVar4;
    *(uint *)(iVar5 + 0x48) = uVar4;
    **(uint **)(iVar2 + 4) = uVar4;
    FUN_9ff0fe90(param_1,1);
    if (param_4 == 0) {
      param_3 = 0;
    }
    else {
      while (*(int *)(param_1 * 0x54 + iVar1 + 0x4c) == 0) {
        FUN_9ff18960(iVar6);
      }
      do {
      } while ((**(uint **)(iVar2 + 8) & 0x7c0) != 0);
    }
  }
  return param_3;
}



// ===== FUN_9ff0fe70 @ 9ff0fe70 =====

int FUN_9ff0fe70(uint param_1)

{
  int iVar1;
  
  if ((param_1 < 5) && ((0x1f >> (param_1 & 0xff) & 1U) != 0)) {
    iVar1 = param_1 * 0x40 + DAT_9ff0fe8c;
  }
  else {
    iVar1 = 0;
  }
  return iVar1;
}



// ===== FUN_9ff0feac @ 9ff0feac =====

void FUN_9ff0feac(void)

{
  undefined4 *puVar1;
  
  puVar1 = (undefined4 *)FUN_9ff0fe70();
  *(uint *)*puVar1 = *(uint *)*puVar1 | 4;
  return;
}



// ===== FUN_9ff0fec0 @ 9ff0fec0 =====

void FUN_9ff0fec0(void)

{
  undefined4 *puVar1;
  
  puVar1 = (undefined4 *)FUN_9ff0fe70();
  *(uint *)*puVar1 = *(uint *)*puVar1 | 8;
  return;
}



