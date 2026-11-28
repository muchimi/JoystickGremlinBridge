#pragma once

#ifndef __INTELLISENSE__
#define MODULE_EXPORT __attribute__((visibility("default")))
#define MODULE_WASM_MODNAME(mod) __attribute__((import_module(mod)))
#else
#define MODULE_EXPORT
#define MODULE_WASM_MODNAME(mod)
#endif

const char kModuleVersion[] = "GremlinExModuleVersion=1.0.2";
const char* kSimconnectClientName = "GremlinEx";
