#ifndef RUNNER_FILE_ICONS_WINDOWS_H_
#define RUNNER_FILE_ICONS_WINDOWS_H_

#include <windows.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <optional>

void RegisterFileIconsWindowsHandler(
    flutter::MethodChannel<flutter::EncodableValue>* channel,
    HWND hwnd);

std::optional<LRESULT> FileIconsWindowsHandleMessage(UINT message,
                                                     LPARAM lparam);

#endif  // RUNNER_FILE_ICONS_WINDOWS_H_
