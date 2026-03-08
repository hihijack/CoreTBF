// by shanggjm@jzyx.com
// win32检查指定字符是否按下
// 使用WIN32API asyncKeyState 进行操作

const aks = require("../../tools/asynckeystate.node");

/**@typedef {string} KEYNAME*/
/**@typedef {number} KEYCODE*/

/**
 * 键码表，参见 https://learn.microsoft.com/en-us/windows/win32/inputdev/virtual-key-codes
 */
exports.VK = {
    CONTROL: 0x11,
    SHIFT: 0x10,
    BACK: 0x08,
    TAB: 0x09,
    ALT: 0x12,

    SPACE: 0x20,
    LEFT: 0x25,
    UP: 0x26,
    RIGHT: 0x27,
    DOWN: 0x28,

    NUM0: 0x30,
    NUM1: 0x31,
    NUM2: 0x32,
    NUM3: 0x33,
    NUM4: 0x34,
    NUM5: 0x35,
    NUM6: 0x36,
    NUM7: 0x37,
    NUM8: 0x38,
    NUM9: 0x39,

    A: 0x41,
    B: 0x42,
    C: 0x43,
    D: 0x44,
    E: 0x45,
    F: 0x46,
    G: 0x47,
    H: 0x48,
    I: 0x49,
    J: 0x4A,
    K: 0x4B,
    L: 0x4C,
    M: 0x4D,
    N: 0x4E,
    O: 0x4F,
    P: 0x50,
    Q: 0x51,
    R: 0x52,
    S: 0x53,
    T: 0x54,
    U: 0x55,
    V: 0x56,
    W: 0x57,
    X: 0x58,
    Y: 0x59,
    Z: 0x5A,

    NUMPAD0: 0x60,
    NUMPAD1: 0x61,
    NUMPAD2: 0x62,
    NUMPAD3: 0x63,
    NUMPAD4: 0x64,
    NUMPAD5: 0x65,
    NUMPAD6: 0x66,
    NUMPAD7: 0x67,
    NUMPAD8: 0x68,
    NUMPAD9: 0x69,
    MULTIPLY: 0x6A,
    ADD: 0x6B,
    SEPARATOR: 0x6C,
    SUBTRACT: 0x6D,
    DECIMAL: 0x6E,
    DIVIDE: 0x6F,

    F1: 0x70,
    F2: 0x71,
    F3: 0x72,
    F4: 0x73,
    F5: 0x74,
    F6: 0x75,
    F7: 0x76,
    F8: 0x77,
    F9: 0x78,
    F10: 0x79,
    F11: 0x7A,
    F12: 0x7B,

    SHIFT_L: 0xA0,
    SHIFT_R: 0xA1,
    CONTROL_L: 0xA2,
    CONTROL_R: 0xA3,
    ALT_L: 0xA4,
    ALT_R: 0xA5
}

/**
 * 检查指定键码是否按下
 * @param {KEYCODE} keyCode 
 * @returns {boolean}
 */
exports.isDown = function (keyCode) {
    return aks.getAsyncKeyState(keyCode);
};
