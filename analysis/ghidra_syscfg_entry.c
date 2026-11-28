// ===== FUN_9ff1bfa0 @ 9ff1bfa0 =====

void FUN_9ff1bfa0(int param_1,int param_2)

{
  int *piVar1;
  int iVar2;
  undefined4 uVar3;
  int iVar4;
  undefined1 auStack_224 [512];
  int local_24;
  
  piVar1 = DAT_9ff1c058;
  local_24 = *DAT_9ff1c058;
  if ((((param_1 < 2) || (iVar2 = FUN_9ff1be04(*(undefined4 *)(param_2 + 0x24)), iVar2 != 0)) ||
      (iVar2 = FUN_9ff00b24(*(undefined4 *)(param_2 + 0x24),1), iVar2 != 0)) ||
     (iVar2 = FUN_9ff2b498(*(undefined4 *)(param_2 + 0x24),DAT_9ff1c05c,7), iVar2 == 0)) {
    uVar3 = 0xffffffff;
  }
  else if (param_1 == 2) {
    FUN_9ff1bf04(*(undefined4 *)(param_2 + 0x24));
    uVar3 = 0;
  }
  else {
    auStack_224[0] = 0;
    iVar4 = 2;
    iVar2 = param_2;
    do {
      FUN_9ff2aeac(auStack_224,*(undefined4 *)(iVar2 + 0x38),0x200);
      if (param_1 + -1 != iVar4) {
        FUN_9ff2aeac(auStack_224,DAT_9ff1c060,0x200);
      }
      iVar4 = iVar4 + 1;
      iVar2 = iVar2 + 0x14;
    } while (param_1 != iVar4);
    FUN_9ff1bf30(*(undefined4 *)(param_2 + 0x24),auStack_224,1);
    uVar3 = 0;
  }
  if (local_24 != *piVar1) {
    FUN_9ff181a4(uVar3);
  }
  return;
}



// ===== FUN_9ff1c064 @ 9ff1c064 =====

void FUN_9ff1c064(int param_1,int param_2)

{
  int *piVar1;
  int iVar2;
  uint uVar3;
  int iVar4;
  undefined4 uVar5;
  undefined1 *puVar6;
  uint uVar7;
  undefined1 auStack_4a [33];
  undefined1 auStack_29 [17];
  int local_18;
  
  piVar1 = DAT_9ff1c124;
  local_18 = *DAT_9ff1c124;
  if (param_1 == 2) {
    iVar2 = FUN_9ff2b498(*(undefined4 *)(param_2 + 0x24),DAT_9ff1c128,7);
    if (iVar2 == 0) {
      iVar2 = FUN_9ff2b41c(*(undefined4 *)(param_2 + 0x24));
      if (iVar2 == 0xb) {
        iVar2 = *(int *)(param_2 + 0x24);
        uVar3 = FUN_9ff167ec((uint)*(byte *)(iVar2 + 8) << 0x10 | (uint)*(byte *)(iVar2 + 7) << 0x18
                             | (uint)*(byte *)(iVar2 + 10) | (uint)*(byte *)(iVar2 + 9) << 8,
                             auStack_29,0x11);
        uVar7 = 0;
        if (uVar3 < 0x11) {
          for (; uVar7 != uVar3; uVar7 = uVar7 + 1) {
            FUN_9ff2ae54(auStack_4a + uVar7 * 2,uVar7 * -2 + 0x21,DAT_9ff1c12c,auStack_29[uVar7]);
          }
          puVar6 = auStack_4a;
LAB_9ff1c108:
          uVar5 = FUN_9ff1bf30(DAT_9ff1c130,puVar6,0);
          goto LAB_9ff1c112;
        }
      }
    }
    else {
      iVar2 = FUN_9ff1be7c(*(undefined4 *)(param_2 + 0x24));
      if (iVar2 != 0) {
        iVar4 = FUN_9ff1be04(iVar2 + 0x14);
        if ((iVar4 == 0) && (iVar4 = FUN_9ff00b24(iVar2 + 0x14,0), iVar4 == 0)) {
          puVar6 = *(undefined1 **)(iVar2 + 8);
          goto LAB_9ff1c108;
        }
      }
    }
  }
  uVar5 = 0xffffffff;
LAB_9ff1c112:
  if (local_18 != *piVar1) {
    FUN_9ff181a4(uVar5);
  }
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



