/// A function whose arguments after the first one are all on the stack.
int record(const char *format, ...);

/// Passes 8 bytes on the stack. The call looks like the one in `recordTwo`.
static inline void recordOne(const char *format, long first) {
  record(format, first);
}

/// Passes 16 bytes on the stack.
static inline void recordTwo(const char *format, long first, long second) {
  record(format, first, second);
}

/// A function with two arguments on the stack, because eight arguments fit into registers.
void readTen(long, long, long, long, long, long, long, long, long, long);

/// A function with three bytes on the stack.
void readBytes(long, long, long, long, long, long, long, long, signed char, signed char,
               signed char);

/// A function without stack arguments.
void readPointer(void *);

/// Passes 16 bytes on the stack from a frame that has an array of any length.
static inline void readBuffer(long count) {
  char buffer[count];
  readPointer(buffer);
  readTen(1, 2, 3, 4, 5, 6, 7, 8, count, 10);
  readPointer(buffer);
}

/// Calls a function from inline assembly. The instruction is an encoded `blr x0`, so its text does not
/// show the call.
static inline void readFromAssembly(void) {
  __asm__ volatile(".inst 0xd63f0000" ::: "x0", "x30", "memory");
}

/// Has assembly that Swift also writes itself.
static inline void doNothing(void) { __asm__ volatile("nop"); }
