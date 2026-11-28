// ===== FUN_9ff1b32c @ 9ff1b32c =====

undefined4 FUN_9ff1b32c(undefined4 *param_1)

{
  undefined4 *puVar1;
  
  puVar1 = DAT_9ff1b338;
  *param_1 = *DAT_9ff1b338;
  *puVar1 = param_1;
  return 0;
}



// ===== FUN_9ff1b964 @ 9ff1b964 =====

undefined4 * FUN_9ff1b964(undefined4 param_1)

{
  int iVar1;
  undefined4 *puVar2;
  
  puVar2 = (undefined4 *)*DAT_9ff1b988;
  while ((puVar2 != (undefined4 *)0x0 && (iVar1 = FUN_9ff2af0c(puVar2 + 0xc,param_1), iVar1 != 0)))
  {
    puVar2 = (undefined4 *)*puVar2;
  }
  return puVar2;
}



// ===== FUN_9ff1c6f0 @ 9ff1c6f0 =====

void FUN_9ff1c6f0(void)

{
  FUN_9ff13af0();
  return;
}



// ===== FUN_9ff0c7d4 @ 9ff0c7d4 =====

int FUN_9ff0c7d4(int param_1,int param_2,uint param_3,int param_4)

{
  int iVar1;
  uint uVar2;
  int iVar3;
  uint uVar4;
  undefined4 uVar5;
  int iVar6;
  uint uVar7;
  int *piVar8;
  uint uVar9;
  uint uVar10;
  int iVar11;
  uint local_34;
  int local_30;
  int local_2c;
  undefined1 auStack_24 [4];
  
  param_1 = param_1 + 0x30;
  iVar1 = FUN_9ff2af0c(param_1,DAT_9ff0c950);
  piVar8 = DAT_9ff0c954;
  if ((iVar1 == 0) ||
     (iVar1 = FUN_9ff2af0c(param_1,DAT_9ff0c958), piVar8 = DAT_9ff0c95c, iVar1 == 0)) {
    iVar11 = *piVar8;
    iVar1 = (*(code *)((undefined4 *)*DAT_9ff0c964)[4])(*(undefined4 *)*DAT_9ff0c964,iVar11);
    uVar2 = (*(code *)((undefined4 *)*DAT_9ff0c964)[6])(*(undefined4 *)*DAT_9ff0c964,iVar11);
    iVar3 = (*(code *)((undefined4 *)*DAT_9ff0c964)[5])(*(undefined4 *)*DAT_9ff0c964,iVar11);
    uVar9 = (param_3 - 1) + param_4;
    uVar4 = uVar2 * iVar3 >> 9;
    if (uVar9 <= iVar1 * uVar4) {
      local_2c = 0;
      local_34 = param_3;
      local_30 = param_2;
      do {
        if (uVar9 < local_34) {
          return local_2c;
        }
        iVar1 = FUN_9ff2a598(local_34,uVar4);
        uVar5 = FUN_9ff2a5e8(local_34,uVar4);
        iVar3 = FUN_9ff2a598(uVar5,uVar2 >> 9);
        if ((((*DAT_9ff0c96c == 0) || (iVar11 != *DAT_9ff0c970)) || (iVar1 != *DAT_9ff0c974)) ||
           (piVar8 = DAT_9ff0c97c, iVar3 != *DAT_9ff0c978)) {
          *DAT_9ff0c96c = 0;
          for (uVar10 = 0;
              uVar7 = (*(code *)((undefined4 *)*DAT_9ff0c964)[3])
                                (*(undefined4 *)*DAT_9ff0c964,iVar11), piVar8 = DAT_9ff0c97c,
              uVar10 < uVar7; uVar10 = uVar10 + 1) {
            iVar6 = (*(code *)((undefined4 *)*DAT_9ff0c964)[7])
                              (*(undefined4 *)*DAT_9ff0c964,iVar11,uVar10,iVar1,iVar3,*DAT_9ff0c97c,
                               auStack_24);
            if (iVar6 != 0) {
              *DAT_9ff0c96c = 1;
              *DAT_9ff0c970 = iVar11;
              *DAT_9ff0c974 = iVar1;
              *DAT_9ff0c978 = iVar3;
              goto LAB_9ff0c90e;
            }
          }
          if (*DAT_9ff0c96c == 0) {
            return local_2c;
          }
        }
LAB_9ff0c90e:
        iVar1 = FUN_9ff2a5e8(uVar5,uVar2 >> 9);
        FUN_9ff2b0f0(local_30,iVar1 * 0x200 + *piVar8,0x200);
        local_2c = local_2c + 1;
        local_30 = local_30 + 0x200;
        local_34 = local_34 + 1;
      } while( true );
    }
    FUN_9ff2ae78(DAT_9ff0c968,param_3,uVar9,0,iVar1 * uVar4);
  }
  else {
    FUN_9ff2ae78(DAT_9ff0c960,param_1);
  }
  return -1;
}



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



// ===== FUN_9ff2af0c @ 9ff2af0c =====

int FUN_9ff2af0c(char *param_1,char *param_2)

{
  char cVar1;
  
  while( true ) {
    cVar1 = *param_1 - *param_2;
    if ((cVar1 != '\0') || (*param_1 == '\0')) break;
    param_1 = param_1 + 1;
    param_2 = param_2 + 1;
  }
  return (int)cVar1;
}



