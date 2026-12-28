#pragma once
#include <windows.h>
#include <string>
#include <vector>

using std::wstring;
enum class LaunchResult { Started, TooLong, Failed };

struct Browser {
  wstring name, exe;
  std::vector<wstring> arguments;
  wstring command(const wstring& link) const;
  LaunchResult launch(const wstring& link) const;
};

wstring schemeOf(const wstring& url);
std::vector<wstring> split(const wstring& command);
std::vector<Browser> browsers(const wstring& scheme);
bool isDefault(const wchar_t* scheme);
DWORD setting(const wchar_t* name, DWORD fallback = 0);
void saveSetting(const wchar_t* name, DWORD value);
