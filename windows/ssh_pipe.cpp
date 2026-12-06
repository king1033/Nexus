#include <windows.h>

#include <string>
#include <string_view>

namespace {

constexpr std::wstring_view kNamePrefix = L"nexus-otp-";
constexpr wchar_t kPipePrefix[] = L"\\\\.\\pipe\\";
constexpr DWORD kClientRights =
    FILE_READ_DATA | FILE_WRITE_DATA | FILE_READ_ATTRIBUTES | SYNCHRONIZE;
constexpr DWORD kBufferSize = 16384;
constexpr DWORD kConnectTimeoutMs = 30000;
constexpr DWORD kUsage = 64;

bool IsHandle(HANDLE handle) {
  return handle && handle != INVALID_HANDLE_VALUE;
}

class Handle {
 public:
  explicit Handle(HANDLE value) : value_(value) {}
  ~Handle() {
    if (IsHandle(value_)) CloseHandle(value_);
  }
  Handle(const Handle&) = delete;
  Handle& operator=(const Handle&) = delete;

  HANDLE get() const { return value_; }
  explicit operator bool() const { return IsHandle(value_); }

 private:
  HANDLE value_;
};

bool IsPipeName(std::wstring_view name) {
  if (name.size() != kNamePrefix.size() + 32 ||
      name.substr(0, kNamePrefix.size()) != kNamePrefix) {
    return false;
  }
  for (wchar_t digit : name.substr(kNamePrefix.size())) {
    if (!(digit >= L'0' && digit <= L'9') &&
        !(digit >= L'a' && digit <= L'f')) {
      return false;
    }
  }
  return true;
}

DWORD ParsePid(std::wstring_view text) {
  DWORD pid = 0;
  for (wchar_t character : text) {
    if (character < L'0' || character > L'9') return 0;
    const DWORD digit = character - L'0';
    if (pid > (MAXDWORD - digit) / 10) return 0;
    pid = pid * 10 + digit;
  }
  return pid;
}

DWORD CreateServer(const wchar_t* path, HANDLE& pipe) {
  HANDLE raw_token = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &raw_token)) {
    return GetLastError();
  }
  Handle token(raw_token);
  alignas(TOKEN_USER) BYTE user[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE];
  DWORD size = 0;
  if (!GetTokenInformation(token.get(), TokenUser, user, sizeof(user), &size)) {
    return GetLastError();
  }
  PSID sid = reinterpret_cast<const TOKEN_USER*>(user)->User.Sid;

  // One ACE for the current user. Generic write would also grant
  // FILE_CREATE_PIPE_INSTANCE. The DACL is not isolation from the same SID.
  alignas(DWORD) BYTE acl_buffer[sizeof(ACL) + sizeof(ACCESS_ALLOWED_ACE) -
                                 sizeof(DWORD) + SECURITY_MAX_SID_SIZE];
  PACL acl = reinterpret_cast<PACL>(acl_buffer);
  SECURITY_DESCRIPTOR descriptor;
  if (!InitializeAcl(acl, sizeof(acl_buffer), ACL_REVISION) ||
      !AddAccessAllowedAce(acl, ACL_REVISION, kClientRights, sid) ||
      !InitializeSecurityDescriptor(&descriptor, SECURITY_DESCRIPTOR_REVISION) ||
      !SetSecurityDescriptorDacl(&descriptor, TRUE, acl, FALSE) ||
      !SetSecurityDescriptorControl(&descriptor, SE_DACL_PROTECTED,
                                    SE_DACL_PROTECTED)) {
    return GetLastError();
  }
  SECURITY_ATTRIBUTES security{sizeof(security), &descriptor, FALSE};
  pipe = CreateNamedPipeW(
      path, PIPE_ACCESS_DUPLEX | FILE_FLAG_FIRST_PIPE_INSTANCE |
                FILE_FLAG_OVERLAPPED,
      PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT | PIPE_REJECT_REMOTE_CLIENTS,
      1, kBufferSize, kBufferSize, 0, &security);
  return IsHandle(pipe) ? ERROR_SUCCESS : GetLastError();
}

// Each operation owns a stable OVERLAPPED and its manual-reset event. Always
// reap a canceled operation before its OVERLAPPED or the caller's buffer dies.
class Io {
 public:
  Io() : event_(CreateEventW(nullptr, TRUE, FALSE, nullptr)) {}
  ~Io() {
    if (in_flight_) {
      CancelIoEx(file_, &overlapped_);
      DWORD ignored = 0;
      Finish(ignored);
    }
  }

