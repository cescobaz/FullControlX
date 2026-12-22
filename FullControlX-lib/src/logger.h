/**
 * @file
 * @brief Logging to stderr, with levels chosen at build time.
 *
 * build.zig sets FCX_LOG_LEVEL: 1 errors, 2 warnings, 3 info, 4 debug. Each
 * level includes the ones before it. When it is not set, nothing is logged.
 */

/**
 * @def FCX_LOG_DEBUG(format, ...)
 * @brief Log details for development. Needs FCX_LOG_LEVEL 4.
 *
 * @param format A printf format, a string literal without the final newline.
 * @param ... The arguments of `format`.
 */
#if FCX_LOG_LEVEL >= 4
#define FCX_LOG_DEBUG(format, ...)                                             \
  fcx_log("debug", format __VA_OPT__(, ) __VA_ARGS__)
#else
#define FCX_LOG_DEBUG(format, ...) ;
#endif
/**
 * @def FCX_LOG_INFO(format, ...)
 * @brief Log normal events. Needs FCX_LOG_LEVEL 3 or more.
 *
 * @param format A printf format, a string literal without the final newline.
 * @param ... The arguments of `format`.
 */
#if FCX_LOG_LEVEL >= 3
#define FCX_LOG_INFO(format, ...)                                              \
  fcx_log("info", format __VA_OPT__(, ) __VA_ARGS__)
#else
#define FCX_LOG_INFO(format, ...) ;
#endif
/**
 * @def FCX_LOG_WARN(format, ...)
 * @brief Log something unexpected. Needs FCX_LOG_LEVEL 2 or more.
 *
 * @param format A printf format, a string literal without the final newline.
 * @param ... The arguments of `format`.
 */
#if FCX_LOG_LEVEL >= 2
#define FCX_LOG_WARN(format, ...)                                              \
  fcx_log("warning", format __VA_OPT__(, ) __VA_ARGS__)
#else
#define FCX_LOG_WARN(format, ...) ;
#endif
/**
 * @def FCX_LOG_ERR(format, ...)
 * @brief Log a failure. Needs FCX_LOG_LEVEL 1 or more.
 *
 * @param format A printf format, a string literal without the final newline.
 * @param ... The arguments of `format`.
 */
#if FCX_LOG_LEVEL >= 1
#define FCX_LOG_ERR(format, ...)                                               \
  fcx_log("error", format __VA_OPT__(, ) __VA_ARGS__)
#else
#define FCX_LOG_ERR(format, ...) ;
#endif

/**
 * @brief Write one log line to stderr, with the tag and the UTC time.
 *
 * Use the FCX_LOG_* macros instead: they follow FCX_LOG_LEVEL.
 *
 * @param tag The level, for example "error".
 * @param format A printf format, without the final newline.
 * @param ... The arguments of `format`.
 */
void fcx_log(const char *tag, const char *format, ...);
