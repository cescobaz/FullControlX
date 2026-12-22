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
- Plain `//` comments are for everything else: notes inside functions, struct
  fields, file headers.
