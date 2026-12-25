#!/usr/bin/env bash
# cmx_srccheck.sh - what does mainline U-Boot/Linux support for A31 + AXP221 over I2C?
cd ~/Downloads || exit 1
git clone --depth 1 https://github.com/u-boot/u-boot.git 2>&1 | tail -1
git clone --depth 1 https://github.com/torvalds/linux.git 2>&1 | tail -1

echo "== U-Boot: A31 DRAM and PMIC =="
ls u-boot/arch/arm/mach-sunxi/ | grep -iE 'dram|p2wi|rsb'
grep -n 'para1\|para2\|struct dram_para' -r u-boot/arch/arm/include/asm/arch-sunxi/dram_sun6i.h | head -30
grep -rn 'AXP221' u-boot/drivers/power/axp221.c | grep -iE 'i2c|p2wi|rsb' | head
echo "== U-Boot: A31 boards =="
ls u-boot/configs | grep -iE 'a31|sun6i'

echo "== Linux: A31 tablets and AXP221 on I2C =="
ls linux/arch/arm/boot/dts/allwinner/ | grep sun6i
grep -n 'axp221\|axp22' linux/drivers/mfd/axp20x-i2c.c | head
