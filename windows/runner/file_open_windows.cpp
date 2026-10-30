#include "file_open_windows.h"

#include <flutter/encodable_value.h>

#include <windows.h>

#include <shellapi.h>
#include <shlobj.h>

#include <string>
#include <vector>

#include "utils.h"

namespace {

HWND g_owner_hwnd = nullptr;

std::wstring NormalizeExistingFilePath(const std::wstring& path) {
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
  if (GetFileAttributesW(buffer) == INVALID_FILE_ATTRIBUTES) {
    return L"";
  }
  return buffer;
}

std::wstring QuoteWindowsPath(const std::wstring& path) {
  return L"\"" + path + L"\"";
}

bool RevealViaExplorerSelect(const std::wstring& full_path) {
  const std::wstring args = L"/select," + QuoteWindowsPath(full_path);
  const HINSTANCE result = ShellExecuteW(
      nullptr, L"open", L"explorer.exe", args.c_str(), nullptr, SW_SHOW);
  return reinterpret_cast<INT_PTR>(result) > 32;
}

bool RevealFolderInExplorer(const std::wstring& folder_path) {
  const HINSTANCE result = ShellExecuteW(
      nullptr, L"open", folder_path.c_str(), nullptr, nullptr, SW_SHOW);
  return reinterpret_cast<INT_PTR>(result) > 32;
}

HWND OwnerHwnd() {
  if (g_owner_hwnd != nullptr && IsWindow(g_owner_hwnd)) {
    return g_owner_hwnd;
  }
  return nullptr;
}

bool InvokeOpenAsRunDllDirect(const std::wstring& full_path) {
  using OpenAsRunDllFn = void (WINAPI*)(HWND, HINSTANCE, LPCWSTR, int);
  HMODULE shell32 = LoadLibraryW(L"shell32.dll");
  if (shell32 == nullptr) {
    return false;
  }
  auto open_as = reinterpret_cast<OpenAsRunDllFn>(
      GetProcAddress(shell32, "OpenAs_RunDLLW"));
  if (open_as == nullptr) {
    open_as = reinterpret_cast<OpenAsRunDllFn>(
        GetProcAddress(shell32, "OpenAs_RunDLL"));
  }
  if (open_as == nullptr) {
    return false;
  }
  open_as(OwnerHwnd(), nullptr, full_path.c_str(), SW_SHOW);
  return true;
}

bool ShowOpenWithViaRunDll(const std::wstring& full_path) {
  if (InvokeOpenAsRunDllDirect(full_path)) {
    return true;
  }
  const std::wstring params =
      L"shell32.dll,OpenAs_RunDLL " + QuoteWindowsPath(full_path);
  const HINSTANCE run_dll = ShellExecuteW(
      OwnerHwnd(), L"open", L"rundll32.exe", params.c_str(), nullptr, SW_SHOW);
  return reinterpret_cast<INT_PTR>(run_dll) > 32;
}

bool ShowOpenWithSystemPicker(const std::wstring& file_path) {
  const std::wstring full_path = NormalizeExistingFilePath(file_path);
  if (full_path.empty()) {
    return false;
  }

  if (ShowOpenWithViaRunDll(full_path)) {
    return true;
  }

  SHELLEXECUTEINFOW info = {};
  info.cbSize = sizeof(info);
  info.hwnd = OwnerHwnd();
  info.lpVerb = L"openas";
  info.lpFile = full_path.c_str();
  info.nShow = SW_SHOW;
  return ShellExecuteExW(&info) != FALSE;
}

bool OpenFileWithApp(const std::wstring& file_path,
                     const std::wstring& app_path) {
  const HINSTANCE result = ShellExecuteW(
      nullptr, L"open", app_path.c_str(), file_path.c_str(), nullptr,
      SW_SHOWNORMAL);
  return reinterpret_cast<INT_PTR>(result) > 32;
}

const flutter::EncodableMap* ReadArgumentsMap(
    const flutter::MethodCall<flutter::EncodableValue>& call) {
  return std::get_if<flutter::EncodableMap>(call.arguments());
}

std::wstring ReadStringArgument(const flutter::EncodableMap& arguments,
                                const char* key) {
  const auto it = arguments.find(flutter::EncodableValue(key));
  if (it == arguments.end()) {
    return L"";
  }
  const auto* value = std::get_if<std::string>(&it->second);
  if (value == nullptr || value->empty()) {
    return L"";
  }
  return Utf16FromUtf8(*value);
}

bool RevealItemsInExplorer(const std::vector<std::wstring>& item_paths) {
  if (item_paths.empty()) {
    return false;
  }

  std::vector<std::wstring> normalized_paths;
  normalized_paths.reserve(item_paths.size());
  for (const auto& item_path : item_paths) {
    const std::wstring normalized = NormalizeExistingFilePath(item_path);
    if (normalized.empty()) {
      return false;
    }
    normalized_paths.push_back(normalized);
  }

  if (normalized_paths.size() == 1) {
    const DWORD attrs = GetFileAttributesW(normalized_paths.front().c_str());
    if (attrs != INVALID_FILE_ATTRIBUTES &&
        (attrs & FILE_ATTRIBUTE_DIRECTORY) != 0) {
      return RevealFolderInExplorer(normalized_paths.front());
    }
  }

  const auto last_separator =
      normalized_paths.front().find_last_of(L"\\/");
  if (last_separator == std::wstring::npos) {
    return false;
  }
  const std::wstring parent_path =
      normalized_paths.front().substr(0, last_separator);
  if (parent_path.empty()) {
    return false;
  }

  PIDLIST_ABSOLUTE parent_idl = ILCreateFromPathW(parent_path.c_str());
  if (parent_idl == nullptr) {
    if (normalized_paths.size() == 1) {
      return RevealViaExplorerSelect(normalized_paths.front());
    }
    return false;
  }

  std::vector<PIDLIST_ABSOLUTE> item_idls;
  std::vector<PCUITEMID_CHILD> child_idls;
  item_idls.reserve(normalized_paths.size());
  child_idls.reserve(normalized_paths.size());
  for (const auto& item_path : normalized_paths) {
    PIDLIST_ABSOLUTE item_idl = ILCreateFromPathW(item_path.c_str());
    if (item_idl == nullptr) {
      for (const auto& allocated : item_idls) {
        ILFree(allocated);
      }
      ILFree(parent_idl);
      if (normalized_paths.size() == 1) {
        return RevealViaExplorerSelect(normalized_paths.front());
      }
      return false;
    }
    item_idls.push_back(item_idl);
    child_idls.push_back(ILFindLastID(item_idl));
  }

  const HRESULT open_result = SHOpenFolderAndSelectItems(
      parent_idl, static_cast<UINT>(child_idls.size()), child_idls.data(), 0);
  for (const auto& item_idl : item_idls) {
    ILFree(item_idl);
  }
  ILFree(parent_idl);
  if (SUCCEEDED(open_result)) {
    return true;
  }

  if (normalized_paths.size() == 1) {
    return RevealViaExplorerSelect(normalized_paths.front());
  }
  return false;
}

}  // namespace

