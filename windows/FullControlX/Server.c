/**
 * @file
 * @brief Runs FullControlX-web.exe in a job object, without a console.
 */

#include "Server.h"
#include "Password.h"
#include <shellapi.h>
#include <strsafe.h>
#include <wchar.h>

/** @brief The port of the server, as text for the command line and the URL. */
#define SERVER_PORT L"4043"

/** @brief The password of the URL. */
static WCHAR _ServerPassword[PASSWORD_SIZE];
/** @brief The job with the server in it: closing it stops the server. */
static HANDLE _ServerJob = NULL;
/** @brief The server process. */
static HANDLE _ServerProcess = NULL;
/** @brief The wait for the server to exit. */
static HANDLE _ServerWait = NULL;
/** @brief The window to tell when the server exits. */
static HWND _ServerWindow = NULL;
/** @brief The message to post to `_ServerWindow`. */
static UINT _ServerExitedMsg = 0;

void ServerSetPassword(const WCHAR *password) {
  StringCchCopyW(_ServerPassword, ARRAYSIZE(_ServerPassword), password);
}

/**
 * @brief Tell the window that the server exited. Runs on a system thread.
 *
 * @param context Unused.
 * @param timedOut Unused: the wait has no timeout.
 */
static VOID CALLBACK _ServerOnExit(PVOID context, BOOLEAN timedOut) {
  (void)context;
  (void)timedOut;
  PostMessageW(_ServerWindow, _ServerExitedMsg, 0, 0);
}

/**
 * @brief Create a job that ends its processes when its handle is closed.
 *
 * @return The job, or NULL on failure.
 */
static HANDLE _ServerCreateJob(void) {
  HANDLE job = CreateJobObjectW(NULL, NULL);
  if (job == NULL) {
    return NULL;
  }
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION info = {0};
  info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  if (!SetInformationJobObject(job, JobObjectExtendedLimitInformation, &info,
                               sizeof(info))) {
    CloseHandle(job);
    return NULL;
  }
  return job;
}

/**
 * @brief Get the path of FullControlX-web.exe, next to this program.
 *
 * @param[out] path Receives the path.
 * @param size The size of `path`, in characters.
 * @return TRUE on success.
 */
static BOOL _ServerExePath(WCHAR *path, DWORD size) {
  DWORD len = GetModuleFileNameW(NULL, path, size);
  if (len == 0 || len == size) {
    return FALSE;
  }
  WCHAR *name = wcsrchr(path, L'\\');
  if (name == NULL) {
    return FALSE;
  }
  name[1] = 0;
  return SUCCEEDED(StringCchCatW(path, size, L"FullControlX-web.exe"));
}

BOOL ServerStart(HWND hWnd, UINT exitedMsg) {
  _ServerWindow = hWnd;
  _ServerExitedMsg = exitedMsg;

  WCHAR exe[1024];
  WCHAR commandLine[1536];
  // Flags, not FCX_* variables, so a stray environment cannot override them.
  if (!_ServerExePath(exe, ARRAYSIZE(exe)) ||
      FAILED(StringCchPrintfW(
          commandLine, ARRAYSIZE(commandLine),
          L"\"%s\" --host 0.0.0.0 --port " SERVER_PORT L" --password %s", exe,
          _ServerPassword))) {
    return FALSE;
  }

  _ServerJob = _ServerCreateJob();
  if (_ServerJob == NULL) {
    return FALSE;
  }

  STARTUPINFOW startup = {0};
  startup.cb = sizeof(startup);
  PROCESS_INFORMATION process;
  // Suspended, so that it is in the job before it runs.
  if (!CreateProcessW(exe, commandLine, NULL, NULL, FALSE,
                      CREATE_NO_WINDOW | CREATE_SUSPENDED, NULL, NULL, &startup,
                      &process)) {
    ServerStop();
    return FALSE;
  }
  _ServerProcess = process.hProcess;
  BOOL ok =
      AssignProcessToJobObject(_ServerJob, process.hProcess) &&
      RegisterWaitForSingleObject(&_ServerWait, process.hProcess, _ServerOnExit,
                                  NULL, INFINITE, WT_EXECUTEONLYONCE) &&
      ResumeThread(process.hThread) != (DWORD)-1;
  CloseHandle(process.hThread);
  if (!ok) {
    // It may not be in the job yet.
    TerminateProcess(process.hProcess, 1);
    ServerStop();
  }
  return ok;
}

void ServerStop(void) {
  if (_ServerWait != NULL) {
    // INVALID_HANDLE_VALUE: also wait for a callback that is running.
    UnregisterWaitEx(_ServerWait, INVALID_HANDLE_VALUE);
    _ServerWait = NULL;
  }
  if (_ServerJob != NULL) {
    CloseHandle(_ServerJob);
    _ServerJob = NULL;
  }
  if (_ServerProcess != NULL) {
    CloseHandle(_ServerProcess);
    _ServerProcess = NULL;
  }
}

void ServerOpenBrowser(void) {
  WCHAR url[256];
  StringCchPrintfW(url, ARRAYSIZE(url),
                   L"http://localhost:" SERVER_PORT L"/%s/", _ServerPassword);
  ShellExecuteW(NULL, L"open", url, NULL, NULL, SW_SHOWNORMAL);
}
