// ===== FUN_9ff09b0c @ 9ff09b0c =====

void FUN_9ff09b0c(char param_1)

{
  int iVar1;
  undefined1 local_2d;
  byte local_2c [11];
  undefined1 auStack_21 [9];
  undefined4 local_18;
  
  local_18 = *DAT_9ff09bd8;
  if (param_1 == '\x01') {
    FUN_9ff0ec24();
    FUN_9ff09aa4(0,1,auStack_21);
    local_2c[1] = 0x12;
    FUN_9ff2b0f0(local_2c + 2,DAT_9ff09bdc,9);
    FUN_9ff092fc(0,0x78,local_2c + 1,10);
    iVar1 = 0x61;
    do {
      local_2d = (undefined1)iVar1;
      FUN_9ff091dc(0,0x79,&local_2d,1,local_2c,1,1);
      if ((0x5f < (local_2c[0] & 0xe0)) && ((local_2c[0] & 2) != 0)) {
        local_2c[0] = local_2c[0] & 0xfd;
        FUN_9ff0979c(0,iVar1,local_2c[0],0);
      }
      iVar1 = iVar1 + 1;
    } while (iVar1 != 0x71);
  }
  else {
    FUN_9ff09aa4(0,1,auStack_21);
    local_2c[1] = 0x12;
    FUN_9ff2b0f0(local_2c + 2,DAT_9ff09bdc,9);
    FUN_9ff092fc(0,0x78,local_2c + 1,10);
  }
  FUN_9ff0979c(0,0x1b,param_1,0);
  FUN_9ff182ec();
  do {
                    /* WARNING: Do nothing block with infinite loop */
  } while( true );
}



// ===== FUN_9ff091dc @ 9ff091dc =====

undefined4
FUN_9ff091dc(uint param_1,uint param_2,int param_3,uint param_4,int param_5,uint param_6,int param_7
            )

{
  int iVar1;
  undefined4 uVar2;
  uint *puVar3;
  uint uVar4;
  int iVar5;
  uint uVar6;
  int iVar7;
  bool bVar8;
  
  iVar1 = FUN_9ff091bc();
  if ((iVar1 == 0) || ((7 >> (param_1 & 0xff) & 1U) == 0)) {
    uVar2 = 0xffffffff;
  }
  else if (param_6 == 0) {
    uVar2 = 0;
  }
  else {
    while (*(int *)(iVar1 + 0xc) != 0) {
      FUN_9ff18768();
    }
    *(undefined4 *)(iVar1 + 0xc) = 1;
    iVar7 = param_1 * 0x100000;
    puVar3 = (uint *)(DAT_9ff092ec + iVar7);
    *(undefined4 *)(iVar7 + DAT_9ff092ec) = 0x8200000;
    if (param_4 != 0) {
      FUN_9ff182ec();
      *(uint *)(iVar7 + DAT_9ff092f0) = param_2 & 0xfe | 0x100;
      iVar5 = 0;
      while (bVar8 = param_4 != 0, param_4 = param_4 - 1, bVar8) {
        uVar6 = 1 - param_4;
        if (1 < param_4) {
          uVar6 = 0;
        }
        uVar4 = (uint)*(byte *)(iVar5 + param_3);
        if (param_7 == 1) {
          uVar6 = uVar6 & 1;
        }
        else {
          uVar6 = 0;
        }
        if (uVar6 != 0) {
          uVar4 = uVar4 | 0x200;
        }
        iVar5 = iVar5 + 1;
        *(uint *)(iVar7 + 0x33200000) = uVar4;
      }
      FUN_9ff1829c();
    }
    FUN_9ff182ec();
    iVar5 = DAT_9ff092f0;
    *(uint *)(iVar7 + DAT_9ff092f0) = param_2 & 0xff | 0x101;
    *(uint *)(iVar7 + iVar5) = param_6 & 0xff | 0x600;
    FUN_9ff1829c();
    iVar5 = 0;
    while (param_6 = param_6 - 1, param_6 != 0xffffffff) {
      while ((*(uint *)(iVar7 + DAT_9ff092f8) & 0x100) != 0) {
        if ((*puVar3 & 0x200000) != 0) {
          *(uint *)(iVar7 + DAT_9ff092f4) = *(uint *)(iVar7 + DAT_9ff092f4) | 0x200;
          *puVar3 = 0x200000;
          uVar2 = 0xffffffff;
          goto LAB_9ff092d8;
        }
      }
      *(char *)(iVar5 + param_5) = (char)*(uint *)(iVar7 + DAT_9ff092f8);
      iVar5 = iVar5 + 1;
    }
    uVar2 = 0;
LAB_9ff092d8:
    *(undefined4 *)(iVar1 + 0xc) = 0;
  }
  return uVar2;
}



