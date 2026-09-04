class PrimaryConfigData {
  static String domainName = "https://houseoftalent.ecbee.net";
  static String domainNameForPayment = "https://houseoftalent.in";

  static int userId = 23;

  /// AES-256 key for event ticket QR (32 bytes UTF-8). Keep in sync with gate scanner app.
  static const String ticketQrAesKey = '12345678901234567890123456789012';
}
