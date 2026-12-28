#include "../src/browser.h"
#undef NDEBUG
#include <cassert>
#include <cstdio>
#include <shellapi.h>
#include <shlwapi.h>

// Remap registry roots in this process only, including both WOW64 views.
static void registrationChecks(const wchar_t* self) {
  auto key = L"Software\\BywayTest-" + std::to_wstring(GetCurrentProcessId());
  HKEY root;
  DWORD disposition;
  assert(!RegCreateKeyExW(HKEY_CURRENT_USER,key.c_str(),0,nullptr,REG_OPTION_VOLATILE,
              KEY_ALL_ACCESS,nullptr,&root,&disposition));
  assert(disposition == REG_CREATED_NEW_KEY);
  auto redirect = [&](HKEY hive, const wchar_t* name) {
    HKEY subkey;
    assert(!RegCreateKeyExW(root,name,0,nullptr,REG_OPTION_VOLATILE,
                KEY_ALL_ACCESS,nullptr,&subkey,nullptr));
    assert(!RegOverridePredefKey(hive,subkey));
    return subkey;
  };
  auto user = redirect(HKEY_CURRENT_USER,L"User");
  auto machine = redirect(HKEY_LOCAL_MACHINE,L"Machine");
  auto classes = redirect(HKEY_CLASSES_ROOT,L"Classes");
  auto write = [](HKEY hive, const wstring& path, const wchar_t* name, const wstring& value) {
    HKEY subkey;
    assert(!RegCreateKeyExW(hive,path.c_str(),0,nullptr,REG_OPTION_VOLATILE,
                KEY_ALL_ACCESS,nullptr,&subkey,nullptr));
    assert(!RegSetValueExW(subkey,name,0,REG_SZ,reinterpret_cast<const BYTE*>(value.c_str()),
               (value.size()+1)*sizeof(wchar_t)));
    RegCloseKey(subkey);
  };
  wstring client = L"Software\\Clients\\StartMenuInternet\\Test";
  auto open = client + L"\\shell\\open\\command";
  auto associations = client + L"\\Capabilities\\URLAssociations";
  write(user,client,nullptr,L"  @indirect");
  write(user,open,nullptr,L"  \"%SystemRoot%\\System32\\notepad.EXE\"  ");
  auto list = browsers(L"https");
  assert(list.size()==1 && list.front().name != L"Test" && !list.front().name.empty());
  write(user,client,nullptr,L"Byway");
  list = browsers(L"https");
  assert(list.size()==1 && list.front().name == L"Byway");
  write(user,associations,L"http",L"Test.URL");
  assert(browsers(L"https").empty());
  write(classes,L"Test.URL\\shell\\open\\command",nullptr,L"%SystemRoot%\\System32\\notepad.exe --url %1");
  list = browsers(L"http");
  assert(list.size()==1 && list.front().arguments == std::vector<wstring>({L"--url",L"%1"}));
  write(user,associations,L"https",L"Other.URL");
  write(classes,L"Other.URL\\shell\\open\\command",nullptr,L"\"" + wstring(self) + L"\" --other %1");
  list = browsers(L"https");
  assert(list.size()==1 && list.front().arguments.empty());
  assert(!_wcsicmp(PathFindFileNameW(list.front().exe.c_str()), L"notepad.exe"));
  write(user,associations,L"https",L"Byway.URL");
  assert(browsers(L"https").empty());
  write(user,open,nullptr,L"C:relative.exe");
  assert(browsers(L"http").empty());
  write(user,client,nullptr,L"Other");
  write(user,open,nullptr,self);
  assert(browsers(L"http").empty());
  write(machine,open,nullptr,L"%SystemRoot%\\System32\\notepad.exe --machine");
  list = browsers(L"http");
  assert(list.size()==1 && list.front().arguments == std::vector<wstring>{L"--machine"});
  write(user,open,nullptr,L"%SystemRoot%\\System32\\notepad.exe --user");
  list = browsers(L"http");
  assert(list.size()==1 && list.front().arguments == std::vector<wstring>({L"--url",L"%1"}));
  for (auto hive : {HKEY_CURRENT_USER,HKEY_LOCAL_MACHINE,HKEY_CLASSES_ROOT})
    assert(!RegOverridePredefKey(hive,nullptr));
  for (auto subkey : {user,machine,classes}) RegCloseKey(subkey);
  RegCloseKey(root);
  assert(!RegDeleteTreeW(HKEY_CURRENT_USER,key.c_str()));
}

