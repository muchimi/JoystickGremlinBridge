#pragma once

#include <cstdint>
#include <string_view>

namespace gremlinex {

static const int kPacketDataSize = 1024;
static const char* kPublicDownlinkChannel = "muchimi.gremlinex.downlink";
static const char* kPublicUplinkChannel = "muchimi.gremlinex.uplink";

class Packet {
 public:
  std::int32_t id = 0;
  std::int32_t code = 0;
  char data[kPacketDataSize] = {};

  Packet(){};
  Packet(std::int32_t opcode, std::string_view text);
};

static_assert(sizeof(Packet) == 8 + kPacketDataSize, "Unexpected bridge packet layout");

// Batch payload: little-endian uint16 sequence, uint16 byte count, followed by
// a stream of NUL-terminated UTF-8 names. A zero byte count ends the stream.
constexpr int kLVarBatchHeaderSize = 4;
constexpr char kLVarBatchCapability[] = "lvar-batch-v1";

enum ClientDataDefinition {
  kPacketDefinition = 6124,
};

enum ClientDataArea {
  kPublicDownlinkArea = 6125,
  kPublicUplinkArea = 6126,
};

enum DataRequest {
  kUplinkRequest = 6125,
  kDownlinkRequest = 6126,
};

enum Opcode {
  kExecuteCalculatorCode = 0,
  kGetNamedVariable = 1,
  kGetVariableList = 2,
  kPing = 3,
  kGetVariableListBatch = 6,
};

}  // namespace gremlinex
