/// Routes single-currency Mobile Money / Branch Cash / Card deposits
/// through the MFI's self-hosted payment gateway adapter.
class MobilePaymentRouter {
  static List<String> get supportedChannels => const [
        'MTN Mobile Money',
        'Orange Money',
        'Branch Counter Cash-In',
        'Daily Collector Cash',
      ];
}
