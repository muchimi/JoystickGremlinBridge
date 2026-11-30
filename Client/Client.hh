#pragma once
#include <Windows.h>

#include <future>
#include <map>
#include <mutex>
#include <string>

#include "../Protocol/Protocol.hh"

namespace gremlinex {

class Client {
 private:
  void* simconnect = 0;
  struct PendingRequest {
    std::int32_t opcode;
    std::promise<Packet> response;
  };
  std::mutex requestsMutex;
  std::map<std::int32_t, PendingRequest> requests;
  Packet* Request(std::int32_t opcode, std::string_view text, int timeout = 1000);

 public:
  Client(void* simconnect);
  void HandleReceivedClientDataEvent(void* event);
  Packet* Request(char data[], int timeout = 1000);

  void ExecuteCalculatorCode(std::string code);
  double GetNamedVariable(std::string variable_name);
};

}  // namespace gremlinex
