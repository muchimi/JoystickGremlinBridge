#include "Module.hh"

// Microsoft Flight Simulator includes.
#include <MSFS/Legacy/gauges.h>
#include <MSFS/MSFS.h>
#include <MSFS/MSFS_WindowsTypes.h>
#include <SimConnect.h>

// Standard Template Library includes.
#include <algorithm>
#include <cstring>
#include <iostream>
#include <string>
#include <vector>

// Library defines common things e.g. Packet.
#include "../Protocol/Protocol.hh"

HANDLE simconnect = 0;
namespace {

void SendResponse(gremlinex::Packet& response) {
  SimConnect_SetClientData(simconnect, gremlinex::kPublicDownlinkArea, gremlinex::kPacketDefinition, 0, 0,
                           sizeof(response), &response);
}

void SendVariableBatches(gremlinex::Packet& response, const std::vector<std::string>& variables) {
  const auto capacity = sizeof(response.data) - gremlinex::kLVarBatchHeaderSize;
  std::uint16_t sequence = 0;
  std::uint16_t length = 0;
  const auto flush = [&]() {
    response.data[0] = static_cast<char>(sequence & 0xff);
    response.data[1] = static_cast<char>(sequence >> 8);
    response.data[2] = static_cast<char>(length & 0xff);
    response.data[3] = static_cast<char>(length >> 8);
    SendResponse(response);
    ++sequence;
    length = 0;
    std::memset(response.data, 0, sizeof(response.data));
  };
  for (const auto& name : variables) {
    const auto size = (std::min)(name.size(), sizeof(response.data) - 1);
    for (std::size_t offset = 0; offset <= size;) {
      const auto copy = (std::min)(capacity - length, size + 1 - offset);
      auto* destination = response.data + gremlinex::kLVarBatchHeaderSize + length;
      const auto textBytes = (std::min)(copy, size - offset);
      std::memcpy(destination, name.data() + offset, textBytes);
      if (textBytes < copy) destination[textBytes] = '\0';
      length += static_cast<std::uint16_t>(copy);
      offset += copy;
      if (length == capacity) flush();
    }
  }
  if (length) flush();
  flush();  // End marker, including for an empty list.
}

}  // namespace

void CALLBACK HandleSimconnectMessage(SIMCONNECT_RECV* pData, DWORD cbData, void* pContext) {
  if (pData->dwID != SIMCONNECT_RECV_ID_CLIENT_DATA) return;

  constexpr auto headerSize = sizeof(SIMCONNECT_RECV_CLIENT_DATA) - sizeof(DWORD);
  if (cbData < headerSize + sizeof(gremlinex::Packet)) return;

  const auto* received = static_cast<const SIMCONNECT_RECV_CLIENT_DATA*>(pData);
  if (received->dwRequestID != gremlinex::kUplinkRequest || received->dwDefineID != gremlinex::kPacketDefinition) return;

  gremlinex::Packet packet;
  std::memcpy(&packet, &received->dwData, sizeof(packet));
  gremlinex::Packet response;
  response.id = packet.id;
  response.code = packet.code;

  switch (packet.code) {
    case gremlinex::kExecuteCalculatorCode:
      if (!std::memchr(packet.data, '\0', sizeof(packet.data))) return;
      execute_calculator_code(packet.data, 0, 0, 0);
      break;

    case gremlinex::kGetNamedVariable: {
      if (!std::memchr(packet.data, '\0', sizeof(packet.data))) return;
      const int namedVariable = check_named_variable(packet.data);
      if (namedVariable == -1) return;
      const double value = get_named_variable_value(namedVariable);
      std::memcpy(response.data, &value, sizeof(value));
      break;
    }

    case gremlinex::kPing:
      std::strcpy(response.data, "#pong#");
      std::strcpy(response.data + sizeof("#pong#"), gremlinex::kLVarBatchCapability);
      std::strcpy(response.data + sizeof("#pong#") + sizeof(gremlinex::kLVarBatchCapability), kModuleVersion);
      break;

    case gremlinex::kGetVariableList:
    case gremlinex::kGetVariableListBatch: {
      std::vector<std::string> variables;
      for (int i = 0; i != 1000; ++i) {
        const char* name = get_name_of_named_variable(i);
        if (!name) break;
        variables.emplace_back(name);
      }
      std::sort(variables.begin(), variables.end());
      if (packet.code == gremlinex::kGetVariableListBatch) {
        SendVariableBatches(response, variables);
        return;
      }

      std::strcpy(response.data, "#lvar_begin#");
      SendResponse(response);
      for (const auto& variable : variables) {
        std::strncpy(response.data, variable.c_str(), sizeof(response.data) - 1);
        SendResponse(response);
      }
      // The common send below delivers the end marker once.
      std::memset(response.data, 0, sizeof(response.data));
      std::strcpy(response.data, "#lvar_end#");
      break;
    }

    default:
      return;
  }

  SendResponse(response);
}

extern "C" MSFS_CALLBACK void module_init() {
  // This will (hopefully) be visibile in the Microsoft Flight Simulator console.
  std::cout << "[GremlinExBridge] " << kModuleVersion << " initializing." << std::endl;

  // TODO: implement simconnect error handling.
  SimConnect_Open(&simconnect, kSimconnectClientName, 0, 0, 0, 0);

  // Define a custom ClientDataDefinition for gremlinex::Packet.
  SimConnect_AddToClientDataDefinition(simconnect, gremlinex::kPacketDefinition, 0, sizeof(gremlinex::Packet));

  // Map the public downlink and uplink channels with own ids for them (see CleitnDataAreas enum).
  SimConnect_MapClientDataNameToID(simconnect, gremlinex::kPublicDownlinkChannel, gremlinex::kPublicDownlinkArea);
  SimConnect_MapClientDataNameToID(simconnect, gremlinex::kPublicUplinkChannel, gremlinex::kPublicUplinkArea);

  // Create the public downlink and uplink channels (which are actually ClientData areas).
  SimConnect_CreateClientData(simconnect, gremlinex::kPublicDownlinkArea, sizeof(gremlinex::Packet), 0);
  SimConnect_CreateClientData(simconnect, gremlinex::kPublicUplinkArea, sizeof(gremlinex::Packet), 0);

  // Request to be notified (via Simconnect Dispatch) for any changes to the public uplink channel.
  SimConnect_RequestClientData(simconnect, gremlinex::kPublicUplinkArea, gremlinex::kUplinkRequest,
                               gremlinex::kPacketDefinition, SIMCONNECT_CLIENT_DATA_PERIOD_ON_SET,
                               SIMCONNECT_CLIENT_DATA_REQUEST_FLAG_CHANGED);

  SimConnect_CallDispatch(simconnect, HandleSimconnectMessage, 0);
}

extern "C" MSFS_CALLBACK void module_deinit() {
  if (!simconnect) return;
  SimConnect_Close(simconnect);
}
