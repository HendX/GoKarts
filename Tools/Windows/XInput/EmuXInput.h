#pragma once
#include <windows.h>
#include <Xinput.h>

typedef struct {
    unsigned short buttons;
    short x, y;
    unsigned char brake, throttle;
} EmuPadSample;

static inline int emuReadPad(unsigned int index, EmuPadSample *out) {
    XINPUT_STATE state = {0};
    if (XInputGetState(index, &state) != ERROR_SUCCESS) return 0;
    out->buttons = state.Gamepad.wButtons;
    out->x = state.Gamepad.sThumbLX;
    out->y = state.Gamepad.sThumbLY;
    out->brake = state.Gamepad.bLeftTrigger;
    out->throttle = state.Gamepad.bRightTrigger;
    return 1;
}
