#include "fcx_app.h"
#include "logger.h"
#include <locale.h>
#include <stdlib.h>
#include <unistd.h>

#define BUFFER_SIZE 2048

fcx_app_t *fcx_app_init(int argc, char *argv[]) {
  char *locale_value = setlocale(LC_ALL, "en_US.UTF-8");
  FCX_LOG_INFO("Using locale %s", locale_value);

  fcx_app_t *app = calloc(1, sizeof(fcx_app_t));
  app->input = STDIN_FILENO;
  app->output = STDOUT_FILENO;
  app->buffer = malloc(BUFFER_SIZE);
  app->buffer_size = BUFFER_SIZE;
  app->keyboard = fcx_keyboard_create("us");
  app->mouse = fcx_mouse_create();
  return app;
}

void fcx_app_free(fcx_app_t *app) {
  free(app->buffer);
  fcx_keyboard_free(app->keyboard);
  fcx_mouse_free(app->mouse);
  free(app);
}
