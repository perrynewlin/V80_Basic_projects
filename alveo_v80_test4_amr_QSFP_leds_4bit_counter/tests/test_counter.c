#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include "qsfp_counter.h"
#include "task.h"
#include "xgpiops_hw.h"

/* Start just before a tick wrap. Track elapsed time independently of the DUT. */
static const uint32_t origin = UINT32_MAX - 249U;
static const uint32_t step_ms = 20U;
static uint32_t elapsed, writes, critical;
static uint32_t latch = 0x03A59999U;
static uint32_t direction = 0x01028800U, enable = 0x02010088U;

void taskENTER_CRITICAL(void) { assert(!critical && writes == 0); critical = 1; }
void taskEXIT_CRITICAL(void)  { assert(critical && writes == 3); critical = 0; }
TickType_t xTaskGetTickCount(void) { return origin + elapsed; }

int xTaskDelayUntil(TickType_t *last, TickType_t ticks)
{
    assert(!critical && writes >= 3);
    assert(ticks == step_ms);
    uint32_t step = elapsed / step_ms + 1U;
    uint32_t next = step * step_ms;
    *last += ticks;
    assert(*last == origin + next);
    if (step == 33U) {
        assert(writes == 35U); /* Initial latch and two config writes + 32 steps. */
    }
    if (step == 50U) {
        assert(writes == 50U); /* Two expired states were skipped during the stall. */
        puts("PASS: 20 ms steps, 0..15 twice, tick wrap, late wakes and GPIO isolation");
        exit(EXIT_SUCCESS);
    }
    /* 7 ms of jitter, then a longer stall. Both must preserve the schedule. */
    elapsed = next + (step == 33U ? 7U : step == 36U ? 51U : 0U);
    return 1;
}

uint32_t XGpioPs_ReadReg(uint32_t base, uint32_t offset)
{
    assert(critical && base == 0xF1020000U);
    assert(offset == 0x244U || offset == 0x248U);
    return offset == 0x244U ? direction : enable;
}

void XGpioPs_WriteReg(uint32_t base, uint32_t offset, uint32_t data)
{
    assert(base == 0xF1020000U);
    if (writes == 1 || writes == 2) {
        assert(critical && offset == (writes == 1 ? 0x244U : 0x248U));
        uint32_t *reg = writes == 1 ? &direction : &enable;
        assert(data == (*reg | 0x7777U));
        *reg = data;
    } else {
        assert(critical == (writes == 0));
        assert(offset == 8U && (data >> 16) == 0x8888U);
        const uint32_t protected = 0xFFFF0000U | (data >> 16);
        latch = (latch & protected) | (data & ~protected);
        assert((latch & 0xFFFF8888U) == (0x03A59999U & 0xFFFF8888U));
        assert((latch & 0x6666U) == 0x2222U);
        /* Decode physical cages top to bottom, independently of the encoder. */
        const unsigned mio[] = {34, 38, 30, 26};
        unsigned count = 0;
        for (unsigned i = 0; i < 4; ++i)
            count |= ((latch >> (mio[i] - 26)) & 1U) << i;
        assert(count == elapsed / step_ms % 16U);
    }
    writes++;
}

int main(void)
{
    qsfp_counter_run();
    return EXIT_FAILURE;
}
