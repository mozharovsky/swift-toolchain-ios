/// An accumulator whose local symbol is removed before serial fixture calls.
static unsigned toolchain_fixture_total;

/// Retains a local call target whose symbol is removed during packaging tests.
static unsigned toolchain_fixture_double(unsigned value) {
  return value * 2;
}

/// Exports a function under a Swift name. Packaging removes that name from the symbol table.
/// The dynamic loader must still find the function in the stripped library.
unsigned toolchain_swift_fixture(void) __asm__("_$s7Fixture6answerSuyF");

/// Returns a value that only this function has.
unsigned toolchain_swift_fixture(void) {
  return 42;
}

/// Exercises local code and data through an exported entry point for serial loader calls.
unsigned toolchain_symbol_fixture(unsigned value) {
  toolchain_fixture_total += toolchain_fixture_double(value);
  return toolchain_fixture_total;
}
