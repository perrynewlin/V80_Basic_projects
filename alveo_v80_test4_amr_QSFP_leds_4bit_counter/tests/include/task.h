#pragma once
#include "FreeRTOS.h"
void taskENTER_CRITICAL(void);
void taskEXIT_CRITICAL(void);
TickType_t xTaskGetTickCount(void);
int xTaskDelayUntil(TickType_t *last, TickType_t ticks);
