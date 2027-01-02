// PeerattV native crash diagnostics for the embedded Kodi Android runtime.
// This file is compiled by tools/kodi/build-runtime.sh into a small shared
// library which is loaded before libkodi.so.

#include <jni.h>

#include <android/log.h>
#ifdef __has_include
#  if __has_include(<execinfo.h>)
#    include <execinfo.h>
#    define PEERATTV_HAS_EXECINFO 1
#  endif
#endif
#ifndef PEERATTV_HAS_EXECINFO
#  define PEERATTV_HAS_EXECINFO 0
#endif
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <time.h>
#include <ucontext.h>
#include <unistd.h>

#include <cerrno>

namespace {

constexpr char kLogTag[] = "PeerattVNativeDiagnostics";
constexpr int kMaxFrames = 32;
char g_directory[PATH_MAX] = {};
volatile sig_atomic_t g_in_handler = 0;

const char* signal_name(int signal_number) {
  switch (signal_number) {
    case SIGSEGV:
      return "SIGSEGV";
    case SIGABRT:
      return "SIGABRT";
    case SIGBUS:
      return "SIGBUS";
    case SIGILL:
      return "SIGILL";
    case SIGFPE:
      return "SIGFPE";
    default:
      return "UNKNOWN";
  }
}

long thread_id() {
#if defined(__linux__)
  return static_cast<long>(syscall(SYS_gettid));
#else
  return static_cast<long>(getpid());
#endif
}

void write_all(int fd, const char* data, size_t length) {
  while (length > 0) {
    const ssize_t written = write(fd, data, length);
    if (written <= 0) {
      if (written < 0 && errno == EINTR) {
        continue;
      }
      return;
    }
    data += written;
    length -= static_cast<size_t>(written);
  }
}

void append_line(int fd, const char* format, ...) {
  char buffer[2048];
  va_list arguments;
  va_start(arguments, format);
  const int length = vsnprintf(buffer, sizeof(buffer), format, arguments);
  va_end(arguments);
  if (length <= 0) {
    return;
  }
  const size_t bounded = static_cast<size_t>(length) < sizeof(buffer)
                             ? static_cast<size_t>(length)
                             : sizeof(buffer) - 1;
  write_all(fd, buffer, bounded);
}

void write_crash_report(int signal_number, siginfo_t* info, void* context) {
  if (g_directory[0] == '\0') {
    return;
  }

  struct timespec now = {};
  clock_gettime(CLOCK_REALTIME, &now);
  const long long epoch_ms =
      static_cast<long long>(now.tv_sec) * 1000LL + now.tv_nsec / 1000000LL;

  char path[PATH_MAX];
  snprintf(path, sizeof(path), "%s/crash-%ld-%lld-%d.log", g_directory,
           static_cast<long>(getpid()), epoch_ms, signal_number);
  int fd = open(path, O_WRONLY | O_CREAT | O_EXCL, 0600);
  if (fd < 0 && errno == EEXIST) {
    fd = open(path, O_WRONLY | O_APPEND, 0600);
  }
  if (fd < 0) {
    __android_log_write(ANDROID_LOG_ERROR, kLogTag,
                        "Unable to create native crash report");
    return;
  }

  append_line(fd, "PeerattV native crash\n");
  append_line(fd, "timestamp_epoch_ms=%lld\n", epoch_ms);
  append_line(fd, "pid=%ld\n", static_cast<long>(getpid()));
  append_line(fd, "tid=%ld\n", thread_id());
  append_line(fd, "signal=%s\n", signal_name(signal_number));
  append_line(fd, "signal_number=%d\n", signal_number);
  if (info != nullptr) {
    append_line(fd, "si_code=%d\n", info->si_code);
    append_line(fd, "fault_address=%p\n", info->si_addr);
  }

#if defined(__aarch64__)
  if (context != nullptr) {
    const ucontext_t* uc = static_cast<const ucontext_t*>(context);
    append_line(fd, "pc=%#llx\n",
                static_cast<unsigned long long>(uc->uc_mcontext.pc));
    append_line(fd, "sp=%#llx\n",
                static_cast<unsigned long long>(uc->uc_mcontext.sp));
  }
#elif defined(__arm__)
  if (context != nullptr) {
    const ucontext_t* uc = static_cast<const ucontext_t*>(context);
    append_line(fd, "pc=%#lx\n",
                static_cast<unsigned long>(uc->uc_mcontext.arm_pc));
    append_line(fd, "sp=%#lx\n",
                static_cast<unsigned long>(uc->uc_mcontext.arm_sp));
  }
#else
  (void)context;
#endif

  // Bionic exposed this family only in API 33. Keep minSdk 23 compatible by
  // compiling the call only when both the header and API provide it. The
  // numeric signal/PC report above is available on every supported API.
#if PEERATTV_HAS_EXECINFO && (!defined(__ANDROID__) || __ANDROID_API__ >= 33)
  // backtrace is best-effort and not async-signal-safe; the numeric report
  // has already been written before attempting it.
  void* frames[kMaxFrames];
  const int frame_count = backtrace(frames, kMaxFrames);
  if (frame_count > 0) {
    append_line(fd, "backtrace:\n");
    backtrace_symbols_fd(frames, frame_count, fd);
  }
#else
  append_line(fd, "backtrace=unavailable_on_this_api\n");
#endif
  append_line(fd, "end_of_report\n");
  close(fd);
}

void terminate_with_signal(int signal_number) {
  // Do not swallow a native crash or continue with corrupted state. The
  // report is persisted first; restoring the default action preserves the
  // platform's normal crash/tombstone behavior.
  signal(signal_number, SIG_DFL);
  sigset_t unblocked;
  sigemptyset(&unblocked);
  sigaddset(&unblocked, signal_number);
  sigprocmask(SIG_UNBLOCK, &unblocked, nullptr);
  raise(signal_number);
  _exit(128 + signal_number);
}

void crash_handler(int signal_number, siginfo_t* info, void* context) {
  if (!g_in_handler) {
    g_in_handler = 1;
    write_crash_report(signal_number, info, context);
    __android_log_write(ANDROID_LOG_FATAL, kLogTag,
                        signal_name(signal_number));
  }
  terminate_with_signal(signal_number);
}

void install_signal_handlers() {
  struct sigaction action;
  memset(&action, 0, sizeof(action));
  action.sa_sigaction = crash_handler;
  sigemptyset(&action.sa_mask);
  action.sa_flags = SA_SIGINFO;

  const int signals[] = {SIGSEGV, SIGABRT, SIGBUS, SIGILL, SIGFPE};
  for (int signal_number : signals) {
    if (sigaction(signal_number, &action, nullptr) != 0) {
      __android_log_write(ANDROID_LOG_WARN, kLogTag,
                          "Unable to install native signal handler");
    }
  }
}

}  // namespace

extern "C" JNIEXPORT void JNICALL
Java_com_howcks_peerattv_PeerattNativeDiagnostics_nativeInitialize(
    JNIEnv* env, jclass, jstring directory) {
  if (directory == nullptr) {
    return;
  }
  const char* path = env->GetStringUTFChars(directory, nullptr);
  if (path == nullptr) {
    return;
  }
  snprintf(g_directory, sizeof(g_directory), "%s", path);
  env->ReleaseStringUTFChars(directory, path);
  install_signal_handlers();
  __android_log_write(ANDROID_LOG_INFO, kLogTag,
                      "Native crash handlers installed");
}