  HANDLE event() const { return event_.get(); }

  void Connect(HANDLE file) { Started(ConnectNamedPipe(file, Begin(file))); }
  void Read(HANDLE file, BYTE* buffer, DWORD size) {
    Started(ReadFile(file, buffer, size, nullptr, Begin(file)));
  }
  void Write(HANDLE file, const void* buffer, DWORD size) {
    Started(WriteFile(file, buffer, size, nullptr, Begin(file)));
  }

  DWORD Finish(DWORD& transferred) {
    if (!in_flight_) return status_;
    const BOOL ok = GetOverlappedResult(file_, &overlapped_, &transferred, TRUE);
    in_flight_ = false;
    return ok ? ERROR_SUCCESS : GetLastError();
  }

 private:
  OVERLAPPED* Begin(HANDLE file) {
    file_ = file;
    ResetEvent(event_.get());
    overlapped_ = {};
    overlapped_.hEvent = event_.get();
    return &overlapped_;
  }

  void Started(BOOL completed) {
    status_ = completed ? ERROR_SUCCESS : GetLastError();
    in_flight_ = completed || status_ == ERROR_IO_PENDING;
    // Immediate results also enter the wait loop, with owner death prioritized.
    if (status_ != ERROR_IO_PENDING) SetEvent(event_.get());
  }

  Handle event_;
  HANDLE file_ = nullptr;
  OVERLAPPED overlapped_{};
  DWORD status_ = ERROR_SUCCESS;
  bool in_flight_ = false;
};

DWORD WaitForIo(HANDLE owner, Io& io, DWORD timeout, DWORD& transferred) {
  const HANDLE wait[] = {owner, io.event()};
  switch (WaitForMultipleObjects(2, wait, FALSE, timeout)) {
    case WAIT_OBJECT_0:
      return ERROR_CANCELLED;
    case WAIT_OBJECT_0 + 1:
      return io.Finish(transferred);
    case WAIT_TIMEOUT:
      return ERROR_TIMEOUT;
    default:
      return GetLastError();
  }
}

DWORD Report(HANDLE owner, HANDLE error, std::string_view marker) {
  Io io;
  if (!io.event()) return GetLastError();
  while (!marker.empty()) {
    io.Write(error, marker.data(), static_cast<DWORD>(marker.size()));
    DWORD written = 0;
    const DWORD status = WaitForIo(owner, io, kConnectTimeoutMs, written);
    if (status != ERROR_SUCCESS) return status;
    if (!written) return ERROR_WRITE_FAULT;
    marker.remove_prefix(written);
  }
  return ERROR_SUCCESS;
}

bool IsClosed(DWORD status) {
  return status == ERROR_BROKEN_PIPE || status == ERROR_PIPE_NOT_CONNECTED ||
         status == ERROR_NO_DATA || status == ERROR_HANDLE_EOF;
}

// One buffer and one outstanding operation in each direction. A partially
// completed write is continued before that buffer is reused for another read.
class Lane {
 public:
  Lane(HANDLE from, HANDLE to) : from_(from), to_(to) {}

  HANDLE event() const { return io_.event(); }
  void Read() { io_.Read(from_, buffer_, sizeof(buffer_)); }

  DWORD Advance() {
    DWORD transferred = 0;
    const DWORD status = io_.Finish(transferred);
    if (status != ERROR_SUCCESS) return status;
    if (!transferred) return remaining_ ? ERROR_WRITE_FAULT : ERROR_HANDLE_EOF;
    if (remaining_) {
      remaining_ -= transferred;
      offset_ += transferred;
      if (!remaining_) {
        Read();
        return ERROR_SUCCESS;
      }
    } else {
      offset_ = 0;
      remaining_ = transferred;
    }
    io_.Write(to_, buffer_ + offset_, remaining_);
    return ERROR_SUCCESS;
  }

 private:
  HANDLE from_;
  HANDLE to_;
  BYTE buffer_[kBufferSize];
  Io io_;
  DWORD offset_ = 0;
  DWORD remaining_ = 0;
};