void RegisterFileOpenWindowsHandler(
    flutter::MethodChannel<flutter::EncodableValue>* channel,
    HWND owner_hwnd) {
  g_owner_hwnd = owner_hwnd;
  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() == "revealItems") {
          const auto* arguments = ReadArgumentsMap(call);
          if (arguments == nullptr) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const auto paths_it =
              arguments->find(flutter::EncodableValue("paths"));
          if (paths_it == arguments->end()) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const auto* paths =
              std::get_if<flutter::EncodableList>(&paths_it->second);
          if (paths == nullptr || paths->empty()) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          std::vector<std::wstring> utf16_paths;
          utf16_paths.reserve(paths->size());
          for (const auto& value : *paths) {
            const auto* path = std::get_if<std::string>(&value);
            if (path == nullptr || path->empty()) {
              result->Success(flutter::EncodableValue(false));
              return;
            }
            const std::wstring utf16_path = Utf16FromUtf8(*path);
            if (utf16_path.empty()) {
              result->Success(flutter::EncodableValue(false));
              return;
            }
            utf16_paths.push_back(utf16_path);
          }
          result->Success(
              flutter::EncodableValue(RevealItemsInExplorer(utf16_paths)));
          return;
        }

        const auto* arguments = ReadArgumentsMap(call);
        if (call.method_name() == "showOpenWithSystemPicker") {
          if (arguments == nullptr) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const std::wstring path = ReadStringArgument(*arguments, "path");
          result->Success(flutter::EncodableValue(
              path.empty() ? false : ShowOpenWithSystemPicker(path)));
          return;
        }

        if (call.method_name() == "openFileWithApp") {
          if (arguments == nullptr) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const std::wstring path = ReadStringArgument(*arguments, "path");
          const std::wstring app_path =
              ReadStringArgument(*arguments, "appPath");
          if (path.empty() || app_path.empty()) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          result->Success(
              flutter::EncodableValue(OpenFileWithApp(path, app_path)));
          return;
        }

        result->NotImplemented();
      });
}
