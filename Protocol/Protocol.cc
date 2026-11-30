#include "Protocol.hh"

#include <atomic>
#include <cstring>
#include <random>

gremlinex::Packet::Packet(std::int32_t opcode, std::string_view text) : code(opcode) {
  static std::atomic<std::uint32_t> sequence{std::random_device{}()};
  id = static_cast<std::int32_t>(sequence.fetch_add(1, std::memory_order_relaxed) & 0x7fffffff);
  const auto bytes = text.copy(data, sizeof(data) - 1);
  data[bytes] = '\0';
}
