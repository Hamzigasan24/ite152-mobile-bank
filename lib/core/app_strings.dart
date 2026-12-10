import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'app_strings_forms.dart';
import 'formatters.dart';

class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;
  static const supportedLocales = [Locale('en'), Locale('fil')];
  static const delegate = _StringsDelegate();

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ??
      AppStrings(
        Localizations.maybeLocaleOf(context) ?? supportedLocales.first,
      );

  String text(String english) => locale.languageCode == 'fil'
      ? (_filipino[english] ?? formTranslations[english] ?? english)
      : english;

  String status(String code) => text(humanizeStatus(code));

  String money(String? value, {String currency = 'PHP'}) {
    final amount = double.tryParse(value ?? '') ?? 0;
    final symbol = switch (currency.toUpperCase()) {
      'USD' => r'$',
      'PHP' => '₱',
      _ => currency.toUpperCase(),
    };
    final format = NumberFormat.currency(
      locale: locale.languageCode,
      symbol: '$symbol ',
      decimalDigits: 2,
    );
    return format.format(amount);
  }

  String date(String? value, {bool includeTime = false}) {
    final parsed = DateTime.tryParse(value ?? '')?.toLocal();
    if (parsed == null) return value ?? '—';
    final language = locale.languageCode;
    final format = DateFormat.yMMMd(
      DateFormat.localeExists(language) ? language : 'en_US',
    );
    if (includeTime) format.add_jm();
    return format.format(parsed);
  }
}

class _StringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _StringsDelegate();

  @override
  bool isSupported(Locale locale) => AppStrings.supportedLocales.any(
    (l) => l.languageCode == locale.languageCode,
  );

  @override
  Future<AppStrings> load(Locale locale) =>
      SynchronousFuture(AppStrings(locale));

  @override
  bool shouldReload(_StringsDelegate old) => false;
}

