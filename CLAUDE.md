# FullControlX

## C code (also Objective-C)

- Document every function with a Doxygen comment: `/** ... */`, with `@brief`,
  a `@param` for each parameter (`@param[out]` for outputs) and `@return`
  unless it returns `void`.
- A function declared in a header is documented there and only there, with the
  differences between platforms. No doc comment at its definitions: Doxygen
  would merge them all.
- A `static` function is documented at its definition. Make every function
  that no other file uses `static`.
- Document every struct with `@brief`, and each of its fields: `/**< ... */`
  after the field, or `/** ... */` above it when it does not fit on the line.
- Start every file with a `@file` comment that has a `@brief`. In a `.c` file
  that implements a header, one line is enough.
- Document typedefs, macros and file variables with a `@brief` too.
- Plain `//` comments are only for notes inside functions.
- Generated files (`windows/FullControlX/resource.h`) get no doc comments. A
  new resource may still go in `resource.h`, the way the Visual Studio
  resource editor adds it: a `#define` with the next free id, and
  `_APS_NEXT_RESOURCE_VALUE` raised past it.

## Zig code

- Start every file with a `//!` comment that says what the module is for.
- Document every declaration with `///`: functions, types, constants, and the
  fields whose name does not say it all. Tests do not need it.
