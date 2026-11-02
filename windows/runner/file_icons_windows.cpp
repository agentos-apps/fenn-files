#include "file_icons_windows.h"

#include <flutter/encodable_value.h>

#include <gdiplus.h>
#include <objbase.h>
#include <shellapi.h>

#include <memory>
#include <optional>
#include <string>
#include <thread>
#include <vector>

#include "utils.h"

namespace {

ULONG_PTR g_gdiplus_token = 0;

int GetPngEncoderClsid(CLSID* clsid) {
  UINT num = 0;
  UINT size = 0;
  Gdiplus::GetImageEncodersSize(&num, &size);
  if (size == 0) {
    return -1;
  }
  std::vector<BYTE> buffer(size);
  auto* codecs = reinterpret_cast<Gdiplus::ImageCodecInfo*>(buffer.data());
  Gdiplus::GetImageEncoders(num, size, codecs);
  for (UINT i = 0; i < num; ++i) {
    if (wcscmp(codecs[i].MimeType, L"image/png") == 0) {
      *clsid = codecs[i].Clsid;
      return static_cast<int>(i);
    }
  }
  return -1;
}

std::vector<uint8_t> PngBytesFromHicon(HICON icon, int size) {
  std::vector<uint8_t> output;
  if (icon == nullptr || size <= 0) {
    return output;
  }

  std::unique_ptr<Gdiplus::Bitmap> bitmap(
      new Gdiplus::Bitmap(size, size, PixelFormat32bppARGB));
  if (!bitmap) {
    return output;
  }

  Gdiplus::Graphics graphics(bitmap.get());
  graphics.SetCompositingMode(Gdiplus::CompositingModeSourceOver);
  graphics.SetPixelOffsetMode(Gdiplus::PixelOffsetModeHighQuality);
  graphics.Clear(Gdiplus::Color(0, 0, 0, 0));

  HDC hdc = graphics.GetHDC();
  DrawIconEx(hdc, 0, 0, icon, size, size, 0, nullptr, DI_NORMAL);
  graphics.ReleaseHDC(hdc);

  IStream* stream = nullptr;
  if (CreateStreamOnHGlobal(nullptr, TRUE, &stream) != S_OK ||
      stream == nullptr) {
    return output;
  }

  CLSID png_clsid{};
  if (GetPngEncoderClsid(&png_clsid) < 0) {
    stream->Release();
    return output;
  }

  if (bitmap->Save(stream, &png_clsid, nullptr) != Gdiplus::Ok) {
    stream->Release();
    return output;
  }

  HGLOBAL memory = nullptr;
  if (GetHGlobalFromStream(stream, &memory) != S_OK || memory == nullptr) {
    stream->Release();
    return output;
  }
  const SIZE_T memory_size = GlobalSize(memory);
  const void* locked = GlobalLock(memory);
  if (locked == nullptr || memory_size == 0) {
    stream->Release();
    return output;
  }
  output.assign(static_cast<const uint8_t*>(locked),
                static_cast<const uint8_t*>(locked) + memory_size);
  GlobalUnlock(memory);
  stream->Release();
  return output;
}

std::wstring NormalizePath(const std::wstring& path) {
  if (path.empty()) {
    return L"";
  }
  std::wstring normalized = path;
  for (wchar_t& ch : normalized) {
    if (ch == L'/') {
      ch = L'\\';
    }
  }
  wchar_t buffer[MAX_PATH];
  const DWORD length =
      GetFullPathNameW(normalized.c_str(), MAX_PATH, buffer, nullptr);
  if (length == 0 || length >= MAX_PATH) {
    return L"";
  }
  return buffer;
}

bool ShGetFileInfoWithPathOrAttrs(const std::wstring& path,
                                  UINT base_flags,
                                  SHFILEINFOW* info) {
  if (SHGetFileInfoW(path.c_str(), 0, info, sizeof(*info), base_flags)) {
    return true;
  }
  const DWORD attrs = GetFileAttributesW(path.c_str());
  if (attrs == INVALID_FILE_ATTRIBUTES) {
    return false;
  }
  const DWORD use_attrs = (attrs & FILE_ATTRIBUTE_DIRECTORY) != 0
                              ? FILE_ATTRIBUTE_DIRECTORY
                              : FILE_ATTRIBUTE_NORMAL;
  return SHGetFileInfoW(path.c_str(), use_attrs, info, sizeof(*info),
                      base_flags | SHGFI_USEFILEATTRIBUTES) != 0;
}

HICON IconForPathWithFlags(const std::wstring& path, UINT extra_flags) {
  SHFILEINFOW info = {};
  const UINT flags = SHGFI_ICON | extra_flags;
  if (!ShGetFileInfoWithPathOrAttrs(path, flags, &info)) {
    return nullptr;
  }
  return info.hIcon;
}

HICON IconForPath(const std::wstring& path, int icon_size) {
  const std::wstring normalized = NormalizePath(path);
  if (normalized.empty()) {
    return nullptr;
  }

  const UINT size_flag =
      icon_size >= 24 ? SHGFI_LARGEICON : SHGFI_SMALLICON;
  HICON icon = IconForPathWithFlags(normalized, size_flag);
  if (icon != nullptr) {
    return icon;
  }
  icon = IconForPathWithFlags(normalized, size_flag == SHGFI_LARGEICON
                                              ? SHGFI_SMALLICON
                                              : SHGFI_LARGEICON);
  if (icon != nullptr) {
    return icon;
  }
  return IconForPathWithFlags(normalized, 0);
}

std::vector<uint8_t> PngIconForPath(const std::wstring& path, int size) {
  const HICON icon = IconForPath(path, size);
  if (icon == nullptr) {
    return {};
  }
  const std::vector<uint8_t> png = PngBytesFromHicon(icon, size);
  DestroyIcon(icon);
  return png;
}

const flutter::EncodableMap* ReadArgumentsMap(
    const flutter::MethodCall<flutter::EncodableValue>& call) {
  return std::get_if<flutter::EncodableMap>(call.arguments());
}

constexpr UINT kFileIconsCompleteMessage = WM_APP + 0x4F65;

struct FileIconsAsyncCompletion {
  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result;
  flutter::EncodableMap payload;
};

HWND g_file_icons_hwnd = nullptr;

flutter::EncodableMap BuildFileIconsPayload(
    const flutter::EncodableList& paths,
    int icon_size) {
  flutter::EncodableMap payload;
  for (const auto& value : paths) {
    const auto* path = std::get_if<std::string>(&value);
    if (path == nullptr || path->empty()) {
      continue;
    }
    const std::wstring utf16_path = Utf16FromUtf8(*path);
    if (utf16_path.empty()) {
      continue;
    }
    const std::vector<uint8_t> png = PngIconForPath(utf16_path, icon_size);
    if (png.empty()) {
      continue;
    }
    payload[flutter::EncodableValue(*path)] = flutter::EncodableValue(png);
  }
  return payload;
}

std::optional<LRESULT> FileIconsWindowsHandleMessageInternal(UINT message,
                                                             LPARAM lparam) {
  if (message != kFileIconsCompleteMessage) {
    return std::nullopt;
  }
  auto* completion = reinterpret_cast<FileIconsAsyncCompletion*>(lparam);
  if (completion != nullptr && completion->result) {
    completion->result->Success(flutter::EncodableValue(completion->payload));
  }
  delete completion;
  return 0;
}

void RegisterFileIconsWindowsHandlerInternal(
    flutter::MethodChannel<flutter::EncodableValue>* channel,
    HWND hwnd) {
  g_file_icons_hwnd = hwnd;
  static bool com_initialized = false;
  if (!com_initialized) {
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    com_initialized = true;
  }
  if (g_gdiplus_token == 0) {
    Gdiplus::GdiplusStartupInput input;
    Gdiplus::GdiplusStartup(&g_gdiplus_token, &input, nullptr);
  }

  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != "getFileIcons") {
          result->NotImplemented();
          return;
        }

