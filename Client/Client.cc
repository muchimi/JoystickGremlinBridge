#include "Client.hh"

#include "SimConnect.h"

#include <algorithm>
#include <cstring>
#include <limits>

gremlinex::Client::Client(void* simconnect) {
  this->simconnect = simconnect;

  SimConnect_AddToClientDataDefinition(simconnect, kPacketDefinition, 0, sizeof(Packet));
  SimConnect_MapClientDataNameToID(simconnect, kPublicDownlinkChannel, kPublicDownlinkArea);
  SimConnect_MapClientDataNameToID(simconnect, kPublicUplinkChannel, kPublicUplinkArea);

  // We'll listen to downlink client data events.
  // It is the user's responsibility to forward these events to us.
  // This should be done by calling handle_received_client_data_event.
  SimConnect_RequestClientData(simconnect, kPublicDownlinkArea, kDownlinkRequest, kPacketDefinition,
                               SIMCONNECT_CLIENT_DATA_PERIOD_ON_SET, SIMCONNECT_CLIENT_DATA_REQUEST_FLAG_CHANGED);
}

void gremlinex::Client::HandleReceivedClientDataEvent(void* event) {
  const auto* data = static_cast<const SIMCONNECT_RECV_CLIENT_DATA*>(event);
  constexpr auto headerSize = sizeof(SIMCONNECT_RECV_CLIENT_DATA) - sizeof(DWORD);
  if (data->dwSize < headerSize + sizeof(Packet) || data->dwRequestID != kDownlinkRequest ||
      data->dwDefineID != kPacketDefinition) return;

  Packet packet;
  std::memcpy(&packet, &data->dwData, sizeof(packet));
  std::lock_guard<std::mutex> lock(requestsMutex);
  const auto request = requests.find(packet.id);
  if (request == requests.end() || request->second.opcode != packet.code) return;
  request->second.response.set_value(packet);
  requests.erase(request);
}

gremlinex::Packet* gremlinex::Client::Request(char data[], int timeout) {
  const auto* end = std::find(data + 1, data + kPacketDataSize, '\0');
  if (end == data + kPacketDataSize) return nullptr;
  return Request(static_cast<unsigned char>(data[0]), std::string_view(data + 1, end - data - 1), timeout);
}

gremlinex::Packet* gremlinex::Client::Request(std::int32_t opcode, std::string_view text, int timeout) {
  if (text.size() >= kPacketDataSize || text.find('\0') != std::string_view::npos) return nullptr;
  Packet packet(opcode, text);
  PendingRequest request{opcode, {}};
  auto future = request.response.get_future();
  {
    std::lock_guard<std::mutex> lock(requestsMutex);
    requests.emplace(packet.id, std::move(request));
  }

  const auto result = SimConnect_SetClientData(simconnect, kPublicUplinkArea, kPacketDefinition, 0, 0,
                                                sizeof(Packet), &packet);
  if (SUCCEEDED(result) && future.wait_for(std::chrono::milliseconds(timeout)) == std::future_status::ready) {
    return new Packet(future.get());
  }
  std::lock_guard<std::mutex> lock(requestsMutex);
  requests.erase(packet.id);
  return nullptr;
}

void gremlinex::Client::ExecuteCalculatorCode(std::string code) {
  delete Request(kExecuteCalculatorCode, code);
}

double gremlinex::Client::GetNamedVariable(std::string variableName) {
  const auto* response = Request(kGetNamedVariable, variableName);
  if (!response) return std::numeric_limits<double>::quiet_NaN();

  double value;
  std::memcpy(&value, response->data, sizeof(value));
  delete response;
  return value;
}
