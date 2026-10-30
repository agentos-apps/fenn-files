#include "file_open_windows.h"

#include <flutter/encodable_value.h>

#include <windows.h>

#include <shellapi.h>
#include <shlobj.h>

#include <string>
#include <vector>

#include "utils.h"

namespace {

bool ShowOpenWithSystemPicker(const std::wstring& file_path) {
  if (file_path.empty() ||
      GetFileAttributesW(file_path.c_str()) == INVALID_FILE_ATTRIBUTES) {
    return false;
  }
  SHELLEXECUTEINFOW info = {};
  info.cbSize = sizeof(info);
  info.hwnd = GetForegroundWindow();
  info.lpVerb = L"openas";
  info.lpFile = file_path.c_str();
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
  const auto last_separator = item_paths.front().find_last_of(L"\\/");
  if (last_separator == std::wstring::npos) {
    return false;
  }
  const std::wstring parent_path =
      item_paths.front().substr(0, last_separator);
  PIDLIST_ABSOLUTE parent_idl = ILCreateFromPathW(parent_path.c_str());
  if (parent_idl == nullptr) {
    return false;
  }
  std::vector<PIDLIST_ABSOLUTE> item_idls;
  std::vector<PCUITEMID_CHILD> child_idls;
  for (const auto& item_path : item_paths) {
    PIDLIST_ABSOLUTE item_idl = ILCreateFromPathW(item_path.c_str());
    if (item_idl == nullptr) {
      for (const auto& allocated : item_idls) {
        ILFree(allocated);
      }
      ILFree(parent_idl);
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
  return SUCCEEDED(open_result);
}

}  // namespace

void RegisterFileOpenWindowsHandler(
    flutter::MethodChannel<flutter::EncodableValue>* channel) {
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
