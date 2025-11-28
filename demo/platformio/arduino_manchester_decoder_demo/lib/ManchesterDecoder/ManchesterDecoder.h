/*
 * Manchester Decoder Library - Header
 *
 * This is the library version of the Manchester decoder.
 * It provides the same functionality as the inline version
 * but in a more modular form suitable for PlatformIO.
 */

#ifndef MANCHESTER_DECODER_LIB_H
#define MANCHESTER_DECODER_LIB_H

#include <Arduino.h>

// Forward declaration to avoid circular dependency
class ManchesterDecoder;

// Include the actual implementation
#include "../../include/manchester_decoder.h"

#endif // MANCHESTER_DECODER_LIB_H