const _filipino = <String, String>{
  'Welcome back': 'Maligayang pagbabalik',
  'Sign in': 'Mag-sign in',
  'Sign in to your account': 'Mag-sign in sa iyong account',
  'Signing in': 'Nagsa-sign in',
  'Sign in to manage your accounts, transfers, and identity verification.': 'Mag-sign in para pamahalaan ang iyong mga account, paglilipat, at pagpapatunay ng pagkakakilanlan.',
  'Enter your password.': 'Ilagay ang iyong password.',
  'New to ITE Bank?': 'Bago sa ITE Bank?',
  'Create an account': 'Gumawa ng account',
  'Secured by ITE 152.1 Bank': 'Pinoprotektahan ng ITE 152.1 Bank',
  'Unlock with biometrics': 'I-unlock gamit ang biometrics',
  'Unlock your bank session': 'I-unlock ang iyong bank session',
  'Enable biometric unlock': 'I-enable ang biometric unlock',
  'Biometric unlock': 'Biometric unlock',
  'Language': 'Wika',
  'Settings': 'Mga setting',
  'Privacy Policy': 'Patakaran sa Privacy',
  'Terms of Service': 'Mga Tuntunin ng Serbisyo',
  'By creating an account, you agree to the Terms of Service. Read the Privacy Policy to learn how we handle your data.': 'Sa paggawa ng account, sumasang-ayon ka sa Mga Tuntunin ng Serbisyo. Basahin ang Patakaran sa Privacy para malaman kung paano namin pinangangasiwaan ang iyong datos.',
  'Could not open the terms of service.':
      'Hindi mabuksan ang mga tuntunin ng serbisyo.',
  'Could not open the privacy policy.':
      'Hindi mabuksan ang patakaran sa privacy.',
  'Sign out?': 'Mag-sign out?',
  'Sign out': 'Mag-sign out',
  'You will need your email and password to sign in again.':
      'Kakailanganin mo ang iyong email at password para muling mag-sign in.',
  'Cancel': 'Kanselahin',
  'Close': 'Isara',
  'Home': 'Tahanan',
  'Overview': 'Pangkalahatang-ideya',
  'Your money, accounts, and activity in one place.':
      'Ang iyong pera, mga account, at aktibidad sa iisang lugar.',
  'Good morning': 'Magandang umaga',
  'Good afternoon': 'Magandang hapon',
  'Good evening': 'Magandang gabi',
  'Total PHP balance': 'Kabuuang balanse sa PHP',
  'Available balance': 'Magagamit na balanse',
  'Your accounts': 'Mga account mo',
  'Account ending in {number}': 'Account na nagtatapos sa {number}',
  'Show account activity': 'Ipakita ang aktibidad ng account',
  'Open an account': 'Magbukas ng account',
  'No accounts yet': 'Wala pang account',
  'Open a PHP or USD account to start managing your money.':
      'Magbukas ng PHP o USD account upang mapamahalaan ang iyong pera.',
  'Open a new account': 'Magbukas ng bagong account',
  'Choose the currency for your new ITE Bank account.':
      'Piliin ang pera para sa iyong bagong ITE Bank account.',
  'Philippine peso • Xendit top ups': 'Piso ng Pilipinas • Xendit top up',
  'US dollar • Savings and transfers': 'US dollar • Ipon at paglilipat',
  '{currency} account': '{currency} account',
  '{currency} account created.': 'Nagawa na ang {currency} account.',
  'Unable to create the account.': 'Hindi nagawa ang account.',
  'Withdraw': 'Mag-withdraw',
  'Withdrawal': 'Pag-withdraw',
  'Withdrawal completed.': 'Nakumpleto ang pag-withdraw.',
  'Withdrawal failed.': 'Hindi nakumpleto ang pag-withdraw.',
  'Freeze': 'I-freeze',
  'Unfreeze': 'Alisin ang freeze',
  'Account updated.': 'Na-update ang account.',
  'Update failed.': 'Hindi na-update ang account.',
  'Close account?': 'Isara ang account?',
  'Account must have zero balance.': 'Dapat walang laman ang account.',
  'Account closed.': 'Isinara ang account.',
  'Close failed.': 'Hindi naisara ang account.',
  'Recent activity': 'Kamakailang aktibidad',
  'Refresh': 'I-refresh',
  'Search reference/description': 'Hanapin ang reperensiya o paglalarawan',
  'All': 'Lahat',
  'All statuses': 'Lahat ng kalagayan',
  'Deposit': 'Deposito',
  'Refund': 'I-refund',
  'Refund transaction {reference}': 'I-refund ang transaksyong {reference}',
  'Credit: {amount}': 'Pumasok na halaga: {amount}',
  'Debit: {amount}': 'Lumabas na halaga: {amount}',
  'Refund completed.': 'Nakumpleto ang refund.',
  'Refund failed.': 'Hindi nakumpleto ang refund.',
  'Load more': 'Mag-load pa',
  'Loading...': 'Nilo-load...',
  'Open an account to see your activity.':
      'Magbukas ng account para makita ang iyong aktibidad.',
  'No transactions found for this filter.':
      'Walang nakitang transaksyon para sa filter na ito.',
  'Verification in progress': 'Isinasagawa ang pagpapatunay',
  'Verification needs attention': 'Kailangang suriin ang pagpapatunay',
  'Verify your identity': 'Patunayan ang iyong pagkakakilanlan',
  'Complete the Didit flow, then check your status to unlock transfers and top ups.': 'Kumpletuhin ang proseso sa Didit at suriin ang kalagayan para makapaglipat at makapag-top up.',
  'Your last attempt was not approved. Start a new verification session.': 'Hindi naaprubahan ang huli mong pagsubok. Magsimula ng bagong pagpapatunay.',
  'Unlock transfers and top ups with a quick identity check.': 'Patunayan ang iyong pagkakakilanlan para makapaglipat at makapag-top up.',
  'Check status': 'Suriin ang kalagayan',
  'Try again': 'Subukan muli',
  'Verify now': 'Magpatunay ngayon',
  'Notifications': 'Mga abiso',
  'Notifications, unread: {count}': 'Mga abiso, hindi pa nababasa: {count}',
  'No notifications yet.': 'Wala pang abiso.',
  'Mark as read': 'Markahang nabasa na',
  'Mark all read': 'Markahang nabasa na lahat',
  'Export statement': 'I-export ang statement',
  'Choose a format and date range': 'Pumili ng format at saklaw ng petsa',
  'Date range': 'Saklaw ng petsa',
  'All dates': 'Lahat ng petsa',
  'Choose date range': 'Pumili ng saklaw ng petsa',
  'Clear date range': 'Alisin ang saklaw ng petsa',
  'File format': 'Format ng file',
  'Prepare statement': 'Ihanda ang statement',
  'Download or share': 'I-download o ibahagi',
  'Save or share': 'I-save o ibahagi',
  'Statement saved to {path}.': 'Na-save ang statement sa {path}.',
  'Working on your statement': 'Inihahanda ang iyong statement',
  'Preview': 'Silipin',
  'Open the saved PDF in a PDF viewer.':
      'Buksan ang na-save na PDF sa PDF viewer.',
  'PDF can omit transactions in long statements. Use CSV, JSON, or TXT for the full list.': 'Maaaring may kulang na transaksyon sa mahabang PDF. Gamitin ang CSV, JSON, o TXT para sa buong listahan.',
  'Unable to prepare the statement. Please try again.':
      'Hindi naihanda ang statement. Pakisubukan muli.',
  'Unable to save or share the statement. Please try again.':
      'Hindi na-save o naibahagi ang statement. Pakisubukan muli.',
  'Unverified': 'Hindi pa napapatunayan',
  'Pending': 'Nakabinbin',
  'Verified': 'Napatunayan',
  'Rejected': 'Tinanggihan',
  'Active': 'Aktibo',
  'Frozen': 'Naka-freeze',
  'Closed': 'Sarado',
  'Completed': 'Nakumpleto',
  'Failed': 'Nabigo',
  'Reversed': 'Ibinalik',
  'Selected': 'Napili',
  'Tap to view activity': 'I-tap para makita ang aktibidad',
  'OK': 'Sige',
  'Invalid email or password': 'Mali ang email o password',
  'Unable to sign in right now. Please try again.':
      'Hindi makapag-sign in ngayon. Pakisubukan muli.',
  'Your session has expired. Please sign in again.':
      'Nag-expire na ang session. Mag-sign in muli.',
  'Unable to restore your session. Please sign in again.':
      'Hindi naibalik ang session. Mag-sign in muli.',
  'Biometric unlock was not completed. Try again or sign in with your password.': 'Hindi nakumpleto ang biometric unlock. Subukan muli o mag-sign in gamit ang password.',
  'Biometrics are unavailable. Sign in with your password.':
      'Hindi magagamit ang biometrics. Mag-sign in gamit ang password.',
  'Unable to restore your session. Try again or sign in with your password.': 'Hindi naibalik ang session. Subukan muli o mag-sign in gamit ang password.',
  'Unable to change biometric unlock.': 'Hindi nabago ang biometric unlock.',
};
