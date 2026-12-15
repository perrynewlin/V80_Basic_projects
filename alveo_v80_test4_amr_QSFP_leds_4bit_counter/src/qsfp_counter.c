#include "qsfp_counter.h"

#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"
#include "xparameters.h"
#include "xgpiops_hw.h"

/* Versal PMC GPIO bank 1 starts at MIO 26. Avoid the PS GPIO controller. */
#if XPAR_XGPIOPS_1_BASEADDR != 0xF1020000U
#error "Check the PMC GPIO controller in the V80 hardware handoff"
#endif
#define GPIO_BASE    XPAR_XGPIOPS_1_BASEADDR
#define MASK_DATA    (XGPIOPS_DATA_LSW_OFFSET + XGPIOPS_DATA_MASK_OFFSET)
#define DIRECTION    (XGPIOPS_DIRM_OFFSET + XGPIOPS_REG_MASK_OFFSET)
#define OUTPUT_EN    (XGPIOPS_OUTEN_OFFSET + XGPIOPS_REG_MASK_OFFSET)
#define LED_MASK     0x7777U
#define GREEN_ON     0x2222U
#define STEP_MS      20U
#define STEP_TICKS   pdMS_TO_TICKS(STEP_MS)

_Static_assert(STEP_TICKS > 0 && STEP_TICKS * 1000U == STEP_MS * configTICK_RATE_HZ,
               "The FreeRTOS tick rate must represent the LED period exactly");

static void display(uint32_t count)
{
    /* Active high, cages 0 (top) to 3 (bottom). Green steady, yellow off. */
    uint32_t activity = ((count & 1U) << 8)  |  /* MIO 34 */
                        ((count & 2U) << 11) |  /* MIO 38 */
                        ((count & 4U) << 2)  |  /* MIO 30 */
                        ((count & 8U) >> 3);    /* MIO 26 */

    /* A one in the upper half protects the corresponding output bit. */
    XGpioPs_WriteReg(GPIO_BASE, MASK_DATA, (~LED_MASK << 16) | GREEN_ON | activity);
}

void qsfp_counter_run(void)
{
    uint32_t count = 0;
    taskENTER_CRITICAL();
    display(count);  /* Preload the latch before enabling the pins. */
    XGpioPs_WriteReg(GPIO_BASE, DIRECTION, XGpioPs_ReadReg(GPIO_BASE, DIRECTION) | LED_MASK);
    XGpioPs_WriteReg(GPIO_BASE, OUTPUT_EN, XGpioPs_ReadReg(GPIO_BASE, OUTPUT_EN) | LED_MASK);
    TickType_t last = xTaskGetTickCount();
    taskEXIT_CRITICAL();

    for (;;) {
        /* Absolute deadlines avoid accumulating scheduler and GPIO overhead.
         * Skip expired states on a late wake, including across tick rollover. */
        (void)xTaskDelayUntil(&last, STEP_TICKS);
        TickType_t late = xTaskGetTickCount() - last;
        TickType_t missed = late / STEP_TICKS;
        last += missed * STEP_TICKS;
        count = (count + 1U + missed) & 0xFU;
        display(count);
    }
}
