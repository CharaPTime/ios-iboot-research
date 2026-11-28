// ===== FUN_9ff00aec @ 9ff00aec =====

void FUN_9ff00aec(void)

{
  int iVar1;
  undefined4 uVar2;
  
  iVar1 = FUN_9ff1b964(*DAT_9ff00b1c);
  if (iVar1 != 0) {
    FUN_9ff1c810(iVar1,0,0);
  }
  uVar2 = *DAT_9ff00b20;
  iVar1 = FUN_9ff1b964(uVar2);
  if (iVar1 != 0) {
    FUN_9ff16844(uVar2);
  }
  FUN_9ff1c6f0(0);
  return;
}



// ===== FUN_9ff0c524 @ 9ff0c524 =====

undefined4 FUN_9ff0c524(undefined4 *param_1,undefined4 param_2)

{
  undefined4 *puVar1;
  int *piVar2;
  undefined4 uVar3;
  int iVar4;
  int iVar5;
  int iVar6;
  int iVar7;
  int *piVar8;
  undefined4 uVar9;
  
  iVar4 = (*(code *)param_1[6])(*param_1);
  piVar2 = DAT_9ff0c634;
  puVar1 = DAT_9ff0c630;
  piVar8 = DAT_9ff0c62c;
  *DAT_9ff0c62c = (int)param_1;
  *puVar1 = 0;
  puVar1 = DAT_9ff0c638;
  *piVar2 = 0;
  *puVar1 = 0;
  *DAT_9ff0c63c = 0;
  *DAT_9ff0c640 = 0;
  iVar5 = FUN_9ff13278(0x50,0);
  if (iVar5 == 0) {
    iVar4 = 0x50;
  }
  else {
    iVar6 = FUN_9ff132fc(iVar4,0x20,0);
    *piVar2 = iVar6;
    if (iVar6 != 0) {
      iVar6 = (*(code *)((undefined4 *)*piVar8)[4])(*(undefined4 *)*piVar8,param_2);
      iVar7 = (*(code *)((undefined4 *)*piVar8)[5])(*(undefined4 *)*piVar8,param_2);
      piVar8 = (int *)(*(code *)((undefined4 *)*piVar8)[1])(*(undefined4 *)*piVar8,param_2);
      uVar9 = DAT_9ff0c660;
      uVar3 = DAT_9ff0c658;
      if (*piVar8 == DAT_9ff0c64c) {
        *DAT_9ff0c65c = param_2;
      }
      else {
        if (*piVar8 != DAT_9ff0c650) {
                    /* WARNING: Subroutine does not return */
          FUN_9ff180cc(DAT_9ff0c644,DAT_9ff0c66c);
        }
        *DAT_9ff0c654 = param_2;
        uVar9 = uVar3;
      }
      FUN_9ff1b544(iVar5,uVar9,iVar4 * iVar7 * iVar6,0,0x200);
      *(undefined4 *)(iVar5 + 0x20) = DAT_9ff0c664;
      *(undefined4 *)(iVar5 + 0x2c) = DAT_9ff0c668;
      FUN_9ff1b32c(iVar5);
      return 1;
    }
  }
                    /* WARNING: Subroutine does not return */
  FUN_9ff180cc(DAT_9ff0c644,DAT_9ff0c648,iVar4);
}



// ===== FUN_9ff0c670 @ 9ff0c670 =====

int FUN_9ff0c670(int param_1,uint param_2,int param_3,uint param_4)

{
  int iVar1;
  bool bVar2;
  undefined4 *puVar3;
  int iVar4;
  uint uVar5;
  int iVar6;
  uint uVar7;
  int iVar8;
  undefined4 uVar9;
  longlong lVar10;
  uint local_24;
  
  iVar6 = param_1 + 0x30;
  iVar4 = FUN_9ff2af0c(iVar6,DAT_9ff0c7bc);
  if (iVar4 == 0) {
    uVar9 = *DAT_9ff0c7c0;
    bVar2 = false;
  }
  else {
    iVar4 = FUN_9ff2af0c(iVar6,DAT_9ff0c7c4);
    if (iVar4 != 0) {
      FUN_9ff2ae78(DAT_9ff0c7cc,iVar6);
      return -1;
    }
    bVar2 = true;
    uVar9 = *DAT_9ff0c7c8;
  }
  puVar3 = DAT_9ff0c7d0;
  iVar4 = (*(code *)((undefined4 *)*DAT_9ff0c7d0)[5])(*(undefined4 *)*DAT_9ff0c7d0,uVar9);
  iVar6 = (*(code *)((undefined4 *)*puVar3)[6])(*(undefined4 *)*puVar3,uVar9);
  uVar7 = *(uint *)(param_1 + 0x14);
  iVar8 = *(int *)(param_1 + 0x18);
  if ((param_3 < iVar8) || ((iVar8 == param_3 && (param_2 < uVar7)))) {
    iVar1 = param_3 + (uint)CARRY4(param_4,param_2);
    if ((iVar8 < iVar1) || ((iVar1 == iVar8 && (uVar7 < param_4 + param_2)))) {
      param_4 = uVar7 - param_2;
    }
    iVar4 = iVar4 * iVar6;
    lVar10 = FUN_9ff2a424(param_2,param_3,iVar4,0);
    if ((lVar10 == 0) && (iVar6 = FUN_9ff2a5e8(param_4,iVar4), iVar6 == 0)) {
      iVar6 = FUN_9ff2a598(param_4,iVar4);
      uVar7 = FUN_9ff2a3d0(param_2,param_3,iVar4,0);
      local_24 = 0;
      while( true ) {
        uVar5 = (*(code *)((undefined4 *)*puVar3)[3])(*(undefined4 *)*puVar3,uVar9);
        if (uVar5 <= (local_24 & 0xffff)) break;
        if (bVar2) {
          (*(code *)((undefined4 *)*DAT_9ff0c7d0)[0xc])(*(undefined4 *)*DAT_9ff0c7d0);
        }
        else {
          for (uVar5 = uVar7; uVar5 = uVar5 & 0xffff, uVar5 < iVar6 + uVar7; uVar5 = uVar5 + 1) {
            (*(code *)((undefined4 *)*puVar3)[9])
                      (*(undefined4 *)*puVar3,uVar9,local_24 & 0xffff,uVar5);
          }
        }
        local_24 = local_24 + 1;
      }
      return iVar4 * iVar6;
    }
  }
  return 0;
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



// ===== FUN_9ff00aec @ 9ff00aec =====

void FUN_9ff00aec(void)

{
  int iVar1;
  undefined4 uVar2;
  
  iVar1 = FUN_9ff1b964(*DAT_9ff00b1c);
  if (iVar1 != 0) {
    FUN_9ff1c810(iVar1,0,0);
  }
  uVar2 = *DAT_9ff00b20;
  iVar1 = FUN_9ff1b964(uVar2);
  if (iVar1 != 0) {
    FUN_9ff16844(uVar2);
  }
  FUN_9ff1c6f0(0);
  return;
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



