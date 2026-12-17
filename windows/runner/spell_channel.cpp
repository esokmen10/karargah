#include "spell_channel.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <spellcheck.h>
#include <windows.h>
#include <wrl/client.h>

#include <map>
#include <memory>
#include <string>
#include <vector>

using Microsoft::WRL::ComPtr;

namespace {

std::wstring Widen(const std::string& s) {
  if (s.empty()) return std::wstring();
  int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0);
  std::wstring w(n, 0);
  MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), w.data(), n);
  return w;
}

std::string Narrow(const std::wstring& w) {
  if (w.empty()) return std::string();
  int n = WideCharToMultiByte(CP_UTF8, 0, w.data(), static_cast<int>(w.size()), nullptr, 0, nullptr, nullptr);
  std::string s(n, 0);
  WideCharToMultiByte(CP_UTF8, 0, w.data(), static_cast<int>(w.size()), s.data(), n, nullptr, nullptr);
  return s;
}

std::map<std::wstring, ComPtr<ISpellChecker>> g_checkers;

ISpellChecker* CheckerFor(const std::wstring& lang) {
  auto it = g_checkers.find(lang);
  if (it != g_checkers.end()) return it->second.Get();
  ComPtr<ISpellCheckerFactory> factory;
  if (FAILED(CoCreateInstance(__uuidof(SpellCheckerFactory), nullptr, CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(&factory)))) {
    return nullptr;
  }
  BOOL supported = FALSE;
  if (FAILED(factory->IsSupported(lang.c_str(), &supported)) || !supported) return nullptr;
  ComPtr<ISpellChecker> checker;
  if (FAILED(factory->CreateSpellChecker(lang.c_str(), &checker))) return nullptr;
  g_checkers[lang] = checker;
  return checker.Get();
}

std::string ArgString(const flutter::EncodableMap& args, const char* key) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) return std::string();
  if (auto s = std::get_if<std::string>(&it->second)) return *s;
  return std::string();
}

}  // namespace

void RegisterSpellChannel(flutter::BinaryMessenger* messenger) {
  static std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel;
  channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "karargah/yazim", &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler([](const auto& call, auto result) {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (!args) {
      result->Error("arg", "Eksik bilgi");
      return;
    }
    std::wstring lang = Widen(ArgString(*args, "dil"));
    ISpellChecker* checker = CheckerFor(lang);
    if (call.method_name() == "destek") {
      result->Success(flutter::EncodableValue(checker != nullptr));
      return;
    }
    if (!checker) {
      result->Success(flutter::EncodableValue(flutter::EncodableList()));
      return;
    }
    if (call.method_name() == "denetle") {
      std::wstring text = Widen(ArgString(*args, "metin"));
      flutter::EncodableList out;
      ComPtr<IEnumSpellingError> errors;
      if (SUCCEEDED(checker->ComprehensiveCheck(text.c_str(), &errors)) && errors) {
        ComPtr<ISpellingError> error;
        while (errors->Next(&error) == S_OK) {
          ULONG start = 0, length = 0;
          error->get_StartIndex(&start);
          error->get_Length(&length);
          out.push_back(flutter::EncodableValue(static_cast<int32_t>(start)));
          out.push_back(flutter::EncodableValue(static_cast<int32_t>(length)));
          error.Reset();
        }
      }
      result->Success(flutter::EncodableValue(out));
    } else if (call.method_name() == "oner") {
      std::wstring word = Widen(ArgString(*args, "kelime"));
      flutter::EncodableList out;
      ComPtr<IEnumString> suggestions;
      if (SUCCEEDED(checker->Suggest(word.c_str(), &suggestions)) && suggestions) {
        LPOLESTR s = nullptr;
        while (out.size() < 6 && suggestions->Next(1, &s, nullptr) == S_OK) {
          out.push_back(flutter::EncodableValue(Narrow(s)));
          CoTaskMemFree(s);
        }
      }
      result->Success(flutter::EncodableValue(out));
    } else {
      result->NotImplemented();
    }
  });
}