int wmain(int argc, wchar_t** argv) {
  constexpr auto sample = L"https://example.org/路径?a=1&b=%2F#demo";
  if (argc > 1) {
    assert(argc == 4 && wstring(argv[1]) == L"--test" && wstring(argv[3]) == sample);
    HANDLE event = OpenEventW(EVENT_MODIFY_STATE,FALSE,argv[2]);
    assert(event && SetEvent(event));
    CloseHandle(event);
    return 0;
  }
  // Launch this test binary as a browser to check the real Windows argv round trip.
  wstring eventName = L"Local\\BywayTest" + std::to_wstring(GetCurrentProcessId());
  HANDLE event = CreateEventW(nullptr,TRUE,FALSE,eventName.c_str());
  wchar_t path[32768];
  GetModuleFileNameW(nullptr,path,32768);
  registrationChecks(path);
  Browser probe{L"Probe", path, {L"--test", eventName, L"%1"}};
  assert(event && probe.launch(sample)==LaunchResult::Started && WaitForSingleObject(event,5000)==WAIT_OBJECT_0);
  CloseHandle(event);
  Browser missing{L"Missing", L"C:\\Byway Tests\\missing?.exe", {L"--url",L"%1"}};
  wstring longLink = L"https://example.org/";
  longLink.append(32766 - missing.command(longLink).size(), L'a');
  assert(missing.command(longLink).size() == 32766);
  assert(missing.launch(longLink) == LaunchResult::Failed);
  assert(missing.launch(longLink + L"a") == LaunchResult::TooLong);
  for (auto invalid : {L"", L"example.org", L"http://", L"file:///C:/test", L"mailto:test",
            L"https://exa mple.com/", L"https://.", L"http://a..b/",
            L"https://a/\n", L"https://a/\"", L"https://a/\t"})
    assert(schemeOf(invalid).empty());
  assert(split(L" \t\"C:\\Example Browser.EXE\" --test  ") ==
     std::vector<wstring>({L"C:\\Example Browser.EXE", L"--test"}));
  assert(split(L" \t ").empty());
  Browser browser{L"Example", L"C:\\Example Browser.exe", {L"-osint", L"-url", L"%1", L"%L"}};
  for (wstring link : std::vector<wstring>{L"https://例子.测试/路径?a=%2F&b=1#片段", L"http://example.org/a b",
                      L"HTTPS://example.com/" + wstring(8000, L'a')}) {
    assert(!schemeOf(link).empty());
    assert(split(browser.command(link)) == std::vector<wstring>({browser.exe,L"-osint",L"-url",link}));
    auto plain = browser;
    plain.arguments.clear();
    assert(split(plain.command(link)) == std::vector<wstring>({plain.exe, link}));
  }
  for (auto scheme : {L"http", L"https"}) {
    auto list = browsers(scheme);
    assert(!list.empty());
    for (auto& item : list) {
      wprintf(L"%ls: %ls\n", scheme, item.name.c_str());
      for (auto& other : list) assert(&other == &item || _wcsicmp(item.exe.c_str(), other.exe.c_str()));
    }
  }
  puts("Browser checks passed");
  return 0;
}

// GUI-subsystem probe (-mwindows) reuses this source; console tests still enter through wmain.
int WINAPI wWinMain(HINSTANCE, HINSTANCE, LPWSTR, int) {
  int argc = 0;
  auto argv = CommandLineToArgvW(GetCommandLineW(), &argc);
  if (!argv) return 1;
  int code = wmain(argc, argv);
  LocalFree(argv);
  return code;
}
