#include "flutter_window.h"

#include <shlobj.h>
#include <windows.h>

#include <optional>
#include <vector>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

namespace {

bool RevealItemsInExplorer(const std::vector<std::wstring>& item_paths) {
  if (item_paths.empty()) {
    return false;
  }

  const auto last_separator = item_paths.front().find_last_of(L"\\/");
  if (last_separator == std::wstring::npos) {
    return false;
  }
  const std::wstring parent_path = item_paths.front().substr(0, last_separator);
  if (parent_path.empty()) {
    return false;
  }

  PIDLIST_ABSOLUTE parent_idl = ILCreateFromPathW(parent_path.c_str());
  if (parent_idl == nullptr) {
    return false;
  }

  std::vector<PIDLIST_ABSOLUTE> item_idls;
  std::vector<PCUITEMID_CHILD> child_idls;
  item_idls.reserve(item_paths.size());
  child_idls.reserve(item_paths.size());

  for (const auto& item_path : item_paths) {
    PIDLIST_ABSOLUTE item_idl = ILCreateFromPathW(item_path.c_str());
    if (item_idl == nullptr) {
      for (const auto& allocated_idl : item_idls) {
        ILFree(allocated_idl);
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

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  RegisterFileOpenChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::RegisterFileOpenChannel() {
  file_open_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "fenn_files/file_open",
          &flutter::StandardMethodCodec::GetInstance());

  file_open_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != "revealItems") {
          result->NotImplemented();
          return;
        }

        const auto* arguments =
            std::get_if<flutter::EncodableMap>(call.arguments());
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
      });
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
