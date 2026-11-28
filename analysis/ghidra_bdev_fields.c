// ===== FUN_9ff1c810 @ 9ff1c810 =====

int FUN_9ff1c810(int param_1,undefined4 param_2,undefined4 param_3)

{
  int iVar1;
  int iVar2;
  int iVar3;
  
  iVar1 = FUN_9ff132fc(0x200,0x20,0);
  if (iVar1 == 0) {
    return 0;
  }
  iVar2 = (**(code **)(param_1 + 0x1c))(param_1,iVar1,param_2,param_3,0x200);
  if (iVar2 == 0x200) {
    iVar2 = FUN_9ff14230(iVar1,param_1,param_2,param_3);
    if (iVar2 == 0) {
      iVar3 = *DAT_9ff1c88c;
      if (iVar3 == 0) goto LAB_9ff1c878;
    }
    else {
      iVar3 = 3;
      *DAT_9ff1c88c = 3;
    }
    FUN_9ff1c204(DAT_9ff1c890,iVar3,0);
  }
  else {
    iVar2 = 0;
  }
LAB_9ff1c878:
  FUN_9ff12ff4(iVar1);
  return iVar2;
}



// ===== FUN_9ff16844 @ 9ff16844 =====

undefined4 FUN_9ff16844(void)

{
  int *piVar1;
  undefined4 *puVar2;
  int iVar3;
  int iVar4;
  int local_2c;
  undefined4 local_28;
  undefined4 local_24;
  undefined4 local_20;
  undefined4 local_18;
  
  piVar1 = DAT_9ff168a8;
  if ((((*DAT_9ff168a8 == 0) && (iVar3 = FUN_9ff1b964(), iVar3 != 0)) &&
      (iVar4 = (**(code **)(iVar3 + 0x1c))(iVar3,&local_2c,0x4000,0,0x18), 0 < iVar4)) &&
     (local_2c == DAT_9ff168ac)) {
    FUN_9ff2ae78(DAT_9ff168b0,local_20,local_18,local_28,local_24);
    FUN_9ff1b5d4(iVar3,0x2000,0,0x6000);
    puVar2 = DAT_9ff168b4;
    *piVar1 = iVar3;
    *puVar2 = local_18;
    return 1;
  }
  return 0;
}



// ===== FUN_9ff16844 @ 9ff16844 =====

undefined4 FUN_9ff16844(void)

{
  int *piVar1;
  undefined4 *puVar2;
  int iVar3;
  int iVar4;
  int local_2c;
  undefined4 local_28;
  undefined4 local_24;
  undefined4 local_20;
  undefined4 local_18;
  
  piVar1 = DAT_9ff168a8;
  if ((((*DAT_9ff168a8 == 0) && (iVar3 = FUN_9ff1b964(), iVar3 != 0)) &&
      (iVar4 = (**(code **)(iVar3 + 0x1c))(iVar3,&local_2c,0x4000,0,0x18), 0 < iVar4)) &&
     (local_2c == DAT_9ff168ac)) {
    FUN_9ff2ae78(DAT_9ff168b0,local_20,local_18,local_28,local_24);
    FUN_9ff1b5d4(iVar3,0x2000,0,0x6000);
    puVar2 = DAT_9ff168b4;
    *piVar1 = iVar3;
    *puVar2 = local_18;
    return 1;
  }
  return 0;
}



// ===== FUN_9ff1b544 @ 9ff1b544 =====

undefined4 FUN_9ff1b544(int param_1,undefined4 param_2,uint param_3,int param_4,undefined4 param_5)

{
  undefined4 uVar1;
  uint uVar2;
  uint uVar3;
  
  FUN_9ff2b038(param_1 + 0x30,param_2,0x10);
  *(undefined4 *)(param_1 + 4) = 0;
  *(undefined4 *)(param_1 + 8) = param_5;
  uVar2 = FUN_9ff2b7e8(param_5);
  *(uint *)(param_1 + 0x14) = param_3;
  *(int *)(param_1 + 0x18) = param_4;
  *(undefined4 *)(param_1 + 0x1c) = DAT_9ff1b5c0;
  uVar1 = DAT_9ff1b5c4;
  uVar3 = param_4 << (0x20 - uVar2 & 0xff) | param_3 >> (uVar2 & 0xff);
  if (-1 < (int)(uVar2 - 0x20)) {
    uVar3 = param_4 >> (uVar2 - 0x20 & 0xff);
  }
  *(uint *)(param_1 + 0x10) = uVar2;
  *(undefined4 *)(param_1 + 0x20) = uVar1;
  uVar1 = DAT_9ff1b5c8;
  *(uint *)(param_1 + 0xc) = uVar3;
  *(undefined4 *)(param_1 + 0x24) = uVar1;
  *(undefined4 *)(param_1 + 0x28) = DAT_9ff1b5cc;
  *(undefined4 *)(param_1 + 0x2c) = DAT_9ff1b5d0;
  *(undefined4 *)(param_1 + 0x40) = 0;
  *(undefined4 *)(param_1 + 0x44) = 0;
  *(undefined4 *)(param_1 + 0x48) = 0;
  *(undefined4 *)(param_1 + 0x4c) = 0;
  return 0;
}



// ===== FUN_9ff13af0 @ 9ff13af0 =====

void FUN_9ff13af0(void)

{
  int iVar1;
  uint uVar2;
  int iVar3;
  
  iVar1 = DAT_9ff13b40;
  for (iVar3 = *(int *)(DAT_9ff13b40 + 4); iVar3 != iVar1; iVar3 = *(int *)(iVar3 + 4)) {
    uVar2 = *(uint *)(iVar3 + 0x1c);
    FUN_9ff2ae78(DAT_9ff13b44,iVar3,*(undefined4 *)(iVar3 + 8),uVar2 >> 0x18,uVar2 >> 0x10 & 0xff,
                 uVar2 >> 8 & 0xff,uVar2 & 0xff,*(undefined4 *)(iVar3 + 0xc));
    if (*(int *)(iVar3 + 0x14) != 0) {
      FUN_9ff2ae78(DAT_9ff13b48);
    }
    FUN_9ff2ae78(DAT_9ff13b4c);
  }
  return;
}



