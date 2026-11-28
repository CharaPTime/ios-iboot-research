// ===== FUN_9ff13cc8 @ 9ff13cc8 =====

void FUN_9ff13cc8(int param_1,int param_2,undefined4 *param_3,uint *param_4)

{
  int iVar1;
  uint uVar2;
  undefined4 uVar3;
  int iVar4;
  int iVar5;
  int iVar6;
  int *piVar7;
  undefined4 uVar8;
  uint uVar9;
  int *piVar10;
  uint uVar11;
  undefined8 uVar12;
  undefined4 uVar13;
  undefined4 uVar14;
  int local_90;
  int local_7c;
  undefined4 local_78;
  undefined4 local_70;
  undefined4 local_6c;
  int *local_68;
  int local_64;
  uint local_60;
  int local_5c;
  int local_58;
  undefined1 auStack_54 [16];
  undefined1 auStack_44 [32];
  int local_24;
  
  local_24 = *DAT_9ff1419c;
  uVar3 = DAT_9ff141a8;
  uVar8 = DAT_9ff141b4;
  if (param_1 == 0) {
    uVar13 = 0x114;
    uVar14 = DAT_9ff141a0;
    goto LAB_9ff13d0e;
  }
  if (param_3 == (undefined4 *)0x0) {
    uVar13 = 0x115;
    uVar14 = DAT_9ff141a4;
    goto LAB_9ff13d0e;
  }
  if (param_4 == (uint *)0x0) {
    uVar13 = 0x116;
    uVar14 = DAT_9ff141b8;
    goto LAB_9ff13d0e;
  }
  if (*param_4 == 0) {
    uVar13 = 0x117;
    uVar14 = DAT_9ff141bc;
    goto LAB_9ff13d0e;
  }
  local_64 = 0;
  local_58 = 0;
  uVar9 = *(uint *)(param_1 + 4);
  piVar10 = (int *)*param_3;
  if ((*param_4 < uVar9) || (piVar10 == (int *)0x0)) {
    iVar1 = -1;
  }
  else {
    if (uVar9 == 0) {
      uVar13 = 0x1a9;
      uVar3 = DAT_9ff141c4;
      uVar8 = DAT_9ff141c8;
      uVar14 = DAT_9ff141c0;
      goto LAB_9ff13d0e;
    }
    if (*(int *)(param_1 + 0xc) == DAT_9ff141cc) {
      piVar7 = *(int **)(param_1 + 0x14);
      if (*piVar7 != DAT_9ff141d8) goto LAB_9ff14120;
      if (piVar10 != piVar7) {
        FUN_9ff2b0f0(piVar10,piVar7,uVar9);
      }
LAB_9ff14152:
      iVar1 = FUN_9ff13630(&local_58,piVar10,uVar9,0);
      if (iVar1 != 0) goto LAB_9ff14120;
      if (*(int *)(param_1 + 0xc) == DAT_9ff141d0) {
        uVar11 = *(uint *)(param_1 + 0x10);
        uVar2 = 1;
      }
      else {
        uVar11 = *(uint *)(param_1 + 0x10);
        uVar2 = uVar11 >> 2 & 1;
      }
      if (local_58 == 0) {
        uVar13 = 0x1ea;
        uVar3 = DAT_9ff141e0;
        uVar8 = DAT_9ff141e4;
        uVar14 = DAT_9ff141dc;
        goto LAB_9ff13d0e;
      }
      local_90 = FUN_9ff13738(local_58,uVar2);
      if ((local_90 != 0) &&
         (((local_90 != 1 || ((uVar11 & 2) != 0)) || (iVar1 = FUN_9ff18d38(), iVar1 == 0))))
      goto LAB_9ff14120;
      iVar1 = local_58;
      uVar2 = *(uint *)(param_1 + 0x10);
      if (local_58 == 0) {
        uVar13 = 0x226;
        uVar3 = DAT_9ff141e8;
        uVar8 = DAT_9ff141ec;
        uVar14 = DAT_9ff141dc;
        goto LAB_9ff13d0e;
      }
      uVar3 = FUN_9ff2bb3c();
      iVar4 = FUN_9ff13b50(iVar1,DAT_9ff141f0,uVar3,0,0,1,1,0);
      if ((iVar4 == 0) &&
         ((iVar4 = FUN_9ff2bb30(), iVar4 == 0 ||
          ((iVar4 = FUN_9ff13b50(iVar1,DAT_9ff141f4,1,0,0,1,1,0), iVar4 == 0 &&
           (((uVar2 & 8) == 0 ||
            (iVar4 = FUN_9ff13c20(iVar1,DAT_9ff141f8,1,0,0,1,&local_64), iVar4 == 0)))))))) {
        uVar3 = FUN_9ff2bb00();
        iVar4 = FUN_9ff13b50(iVar1,DAT_9ff141fc,uVar3,0,0,1,1,0);
        if ((iVar4 != 0) ||
           ((param_2 != 0 &&
            (iVar4 = FUN_9ff13b50(iVar1,DAT_9ff14200,param_2,0,0,1,0,0), iVar4 != 0))))
        goto LAB_9ff13f8a;
        uVar3 = FUN_9ff1db8c();
        iVar4 = FUN_9ff13b50(iVar1,DAT_9ff14204,uVar3,0,uVar2 & 1,0,0,0);
        if (iVar4 != 0) goto LAB_9ff13f8a;
        uVar3 = FUN_9ff2bb24();
        iVar4 = FUN_9ff13b50(iVar1,DAT_9ff14208,uVar3,0,1,0,1,0);
        if (iVar4 != 0) goto LAB_9ff13f8a;
        uVar3 = FUN_9ff168b8();
        iVar4 = FUN_9ff13b50(iVar1,DAT_9ff1420c,uVar3,0,0,0,0,0);
        if (iVar4 != 0) goto LAB_9ff13f8a;
        uVar12 = FUN_9ff2bb18();
        uVar3 = FUN_9ff16a08();
        iVar1 = FUN_9ff13b50(iVar1,DAT_9ff14210,(int)uVar12,(int)((ulonglong)uVar12 >> 0x20),0,uVar3
                             ,0,0);
        if (iVar1 != 0) goto LAB_9ff13f8a;
      }
      else {
LAB_9ff13f8a:
        if (((uVar2 & 2) != 0) || (iVar1 = FUN_9ff18d38(1), iVar1 == 0)) goto LAB_9ff14120;
        FUN_9ff2ae78(DAT_9ff14214);
        local_90 = 1;
      }
      local_60 = 0;
      iVar5 = FUN_9ff134c0(local_58,DAT_9ff14218,&local_5c,&local_60,0);
      iVar4 = local_58;
      iVar1 = local_5c;
      uVar2 = local_60;
      if (iVar5 != 0) goto LAB_9ff14120;
      uVar3 = DAT_9ff14224;
      uVar8 = DAT_9ff14228;
      if (local_5c == 0) {
        uVar13 = 0x326;
        uVar14 = DAT_9ff1421c;
LAB_9ff13d0e:
                    /* WARNING: Subroutine does not return */
        FUN_9ff180cc(uVar3,DAT_9ff141ac,DAT_9ff141b0,uVar8,uVar13,uVar14);
      }
      if (local_60 == 0) {
        uVar13 = 0x327;
        uVar14 = DAT_9ff14220;
        goto LAB_9ff13d0e;
      }
      FUN_9ff2af28(auStack_54,0,0x30);
      local_7c = 0;
      while( true ) {
        local_70 = 0x38;
        iVar5 = FUN_9ff134c0(iVar4,DAT_9ff1422c,&local_68,&local_70,local_7c);
        if (iVar5 == 2) break;
        if (local_90 != 0) {
LAB_9ff140fc:
          if (iVar5 == 0) goto LAB_9ff140fe;
          goto LAB_9ff14120;
        }
        uVar11 = local_68[1];
        if (uVar11 == 0xc0) {
          local_78 = 0x10000000;
LAB_9ff14178:
          uVar11 = uVar11 >> 3;
        }
        else {
          if (uVar11 != 0x100) {
            if (uVar11 != 0x80) goto LAB_9ff140fc;
            local_78 = 0;
            goto LAB_9ff14178;
          }
          uVar11 = 0x20;
          local_78 = 0x20000000;
        }
        FUN_9ff2b0f0(auStack_54,local_68 + 2,0x10);
        FUN_9ff2b0f0(auStack_44,local_68 + 6,uVar11);
        if (*local_68 == 0) {
LAB_9ff140c0:
          if ((uVar2 & 0xf) != 0) {
            uVar2 = (uVar2 & 0xfffffff0) + 0x10;
          }
          iVar5 = FUN_9ff19ac0(0x11,iVar1,iVar1,uVar2,local_78,auStack_44,auStack_54);
          FUN_9ff2af28(auStack_54,0,0x30);
          goto LAB_9ff140fc;
        }
        local_6c = 0;
        iVar6 = FUN_9ff16908(*local_68,&local_6c);
        if (iVar6 == 0) {
          iVar4 = FUN_9ff19ac0(0x11,auStack_54,auStack_54,uVar11 + 0x10,local_6c,0,0);
          if (iVar4 != 0) goto LAB_9ff140fc;
          goto LAB_9ff140c0;
        }
        local_7c = local_7c + 1;
      }
      if (local_7c != 0) goto LAB_9ff14120;
LAB_9ff140fe:
      FUN_9ff2b0f0(piVar10,local_5c,local_60);
      *param_4 = local_60;
      if ((local_90 == 0) && (local_64 == 1)) {
        FUN_9ff18d54();
        iVar1 = 0;
      }
      else {
        iVar1 = 0;
      }
    }
    else {
      if (*(int *)(param_1 + 0xc) == DAT_9ff141d0) {
        iVar1 = *(int *)(*(int *)(param_1 + 0x14) + 8);
        uVar2 = (**(code **)(iVar1 + 0x1c))
                          (iVar1,piVar10,*(undefined4 *)(*(int *)(param_1 + 0x14) + 0xc),0,uVar9);
        if (uVar2 == uVar9) goto LAB_9ff14152;
        FUN_9ff2ae78(DAT_9ff141d4,uVar2);
      }
LAB_9ff14120:
      iVar1 = -1;
    }
    if (local_58 != 0) {
      FUN_9ff139d4(&local_58);
      local_58 = 0;
    }
    if (iVar1 == 0) goto LAB_9ff14180;
  }
  *param_3 = 0;
  *param_4 = 0;
  FUN_9ff2af28(piVar10,0,uVar9);
LAB_9ff14180:
  if (local_24 != *DAT_9ff1419c) {
    FUN_9ff181a4(iVar1);
  }
  return;
}



