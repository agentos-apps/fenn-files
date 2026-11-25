#ifndef RUNNER_FILE_OPEN_WINDOWS_H_
#define RUNNER_FILE_OPEN_WINDOWS_H_

#include <windows.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

void RegisterFileOpenWindowsHandler(
    flutter::MethodChannel<flutter::EncodableValue>* channel,
    HWND owner_hwnd);

#endif  // RUNNER_FILE_OPEN_WINDOWS_H_
