import "dart:js" as js;

void setWebProgress(double value) {
  js.context.callMethod("_updateLoadingProgress", [value]);
}
