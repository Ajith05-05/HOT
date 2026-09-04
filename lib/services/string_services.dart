class StringService {
  static String toCamelCase(String text) {
    if (text == "") {
      return "";
    }
    return "${text[0].toUpperCase()}${text.substring(1)}";
  }
}