        const auto* arguments = ReadArgumentsMap(call);
        if (arguments == nullptr) {
          result->Success(flutter::EncodableValue(flutter::EncodableMap{}));
          return;
        }

        const auto paths_it =
            arguments->find(flutter::EncodableValue("paths"));
        if (paths_it == arguments->end()) {
          result->Success(flutter::EncodableValue(flutter::EncodableMap{}));
          return;
        }

        const auto* paths =
            std::get_if<flutter::EncodableList>(&paths_it->second);
        if (paths == nullptr || paths->empty()) {
          result->Success(flutter::EncodableValue(flutter::EncodableMap{}));
          return;
        }

        int icon_size = 16;
        const auto size_it = arguments->find(flutter::EncodableValue("size"));
        if (size_it != arguments->end()) {
          if (const auto* size_int32 = std::get_if<int32_t>(&size_it->second)) {
            icon_size = static_cast<int>(*size_int32);
          } else if (const auto* size_int64 =
                         std::get_if<int64_t>(&size_it->second)) {
            icon_size = static_cast<int>(*size_int64);
          } else if (const auto* size_double =
                         std::get_if<double>(&size_it->second)) {
            icon_size = static_cast<int>(*size_double);
          }
        }
        if (icon_size < 12) {
          icon_size = 12;
        } else if (icon_size > 128) {
          icon_size = 128;
        }

        auto completion = std::make_unique<FileIconsAsyncCompletion>();
        completion->result = std::move(result);
        const flutter::EncodableList paths_copy = *paths;
        const int icon_size_copy = icon_size;
        const HWND target_hwnd = g_file_icons_hwnd;
        FileIconsAsyncCompletion* raw_completion = completion.release();
        std::thread([paths_copy, icon_size_copy, target_hwnd, raw_completion]() {
          CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
          raw_completion->payload =
              BuildFileIconsPayload(paths_copy, icon_size_copy);
          CoUninitialize();
          if (target_hwnd != nullptr && IsWindow(target_hwnd)) {
            PostMessageW(target_hwnd, kFileIconsCompleteMessage, 0,
                         reinterpret_cast<LPARAM>(raw_completion));
          } else {
            delete raw_completion;
          }
        }).detach();
      });
}

}  // namespace

std::optional<LRESULT> FileIconsWindowsHandleMessage(UINT message,
                                                     LPARAM lparam) {
  return FileIconsWindowsHandleMessageInternal(message, lparam);
}

void RegisterFileIconsWindowsHandler(
    flutter::MethodChannel<flutter::EncodableValue>* channel,
    HWND hwnd) {
  RegisterFileIconsWindowsHandlerInternal(channel, hwnd);
}
