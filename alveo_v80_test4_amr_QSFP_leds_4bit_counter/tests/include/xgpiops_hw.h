#pragma once
#include <stdint.h>
#define XGPIOPS_DATA_LSW_OFFSET  0x000U
#define XGPIOPS_DATA_MASK_OFFSET 0x008U
#define XGPIOPS_REG_MASK_OFFSET  0x040U
#define XGPIOPS_DIRM_OFFSET      0x204U
#define XGPIOPS_OUTEN_OFFSET     0x208U
uint32_t XGpioPs_ReadReg(uint32_t base, uint32_t offset);
void XGpioPs_WriteReg(uint32_t base, uint32_t offset, uint32_t data);
