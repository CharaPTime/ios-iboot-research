// ===== FUN_9ff1b5d4 @ 9ff1b5d4 =====

undefined4 FUN_9ff1b5d4(int param_1,uint param_2,int param_3,uint param_4)

{
  undefined4 uVar1;
  
  if ((*(int *)(param_1 + 0x48) == *(int *)(param_1 + 0x40)) &&
     (*(int *)(param_1 + 0x4c) == *(int *)(param_1 + 0x44))) {
    *(uint *)(param_1 + 0x40) = param_2;
    *(int *)(param_1 + 0x44) = param_3;
    *(uint *)(param_1 + 0x48) = param_4 + param_2;
    *(uint *)(param_1 + 0x4c) = param_3 + (uint)CARRY4(param_4,param_2);
    FUN_9ff2ae78(DAT_9ff1b61c);
    uVar1 = 0;
  }
  else {
    uVar1 = 0xffffffff;
  }
  return uVar1;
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



// ===== FUN_9ff0dba8 @ 9ff0dba8 =====

undefined4 FUN_9ff0dba8(undefined4 *param_1)

{
  int iVar1;
  int iVar2;
  undefined4 uVar3;
  
  iVar1 = (*(code *)param_1[2])(*param_1);
  iVar2 = FUN_9ff13278(0x50,0);
  if (iVar2 == 0) {
    FUN_9ff2ae78(DAT_9ff0dc30);
  }
  else if (iVar1 == 0) {
    iVar1 = FUN_9ff29f64(*DAT_9ff0dc3c,*DAT_9ff0dc40);
    if (iVar1 == 0) {
      FUN_9ff1b544(iVar2,DAT_9ff0dc34,0x8000,0,0x4000);
      uVar3 = DAT_9ff0dc44;
      goto LAB_9ff0dc14;
    }
  }
  else {
    iVar1 = FUN_9ff0e33c();
    if (iVar1 == 0) {
      FUN_9ff1b544(iVar2,DAT_9ff0dc34,0x8000,0,0x4000);
      uVar3 = DAT_9ff0dc38;
LAB_9ff0dc14:
      *(undefined4 *)(iVar2 + 0x20) = uVar3;
      FUN_9ff1b32c(iVar2);
      FUN_9ff16844(DAT_9ff0dc34);
      return 0;
    }
  }
  return 0xffffffff;
}



// ===== FUN_9ff0dc48 @ 9ff0dc48 =====

int FUN_9ff0dc48(undefined4 param_1,undefined4 param_2,int param_3,int param_4)

{
  int iVar1;
  undefined4 uVar2;
  uint uVar3;
  
  uVar3 = param_4 - 1;
  if (uVar3 != 0) {
    uVar3 = 1;
  }
  if (param_3 != 1) {
    uVar3 = uVar3 | 1;
  }
  uVar2 = DAT_9ff0dc88;
  if (uVar3 == 0) {
    if (param_4 == 0) {
      return 0;
    }
    iVar1 = FUN_9ff29ef0();
    iVar1 = (**(code **)(iVar1 + 4))(param_2,0x4000);
    uVar2 = DAT_9ff0dc8c;
    if (iVar1 != 0) {
      return param_4;
    }
  }
  FUN_9ff2ae78(uVar2);
  return -1;
}



