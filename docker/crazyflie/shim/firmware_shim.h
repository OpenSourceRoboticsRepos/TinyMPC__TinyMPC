/* The few names that the figure-eight controller takes from the Crazyflie firmware, without FreeRTOS. */
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include "stabilizer_types.h"
#define vTaskDelay(t) ((void)(t))
#define M2T(ms) (ms)
#define DEBUG_PRINT(...) ((void)0)
#define LOG_GROUP_START(name)
#define LOG_GROUP_STOP(name)
#define LOG_ADD(type, name, address)
uint64_t usecTimestamp(void);
