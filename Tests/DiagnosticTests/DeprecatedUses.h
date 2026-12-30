/// The function with a second deprecation, as a header of an Apple SDK has it.
int closedImport(void) __attribute__((availability(ios, introduced = 2.0, deprecated = 13.0)))
__attribute__((deprecated("closed: import")));