DWORD Relay(HANDLE pipe, HANDLE input, HANDLE output, HANDLE owner) {
  Lane up(input, pipe);
  if (!up.event()) return GetLastError();
  Lane down(pipe, output);
  if (!down.event()) return GetLastError();
  up.Read();
  down.Read();

  Lane* lanes[] = {&up, &down};
  unsigned first = 0;
  for (;;) {
    // Keep the owner first and alternate the lane priority so immediate I/O
    // in one direction cannot starve the other direction.
    const HANDLE wait[] = {owner, lanes[first]->event(),
                           lanes[1 - first]->event()};
    const DWORD skip = owner ? 0 : 1;
    const DWORD result = WaitForMultipleObjects(3 - skip, wait + skip, FALSE,
                                                INFINITE);
    if (result == WAIT_FAILED) return GetLastError();
    const DWORD index = result - WAIT_OBJECT_0 + skip;
    if (index == 0) return ERROR_SUCCESS;
    const unsigned active = index == 1 ? first : 1 - first;
    first = 1 - active;
    const DWORD status = lanes[active]->Advance();
    // As with the fixture, EOF ends the SSH transport in both directions.
    if (status != ERROR_SUCCESS) return IsClosed(status) ? ERROR_SUCCESS : status;
  }
}

DWORD Server(const wchar_t* path, DWORD pid, HANDLE input, HANDLE output) {
  Handle owner(OpenProcess(SYNCHRONIZE, FALSE, pid));
  if (!owner) return GetLastError();
  const DWORD state = WaitForSingleObject(owner.get(), 0);
  if (state == WAIT_OBJECT_0) return ERROR_SUCCESS;
  if (state != WAIT_TIMEOUT) return GetLastError();
  const HANDLE error = GetStdHandle(STD_ERROR_HANDLE);
  if (!IsHandle(error)) return ERROR_INVALID_HANDLE;
  HANDLE raw_pipe = INVALID_HANDLE_VALUE;
  DWORD status = CreateServer(path, raw_pipe);
  if (status != ERROR_SUCCESS) return status;
  Handle pipe(raw_pipe);
  status = Report(owner.get(), error, "READY\n");
  if (status != ERROR_SUCCESS) {
    return status == ERROR_CANCELLED ? ERROR_SUCCESS : status;
  }
  {
    Io io;
    if (!io.event()) return GetLastError();
    io.Connect(pipe.get());
    DWORD ignored = 0;
    status = WaitForIo(owner.get(), io, kConnectTimeoutMs, ignored);
  }
  if (status == ERROR_CANCELLED) return ERROR_SUCCESS;
  if (status != ERROR_SUCCESS && status != ERROR_PIPE_CONNECTED) return status;
  status = Report(owner.get(), error, "CONNECTED\n");
  if (status != ERROR_SUCCESS) {
    return status == ERROR_CANCELLED ? ERROR_SUCCESS : status;
  }
  // Close the handle without DisconnectNamedPipe, which discards unread bytes.
  return Relay(pipe.get(), input, output, owner.get());
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  const HANDLE input = GetStdHandle(STD_INPUT_HANDLE);
  const HANDLE output = GetStdHandle(STD_OUTPUT_HANDLE);
  if (!IsHandle(input) || !IsHandle(output)) return ERROR_INVALID_HANDLE;

  if (argc == 4 && std::wstring_view(argv[1]) == L"server") {
    const DWORD pid = ParsePid(argv[3]);
    if (!IsPipeName(argv[2]) || !pid) return kUsage;
    const std::wstring path = std::wstring(kPipePrefix) + argv[2];
    return static_cast<int>(Server(path.c_str(), pid, input, output));
  }
  if (argc == 2 && std::wstring_view(argv[1]) == L"proxy") {
    wchar_t name[kNamePrefix.size() + 32 + 1];
    const DWORD length = GetEnvironmentVariableW(L"NEXUS_OTP_PIPE_NAME", name,
                                                  ARRAYSIZE(name));
    if (!length || length >= ARRAYSIZE(name) || !IsPipeName({name, length})) {
      return kUsage;
    }
    const std::wstring path = std::wstring(kPipePrefix) + name;
    Handle pipe(CreateFileW(path.c_str(), kClientRights, 0, nullptr, OPEN_EXISTING,
                            FILE_FLAG_OVERLAPPED | SECURITY_SQOS_PRESENT |
                                SECURITY_ANONYMOUS,
                            nullptr));
    if (!pipe) return static_cast<int>(GetLastError());
    return static_cast<int>(Relay(pipe.get(), input, output, nullptr));
  }
  return kUsage;
}
