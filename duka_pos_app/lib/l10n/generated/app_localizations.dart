import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_sw.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('sw')
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'SimpleSales'**
  String get appName;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndo;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get actionRefresh;

  /// No description provided for @actionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get actionConfirm;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionPressBackAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get actionPressBackAgainToExit;

  /// No description provided for @errorDuplicateName.
  ///
  /// In en, this message translates to:
  /// **'That name is already taken. Try a different one.'**
  String get errorDuplicateName;

  /// No description provided for @errorMissingField.
  ///
  /// In en, this message translates to:
  /// **'Fill in every required field.'**
  String get errorMissingField;

  /// No description provided for @errorWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Try again; if it keeps happening, contact support.'**
  String get errorWriteFailed;

  /// No description provided for @errorOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check the network and try again.'**
  String get errorOffline;

  /// No description provided for @errorTimedOut.
  ///
  /// In en, this message translates to:
  /// **'The connection timed out. Try again when the signal is better.'**
  String get errorTimedOut;

  /// No description provided for @errorSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Sign in again.'**
  String get errorSessionExpired;

  /// No description provided for @errorNotPermitted.
  ///
  /// In en, this message translates to:
  /// **'Your role does not allow that. Ask the owner for access.'**
  String get errorNotPermitted;

  /// No description provided for @errorPaymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment failed. The customer may have cancelled, or funds were insufficient.'**
  String get errorPaymentFailed;

  /// No description provided for @errorInsufficientStock.
  ///
  /// In en, this message translates to:
  /// **'Not enough stock to complete this sale.'**
  String get errorInsufficientStock;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again; if it keeps happening, contact support.'**
  String get errorUnknown;

  /// No description provided for @validationProductNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Product name is required'**
  String get validationProductNameRequired;

  /// No description provided for @validationProductNameTooShort.
  ///
  /// In en, this message translates to:
  /// **'Product name must be at least 2 characters'**
  String get validationProductNameTooShort;

  /// No description provided for @validationFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'{field} is required'**
  String validationFieldRequired(Object field);

  /// No description provided for @validationFieldNotANumber.
  ///
  /// In en, this message translates to:
  /// **'{field} must be a valid number'**
  String validationFieldNotANumber(Object field);

  /// No description provided for @validationFieldNotNegative.
  ///
  /// In en, this message translates to:
  /// **'{field} cannot be negative'**
  String validationFieldNotNegative(Object field);

  /// No description provided for @validationProductNameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Product name must be {max} characters or fewer'**
  String validationProductNameTooLong(Object max);

  /// No description provided for @validationProductCategoryTooLong.
  ///
  /// In en, this message translates to:
  /// **'Category must be {max} characters or fewer'**
  String validationProductCategoryTooLong(Object max);

  /// No description provided for @validationProductCostPrice.
  ///
  /// In en, this message translates to:
  /// **'Cost price must be a valid amount of 0 or more'**
  String get validationProductCostPrice;

  /// No description provided for @validationProductSellPrice.
  ///
  /// In en, this message translates to:
  /// **'Selling price must be a valid amount of 0 or more'**
  String get validationProductSellPrice;

  /// No description provided for @validationProductStock.
  ///
  /// In en, this message translates to:
  /// **'Stock quantity must be 0 or more'**
  String get validationProductStock;

  /// No description provided for @validationProductReorderLevel.
  ///
  /// In en, this message translates to:
  /// **'Reorder level must be 0 or more'**
  String get validationProductReorderLevel;

  /// No description provided for @validationProductSize.
  ///
  /// In en, this message translates to:
  /// **'Size must be between {min} and {max} ml (a 50-litre keg is 50000)'**
  String validationProductSize(Object max, Object min);

  /// No description provided for @validationProductHalfPrice.
  ///
  /// In en, this message translates to:
  /// **'Half price must be a valid amount of 0 or more'**
  String get validationProductHalfPrice;

  /// No description provided for @validationProductQuarterPrice.
  ///
  /// In en, this message translates to:
  /// **'Quarter price must be a valid amount of 0 or more'**
  String get validationProductQuarterPrice;

  /// No description provided for @validationStockRequired.
  ///
  /// In en, this message translates to:
  /// **'Stock quantity is required'**
  String get validationStockRequired;

  /// No description provided for @validationStockNotWhole.
  ///
  /// In en, this message translates to:
  /// **'Stock must be a whole number'**
  String get validationStockNotWhole;

  /// No description provided for @validationStockNotNegative.
  ///
  /// In en, this message translates to:
  /// **'Stock cannot be negative'**
  String get validationStockNotNegative;

  /// No description provided for @validationPinRequired.
  ///
  /// In en, this message translates to:
  /// **'PIN is required'**
  String get validationPinRequired;

  /// No description provided for @validationPinNotSixDigits.
  ///
  /// In en, this message translates to:
  /// **'PIN must be exactly 6 digits'**
  String get validationPinNotSixDigits;

  /// No description provided for @validationPinMustBeFourOrSixDigits.
  ///
  /// In en, this message translates to:
  /// **'PIN must be 4 or 6 digits'**
  String get validationPinMustBeFourOrSixDigits;

  /// No description provided for @validationPinConfirmRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN again'**
  String get validationPinConfirmRequired;

  /// No description provided for @validationPinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match'**
  String get validationPinMismatch;

  /// No description provided for @ownerSetupNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your name (shop admin)'**
  String get ownerSetupNameLabel;

  /// No description provided for @ownerSetupEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Owner email'**
  String get ownerSetupEmailLabel;

  /// No description provided for @ownerSetupPinLabel.
  ///
  /// In en, this message translates to:
  /// **'Set a 6-digit PIN'**
  String get ownerSetupPinLabel;

  /// No description provided for @ownerSetupPinConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get ownerSetupPinConfirmLabel;

  /// No description provided for @ownerSetupMissingDetails.
  ///
  /// In en, this message translates to:
  /// **'Enter your name, email, and shop name'**
  String get ownerSetupMissingDetails;

  /// No description provided for @ownerSetupInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get ownerSetupInvalidEmail;

  /// No description provided for @shopProfileLabel.
  ///
  /// In en, this message translates to:
  /// **'Business profile'**
  String get shopProfileLabel;

  /// No description provided for @shopProfileHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose this shop\'s profile once. You can change it later.'**
  String get shopProfileHelp;

  /// No description provided for @validationEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get validationEmailRequired;

  /// No description provided for @validationEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get validationEmailInvalid;

  /// No description provided for @validationPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get validationPasswordRequired;

  /// No description provided for @validationPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get validationPasswordTooShort;

  /// No description provided for @validationPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Phone number is required'**
  String get validationPhoneRequired;

  /// No description provided for @validationPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number (9 to 12 digits)'**
  String get validationPhoneInvalid;

  /// No description provided for @validationChannelIdRequired.
  ///
  /// In en, this message translates to:
  /// **'Channel ID is required'**
  String get validationChannelIdRequired;

  /// No description provided for @validationChannelIdNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Channel ID must be a number'**
  String get validationChannelIdNotANumber;

  /// No description provided for @validationLowPriceTitle.
  ///
  /// In en, this message translates to:
  /// **'Warning: low price'**
  String get validationLowPriceTitle;

  /// No description provided for @validationLowPriceMessage.
  ///
  /// In en, this message translates to:
  /// **'Sell price is below cost price. This sale will result in a loss. Continue anyway?'**
  String get validationLowPriceMessage;

  /// No description provided for @validationLowPriceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sell below cost'**
  String get validationLowPriceConfirm;

  /// No description provided for @validationDuplicateNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicate product name'**
  String get validationDuplicateNameTitle;

  /// No description provided for @validationDuplicateNameMessage.
  ///
  /// In en, this message translates to:
  /// **'A product with this name already exists. Create anyway?'**
  String get validationDuplicateNameMessage;

  /// No description provided for @validationDuplicateNameConfirm.
  ///
  /// In en, this message translates to:
  /// **'Create it anyway'**
  String get validationDuplicateNameConfirm;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @poweredBy.
  ///
  /// In en, this message translates to:
  /// **'A product of'**
  String get poweredBy;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @shiftScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Shift & reconciliation'**
  String get shiftScreenTitle;

  /// No description provided for @shiftLoadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load this till\'s shifts'**
  String get shiftLoadFailedTitle;

  /// No description provided for @shiftLoadFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Nothing has been recorded against this screen. Try again.'**
  String get shiftLoadFailedDetail;

  /// No description provided for @shiftBannerRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get shiftBannerRefresh;

  /// No description provided for @shiftNoShiftSection.
  ///
  /// In en, this message translates to:
  /// **'Your shift'**
  String get shiftNoShiftSection;

  /// No description provided for @shiftNoShiftTitle.
  ///
  /// In en, this message translates to:
  /// **'No shift open'**
  String get shiftNoShiftTitle;

  /// No description provided for @shiftNoShiftMessage.
  ///
  /// In en, this message translates to:
  /// **'Open a shift to count the cash you start and end the day with. Without one there is nothing to reconcile against.'**
  String get shiftNoShiftMessage;

  /// No description provided for @shiftNoShiftAction.
  ///
  /// In en, this message translates to:
  /// **'Open shift'**
  String get shiftNoShiftAction;

  /// No description provided for @shiftNoShiftNoRoster.
  ///
  /// In en, this message translates to:
  /// **'Sign in as someone on the staff roster to open a shift.'**
  String get shiftNoShiftNoRoster;

  /// No description provided for @shiftOpenSection.
  ///
  /// In en, this message translates to:
  /// **'Open shift'**
  String get shiftOpenSection;

  /// No description provided for @shiftOpenChip.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get shiftOpenChip;

  /// No description provided for @shiftStartedAt.
  ///
  /// In en, this message translates to:
  /// **'Started {when}'**
  String shiftStartedAt(Object when);

  /// No description provided for @shiftExpectedLabel.
  ///
  /// In en, this message translates to:
  /// **'Expected in the drawer'**
  String get shiftExpectedLabel;

  /// No description provided for @shiftOpeningFloat.
  ///
  /// In en, this message translates to:
  /// **'Opening float'**
  String get shiftOpeningFloat;

  /// No description provided for @shiftCountAction.
  ///
  /// In en, this message translates to:
  /// **'Count the till'**
  String get shiftCountAction;

  /// No description provided for @shiftSellAction.
  ///
  /// In en, this message translates to:
  /// **'New sale'**
  String get shiftSellAction;

  /// No description provided for @shiftCloseAction.
  ///
  /// In en, this message translates to:
  /// **'Close and reconcile'**
  String get shiftCloseAction;

  /// No description provided for @shiftOpenCardSpoken.
  ///
  /// In en, this message translates to:
  /// **'Shift open for {name}, started {when}. Expected in the drawer {expected}. The drawer is {variance}.'**
  String shiftOpenCardSpoken(
      Object expected, Object name, Object variance, Object when);

  /// No description provided for @shiftRosterDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Add {name} to the staff list?'**
  String shiftRosterDialogTitle(Object name);

  /// No description provided for @shiftRosterDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} signs in as the shop owner, and the owner is not on the staff roster. A shift is recorded against a staff entry so sales can be counted against it, so {name} needs a roster entry of their own. No PIN is set, so this cannot be signed in to on its own.'**
  String shiftRosterDialogMessage(Object name);

  /// No description provided for @shiftRosterDialogConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add me to the roster'**
  String get shiftRosterDialogConfirm;

  /// No description provided for @shiftRosterDialogDecline.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get shiftRosterDialogDecline;

  /// No description provided for @shiftCountedSnack.
  ///
  /// In en, this message translates to:
  /// **'Counted {amount} in the drawer.'**
  String shiftCountedSnack(Object amount);

  /// No description provided for @shiftClosedBalanced.
  ///
  /// In en, this message translates to:
  /// **'Shift closed. The drawer balanced exactly.'**
  String get shiftClosedBalanced;

  /// No description provided for @shiftClosedShort.
  ///
  /// In en, this message translates to:
  /// **'Shift closed. {amount} short of the expected figure.'**
  String shiftClosedShort(Object amount);

  /// No description provided for @shiftClosedOver.
  ///
  /// In en, this message translates to:
  /// **'Shift closed. {amount} over the expected figure.'**
  String shiftClosedOver(Object amount);

  /// No description provided for @varianceBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get varianceBalanced;

  /// No description provided for @varianceBalancedSpoken.
  ///
  /// In en, this message translates to:
  /// **'balanced exactly, no difference'**
  String get varianceBalancedSpoken;

  /// No description provided for @varianceShort.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get varianceShort;

  /// No description provided for @varianceShortSpoken.
  ///
  /// In en, this message translates to:
  /// **'{amount} short of the expected figure'**
  String varianceShortSpoken(Object amount);

  /// No description provided for @varianceOver.
  ///
  /// In en, this message translates to:
  /// **'Over'**
  String get varianceOver;

  /// No description provided for @varianceOverSpoken.
  ///
  /// In en, this message translates to:
  /// **'{amount} over the expected figure'**
  String varianceOverSpoken(Object amount);

  /// No description provided for @varianceNotCounted.
  ///
  /// In en, this message translates to:
  /// **'Not counted'**
  String get varianceNotCounted;

  /// No description provided for @varianceNotCountedSpoken.
  ///
  /// In en, this message translates to:
  /// **'the drawer has not been counted yet'**
  String get varianceNotCountedSpoken;

  /// No description provided for @varianceDifferenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get varianceDifferenceLabel;

  /// No description provided for @varianceShortByLabel.
  ///
  /// In en, this message translates to:
  /// **'Short by'**
  String get varianceShortByLabel;

  /// No description provided for @varianceOverByLabel.
  ///
  /// In en, this message translates to:
  /// **'Over by'**
  String get varianceOverByLabel;

  /// No description provided for @varianceStripSpoken.
  ///
  /// In en, this message translates to:
  /// **'Difference between counted and expected: {variance}'**
  String varianceStripSpoken(Object variance);

  /// No description provided for @shiftFloatAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (KSh)'**
  String get shiftFloatAmountLabel;

  /// No description provided for @shiftFloatInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number, 0 or more.'**
  String get shiftFloatInvalid;

  /// No description provided for @shiftCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Count the till'**
  String get shiftCountTitle;

  /// No description provided for @shiftCountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How many of each note and coin is in the drawer.'**
  String get shiftCountSubtitle;

  /// No description provided for @shiftCountPileLabel.
  ///
  /// In en, this message translates to:
  /// **'How many'**
  String get shiftCountPileLabel;

  /// No description provided for @shiftCountTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Counted so far'**
  String get shiftCountTotalLabel;

  /// No description provided for @shiftCountTotalSpoken.
  ///
  /// In en, this message translates to:
  /// **'Counted so far {amount}'**
  String shiftCountTotalSpoken(Object amount);

  /// No description provided for @shiftCountSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the count. Try again.'**
  String get shiftCountSaveFailed;

  /// No description provided for @shiftCloseTitle.
  ///
  /// In en, this message translates to:
  /// **'Close shift'**
  String get shiftCloseTitle;

  /// No description provided for @shiftCloseCashRungUp.
  ///
  /// In en, this message translates to:
  /// **'Cash rung up this shift'**
  String get shiftCloseCashRungUp;

  /// No description provided for @shiftCloseCountedLabel.
  ///
  /// In en, this message translates to:
  /// **'Counted in the drawer'**
  String get shiftCloseCountedLabel;

  /// No description provided for @shiftCloseCountedHelp.
  ///
  /// In en, this message translates to:
  /// **'Pre-filled from your count. Correct it if it changed.'**
  String get shiftCloseCountedHelp;

  /// No description provided for @shiftCloseNextFloatLabel.
  ///
  /// In en, this message translates to:
  /// **'Float for the next shift'**
  String get shiftCloseNextFloatLabel;

  /// No description provided for @shiftCloseNextFloatHelp.
  ///
  /// In en, this message translates to:
  /// **'What stays in the drawer'**
  String get shiftCloseNextFloatHelp;

  /// No description provided for @shiftCloseKeepCounting.
  ///
  /// In en, this message translates to:
  /// **'Keep counting'**
  String get shiftCloseKeepCounting;

  /// No description provided for @shiftCloseCommit.
  ///
  /// In en, this message translates to:
  /// **'Close and reconcile'**
  String get shiftCloseCommit;

  /// No description provided for @expensePayOutAction.
  ///
  /// In en, this message translates to:
  /// **'Pay out'**
  String get expensePayOutAction;

  /// No description provided for @expensePayOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay out from till'**
  String get expensePayOutTitle;

  /// No description provided for @expensePayOutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record money taken from the drawer.'**
  String get expensePayOutSubtitle;

  /// No description provided for @expenseAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (KSh)'**
  String get expenseAmountLabel;

  /// No description provided for @expenseCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get expenseCategoryLabel;

  /// No description provided for @expenseNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get expenseNoteLabel;

  /// No description provided for @expenseSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Record payout'**
  String get expenseSaveAction;

  /// No description provided for @expenseHistoryAction.
  ///
  /// In en, this message translates to:
  /// **'Expense history'**
  String get expenseHistoryAction;

  /// No description provided for @expenseHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expenseHistoryTitle;

  /// No description provided for @expenseHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No payouts recorded yet.'**
  String get expenseHistoryEmpty;

  /// No description provided for @expenseManagerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the owner or manager can view expenses.'**
  String get expenseManagerOnly;

  /// No description provided for @expenseHistoryTotal.
  ///
  /// In en, this message translates to:
  /// **'Total paid out'**
  String get expenseHistoryTotal;

  /// No description provided for @tillMovementAction.
  ///
  /// In en, this message translates to:
  /// **'Cash in/drop'**
  String get tillMovementAction;

  /// No description provided for @tillMovementTitle.
  ///
  /// In en, this message translates to:
  /// **'Cash in or drop'**
  String get tillMovementTitle;

  /// No description provided for @tillMovementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record cash entering or leaving this drawer.'**
  String get tillMovementSubtitle;

  /// No description provided for @tillMovementTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Movement'**
  String get tillMovementTypeLabel;

  /// No description provided for @tillCashInAction.
  ///
  /// In en, this message translates to:
  /// **'Cash in'**
  String get tillCashInAction;

  /// No description provided for @tillCashDropAction.
  ///
  /// In en, this message translates to:
  /// **'Cash drop'**
  String get tillCashDropAction;

  /// No description provided for @tillMovementSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Record movement'**
  String get tillMovementSaveAction;

  /// No description provided for @shiftCloseCommitting.
  ///
  /// In en, this message translates to:
  /// **'Closing'**
  String get shiftCloseCommitting;

  /// No description provided for @shiftCloseCountedMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter what is actually in the drawer.'**
  String get shiftCloseCountedMissing;

  /// No description provided for @shiftCloseFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t close the shift. Try again.'**
  String get shiftCloseFailed;

  /// No description provided for @shiftHistoryShiftCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 shift} other{{count} shifts}}'**
  String shiftHistoryShiftCount(num count);

  /// No description provided for @shiftHistoryOpener.
  ///
  /// In en, this message translates to:
  /// **'Opened with {amount}'**
  String shiftHistoryOpener(Object amount);

  /// No description provided for @shiftHistoryHiddenOne.
  ///
  /// In en, this message translates to:
  /// **'and 1 earlier shift not shown'**
  String get shiftHistoryHiddenOne;

  /// No description provided for @shiftHistoryHiddenMany.
  ///
  /// In en, this message translates to:
  /// **'and {count} earlier shifts not shown'**
  String shiftHistoryHiddenMany(Object count);

  /// No description provided for @shiftHistoryUnknownCashier.
  ///
  /// In en, this message translates to:
  /// **'Unknown cashier'**
  String get shiftHistoryUnknownCashier;

  /// No description provided for @shiftReconciliationsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 count} other{{count} counts}}'**
  String shiftReconciliationsCount(num count);

  /// No description provided for @shiftReconciliationsAllBalanced.
  ///
  /// In en, this message translates to:
  /// **'Every count on record balanced'**
  String get shiftReconciliationsAllBalanced;

  /// No description provided for @shiftReconciliationsDidNotBalance.
  ///
  /// In en, this message translates to:
  /// **'Did not balance'**
  String get shiftReconciliationsDidNotBalance;

  /// No description provided for @shiftReconciliationsAllBalancedChip.
  ///
  /// In en, this message translates to:
  /// **'All balanced'**
  String get shiftReconciliationsAllBalancedChip;

  /// No description provided for @shiftReconciliationsOutOfCount.
  ///
  /// In en, this message translates to:
  /// **'{bad} of {total}'**
  String shiftReconciliationsOutOfCount(Object bad, Object total);

  /// No description provided for @shiftReconciliationsNoneYet.
  ///
  /// In en, this message translates to:
  /// **'No drawer has been counted and reconciled yet.'**
  String get shiftReconciliationsNoneYet;

  /// No description provided for @shiftReconciliationsCountedOf.
  ///
  /// In en, this message translates to:
  /// **'Counted {counted} of {expected} expected'**
  String shiftReconciliationsCountedOf(Object counted, Object expected);

  /// No description provided for @shiftCountSave.
  ///
  /// In en, this message translates to:
  /// **'Save count'**
  String get shiftCountSave;

  /// No description provided for @shiftCountSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving the count'**
  String get shiftCountSaving;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navDashboardShort.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navDashboardShort;

  /// No description provided for @navSell.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get navSell;

  /// No description provided for @navSellShort.
  ///
  /// In en, this message translates to:
  /// **'Till'**
  String get navSellShort;

  /// No description provided for @navInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get navInventory;

  /// No description provided for @navInventoryShort.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get navInventoryShort;

  /// No description provided for @navAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get navAnalytics;

  /// No description provided for @navAnalyticsShort.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navAnalyticsShort;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navSettingsShort.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get navSettingsShort;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @navMoreShort.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMoreShort;

  /// No description provided for @navSupport.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get navSupport;

  /// No description provided for @navSupportShort.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get navSupportShort;

  /// No description provided for @navOpenBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get navOpenBusiness;

  /// No description provided for @navOpenBusinessShort.
  ///
  /// In en, this message translates to:
  /// **'Biz'**
  String get navOpenBusinessShort;

  /// No description provided for @shellRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get shellRoleOwner;

  /// No description provided for @shellAccountMenuLabel.
  ///
  /// In en, this message translates to:
  /// **'Account and sign out'**
  String get shellAccountMenuLabel;

  /// No description provided for @shellCreditMenuLabel.
  ///
  /// In en, this message translates to:
  /// **'Credit customers'**
  String get shellCreditMenuLabel;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your attention right now.'**
  String get notificationsEmpty;

  /// No description provided for @notificationsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Notifications are unavailable right now.'**
  String get notificationsLoadFailed;

  /// No description provided for @businessToolsMarketplace.
  ///
  /// In en, this message translates to:
  /// **'Business tools marketplace'**
  String get businessToolsMarketplace;

  /// No description provided for @marketplaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Business tools'**
  String get marketplaceTitle;

  /// No description provided for @marketplaceIntro.
  ///
  /// In en, this message translates to:
  /// **'Make your shop more powerful'**
  String get marketplaceIntro;

  /// No description provided for @marketplaceDescription.
  ///
  /// In en, this message translates to:
  /// **'Connect trusted tools for intelligence, reporting, people, money and customers. Your POS data stays yours.'**
  String get marketplaceDescription;

  /// No description provided for @marketplaceComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get marketplaceComingSoon;

  /// No description provided for @marketplaceStamp.
  ///
  /// In en, this message translates to:
  /// **'COMING SOON'**
  String get marketplaceStamp;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @shellSignOutTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get shellSignOutTooltip;

  /// No description provided for @shellSignedInAs.
  ///
  /// In en, this message translates to:
  /// **'{title}, signed in as {role}'**
  String shellSignedInAs(Object role, Object title);

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get notFoundTitle;

  /// No description provided for @notFoundHeading.
  ///
  /// In en, this message translates to:
  /// **'That link does not go anywhere'**
  String get notFoundHeading;

  /// No description provided for @notFoundBody.
  ///
  /// In en, this message translates to:
  /// **'It may be from an older version of the app.'**
  String get notFoundBody;

  /// No description provided for @notFoundPathLabel.
  ///
  /// In en, this message translates to:
  /// **'Requested path: {path}'**
  String notFoundPathLabel(Object path);

  /// No description provided for @notFoundAction.
  ///
  /// In en, this message translates to:
  /// **'Back to the till'**
  String get notFoundAction;

  /// No description provided for @databaseErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'This app could not open its data'**
  String get databaseErrorTitle;

  /// No description provided for @databaseErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing has been changed or deleted, but the app cannot read your inventory or sales right now.'**
  String get databaseErrorBody;

  /// No description provided for @databaseErrorAdvice.
  ///
  /// In en, this message translates to:
  /// **'Do not clear app data or uninstall; that can erase the only copy of your shop records. Try again, then copy diagnostics and contact support before restoring a backup.'**
  String get databaseErrorAdvice;

  /// No description provided for @databaseErrorRetryAction.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get databaseErrorRetryAction;

  /// No description provided for @databaseErrorShareAction.
  ///
  /// In en, this message translates to:
  /// **'Copy diagnostics'**
  String get databaseErrorShareAction;

  /// No description provided for @databaseErrorSharedMessage.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics copied. Send them to support.'**
  String get databaseErrorSharedMessage;

  /// No description provided for @configurationErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'This build is not configured'**
  String get configurationErrorTitle;

  /// No description provided for @configurationErrorBody.
  ///
  /// In en, this message translates to:
  /// **'The app cannot reach your shop\'s server, so it cannot issue KRA receipts, take M-Pesa payments or sync.'**
  String get configurationErrorBody;

  /// No description provided for @configurationNoticeBody.
  ///
  /// In en, this message translates to:
  /// **'This build has no server address, so KRA receipts, M-Pesa payments and syncing will not work. Selling, stock and reports work as usual, on this phone.'**
  String get configurationNoticeBody;

  /// No description provided for @configurationErrorAdvice.
  ///
  /// In en, this message translates to:
  /// **'This is a problem with how the app was built, not with your data. Your sales, stock and settings are safe on this phone.'**
  String get configurationErrorAdvice;

  /// No description provided for @configurationErrorDetail.
  ///
  /// In en, this message translates to:
  /// **'Technical detail: {detail}'**
  String configurationErrorDetail(Object detail);

  /// No description provided for @configurationErrorShareAction.
  ///
  /// In en, this message translates to:
  /// **'Copy the details'**
  String get configurationErrorShareAction;

  /// No description provided for @configurationErrorSharedMessage.
  ///
  /// In en, this message translates to:
  /// **'Details copied. Send them to whoever builds your app releases.'**
  String get configurationErrorSharedMessage;

  /// No description provided for @databaseErrorRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Still cannot open the data. Free some storage, then try again.'**
  String get databaseErrorRetryFailed;

  /// No description provided for @sellBrowseProductsAction.
  ///
  /// In en, this message translates to:
  /// **'Browse products'**
  String get sellBrowseProductsAction;

  /// No description provided for @sellCompleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Sale recorded'**
  String get sellCompleteTitle;

  /// No description provided for @sellCompleteFactPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get sellCompleteFactPaid;

  /// No description provided for @sellCompleteFactChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get sellCompleteFactChange;

  /// No description provided for @sellCompleteFactTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get sellCompleteFactTotal;

  /// No description provided for @sellCompletePaidCash.
  ///
  /// In en, this message translates to:
  /// **'Paid in cash'**
  String get sellCompletePaidCash;

  /// No description provided for @sellCompletePaidMpesa.
  ///
  /// In en, this message translates to:
  /// **'Paid by M-Pesa'**
  String get sellCompletePaidMpesa;

  /// No description provided for @sellCompletePaidCard.
  ///
  /// In en, this message translates to:
  /// **'Paid by card'**
  String get sellCompletePaidCard;

  /// No description provided for @sellCompletePaidBank.
  ///
  /// In en, this message translates to:
  /// **'Paid by bank transfer'**
  String get sellCompletePaidBank;

  /// No description provided for @sellCompletePaidMobileMoney.
  ///
  /// In en, this message translates to:
  /// **'Paid by mobile money'**
  String get sellCompletePaidMobileMoney;

  /// No description provided for @sellCompletePaidOtherGeneric.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get sellCompletePaidOtherGeneric;

  /// No description provided for @sellCompletePaidOther.
  ///
  /// In en, this message translates to:
  /// **'{method} - {amount}'**
  String sellCompletePaidOther(Object amount, Object method);

  /// No description provided for @sellCompleteNext.
  ///
  /// In en, this message translates to:
  /// **'Next sale'**
  String get sellCompleteNext;

  /// No description provided for @sellCompleteReceiptPending.
  ///
  /// In en, this message translates to:
  /// **'The receipt is still printing.'**
  String get sellCompleteReceiptPending;

  /// No description provided for @sellCartEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap products to add'**
  String get sellCartEmptyHint;

  /// No description provided for @sellCartEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Tap a product to add it, or scan its barcode. Nothing is charged until you press Charge.'**
  String get sellCartEmptyMessage;

  /// No description provided for @sellCartEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'The cart is empty'**
  String get sellCartEmptyTitle;

  /// No description provided for @sellCartTitle.
  ///
  /// In en, this message translates to:
  /// **'Cart'**
  String get sellCartTitle;

  /// No description provided for @sellTileStockCount.
  ///
  /// In en, this message translates to:
  /// **'{quantity} in stock'**
  String sellTileStockCount(Object quantity);

  /// No description provided for @sellTileNoVariants.
  ///
  /// In en, this message translates to:
  /// **'No variants yet'**
  String get sellTileNoVariants;

  /// No description provided for @sellTileFromPrice.
  ///
  /// In en, this message translates to:
  /// **'From {price}'**
  String sellTileFromPrice(Object price);

  /// No description provided for @sellTileSpokenProduct.
  ///
  /// In en, this message translates to:
  /// **'{name}, {price}, {stock}'**
  String sellTileSpokenProduct(Object name, Object price, Object stock);

  /// No description provided for @sellTileSpokenVariants.
  ///
  /// In en, this message translates to:
  /// **'{name}, from {price}, {variants}, {stock}'**
  String sellTileSpokenVariants(
      Object name, Object price, Object stock, Object variants);

  /// No description provided for @sellTileHintAddsToCart.
  ///
  /// In en, this message translates to:
  /// **'Adds it to the cart'**
  String get sellTileHintAddsToCart;

  /// No description provided for @sellTileHintChoosesVariant.
  ///
  /// In en, this message translates to:
  /// **'Opens the variants'**
  String get sellTileHintChoosesVariant;

  /// No description provided for @sellTileCartCount.
  ///
  /// In en, this message translates to:
  /// **'{count} in the cart'**
  String sellTileCartCount(Object count);

  /// No description provided for @sellCatalogueEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add products in Inventory and they can be sold here straight away.'**
  String get sellCatalogueEmptyMessage;

  /// No description provided for @sellCatalogueEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No products yet'**
  String get sellCatalogueEmptyTitle;

  /// No description provided for @sellCatalogueLoadFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Selling needs the catalogue. Nothing has been charged.'**
  String get sellCatalogueLoadFailedDetail;

  /// No description provided for @sellCatalogueLoadFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'The product catalogue could not be read.'**
  String get sellCatalogueLoadFailedMessage;

  /// No description provided for @sellCategorySpoken.
  ///
  /// In en, this message translates to:
  /// **'{category}, {count, plural, =1{1 product} other{{count} products}}'**
  String sellCategorySpoken(Object category, num count);

  /// No description provided for @sellChargingAmount.
  ///
  /// In en, this message translates to:
  /// **'Charging {amount}…'**
  String sellChargingAmount(Object amount);

  /// No description provided for @sellCheckAgainAction.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get sellCheckAgainAction;

  /// No description provided for @sellCheckAgainLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get sellCheckAgainLater;

  /// No description provided for @sellCheckingPayment.
  ///
  /// In en, this message translates to:
  /// **'Checking payment {reference}…'**
  String sellCheckingPayment(Object reference);

  /// No description provided for @sellCheckPhoneForStk.
  ///
  /// In en, this message translates to:
  /// **'Check phone {phone} for STK push'**
  String sellCheckPhoneForStk(Object phone);

  /// No description provided for @sellShowQrAction.
  ///
  /// In en, this message translates to:
  /// **'Show QR'**
  String get sellShowQrAction;

  /// No description provided for @sellScanWithMpesaApp.
  ///
  /// In en, this message translates to:
  /// **'Scan with the M-Pesa app to pay'**
  String get sellScanWithMpesaApp;

  /// No description provided for @sellChooseServingTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose serving · {product}'**
  String sellChooseServingTitle(Object product);

  /// No description provided for @sellClearFilterAction.
  ///
  /// In en, this message translates to:
  /// **'Clear the filter'**
  String get sellClearFilterAction;

  /// No description provided for @sellClearSearchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear product search'**
  String get sellClearSearchTooltip;

  /// No description provided for @sellCustomerNameOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer Name (optional)'**
  String get sellCustomerNameOptionalLabel;

  /// No description provided for @sellDecreaseItem.
  ///
  /// In en, this message translates to:
  /// **'Decrease {item}'**
  String sellDecreaseItem(Object item);

  /// No description provided for @sellDecreaseQuantityOf.
  ///
  /// In en, this message translates to:
  /// **'Decrease quantity of {item}'**
  String sellDecreaseQuantityOf(Object item);

  /// No description provided for @sellIncreaseItem.
  ///
  /// In en, this message translates to:
  /// **'Increase {item}'**
  String sellIncreaseItem(Object item);

  /// No description provided for @sellIncreaseQuantityOf.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity of {item}'**
  String sellIncreaseQuantityOf(Object item);

  /// No description provided for @sellMpesaPaymentSuccessful.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa payment successful. Sale recorded.'**
  String get sellMpesaPaymentSuccessful;

  /// No description provided for @sellMpesaPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa Payment'**
  String get sellMpesaPaymentTitle;

  /// No description provided for @sellNoMatchFilter.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches this filter'**
  String get sellNoMatchFilter;

  /// No description provided for @sellNoMatchInCategory.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches \"{query}\" in {category}'**
  String sellNoMatchInCategory(Object category, Object query);

  /// No description provided for @sellNoMatchMessage.
  ///
  /// In en, this message translates to:
  /// **'Try a shorter name, or clear the filter to see everything in the catalogue.'**
  String get sellNoMatchMessage;

  /// No description provided for @sellNoMatchQuery.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches \"{query}\"'**
  String sellNoMatchQuery(Object query);

  /// No description provided for @sellNoVariantsYetTitle.
  ///
  /// In en, this message translates to:
  /// **'{product} has no variants yet'**
  String sellNoVariantsYetTitle(Object product);

  /// No description provided for @sellNothingInCategoryYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing in {category} yet'**
  String sellNothingInCategoryYet(Object category);

  /// No description provided for @sellOfflinePaymentAction.
  ///
  /// In en, this message translates to:
  /// **'Offline payment'**
  String get sellOfflinePaymentAction;

  /// No description provided for @sellOfflinePaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Record offline payment'**
  String get sellOfflinePaymentTitle;

  /// No description provided for @sellOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get sellOutOfStock;

  /// No description provided for @sellPayAction.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get sellPayAction;

  /// No description provided for @sellPayByMethod.
  ///
  /// In en, this message translates to:
  /// **'Pay by {method}'**
  String sellPayByMethod(Object method);

  /// No description provided for @sellPaymentMethodLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get sellPaymentMethodLabel;

  /// No description provided for @sellPaymentReceivedSaleRecorded.
  ///
  /// In en, this message translates to:
  /// **'Payment {reference} was received. The sale is now recorded.'**
  String sellPaymentReceivedSaleRecorded(Object reference);

  /// No description provided for @sellPaymentUnconfirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment still unconfirmed'**
  String get sellPaymentUnconfirmedTitle;

  /// No description provided for @sellPhoneNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get sellPhoneNumberLabel;

  /// No description provided for @sellProcessingMpesaTitle.
  ///
  /// In en, this message translates to:
  /// **'Processing M-Pesa Payment'**
  String get sellProcessingMpesaTitle;

  /// No description provided for @sellReceiptDidNotPrint.
  ///
  /// In en, this message translates to:
  /// **'The sale is recorded, but the receipt did not print.'**
  String get sellReceiptDidNotPrint;

  /// No description provided for @sellRecordSaleAction.
  ///
  /// In en, this message translates to:
  /// **'Record sale'**
  String get sellRecordSaleAction;

  /// No description provided for @sellReferenceDeclined.
  ///
  /// In en, this message translates to:
  /// **'Reference {reference} was declined. Safe to retry.'**
  String sellReferenceDeclined(Object reference);

  /// No description provided for @sellReferenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Reference (optional)'**
  String get sellReferenceLabel;

  /// No description provided for @sellReferenceValue.
  ///
  /// In en, this message translates to:
  /// **'Reference: {reference}'**
  String sellReferenceValue(Object reference);

  /// No description provided for @sellReloadCatalogueAction.
  ///
  /// In en, this message translates to:
  /// **'Reload the catalogue'**
  String get sellReloadCatalogueAction;

  /// No description provided for @sellRemoveItem.
  ///
  /// In en, this message translates to:
  /// **'Remove {item}'**
  String sellRemoveItem(Object item);

  /// No description provided for @sellRemoveLineFromCart.
  ///
  /// In en, this message translates to:
  /// **'Remove {item} from the cart'**
  String sellRemoveLineFromCart(Object item);

  /// No description provided for @sellSaleNotRecordedNothingCharged.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t record the sale. No payment was sent. Check stock and try again.'**
  String get sellSaleNotRecordedNothingCharged;

  /// No description provided for @sellCostPoolUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sale not recorded. The linked cost pool does not have enough remaining cost. Check its balance, then try again.'**
  String get sellCostPoolUnavailable;

  /// No description provided for @sellCostPoolNeedsUnitCost.
  ///
  /// In en, this message translates to:
  /// **'Add a unit cost to this item before selling it through its linked cost pool.'**
  String get sellCostPoolNeedsUnitCost;

  /// No description provided for @sellItemNeedsCost.
  ///
  /// In en, this message translates to:
  /// **'Add a cost to {item} before selling it in this profile.'**
  String sellItemNeedsCost(Object item);

  /// No description provided for @sellTileCostPoolBalance.
  ///
  /// In en, this message translates to:
  /// **'Cost group available: {amount}'**
  String sellTileCostPoolBalance(Object amount);

  /// No description provided for @sellTileStockAndCostPool.
  ///
  /// In en, this message translates to:
  /// **'{quantity} in stock · cost group {amount}'**
  String sellTileStockAndCostPool(Object amount, Object quantity);

  /// No description provided for @sellSaleTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Sale total: {amount}'**
  String sellSaleTotalLabel(Object amount);

  /// No description provided for @sellScanBarcode.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get sellScanBarcode;

  /// No description provided for @sellScanCameraHint.
  ///
  /// In en, this message translates to:
  /// **'Adds one scanned product to the cart as a full bottle'**
  String get sellScanCameraHint;

  /// No description provided for @sellScanCameraLabel.
  ///
  /// In en, this message translates to:
  /// **'Scan a barcode with the camera'**
  String get sellScanCameraLabel;

  /// No description provided for @sellScanCameraError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the camera scanner. Try scanning with the hardware scanner, or pick the product by name.'**
  String get sellScanCameraError;

  /// No description provided for @sellPhoneNumberHint.
  ///
  /// In en, this message translates to:
  /// **'0712345678'**
  String get sellPhoneNumberHint;

  /// No description provided for @sellScanNoProductBarcode.
  ///
  /// In en, this message translates to:
  /// **'No product carries that barcode. Add it in Inventory — on the product or on one of its variants — or pick the product by name.'**
  String get sellScanNoProductBarcode;

  /// No description provided for @sellSearchNameOrCategory.
  ///
  /// In en, this message translates to:
  /// **'Name or category'**
  String get sellSearchNameOrCategory;

  /// No description provided for @sellSearchProducts.
  ///
  /// In en, this message translates to:
  /// **'Search products'**
  String get sellSearchProducts;

  /// No description provided for @sellCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All drinks'**
  String get sellCategoryAll;

  /// No description provided for @sellShotsSection.
  ///
  /// In en, this message translates to:
  /// **'Cups'**
  String get sellShotsSection;

  /// No description provided for @sellVariantCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 variant} other{{count} variants}}'**
  String sellVariantCount(num count);

  /// No description provided for @sellCartItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String sellCartItemCount(num count);

  /// No description provided for @inventoryAddAnotherVariant.
  ///
  /// In en, this message translates to:
  /// **'Add another variant'**
  String get inventoryAddAnotherVariant;

  /// No description provided for @inventoryAddBarcode.
  ///
  /// In en, this message translates to:
  /// **'Add a barcode'**
  String get inventoryAddBarcode;

  /// No description provided for @inventoryAddFirstVariant.
  ///
  /// In en, this message translates to:
  /// **'Add its first variant'**
  String get inventoryAddFirstVariant;

  /// No description provided for @inventoryAddProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get inventoryAddProduct;

  /// No description provided for @inventoryManualRestock.
  ///
  /// In en, this message translates to:
  /// **'Restock manually'**
  String get inventoryManualRestock;

  /// No description provided for @inventoryPackagedStock.
  ///
  /// In en, this message translates to:
  /// **'Packaged stock'**
  String get inventoryPackagedStock;

  /// No description provided for @inventoryPackagedStockDetail.
  ///
  /// In en, this message translates to:
  /// **'Bottles, cans and units'**
  String get inventoryPackagedStockDetail;

  /// No description provided for @inventoryTankInventory.
  ///
  /// In en, this message translates to:
  /// **'Tank inventory'**
  String get inventoryTankInventory;

  /// No description provided for @inventoryTankInventoryDetail.
  ///
  /// In en, this message translates to:
  /// **'Bulk liquid and containers'**
  String get inventoryTankInventoryDetail;

  /// No description provided for @settingsCreditSection.
  ///
  /// In en, this message translates to:
  /// **'Credit sales'**
  String get settingsCreditSection;

  /// No description provided for @settingsCreditOffSummary.
  ///
  /// In en, this message translates to:
  /// **'Off — on-account sales are not offered.'**
  String get settingsCreditOffSummary;

  /// No description provided for @settingsCreditOnSummary.
  ///
  /// In en, this message translates to:
  /// **'On — default limit {limit}.'**
  String settingsCreditOnSummary(Object limit);

  /// No description provided for @settingsCreditEnabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Allow sales on account'**
  String get settingsCreditEnabledLabel;

  /// No description provided for @settingsCreditDefaultLimitLabel.
  ///
  /// In en, this message translates to:
  /// **'Default credit limit (KSh)'**
  String get settingsCreditDefaultLimitLabel;

  /// No description provided for @settingsCreditLimitModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Over-limit sales'**
  String get settingsCreditLimitModeLabel;

  /// No description provided for @settingsCreditLimitBlock.
  ///
  /// In en, this message translates to:
  /// **'Require manager approval'**
  String get settingsCreditLimitBlock;

  /// No description provided for @settingsCreditLimitWarn.
  ///
  /// In en, this message translates to:
  /// **'Warn, then allow'**
  String get settingsCreditLimitWarn;

  /// No description provided for @settingsCreditCashiersLabel.
  ///
  /// In en, this message translates to:
  /// **'Allow cashiers to sell on account'**
  String get settingsCreditCashiersLabel;

  /// No description provided for @settingsCreditReminderLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment reminder message'**
  String get settingsCreditReminderLabel;

  /// No description provided for @settingsCreditReminderHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the default reminder.'**
  String get settingsCreditReminderHelper;

  /// No description provided for @settingsCreditSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save credit settings'**
  String get settingsCreditSaveAction;

  /// No description provided for @settingsCreditInvalidLimit.
  ///
  /// In en, this message translates to:
  /// **'Enter a limit of 0 or more.'**
  String get settingsCreditInvalidLimit;

  /// No description provided for @settingsCreditSaved.
  ///
  /// In en, this message translates to:
  /// **'Credit settings saved.'**
  String get settingsCreditSaved;

  /// No description provided for @inventoryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No products yet'**
  String get inventoryEmptyTitle;

  /// No description provided for @inventoryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add your first product to start tracking stock and sales.'**
  String get inventoryEmptyBody;

  /// No description provided for @inventoryAddVariantsFirst.
  ///
  /// In en, this message translates to:
  /// **'Add {name}\'s variants first — its stock is their total.'**
  String inventoryAddVariantsFirst(Object name);

  /// No description provided for @inventoryAdjustAction.
  ///
  /// In en, this message translates to:
  /// **'Adjust stock'**
  String get inventoryAdjustAction;

  /// No description provided for @inventoryAdjustStockFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t adjust stock. Try again.'**
  String get inventoryAdjustStockFailed;

  /// No description provided for @inventoryAdjustStockTitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust stock — {name}'**
  String inventoryAdjustStockTitle(Object name);

  /// No description provided for @inventoryBarcodeHint.
  ///
  /// In en, this message translates to:
  /// **'6001234567892'**
  String get inventoryBarcodeHint;

  /// No description provided for @inventoryBarcodeOnOtherProduct.
  ///
  /// In en, this message translates to:
  /// **'That barcode is already on another product.'**
  String get inventoryBarcodeOnOtherProduct;

  /// No description provided for @inventoryBarcodesHelp.
  ///
  /// In en, this message translates to:
  /// **'A code on the product adds the whole product. A code on a variant — entered in that variant\'s own form — adds that variant, at its price and from its stock. Each code can only ever resolve to one of them.'**
  String get inventoryBarcodesHelp;

  /// No description provided for @inventoryBarcodesSection.
  ///
  /// In en, this message translates to:
  /// **'Barcodes'**
  String get inventoryBarcodesSection;

  /// No description provided for @inventoryChooseVariantTitle.
  ///
  /// In en, this message translates to:
  /// **'Which variant? · {name}'**
  String inventoryChooseVariantTitle(Object name);

  /// No description provided for @inventoryDefaultCategory.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get inventoryDefaultCategory;

  /// No description provided for @inventoryDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get inventoryDeleteAction;

  /// No description provided for @inventoryDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from inventory? Its past sales stay on record.'**
  String inventoryDeleteMessage(Object name);

  /// No description provided for @inventoryDeactivatedProduct.
  ///
  /// In en, this message translates to:
  /// **'deactivated {name}'**
  String inventoryDeactivatedProduct(Object name);

  /// No description provided for @inventoryDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete product?'**
  String get inventoryDeleteTitle;

  /// No description provided for @inventoryDeltaLabel.
  ///
  /// In en, this message translates to:
  /// **'Change (+50 restock, -2 breakage)'**
  String get inventoryDeltaLabel;

  /// No description provided for @inventoryEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get inventoryEditAction;

  /// No description provided for @inventoryActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Product actions'**
  String get inventoryActionsTooltip;

  /// No description provided for @inventoryEditProduct.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get inventoryEditProduct;

  /// No description provided for @inventoryExciseStampField.
  ///
  /// In en, this message translates to:
  /// **'Excise stamp batch (optional)'**
  String get inventoryExciseStampField;

  /// No description provided for @inventoryFieldCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get inventoryFieldCategory;

  /// No description provided for @inventoryFieldCostPrice.
  ///
  /// In en, this message translates to:
  /// **'Cost price'**
  String get inventoryFieldCostPrice;

  /// No description provided for @inventoryFieldHalfPrice.
  ///
  /// In en, this message translates to:
  /// **'Half price'**
  String get inventoryFieldHalfPrice;

  /// No description provided for @inventoryFieldHalfPriceOptional.
  ///
  /// In en, this message translates to:
  /// **'Half price (optional)'**
  String get inventoryFieldHalfPriceOptional;

  /// No description provided for @inventoryFieldHalfPriceHelper.
  ///
  /// In en, this message translates to:
  /// **'Only products with a half price are sold in halves. Leave it empty and the till will not offer a half.'**
  String get inventoryFieldHalfPriceHelper;

  /// No description provided for @inventoryFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get inventoryFieldName;

  /// No description provided for @inventoryFieldQuarterPrice.
  ///
  /// In en, this message translates to:
  /// **'Quarter price'**
  String get inventoryFieldQuarterPrice;

  /// No description provided for @inventoryFieldQuarterPriceOptional.
  ///
  /// In en, this message translates to:
  /// **'Quarter price (optional)'**
  String get inventoryFieldQuarterPriceOptional;

  /// No description provided for @inventoryFieldQuarterPriceHelper.
  ///
  /// In en, this message translates to:
  /// **'Only products with a quarter price are sold in quarters. Leave it empty and the till will not offer a quarter.'**
  String get inventoryFieldQuarterPriceHelper;

  /// No description provided for @inventoryPhotoSection.
  ///
  /// In en, this message translates to:
  /// **'Photograph'**
  String get inventoryPhotoSection;

  /// No description provided for @inventoryPhotoHelp.
  ///
  /// In en, this message translates to:
  /// **'Shown on the till so a cashier can match the shelf. Not shown anywhere else in the app.'**
  String get inventoryPhotoHelp;

  /// No description provided for @inventoryPhotoFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get inventoryPhotoFromGallery;

  /// No description provided for @inventoryPhotoFromCamera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get inventoryPhotoFromCamera;

  /// No description provided for @inventoryPhotoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a photograph'**
  String get inventoryPhotoAdd;

  /// No description provided for @inventoryPhotoRemovedNote.
  ///
  /// In en, this message translates to:
  /// **'The photograph will be removed when you save.'**
  String get inventoryPhotoRemovedNote;

  /// No description provided for @inventoryPhotoChange.
  ///
  /// In en, this message translates to:
  /// **'Change photograph'**
  String get inventoryPhotoChange;

  /// No description provided for @inventoryPhotoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove photograph'**
  String get inventoryPhotoRemove;

  /// No description provided for @inventoryPhotoAddFailed.
  ///
  /// In en, this message translates to:
  /// **'The photograph could not be saved. Check the phone has storage space free, then try again.'**
  String get inventoryPhotoAddFailed;

  /// No description provided for @inventoryPhotoRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'The photograph could not be removed. Try again.'**
  String get inventoryPhotoRemoveFailed;

  /// No description provided for @inventoryFieldReorderLevel.
  ///
  /// In en, this message translates to:
  /// **'Reorder level'**
  String get inventoryFieldReorderLevel;

  /// No description provided for @inventoryFieldSellPrice.
  ///
  /// In en, this message translates to:
  /// **'Sell price'**
  String get inventoryFieldSellPrice;

  /// No description provided for @inventoryFieldSizeMl.
  ///
  /// In en, this message translates to:
  /// **'Size (ml)'**
  String get inventoryFieldSizeMl;

  /// No description provided for @inventoryFieldSizeMlHelper.
  ///
  /// In en, this message translates to:
  /// **'Bottle, keg or tank — 330, 500, 50000'**
  String get inventoryFieldSizeMlHelper;

  /// No description provided for @productUnitPickerLabel.
  ///
  /// In en, this message translates to:
  /// **'How this product is measured'**
  String get productUnitPickerLabel;

  /// No description provided for @productUnitEach.
  ///
  /// In en, this message translates to:
  /// **'Counted'**
  String get productUnitEach;

  /// No description provided for @productUnitLitre.
  ///
  /// In en, this message translates to:
  /// **'By the litre'**
  String get productUnitLitre;

  /// No description provided for @productUnitMillilitre.
  ///
  /// In en, this message translates to:
  /// **'By the millilitre'**
  String get productUnitMillilitre;

  /// No description provided for @productUnitCup.
  ///
  /// In en, this message translates to:
  /// **'By the cup'**
  String get productUnitCup;

  /// No description provided for @productSizeLabelLitre.
  ///
  /// In en, this message translates to:
  /// **'How many ml one litre holds'**
  String get productSizeLabelLitre;

  /// No description provided for @productSizeLabelMillilitre.
  ///
  /// In en, this message translates to:
  /// **'How many ml one unit holds'**
  String get productSizeLabelMillilitre;

  /// No description provided for @productSizeLabelCup.
  ///
  /// In en, this message translates to:
  /// **'How many ml one cup holds'**
  String get productSizeLabelCup;

  /// No description provided for @productUnitCupPourHint.
  ///
  /// In en, this message translates to:
  /// **'Cups are poured from a bigger container: add that container, then configure its cups in Inventory.'**
  String get productUnitCupPourHint;

  /// No description provided for @inventoryFieldStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get inventoryFieldStock;

  /// No description provided for @inventoryFieldStockQty.
  ///
  /// In en, this message translates to:
  /// **'Stock qty'**
  String get inventoryFieldStockQty;

  /// No description provided for @inventoryFieldStockQtyUnit.
  ///
  /// In en, this message translates to:
  /// **'Stock qty ({unit})'**
  String inventoryFieldStockQtyUnit(Object unit);

  /// No description provided for @inventoryFieldReorderLevelUnit.
  ///
  /// In en, this message translates to:
  /// **'Reorder level ({unit})'**
  String inventoryFieldReorderLevelUnit(Object unit);

  /// No description provided for @unitSuffixEach.
  ///
  /// In en, this message translates to:
  /// **'items'**
  String get unitSuffixEach;

  /// No description provided for @unitSuffixLitre.
  ///
  /// In en, this message translates to:
  /// **'L'**
  String get unitSuffixLitre;

  /// No description provided for @unitSuffixMillilitre.
  ///
  /// In en, this message translates to:
  /// **'ml'**
  String get unitSuffixMillilitre;

  /// No description provided for @unitSuffixCup.
  ///
  /// In en, this message translates to:
  /// **'cups'**
  String get unitSuffixCup;

  /// No description provided for @unitSuffixKilogram.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get unitSuffixKilogram;

  /// No description provided for @unitSuffixPack.
  ///
  /// In en, this message translates to:
  /// **'pk'**
  String get unitSuffixPack;

  /// No description provided for @unitSuffixCarton.
  ///
  /// In en, this message translates to:
  /// **'ctn'**
  String get unitSuffixCarton;

  /// No description provided for @inventoryFieldTotalStock.
  ///
  /// In en, this message translates to:
  /// **'Total stock (from variants)'**
  String get inventoryFieldTotalStock;

  /// No description provided for @inventoryGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get inventoryGoBack;

  /// No description provided for @inventoryLowStockLimitTitle.
  ///
  /// In en, this message translates to:
  /// **'Low stock limit'**
  String get inventoryLowStockLimitTitle;

  /// No description provided for @inventoryLowStockLimitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every product warns below {limit}. Tap to change.'**
  String inventoryLowStockLimitSubtitle(Object limit);

  /// No description provided for @inventoryLowStockLimitAudit.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No products} =1{1 product} other{{count} products}} low-stock limit set to {limit}'**
  String inventoryLowStockLimitAudit(num count, Object limit);

  /// No description provided for @inventoryLowStockLimitApplied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No products to set} =1{1 product now warns below {limit}} other{{count} products now warn below {limit}}}'**
  String inventoryLowStockLimitApplied(num count, Object limit);

  /// No description provided for @importsTitle.
  ///
  /// In en, this message translates to:
  /// **'Import problems'**
  String get importsTitle;

  /// No description provided for @importsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing waiting on you'**
  String get importsEmptyTitle;

  /// No description provided for @importsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Every row from the last import was either written or answered. Import a spreadsheet to add stock in bulk.'**
  String get importsEmptyMessage;

  /// No description provided for @importsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the import list. Try again; if it keeps happening, contact support.'**
  String get importsLoadFailed;

  /// No description provided for @importsCompleteAction.
  ///
  /// In en, this message translates to:
  /// **'Fill in what\'s missing'**
  String get importsCompleteAction;

  /// No description provided for @importsCompleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Finish this row'**
  String get importsCompleteTitle;

  /// No description provided for @importsPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'This price'**
  String get importsPriceLabel;

  /// No description provided for @importSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'That row could not be saved. Try again; if it keeps happening, contact support.'**
  String get importSaveFailed;

  /// No description provided for @inventoryLowPriceMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} would sell at a loss (KSh {price} vs cost KSh {cost}). Save anyway?'**
  String inventoryLowPriceMessage(Object cost, Object name, Object price);

  /// No description provided for @inventoryLowPriceTitle.
  ///
  /// In en, this message translates to:
  /// **'Sell price is below cost'**
  String get inventoryLowPriceTitle;

  /// No description provided for @inventoryInStock.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get inventoryInStock;

  /// No description provided for @inventoryLowStock.
  ///
  /// In en, this message translates to:
  /// **'low stock'**
  String get inventoryLowStock;

  /// No description provided for @inventoryOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get inventoryOutOfStock;

  /// No description provided for @inventoryNewVariantName.
  ///
  /// In en, this message translates to:
  /// **'New variant'**
  String get inventoryNewVariantName;

  /// No description provided for @inventoryNoBarcodesYet.
  ///
  /// In en, this message translates to:
  /// **'No barcodes yet — this product is sold by name only.'**
  String get inventoryNoBarcodesYet;

  /// No description provided for @inventoryNoVariantsYet.
  ///
  /// In en, this message translates to:
  /// **'no variants yet'**
  String get inventoryNoVariantsYet;

  /// No description provided for @inventoryReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get inventoryReasonLabel;

  /// No description provided for @inventoryRemoveAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get inventoryRemoveAction;

  /// No description provided for @inventoryRemoveVariantBarcodeFreed.
  ///
  /// In en, this message translates to:
  /// **'Its barcode is freed so another variant can use it. Sales already recorded keep the name they were sold under.'**
  String get inventoryRemoveVariantBarcodeFreed;

  /// No description provided for @inventoryRemoveVariantStopsSelling.
  ///
  /// In en, this message translates to:
  /// **'It stops being offered at the till. Sales already recorded keep the name they were sold under.'**
  String get inventoryRemoveVariantStopsSelling;

  /// No description provided for @inventoryRemoveVariantTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String inventoryRemoveVariantTitle(Object name);

  /// No description provided for @inventorySaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get inventorySaveAction;

  /// No description provided for @inventorySaveAnyway.
  ///
  /// In en, this message translates to:
  /// **'Save anyway'**
  String get inventorySaveAnyway;

  /// No description provided for @inventorySaveBeforeBarcode.
  ///
  /// In en, this message translates to:
  /// **'Save the product first, then add its barcode(s).'**
  String get inventorySaveBeforeBarcode;

  /// No description provided for @inventorySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save — check the phone has storage space free, then try again.'**
  String get inventorySaveFailed;

  /// No description provided for @inventorySaveProductAndVariants.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Save product} =1{Save product and 1 variant} other{Save product and {count} variants}}'**
  String inventorySaveProductAndVariants(num count);

  /// No description provided for @inventoryServingsSpoken.
  ///
  /// In en, this message translates to:
  /// **'Servings. Fixed-size servings of any drink in your inventory.'**
  String get inventoryServingsSpoken;

  /// No description provided for @inventoryServingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Servings'**
  String get inventoryServingsTitle;

  /// No description provided for @inventorySizeSuggestionsSpoken.
  ///
  /// In en, this message translates to:
  /// **'Sizes you have used before'**
  String get inventorySizeSuggestionsSpoken;

  /// No description provided for @inventorySoldAsVariants.
  ///
  /// In en, this message translates to:
  /// **'Sold as variants'**
  String get inventorySoldAsVariants;

  /// No description provided for @inventorySoldAsVariantsOffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'For Dark and Regular, or a big cup and a small cup, at different prices'**
  String get inventorySoldAsVariantsOffSubtitle;

  /// No description provided for @inventorySoldAsVariantsOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The till offers Dark, Regular, Big cup… instead of the whole product'**
  String get inventorySoldAsVariantsOnSubtitle;

  /// No description provided for @inventoryStockCannotGoBelowZero.
  ///
  /// In en, this message translates to:
  /// **'Stock cannot go below zero. Check the current quantity and try again.'**
  String get inventoryStockCannotGoBelowZero;

  /// No description provided for @inventoryStockSavedLocally.
  ///
  /// In en, this message translates to:
  /// **'Stock updated on this till. The online count will catch up on the next sync.'**
  String get inventoryStockSavedLocally;

  /// No description provided for @inventoryStockUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Stock update failed. Refresh the inventory and try again.'**
  String get inventoryStockUpdateFailed;

  /// No description provided for @inventoryThisProduct.
  ///
  /// In en, this message translates to:
  /// **'This product'**
  String get inventoryThisProduct;

  /// No description provided for @inventoryUnnamedVariant.
  ///
  /// In en, this message translates to:
  /// **'Give every variant a name — one of them has none (position {position}).'**
  String inventoryUnnamedVariant(Object position);

  /// No description provided for @inventoryVariantStockNow.
  ///
  /// In en, this message translates to:
  /// **'{name} is now {count} in stock.'**
  String inventoryVariantStockNow(Object count, Object name);

  /// No description provided for @inventoryVariantsSection.
  ///
  /// In en, this message translates to:
  /// **'Variants'**
  String get inventoryVariantsSection;

  /// No description provided for @settingsAddShopOnDeviceAction.
  ///
  /// In en, this message translates to:
  /// **'Add another shop on this device'**
  String get settingsAddShopOnDeviceAction;

  /// No description provided for @settingsAddShopTitle.
  ///
  /// In en, this message translates to:
  /// **'Add another shop'**
  String get settingsAddShopTitle;

  /// No description provided for @settingsAddStaffAction.
  ///
  /// In en, this message translates to:
  /// **'Add staff'**
  String get settingsAddStaffAction;

  /// No description provided for @settingsAutoBackupSync.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup and online sync'**
  String get settingsAutoBackupSync;

  /// No description provided for @settingsAutoBackupSyncDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Shop records, including Business details, sync to your operational shop account. This does not enable commercial contribution.'**
  String get settingsAutoBackupSyncDisclosure;

  /// No description provided for @settingsBackupSection.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get settingsBackupSection;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get profileTitle;

  /// No description provided for @profileNoAccountYet.
  ///
  /// In en, this message translates to:
  /// **'No account is set up yet.'**
  String get profileNoAccountYet;

  /// No description provided for @profileEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get profileEditAction;

  /// No description provided for @profileEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit your details'**
  String get profileEditTitle;

  /// No description provided for @profileEditNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get profileEditNameLabel;

  /// No description provided for @profileEditNameHelp.
  ///
  /// In en, this message translates to:
  /// **'Shown on the till and on the receipts.'**
  String get profileEditNameHelp;

  /// No description provided for @profileEditShopNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Shop name'**
  String get profileEditShopNameLabel;

  /// No description provided for @profileEditEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get profileEditEmailLabel;

  /// No description provided for @profileEditEmailHelp.
  ///
  /// In en, this message translates to:
  /// **'Where PIN-recovery and verification codes are sent.'**
  String get profileEditEmailHelp;

  /// No description provided for @profileEditEmailWarning.
  ///
  /// In en, this message translates to:
  /// **'Changing the email moves where recovery codes are sent. A new address has to be verified before it can be used to recover the PIN, and until it is, keep the old one working.'**
  String get profileEditEmailWarning;

  /// No description provided for @profileEditSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get profileEditSave;

  /// No description provided for @profileEditSaved.
  ///
  /// In en, this message translates to:
  /// **'Your details were saved.'**
  String get profileEditSaved;

  /// No description provided for @profileEditFailed.
  ///
  /// In en, this message translates to:
  /// **'Your details could not be saved. Nothing was changed.'**
  String get profileEditFailed;

  /// No description provided for @profilePhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Photograph'**
  String get profilePhotoLabel;

  /// No description provided for @profilePhotoHelp.
  ///
  /// In en, this message translates to:
  /// **'Shown next to your name. Pick one from the gallery or take a photo.'**
  String get profilePhotoHelp;

  /// No description provided for @profilePhotoChange.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get profilePhotoChange;

  /// No description provided for @profilePhotoSaved.
  ///
  /// In en, this message translates to:
  /// **'Photograph saved.'**
  String get profilePhotoSaved;

  /// No description provided for @profileEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get profileEmailLabel;

  /// No description provided for @profileVerifiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get profileVerifiedLabel;

  /// No description provided for @profileVerifiedYes.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get profileVerifiedYes;

  /// No description provided for @profileVerifiedNo.
  ///
  /// In en, this message translates to:
  /// **'Not verified yet'**
  String get profileVerifiedNo;

  /// No description provided for @profileSinceLabel.
  ///
  /// In en, this message translates to:
  /// **'Selling since'**
  String get profileSinceLabel;

  /// No description provided for @profileShopLabel.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get profileShopLabel;

  /// No description provided for @profileBackToSettings.
  ///
  /// In en, this message translates to:
  /// **'Back to settings'**
  String get profileBackToSettings;

  /// No description provided for @statusDeletionPending.
  ///
  /// In en, this message translates to:
  /// **'Your online account could not be deleted yet. It will be deleted the next time this till can reach the server.'**
  String get statusDeletionPending;

  /// No description provided for @statusBackupOverdue.
  ///
  /// In en, this message translates to:
  /// **'This phone has not been backed up for a while.'**
  String get statusBackupOverdue;

  /// No description provided for @statusOffline.
  ///
  /// In en, this message translates to:
  /// **'This till is offline. Sales are still being recorded.'**
  String get statusOffline;

  /// No description provided for @statusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Checking the server connection.'**
  String get statusConnecting;

  /// No description provided for @statusOnline.
  ///
  /// In en, this message translates to:
  /// **'Online - connected to the server.'**
  String get statusOnline;

  /// No description provided for @importRepairedTitle.
  ///
  /// In en, this message translates to:
  /// **'Row repaired'**
  String get importRepairedTitle;

  /// No description provided for @importRepairFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The row was not repaired'**
  String get importRepairFailedTitle;

  /// No description provided for @profileEditSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Details saved'**
  String get profileEditSavedTitle;

  /// No description provided for @profileEditFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The details were not saved'**
  String get profileEditFailedTitle;

  /// No description provided for @inventoryProductSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Product saved'**
  String get inventoryProductSavedTitle;

  /// No description provided for @inventoryProductUpdatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Product updated'**
  String get inventoryProductUpdatedTitle;

  /// No description provided for @inventoryStockSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Stock updated'**
  String get inventoryStockSavedTitle;

  /// No description provided for @settingsBackupsErasedTitle.
  ///
  /// In en, this message translates to:
  /// **'Backups erased'**
  String get settingsBackupsErasedTitle;

  /// No description provided for @settingsBackupsEraseFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Some backups could not be erased'**
  String get settingsBackupsEraseFailedTitle;

  /// No description provided for @settingsMpesaUpdateFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The setting was not saved'**
  String get settingsMpesaUpdateFailedTitle;

  /// No description provided for @settingsIdentityVerifiedTitle.
  ///
  /// In en, this message translates to:
  /// **'Identity verified'**
  String get settingsIdentityVerifiedTitle;

  /// No description provided for @settingsSyncDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync finished'**
  String get settingsSyncDoneTitle;

  /// No description provided for @settingsSyncFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync did not complete'**
  String get settingsSyncFailedTitle;

  /// No description provided for @settingsStaffSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'{role} saved'**
  String settingsStaffSavedTitle(Object role);

  /// No description provided for @settingsStaffSaveFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not save staff member'**
  String get settingsStaffSaveFailedTitle;

  /// No description provided for @settingsStaffRemovedTitle.
  ///
  /// In en, this message translates to:
  /// **'{role} removed'**
  String settingsStaffRemovedTitle(Object role);

  /// No description provided for @settingsStaffRemoveFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not remove staff member'**
  String get settingsStaffRemoveFailedTitle;

  /// No description provided for @settingsPinResetTitle.
  ///
  /// In en, this message translates to:
  /// **'PIN reset'**
  String get settingsPinResetTitle;

  /// No description provided for @settingsBackupDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup made'**
  String get settingsBackupDoneTitle;

  /// No description provided for @settingsBackupDone.
  ///
  /// In en, this message translates to:
  /// **'The encrypted backup was made and is ready to share.'**
  String get settingsBackupDone;

  /// No description provided for @settingsBackupFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The backup failed'**
  String get settingsBackupFailedTitle;

  /// No description provided for @settingsBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be made. The data on this phone is unchanged, and nothing was shared.'**
  String get settingsBackupFailed;

  /// No description provided for @settingsExportDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Export ready'**
  String get settingsExportDoneTitle;

  /// No description provided for @settingsExportEncryptedDone.
  ///
  /// In en, this message translates to:
  /// **'The encrypted backup file is ready to share.'**
  String get settingsExportEncryptedDone;

  /// No description provided for @settingsExportInventoryDone.
  ///
  /// In en, this message translates to:
  /// **'The inventory workbook is ready to share.'**
  String get settingsExportInventoryDone;

  /// No description provided for @settingsExportFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The export failed'**
  String get settingsExportFailedTitle;

  /// No description provided for @settingsExportFailed.
  ///
  /// In en, this message translates to:
  /// **'The file could not be made. Nothing was shared.'**
  String get settingsExportFailed;

  /// No description provided for @settingsRestoreDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get settingsRestoreDoneTitle;

  /// No description provided for @settingsRestoreFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The backup was not restored'**
  String get settingsRestoreFailedTitle;

  /// No description provided for @settingsImportDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Import complete'**
  String get settingsImportDoneTitle;

  /// No description provided for @settingsImportFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The import failed'**
  String get settingsImportFailedTitle;

  /// No description provided for @settingsUpdateFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The update was not installed'**
  String get settingsUpdateFailedTitle;

  /// No description provided for @settingsAccountSection.
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get settingsAccountSection;

  /// No description provided for @settingsProfileRow.
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get settingsProfileRow;

  /// No description provided for @settingsUpdatesSection.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get settingsUpdatesSection;

  /// No description provided for @settingsUpdatesCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get settingsUpdatesCheck;

  /// No description provided for @settingsUpdatesAvailable.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is ready'**
  String settingsUpdatesAvailable(Object version);

  /// No description provided for @settingsUpdatesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates: {reason}'**
  String settingsUpdatesFailed(Object reason);

  /// No description provided for @settingsUpdatesReasonUnreachable.
  ///
  /// In en, this message translates to:
  /// **'the server could not be reached'**
  String get settingsUpdatesReasonUnreachable;

  /// No description provided for @settingsUpdatesReasonMalformed.
  ///
  /// In en, this message translates to:
  /// **'the server did not send a release'**
  String get settingsUpdatesReasonMalformed;

  /// No description provided for @settingsUpdatesCurrent.
  ///
  /// In en, this message translates to:
  /// **'You are on the newest version ({version})'**
  String settingsUpdatesCurrent(Object version);

  /// No description provided for @settingsUpdatesUnknownVersion.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get settingsUpdatesUnknownVersion;

  /// No description provided for @settingsUpdatesInstall.
  ///
  /// In en, this message translates to:
  /// **'Install now'**
  String get settingsUpdatesInstall;

  /// No description provided for @settingsUpdatesDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String settingsUpdatesDownloading(Object percent);

  /// No description provided for @settingsUpdatesDownloadingUnknown.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get settingsUpdatesDownloadingUnknown;

  /// No description provided for @settingsUpdatesReady.
  ///
  /// In en, this message translates to:
  /// **'Downloaded. Tap install to apply it.'**
  String get settingsUpdatesReady;

  /// No description provided for @settingsUpdatesNoNotes.
  ///
  /// In en, this message translates to:
  /// **'No release notes were published for this version.'**
  String get settingsUpdatesNoNotes;

  /// No description provided for @settingsUpdatesRefused.
  ///
  /// In en, this message translates to:
  /// **'The phone refused this update. It can only be installed over the same signing key and a higher build number — ask the shop\'s developer.'**
  String get settingsUpdatesRefused;

  /// No description provided for @settingsUpdatesPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'This phone needs permission to install apps. Settings has opened.'**
  String get settingsUpdatesPermissionNeeded;

  /// No description provided for @settingsUpdatesPermissionManual.
  ///
  /// In en, this message translates to:
  /// **'This phone needs permission to install apps. Allow it in Settings, then tap install again.'**
  String get settingsUpdatesPermissionManual;

  /// No description provided for @settingsUpdatesRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart to update'**
  String get settingsUpdatesRestart;

  /// No description provided for @settingsUpdatesPromptBody.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is ready. Your shop\'s data is kept — this updates the app in place instead of replacing it.'**
  String settingsUpdatesPromptBody(Object version);

  /// No description provided for @settingsUpdatesAutoLabel.
  ///
  /// In en, this message translates to:
  /// **'Auto-update when idle'**
  String get settingsUpdatesAutoLabel;

  /// No description provided for @settingsUpdatesAutoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Downloads and installs updates while the till is quiet, so the shop never has to stop selling.'**
  String get settingsUpdatesAutoSubtitle;

  /// No description provided for @supportTitle.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get supportTitle;

  /// No description provided for @supportTicketsSection.
  ///
  /// In en, this message translates to:
  /// **'Support tickets'**
  String get supportTicketsSection;

  /// No description provided for @supportTicketsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us what is broken so we can fix it.'**
  String get supportTicketsSubtitle;

  /// No description provided for @supportNoTickets.
  ///
  /// In en, this message translates to:
  /// **'No support tickets yet. File one below.'**
  String get supportNoTickets;

  /// No description provided for @supportFileTicketLabel.
  ///
  /// In en, this message translates to:
  /// **'What is wrong?'**
  String get supportFileTicketLabel;

  /// No description provided for @supportTicketHint.
  ///
  /// In en, this message translates to:
  /// **'Describe the problem — what you were doing, what happened, and what you expected instead.'**
  String get supportTicketHint;

  /// No description provided for @supportFileTicketAction.
  ///
  /// In en, this message translates to:
  /// **'File ticket'**
  String get supportFileTicketAction;

  /// No description provided for @supportFeatureRequestsSection.
  ///
  /// In en, this message translates to:
  /// **'Feature requests'**
  String get supportFeatureRequestsSection;

  /// No description provided for @supportFeatureRequestsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us what you need next.'**
  String get supportFeatureRequestsSubtitle;

  /// No description provided for @supportNoRequests.
  ///
  /// In en, this message translates to:
  /// **'No feature requests yet. File one below.'**
  String get supportNoRequests;

  /// No description provided for @supportFileRequestLabel.
  ///
  /// In en, this message translates to:
  /// **'What would you like?'**
  String get supportFileRequestLabel;

  /// No description provided for @supportRequestHint.
  ///
  /// In en, this message translates to:
  /// **'Describe the feature — what it should do, and when you would use it.'**
  String get supportRequestHint;

  /// No description provided for @supportFileRequestAction.
  ///
  /// In en, this message translates to:
  /// **'File request'**
  String get supportFileRequestAction;

  /// No description provided for @supportUploadDisclosure.
  ///
  /// In en, this message translates to:
  /// **'When connected, submitting a new ticket or request sends its title and description to authorized SimpleSales administrators. Entries saved before this update stay on this phone.'**
  String get supportUploadDisclosure;

  /// No description provided for @supportUploadPending.
  ///
  /// In en, this message translates to:
  /// **'Your submissions are saved on this phone and are waiting to reach administrators.'**
  String get supportUploadPending;

  /// No description provided for @supportUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send submissions. They remain saved on this phone.'**
  String get supportUploadFailed;

  /// No description provided for @supportUploadRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry upload'**
  String get supportUploadRetry;

  /// No description provided for @supportUploadInProgress.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get supportUploadInProgress;

  /// No description provided for @supportDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get supportDescriptionLabel;

  /// No description provided for @supportDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'More detail helps us fix it faster.'**
  String get supportDescriptionHint;

  /// No description provided for @settingsCashMethod.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get settingsCashMethod;

  /// No description provided for @settingsPrinterRescan.
  ///
  /// In en, this message translates to:
  /// **'Look again'**
  String get settingsPrinterRescan;

  /// No description provided for @settingsPrinterScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the Bluetooth devices. Check Bluetooth is on, then look again.'**
  String get settingsPrinterScanFailed;

  /// No description provided for @settingsNoPairedPrintersHint.
  ///
  /// In en, this message translates to:
  /// **'Pair the printer in this phone\'s Bluetooth settings first, then look again.'**
  String get settingsNoPairedPrintersHint;

  /// No description provided for @settingsChoosePrinter.
  ///
  /// In en, this message translates to:
  /// **'Choose printer'**
  String get settingsChoosePrinter;

  /// No description provided for @settingsConnectAction.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get settingsConnectAction;

  /// No description provided for @settingsConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t connect. Check the identity login and internet connection.'**
  String get settingsConnectFailed;

  /// No description provided for @settingsConnectMpesaTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect M-Pesa'**
  String get settingsConnectMpesaTitle;

  /// No description provided for @settingsCreateShopFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t create the shop. Check the phone has storage free, then try again.'**
  String get settingsCreateShopFailed;

  /// No description provided for @settingsDecryptBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t decrypt the backup.'**
  String get settingsDecryptBackupFailed;

  /// No description provided for @settingsEnterStaffName.
  ///
  /// In en, this message translates to:
  /// **'Enter a staff name'**
  String get settingsEnterStaffName;

  /// No description provided for @settingsEraseBackupsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Erase local backups'**
  String get settingsEraseBackupsConfirm;

  /// No description provided for @settingsEraseBackupsMessage.
  ///
  /// In en, this message translates to:
  /// **'This permanently removes this phone’s backup key and encrypted backup files. Copies already shared to another device or cloud storage are not erased.'**
  String get settingsEraseBackupsMessage;

  /// No description provided for @settingsEraseBackupsTitle.
  ///
  /// In en, this message translates to:
  /// **'Erase encrypted backups?'**
  String get settingsEraseBackupsTitle;

  /// No description provided for @settingsEraseLocalBackupsAction.
  ///
  /// In en, this message translates to:
  /// **'Erase local encrypted backups'**
  String get settingsEraseLocalBackupsAction;

  /// No description provided for @settingsDeleteAccountAction.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get settingsDeleteAccountAction;

  /// No description provided for @accountDeleteLocalAccountsTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the cashier logins on this phone?'**
  String get accountDeleteLocalAccountsTitle;

  /// No description provided for @accountDeleteLocalAccountsMessage.
  ///
  /// In en, this message translates to:
  /// **'The cashiers’ sign-in details are removed from this phone, so nobody can sign in to this till afterwards. Their names on past sales stay, because those are the shop’s records.'**
  String get accountDeleteLocalAccountsMessage;

  /// No description provided for @accountDeleteLocalAccountsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete them'**
  String get accountDeleteLocalAccountsDelete;

  /// No description provided for @accountDeleteLocalAccountsKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep them'**
  String get accountDeleteLocalAccountsKeep;

  /// No description provided for @accountDeleteLocalAccountsRemoved.
  ///
  /// In en, this message translates to:
  /// **'The cashier logins on this phone were deleted. Nobody can sign in to this till.'**
  String get accountDeleteLocalAccountsRemoved;

  /// No description provided for @accountDeleteLocalAccountsSealed.
  ///
  /// In en, this message translates to:
  /// **'The cashier logins on this phone were sealed: they cannot be used, but the records of them were kept.'**
  String get accountDeleteLocalAccountsSealed;

  /// No description provided for @settingsBackupsErasedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No backup files were on this phone.} =1{One backup file was erased.} other{{count} backup files were erased.}}'**
  String settingsBackupsErasedCount(num count);

  /// No description provided for @settingsBackupsEraseFailed.
  ///
  /// In en, this message translates to:
  /// **'The backup files could not all be erased. The key is gone, so anything left cannot be read, but there may be a file left on the phone.'**
  String get settingsBackupsEraseFailed;

  /// No description provided for @accountDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this account for good?'**
  String get accountDeleteConfirmTitle;

  /// No description provided for @accountDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Your online account and this shop’s record of it are deleted. Everything on this phone that names or contacts a person — your name, your email, your PIN, the cashiers, the till numbers — is overwritten with unreadable data, and the key that would read it back is destroyed. The takings and stock figures themselves are left alone, because those are your books.\n\nAny encrypted backup taken before today is also made unreadable. This cannot be undone.'**
  String get accountDeleteConfirmMessage;

  /// No description provided for @accountDeleteConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Delete and erase'**
  String get accountDeleteConfirmAction;

  /// No description provided for @accountDeleteDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Account deleted'**
  String get accountDeleteDoneTitle;

  /// No description provided for @accountDeleteDoneRemote.
  ///
  /// In en, this message translates to:
  /// **'The online account is deleted on the server as well as on this phone. Keep the receipt below.'**
  String get accountDeleteDoneRemote;

  /// No description provided for @accountDeleteDoneLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'This phone no longer holds any of your details. The server could not be reached, so ask it to finish the deletion when you are back online — the receipt below is what to quote.'**
  String get accountDeleteDoneLocalOnly;

  /// No description provided for @accountDeleteReceipt.
  ///
  /// In en, this message translates to:
  /// **'Deletion reference: {id}\nCompleted: {at}'**
  String accountDeleteReceipt(Object at, Object id);

  /// No description provided for @accountDeleteCompactionPending.
  ///
  /// In en, this message translates to:
  /// **'The data is unreadable, but the file was never fully rewritten. Open the app again with free storage to finish the job.'**
  String get accountDeleteCompactionPending;

  /// No description provided for @accountDeleteErasureFailed.
  ///
  /// In en, this message translates to:
  /// **'The account was not deleted because the erasure could not finish. Nothing was changed.'**
  String get accountDeleteErasureFailed;

  /// No description provided for @settingsForgotPinAction.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get settingsForgotPinAction;

  /// No description provided for @staffForgotPinNotifyOwner.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN? Notify owner'**
  String get staffForgotPinNotifyOwner;

  /// No description provided for @pinResetRowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Email a code and set a new owner PIN'**
  String get pinResetRowSubtitle;

  /// No description provided for @pinResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a new owner PIN'**
  String get pinResetTitle;

  /// No description provided for @pinResetIntro.
  ///
  /// In en, this message translates to:
  /// **'We will email a 6-digit code to {email}. It proves the phone belongs to you, which is the only way a forgotten PIN can be reset.'**
  String pinResetIntro(Object email);

  /// No description provided for @pinResetSendCode.
  ///
  /// In en, this message translates to:
  /// **'Email me a code'**
  String get pinResetSendCode;

  /// No description provided for @pinResetSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get pinResetSending;

  /// No description provided for @pinResetResend.
  ///
  /// In en, this message translates to:
  /// **'Send another code'**
  String get pinResetResend;

  /// No description provided for @pinResetSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get pinResetSaving;

  /// No description provided for @pinResetSentTo.
  ///
  /// In en, this message translates to:
  /// **'Code sent to {email}. Enter it here, then your new PIN. Check spam if you don’t see it.'**
  String pinResetSentTo(Object email);

  /// No description provided for @pinResetCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code from the email'**
  String get pinResetCodeLabel;

  /// No description provided for @pinResetNewPinLabel.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get pinResetNewPinLabel;

  /// No description provided for @pinResetNewPinAgainLabel.
  ///
  /// In en, this message translates to:
  /// **'New PIN again'**
  String get pinResetNewPinAgainLabel;

  /// No description provided for @pinResetPinsDiffer.
  ///
  /// In en, this message translates to:
  /// **'The two PINs do not match.'**
  String get pinResetPinsDiffer;

  /// No description provided for @pinResetPinShape.
  ///
  /// In en, this message translates to:
  /// **'A PIN is exactly six digits.'**
  String get pinResetPinShape;

  /// No description provided for @pinResetCodeWrong.
  ///
  /// In en, this message translates to:
  /// **'That code is not right. Check your email and try again.'**
  String get pinResetCodeWrong;

  /// No description provided for @pinResetOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection. A PIN reset needs the server to email you a code, so it cannot run offline.'**
  String get pinResetOffline;

  /// No description provided for @pinResetTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server did not answer in time. Try again.'**
  String get pinResetTimeout;

  /// No description provided for @pinResetTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes, then ask for a new code.'**
  String get pinResetTooMany;

  /// No description provided for @pinResetNoEmail.
  ///
  /// In en, this message translates to:
  /// **'This shop has no email on record, so there is nowhere to send a code. Add and verify an email first.'**
  String get pinResetNoEmail;

  /// No description provided for @pinResetStartOver.
  ///
  /// In en, this message translates to:
  /// **'That code has expired. Ask for a new one.'**
  String get pinResetStartOver;

  /// No description provided for @pinResetServer.
  ///
  /// In en, this message translates to:
  /// **'The server refused the reset. Try again shortly.'**
  String get pinResetServer;

  /// No description provided for @pinResetDone.
  ///
  /// In en, this message translates to:
  /// **'Your owner PIN has been changed. Use the new one from now on.'**
  String get pinResetDone;

  /// No description provided for @settingsExportEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Export encrypted backup (.duka)'**
  String get settingsExportEncrypted;

  /// No description provided for @settingsExportInventory.
  ///
  /// In en, this message translates to:
  /// **'Export inventory (.xlsx)'**
  String get settingsExportInventory;

  /// No description provided for @settingsIdentityLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not link your online account. Check your connection and sign in with the same email you entered during setup.'**
  String get settingsIdentityLinkFailed;

  /// No description provided for @settingsIdentityLinked.
  ///
  /// In en, this message translates to:
  /// **'Online identity linked. M-Pesa and analytics are now available.'**
  String get settingsIdentityLinked;

  /// No description provided for @settingsIdentityVerified.
  ///
  /// In en, this message translates to:
  /// **'Signed in. Auto-backups, analytics and auto-update are now on.'**
  String get settingsIdentityVerified;

  /// No description provided for @settingsIdentityNotLinkedMessage.
  ///
  /// In en, this message translates to:
  /// **'Selling works fully offline. Verify your email to switch on auto-backups, analytics and auto-update.'**
  String get settingsIdentityNotLinkedMessage;

  /// No description provided for @settingsIdentityNotLinkedTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your email to finish setup'**
  String get settingsIdentityNotLinkedTitle;

  /// No description provided for @settingsVerifyPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your admin PIN'**
  String get settingsVerifyPinTitle;

  /// No description provided for @settingsVerifyPinMessage.
  ///
  /// In en, this message translates to:
  /// **'Confirm you are the shop admin with your 6-digit PIN. Your online account is created for {email}, and we will send a 6-digit code to that address to prove it is yours.'**
  String settingsVerifyPinMessage(Object email);

  /// No description provided for @settingsVerifyPinWrong.
  ///
  /// In en, this message translates to:
  /// **'That is not the admin PIN for this shop.'**
  String get settingsVerifyPinWrong;

  /// No description provided for @settingsVerifyPinLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit admin PIN'**
  String get settingsVerifyPinLabel;

  /// No description provided for @settingsVerifyPinInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit admin PIN'**
  String get settingsVerifyPinInvalid;

  /// No description provided for @settingsVerifyCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code we emailed'**
  String get settingsVerifyCodeTitle;

  /// No description provided for @settingsVerifyCodeMessage.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {email}. It expires in {minutes} minutes.\n\nAfter you enter it, sign in with your email and the same 6-digit PIN you use on this till.'**
  String settingsVerifyCodeMessage(Object email, Object minutes);

  /// No description provided for @settingsVerifyPinLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong PINs on this till. Try again in {seconds}s.'**
  String settingsVerifyPinLocked(Object seconds);

  /// No description provided for @settingsVerifyCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get settingsVerifyCodeLabel;

  /// No description provided for @settingsVerifyCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get settingsVerifyCodeInvalid;

  /// No description provided for @settingsVerifyCodeSent.
  ///
  /// In en, this message translates to:
  /// **'Code sent to {email}. Check spam if you don’t see it.'**
  String settingsVerifyCodeSent(Object email);

  /// No description provided for @settingsVerifyCodeWrong.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{That code is not right. 1 attempt left.} other{That code is not right. {count} attempts left.}}'**
  String settingsVerifyCodeWrong(num count);

  /// No description provided for @settingsVerifyCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'That code has expired. Send a new one and try again.'**
  String get settingsVerifyCodeExpired;

  /// No description provided for @settingsVerifyCodeBurnt.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong attempts. Send a new code and try again.'**
  String get settingsVerifyCodeBurnt;

  /// No description provided for @settingsVerifyResendAction.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get settingsVerifyResendAction;

  /// No description provided for @settingsVerifyTooManyCodes.
  ///
  /// In en, this message translates to:
  /// **'Too many codes requested. Wait a few minutes before asking for another.'**
  String get settingsVerifyTooManyCodes;

  /// No description provided for @settingsVerifyNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'This server cannot verify emails yet. Try again later.'**
  String get settingsVerifyNotConfigured;

  /// No description provided for @settingsVerifyEmailFailed.
  ///
  /// In en, this message translates to:
  /// **'The email could not be sent. Check your connection and send a new code.'**
  String get settingsVerifyEmailFailed;

  /// No description provided for @settingsVerifyIdentityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the account server. Try again when you have signal.'**
  String get settingsVerifyIdentityUnavailable;

  /// No description provided for @settingsVerifyShopMissing.
  ///
  /// In en, this message translates to:
  /// **'This account has no shop yet. Finish shop setup first.'**
  String get settingsVerifyShopMissing;

  /// No description provided for @signupPaywallVoucherInvalid.
  ///
  /// In en, this message translates to:
  /// **'That voucher is invalid, expired, already used, or belongs to another email. Check it and try again.'**
  String get signupPaywallVoucherInvalid;

  /// No description provided for @supportContactOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open WhatsApp. Please try again.'**
  String get supportContactOpenFailed;

  /// No description provided for @paywallWhatsAppMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello, I need help with my SimpleSales subscription.'**
  String get paywallWhatsAppMessage;

  /// No description provided for @paywallWhatsAppSales.
  ///
  /// In en, this message translates to:
  /// **'Chat about plans on WhatsApp'**
  String get paywallWhatsAppSales;

  /// No description provided for @paywallSalesMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello, I would like to discuss SimpleSales plans and pricing.'**
  String get paywallSalesMessage;

  /// No description provided for @paywallCheckVoucher.
  ///
  /// In en, this message translates to:
  /// **'Check for an issued voucher'**
  String get paywallCheckVoucher;

  /// No description provided for @paywallClaimVoucher.
  ///
  /// In en, this message translates to:
  /// **'Claim available voucher'**
  String get paywallClaimVoucher;

  /// No description provided for @paywallVoucherReady.
  ///
  /// In en, this message translates to:
  /// **'An administrator-issued {duration}-month voucher is ready to claim.'**
  String paywallVoucherReady(int duration);

  /// No description provided for @paywallAvailableDiscountVoucher.
  ///
  /// In en, this message translates to:
  /// **'An administrator-issued {percent}% discount for the {duration}-month plan is ready to claim.'**
  String paywallAvailableDiscountVoucher(int percent, int duration);

  /// No description provided for @paywallDiscountVoucherClaimed.
  ///
  /// In en, this message translates to:
  /// **'Your {percent}% discount is saved for the {duration}-month plan. Complete payment to activate access.'**
  String paywallDiscountVoucherClaimed(int percent, int duration);

  /// No description provided for @paywallDiscountVoucherHelp.
  ///
  /// In en, this message translates to:
  /// **'This no-expiry voucher applies once to the matching plan checkout. It does not grant free access.'**
  String get paywallDiscountVoucherHelp;

  /// No description provided for @paywallDuration.
  ///
  /// In en, this message translates to:
  /// **'Subscription duration'**
  String get paywallDuration;

  /// No description provided for @paywallOneMonth.
  ///
  /// In en, this message translates to:
  /// **'1 month'**
  String get paywallOneMonth;

  /// No description provided for @paywallThreeMonths.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get paywallThreeMonths;

  /// No description provided for @paywallSixMonths.
  ///
  /// In en, this message translates to:
  /// **'6 months'**
  String get paywallSixMonths;

  /// No description provided for @paywallTwelveMonths.
  ///
  /// In en, this message translates to:
  /// **'12 months'**
  String get paywallTwelveMonths;

  /// No description provided for @paywallQuoteBase.
  ///
  /// In en, this message translates to:
  /// **'Base quote'**
  String get paywallQuoteBase;

  /// No description provided for @paywallDiscount.
  ///
  /// In en, this message translates to:
  /// **'Administrator discount ({percent}%)'**
  String paywallDiscount(int percent);

  /// No description provided for @paywallAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock more with SimpleSales'**
  String get paywallAccessTitle;

  /// No description provided for @paywallAccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Get greater access and more features.'**
  String get paywallAccessMessage;

  /// No description provided for @paywallViewPlan.
  ///
  /// In en, this message translates to:
  /// **'View plan'**
  String get paywallViewPlan;

  /// No description provided for @paywallApplyVoucher.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get paywallApplyVoucher;

  /// No description provided for @paywallEnterVoucherTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter voucher code'**
  String get paywallEnterVoucherTitle;

  /// No description provided for @paywallOr.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get paywallOr;

  /// No description provided for @paywallContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get paywallContinue;

  /// No description provided for @paywallAmountDue.
  ///
  /// In en, this message translates to:
  /// **'Amount due'**
  String get paywallAmountDue;

  /// No description provided for @paywallAdminPriceTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription price set by your administrator'**
  String get paywallAdminPriceTitle;

  /// No description provided for @paywallAssignedPrice.
  ///
  /// In en, this message translates to:
  /// **'{currency} {amount} / {interval}'**
  String paywallAssignedPrice(Object currency, Object amount, Object interval);

  /// No description provided for @paywallActivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Activate access for this shop'**
  String get paywallActivateTitle;

  /// No description provided for @paywallVoucherChooseText.
  ///
  /// In en, this message translates to:
  /// **'The price and billing period set for this shop are shown above. Enter an administrator-issued voucher to activate access.'**
  String get paywallVoucherChooseText;

  /// No description provided for @paywallVoucherClaimText.
  ///
  /// In en, this message translates to:
  /// **'Claim the issued voucher now, or enter its code manually below. Its access period begins when claimed.'**
  String get paywallVoucherClaimText;

  /// No description provided for @paywallVoucherSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Have a voucher?'**
  String get paywallVoucherSectionTitle;

  /// No description provided for @paywallVoucherManualHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your email if the claim button is unavailable.'**
  String get paywallVoucherManualHelp;

  /// No description provided for @paywallVoucherPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Enter voucher code'**
  String get paywallVoucherPlaceholder;

  /// No description provided for @paywallRedeemVoucher.
  ///
  /// In en, this message translates to:
  /// **'Redeem voucher'**
  String get paywallRedeemVoucher;

  /// No description provided for @paywallCheckingVoucher.
  ///
  /// In en, this message translates to:
  /// **'Checking...'**
  String get paywallCheckingVoucher;

  /// No description provided for @paywallAgreedPrice.
  ///
  /// In en, this message translates to:
  /// **'Your agreed price'**
  String get paywallAgreedPrice;

  /// No description provided for @paywallPayMpesa.
  ///
  /// In en, this message translates to:
  /// **'Pay with M-Pesa'**
  String get paywallPayMpesa;

  /// No description provided for @paywallPaymentPrompt.
  ///
  /// In en, this message translates to:
  /// **'Payment prompt: {currency} {amount} for {duration} months'**
  String paywallPaymentPrompt(String currency, String amount, int duration);

  /// No description provided for @paywallPaymentMethodTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get paywallPaymentMethodTitle;

  /// No description provided for @paywallPaymentMethodMpesa.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa prompt'**
  String get paywallPaymentMethodMpesa;

  /// No description provided for @paywallPaymentDestinationTitle.
  ///
  /// In en, this message translates to:
  /// **'PayHero collection destination'**
  String get paywallPaymentDestinationTitle;

  /// No description provided for @paywallPaymentTillDestination.
  ///
  /// In en, this message translates to:
  /// **'Till: {code}'**
  String paywallPaymentTillDestination(String code);

  /// No description provided for @paywallPaymentPaybillDestination.
  ///
  /// In en, this message translates to:
  /// **'Paybill: {code}'**
  String paywallPaymentPaybillDestination(String code);

  /// No description provided for @paywallPaymentBankDestination.
  ///
  /// In en, this message translates to:
  /// **'Bank code: {code} · Account: {account}'**
  String paywallPaymentBankDestination(String code, String account);

  /// No description provided for @paywallPaymentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The administrator has not finished configuring payments. Please try again later.'**
  String get paywallPaymentUnavailable;

  /// No description provided for @paywallPaymentPhone.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa phone number'**
  String get paywallPaymentPhone;

  /// No description provided for @paywallPaymentPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number to receive the M-Pesa prompt.'**
  String get paywallPaymentPhoneInvalid;

  /// No description provided for @paywallPaymentReference.
  ///
  /// In en, this message translates to:
  /// **'Payment reference: {reference}'**
  String paywallPaymentReference(String reference);

  /// No description provided for @paywallPaymentPending.
  ///
  /// In en, this message translates to:
  /// **'Payment is still pending. Approve the M-Pesa prompt, then check again.'**
  String get paywallPaymentPending;

  /// No description provided for @paywallPaymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment was not completed. You can try again.'**
  String get paywallPaymentFailed;

  /// No description provided for @paywallPaymentReceived.
  ///
  /// In en, this message translates to:
  /// **'Payment was received, but the subscription status could not be refreshed. Refresh and try again.'**
  String get paywallPaymentReceived;

  /// No description provided for @paywallPaymentDuration.
  ///
  /// In en, this message translates to:
  /// **'Every {months} months'**
  String paywallPaymentDuration(int months);

  /// No description provided for @paywallCheckingPayment.
  ///
  /// In en, this message translates to:
  /// **'Checking payment…'**
  String get paywallCheckingPayment;

  /// No description provided for @paywallCheckPaymentStatus.
  ///
  /// In en, this message translates to:
  /// **'Check payment status'**
  String get paywallCheckPaymentStatus;

  /// No description provided for @paywallVoucherPeriodMismatch.
  ///
  /// In en, this message translates to:
  /// **'Your {months}-month discount voucher does not match the administrator-set billing period; it will remain available for a matching plan.'**
  String paywallVoucherPeriodMismatch(int months);

  /// No description provided for @billingIntervalMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get billingIntervalMonthly;

  /// No description provided for @billingIntervalQuarterly.
  ///
  /// In en, this message translates to:
  /// **'Quarterly (3 months)'**
  String get billingIntervalQuarterly;

  /// No description provided for @billingIntervalSemiannual.
  ///
  /// In en, this message translates to:
  /// **'Semiannual (6 months)'**
  String get billingIntervalSemiannual;

  /// No description provided for @billingIntervalAnnual.
  ///
  /// In en, this message translates to:
  /// **'Annual (12 months)'**
  String get billingIntervalAnnual;

  /// No description provided for @membershipTitle.
  ///
  /// In en, this message translates to:
  /// **'Membership'**
  String get membershipTitle;

  /// No description provided for @membershipPlans.
  ///
  /// In en, this message translates to:
  /// **'Plans'**
  String get membershipPlans;

  /// No description provided for @membershipQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get membershipQuote;

  /// No description provided for @membershipVouchers.
  ///
  /// In en, this message translates to:
  /// **'Vouchers'**
  String get membershipVouchers;

  /// No description provided for @membershipHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get membershipHelp;

  /// No description provided for @membershipHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Your plan, your way.'**
  String get membershipHeroTitle;

  /// No description provided for @membershipHeroDescription.
  ///
  /// In en, this message translates to:
  /// **'Tell us what you need. We’ll put together a membership that works for you.'**
  String get membershipHeroDescription;

  /// No description provided for @membershipGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get membershipGetStarted;

  /// No description provided for @membershipAvailableFeatures.
  ///
  /// In en, this message translates to:
  /// **'Available features'**
  String get membershipAvailableFeatures;

  /// No description provided for @membershipAvailableFeaturesDescription.
  ///
  /// In en, this message translates to:
  /// **'Explore the tools available for your membership.'**
  String get membershipAvailableFeaturesDescription;

  /// No description provided for @membershipMemberRewards.
  ///
  /// In en, this message translates to:
  /// **'Member rewards'**
  String get membershipMemberRewards;

  /// No description provided for @membershipMemberRewardsDescription.
  ///
  /// In en, this message translates to:
  /// **'See offers and vouchers available to you.'**
  String get membershipMemberRewardsDescription;

  /// No description provided for @membershipStepLabel.
  ///
  /// In en, this message translates to:
  /// **'BUILD YOUR PLAN · STEP 1'**
  String get membershipStepLabel;

  /// No description provided for @membershipWhatDoYouNeed.
  ///
  /// In en, this message translates to:
  /// **'What do you need?'**
  String get membershipWhatDoYouNeed;

  /// No description provided for @membershipChooseFeatures.
  ///
  /// In en, this message translates to:
  /// **'Choose what you’d like included. You can change your selections before sending your request.'**
  String get membershipChooseFeatures;

  /// No description provided for @membershipCoreFeatures.
  ///
  /// In en, this message translates to:
  /// **'Core features'**
  String get membershipCoreFeatures;

  /// No description provided for @membershipCoreDescription.
  ///
  /// In en, this message translates to:
  /// **'The essentials for running your shop.'**
  String get membershipCoreDescription;

  /// No description provided for @membershipAdditionalFeatures.
  ///
  /// In en, this message translates to:
  /// **'Additional features'**
  String get membershipAdditionalFeatures;

  /// No description provided for @membershipAdditionalDescription.
  ///
  /// In en, this message translates to:
  /// **'Add more tools to your membership.'**
  String get membershipAdditionalDescription;

  /// No description provided for @membershipExtraSupport.
  ///
  /// In en, this message translates to:
  /// **'Extra support'**
  String get membershipExtraSupport;

  /// No description provided for @membershipSupportDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the help your team needs.'**
  String get membershipSupportDescription;

  /// No description provided for @membershipCustomRequirements.
  ///
  /// In en, this message translates to:
  /// **'Custom requirements'**
  String get membershipCustomRequirements;

  /// No description provided for @membershipCustomRequirementsHint.
  ///
  /// In en, this message translates to:
  /// **'Tell us anything else you’d like included.'**
  String get membershipCustomRequirementsHint;

  /// No description provided for @membershipRequestOffer.
  ///
  /// In en, this message translates to:
  /// **'Request a personal offer'**
  String get membershipRequestOffer;

  /// No description provided for @membershipBackToExplore.
  ///
  /// In en, this message translates to:
  /// **'Back to explore'**
  String get membershipBackToExplore;

  /// No description provided for @membershipFeatureSales.
  ///
  /// In en, this message translates to:
  /// **'Sales and checkout'**
  String get membershipFeatureSales;

  /// No description provided for @membershipFeatureInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory management'**
  String get membershipFeatureInventory;

  /// No description provided for @membershipFeatureReports.
  ///
  /// In en, this message translates to:
  /// **'Business reports'**
  String get membershipFeatureReports;

  /// No description provided for @membershipFeatureStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff accounts'**
  String get membershipFeatureStaff;

  /// No description provided for @membershipFeatureProductTools.
  ///
  /// In en, this message translates to:
  /// **'Product and stock tools'**
  String get membershipFeatureProductTools;

  /// No description provided for @membershipFeatureCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customer records'**
  String get membershipFeatureCustomers;

  /// No description provided for @membershipFeatureSetupHelp.
  ///
  /// In en, this message translates to:
  /// **'Setup assistance'**
  String get membershipFeatureSetupHelp;

  /// No description provided for @membershipFeatureTraining.
  ///
  /// In en, this message translates to:
  /// **'Team training'**
  String get membershipFeatureTraining;

  /// No description provided for @membershipFeaturePrioritySupport.
  ///
  /// In en, this message translates to:
  /// **'Priority support'**
  String get membershipFeaturePrioritySupport;

  /// No description provided for @membershipChooseSomething.
  ///
  /// In en, this message translates to:
  /// **'Choose a feature or tell us what you need.'**
  String get membershipChooseSomething;

  /// No description provided for @membershipRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Your request could not be sent. Check your connection and try again.'**
  String get membershipRequestFailed;

  /// No description provided for @membershipActiveDescription.
  ///
  /// In en, this message translates to:
  /// **'Your membership is active.'**
  String get membershipActiveDescription;

  /// No description provided for @membershipRenewalDate.
  ///
  /// In en, this message translates to:
  /// **'Next renewal: {date}'**
  String membershipRenewalDate(String date);

  /// No description provided for @membershipMySubscription.
  ///
  /// In en, this message translates to:
  /// **'My subscription'**
  String get membershipMySubscription;

  /// No description provided for @membershipExistingOffer.
  ///
  /// In en, this message translates to:
  /// **'Already have an offer?'**
  String get membershipExistingOffer;

  /// No description provided for @membershipExistingOfferDescription.
  ///
  /// In en, this message translates to:
  /// **'View the payment details set for this shop.'**
  String get membershipExistingOfferDescription;

  /// No description provided for @membershipConfiguredPrice.
  ///
  /// In en, this message translates to:
  /// **'Shop subscription price'**
  String get membershipConfiguredPrice;

  /// No description provided for @membershipMpesaPhone.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa phone number'**
  String get membershipMpesaPhone;

  /// No description provided for @membershipCheckPayment.
  ///
  /// In en, this message translates to:
  /// **'Check payment status'**
  String get membershipCheckPayment;

  /// No description provided for @membershipMpesaReceipt.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa receipt code (if needed)'**
  String get membershipMpesaReceipt;

  /// No description provided for @membershipVerifyReceipt.
  ///
  /// In en, this message translates to:
  /// **'Verify receipt code'**
  String get membershipVerifyReceipt;

  /// No description provided for @membershipVoucherDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter a code, claim an offer, or view a discount already saved for this shop.'**
  String get membershipVoucherDescription;

  /// No description provided for @membershipHelpDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the right team and start a WhatsApp conversation.'**
  String get membershipHelpDescription;

  /// No description provided for @membershipSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get membershipSales;

  /// No description provided for @membershipSalesDescription.
  ///
  /// In en, this message translates to:
  /// **'Talk about your membership request or offer.'**
  String get membershipSalesDescription;

  /// No description provided for @membershipContactSales.
  ///
  /// In en, this message translates to:
  /// **'Contact Sales on WhatsApp'**
  String get membershipContactSales;

  /// No description provided for @membershipSupport.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get membershipSupport;

  /// No description provided for @membershipSupportContactDescription.
  ///
  /// In en, this message translates to:
  /// **'Get help using or setting up the app.'**
  String get membershipSupportContactDescription;

  /// No description provided for @membershipContactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact Support on WhatsApp'**
  String get membershipContactSupport;

  /// No description provided for @membershipContactUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This WhatsApp contact is not available right now.'**
  String get membershipContactUnavailable;

  /// No description provided for @membershipQuoteDescription.
  ///
  /// In en, this message translates to:
  /// **'Your personal offer, all in one place.'**
  String get membershipQuoteDescription;

  /// No description provided for @membershipRequestSentTitle.
  ///
  /// In en, this message translates to:
  /// **'Your request has been sent.'**
  String get membershipRequestSentTitle;

  /// No description provided for @membershipRequestSentDescription.
  ///
  /// In en, this message translates to:
  /// **'Our team has your request. Contact Sales on WhatsApp if you’d like to discuss it.'**
  String get membershipRequestSentDescription;

  /// No description provided for @membershipQuoteEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Start with what you need.'**
  String get membershipQuoteEmptyTitle;

  /// No description provided for @membershipQuoteEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Tell us what to include and our team will prepare a personal offer.'**
  String get membershipQuoteEmptyDescription;

  /// No description provided for @membershipDiscussOnWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Continue on WhatsApp'**
  String get membershipDiscussOnWhatsApp;

  /// No description provided for @diagnosticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnosticsTitle;

  /// No description provided for @diagnosticsRecentTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent failures'**
  String get diagnosticsRecentTitle;

  /// No description provided for @diagnosticsRecentCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 failure kept} other{{count} failures kept}} — the last {days} weeks, newer than {cap} rows are not kept'**
  String diagnosticsRecentCount(Object cap, num count, Object days);

  /// No description provided for @diagnosticsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing has gone wrong lately'**
  String get diagnosticsEmptyTitle;

  /// No description provided for @diagnosticsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'When something fails, the app records what it was doing and keeps it here. The newest failures replace the oldest, so this list never grows without limit.'**
  String get diagnosticsEmptyMessage;

  /// No description provided for @diagnosticsUnreadableTitle.
  ///
  /// In en, this message translates to:
  /// **'The failure log could not be read'**
  String get diagnosticsUnreadableTitle;

  /// No description provided for @diagnosticsUnreadableMessage.
  ///
  /// In en, this message translates to:
  /// **'The log is on this phone, but it did not open. That is itself worth reporting — refresh to try again, and send this screen to the shop\'s developer.'**
  String get diagnosticsUnreadableMessage;

  /// No description provided for @diagnosticsTrailTitle.
  ///
  /// In en, this message translates to:
  /// **'What the shop was doing'**
  String get diagnosticsTrailTitle;

  /// No description provided for @diagnosticsStackTitle.
  ///
  /// In en, this message translates to:
  /// **'Stack trace'**
  String get diagnosticsStackTitle;

  /// No description provided for @diagnosticsCopyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get diagnosticsCopyReport;

  /// No description provided for @diagnosticsLedgerCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Stock ledger'**
  String get diagnosticsLedgerCheckTitle;

  /// No description provided for @diagnosticsLedgerCheckSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every stock count, checked against the history that produced it.'**
  String get diagnosticsLedgerCheckSubtitle;

  /// No description provided for @diagnosticsLedgerHealthy.
  ///
  /// In en, this message translates to:
  /// **'Every count agrees with its history.'**
  String get diagnosticsLedgerHealthy;

  /// No description provided for @diagnosticsLedgerChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking the stock ledger…'**
  String get diagnosticsLedgerChecking;

  /// No description provided for @diagnosticsLedgerDifferences.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 product does not agree} other{{count} products do not agree}}'**
  String diagnosticsLedgerDifferences(num count);

  /// No description provided for @diagnosticsLedgerDifferenceRow.
  ///
  /// In en, this message translates to:
  /// **'{name}: the till says {counted}, the history says {ledger}'**
  String diagnosticsLedgerDifferenceRow(
      Object counted, Object ledger, Object name);

  /// No description provided for @diagnosticsLedgerRepairAction.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get diagnosticsLedgerRepairAction;

  /// No description provided for @diagnosticsLedgerRepaired.
  ///
  /// In en, this message translates to:
  /// **'{name} now agrees with its history.'**
  String diagnosticsLedgerRepaired(Object name);

  /// No description provided for @diagnosticsLedgerRepairFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not correct {name}. Try again.'**
  String diagnosticsLedgerRepairFailed(Object name);

  /// No description provided for @diagnosticsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear log'**
  String get diagnosticsClear;

  /// No description provided for @diagnosticsClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear the failure log?'**
  String get diagnosticsClearConfirmTitle;

  /// No description provided for @diagnosticsClearConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The recorded failures will be deleted from this device. This cannot be undone.'**
  String get diagnosticsClearConfirmMessage;

  /// No description provided for @diagnosticsReportCopied.
  ///
  /// In en, this message translates to:
  /// **'Report copied to the clipboard.'**
  String get diagnosticsReportCopied;

  /// No description provided for @diagnosticsCleared.
  ///
  /// In en, this message translates to:
  /// **'Failure log cleared.'**
  String get diagnosticsCleared;

  /// No description provided for @diagnosticsUpload.
  ///
  /// In en, this message translates to:
  /// **'Send to admin'**
  String get diagnosticsUpload;

  /// No description provided for @diagnosticsUploading.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get diagnosticsUploading;

  /// No description provided for @diagnosticsUploaded.
  ///
  /// In en, this message translates to:
  /// **'Report sent to the admin panel.'**
  String get diagnosticsUploaded;

  /// No description provided for @diagnosticsUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed: {error}'**
  String diagnosticsUploadFailed(Object error);

  /// No description provided for @diagnosticsRouteUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown screen'**
  String get diagnosticsRouteUnknown;

  /// No description provided for @diagnosticsActorUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown user'**
  String get diagnosticsActorUnknown;

  /// No description provided for @diagnosticsActionUnknown.
  ///
  /// In en, this message translates to:
  /// **'nothing in particular'**
  String get diagnosticsActionUnknown;

  /// No description provided for @diagnosticsEntryContext.
  ///
  /// In en, this message translates to:
  /// **'on {route} · {actor} · {action}'**
  String diagnosticsEntryContext(Object action, Object actor, Object route);

  /// No description provided for @settingsImportInventory.
  ///
  /// In en, this message translates to:
  /// **'Import inventory (.xlsx)'**
  String get settingsImportInventory;

  /// No description provided for @settingsImportStageReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the workbook…'**
  String get settingsImportStageReading;

  /// No description provided for @settingsImportStageParsing.
  ///
  /// In en, this message translates to:
  /// **'Reading the rows…'**
  String get settingsImportStageParsing;

  /// No description provided for @settingsImportStageWriting.
  ///
  /// In en, this message translates to:
  /// **'Writing the products…'**
  String get settingsImportStageWriting;

  /// No description provided for @settingsImportStageBarcodes.
  ///
  /// In en, this message translates to:
  /// **'Attaching the barcodes…'**
  String get settingsImportStageBarcodes;

  /// No description provided for @settingsImportStageVariants.
  ///
  /// In en, this message translates to:
  /// **'Attaching the variants…'**
  String get settingsImportStageVariants;

  /// No description provided for @settingsImportStageDone.
  ///
  /// In en, this message translates to:
  /// **'Done.'**
  String get settingsImportStageDone;

  /// No description provided for @settingsImportProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'{stage} {percent}%'**
  String settingsImportProgressPercent(Object percent, Object stage);

  /// No description provided for @settingsImportWorkbookFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t import the workbook. Check the file and try again.'**
  String get settingsImportWorkbookFailed;

  /// No description provided for @importNotOurFormat.
  ///
  /// In en, this message translates to:
  /// **'That file isn’t in this app’s inventory format, so nothing was imported. Add a header row to the sheet — Name, Cost price, Selling price, Stock qty — or export a template from Settings and paste your rows into it.'**
  String get importNotOurFormat;

  /// No description provided for @settingsIncluded.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get settingsIncluded;

  /// No description provided for @settingsInvalidEncryptedBackup.
  ///
  /// In en, this message translates to:
  /// **'That encrypted backup is invalid or belongs to another installation.'**
  String get settingsInvalidEncryptedBackup;

  /// No description provided for @settingsInvalidWorkbook.
  ///
  /// In en, this message translates to:
  /// **'That workbook has invalid inventory data. No products were imported.'**
  String get settingsInvalidWorkbook;

  /// No description provided for @settingsLoadShopsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the shops on this device.'**
  String get settingsLoadShopsFailed;

  /// No description provided for @settingsOneShopOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Only one shop is set up on this device. Add another here and you can move between them.'**
  String get settingsOneShopOnDevice;

  /// No description provided for @settingsCurrentShop.
  ///
  /// In en, this message translates to:
  /// **'Current shop'**
  String get settingsCurrentShop;

  /// No description provided for @settingsLinkedShop.
  ///
  /// In en, this message translates to:
  /// **'Linked to the backend'**
  String get settingsLinkedShop;

  /// No description provided for @settingsLocalOnlyShop.
  ///
  /// In en, this message translates to:
  /// **'On this device only'**
  String get settingsLocalOnlyShop;

  /// No description provided for @settingsSwitchedToShop.
  ///
  /// In en, this message translates to:
  /// **'Switched to {name}. Its stock, sales and staff are kept separate.'**
  String settingsSwitchedToShop(Object name);

  /// No description provided for @settingsMpesaMethod.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa'**
  String get settingsMpesaMethod;

  /// No description provided for @settingsMpesaOffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Excluded — turn on to accept M-Pesa. Requires a one-time backend connection.'**
  String get settingsMpesaOffSubtitle;

  /// No description provided for @settingsMpesaOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Included — customers can pay by M-Pesa STK push. Requires internet at checkout.'**
  String get settingsMpesaOnSubtitle;

  /// No description provided for @settingsMpesaUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t update M-Pesa setting — check your connection and try again.'**
  String get settingsMpesaUpdateFailed;

  /// No description provided for @settingsNoOnlineShops.
  ///
  /// In en, this message translates to:
  /// **'No online shops are linked to this identity yet.'**
  String get settingsNoOnlineShops;

  /// No description provided for @settingsPairAPrinter.
  ///
  /// In en, this message translates to:
  /// **'Pair a printer'**
  String get settingsPairAPrinter;

  /// No description provided for @settingsPairAPrinterFirst.
  ///
  /// In en, this message translates to:
  /// **'Pair a printer first.'**
  String get settingsPairAPrinterFirst;

  /// No description provided for @settingsPairAnotherPrinter.
  ///
  /// In en, this message translates to:
  /// **'Pair another'**
  String get settingsPairAnotherPrinter;

  /// No description provided for @settingsPaymentChannelId.
  ///
  /// In en, this message translates to:
  /// **'Payment channel ID'**
  String get settingsPaymentChannelId;

  /// No description provided for @settingsPaymentMethodsSection.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get settingsPaymentMethodsSection;

  /// No description provided for @settingsPinLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit PIN'**
  String get settingsPinLabel;

  /// No description provided for @settingsPrintAfterSale.
  ///
  /// In en, this message translates to:
  /// **'Print after every sale'**
  String get settingsPrintAfterSale;

  /// No description provided for @settingsPrinterConnectionDropped.
  ///
  /// In en, this message translates to:
  /// **'The printer connection dropped. Check the printer is on, then print again.'**
  String get settingsPrinterConnectionDropped;

  /// No description provided for @settingsPrinterDisabled.
  ///
  /// In en, this message translates to:
  /// **'Printing is switched off.'**
  String get settingsPrinterDisabled;

  /// No description provided for @settingsPrinterNotPaired.
  ///
  /// In en, this message translates to:
  /// **'That printer is not paired with this phone. Pair it from the phone\'s Bluetooth settings first.'**
  String get settingsPrinterNotPaired;

  /// No description provided for @settingsPrinterPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth permission was turned off for {app}. Open the phone’s app settings and allow Bluetooth.'**
  String settingsPrinterPermissionDenied(Object app);

  /// No description provided for @settingsPrinterPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'{app} needs permission to use Bluetooth. Allow it in Settings, then try again.'**
  String settingsPrinterPermissionNeeded(Object app);

  /// No description provided for @settingsPrinterSection.
  ///
  /// In en, this message translates to:
  /// **'Receipt printer'**
  String get settingsPrinterSection;

  /// No description provided for @settingsPrinterUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is switched off on this phone, or it has no Bluetooth.'**
  String get settingsPrinterUnavailable;

  /// No description provided for @settingsPrinterUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the printer. Check it is switched on and in range, then try again.'**
  String get settingsPrinterUnreachable;

  /// No description provided for @settingsPrintingEnabled.
  ///
  /// In en, this message translates to:
  /// **'Printing enabled'**
  String get settingsPrintingEnabled;

  /// No description provided for @settingsPrintingOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This till can print receipts.'**
  String get settingsPrintingOnSubtitle;

  /// No description provided for @settingsPrintingPairedOffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Paired, but switched off. Reprints still work.'**
  String get settingsPrintingPairedOffSubtitle;

  /// No description provided for @settingsRemoveAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get settingsRemoveAction;

  /// No description provided for @settingsRemoveStaffTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove staff member?'**
  String get settingsRemoveStaffTitle;

  /// No description provided for @settingsResetPinAction.
  ///
  /// In en, this message translates to:
  /// **'Reset PIN'**
  String get settingsResetPinAction;

  /// No description provided for @settingsRestoreEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Restore encrypted backup'**
  String get settingsRestoreEncrypted;

  /// No description provided for @settingsRoleCashier.
  ///
  /// In en, this message translates to:
  /// **'Cashier'**
  String get settingsRoleCashier;

  /// No description provided for @settingsRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get settingsRoleLabel;

  /// No description provided for @settingsRoleManager.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get settingsRoleManager;

  /// No description provided for @settingsSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsSaveAction;

  /// No description provided for @settingsSeparateOfflineDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Each shop has separate offline data'**
  String get settingsSeparateOfflineDataTitle;

  /// No description provided for @settingsShopNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Shop name'**
  String get settingsShopNameLabel;

  /// No description provided for @settingsShopNotOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Set this shop up on this device first'**
  String get settingsShopNotOnDevice;

  /// No description provided for @settingsSignInBeforeAddingShop.
  ///
  /// In en, this message translates to:
  /// **'Sign in as the shop admin before adding another shop.'**
  String get settingsSignInBeforeAddingShop;

  /// No description provided for @settingsStaffNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get settingsStaffNameLabel;

  /// No description provided for @settingsStaffRemovedOffline.
  ///
  /// In en, this message translates to:
  /// **'Cashier removed locally. Backend access will be updated on the next successful sync.'**
  String get settingsStaffRemovedOffline;

  /// No description provided for @settingsStaffSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'Staff member saved on this till. It will sync to the backend once the online owner session is available.'**
  String get settingsStaffSavedOffline;

  /// No description provided for @settingsStaffEmpty.
  ///
  /// In en, this message translates to:
  /// **'No managers or cashiers yet.'**
  String get settingsStaffEmpty;

  /// No description provided for @settingsStaffActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Actions for {name}'**
  String settingsStaffActionsTooltip(Object name);

  /// No description provided for @settingsStaffNameTaken.
  ///
  /// In en, this message translates to:
  /// **'A staff member named \"{name}\" already exists'**
  String settingsStaffNameTaken(Object name);

  /// No description provided for @settingsAddStaffFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t add staff — try again.'**
  String get settingsAddStaffFailed;

  /// No description provided for @settingsResetPinFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reset PIN — try again.'**
  String get settingsResetPinFailed;

  /// No description provided for @settingsRemoveStaffFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t remove staff — try again.'**
  String get settingsRemoveStaffFailed;

  /// No description provided for @settingsRemoveStaffMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer be able to sign in. Their past sales stay on record.'**
  String settingsRemoveStaffMessage(Object name);

  /// No description provided for @settingsPayHeroGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up M-Pesa and bank collections'**
  String get settingsPayHeroGuideTitle;

  /// No description provided for @settingsPayHeroGuideSummary.
  ///
  /// In en, this message translates to:
  /// **'Choose the destination where you want customer payments to arrive.'**
  String get settingsPayHeroGuideSummary;

  /// No description provided for @settingsPayHeroGuideIntro.
  ///
  /// In en, this message translates to:
  /// **'PayHero connects your shop\'s M-Pesa Till, Paybill or bank Paybill. The app registers the channel for you; do not enter PayHero API keys or your M-Pesa PIN here.'**
  String get settingsPayHeroGuideIntro;

  /// No description provided for @settingsPayHeroTillGuide.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa Till: choose this for a Buy Goods Till and enter the Till number registered to your shop. Customers receive an M-Pesa STK prompt and the payment goes to this Till. No account number is needed.'**
  String get settingsPayHeroTillGuide;

  /// No description provided for @settingsPayHeroPaybillGuide.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa Paybill: enter your business Paybill number. If your Paybill needs an account number or reference to route payments, enter it in the optional account field; otherwise leave it blank.'**
  String get settingsPayHeroPaybillGuide;

  /// No description provided for @settingsPayHeroBankGuide.
  ///
  /// In en, this message translates to:
  /// **'Bank: enter the bank\'s M-Pesa Paybill number and the destination bank account number. PayHero uses both to route the customer\'s STK payment to that bank account.'**
  String get settingsPayHeroBankGuide;

  /// No description provided for @settingsPayHeroActivationGuide.
  ///
  /// In en, this message translates to:
  /// **'Save the channel to register it with PayHero and enable M-Pesa. Setup and STK prompts need an internet connection. Test with your own phone and confirm the payment reaches the selected destination.'**
  String get settingsPayHeroActivationGuide;

  /// No description provided for @settingsPayHeroSubscriptionNote.
  ///
  /// In en, this message translates to:
  /// **'This destination collects your shop\'s sales. Membership or subscription payments use a separate destination configured by the platform.'**
  String get settingsPayHeroSubscriptionNote;

  /// No description provided for @settingsPayHeroCollectionType.
  ///
  /// In en, this message translates to:
  /// **'Collection destination'**
  String get settingsPayHeroCollectionType;

  /// No description provided for @settingsPayHeroBankChannel.
  ///
  /// In en, this message translates to:
  /// **'Bank account (via M-Pesa Paybill)'**
  String get settingsPayHeroBankChannel;

  /// No description provided for @settingsPayHeroBankPaybillNumber.
  ///
  /// In en, this message translates to:
  /// **'Bank M-Pesa Paybill number'**
  String get settingsPayHeroBankPaybillNumber;

  /// No description provided for @settingsPayHeroBankAccountNumber.
  ///
  /// In en, this message translates to:
  /// **'Destination bank account number'**
  String get settingsPayHeroBankAccountNumber;

  /// No description provided for @settingsPayHeroPaybillAccountNumber.
  ///
  /// In en, this message translates to:
  /// **'Paybill account number (optional)'**
  String get settingsPayHeroPaybillAccountNumber;

  /// No description provided for @settingsPayHeroShortCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the Till or Paybill number registered to your business.'**
  String get settingsPayHeroShortCodeHint;

  /// No description provided for @settingsPayHeroPaybillAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Only enter an account number if your Paybill requires one; otherwise leave this blank.'**
  String get settingsPayHeroPaybillAccountHint;

  /// No description provided for @settingsPayHeroBankAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the bank account that should receive payments through this Paybill.'**
  String get settingsPayHeroBankAccountHint;

  /// No description provided for @settingsConnectMpesaMessage.
  ///
  /// In en, this message translates to:
  /// **'The platform connects this shop\'s Till, Paybill or bank Paybill through PayHero. Enter destination details in the setup form; PayHero credentials stay on the backend. Staff continue using local PINs for the till.'**
  String get settingsConnectMpesaMessage;

  /// No description provided for @settingsPaymentChannelHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the shop Till or Paybill number. The platform registers the payment channel for you.'**
  String get settingsPaymentChannelHint;

  /// No description provided for @settingsStaffSection.
  ///
  /// In en, this message translates to:
  /// **'Managers and cashiers'**
  String get settingsStaffSection;

  /// No description provided for @settingsSwitchAction.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get settingsSwitchAction;

  /// No description provided for @settingsSwitchShopAction.
  ///
  /// In en, this message translates to:
  /// **'Switch linked shop'**
  String get settingsSwitchShopAction;

  /// No description provided for @settingsSwitchShopFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not switch shops'**
  String get settingsSwitchShopFailed;

  /// No description provided for @settingsSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed — try again when you have signal.'**
  String get settingsSyncFailed;

  /// No description provided for @settingsSyncNowAction.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get settingsSyncNowAction;

  /// No description provided for @settingsSyncOfflineExcel.
  ///
  /// In en, this message translates to:
  /// **'No internet — saved an Excel file instead. Share it from the prompt that opened.'**
  String get settingsSyncOfflineExcel;

  /// No description provided for @settingsSyncSection.
  ///
  /// In en, this message translates to:
  /// **'Sync — Google Sheets & Excel'**
  String get settingsSyncSection;

  /// No description provided for @settingsSyncSheets.
  ///
  /// In en, this message translates to:
  /// **'Synced to Google Sheets just now.'**
  String get settingsSyncSheets;

  /// No description provided for @settingsSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get settingsSyncing;

  /// No description provided for @settingsTestPrintAction.
  ///
  /// In en, this message translates to:
  /// **'Test print'**
  String get settingsTestPrintAction;

  /// No description provided for @settingsTestReceiptSent.
  ///
  /// In en, this message translates to:
  /// **'Test receipt sent.'**
  String get settingsTestReceiptSent;

  /// No description provided for @settingsVerifyAction.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get settingsVerifyAction;

  /// No description provided for @settingsShopReady.
  ///
  /// In en, this message translates to:
  /// **'{name} is ready. Your admin account and PIN carried across.'**
  String settingsShopReady(Object name);

  /// No description provided for @settingsPaperRoll.
  ///
  /// In en, this message translates to:
  /// **'{size}mm roll'**
  String settingsPaperRoll(Object size);

  /// No description provided for @settingsTaxSummary.
  ///
  /// In en, this message translates to:
  /// **'VAT {rate}% · receipts numbered {till}-000001'**
  String settingsTaxSummary(Object rate, Object till);

  /// No description provided for @settingsTaxSummaryWithTin.
  ///
  /// In en, this message translates to:
  /// **'VAT {rate}% · TIN {tin} · receipts numbered {till}-000001'**
  String settingsTaxSummaryWithTin(Object rate, Object till, Object tin);

  /// No description provided for @settingsRestoredProducts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Restored 1 product} other{Restored {count} products}}'**
  String settingsRestoredProducts(num count);

  /// No description provided for @settingsImportedProducts.
  ///
  /// In en, this message translates to:
  /// **'{products, plural, =1{Imported 1 product} other{Imported {products} products}}'**
  String settingsImportedProducts(num products);

  /// No description provided for @settingsImportedProductsWithRefused.
  ///
  /// In en, this message translates to:
  /// **'{products, plural, =1{Imported 1 product.} other{Imported {products} products.}} {refused}: {detail}'**
  String settingsImportedProductsWithRefused(
      Object detail, num products, Object refused);

  /// No description provided for @settingsBarcodesRefusedList.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 barcode} other{{count} barcodes}} were already on another product'**
  String settingsBarcodesRefusedList(num count);

  /// No description provided for @settingsNoPairedPrinters.
  ///
  /// In en, this message translates to:
  /// **'No Bluetooth printers are paired with this phone. Pair one from the phone\'s Bluetooth settings, then try again.'**
  String get settingsNoPairedPrinters;

  /// No description provided for @settingsPairingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Pairing was cancelled. Pair the printer from the phone\'s Bluetooth settings, then try again.'**
  String get settingsPairingCancelled;

  /// No description provided for @settingsPrinterPaired.
  ///
  /// In en, this message translates to:
  /// **'{name} paired.'**
  String settingsPrinterPaired(Object name);

  /// No description provided for @settingsResetPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset PIN for {name}'**
  String settingsResetPinTitle(Object name);

  /// No description provided for @settingsPinResetFor.
  ///
  /// In en, this message translates to:
  /// **'PIN reset for {name}'**
  String settingsPinResetFor(Object name);

  /// No description provided for @settingsRoleAdminFull.
  ///
  /// In en, this message translates to:
  /// **'{role} (full rights)'**
  String settingsRoleAdminFull(Object role);

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'v{version}'**
  String settingsVersionLabel(Object version);

  /// No description provided for @settingsYourShopsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your shops'**
  String get settingsYourShopsTitle;

  /// No description provided for @settingsSubscriptionSection.
  ///
  /// In en, this message translates to:
  /// **'Plan and billing'**
  String get settingsSubscriptionSection;

  /// No description provided for @settingsSubscriptionTitle.
  ///
  /// In en, this message translates to:
  /// **'Shop subscription'**
  String get settingsSubscriptionTitle;

  /// No description provided for @settingsSubscriptionLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading your current plan...'**
  String get settingsSubscriptionLoading;

  /// No description provided for @settingsSubscriptionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Plan details are unavailable. Open the plan page to try again.'**
  String get settingsSubscriptionUnavailable;

  /// No description provided for @settingsSubscriptionNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'No subscription price has been set by the system administrator yet.'**
  String get settingsSubscriptionNotConfigured;

  /// No description provided for @settingsSubscriptionPrice.
  ///
  /// In en, this message translates to:
  /// **'Plan price: {currency} {amount} / {interval}'**
  String settingsSubscriptionPrice(
      Object currency, Object amount, Object interval);

  /// No description provided for @settingsSubscriptionAmountDue.
  ///
  /// In en, this message translates to:
  /// **'After discount: {currency} {amount} / {interval} ({percent}% off)'**
  String settingsSubscriptionAmountDue(
      Object currency, Object amount, Object interval, int percent);

  /// No description provided for @settingsBusinessProfile.
  ///
  /// In en, this message translates to:
  /// **'Business profile'**
  String get settingsBusinessProfile;

  /// No description provided for @settingsBusinessProfileChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change business profile'**
  String get settingsBusinessProfileChangeTitle;

  /// No description provided for @settingsBusinessProfileChangeWarning.
  ///
  /// In en, this message translates to:
  /// **'This changes navigation and terminology for this shop. Existing sales, stock, tax snapshots, cash balances and financial results stay unchanged.'**
  String get settingsBusinessProfileChangeWarning;

  /// No description provided for @settingsBusinessProfileChangeAction.
  ///
  /// In en, this message translates to:
  /// **'Apply profile'**
  String get settingsBusinessProfileChangeAction;

  /// No description provided for @settingsBusinessProfileChanged.
  ///
  /// In en, this message translates to:
  /// **'Business profile changed to {profile}'**
  String settingsBusinessProfileChanged(Object profile);

  /// No description provided for @settingsBusinessProfilePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'What will change'**
  String get settingsBusinessProfilePreviewTitle;

  /// No description provided for @settingsBusinessProfilePreviewNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation: {before} → {after}'**
  String settingsBusinessProfilePreviewNavigation(Object after, Object before);

  /// No description provided for @settingsBusinessProfilePreviewTerminology.
  ///
  /// In en, this message translates to:
  /// **'Product wording: {before} → {after}'**
  String settingsBusinessProfilePreviewTerminology(Object after, Object before);

  /// No description provided for @settingsBusinessProfileStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get settingsBusinessProfileStock;

  /// No description provided for @settingsBusinessProfileMoneyFirst.
  ///
  /// In en, this message translates to:
  /// **'Money-first records'**
  String get settingsBusinessProfileMoneyFirst;

  /// No description provided for @settingsInstitutionDataSharing.
  ///
  /// In en, this message translates to:
  /// **'Institution data sharing'**
  String get settingsInstitutionDataSharing;

  /// No description provided for @merchantDataSharingTitle.
  ///
  /// In en, this message translates to:
  /// **'Business evidence sharing'**
  String get merchantDataSharingTitle;

  /// No description provided for @merchantDataSharingDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a contracted lender or insurer, the exact data scopes, a reporting period, and an expiry. You can revoke access at any time.'**
  String get merchantDataSharingDescription;

  /// No description provided for @merchantDataSharingPurpose.
  ///
  /// In en, this message translates to:
  /// **'Purpose'**
  String get merchantDataSharingPurpose;

  /// No description provided for @merchantDataSharingLending.
  ///
  /// In en, this message translates to:
  /// **'Lending assessment'**
  String get merchantDataSharingLending;

  /// No description provided for @merchantDataSharingInsurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance assessment'**
  String get merchantDataSharingInsurance;

  /// No description provided for @merchantDataSharingInstitution.
  ///
  /// In en, this message translates to:
  /// **'Approved institution'**
  String get merchantDataSharingInstitution;

  /// No description provided for @merchantDataSharingNoInstitutions.
  ///
  /// In en, this message translates to:
  /// **'No contracted institution is currently approved for this purpose.'**
  String get merchantDataSharingNoInstitutions;

  /// No description provided for @merchantDataSharingDisabled.
  ///
  /// In en, this message translates to:
  /// **'Live institution access is disabled by the service. No new sharing grant can be created right now.'**
  String get merchantDataSharingDisabled;

  /// No description provided for @merchantDataSharingScopeHeading.
  ///
  /// In en, this message translates to:
  /// **'Choose what this institution may read'**
  String get merchantDataSharingScopeHeading;

  /// No description provided for @merchantDataSharingScopeBusinessProfile.
  ///
  /// In en, this message translates to:
  /// **'Business classification'**
  String get merchantDataSharingScopeBusinessProfile;

  /// No description provided for @merchantDataSharingScopeFinancialActivity.
  ///
  /// In en, this message translates to:
  /// **'Financial activity totals'**
  String get merchantDataSharingScopeFinancialActivity;

  /// No description provided for @merchantDataSharingScopeFinancingHistory.
  ///
  /// In en, this message translates to:
  /// **'Recorded loan flows'**
  String get merchantDataSharingScopeFinancingHistory;

  /// No description provided for @merchantDataSharingScopeLiabilities.
  ///
  /// In en, this message translates to:
  /// **'Credit and supplier-ledger activity'**
  String get merchantDataSharingScopeLiabilities;

  /// No description provided for @merchantDataSharingScopeOperational.
  ///
  /// In en, this message translates to:
  /// **'Operational and inventory activity'**
  String get merchantDataSharingScopeOperational;

  /// No description provided for @merchantDataSharingPeriodStart.
  ///
  /// In en, this message translates to:
  /// **'Period starts'**
  String get merchantDataSharingPeriodStart;

  /// No description provided for @merchantDataSharingPeriodEnd.
  ///
  /// In en, this message translates to:
  /// **'Period ends (inclusive)'**
  String get merchantDataSharingPeriodEnd;

  /// No description provided for @merchantDataSharingExpiry.
  ///
  /// In en, this message translates to:
  /// **'Access expires'**
  String get merchantDataSharingExpiry;

  /// No description provided for @merchantDataSharingAgree.
  ///
  /// In en, this message translates to:
  /// **'I authorize this institution to read only the selected evidence for the stated purpose and period. I understand this is not a credit score or an approval decision.'**
  String get merchantDataSharingAgree;

  /// No description provided for @merchantDataSharingRevokeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Revoking stops this institution from reading this pack through SimpleSales. Copies already downloaded by the institution may not be recoverable.'**
  String get merchantDataSharingRevokeConfirm;

  /// No description provided for @merchantDataSharingRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Choose an institution, at least one data scope, and confirm the sharing notice.'**
  String get merchantDataSharingRequiredFields;

  /// No description provided for @merchantDataSharingGrant.
  ///
  /// In en, this message translates to:
  /// **'Create sharing grant'**
  String get merchantDataSharingGrant;

  /// No description provided for @merchantDataSharingActiveGrants.
  ///
  /// In en, this message translates to:
  /// **'Institution grants'**
  String get merchantDataSharingActiveGrants;

  /// No description provided for @merchantDataSharingEmpty.
  ///
  /// In en, this message translates to:
  /// **'No institution data-sharing grants yet.'**
  String get merchantDataSharingEmpty;

  /// No description provided for @merchantDataSharingRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke access'**
  String get merchantDataSharingRevoke;

  /// No description provided for @merchantDataSharingRevoked.
  ///
  /// In en, this message translates to:
  /// **'Access revoked.'**
  String get merchantDataSharingRevoked;

  /// No description provided for @merchantDataSharingCreated.
  ///
  /// In en, this message translates to:
  /// **'Evidence pack created for {institution}.'**
  String merchantDataSharingCreated(Object institution);

  /// No description provided for @merchantDataSharingHash.
  ///
  /// In en, this message translates to:
  /// **'Evidence pack hash'**
  String get merchantDataSharingHash;

  /// No description provided for @merchantDataSharingLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load institution sharing details: {error}'**
  String merchantDataSharingLoadError(Object error);

  /// No description provided for @merchantDataSharingNoticeLabel.
  ///
  /// In en, this message translates to:
  /// **'Consent notice (English)'**
  String get merchantDataSharingNoticeLabel;

  /// No description provided for @merchantDataSharingPeriodHelp.
  ///
  /// In en, this message translates to:
  /// **'Only records already synced to SimpleSales are included. Historical or offline gaps may exist; no customer, staff, supplier, receipt, phone, or free-text details are shared.'**
  String get merchantDataSharingPeriodHelp;

  /// No description provided for @activityProfileChanged.
  ///
  /// In en, this message translates to:
  /// **'Business profile changed'**
  String get activityProfileChanged;

  /// No description provided for @transactionsExpenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Expense · {category}'**
  String transactionsExpenseTitle(Object category);

  /// No description provided for @transactionsExpenseSourceTill.
  ///
  /// In en, this message translates to:
  /// **'Till cash'**
  String get transactionsExpenseSourceTill;

  /// No description provided for @transactionsExpenseSourceOther.
  ///
  /// In en, this message translates to:
  /// **'Other funds'**
  String get transactionsExpenseSourceOther;

  /// No description provided for @servingsActionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Serving actions'**
  String get servingsActionsLabel;

  /// No description provided for @servingsAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add a serving'**
  String get servingsAddAction;

  /// No description provided for @servingsCapacityHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave it empty if you do not know the size. With a size, the app works out what each serving cost you to pour.'**
  String get servingsCapacityHelper;

  /// No description provided for @servingsCapacityHint.
  ///
  /// In en, this message translates to:
  /// **'30'**
  String get servingsCapacityHint;

  /// No description provided for @servingsCapacityLabel.
  ///
  /// In en, this message translates to:
  /// **'Size (optional)'**
  String get servingsCapacityLabel;

  /// No description provided for @servingsCapacityMax.
  ///
  /// In en, this message translates to:
  /// **'Capacity must be {max} or less.'**
  String servingsCapacityMax(Object max);

  /// No description provided for @servingsCapacityPositive.
  ///
  /// In en, this message translates to:
  /// **'The size cannot be less than zero.'**
  String get servingsCapacityPositive;

  /// No description provided for @servingsCapacityValue.
  ///
  /// In en, this message translates to:
  /// **'{capacity} ml'**
  String servingsCapacityValue(Object capacity);

  /// No description provided for @servingsCapacityWholeMl.
  ///
  /// In en, this message translates to:
  /// **'Capacity must be whole millilitres, for example 30 or 45.'**
  String get servingsCapacityWholeMl;

  /// No description provided for @servingsCardName.
  ///
  /// In en, this message translates to:
  /// **'{label} · {capacity} ml'**
  String servingsCardName(Object capacity, Object label);

  /// No description provided for @servingsCardSpoken.
  ///
  /// In en, this message translates to:
  /// **'{name}, {detail}, {price}'**
  String servingsCardSpoken(Object detail, Object name, Object price);

  /// No description provided for @servingsCardSpokenInactive.
  ///
  /// In en, this message translates to:
  /// **'{name}, {detail}, {price}, not sold'**
  String servingsCardSpokenInactive(Object detail, Object name, Object price);

  /// No description provided for @servingsChooseDrink.
  ///
  /// In en, this message translates to:
  /// **'Choose the drink this serving is poured from.'**
  String get servingsChooseDrink;

  /// No description provided for @servingsDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Small serving'**
  String get servingsDefaultName;

  /// No description provided for @servingsEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get servingsEditAction;

  /// No description provided for @servingsFilterByProduct.
  ///
  /// In en, this message translates to:
  /// **'Filter by product'**
  String get servingsFilterByProduct;

  /// No description provided for @servingsEmptyMessageNoPermission.
  ///
  /// In en, this message translates to:
  /// **'No servings have been set up for this shop.'**
  String get servingsEmptyMessageNoPermission;

  /// No description provided for @servingsEmptyMessageOwner.
  ///
  /// In en, this message translates to:
  /// **'Add one to sell fixed-size servings of any drink in your inventory.'**
  String get servingsEmptyMessageOwner;

  /// No description provided for @servingsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No servings yet'**
  String get servingsEmptyTitle;

  /// No description provided for @servingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load the servings. Try again.'**
  String get servingsLoadFailed;

  /// No description provided for @servingsNameAtTillLabel.
  ///
  /// In en, this message translates to:
  /// **'Name at the till'**
  String get servingsNameAtTillLabel;

  /// No description provided for @servingsNameHelper.
  ///
  /// In en, this message translates to:
  /// **'What the cashier taps'**
  String get servingsNameHelper;

  /// No description provided for @servingsNameHint.
  ///
  /// In en, this message translates to:
  /// **'Small serving, Big serving'**
  String get servingsNameHint;

  /// No description provided for @servingsNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give the serving a name, like Small serving or Big serving.'**
  String get servingsNameRequired;

  /// No description provided for @servingsNotSold.
  ///
  /// In en, this message translates to:
  /// **'Not sold'**
  String get servingsNotSold;

  /// No description provided for @servingsPerBottle.
  ///
  /// In en, this message translates to:
  /// **'{count} servings per bottle'**
  String servingsPerBottle(Object count);

  /// No description provided for @servingsPouredFromLabel.
  ///
  /// In en, this message translates to:
  /// **'Poured from'**
  String get servingsPouredFromLabel;

  /// No description provided for @servingsPriceHelper.
  ///
  /// In en, this message translates to:
  /// **'For one serving'**
  String get servingsPriceHelper;

  /// No description provided for @servingsPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Price must be a number, 0 or more.'**
  String get servingsPriceInvalid;

  /// No description provided for @servingsPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price (KSh)'**
  String get servingsPriceLabel;

  /// No description provided for @servingsRetryLoading.
  ///
  /// In en, this message translates to:
  /// **'Try loading again'**
  String get servingsRetryLoading;

  /// No description provided for @servingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the serving. Try again.'**
  String get servingsSaveFailed;

  /// No description provided for @servingsStopSellingAction.
  ///
  /// In en, this message translates to:
  /// **'Stop selling'**
  String get servingsStopSellingAction;

  /// No description provided for @servingsStopSellingMessage.
  ///
  /// In en, this message translates to:
  /// **'{product} servings stop appearing at the till. Sales already recorded are untouched.'**
  String servingsStopSellingMessage(Object product);

  /// No description provided for @servingsStopSellingTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop selling {name}?'**
  String servingsStopSellingTitle(Object name);

  /// No description provided for @servingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Servings / Bottles'**
  String get servingsTitle;

  /// No description provided for @taxSettingsAdminOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the shop admin can change tax settings.'**
  String get taxSettingsAdminOnly;

  /// No description provided for @taxSettingsVatRateLine.
  ///
  /// In en, this message translates to:
  /// **'VAT rate {percent}%'**
  String taxSettingsVatRateLine(Object percent);

  /// No description provided for @taxSettingsVatRateSpoken.
  ///
  /// In en, this message translates to:
  /// **'VAT rate {percent} percent'**
  String taxSettingsVatRateSpoken(Object percent);

  /// No description provided for @taxSettingsWorkedExample.
  ///
  /// In en, this message translates to:
  /// **'A KSh 100 sale carries KSh {vat} VAT, leaving KSh {net} net.'**
  String taxSettingsWorkedExample(Object net, Object vat);

  /// No description provided for @taxSettingsPricesIncludeVatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'On: you type the shelf price and VAT is extracted from it. Off: you type the net price and VAT is added on top.'**
  String get taxSettingsPricesIncludeVatSubtitle;

  /// No description provided for @taxSettingsTillCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Receipts are numbered {tillCode}-000001, and KRA needs that number to match the sequence it has on file. Give each till its own code.'**
  String taxSettingsTillCodeHelp(Object tillCode);

  /// No description provided for @taxSettingsEtimsOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'On — every sale is filed with KRA. Sales keep working with no signal; receipts upload as soon as there is a connection.'**
  String get taxSettingsEtimsOnSubtitle;

  /// No description provided for @taxSettingsEtimsOffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Off — sales are recorded and VAT reports remain available. KRA eTIMS is not activated.'**
  String get taxSettingsEtimsOffSubtitle;

  /// No description provided for @taxSettingsTinNotRegisteredHelp.
  ///
  /// In en, this message translates to:
  /// **'Receipts cannot be issued until this shop\'s KRA PIN is registered. Until then, sales are recorded but no tax invoice is issued.'**
  String get taxSettingsTinNotRegisteredHelp;

  /// No description provided for @taxSettingsWaitForReceiptsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Queued automatically after every sale while online. Sales never wait for it.'**
  String get taxSettingsWaitForReceiptsSubtitle;

  /// No description provided for @taxSettingsTillCodeDialogHelp.
  ///
  /// In en, this message translates to:
  /// **'Letters and digits only. Every till in a shop needs its own code, because KRA rejects two tills issuing the same receipt number.'**
  String get taxSettingsTillCodeDialogHelp;

  /// No description provided for @taxSettingsKraPinDialogHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN exactly as printed on this shop\'s KRA certificate, including the P0 prefix. A PIN issued to the wrong business puts invoices on someone else\'s return.'**
  String get taxSettingsKraPinDialogHelp;

  /// No description provided for @taxSettingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save. Check the phone has storage free.'**
  String get taxSettingsSaveFailed;

  /// No description provided for @taxSettingsApplyAction.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get taxSettingsApplyAction;

  /// No description provided for @taxSettingsChangeAction.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get taxSettingsChangeAction;

  /// No description provided for @taxSettingsEtimsOff.
  ///
  /// In en, this message translates to:
  /// **'eTIMS receipts switched off'**
  String get taxSettingsEtimsOff;

  /// No description provided for @taxSettingsEtimsOn.
  ///
  /// In en, this message translates to:
  /// **'eTIMS receipts switched on'**
  String get taxSettingsEtimsOn;

  /// No description provided for @taxSettingsEtimsSection.
  ///
  /// In en, this message translates to:
  /// **'Tax reporting'**
  String get taxSettingsEtimsSection;

  /// No description provided for @taxSettingsEtimsUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t update eTIMS. Check your connection and try again.'**
  String get taxSettingsEtimsUpdateFailed;

  /// No description provided for @taxSettingsEtimsNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Link this shop to the backend before switching eTIMS on.'**
  String get taxSettingsEtimsNotLinked;

  /// No description provided for @taxSettingsIssueEtimsTitle.
  ///
  /// In en, this message translates to:
  /// **'Issue tax receipts'**
  String get taxSettingsIssueEtimsTitle;

  /// No description provided for @taxSettingsKraPinTitle.
  ///
  /// In en, this message translates to:
  /// **'KRA taxpayer PIN'**
  String get taxSettingsKraPinTitle;

  /// No description provided for @taxSettingsKraUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach KRA. Check the shop is linked and you have a connection, then try again.'**
  String get taxSettingsKraUnreachable;

  /// No description provided for @taxSettingsKraUnreachableRetry.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach KRA. Try again when you have a connection.'**
  String get taxSettingsKraUnreachableRetry;

  /// No description provided for @taxSettingsNotActivatedStatus.
  ///
  /// In en, this message translates to:
  /// **'KRA eTIMS not activated'**
  String get taxSettingsNotActivatedStatus;

  /// No description provided for @taxSettingsNotActivatedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Risiti by PesaStack Limited is the planned provider. Activation stays off until the shop is onboarded and approved.'**
  String get taxSettingsNotActivatedSubtitle;

  /// No description provided for @taxSettingsPricesIncludeVat.
  ///
  /// In en, this message translates to:
  /// **'Prices include VAT'**
  String get taxSettingsPricesIncludeVat;

  /// No description provided for @taxSettingsReceiptNumberingSection.
  ///
  /// In en, this message translates to:
  /// **'Receipt numbering'**
  String get taxSettingsReceiptNumberingSection;

  /// No description provided for @taxSettingsRegisterAction.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get taxSettingsRegisterAction;

  /// No description provided for @taxSettingsRegisterPinFirst.
  ///
  /// In en, this message translates to:
  /// **'Register your KRA taxpayer PIN first.'**
  String get taxSettingsRegisterPinFirst;

  /// No description provided for @taxSettingsRegisteredDevice.
  ///
  /// In en, this message translates to:
  /// **'Registered device'**
  String get taxSettingsRegisteredDevice;

  /// No description provided for @taxSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get taxSettingsSaved;

  /// No description provided for @taxSettingsTillCode.
  ///
  /// In en, this message translates to:
  /// **'Till code'**
  String get taxSettingsTillCode;

  /// No description provided for @taxSettingsTillCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter at least one letter or digit'**
  String get taxSettingsTillCodeRequired;

  /// No description provided for @taxSettingsTinLabel.
  ///
  /// In en, this message translates to:
  /// **'TIN (PIN)'**
  String get taxSettingsTinLabel;

  /// No description provided for @taxSettingsTinNotRegistered.
  ///
  /// In en, this message translates to:
  /// **'TIN not registered'**
  String get taxSettingsTinNotRegistered;

  /// No description provided for @taxSettingsTinRegisteredHelp.
  ///
  /// In en, this message translates to:
  /// **'Invoices are issued against this PIN.'**
  String get taxSettingsTinRegisteredHelp;

  /// No description provided for @taxSettingsTinTooShort.
  ///
  /// In en, this message translates to:
  /// **'A TIN is at least 4 characters'**
  String get taxSettingsTinTooShort;

  /// No description provided for @taxSettingsTinInvalid.
  ///
  /// In en, this message translates to:
  /// **'A KRA PIN is A or P, nine digits, then one letter.'**
  String get taxSettingsTinInvalid;

  /// No description provided for @taxSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tax settings'**
  String get taxSettingsTitle;

  /// No description provided for @taxSettingsVatExempt.
  ///
  /// In en, this message translates to:
  /// **'Exempt — receipts omit the VAT line entirely.'**
  String get taxSettingsVatExempt;

  /// No description provided for @taxSettingsVatSection.
  ///
  /// In en, this message translates to:
  /// **'Value Added Tax'**
  String get taxSettingsVatSection;

  /// No description provided for @taxSettingsExportVatCsv.
  ///
  /// In en, this message translates to:
  /// **'Export VAT return (CSV) — local figures only'**
  String get taxSettingsExportVatCsv;

  /// No description provided for @taxSettingsVatExported.
  ///
  /// In en, this message translates to:
  /// **'VAT CSV exported to {path}'**
  String taxSettingsVatExported(String path);

  /// No description provided for @taxSettingsVatExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the VAT CSV. Check available storage and try again.'**
  String get taxSettingsVatExportFailed;

  /// No description provided for @taxSettingsWaitForReceipts.
  ///
  /// In en, this message translates to:
  /// **'Wait for receipts to be issued'**
  String get taxSettingsWaitForReceipts;

  /// No description provided for @variantAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add variant'**
  String get variantAddTitle;

  /// No description provided for @variantBarcodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Scanning this adds this variant, not the product'**
  String get variantBarcodeHelper;

  /// No description provided for @variantBarcodeHint.
  ///
  /// In en, this message translates to:
  /// **'6001234567892'**
  String get variantBarcodeHint;

  /// No description provided for @variantBarcodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Barcode (optional)'**
  String get variantBarcodeLabel;

  /// No description provided for @variantCostPriceHelper.
  ///
  /// In en, this message translates to:
  /// **'Empty keeps {amount}'**
  String variantCostPriceHelper(Object amount);

  /// No description provided for @variantCostPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Cost price'**
  String get variantCostPriceLabel;

  /// No description provided for @variantCostPriceNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Cost price must be a number, or empty to use {amount}'**
  String variantCostPriceNotANumber(Object amount);

  /// No description provided for @variantCostPriceNotNegative.
  ///
  /// In en, this message translates to:
  /// **'Cost price must be 0 or more'**
  String get variantCostPriceNotNegative;

  /// No description provided for @variantCountableNote.
  ///
  /// In en, this message translates to:
  /// **'Countable — no serving size. One bottle is one Dark.'**
  String get variantCountableNote;

  /// No description provided for @variantEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit variant'**
  String get variantEditTitle;

  /// No description provided for @variantNameHint.
  ///
  /// In en, this message translates to:
  /// **'Dark, Regular, Big cup'**
  String get variantNameHint;

  /// No description provided for @variantNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get variantNameLabel;

  /// No description provided for @variantNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give the variant a name, like Dark or Big cup'**
  String get variantNameRequired;

  /// No description provided for @variantNameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Name must be {max} characters or fewer'**
  String variantNameTooLong(Object max);

  /// No description provided for @variantReorderLevelHelper.
  ///
  /// In en, this message translates to:
  /// **'Warn at or below'**
  String get variantReorderLevelHelper;

  /// No description provided for @variantReorderLevelLabel.
  ///
  /// In en, this message translates to:
  /// **'Reorder level'**
  String get variantReorderLevelLabel;

  /// No description provided for @variantReorderLevelNotNegative.
  ///
  /// In en, this message translates to:
  /// **'Reorder level must be 0 or more'**
  String get variantReorderLevelNotNegative;

  /// No description provided for @variantSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save variant'**
  String get variantSaveAction;

  /// No description provided for @variantSellPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Sell price'**
  String get variantSellPriceLabel;

  /// No description provided for @variantSellPriceNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Selling price must be a number'**
  String get variantSellPriceNotANumber;

  /// No description provided for @variantSellPriceNotNegative.
  ///
  /// In en, this message translates to:
  /// **'Selling price must be 0 or more'**
  String get variantSellPriceNotNegative;

  /// No description provided for @variantSizeHelper.
  ///
  /// In en, this message translates to:
  /// **'Millilitres or litres — 500ml, 0.5L, 1.5 L.'**
  String get variantSizeHelper;

  /// No description provided for @variantSizeLeaveBlankHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave blank if it isn\'t sold by volume'**
  String get variantSizeLeaveBlankHelper;

  /// No description provided for @variantSizeHintLitre.
  ///
  /// In en, this message translates to:
  /// **'0.5L'**
  String get variantSizeHintLitre;

  /// No description provided for @variantSizeHintMillilitre.
  ///
  /// In en, this message translates to:
  /// **'500ml'**
  String get variantSizeHintMillilitre;

  /// No description provided for @variantSizeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Size must be a number, optionally with ml or L — for example 500ml'**
  String get variantSizeInvalid;

  /// No description provided for @variantSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Serving size'**
  String get variantSizeLabel;

  /// No description provided for @variantSizeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the serving size, for example 500ml'**
  String get variantSizeRequired;

  /// No description provided for @variantSizeSuggestionsSpoken.
  ///
  /// In en, this message translates to:
  /// **'Cup sizes you have used before'**
  String get variantSizeSuggestionsSpoken;

  /// No description provided for @variantSkuHelper.
  ///
  /// In en, this message translates to:
  /// **'Your own reference for this variant'**
  String get variantSkuHelper;

  /// No description provided for @variantSkuLabel.
  ///
  /// In en, this message translates to:
  /// **'Stock-keeping code (optional)'**
  String get variantSkuLabel;

  /// No description provided for @variantStartingStockHelper.
  ///
  /// In en, this message translates to:
  /// **'How many you have now'**
  String get variantStartingStockHelper;

  /// No description provided for @variantStartingStockLabel.
  ///
  /// In en, this message translates to:
  /// **'Starting stock'**
  String get variantStartingStockLabel;

  /// No description provided for @variantUnitCup.
  ///
  /// In en, this message translates to:
  /// **'Per cup'**
  String get variantUnitCup;

  /// No description provided for @variantUnitEach.
  ///
  /// In en, this message translates to:
  /// **'Each (countable)'**
  String get variantUnitEach;

  /// No description provided for @variantUnitLabel.
  ///
  /// In en, this message translates to:
  /// **'Measured in'**
  String get variantUnitLabel;

  /// No description provided for @variantUnitLitre.
  ///
  /// In en, this message translates to:
  /// **'Per litre'**
  String get variantUnitLitre;

  /// No description provided for @variantUnitMillilitre.
  ///
  /// In en, this message translates to:
  /// **'Per millilitre'**
  String get variantUnitMillilitre;

  /// No description provided for @chooserSignedInShop.
  ///
  /// In en, this message translates to:
  /// **'Signed-in shop: {shop}'**
  String chooserSignedInShop(Object shop);

  /// No description provided for @chooserHeading.
  ///
  /// In en, this message translates to:
  /// **'Choose how you want to start'**
  String get chooserHeading;

  /// No description provided for @chooserHasShopWarning.
  ///
  /// In en, this message translates to:
  /// **'This device already runs a shop. Setting up again adds a second one, on the same admin account and the same PIN.'**
  String get chooserHasShopWarning;

  /// No description provided for @chooserSignInAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get chooserSignInAction;

  /// No description provided for @chooserSignInAsStaffAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in as staff'**
  String get chooserSignInAsStaffAction;

  /// No description provided for @chooserSetupAnother.
  ///
  /// In en, this message translates to:
  /// **'Set up another shop on this device'**
  String get chooserSetupAnother;

  /// No description provided for @chooserSetupFirst.
  ///
  /// In en, this message translates to:
  /// **'Set up a shop on this device'**
  String get chooserSetupFirst;

  /// No description provided for @chooserSignInHelp.
  ///
  /// In en, this message translates to:
  /// **'Cashiers, managers and admins all sign in with the PIN their shop gave them.'**
  String get chooserSignInHelp;

  /// No description provided for @loginRoleAdmins.
  ///
  /// In en, this message translates to:
  /// **'Admins'**
  String get loginRoleAdmins;

  /// No description provided for @loginRoleManagers.
  ///
  /// In en, this message translates to:
  /// **'Managers'**
  String get loginRoleManagers;

  /// No description provided for @loginRoleCashiers.
  ///
  /// In en, this message translates to:
  /// **'Cashiers'**
  String get loginRoleCashiers;

  /// No description provided for @loginRoleAccountsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No accounts} =1{1 account} other{{count} accounts}}'**
  String loginRoleAccountsCount(num count);

  /// No description provided for @chooserSetupHelp.
  ///
  /// In en, this message translates to:
  /// **'A shop admin sets this device up once. After that, everyone signs in with the PIN they are given. No internet is needed.'**
  String get chooserSetupHelp;

  /// No description provided for @chartNothingToShow.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show yet.'**
  String get chartNothingToShow;

  /// No description provided for @chartSpokenNoValues.
  ///
  /// In en, this message translates to:
  /// **'{title}. No values.'**
  String chartSpokenNoValues(Object title);

  /// No description provided for @chartSpokenPeak.
  ///
  /// In en, this message translates to:
  /// **'{title}. {count, plural, =1{1 value} other{{count} values}}. Highest is {peak} at {value}.'**
  String chartSpokenPeak(num count, Object peak, Object title, Object value);

  /// No description provided for @chartSpokenSelected.
  ///
  /// In en, this message translates to:
  /// **'{title}. Selected {label}. {value}.'**
  String chartSpokenSelected(Object label, Object title, Object value);

  /// No description provided for @chartSpokenBar.
  ///
  /// In en, this message translates to:
  /// **'{label}, {value}'**
  String chartSpokenBar(Object label, Object value);

  /// No description provided for @variantAllSizesLabel.
  ///
  /// In en, this message translates to:
  /// **'All sizes'**
  String get variantAllSizesLabel;

  /// No description provided for @variantOneVariantLabel.
  ///
  /// In en, this message translates to:
  /// **'One variant'**
  String get variantOneVariantLabel;

  /// No description provided for @backupLaterAction.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get backupLaterAction;

  /// No description provided for @backupNowAction.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupNowAction;

  /// No description provided for @backupFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Backup could not be completed. Check storage and try again.'**
  String get backupFailedMessage;

  /// No description provided for @scanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get scanTitle;

  /// No description provided for @scanHoldInsideFrame.
  ///
  /// In en, this message translates to:
  /// **'Hold the barcode inside the frame'**
  String get scanHoldInsideFrame;

  /// No description provided for @scanUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'The camera is not available'**
  String get scanUnavailableTitle;

  /// No description provided for @scanUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'You can still sell this product. Search for it by name on the Sell screen, or use a Bluetooth or USB barcode scanner, which types the code straight into the till.'**
  String get scanUnavailableMessage;

  /// No description provided for @scanBackToSelling.
  ///
  /// In en, this message translates to:
  /// **'Back to selling'**
  String get scanBackToSelling;

  /// No description provided for @scanRetryCamera.
  ///
  /// In en, this message translates to:
  /// **'Try camera again'**
  String get scanRetryCamera;

  /// No description provided for @scanPointAtBarcode.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the barcode'**
  String get scanPointAtBarcode;

  /// No description provided for @scanCodesRead.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 code read} other{{count} codes read}}'**
  String scanCodesRead(num count);

  /// No description provided for @scanDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get scanDone;

  /// No description provided for @scanEnterCodeManually.
  ///
  /// In en, this message translates to:
  /// **'Enter code manually'**
  String get scanEnterCodeManually;

  /// No description provided for @scanFlashOnTooltip.
  ///
  /// In en, this message translates to:
  /// **'Turn the flash on'**
  String get scanFlashOnTooltip;

  /// No description provided for @scanFlashOffTooltip.
  ///
  /// In en, this message translates to:
  /// **'Turn the flash off'**
  String get scanFlashOffTooltip;

  /// No description provided for @scanPermissionDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera access is off'**
  String get scanPermissionDeniedTitle;

  /// No description provided for @scanPermissionDeniedMessage.
  ///
  /// In en, this message translates to:
  /// **'The camera needs permission to read a barcode. Turn camera access on for this app in your phone\'s settings, then try again.'**
  String get scanPermissionDeniedMessage;

  /// No description provided for @scanManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter barcode'**
  String get scanManualTitle;

  /// No description provided for @scanManualLabel.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get scanManualLabel;

  /// No description provided for @scanManualHint.
  ///
  /// In en, this message translates to:
  /// **'Type the digits printed under the barcode'**
  String get scanManualHint;

  /// No description provided for @scanManualAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get scanManualAdd;

  /// No description provided for @scanManualInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'That is not a barcode this till can read'**
  String get scanManualInvalidCode;

  /// No description provided for @signOutTitleNamed.
  ///
  /// In en, this message translates to:
  /// **'Sign out {name}'**
  String signOutTitleNamed(Object name);

  /// No description provided for @signOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutTitle;

  /// No description provided for @signOutDetail.
  ///
  /// In en, this message translates to:
  /// **'The PIN pad comes back for the next person.'**
  String get signOutDetail;

  /// No description provided for @signOutCartWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You have 1 item in the cart} other{You have {count} items in the cart}}'**
  String signOutCartWarningTitle(num count);

  /// No description provided for @signOutCartWarningDetail.
  ///
  /// In en, this message translates to:
  /// **'Nothing has been charged, and signing out clears the cart.'**
  String get signOutCartWarningDetail;

  /// No description provided for @signOutShiftWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Your shift is still open'**
  String get signOutShiftWarningTitle;

  /// No description provided for @signOutShiftWarningDetail.
  ///
  /// In en, this message translates to:
  /// **'The cash you started with is still counted against your shift. You can sign out and reconcile later, but the shift stays open until someone closes it.'**
  String get signOutShiftWarningDetail;

  /// No description provided for @signOutStayAction.
  ///
  /// In en, this message translates to:
  /// **'Stay signed in'**
  String get signOutStayAction;

  /// No description provided for @signOutConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutConfirmAction;

  /// No description provided for @signOutWarningSpoken.
  ///
  /// In en, this message translates to:
  /// **'{title}. {detail}'**
  String signOutWarningSpoken(Object detail, Object title);

  /// No description provided for @sellScanHintSearchProducts.
  ///
  /// In en, this message translates to:
  /// **'Search products...'**
  String get sellScanHintSearchProducts;

  /// No description provided for @sellEnterValidPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number'**
  String get sellEnterValidPhone;

  /// No description provided for @sellTotalOnly.
  ///
  /// In en, this message translates to:
  /// **'Total:'**
  String get sellTotalOnly;

  /// No description provided for @sellScanVariantOnlyMessage.
  ///
  /// In en, this message translates to:
  /// **'{product} is sold as variants, so its own barcode is not enough. Scan one of its variant barcodes, or tap the product to choose.'**
  String sellScanVariantOnlyMessage(Object product);

  /// No description provided for @sellScanVariantOutOfStockMessage.
  ///
  /// In en, this message translates to:
  /// **'{variant} is out of stock.'**
  String sellScanVariantOutOfStockMessage(Object variant);

  /// No description provided for @sellNoVariantsYetHint.
  ///
  /// In en, this message translates to:
  /// **'Add them in Inventory, for example Dark, Regular or Big cup, and they will appear here.'**
  String get sellNoVariantsYetHint;

  /// No description provided for @sellPourOptionTitle.
  ///
  /// In en, this message translates to:
  /// **'{label} · {ml} ml'**
  String sellPourOptionTitle(Object label, Object ml);

  /// No description provided for @settingsBackupsErased.
  ///
  /// In en, this message translates to:
  /// **'Local encrypted backups and their key were erased.'**
  String get settingsBackupsErased;

  /// No description provided for @settingsPaymentChannelIdRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a numeric Till or Paybill number'**
  String get settingsPaymentChannelIdRequired;

  /// No description provided for @settingsCloseAction.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get settingsCloseAction;

  /// No description provided for @inventoryRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {product} from inventory?'**
  String inventoryRemoveTitle(Object product);

  /// No description provided for @inventoryCostPriceNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Cost price must be a number'**
  String get inventoryCostPriceNotANumber;

  /// No description provided for @inventorySellPriceNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Sell price must be a number'**
  String get inventorySellPriceNotANumber;

  /// No description provided for @inventoryStockNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Stock must be a number'**
  String get inventoryStockNotANumber;

  /// No description provided for @inventoryNoVariantsHelper.
  ///
  /// In en, this message translates to:
  /// **'No variants yet. The till will ask for one instead of selling the whole product.'**
  String get inventoryNoVariantsHelper;

  /// No description provided for @inventoryStockIsDerived.
  ///
  /// In en, this message translates to:
  /// **'The variants\' total, kept in step for you'**
  String get inventoryStockIsDerived;

  /// No description provided for @dashboardStaffNameSince.
  ///
  /// In en, this message translates to:
  /// **'{staffName}, since {startTime}'**
  String dashboardStaffNameSince(Object staffName, Object startTime);

  /// No description provided for @dashboardSalesToday.
  ///
  /// In en, this message translates to:
  /// **'Sales today · {scopeLabel}'**
  String dashboardSalesToday(Object scopeLabel);

  /// No description provided for @dashboardSee.
  ///
  /// In en, this message translates to:
  /// **'See all {totalCount}'**
  String dashboardSee(Object totalCount);

  /// No description provided for @dashboardSalesLabel.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get dashboardSalesLabel;

  /// No description provided for @dashboardProfitLabel.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get dashboardProfitLabel;

  /// No description provided for @dashboardAverageSaleLabel.
  ///
  /// In en, this message translates to:
  /// **'Average sale'**
  String get dashboardAverageSaleLabel;

  /// No description provided for @dashboardLowStockNoun.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{product low} other{products low}}'**
  String dashboardLowStockNoun(num count);

  /// No description provided for @dashboardExpectedInDrawer.
  ///
  /// In en, this message translates to:
  /// **'Expected in drawer'**
  String get dashboardExpectedInDrawer;

  /// No description provided for @dashboardNoShiftMessage.
  ///
  /// In en, this message translates to:
  /// **'No shift open. Sales still record, but they will not appear in a shift report.'**
  String get dashboardNoShiftMessage;

  /// No description provided for @dashboardOpenShiftAction.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get dashboardOpenShiftAction;

  /// No description provided for @dashboardOpenShiftSpoken.
  ///
  /// In en, this message translates to:
  /// **'Open shift since {since}. Expected in drawer {expected}. Open the shift.'**
  String dashboardOpenShiftSpoken(Object expected, Object since);

  /// No description provided for @dashboardReorderSection.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get dashboardReorderSection;

  /// No description provided for @dashboardUnitsInStock.
  ///
  /// In en, this message translates to:
  /// **'{qty} in stock'**
  String dashboardUnitsInStock(Object qty);

  /// No description provided for @analyticsAgainstDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'against the {days} days before'**
  String analyticsAgainstDaysBefore(Object days);

  /// No description provided for @dashboardId.
  ///
  /// In en, this message translates to:
  /// **'{id}'**
  String dashboardId(Object id);

  /// No description provided for @loginName.
  ///
  /// In en, this message translates to:
  /// **'{name}, {roleLabel}'**
  String loginName(Object name, Object roleLabel);

  /// No description provided for @loginFilledPINDigitsEntered.
  ///
  /// In en, this message translates to:
  /// **'{filled} of {length} PIN digits entered'**
  String loginFilledPINDigitsEntered(Object filled, Object length);

  /// No description provided for @loginDigit.
  ///
  /// In en, this message translates to:
  /// **'Digit {digit}'**
  String loginDigit(Object digit);

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'{label} is required'**
  String fieldRequired(Object label);

  /// No description provided for @loginSignInAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginSignInAction;

  /// No description provided for @approvalTitle.
  ///
  /// In en, this message translates to:
  /// **'Manager approval'**
  String get approvalTitle;

  /// No description provided for @approvalWrongPin.
  ///
  /// In en, this message translates to:
  /// **'That PIN is not the one on file. Try again.'**
  String get approvalWrongPin;

  /// No description provided for @approvalNoManagers.
  ///
  /// In en, this message translates to:
  /// **'Nobody can approve this yet: add a manager or use the owner sign-in.'**
  String get approvalNoManagers;

  /// No description provided for @approvalPinLabel.
  ///
  /// In en, this message translates to:
  /// **'Your 6-digit PIN'**
  String get approvalPinLabel;

  /// No description provided for @approvalConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approvalConfirmAction;

  /// No description provided for @roleNameOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get roleNameOwner;

  /// No description provided for @roleNameManager.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get roleNameManager;

  /// No description provided for @roleNameCashier.
  ///
  /// In en, this message translates to:
  /// **'Cashier'**
  String get roleNameCashier;

  /// No description provided for @sellPaymentOnAccount.
  ///
  /// In en, this message translates to:
  /// **'On account'**
  String get sellPaymentOnAccount;

  /// No description provided for @sellCreditNoCustomer.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose the customer'**
  String get sellCreditNoCustomer;

  /// No description provided for @sellCreditPickCustomer.
  ///
  /// In en, this message translates to:
  /// **'Who takes this on account?'**
  String get sellCreditPickCustomer;

  /// No description provided for @sellCreditOverLimit.
  ///
  /// In en, this message translates to:
  /// **'{name} would owe {total}.'**
  String sellCreditOverLimit(Object name, Object total);

  /// No description provided for @sellCreditOverLimitAsk.
  ///
  /// In en, this message translates to:
  /// **'{name} would owe {total}.'**
  String sellCreditOverLimitAsk(Object name, Object total);

  /// No description provided for @sellCreditLimitWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Customer is over the credit limit'**
  String get sellCreditLimitWarningTitle;

  /// No description provided for @customerAddInlineAction.
  ///
  /// In en, this message translates to:
  /// **'Add a new customer'**
  String get customerAddInlineAction;

  /// No description provided for @customerSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Customer saved'**
  String get customerSavedTitle;

  /// No description provided for @customerAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'The customer is on the list.'**
  String get customerAddedMessage;

  /// No description provided for @customerEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get customerEditAction;

  /// No description provided for @customersTitle.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get customersTitle;

  /// No description provided for @creditOwedToYou.
  ///
  /// In en, this message translates to:
  /// **'Owed to you'**
  String get creditOwedToYou;

  /// No description provided for @creditOwedByCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No one owes anything} =1{One customer owes} other{{count} customers owe}}'**
  String creditOwedByCount(num count);

  /// No description provided for @creditAging7.
  ///
  /// In en, this message translates to:
  /// **'0–7 days'**
  String get creditAging7;

  /// No description provided for @creditAging30.
  ///
  /// In en, this message translates to:
  /// **'8–30 days'**
  String get creditAging30;

  /// No description provided for @creditAging60.
  ///
  /// In en, this message translates to:
  /// **'31–60 days'**
  String get creditAging60;

  /// No description provided for @creditAgingOver.
  ///
  /// In en, this message translates to:
  /// **'60+ days'**
  String get creditAgingOver;

  /// No description provided for @creditDueDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Contractual due date (optional)'**
  String get creditDueDateLabel;

  /// No description provided for @creditDueDateNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get creditDueDateNotRecorded;

  /// No description provided for @creditDueDateClear.
  ///
  /// In en, this message translates to:
  /// **'Clear due date'**
  String get creditDueDateClear;

  /// No description provided for @creditDueDateEntry.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String creditDueDateEntry(String date);

  /// No description provided for @creditDueAgingTitle.
  ///
  /// In en, this message translates to:
  /// **'Age by contractual due date'**
  String get creditDueAgingTitle;

  /// No description provided for @creditDueCurrent.
  ///
  /// In en, this message translates to:
  /// **'Not past due'**
  String get creditDueCurrent;

  /// No description provided for @creditDueUpTo7.
  ///
  /// In en, this message translates to:
  /// **'1–7 days overdue'**
  String get creditDueUpTo7;

  /// No description provided for @creditDueUpTo30.
  ///
  /// In en, this message translates to:
  /// **'8–30 days overdue'**
  String get creditDueUpTo30;

  /// No description provided for @creditDueOver30.
  ///
  /// In en, this message translates to:
  /// **'31+ days overdue'**
  String get creditDueOver30;

  /// No description provided for @creditDueUnknown.
  ///
  /// In en, this message translates to:
  /// **'No due date'**
  String get creditDueUnknown;

  /// No description provided for @customersFilterOwes.
  ///
  /// In en, this message translates to:
  /// **'Owes money'**
  String get customersFilterOwes;

  /// No description provided for @customersSortName.
  ///
  /// In en, this message translates to:
  /// **'By name'**
  String get customersSortName;

  /// No description provided for @customerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name or number'**
  String get customerSearchHint;

  /// No description provided for @customersEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No customers yet'**
  String get customersEmptyTitle;

  /// No description provided for @customersEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Sell on account and the till keeps the balance here instead of on paper.'**
  String get customersEmptyMessage;

  /// No description provided for @customersNoMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get customersNoMatchesTitle;

  /// No description provided for @customersNoMatchesMessage.
  ///
  /// In en, this message translates to:
  /// **'Nobody matches that search.'**
  String get customersNoMatchesMessage;

  /// No description provided for @customerOwesChip.
  ///
  /// In en, this message translates to:
  /// **'Owes {amount}'**
  String customerOwesChip(Object amount);

  /// No description provided for @customerCreditChip.
  ///
  /// In en, this message translates to:
  /// **'Credit with them {amount}'**
  String customerCreditChip(Object amount);

  /// No description provided for @customerAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add customer'**
  String get customerAddAction;

  /// No description provided for @customerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer name'**
  String get customerNameLabel;

  /// No description provided for @customerLimitLabel.
  ///
  /// In en, this message translates to:
  /// **'Credit limit (KSh)'**
  String get customerLimitLabel;

  /// No description provided for @customerLimitHelper.
  ///
  /// In en, this message translates to:
  /// **'Blank uses the shop default.'**
  String get customerLimitHelper;

  /// No description provided for @customerLimitInvalid.
  ///
  /// In en, this message translates to:
  /// **'A limit is a number of shillings.'**
  String get customerLimitInvalid;

  /// No description provided for @customerNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get customerNotesLabel;

  /// No description provided for @customerSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save customer'**
  String get customerSaveAction;

  /// No description provided for @customerBalanceOwedHeading.
  ///
  /// In en, this message translates to:
  /// **'Owed to the shop'**
  String get customerBalanceOwedHeading;

  /// No description provided for @customerBalanceCreditHeading.
  ///
  /// In en, this message translates to:
  /// **'In credit with the shop'**
  String get customerBalanceCreditHeading;

  /// No description provided for @customerBalanceClearHeading.
  ///
  /// In en, this message translates to:
  /// **'Nothing owed'**
  String get customerBalanceClearHeading;

  /// No description provided for @customerBalanceLimitHeading.
  ///
  /// In en, this message translates to:
  /// **'Limit {limit}. Room {headroom}.'**
  String customerBalanceLimitHeading(Object headroom, Object limit);

  /// No description provided for @customerAddPayment.
  ///
  /// In en, this message translates to:
  /// **'Add payment'**
  String get customerAddPayment;

  /// No description provided for @customerRemindAction.
  ///
  /// In en, this message translates to:
  /// **'Remind'**
  String get customerRemindAction;

  /// No description provided for @customerStatementAction.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get customerStatementAction;

  /// No description provided for @customerDeactivateAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get customerDeactivateAction;

  /// No description provided for @customerDeactivateError.
  ///
  /// In en, this message translates to:
  /// **'{message}'**
  String customerDeactivateError(Object message);

  /// No description provided for @creditDeactivateFailed.
  ///
  /// In en, this message translates to:
  /// **'{message}'**
  String creditDeactivateFailed(Object message);

  /// No description provided for @customerReminderFailed.
  ///
  /// In en, this message translates to:
  /// **'There is no app that could open the message.'**
  String get customerReminderFailed;

  /// No description provided for @creditHistoryLabel.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get creditHistoryLabel;

  /// No description provided for @creditHistoryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this account yet'**
  String get creditHistoryEmptyTitle;

  /// No description provided for @creditHistoryEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'A sale on account or a first payment starts the history.'**
  String get creditHistoryEmptyMessage;

  /// No description provided for @creditEntryCharge.
  ///
  /// In en, this message translates to:
  /// **'Bought on account'**
  String get creditEntryCharge;

  /// No description provided for @creditEntryPayment.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get creditEntryPayment;

  /// No description provided for @creditEntryAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Corrected'**
  String get creditEntryAdjustment;

  /// No description provided for @creditEntryWriteoff.
  ///
  /// In en, this message translates to:
  /// **'Written off'**
  String get creditEntryWriteoff;

  /// No description provided for @creditEntryReturn.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get creditEntryReturn;

  /// No description provided for @customerStatementTitle.
  ///
  /// In en, this message translates to:
  /// **'Statement — {name}'**
  String customerStatementTitle(Object name);

  /// No description provided for @customerStatementBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance: {balance}'**
  String customerStatementBalance(Object balance);

  /// No description provided for @customerStatementShareHint.
  ///
  /// In en, this message translates to:
  /// **'Copy the text, then paste it wherever the customer will read it.'**
  String get customerStatementShareHint;

  /// No description provided for @customerCopyStatement.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get customerCopyStatement;

  /// No description provided for @creditPaymentOwes.
  ///
  /// In en, this message translates to:
  /// **'Currently owes {amount}'**
  String creditPaymentOwes(Object amount);

  /// No description provided for @creditPaymentAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'The amount being paid'**
  String get creditPaymentAmountLabel;

  /// No description provided for @creditPaymentAmountHelper.
  ///
  /// In en, this message translates to:
  /// **'The full balance is pre-filled.'**
  String get creditPaymentAmountHelper;

  /// No description provided for @creditPaymentAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'A payment is more than zero.'**
  String get creditPaymentAmountInvalid;

  /// No description provided for @creditPaymentCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get creditPaymentCash;

  /// No description provided for @creditPaymentMpesa.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa'**
  String get creditPaymentMpesa;

  /// No description provided for @creditPaymentCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa code'**
  String get creditPaymentCodeLabel;

  /// No description provided for @creditPaymentConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Take the payment'**
  String get creditPaymentConfirmAction;

  /// No description provided for @creditPaymentTaken.
  ///
  /// In en, this message translates to:
  /// **'{name} paid {amount}.'**
  String creditPaymentTaken(Object amount, Object name);

  /// No description provided for @creditRepaymentTakenTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment taken'**
  String get creditRepaymentTakenTitle;

  /// No description provided for @activityCreditRepayment.
  ///
  /// In en, this message translates to:
  /// **'Credit payment taken'**
  String get activityCreditRepayment;

  /// No description provided for @activityCreditAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Credit account adjusted'**
  String get activityCreditAdjusted;

  /// No description provided for @loginPinLabel.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get loginPinLabel;

  /// No description provided for @analyticsYourSalesTitle.
  ///
  /// In en, this message translates to:
  /// **'Your sales'**
  String get analyticsYourSalesTitle;

  /// No description provided for @receiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Receive stock'**
  String get receiveTitle;

  /// No description provided for @receiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record what arrived and what you paid for it.'**
  String get receiveSubtitle;

  /// No description provided for @receiveSupplierLabel.
  ///
  /// In en, this message translates to:
  /// **'Supplier'**
  String get receiveSupplierLabel;

  /// No description provided for @receiveNoSupplier.
  ///
  /// In en, this message translates to:
  /// **'No supplier'**
  String get receiveNoSupplier;

  /// No description provided for @receivePaymentSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'How the delivery is funded'**
  String get receivePaymentSourceLabel;

  /// No description provided for @receivePaidNow.
  ///
  /// In en, this message translates to:
  /// **'Paid now'**
  String get receivePaidNow;

  /// No description provided for @receiveSupplierCredit.
  ///
  /// In en, this message translates to:
  /// **'Owe the supplier'**
  String get receiveSupplierCredit;

  /// No description provided for @receiveOtherFunding.
  ///
  /// In en, this message translates to:
  /// **'Paid from another source'**
  String get receiveOtherFunding;

  /// No description provided for @supplierDueDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Supplier invoice due date'**
  String get supplierDueDateLabel;

  /// No description provided for @supplierDueDateNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get supplierDueDateNotRecorded;

  /// No description provided for @supplierDueDateClear.
  ///
  /// In en, this message translates to:
  /// **'Clear supplier due date'**
  String get supplierDueDateClear;

  /// No description provided for @supplierCreditRequiresSupplier.
  ///
  /// In en, this message translates to:
  /// **'Choose a supplier before recording this delivery on credit.'**
  String get supplierCreditRequiresSupplier;

  /// No description provided for @supplierOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding: {amount}'**
  String supplierOutstanding(Object amount);

  /// No description provided for @supplierInvoiceDueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date: {date}'**
  String supplierInvoiceDueDate(Object date);

  /// No description provided for @supplierInvoiceDueDateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Due date not recorded'**
  String get supplierInvoiceDueDateUnknown;

  /// No description provided for @supplierPayAction.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get supplierPayAction;

  /// No description provided for @supplierPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay supplier'**
  String get supplierPaymentTitle;

  /// No description provided for @supplierPaymentAmount.
  ///
  /// In en, this message translates to:
  /// **'Payment amount (KSh)'**
  String get supplierPaymentAmount;

  /// No description provided for @supplierPaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get supplierPaymentMethod;

  /// No description provided for @supplierPaymentCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get supplierPaymentCash;

  /// No description provided for @supplierPaymentMpesa.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa'**
  String get supplierPaymentMpesa;

  /// No description provided for @supplierPaymentBankTransfer.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer'**
  String get supplierPaymentBankTransfer;

  /// No description provided for @supplierPaymentReference.
  ///
  /// In en, this message translates to:
  /// **'Reference (optional)'**
  String get supplierPaymentReference;

  /// No description provided for @supplierPaymentSave.
  ///
  /// In en, this message translates to:
  /// **'Save payment'**
  String get supplierPaymentSave;

  /// No description provided for @supplierPaymentSaved.
  ///
  /// In en, this message translates to:
  /// **'Supplier payment recorded.'**
  String get supplierPaymentSaved;

  /// No description provided for @supplierPaymentFailure.
  ///
  /// In en, this message translates to:
  /// **'The supplier payment could not be recorded.'**
  String get supplierPaymentFailure;

  /// No description provided for @supplierPayablesFromOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'Supplier payables from other devices'**
  String get supplierPayablesFromOtherDevices;

  /// No description provided for @supplierPayableSyncedFromAnotherDevice.
  ///
  /// In en, this message translates to:
  /// **'Synced from another device. Record payments on the originating till.'**
  String get supplierPayableSyncedFromAnotherDevice;

  /// No description provided for @receiveSupplierRefLabel.
  ///
  /// In en, this message translates to:
  /// **'Invoice or delivery note number'**
  String get receiveSupplierRefLabel;

  /// No description provided for @receiveSupplierRefHint.
  ///
  /// In en, this message translates to:
  /// **'The number on the supplier\'s paper.'**
  String get receiveSupplierRefHint;

  /// No description provided for @receiveLinesLabel.
  ///
  /// In en, this message translates to:
  /// **'What arrived'**
  String get receiveLinesLabel;

  /// No description provided for @receiveAddProductAction.
  ///
  /// In en, this message translates to:
  /// **'Add a product'**
  String get receiveAddProductAction;

  /// No description provided for @receiveQtyLabel.
  ///
  /// In en, this message translates to:
  /// **'How many'**
  String get receiveQtyLabel;

  /// No description provided for @receiveUnitCostLabel.
  ///
  /// In en, this message translates to:
  /// **'Cost each (KSh)'**
  String get receiveUnitCostLabel;

  /// No description provided for @receiveLineTotal.
  ///
  /// In en, this message translates to:
  /// **'Line total: {total}'**
  String receiveLineTotal(Object total);

  /// No description provided for @receiveTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'What the delivery cost'**
  String get receiveTotalLabel;

  /// No description provided for @receivePostAction.
  ///
  /// In en, this message translates to:
  /// **'Post it'**
  String get receivePostAction;

  /// No description provided for @receiveRemoveLineAction.
  ///
  /// In en, this message translates to:
  /// **'Remove this line'**
  String get receiveRemoveLineAction;

  /// No description provided for @receiveSearchLabel.
  ///
  /// In en, this message translates to:
  /// **'Search the catalogue'**
  String get receiveSearchLabel;

  /// No description provided for @receiveAlreadyOn.
  ///
  /// In en, this message translates to:
  /// **'Already on this delivery: {count}'**
  String receiveAlreadyOn(Object count);

  /// No description provided for @receiveNoLines.
  ///
  /// In en, this message translates to:
  /// **'Add at least one thing that arrived.'**
  String get receiveNoLines;

  /// No description provided for @receiveFailed.
  ///
  /// In en, this message translates to:
  /// **'The delivery could not be recorded. Nothing has changed.'**
  String get receiveFailed;

  /// No description provided for @receiveDone.
  ///
  /// In en, this message translates to:
  /// **'The stock is on the shelf and the costs are up to date.'**
  String get receiveDone;

  /// No description provided for @receiveAddSupplierAction.
  ///
  /// In en, this message translates to:
  /// **'Add a supplier'**
  String get receiveAddSupplierAction;

  /// No description provided for @receiveDraftRestored.
  ///
  /// In en, this message translates to:
  /// **'A half-finished delivery was brought back.'**
  String get receiveDraftRestored;

  /// No description provided for @receiveDraftDiscarded.
  ///
  /// In en, this message translates to:
  /// **'The half-finished delivery was thrown away.'**
  String get receiveDraftDiscarded;

  /// No description provided for @receiveDraftDiscardAction.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get receiveDraftDiscardAction;

  /// No description provided for @receiveDraftDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this half-finished delivery?'**
  String get receiveDraftDiscardTitle;

  /// No description provided for @receiveDraftDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'What you scanned in goes away for good. The stock and the costs are untouched.'**
  String get receiveDraftDiscardMessage;

  /// No description provided for @receiveDraftDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard it'**
  String get receiveDraftDiscardConfirm;

  /// No description provided for @receiveDraftAction.
  ///
  /// In en, this message translates to:
  /// **'Resume delivery'**
  String get receiveDraftAction;

  /// No description provided for @receiveQtyValue.
  ///
  /// In en, this message translates to:
  /// **'{qty}'**
  String receiveQtyValue(Object qty);

  /// No description provided for @receiveDeliveriesAction.
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get receiveDeliveriesAction;

  /// No description provided for @receiveHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get receiveHistoryTitle;

  /// No description provided for @receiveHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No deliveries recorded yet. Receiving stock gets you one here.'**
  String get receiveHistoryEmpty;

  /// No description provided for @receiveReceiptCost.
  ///
  /// In en, this message translates to:
  /// **'Cost {total}'**
  String receiveReceiptCost(Object total);

  /// No description provided for @receiveViewAction.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get receiveViewAction;

  /// No description provided for @supplierAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a supplier'**
  String get supplierAddTitle;

  /// No description provided for @supplierAddSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The name of the shop or person you buy from, and the number to order on.'**
  String get supplierAddSubtitle;

  /// No description provided for @supplierNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Supplier name'**
  String get supplierNameLabel;

  /// No description provided for @supplierNameTooShort.
  ///
  /// In en, this message translates to:
  /// **'Enter the supplier\'s name.'**
  String get supplierNameTooShort;

  /// No description provided for @supplierNameAlreadyOnList.
  ///
  /// In en, this message translates to:
  /// **'That supplier is already on the list.'**
  String get supplierNameAlreadyOnList;

  /// No description provided for @supplierPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get supplierPhoneLabel;

  /// No description provided for @supplierPhoneHelper.
  ///
  /// In en, this message translates to:
  /// **'For ordering later. 07…, 01… or 254…'**
  String get supplierPhoneHelper;

  /// No description provided for @supplierPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'That is not a Kenyan number. Use 07…, 01…, +254… or 254…'**
  String get supplierPhoneInvalid;

  /// No description provided for @supplierSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save supplier'**
  String get supplierSaveAction;

  /// No description provided for @supplierSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'{message}'**
  String supplierSaveFailed(Object message);

  /// No description provided for @receiveVoidAction.
  ///
  /// In en, this message translates to:
  /// **'Void delivery'**
  String get receiveVoidAction;

  /// No description provided for @receiveVoidTitle.
  ///
  /// In en, this message translates to:
  /// **'Void this delivery?'**
  String get receiveVoidTitle;

  /// No description provided for @receiveVoidMessage.
  ///
  /// In en, this message translates to:
  /// **'The stock it brought goes back off the shelf, and its cost comes off the history. This cannot be undone.'**
  String get receiveVoidMessage;

  /// No description provided for @receiveVoidConfirm.
  ///
  /// In en, this message translates to:
  /// **'Void delivery'**
  String get receiveVoidConfirm;

  /// No description provided for @receiveVoided.
  ///
  /// In en, this message translates to:
  /// **'The delivery was voided. The stock went back off the shelf.'**
  String get receiveVoided;

  /// No description provided for @receiveVoidFailed.
  ///
  /// In en, this message translates to:
  /// **'{message}'**
  String receiveVoidFailed(Object message);

  /// No description provided for @receiveVoidedBy.
  ///
  /// In en, this message translates to:
  /// **'Voided'**
  String get receiveVoidedBy;

  /// No description provided for @transactionsReturnedBadge.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get transactionsReturnedBadge;

  /// No description provided for @transactionsPartlyReturnedBadge.
  ///
  /// In en, this message translates to:
  /// **'Partly returned'**
  String get transactionsPartlyReturnedBadge;

  /// No description provided for @returnTitle.
  ///
  /// In en, this message translates to:
  /// **'Return items'**
  String get returnTitle;

  /// No description provided for @returnHistoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Already returned'**
  String get returnHistoryLabel;

  /// No description provided for @returnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what is coming back, say why, and choose how the money goes back.'**
  String get returnSubtitle;

  /// No description provided for @returnReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Why is it coming back?'**
  String get returnReasonLabel;

  /// No description provided for @returnReasonHint.
  ///
  /// In en, this message translates to:
  /// **'For example: the customer changed their mind.'**
  String get returnReasonHint;

  /// No description provided for @returnMethodLabel.
  ///
  /// In en, this message translates to:
  /// **'How should the money go back?'**
  String get returnMethodLabel;

  /// No description provided for @returnMethodCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get returnMethodCash;

  /// No description provided for @returnMethodMpesa.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa'**
  String get returnMethodMpesa;

  /// No description provided for @returnRefundLabel.
  ///
  /// In en, this message translates to:
  /// **'Money to give back'**
  String get returnRefundLabel;

  /// No description provided for @returnConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Give it back'**
  String get returnConfirmAction;

  /// No description provided for @returnNoLines.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one thing to give back.'**
  String get returnNoLines;

  /// No description provided for @returnReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Say why it is coming back.'**
  String get returnReasonRequired;

  /// No description provided for @returnFailed.
  ///
  /// In en, this message translates to:
  /// **'The return could not be recorded. Nothing has changed.'**
  String get returnFailed;

  /// No description provided for @returnNoShiftOpen.
  ///
  /// In en, this message translates to:
  /// **'Open a shift first, so the money can come out of the drawer.'**
  String get returnNoShiftOpen;

  /// No description provided for @returnUnverifiedPayment.
  ///
  /// In en, this message translates to:
  /// **'That payment was never confirmed, so it cannot be given back yet.'**
  String get returnUnverifiedPayment;

  /// No description provided for @returnMoreThanSold.
  ///
  /// In en, this message translates to:
  /// **'More was returned than was sold on that line.'**
  String get returnMoreThanSold;

  /// No description provided for @returnLineGone.
  ///
  /// In en, this message translates to:
  /// **'That line is no longer on the sale.'**
  String get returnLineGone;

  /// No description provided for @returnLineAllReturned.
  ///
  /// In en, this message translates to:
  /// **'All returned'**
  String get returnLineAllReturned;

  /// No description provided for @returnLineRemaining.
  ///
  /// In en, this message translates to:
  /// **'{qty} left'**
  String returnLineRemaining(Object qty);

  /// No description provided for @returnRestockLabel.
  ///
  /// In en, this message translates to:
  /// **'Put it back on the shelf'**
  String get returnRestockLabel;

  /// No description provided for @returnWriteOffLabel.
  ///
  /// In en, this message translates to:
  /// **'Write it off (damaged or expired)'**
  String get returnWriteOffLabel;

  /// No description provided for @returnLessAction.
  ///
  /// In en, this message translates to:
  /// **'Return less'**
  String get returnLessAction;

  /// No description provided for @returnMoreAction.
  ///
  /// In en, this message translates to:
  /// **'Return more'**
  String get returnMoreAction;

  /// No description provided for @returnDone.
  ///
  /// In en, this message translates to:
  /// **'Returned. The money is on its way back.'**
  String get returnDone;

  /// No description provided for @analyticsShiftsSection.
  ///
  /// In en, this message translates to:
  /// **'Shifts'**
  String get analyticsShiftsSection;

  /// No description provided for @analyticsShiftsCount.
  ///
  /// In en, this message translates to:
  /// **'Shifts'**
  String get analyticsShiftsCount;

  /// No description provided for @analyticsShiftsClosed.
  ///
  /// In en, this message translates to:
  /// **'{closed} closed'**
  String analyticsShiftsClosed(Object closed);

  /// No description provided for @analyticsShiftsExpected.
  ///
  /// In en, this message translates to:
  /// **'Cash expected'**
  String get analyticsShiftsExpected;

  /// No description provided for @analyticsShiftsCounted.
  ///
  /// In en, this message translates to:
  /// **'Cash counted'**
  String get analyticsShiftsCounted;

  /// No description provided for @analyticsNoShifts.
  ///
  /// In en, this message translates to:
  /// **'No shifts in this period'**
  String get analyticsNoShifts;

  /// No description provided for @analyticsNoShiftsHint.
  ///
  /// In en, this message translates to:
  /// **'When a shift is opened and counted, it appears here with what the drawer should have held and what was actually in it.'**
  String get analyticsNoShiftsHint;

  /// No description provided for @loginChooseShopTitle.
  ///
  /// In en, this message translates to:
  /// **'Which shop are you opening?'**
  String get loginChooseShopTitle;

  /// No description provided for @loginChooseShopSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This phone has {count} shops. Choose the one you are working in.'**
  String loginChooseShopSubtitle(Object count);

  /// No description provided for @loginChooseShopAction.
  ///
  /// In en, this message translates to:
  /// **'Choose a different shop'**
  String get loginChooseShopAction;

  /// No description provided for @loginCurrentShopLabel.
  ///
  /// In en, this message translates to:
  /// **'Now signing in to {shop}'**
  String loginCurrentShopLabel(Object shop);

  /// No description provided for @backToPinPadAction.
  ///
  /// In en, this message translates to:
  /// **'Back to PIN pad'**
  String get backToPinPadAction;

  /// No description provided for @staffLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in as staff'**
  String get staffLoginTitle;

  /// No description provided for @staffUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get staffUsernameLabel;

  /// No description provided for @staffPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get staffPasswordLabel;

  /// No description provided for @loginWrongCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong username or password'**
  String get loginWrongCredentials;

  /// No description provided for @loginNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the shop server. Try again.'**
  String get loginNetworkError;

  /// No description provided for @loginAccountAccessRevoked.
  ///
  /// In en, this message translates to:
  /// **'This shop profile is no longer authorized. Connect to the server or contact an administrator before signing in.'**
  String get loginAccountAccessRevoked;

  /// No description provided for @permissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your till'**
  String get permissionsTitle;

  /// No description provided for @permissionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'These two let the till do its job. You can skip either one and change it later in Settings.'**
  String get permissionsSubtitle;

  /// No description provided for @permissionsCameraTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get permissionsCameraTitle;

  /// No description provided for @permissionsCameraWhy.
  ///
  /// In en, this message translates to:
  /// **'Scan barcodes with the handset camera, and photograph a product for its tile.'**
  String get permissionsCameraWhy;

  /// No description provided for @permissionsBluetoothTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get permissionsBluetoothTitle;

  /// No description provided for @permissionsBluetoothWhy.
  ///
  /// In en, this message translates to:
  /// **'Send receipts to a Bluetooth receipt printer.'**
  String get permissionsBluetoothWhy;

  /// No description provided for @permissionsAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get permissionsAllow;

  /// No description provided for @permissionsAllowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get permissionsAllowed;

  /// No description provided for @permissionsOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get permissionsOpenSettings;

  /// No description provided for @permissionsContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get permissionsContinue;

  /// No description provided for @permissionsOptionalNote.
  ///
  /// In en, this message translates to:
  /// **'None of these are required. A till with a barcode scanner and no camera can still sell everything.'**
  String get permissionsOptionalNote;

  /// No description provided for @permissionsMatrixTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissionsMatrixTitle;

  /// No description provided for @permissionsMatrixOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the owner can change permissions.'**
  String get permissionsMatrixOwnerOnly;

  /// No description provided for @permissionsMatrixRolePermissions.
  ///
  /// In en, this message translates to:
  /// **'Role permissions'**
  String get permissionsMatrixRolePermissions;

  /// No description provided for @permissionsMatrixManager.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get permissionsMatrixManager;

  /// No description provided for @permissionsMatrixCashier.
  ///
  /// In en, this message translates to:
  /// **'Cashier'**
  String get permissionsMatrixCashier;

  /// No description provided for @permissionsMatrixStaffOverrides.
  ///
  /// In en, this message translates to:
  /// **'Staff overrides'**
  String get permissionsMatrixStaffOverrides;

  /// No description provided for @permissionsMatrixStaffMember.
  ///
  /// In en, this message translates to:
  /// **'Staff member'**
  String get permissionsMatrixStaffMember;

  /// No description provided for @permissionsMatrixNoOverride.
  ///
  /// In en, this message translates to:
  /// **'No individual override'**
  String get permissionsMatrixNoOverride;

  /// No description provided for @permissionsMatrixIndividualOverride.
  ///
  /// In en, this message translates to:
  /// **'Individual override'**
  String get permissionsMatrixIndividualOverride;

  /// No description provided for @permissionsMatrixRoleDefault.
  ///
  /// In en, this message translates to:
  /// **'Uses role default'**
  String get permissionsMatrixRoleDefault;

  /// No description provided for @permissionsMatrixReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to role default'**
  String get permissionsMatrixReset;

  /// No description provided for @permissionsMatrixAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get permissionsMatrixAllow;

  /// No description provided for @permissionsMatrixApproval.
  ///
  /// In en, this message translates to:
  /// **'Approval'**
  String get permissionsMatrixApproval;

  /// No description provided for @permissionsMatrixDeny.
  ///
  /// In en, this message translates to:
  /// **'Deny'**
  String get permissionsMatrixDeny;

  /// No description provided for @blackbeeSeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Seed BlackBee products'**
  String get blackbeeSeedTitle;

  /// No description provided for @blackbeeSeedAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get blackbeeSeedAdded;

  /// No description provided for @blackbeeSeedPriceRequired.
  ///
  /// In en, this message translates to:
  /// **'Price and selling price required'**
  String get blackbeeSeedPriceRequired;

  /// No description provided for @incomingPaymentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Incoming M-Pesa'**
  String get incomingPaymentsTitle;

  /// No description provided for @incomingPaymentsManagerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only a manager can view incoming payments.'**
  String get incomingPaymentsManagerOnly;

  /// No description provided for @incomingPaymentsUnclaimed.
  ///
  /// In en, this message translates to:
  /// **'Unclaimed'**
  String get incomingPaymentsUnclaimed;

  /// No description provided for @incomingPaymentsClaimed.
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get incomingPaymentsClaimed;

  /// No description provided for @incomingPaymentsIgnored.
  ///
  /// In en, this message translates to:
  /// **'Ignored'**
  String get incomingPaymentsIgnored;

  /// No description provided for @incomingPaymentsDisputed.
  ///
  /// In en, this message translates to:
  /// **'Disputed'**
  String get incomingPaymentsDisputed;

  /// No description provided for @incomingPaymentsNewNotice.
  ///
  /// In en, this message translates to:
  /// **'New unclaimed M-Pesa payment received.'**
  String get incomingPaymentsNewNotice;

  /// No description provided for @incomingPaymentsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Incoming payments could not be loaded.'**
  String get incomingPaymentsLoadFailed;

  /// No description provided for @incomingPaymentsSetAsideTitle.
  ///
  /// In en, this message translates to:
  /// **'Set payment aside'**
  String get incomingPaymentsSetAsideTitle;

  /// No description provided for @incomingPaymentsReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get incomingPaymentsReason;

  /// No description provided for @incomingPaymentsSetAsideAction.
  ///
  /// In en, this message translates to:
  /// **'Set aside'**
  String get incomingPaymentsSetAsideAction;

  /// No description provided for @incomingPaymentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No payments here.'**
  String get incomingPaymentsEmpty;

  /// No description provided for @incomingPaymentsSetAsideFailed.
  ///
  /// In en, this message translates to:
  /// **'The payment could not be set aside.'**
  String get incomingPaymentsSetAsideFailed;

  /// No description provided for @onboardingImportedProducts.
  ///
  /// In en, this message translates to:
  /// **'Imported {products} products.'**
  String onboardingImportedProducts(Object products);

  /// No description provided for @ownerLabelRequired.
  ///
  /// In en, this message translates to:
  /// **'{label} is required'**
  String ownerLabelRequired(Object label);

  /// No description provided for @reportsShowingSales.
  ///
  /// In en, this message translates to:
  /// **'Showing {length} of {unfilteredCount} sales.'**
  String reportsShowingSales(Object length, Object unfilteredCount);

  /// No description provided for @reportsChange.
  ///
  /// In en, this message translates to:
  /// **'change {amount}'**
  String reportsChange(Object amount);

  /// No description provided for @reportsStaffName.
  ///
  /// In en, this message translates to:
  /// **'{staffName}, {detail}, {amount}'**
  String reportsStaffName(Object amount, Object detail, Object staffName);

  /// No description provided for @reportsExpectedTill.
  ///
  /// In en, this message translates to:
  /// **'Expected in till {amount}'**
  String reportsExpectedTill(Object amount);

  /// No description provided for @taxVatRatePercent.
  ///
  /// In en, this message translates to:
  /// **'{vatRatePercent}%'**
  String taxVatRatePercent(Object vatRatePercent);

  /// No description provided for @taxTaxpayerPIN.
  ///
  /// In en, this message translates to:
  /// **'Taxpayer PIN {tin}'**
  String taxTaxpayerPIN(Object tin);

  /// No description provided for @inventoryStockqtyStock.
  ///
  /// In en, this message translates to:
  /// **'{stockqty} in stock'**
  String inventoryStockqtyStock(Object stockqty);

  /// No description provided for @inventoryNameStock.
  ///
  /// In en, this message translates to:
  /// **'{name}, {amount}, {stockqty} in stock'**
  String inventoryNameStock(Object amount, Object name, Object stockqty);

  /// No description provided for @inventoryBarcodeAlready.
  ///
  /// In en, this message translates to:
  /// **'That barcode is already on {name}.'**
  String inventoryBarcodeAlready(Object name);

  /// No description provided for @inventoryEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String inventoryEdit(Object name);

  /// No description provided for @inventoryBarcodeAlreadyUsedAnother.
  ///
  /// In en, this message translates to:
  /// **'Barcode {code} is already used by another product or variant.'**
  String inventoryBarcodeAlreadyUsedAnother(Object code);

  /// No description provided for @inventoryBarcodeAlready2.
  ///
  /// In en, this message translates to:
  /// **'Barcode {code} is already on {name}.'**
  String inventoryBarcodeAlready2(Object code, Object name);

  /// No description provided for @inventoryLabelMustNumberEmpty.
  ///
  /// In en, this message translates to:
  /// **'{label} must be a number, or empty if not sold in portions'**
  String inventoryLabelMustNumberEmpty(Object label);

  /// No description provided for @inventoryLabelMust0.
  ///
  /// In en, this message translates to:
  /// **'{label} must be 0 or more'**
  String inventoryLabelMust0(Object label);

  /// No description provided for @inventoryRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {barcode}'**
  String inventoryRemove(Object barcode);

  /// No description provided for @inventoryQuantity.
  ///
  /// In en, this message translates to:
  /// **'{quantity}'**
  String inventoryQuantity(Object quantity);

  /// No description provided for @dashboardGreetingAnonymous.
  ///
  /// In en, this message translates to:
  /// **'{greeting}.'**
  String dashboardGreetingAnonymous(Object greeting);

  /// No description provided for @dashboardGreetingNamed.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}.'**
  String dashboardGreetingNamed(Object greeting, Object name);

  /// No description provided for @dashboardScopeShop.
  ///
  /// In en, this message translates to:
  /// **'the whole shop'**
  String get dashboardScopeShop;

  /// No description provided for @dashboardScopeOwn.
  ///
  /// In en, this message translates to:
  /// **'just you'**
  String get dashboardScopeOwn;

  /// No description provided for @dashboardGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get dashboardGreetingMorning;

  /// No description provided for @dashboardGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get dashboardGreetingAfternoon;

  /// No description provided for @dashboardGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get dashboardGreetingEvening;

  /// No description provided for @dashboardSalesByHour.
  ///
  /// In en, this message translates to:
  /// **'Sales by hour'**
  String get dashboardSalesByHour;

  /// No description provided for @dashboardPeakHourSpoken.
  ///
  /// In en, this message translates to:
  /// **'Busiest at {hour}, {amount}.'**
  String dashboardPeakHourSpoken(Object amount, Object hour);

  /// No description provided for @dashboardNoSalesTitle.
  ///
  /// In en, this message translates to:
  /// **'No sales today'**
  String get dashboardNoSalesTitle;

  /// No description provided for @dashboardNoSalesTodayBody.
  ///
  /// In en, this message translates to:
  /// **'That\'s normal if you haven\'t opened yet.'**
  String get dashboardNoSalesTodayBody;

  /// No description provided for @dashboardNoSalesFirstBody.
  ///
  /// In en, this message translates to:
  /// **'Sales will appear here as soon as the first sale goes through the till.'**
  String get dashboardNoSalesFirstBody;

  /// No description provided for @liveStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get liveStatusConnected;

  /// No description provided for @liveStatusUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {when}'**
  String liveStatusUpdated(Object when);

  /// No description provided for @liveStatusJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get liveStatusJustNow;

  /// No description provided for @liveStatusMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}} ago'**
  String liveStatusMinutes(num count);

  /// No description provided for @liveStatusHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}} ago'**
  String liveStatusHours(num count);

  /// No description provided for @liveStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get liveStatusConnecting;

  /// No description provided for @liveStatusReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get liveStatusReconnecting;

  /// No description provided for @dashboardAllClear.
  ///
  /// In en, this message translates to:
  /// **'All clear'**
  String get dashboardAllClear;

  /// No description provided for @analyticsTransactionCaption.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction} other{{count} transactions}}'**
  String analyticsTransactionCaption(num count);

  /// No description provided for @analyticsMarginCaption.
  ///
  /// In en, this message translates to:
  /// **'{margin}% margin'**
  String analyticsMarginCaption(Object margin);

  /// No description provided for @analyticsAvgBasketCaption.
  ///
  /// In en, this message translates to:
  /// **'per sale'**
  String get analyticsAvgBasketCaption;

  /// No description provided for @analyticsSalesLabel.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get analyticsSalesLabel;

  /// No description provided for @analyticsTopProductsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 product sold} other{{count} products sold}}'**
  String analyticsTopProductsCount(num count);

  /// No description provided for @saleDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sale details'**
  String get saleDetailsTitle;

  /// No description provided for @saleDetailsWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get saleDetailsWhen;

  /// No description provided for @saleDetailsWhere.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get saleDetailsWhere;

  /// No description provided for @saleDetailsHow.
  ///
  /// In en, this message translates to:
  /// **'How it was paid'**
  String get saleDetailsHow;

  /// No description provided for @saleDetailsWho.
  ///
  /// In en, this message translates to:
  /// **'Who sold it'**
  String get saleDetailsWho;

  /// No description provided for @saleDetailsWhat.
  ///
  /// In en, this message translates to:
  /// **'What was sold'**
  String get saleDetailsWhat;

  /// No description provided for @saleDetailsNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items were recorded on this sale.'**
  String get saleDetailsNoItems;

  /// No description provided for @saleDetailsReference.
  ///
  /// In en, this message translates to:
  /// **'Reference {reference}'**
  String saleDetailsReference(Object reference);

  /// No description provided for @saleDetailsTendered.
  ///
  /// In en, this message translates to:
  /// **'Tendered {tendered} · change {change}'**
  String saleDetailsTendered(Object change, Object tendered);

  /// No description provided for @saleDetailsQuantity.
  ///
  /// In en, this message translates to:
  /// **'{quantity} ×'**
  String saleDetailsQuantity(Object quantity);

  /// No description provided for @transactionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactionsTitle;

  /// No description provided for @transactionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sale in the last 14 days} other{{count} sales in the last 14 days}}'**
  String transactionsSubtitle(num count);

  /// No description provided for @transactionsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No sales yet'**
  String get transactionsEmptyTitle;

  /// No description provided for @transactionsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Every sale rung up at this till is listed here, with who sold it.'**
  String get transactionsEmptyMessage;

  /// No description provided for @transactionsEmptyOwnTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing sold yet today'**
  String get transactionsEmptyOwnTitle;

  /// No description provided for @transactionsEmptyOwnMessage.
  ///
  /// In en, this message translates to:
  /// **'You have not rung up any sales on this till yet. Sign in as a manager or owner to see the whole shop.'**
  String get transactionsEmptyOwnMessage;

  /// No description provided for @transactionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'That list could not be loaded.'**
  String get transactionsLoadFailed;

  /// No description provided for @transactionsSoldBy.
  ///
  /// In en, this message translates to:
  /// **'Sold by {name}'**
  String transactionsSoldBy(Object name);

  /// No description provided for @transactionsAuditBy.
  ///
  /// In en, this message translates to:
  /// **'Logged as {name}'**
  String transactionsAuditBy(Object name);

  /// No description provided for @transactionsMethod.
  ///
  /// In en, this message translates to:
  /// **'{method}'**
  String transactionsMethod(Object method);

  /// No description provided for @transactionsItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing} =1{1 item} other{{count} items}}'**
  String transactionsItemsCount(num count);

  /// No description provided for @transactionsMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Just now} other{{count} minutes ago}}'**
  String transactionsMinutesAgo(num count);

  /// No description provided for @transactionsHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{An hour ago} other{{count} hours ago}}'**
  String transactionsHoursAgo(num count);

  /// No description provided for @transactionsOn.
  ///
  /// In en, this message translates to:
  /// **'{day}/{month}'**
  String transactionsOn(Object day, Object month);

  /// No description provided for @dashboardTransactionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get dashboardTransactionsLabel;

  /// No description provided for @analyticsTopProductsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing sold in this period.'**
  String get analyticsTopProductsEmpty;

  /// No description provided for @analyticsProfitLabel.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get analyticsProfitLabel;

  /// No description provided for @analyticsCogsLabel.
  ///
  /// In en, this message translates to:
  /// **'Cost of goods sold (COGS)'**
  String get analyticsCogsLabel;

  /// No description provided for @analyticsNetProfitLabel.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get analyticsNetProfitLabel;

  /// No description provided for @analyticsNetProfitCaption.
  ///
  /// In en, this message translates to:
  /// **'After posted expenses'**
  String get analyticsNetProfitCaption;

  /// No description provided for @analyticsAvgBasketLabel.
  ///
  /// In en, this message translates to:
  /// **'Avg basket'**
  String get analyticsAvgBasketLabel;

  /// No description provided for @analyticsSortedBy.
  ///
  /// In en, this message translates to:
  /// **'{label}, sorted {direction}'**
  String analyticsSortedBy(Object direction, Object label);

  /// No description provided for @analyticsNotSorted.
  ///
  /// In en, this message translates to:
  /// **'{label} column, not sorted'**
  String analyticsNotSorted(Object label);

  /// No description provided for @analyticsSortedAscending.
  ///
  /// In en, this message translates to:
  /// **'ascending'**
  String get analyticsSortedAscending;

  /// No description provided for @analyticsSortedDescending.
  ///
  /// In en, this message translates to:
  /// **'descending'**
  String get analyticsSortedDescending;

  /// No description provided for @analyticsRowSpokenFull.
  ///
  /// In en, this message translates to:
  /// **'{product}, {units} units, {revenue} revenue, {profit} profit, {margin} margin'**
  String analyticsRowSpokenFull(Object margin, Object product, Object profit,
      Object revenue, Object units);

  /// No description provided for @analyticsRowSpokenCompact.
  ///
  /// In en, this message translates to:
  /// **'{units} units · {profit} profit · {margin} margin'**
  String analyticsRowSpokenCompact(Object margin, Object profit, Object units);

  /// No description provided for @analyticsTransactionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get analyticsTransactionsLabel;

  /// No description provided for @analyticsPaymentMethodsSection.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get analyticsPaymentMethodsSection;

  /// No description provided for @analyticsNothingTaken.
  ///
  /// In en, this message translates to:
  /// **'Nothing taken in this period.'**
  String get analyticsNothingTaken;

  /// No description provided for @analyticsPaymentMixTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get analyticsPaymentMixTotal;

  /// No description provided for @analyticsPaymentMethodCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get analyticsPaymentMethodCash;

  /// No description provided for @analyticsPaymentMethodMpesa.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa'**
  String get analyticsPaymentMethodMpesa;

  /// No description provided for @analyticsPaymentMethodMobileMoney.
  ///
  /// In en, this message translates to:
  /// **'Mobile money'**
  String get analyticsPaymentMethodMobileMoney;

  /// No description provided for @analyticsPaymentMethodCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get analyticsPaymentMethodCard;

  /// No description provided for @analyticsPaymentMethodBankTransfer.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer'**
  String get analyticsPaymentMethodBankTransfer;

  /// No description provided for @analyticsPaymentRowSpoken.
  ///
  /// In en, this message translates to:
  /// **'{label}, {share} of takings, {amount} across {count, plural, =1{1 sale} other{{count} sales}}'**
  String analyticsPaymentRowSpoken(
      Object amount, num count, Object label, Object share);

  /// No description provided for @attentionItemsToFix.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 to fix} other{{count} to fix}}'**
  String attentionItemsToFix(num count);

  /// No description provided for @attentionCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count}'**
  String attentionCountBadge(Object count);

  /// No description provided for @attentionSpoken.
  ///
  /// In en, this message translates to:
  /// **'{label}. {detail}'**
  String attentionSpoken(Object detail, Object label);

  /// No description provided for @attentionSectionTitleNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get attentionSectionTitleNeedsAttention;

  /// No description provided for @attentionDismissAction.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get attentionDismissAction;

  /// No description provided for @attentionKraRefused.
  ///
  /// In en, this message translates to:
  /// **'KRA refused {count, plural, =1{1 receipt} other{{count} receipts}}'**
  String attentionKraRefused(num count);

  /// No description provided for @attentionKraRefusedDetail.
  ///
  /// In en, this message translates to:
  /// **'The shop details KRA is using need correcting.'**
  String get attentionKraRefusedDetail;

  /// No description provided for @attentionKraRefusedFixAction.
  ///
  /// In en, this message translates to:
  /// **'Fix details'**
  String get attentionKraRefusedFixAction;

  /// No description provided for @attentionKraRefusedRetryAction.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get attentionKraRefusedRetryAction;

  /// No description provided for @attentionKraPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting on KRA for {count, plural, =1{1 receipt} other{{count} receipts}}'**
  String attentionKraPending(num count);

  /// No description provided for @attentionKraPendingDetail.
  ///
  /// In en, this message translates to:
  /// **'These are recorded locally. They will issue on their own.'**
  String get attentionKraPendingDetail;

  /// No description provided for @attentionKraRetryAction.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get attentionKraRetryAction;

  /// No description provided for @attentionKraRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach KRA. The receipts stay queued and will go up on the next connection.'**
  String get attentionKraRetryFailed;

  /// No description provided for @attentionUnverifiedPayments.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}} not confirmed'**
  String attentionUnverifiedPayments(num count);

  /// No description provided for @attentionUnverifiedPaymentsDetail.
  ///
  /// In en, this message translates to:
  /// **'Taken while offline. Check each one against the till roll.'**
  String get attentionUnverifiedPaymentsDetail;

  /// No description provided for @attentionImportProblems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row} other{{count} rows}} failed to import'**
  String attentionImportProblems(num count);

  /// No description provided for @attentionImportProblemsDetail.
  ///
  /// In en, this message translates to:
  /// **'Fill in what the file was missing and they are imported.'**
  String get attentionImportProblemsDetail;

  /// No description provided for @attentionImportProblemsAction.
  ///
  /// In en, this message translates to:
  /// **'Finish now'**
  String get attentionImportProblemsAction;

  /// No description provided for @analyticsChartTitleSalesByDay.
  ///
  /// In en, this message translates to:
  /// **'Sales by day'**
  String get analyticsChartTitleSalesByDay;

  /// No description provided for @analyticsDrinksTitle.
  ///
  /// In en, this message translates to:
  /// **'Drinks analytics'**
  String get analyticsDrinksTitle;

  /// No description provided for @loginNoAccountsYetTitle.
  ///
  /// In en, this message translates to:
  /// **'This till has no accounts yet'**
  String get loginNoAccountsYetTitle;

  /// No description provided for @reportsTransactionCaption.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction} other{{count} transactions}}'**
  String reportsTransactionCaption(num count);

  /// No description provided for @activityTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activityTitle;

  /// No description provided for @activitySummary.
  ///
  /// In en, this message translates to:
  /// **'{shops, plural, =1{1 shop} other{{shops} shops}}, {entries, plural, =1{1 event} other{{entries} events}}'**
  String activitySummary(num entries, num shops);

  /// No description provided for @activityViewMerged.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get activityViewMerged;

  /// No description provided for @activityViewByShop.
  ///
  /// In en, this message translates to:
  /// **'By shop'**
  String get activityViewByShop;

  /// No description provided for @activityEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No activity yet'**
  String get activityEmptyTitle;

  /// No description provided for @activityEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Important changes and staff sign-in security events will appear here for every shop on this phone.'**
  String get activityEmptyMessage;

  /// No description provided for @activityLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the activity log for your shops.'**
  String get activityLoadFailed;

  /// No description provided for @activityShopEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet in this shop.'**
  String get activityShopEmpty;

  /// No description provided for @activityShopUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Unreadable'**
  String get activityShopUnreadable;

  /// No description provided for @activityShopUnreadableDetail.
  ///
  /// In en, this message translates to:
  /// **'This shop\'s activity log could not be read on this phone. Its changes are still recorded; the log simply cannot be shown here.'**
  String get activityShopUnreadableDetail;

  /// No description provided for @activityProductCreated.
  ///
  /// In en, this message translates to:
  /// **'Product added'**
  String get activityProductCreated;

  /// No description provided for @activityProductUpdated.
  ///
  /// In en, this message translates to:
  /// **'Product changed'**
  String get activityProductUpdated;

  /// No description provided for @activityBarcodeAdded.
  ///
  /// In en, this message translates to:
  /// **'Barcode added'**
  String get activityBarcodeAdded;

  /// No description provided for @activityBarcodeRemoved.
  ///
  /// In en, this message translates to:
  /// **'Barcode removed'**
  String get activityBarcodeRemoved;

  /// No description provided for @activityBarcodeKindChanged.
  ///
  /// In en, this message translates to:
  /// **'Barcode label changed'**
  String get activityBarcodeKindChanged;

  /// No description provided for @activityStockAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Stock adjusted'**
  String get activityStockAdjusted;

  /// No description provided for @activitySaleRecorded.
  ///
  /// In en, this message translates to:
  /// **'Sale recorded'**
  String get activitySaleRecorded;

  /// No description provided for @activityServingSold.
  ///
  /// In en, this message translates to:
  /// **'Serving sold'**
  String get activityServingSold;

  /// No description provided for @activityStaffAdded.
  ///
  /// In en, this message translates to:
  /// **'Staff added'**
  String get activityStaffAdded;

  /// No description provided for @activityStaffRemoved.
  ///
  /// In en, this message translates to:
  /// **'Staff removed'**
  String get activityStaffRemoved;

  /// No description provided for @activityStaffPinReset.
  ///
  /// In en, this message translates to:
  /// **'PIN reset'**
  String get activityStaffPinReset;

  /// No description provided for @activityStaffLoginSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Staff sign-in succeeded'**
  String get activityStaffLoginSucceeded;

  /// No description provided for @activityStaffLoginDenied.
  ///
  /// In en, this message translates to:
  /// **'Staff sign-in denied'**
  String get activityStaffLoginDenied;

  /// No description provided for @activityStaffLoginLocked.
  ///
  /// In en, this message translates to:
  /// **'Staff sign-in throttled'**
  String get activityStaffLoginLocked;

  /// No description provided for @activityPaymentChanged.
  ///
  /// In en, this message translates to:
  /// **'Payment method changed'**
  String get activityPaymentChanged;

  /// No description provided for @activityPrinterPaired.
  ///
  /// In en, this message translates to:
  /// **'Printer paired'**
  String get activityPrinterPaired;

  /// No description provided for @activityPrinterSaved.
  ///
  /// In en, this message translates to:
  /// **'Printer settings saved'**
  String get activityPrinterSaved;

  /// No description provided for @activityTaxChanged.
  ///
  /// In en, this message translates to:
  /// **'Tax settings changed'**
  String get activityTaxChanged;

  /// No description provided for @activitySyncChanged.
  ///
  /// In en, this message translates to:
  /// **'Backup sync settings changed'**
  String get activitySyncChanged;

  /// No description provided for @activityBackupExported.
  ///
  /// In en, this message translates to:
  /// **'Backup exported'**
  String get activityBackupExported;

  /// No description provided for @activityBackupRestored.
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get activityBackupRestored;

  /// No description provided for @activityBackupErased.
  ///
  /// In en, this message translates to:
  /// **'Backup erased'**
  String get activityBackupErased;

  /// No description provided for @activityShopSwitched.
  ///
  /// In en, this message translates to:
  /// **'Switched shop'**
  String get activityShopSwitched;

  /// No description provided for @activityShopCreated.
  ///
  /// In en, this message translates to:
  /// **'Shop created'**
  String get activityShopCreated;

  /// No description provided for @activityShiftOpened.
  ///
  /// In en, this message translates to:
  /// **'Shift opened'**
  String get activityShiftOpened;

  /// No description provided for @activityShiftClosed.
  ///
  /// In en, this message translates to:
  /// **'Shift closed'**
  String get activityShiftClosed;

  /// No description provided for @activityIdentityLinked.
  ///
  /// In en, this message translates to:
  /// **'Online account linked'**
  String get activityIdentityLinked;

  /// No description provided for @activityProductPhotoSet.
  ///
  /// In en, this message translates to:
  /// **'Product photo added'**
  String get activityProductPhotoSet;

  /// No description provided for @activityProductPhotoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Product photo removed'**
  String get activityProductPhotoRemoved;

  /// No description provided for @activityOwnerPinReset.
  ///
  /// In en, this message translates to:
  /// **'Owner PIN reset'**
  String get activityOwnerPinReset;

  /// No description provided for @activityAccountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Account deleted and data erased'**
  String get activityAccountDeleted;

  /// No description provided for @activityVariantAdded.
  ///
  /// In en, this message translates to:
  /// **'Variant added'**
  String get activityVariantAdded;

  /// No description provided for @activityVariantUpdated.
  ///
  /// In en, this message translates to:
  /// **'Variant changed'**
  String get activityVariantUpdated;

  /// No description provided for @activityVariantRemoved.
  ///
  /// In en, this message translates to:
  /// **'Variant removed'**
  String get activityVariantRemoved;

  /// No description provided for @reportsStaffRowSpoken.
  ///
  /// In en, this message translates to:
  /// **'{name}, {count, plural, =1{1 transaction} other{{count} transactions}}, taking {total}, profit {profit}'**
  String reportsStaffRowSpoken(
      num count, Object name, Object profit, Object total);

  /// No description provided for @portfolioTitle.
  ///
  /// In en, this message translates to:
  /// **'All shops'**
  String get portfolioTitle;

  /// No description provided for @portfolioOpenAction.
  ///
  /// In en, this message translates to:
  /// **'How all my shops are doing'**
  String get portfolioOpenAction;

  /// No description provided for @portfolioRangeWeek.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get portfolioRangeWeek;

  /// No description provided for @portfolioRangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get portfolioRangeLabel;

  /// No description provided for @portfolioRangeCurrent.
  ///
  /// In en, this message translates to:
  /// **'current range'**
  String get portfolioRangeCurrent;

  /// No description provided for @portfolioRangeMonth.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get portfolioRangeMonth;

  /// No description provided for @portfolioRangeQuarter.
  ///
  /// In en, this message translates to:
  /// **'90 days'**
  String get portfolioRangeQuarter;

  /// No description provided for @portfolioSharedTitle.
  ///
  /// In en, this message translates to:
  /// **'Who\'s taking what'**
  String get portfolioSharedTitle;

  /// No description provided for @portfolioShopsTitle.
  ///
  /// In en, this message translates to:
  /// **'Shops'**
  String get portfolioShopsTitle;

  /// No description provided for @portfolioTotalRevenue.
  ///
  /// In en, this message translates to:
  /// **'Total takings'**
  String get portfolioTotalRevenue;

  /// No description provided for @portfolioProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get portfolioProfit;

  /// No description provided for @portfolioTransactions.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get portfolioTransactions;

  /// No description provided for @portfolioAvgBasket.
  ///
  /// In en, this message translates to:
  /// **'Avg basket'**
  String get portfolioAvgBasket;

  /// No description provided for @portfolioTopShop.
  ///
  /// In en, this message translates to:
  /// **'Busiest: {shop} at {amount}'**
  String portfolioTopShop(Object amount, Object shop);

  /// No description provided for @portfolioEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No shops to report yet'**
  String get portfolioEmptyTitle;

  /// No description provided for @portfolioEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add a shop on this device, or check the internet connection and try again.'**
  String get portfolioEmptyMessage;

  /// No description provided for @portfolioFailureMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the shop figures. This view needs a connection.'**
  String get portfolioFailureMessage;

  /// No description provided for @portfolioShopRowSpoken.
  ///
  /// In en, this message translates to:
  /// **'{shop}, {revenue} takings, {profit} profit, {count, plural, =1{1 transaction} other{{count} transactions}}, {share} of all shops'**
  String portfolioShopRowSpoken(
      num count, Object profit, Object revenue, Object share, Object shop);

  /// No description provided for @portfolioShopDetails.
  ///
  /// In en, this message translates to:
  /// **'Shop details'**
  String get portfolioShopDetails;

  /// No description provided for @portfolioRevenueShare.
  ///
  /// In en, this message translates to:
  /// **'{share} of total takings'**
  String portfolioRevenueShare(Object share);

  /// No description provided for @portfolioRevenueShareLabel.
  ///
  /// In en, this message translates to:
  /// **'Revenue share'**
  String get portfolioRevenueShareLabel;

  /// No description provided for @portfolioShiftsTitle.
  ///
  /// In en, this message translates to:
  /// **'Shifts'**
  String get portfolioShiftsTitle;

  /// No description provided for @portfolioTopPaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Top payment method'**
  String get portfolioTopPaymentMethod;

  /// No description provided for @portfolioFinancialDetails.
  ///
  /// In en, this message translates to:
  /// **'Financial details'**
  String get portfolioFinancialDetails;

  /// No description provided for @portfolioOperatingExpenses.
  ///
  /// In en, this message translates to:
  /// **'Operating expenses'**
  String get portfolioOperatingExpenses;

  /// No description provided for @portfolioNetProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get portfolioNetProfit;

  /// No description provided for @portfolioNetCashFlow.
  ///
  /// In en, this message translates to:
  /// **'Net cash flow'**
  String get portfolioNetCashFlow;

  /// No description provided for @portfolioReceivablesChange.
  ///
  /// In en, this message translates to:
  /// **'Receivables change'**
  String get portfolioReceivablesChange;

  /// No description provided for @portfolioPayablesChange.
  ///
  /// In en, this message translates to:
  /// **'Payables change'**
  String get portfolioPayablesChange;

  /// No description provided for @portfolioStockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock value'**
  String get portfolioStockValue;

  /// No description provided for @portfolioFinancialDataIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Financial details incomplete for one or more shops'**
  String get portfolioFinancialDataIncomplete;

  /// No description provided for @portfolioRank.
  ///
  /// In en, this message translates to:
  /// **'Rank {rank}'**
  String portfolioRank(Object rank);

  /// No description provided for @productSizeLabelKilogram.
  ///
  /// In en, this message translates to:
  /// **'How many litres the tank holds (ml)'**
  String get productSizeLabelKilogram;

  /// No description provided for @productUnitKilogram.
  ///
  /// In en, this message translates to:
  /// **'Tank (kg)'**
  String get productUnitKilogram;

  /// No description provided for @productUnitPack.
  ///
  /// In en, this message translates to:
  /// **'By the pack'**
  String get productUnitPack;

  /// No description provided for @productUnitCarton.
  ///
  /// In en, this message translates to:
  /// **'By the carton'**
  String get productUnitCarton;

  /// No description provided for @variantUnitKilogram.
  ///
  /// In en, this message translates to:
  /// **'Tank (kg)'**
  String get variantUnitKilogram;

  /// No description provided for @tankFormTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a tank'**
  String get tankFormTitle;

  /// No description provided for @tankFormSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A tank is a big container you pour drinks from. It can hold beer, soda or anything else you sell by the cup. Write what is in it and how you sell it. You can add as many tanks as you want.'**
  String get tankFormSubtitle;

  /// No description provided for @tankFieldName.
  ///
  /// In en, this message translates to:
  /// **'What is in the tank?'**
  String get tankFieldName;

  /// No description provided for @tankFieldNameHint.
  ///
  /// In en, this message translates to:
  /// **'Write the name of the drink. For example: Tusker.'**
  String get tankFieldNameHint;

  /// No description provided for @tankFieldCapacityL.
  ///
  /// In en, this message translates to:
  /// **'How much the tank holds (litres)'**
  String get tankFieldCapacityL;

  /// No description provided for @tankFieldCapacityLHint.
  ///
  /// In en, this message translates to:
  /// **'Write a number. A big drum holds 50 litres — write 50.'**
  String get tankFieldCapacityLHint;

  /// No description provided for @tankFieldTankCount.
  ///
  /// In en, this message translates to:
  /// **'How many full tanks you have now'**
  String get tankFieldTankCount;

  /// No description provided for @tankFieldTankCountHint.
  ///
  /// In en, this message translates to:
  /// **'Write a number, like 1 or 2. Use 0 if the delivery has not arrived yet.'**
  String get tankFieldTankCountHint;

  /// No description provided for @tankFieldTankCost.
  ///
  /// In en, this message translates to:
  /// **'What one full tank cost you (KSh)'**
  String get tankFieldTankCost;

  /// No description provided for @tankFieldTankCostHint.
  ///
  /// In en, this message translates to:
  /// **'The money you paid for the whole tank. We use it to work out the profit on every cup.'**
  String get tankFieldTankCostHint;

  /// No description provided for @tankCapacityInvalid.
  ///
  /// In en, this message translates to:
  /// **'Write how much the tank holds. Only numbers, like 50.'**
  String get tankCapacityInvalid;

  /// No description provided for @tankCountRequired.
  ///
  /// In en, this message translates to:
  /// **'Write how many tanks you have. Use 0 if none have arrived yet.'**
  String get tankCountRequired;

  /// No description provided for @tankNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Write what is in the tank.'**
  String get tankNameRequired;

  /// No description provided for @tankAddAction.
  ///
  /// In en, this message translates to:
  /// **'Save this tank'**
  String get tankAddAction;

  /// No description provided for @tankPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Write what one full tank cost you. Only numbers.'**
  String get tankPriceInvalid;

  /// No description provided for @tankSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'That tank could not be saved. Your numbers are still here — try again.'**
  String get tankSaveFailed;

  /// No description provided for @tankAddEntry.
  ///
  /// In en, this message translates to:
  /// **'Add a tank'**
  String get tankAddEntry;

  /// No description provided for @tankServingsTitle.
  ///
  /// In en, this message translates to:
  /// **'How do you sell it?'**
  String get tankServingsTitle;

  /// No description provided for @tankServingsHint.
  ///
  /// In en, this message translates to:
  /// **'Write each cup you sell. For example a small cup and a big cup.'**
  String get tankServingsHint;

  /// No description provided for @tankServingLabel.
  ///
  /// In en, this message translates to:
  /// **'Cup {n}'**
  String tankServingLabel(Object n);

  /// No description provided for @tankFieldServingName.
  ///
  /// In en, this message translates to:
  /// **'What do you call it?'**
  String get tankFieldServingName;

  /// No description provided for @tankFieldServingNameHint.
  ///
  /// In en, this message translates to:
  /// **'For example: Small cup, Big cup.'**
  String get tankFieldServingNameHint;

  /// No description provided for @tankFieldServingMl.
  ///
  /// In en, this message translates to:
  /// **'How much is in one cup (ml)'**
  String get tankFieldServingMl;

  /// No description provided for @tankFieldServingMlHint.
  ///
  /// In en, this message translates to:
  /// **'For example: 330. Leave it empty if you do not know.'**
  String get tankFieldServingMlHint;

  /// No description provided for @tankFieldServingPrice.
  ///
  /// In en, this message translates to:
  /// **'Price for one cup (KSh)'**
  String get tankFieldServingPrice;

  /// No description provided for @tankFieldServingPriceHint.
  ///
  /// In en, this message translates to:
  /// **'What you sell one cup for.'**
  String get tankFieldServingPriceHint;

  /// No description provided for @tankServingAdd.
  ///
  /// In en, this message translates to:
  /// **'Add another cup'**
  String get tankServingAdd;

  /// No description provided for @tankServingRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove this cup'**
  String get tankServingRemove;

  /// No description provided for @tankServingNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Write what you call this cup.'**
  String get tankServingNameRequired;

  /// No description provided for @tankServingPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Write the price for one cup. Only numbers.'**
  String get tankServingPriceInvalid;

  /// No description provided for @tankServingSizeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Write how much is in one cup, or leave it empty.'**
  String get tankServingSizeInvalid;

  /// No description provided for @tankServingTooBig.
  ///
  /// In en, this message translates to:
  /// **'That serving is bigger than the tank.'**
  String get tankServingTooBig;

  /// No description provided for @tankServingMinOne.
  ///
  /// In en, this message translates to:
  /// **'Write at least one cup you sell.'**
  String get tankServingMinOne;

  /// No description provided for @tankCreated.
  ///
  /// In en, this message translates to:
  /// **'{name} is added. You can now sell it in the cups you set.'**
  String tankCreated(Object name);

  /// No description provided for @tankRegisterTitle.
  ///
  /// In en, this message translates to:
  /// **'Tank register'**
  String get tankRegisterTitle;

  /// No description provided for @tankRegisterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every drum and keg the shop keeps, and what is left of each.'**
  String get tankRegisterSubtitle;

  /// No description provided for @tankRegisterTanks.
  ///
  /// In en, this message translates to:
  /// **'Tanks'**
  String get tankRegisterTanks;

  /// No description provided for @tankRegisterTanksLower.
  ///
  /// In en, this message translates to:
  /// **'tanks'**
  String get tankRegisterTanksLower;

  /// No description provided for @tankRegisterCapacity.
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get tankRegisterCapacity;

  /// No description provided for @tankRegisterInvested.
  ///
  /// In en, this message translates to:
  /// **'Invested'**
  String get tankRegisterInvested;

  /// No description provided for @tankRegisterRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get tankRegisterRemaining;

  /// No description provided for @tankRegisterNeedingAttention.
  ///
  /// In en, this message translates to:
  /// **'{count} tanks below safe level'**
  String tankRegisterNeedingAttention(Object count);

  /// No description provided for @tankRegisterSection.
  ///
  /// In en, this message translates to:
  /// **'Tanks'**
  String get tankRegisterSection;

  /// No description provided for @tankRegisterEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No tanks yet'**
  String get tankRegisterEmptyTitle;

  /// No description provided for @tankRegisterEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add your first drum or keg. A tank is a container you pour drinks from by the cup.'**
  String get tankRegisterEmptyMessage;

  /// No description provided for @tankDetailSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Capacity, investment, what remains — and the three actions: receive, measure, history.'**
  String get tankDetailSubtitle;

  /// No description provided for @tankActionReceive.
  ///
  /// In en, this message translates to:
  /// **'Receive / replenish'**
  String get tankActionReceive;

  /// No description provided for @tankActionMeasure.
  ///
  /// In en, this message translates to:
  /// **'Record measurement'**
  String get tankActionMeasure;

  /// No description provided for @tankActionHistory.
  ///
  /// In en, this message translates to:
  /// **'View history'**
  String get tankActionHistory;

  /// No description provided for @tankActionViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get tankActionViewAll;

  /// No description provided for @tankDetailActivity.
  ///
  /// In en, this message translates to:
  /// **'Tank activity'**
  String get tankDetailActivity;

  /// No description provided for @tankDetailMeasuredRemaining.
  ///
  /// In en, this message translates to:
  /// **'Measured remaining'**
  String get tankDetailMeasuredRemaining;

  /// No description provided for @tankDetailCapacity.
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get tankDetailCapacity;

  /// No description provided for @tankDetailCapacityDetail.
  ///
  /// In en, this message translates to:
  /// **'How much the tank holds'**
  String get tankDetailCapacityDetail;

  /// No description provided for @tankDetailInvested.
  ///
  /// In en, this message translates to:
  /// **'Invested'**
  String get tankDetailInvested;

  /// No description provided for @tankDetailInvestedDetail.
  ///
  /// In en, this message translates to:
  /// **'What the stock on hand cost'**
  String get tankDetailInvestedDetail;

  /// No description provided for @tankDetailSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get tankDetailSales;

  /// No description provided for @tankDetailSalesDetail.
  ///
  /// In en, this message translates to:
  /// **'What this tank has poured out'**
  String get tankDetailSalesDetail;

  /// No description provided for @tankDetailLastMeasured.
  ///
  /// In en, this message translates to:
  /// **'Last measured {date}'**
  String tankDetailLastMeasured(Object date);

  /// No description provided for @tankActionViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get tankActionViewDetails;

  /// No description provided for @tankRegisterSold.
  ///
  /// In en, this message translates to:
  /// **'Total sold'**
  String get tankRegisterSold;

  /// No description provided for @dashboardLooseGoods.
  ///
  /// In en, this message translates to:
  /// **'Loose goods'**
  String get dashboardLooseGoods;

  /// No description provided for @dashboardLooseGoodsRemaining.
  ///
  /// In en, this message translates to:
  /// **'to break even'**
  String get dashboardLooseGoodsRemaining;

  /// No description provided for @dashboardLooseGoodsSold.
  ///
  /// In en, this message translates to:
  /// **'Total sold'**
  String get dashboardLooseGoodsSold;

  /// No description provided for @dashboardLooseGoodsViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get dashboardLooseGoodsViewDetails;

  /// No description provided for @tankStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get tankStatusActive;

  /// No description provided for @tankStatusHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get tankStatusHealthy;

  /// No description provided for @tankStatusLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get tankStatusLow;

  /// No description provided for @tankStatusCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get tankStatusCritical;

  /// No description provided for @actionTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionTryAgain;

  /// No description provided for @actionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// No description provided for @actionSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get actionSkip;

  /// No description provided for @actionSendCopy.
  ///
  /// In en, this message translates to:
  /// **'Send a copy'**
  String get actionSendCopy;

  /// No description provided for @loginWhoAreYou.
  ///
  /// In en, this message translates to:
  /// **'Who are you?'**
  String get loginWhoAreYou;

  /// No description provided for @supportMarkResolved.
  ///
  /// In en, this message translates to:
  /// **'Mark as solved'**
  String get supportMarkResolved;

  /// No description provided for @analyticsReorderInInventory.
  ///
  /// In en, this message translates to:
  /// **'Ask for more in Stock'**
  String get analyticsReorderInInventory;

  /// No description provided for @reportsShiftAndTillSection.
  ///
  /// In en, this message translates to:
  /// **'Money in the till'**
  String get reportsShiftAndTillSection;

  /// No description provided for @inventoryWhichVariant.
  ///
  /// In en, this message translates to:
  /// **'Which size of {name}?'**
  String inventoryWhichVariant(Object name);

  /// No description provided for @inventoryRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String inventoryRemoveConfirm(Object name);

  /// No description provided for @servingAllInCart.
  ///
  /// In en, this message translates to:
  /// **'Everything left is already in the cart'**
  String get servingAllInCart;

  /// No description provided for @servingFractionLeft.
  ///
  /// In en, this message translates to:
  /// **'Only {count} of a bottle is left'**
  String servingFractionLeft(Object count);

  /// No description provided for @sellAllVariantInCart.
  ///
  /// In en, this message translates to:
  /// **'All of {name} is already in the cart.'**
  String sellAllVariantInCart(Object name);

  /// No description provided for @sellNoVariantLeft.
  ///
  /// In en, this message translates to:
  /// **'There is no {name} left. Take some out of the cart first.'**
  String sellNoVariantLeft(Object name);

  /// No description provided for @sellNotEnoughForShot.
  ///
  /// In en, this message translates to:
  /// **'There is not enough {name} left for another cup. Take some out of the cart first.'**
  String sellNotEnoughForShot(Object name);

  /// No description provided for @sellNotEnoughLeft.
  ///
  /// In en, this message translates to:
  /// **'There is not enough {name} left. Take some out of the cart first.'**
  String sellNotEnoughLeft(Object name);

  /// No description provided for @shotNoVolume.
  ///
  /// In en, this message translates to:
  /// **'{name} has no size written, so a cup cannot be taken from it'**
  String shotNoVolume(Object name);

  /// No description provided for @shotNoneLeft.
  ///
  /// In en, this message translates to:
  /// **'There is no {name} left'**
  String shotNoneLeft(Object name);

  /// No description provided for @servingNoSize.
  ///
  /// In en, this message translates to:
  /// **'This serving has no size, so the container will not go down when you sell it'**
  String get servingNoSize;

  /// No description provided for @servingTooBig.
  ///
  /// In en, this message translates to:
  /// **'This serving is bigger than the container ({ml} ml)'**
  String servingTooBig(Object ml);

  /// No description provided for @shotCountLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} cups left in the container'**
  String shotCountLeft(Object count);

  /// No description provided for @reportsPrinterOffPairFirst.
  ///
  /// In en, this message translates to:
  /// **'Printing is switched off. Join a printer in Settings first.'**
  String get reportsPrinterOffPairFirst;

  /// No description provided for @reportsPrinterOff.
  ///
  /// In en, this message translates to:
  /// **'Printing is switched off.'**
  String get reportsPrinterOff;

  /// No description provided for @reportsSendingToPrinter.
  ///
  /// In en, this message translates to:
  /// **'Sending the receipt to the printer…'**
  String get reportsSendingToPrinter;

  /// No description provided for @reportsReceiptReprinted.
  ///
  /// In en, this message translates to:
  /// **'The receipt printed again.'**
  String get reportsReceiptReprinted;

  /// No description provided for @reportsPrintFailedWith.
  ///
  /// In en, this message translates to:
  /// **'Could not print. {advice}'**
  String reportsPrintFailedWith(Object advice);

  /// No description provided for @reportsNoSalesByCashier.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this till was sold by that person.'**
  String get reportsNoSalesByCashier;

  /// No description provided for @reportsCashierReportWaiting.
  ///
  /// In en, this message translates to:
  /// **'Once a shift is opened and a sale is rung up, this report has something to show.'**
  String get reportsCashierReportWaiting;

  /// No description provided for @shiftNeedsStaffEntry.
  ///
  /// In en, this message translates to:
  /// **'A shift needs a worker. Add yourself in Settings, then open the shift again.'**
  String get shiftNeedsStaffEntry;

  /// No description provided for @sellTileStockCountLow.
  ///
  /// In en, this message translates to:
  /// **'{quantity} in stock · running low'**
  String sellTileStockCountLow(Object quantity);

  /// No description provided for @sellNoStockLeft.
  ///
  /// In en, this message translates to:
  /// **'There is none left'**
  String get sellNoStockLeft;

  /// No description provided for @portionFullLabel.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get portionFullLabel;

  /// No description provided for @portionHalfLabel.
  ///
  /// In en, this message translates to:
  /// **'Half'**
  String get portionHalfLabel;

  /// No description provided for @portionQuarterLabel.
  ///
  /// In en, this message translates to:
  /// **'Quarter'**
  String get portionQuarterLabel;

  /// No description provided for @supportStatusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get supportStatusOpen;

  /// No description provided for @supportStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'Being worked on'**
  String get supportStatusInProgress;

  /// No description provided for @supportStatusResolved.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get supportStatusResolved;

  /// No description provided for @reportsNoSalesTitle.
  ///
  /// In en, this message translates to:
  /// **'No sales written yet'**
  String get reportsNoSalesTitle;

  /// No description provided for @reportsOpenTillReport.
  ///
  /// In en, this message translates to:
  /// **'Open the till report'**
  String get reportsOpenTillReport;

  /// No description provided for @reportsClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear the search'**
  String get reportsClearSearch;

  /// No description provided for @dashboardCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not read today\'s numbers.'**
  String get dashboardCouldNotLoad;

  /// No description provided for @dashboardStillWorksDetail.
  ///
  /// In en, this message translates to:
  /// **'The till still works. Pull to try again, or look at the data in Settings.'**
  String get dashboardStillWorksDetail;

  /// No description provided for @analyticsReportingPeriod.
  ///
  /// In en, this message translates to:
  /// **'Shown for'**
  String get analyticsReportingPeriod;

  /// No description provided for @analyticsCustomRangeHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to 366 days'**
  String get analyticsCustomRangeHelp;

  /// No description provided for @analyticsNothingToCompare.
  ///
  /// In en, this message translates to:
  /// **'nothing to compare against'**
  String get analyticsNothingToCompare;

  /// No description provided for @analyticsNoChange.
  ///
  /// In en, this message translates to:
  /// **'no change'**
  String get analyticsNoChange;

  /// No description provided for @portfolioShiftsCounted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 shift counted} other{{count} shifts counted}}'**
  String portfolioShiftsCounted(num count);

  /// No description provided for @portfolioShiftsOpenNow.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 open now} other{{count} open now}}'**
  String portfolioShiftsOpenNow(num count);

  /// No description provided for @portfolioDrawerShort.
  ///
  /// In en, this message translates to:
  /// **'drawer short {amount}'**
  String portfolioDrawerShort(Object amount);

  /// No description provided for @portfolioDrawerOver.
  ///
  /// In en, this message translates to:
  /// **'drawer over {amount}'**
  String portfolioDrawerOver(Object amount);

  /// No description provided for @portfolioShiftsNone.
  ///
  /// In en, this message translates to:
  /// **'no shifts yet'**
  String get portfolioShiftsNone;

  /// No description provided for @sellOutOfStockHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to see why it cannot be sold'**
  String get sellOutOfStockHint;

  /// No description provided for @sellNoPriceSetYet.
  ///
  /// In en, this message translates to:
  /// **'This item has no price and no cup to sell by yet. Set a price in Stock.'**
  String get sellNoPriceSetYet;

  /// No description provided for @loginNotInThisShop.
  ///
  /// In en, this message translates to:
  /// **'That person is not in this shop. Pick the shop they work in.'**
  String get loginNotInThisShop;

  /// No description provided for @analyticsMarginLabel.
  ///
  /// In en, this message translates to:
  /// **'Margin'**
  String get analyticsMarginLabel;

  /// No description provided for @inventoryRepackAction.
  ///
  /// In en, this message translates to:
  /// **'Repack stock'**
  String get inventoryRepackAction;

  /// No description provided for @inventoryRepackTitle.
  ///
  /// In en, this message translates to:
  /// **'Repack stock'**
  String get inventoryRepackTitle;

  /// No description provided for @inventoryRepackSourceProduct.
  ///
  /// In en, this message translates to:
  /// **'Source product'**
  String get inventoryRepackSourceProduct;

  /// No description provided for @inventoryRepackSourceQuantity.
  ///
  /// In en, this message translates to:
  /// **'Source quantity used'**
  String get inventoryRepackSourceQuantity;

  /// No description provided for @inventoryRepackSourceHelp.
  ///
  /// In en, this message translates to:
  /// **'For example, 10 kg of bulk sugar'**
  String get inventoryRepackSourceHelp;

  /// No description provided for @inventoryRepackOutputProduct.
  ///
  /// In en, this message translates to:
  /// **'Output product'**
  String get inventoryRepackOutputProduct;

  /// No description provided for @inventoryRepackOutputQuantity.
  ///
  /// In en, this message translates to:
  /// **'Output quantity made'**
  String get inventoryRepackOutputQuantity;

  /// No description provided for @inventoryRepackOutputHelp.
  ///
  /// In en, this message translates to:
  /// **'For example, 20 packets of 500 g'**
  String get inventoryRepackOutputHelp;

  /// No description provided for @inventoryRepackCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get inventoryRepackCancel;

  /// No description provided for @inventoryRepackRecord.
  ///
  /// In en, this message translates to:
  /// **'Record repack'**
  String get inventoryRepackRecord;

  /// No description provided for @inventoryRepackSaved.
  ///
  /// In en, this message translates to:
  /// **'Repack recorded. Stock sync will include both movements.'**
  String get inventoryRepackSaved;

  /// No description provided for @inventoryRepackInsufficientStock.
  ///
  /// In en, this message translates to:
  /// **'Repack cannot use more stock than is available.'**
  String get inventoryRepackInsufficientStock;

  /// No description provided for @inventoryRepackFailed.
  ///
  /// In en, this message translates to:
  /// **'Repack could not be recorded.'**
  String get inventoryRepackFailed;

  /// No description provided for @drinksAnalyticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Drinks operations'**
  String get drinksAnalyticsTitle;

  /// No description provided for @drinksAnalyticsLitresSold.
  ///
  /// In en, this message translates to:
  /// **'Litres sold'**
  String get drinksAnalyticsLitresSold;

  /// No description provided for @drinksAnalyticsPourSales.
  ///
  /// In en, this message translates to:
  /// **'Pour sales'**
  String get drinksAnalyticsPourSales;

  /// No description provided for @drinksAnalyticsMeasuredLines.
  ///
  /// In en, this message translates to:
  /// **'Measured servings'**
  String get drinksAnalyticsMeasuredLines;

  /// No description provided for @drinksAnalyticsOpenTabs.
  ///
  /// In en, this message translates to:
  /// **'Open tabs'**
  String get drinksAnalyticsOpenTabs;

  /// No description provided for @drinksAnalyticsTankBalance.
  ///
  /// In en, this message translates to:
  /// **'Tank balance'**
  String get drinksAnalyticsTankBalance;

  /// No description provided for @drinksAnalyticsWaste.
  ///
  /// In en, this message translates to:
  /// **'Waste/spillage'**
  String get drinksAnalyticsWaste;

  /// No description provided for @drinksAnalyticsDipVariance.
  ///
  /// In en, this message translates to:
  /// **'Dip variance'**
  String get drinksAnalyticsDipVariance;

  /// No description provided for @drinksAnalyticsDipBelow.
  ///
  /// In en, this message translates to:
  /// **'below expected'**
  String get drinksAnalyticsDipBelow;

  /// No description provided for @drinksAnalyticsDipAbove.
  ///
  /// In en, this message translates to:
  /// **'above expected'**
  String get drinksAnalyticsDipAbove;

  /// No description provided for @drinksAnalyticsNoTankData.
  ///
  /// In en, this message translates to:
  /// **'No tank balance recorded'**
  String get drinksAnalyticsNoTankData;

  /// No description provided for @drinksAnalyticsLitres.
  ///
  /// In en, this message translates to:
  /// **'{amount} L'**
  String drinksAnalyticsLitres(Object amount);

  /// No description provided for @dashboardNetSalesToday.
  ///
  /// In en, this message translates to:
  /// **'Net sales today'**
  String get dashboardNetSalesToday;

  /// No description provided for @dashboardPeriodToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dashboardPeriodToday;

  /// No description provided for @dashboardVersusPreviousDay.
  ///
  /// In en, this message translates to:
  /// **'12.8% compared with previous day'**
  String get dashboardVersusPreviousDay;

  /// No description provided for @dashboardSupportingMetrics.
  ///
  /// In en, this message translates to:
  /// **'Supporting metrics'**
  String get dashboardSupportingMetrics;

  /// No description provided for @dashboardBeverageStock.
  ///
  /// In en, this message translates to:
  /// **'Beverage stock'**
  String get dashboardBeverageStock;

  /// No description provided for @dashboardViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get dashboardViewAll;

  /// No description provided for @dashboardTankInventory.
  ///
  /// In en, this message translates to:
  /// **'Tank inventory'**
  String get dashboardTankInventory;

  /// No description provided for @dashboardPackagedBeverages.
  ///
  /// In en, this message translates to:
  /// **'Packaged beverages'**
  String get dashboardPackagedBeverages;

  /// No description provided for @dashboardPackagedDetail.
  ///
  /// In en, this message translates to:
  /// **'Bottles, cans and other stock'**
  String get dashboardPackagedDetail;

  /// No description provided for @dashboardMeasuredServings.
  ///
  /// In en, this message translates to:
  /// **'Measured servings'**
  String get dashboardMeasuredServings;

  /// No description provided for @dashboardMeasuredDetail.
  ///
  /// In en, this message translates to:
  /// **'Serving sizes and pour configuration'**
  String get dashboardMeasuredDetail;

  /// No description provided for @dashboardCurrentBusiness.
  ///
  /// In en, this message translates to:
  /// **'Current business — {shopName}'**
  String dashboardCurrentBusiness(Object shopName);

  /// No description provided for @dashboardCurrentBusinessLabel.
  ///
  /// In en, this message translates to:
  /// **'Current business'**
  String get dashboardCurrentBusinessLabel;

  /// No description provided for @dashboardSellAction.
  ///
  /// In en, this message translates to:
  /// **'Start a sale'**
  String get dashboardSellAction;

  /// No description provided for @dashboardQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get dashboardQuickActions;

  /// No description provided for @dashboardInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get dashboardInventory;

  /// No description provided for @dashboardShiftAction.
  ///
  /// In en, this message translates to:
  /// **'Shift'**
  String get dashboardShiftAction;

  /// No description provided for @dashboardStockOverview.
  ///
  /// In en, this message translates to:
  /// **'Stock overview'**
  String get dashboardStockOverview;

  /// No description provided for @dashboardStockAvailability.
  ///
  /// In en, this message translates to:
  /// **'In stock: {available} of {total} products'**
  String dashboardStockAvailability(int available, int total);

  /// No description provided for @dashboardTotalProducts.
  ///
  /// In en, this message translates to:
  /// **'Total products'**
  String get dashboardTotalProducts;

  /// No description provided for @dashboardLowStockCount.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get dashboardLowStockCount;

  /// No description provided for @dashboardOutOfStockCount.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get dashboardOutOfStockCount;

  /// No description provided for @dashboardStockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock value'**
  String get dashboardStockValue;

  /// No description provided for @dashboardQuickAddProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get dashboardQuickAddProduct;

  /// No description provided for @dashboardQuickReceiveStock.
  ///
  /// In en, this message translates to:
  /// **'Receive stock'**
  String get dashboardQuickReceiveStock;

  /// No description provided for @dashboardQuickStocktake.
  ///
  /// In en, this message translates to:
  /// **'Stocktake'**
  String get dashboardQuickStocktake;

  /// No description provided for @sellRecentlySold.
  ///
  /// In en, this message translates to:
  /// **'Recently sold'**
  String get sellRecentlySold;

  /// No description provided for @sellFrequentlySold.
  ///
  /// In en, this message translates to:
  /// **'Frequently sold'**
  String get sellFrequentlySold;

  /// No description provided for @inventorySearchProducts.
  ///
  /// In en, this message translates to:
  /// **'Search products'**
  String get inventorySearchProducts;

  /// No description provided for @inventoryFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All products'**
  String get inventoryFilterAll;

  /// No description provided for @inventoryFilterCounted.
  ///
  /// In en, this message translates to:
  /// **'Counted goods'**
  String get inventoryFilterCounted;

  /// No description provided for @inventoryFilterMeasured.
  ///
  /// In en, this message translates to:
  /// **'Measured goods'**
  String get inventoryFilterMeasured;

  /// No description provided for @inventoryFilterLow.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get inventoryFilterLow;

  /// No description provided for @inventoryFilterOut.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get inventoryFilterOut;

  /// No description provided for @inventoryUnitEach.
  ///
  /// In en, this message translates to:
  /// **'each'**
  String get inventoryUnitEach;

  /// No description provided for @inventoryUnitKilogram.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get inventoryUnitKilogram;

  /// No description provided for @inventoryUnitLitre.
  ///
  /// In en, this message translates to:
  /// **'litre'**
  String get inventoryUnitLitre;

  /// No description provided for @inventoryUnitPack.
  ///
  /// In en, this message translates to:
  /// **'pack'**
  String get inventoryUnitPack;

  /// No description provided for @inventoryUnitCarton.
  ///
  /// In en, this message translates to:
  /// **'carton'**
  String get inventoryUnitCarton;

  /// No description provided for @inventoryProductDetail.
  ///
  /// In en, this message translates to:
  /// **'Product detail'**
  String get inventoryProductDetail;

  /// No description provided for @inventoryProductInformation.
  ///
  /// In en, this message translates to:
  /// **'Product information'**
  String get inventoryProductInformation;

  /// No description provided for @inventoryProductLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load product details. Try again.'**
  String get inventoryProductLoadFailed;

  /// No description provided for @inventoryAvailableStock.
  ///
  /// In en, this message translates to:
  /// **'Available stock'**
  String get inventoryAvailableStock;

  /// No description provided for @inventoryReservedStock.
  ///
  /// In en, this message translates to:
  /// **'Reserved stock'**
  String get inventoryReservedStock;

  /// No description provided for @inventoryStockNotTracked.
  ///
  /// In en, this message translates to:
  /// **'Stock not tracked'**
  String get inventoryStockNotTracked;

  /// No description provided for @inventoryTracked.
  ///
  /// In en, this message translates to:
  /// **'Tracked'**
  String get inventoryTracked;

  /// No description provided for @inventoryCostPrice.
  ///
  /// In en, this message translates to:
  /// **'Cost price'**
  String get inventoryCostPrice;

  /// No description provided for @inventorySellingPrice.
  ///
  /// In en, this message translates to:
  /// **'Selling price'**
  String get inventorySellingPrice;

  /// No description provided for @inventoryReorderLevel.
  ///
  /// In en, this message translates to:
  /// **'Reorder level'**
  String get inventoryReorderLevel;

  /// No description provided for @inventoryStockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock value'**
  String get inventoryStockValue;

  /// No description provided for @inventoryLinkedCostGroupBalance.
  ///
  /// In en, this message translates to:
  /// **'Linked cost group balance'**
  String get inventoryLinkedCostGroupBalance;

  /// No description provided for @inventoryStockMovement.
  ///
  /// In en, this message translates to:
  /// **'Stock movement'**
  String get inventoryStockMovement;

  /// No description provided for @inventoryNoMovement.
  ///
  /// In en, this message translates to:
  /// **'No stock movement yet'**
  String get inventoryNoMovement;

  /// No description provided for @inventorySalesPerformance.
  ///
  /// In en, this message translates to:
  /// **'Sales performance'**
  String get inventorySalesPerformance;

  /// No description provided for @inventoryUnitsSold.
  ///
  /// In en, this message translates to:
  /// **'{count} units sold'**
  String inventoryUnitsSold(Object count);

  /// No description provided for @inventoryRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get inventoryRevenue;

  /// No description provided for @openDashboardGreeting.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get openDashboardGreeting;

  /// No description provided for @openDashboardScopeShop.
  ///
  /// In en, this message translates to:
  /// **'Whole shop'**
  String get openDashboardScopeShop;

  /// No description provided for @openDashboardScopeOwn.
  ///
  /// In en, this message translates to:
  /// **'Your scope'**
  String get openDashboardScopeOwn;

  /// No description provided for @openDashboardFinancialOverview.
  ///
  /// In en, this message translates to:
  /// **'Financial overview'**
  String get openDashboardFinancialOverview;

  /// No description provided for @openDashboardRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get openDashboardRevenue;

  /// No description provided for @openDashboardNetProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get openDashboardNetProfit;

  /// No description provided for @openDashboardCashPosition.
  ///
  /// In en, this message translates to:
  /// **'Cash position'**
  String get openDashboardCashPosition;

  /// No description provided for @openDashboardReceivables.
  ///
  /// In en, this message translates to:
  /// **'Receivables'**
  String get openDashboardReceivables;

  /// No description provided for @openDashboardProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get openDashboardProfit;

  /// No description provided for @openDashboardNotInProfitYet.
  ///
  /// In en, this message translates to:
  /// **'Not in profit yet'**
  String get openDashboardNotInProfitYet;

  /// No description provided for @openDashboardBreakEven.
  ///
  /// In en, this message translates to:
  /// **'Break-even'**
  String get openDashboardBreakEven;

  /// No description provided for @openDashboardSurplus.
  ///
  /// In en, this message translates to:
  /// **'Surplus'**
  String get openDashboardSurplus;

  /// No description provided for @openDashboardShortfall.
  ///
  /// In en, this message translates to:
  /// **'Shortfall'**
  String get openDashboardShortfall;

  /// No description provided for @openDashboardOwedToYou.
  ///
  /// In en, this message translates to:
  /// **'Owed to you'**
  String get openDashboardOwedToYou;

  /// No description provided for @openDashboardYouOwe.
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get openDashboardYouOwe;

  /// No description provided for @openDashboardOperationalOverview.
  ///
  /// In en, this message translates to:
  /// **'Operational overview'**
  String get openDashboardOperationalOverview;

  /// No description provided for @openDashboardCostGroups.
  ///
  /// In en, this message translates to:
  /// **'Cost groups'**
  String get openDashboardCostGroups;

  /// No description provided for @openDashboardRecordSale.
  ///
  /// In en, this message translates to:
  /// **'Record sale'**
  String get openDashboardRecordSale;

  /// No description provided for @openDashboardRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get openDashboardRecordPayment;

  /// No description provided for @openDashboardNewCostGroup.
  ///
  /// In en, this message translates to:
  /// **'New cost group'**
  String get openDashboardNewCostGroup;

  /// No description provided for @openDashboardRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get openDashboardRecentActivity;

  /// No description provided for @openDashboardViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get openDashboardViewAll;

  /// No description provided for @openDashboardGoodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get openDashboardGoodMorning;

  /// No description provided for @openDashboardGoodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get openDashboardGoodAfternoon;

  /// No description provided for @openDashboardGoodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get openDashboardGoodEvening;

  /// No description provided for @openCostGroupsTitle.
  ///
  /// In en, this message translates to:
  /// **'Cost groups'**
  String get openCostGroupsTitle;

  /// No description provided for @openCostGroupFormTitle.
  ///
  /// In en, this message translates to:
  /// **'New cost group'**
  String get openCostGroupFormTitle;

  /// No description provided for @openCostGroupDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Cost group detail'**
  String get openCostGroupDetailTitle;

  /// No description provided for @openReceivablesTitle.
  ///
  /// In en, this message translates to:
  /// **'Receivables'**
  String get openReceivablesTitle;

  /// No description provided for @openCostGroupsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pooled costs recovered through sales'**
  String get openCostGroupsSubtitle;

  /// No description provided for @openCostGroupsNewGroup.
  ///
  /// In en, this message translates to:
  /// **'New cost group'**
  String get openCostGroupsNewGroup;

  /// No description provided for @openCostGroupsInvested.
  ///
  /// In en, this message translates to:
  /// **'Invested'**
  String get openCostGroupsInvested;

  /// No description provided for @openCostGroupsRecovered.
  ///
  /// In en, this message translates to:
  /// **'Recovered'**
  String get openCostGroupsRecovered;

  /// No description provided for @openCostGroupsProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get openCostGroupsProfit;

  /// No description provided for @openCostGroupsWrittenOff.
  ///
  /// In en, this message translates to:
  /// **'Written off'**
  String get openCostGroupsWrittenOff;

  /// No description provided for @openCostGroupsRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get openCostGroupsRemaining;

  /// No description provided for @openCostGroupsHasRemaining.
  ///
  /// In en, this message translates to:
  /// **'Unallocated'**
  String get openCostGroupsHasRemaining;

  /// No description provided for @openCostGroupsFullyAllocated.
  ///
  /// In en, this message translates to:
  /// **'Fully allocated'**
  String get openCostGroupsFullyAllocated;

  /// No description provided for @openCostGroupsNoGroups.
  ///
  /// In en, this message translates to:
  /// **'No cost groups yet'**
  String get openCostGroupsNoGroups;

  /// No description provided for @openCostGroupsNoGroupsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a cost group to track pooled costs recovered through sales.'**
  String get openCostGroupsNoGroupsSubtitle;

  /// No description provided for @openCostGroupsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading cost groups'**
  String get openCostGroupsLoading;

  /// No description provided for @openCostGroupsLoadingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please wait while your cost groups load.'**
  String get openCostGroupsLoadingSubtitle;

  /// No description provided for @openCostGroupsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Cost groups could not be loaded. Check your storage and try again.'**
  String get openCostGroupsLoadFailed;

  /// No description provided for @openCostGroupsRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get openCostGroupsRetry;

  /// No description provided for @openCostGroupDetailLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'This cost group could not be loaded. Check your storage and try again.'**
  String get openCostGroupDetailLoadFailed;

  /// No description provided for @openCostGroupDetailRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get openCostGroupDetailRetry;

  /// No description provided for @openCostGroupDetailLinkedItems.
  ///
  /// In en, this message translates to:
  /// **'Linked items'**
  String get openCostGroupDetailLinkedItems;

  /// No description provided for @openCostGroupDetailNoLinkedItems.
  ///
  /// In en, this message translates to:
  /// **'No stock items are linked to this group yet. Link an item when adding or editing it.'**
  String get openCostGroupDetailNoLinkedItems;

  /// No description provided for @openCostGroupDetailNoProductsForReload.
  ///
  /// In en, this message translates to:
  /// **'Link a stock item to this group before reloading its stock.'**
  String get openCostGroupDetailNoProductsForReload;

  /// No description provided for @openCostGroupDetailReloaded.
  ///
  /// In en, this message translates to:
  /// **'Stock was reloaded successfully.'**
  String get openCostGroupDetailReloaded;

  /// No description provided for @openCostGroupDetailReloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Stock could not be reloaded. Check the stock item and try again.'**
  String get openCostGroupDetailReloadFailed;

  /// No description provided for @openCostGroupDetailNotFound.
  ///
  /// In en, this message translates to:
  /// **'Cost group not found'**
  String get openCostGroupDetailNotFound;

  /// No description provided for @openCostGroupDetailNoNote.
  ///
  /// In en, this message translates to:
  /// **'No note'**
  String get openCostGroupDetailNoNote;

  /// No description provided for @openCostGroupDetailInvestment.
  ///
  /// In en, this message translates to:
  /// **'Investment'**
  String get openCostGroupDetailInvestment;

  /// No description provided for @openCostGroupDetailInitialInvestment.
  ///
  /// In en, this message translates to:
  /// **'Initial investment'**
  String get openCostGroupDetailInitialInvestment;

  /// No description provided for @openCostGroupDetailAllocated.
  ///
  /// In en, this message translates to:
  /// **'Allocated'**
  String get openCostGroupDetailAllocated;

  /// No description provided for @openCostGroupDetailRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get openCostGroupDetailRemaining;

  /// No description provided for @openCostGroupDetailHasRemaining.
  ///
  /// In en, this message translates to:
  /// **'Unallocated'**
  String get openCostGroupDetailHasRemaining;

  /// No description provided for @openCostGroupDetailFullyAllocated.
  ///
  /// In en, this message translates to:
  /// **'Fully allocated'**
  String get openCostGroupDetailFullyAllocated;

  /// No description provided for @openCostGroupDetailMovementHistory.
  ///
  /// In en, this message translates to:
  /// **'Movement history'**
  String get openCostGroupDetailMovementHistory;

  /// No description provided for @openCostGroupDetailNoMovements.
  ///
  /// In en, this message translates to:
  /// **'No movements yet'**
  String get openCostGroupDetailNoMovements;

  /// No description provided for @openCostGroupDetailEntry.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get openCostGroupDetailEntry;

  /// No description provided for @openReceivablesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Money customers owe the business'**
  String get openReceivablesSubtitle;

  /// No description provided for @openReceivablesTotalOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Total outstanding'**
  String get openReceivablesTotalOutstanding;

  /// No description provided for @openReceivablesCustomersOwed.
  ///
  /// In en, this message translates to:
  /// **'Customers owed'**
  String get openReceivablesCustomersOwed;

  /// No description provided for @openReceivablesCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customers with balances'**
  String get openReceivablesCustomers;

  /// No description provided for @openReceivablesOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get openReceivablesOutstanding;

  /// No description provided for @openReceivablesOldestUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Oldest unpaid'**
  String get openReceivablesOldestUnpaid;

  /// No description provided for @openReceivablesNoOutstanding.
  ///
  /// In en, this message translates to:
  /// **'No outstanding balances'**
  String get openReceivablesNoOutstanding;

  /// No description provided for @openReceivablesNoOutstandingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'All customers are paid up.'**
  String get openReceivablesNoOutstandingSubtitle;

  /// No description provided for @openReceivablesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading receivables'**
  String get openReceivablesLoading;

  /// No description provided for @openReceivablesLoadingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please wait while receivables load.'**
  String get openReceivablesLoadingSubtitle;

  /// No description provided for @openAnalyticsFinancialPerformance.
  ///
  /// In en, this message translates to:
  /// **'Financial performance'**
  String get openAnalyticsFinancialPerformance;

  /// No description provided for @openAnalyticsNetProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get openAnalyticsNetProfit;

  /// No description provided for @openAnalyticsCashPosition.
  ///
  /// In en, this message translates to:
  /// **'Cash position'**
  String get openAnalyticsCashPosition;

  /// No description provided for @openAnalyticsPooledCosts.
  ///
  /// In en, this message translates to:
  /// **'Pooled costs'**
  String get openAnalyticsPooledCosts;

  /// No description provided for @openAnalyticsReceivables.
  ///
  /// In en, this message translates to:
  /// **'Receivables'**
  String get openAnalyticsReceivables;

  /// No description provided for @shiftStartTitle.
  ///
  /// In en, this message translates to:
  /// **'Start a shift'**
  String get shiftStartTitle;

  /// No description provided for @shiftStartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No shift is open'**
  String get shiftStartSubtitle;

  /// No description provided for @shiftStartPurpose.
  ///
  /// In en, this message translates to:
  /// **'You need an open shift to {purpose}.'**
  String shiftStartPurpose(Object purpose);

  /// No description provided for @shiftStartNeedDrawer.
  ///
  /// In en, this message translates to:
  /// **'Cash goes into the shift drawer, so a shift must be open first.'**
  String get shiftStartNeedDrawer;

  /// No description provided for @shiftStartOpenShift.
  ///
  /// In en, this message translates to:
  /// **'Opening float'**
  String get shiftStartOpenShift;

  /// No description provided for @shiftStartStartShift.
  ///
  /// In en, this message translates to:
  /// **'Start shift'**
  String get shiftStartStartShift;

  /// No description provided for @fashionDashboardSellAction.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get fashionDashboardSellAction;

  /// No description provided for @fashionDashboardAddProduct.
  ///
  /// In en, this message translates to:
  /// **'Add style'**
  String get fashionDashboardAddProduct;

  /// No description provided for @fashionDashboardReceiveStock.
  ///
  /// In en, this message translates to:
  /// **'Receive stock'**
  String get fashionDashboardReceiveStock;

  /// No description provided for @fashionDashboardCreateReserve.
  ///
  /// In en, this message translates to:
  /// **'Create reserve'**
  String get fashionDashboardCreateReserve;

  /// No description provided for @fashionDashboardViewCatalogue.
  ///
  /// In en, this message translates to:
  /// **'View catalogue'**
  String get fashionDashboardViewCatalogue;

  /// No description provided for @fashionDashboardLowStockVariants.
  ///
  /// In en, this message translates to:
  /// **'Low-stock variants'**
  String get fashionDashboardLowStockVariants;

  /// No description provided for @fashionDashboardReserves.
  ///
  /// In en, this message translates to:
  /// **'Reserves'**
  String get fashionDashboardReserves;

  /// No description provided for @fashionDashboardReservesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open reserves'**
  String get fashionDashboardReservesOpen;

  /// No description provided for @fashionDashboardReservesAwaitingPayment.
  ///
  /// In en, this message translates to:
  /// **'Awaiting payment'**
  String get fashionDashboardReservesAwaitingPayment;

  /// No description provided for @fashionDashboardReservesReady.
  ///
  /// In en, this message translates to:
  /// **'Ready for collection'**
  String get fashionDashboardReservesReady;

  /// No description provided for @fashionDashboardViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get fashionDashboardViewAll;

  /// No description provided for @fashionCatalogueTitle.
  ///
  /// In en, this message translates to:
  /// **'Catalogue'**
  String get fashionCatalogueTitle;

  /// No description provided for @fashionCatalogueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Styles and their variants'**
  String get fashionCatalogueSubtitle;

  /// No description provided for @fashionCatalogueAddStyle.
  ///
  /// In en, this message translates to:
  /// **'Add style'**
  String get fashionCatalogueAddStyle;

  /// No description provided for @fashionCatalogueSearch.
  ///
  /// In en, this message translates to:
  /// **'Search styles'**
  String get fashionCatalogueSearch;

  /// No description provided for @fashionCatalogueSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Name or SKU'**
  String get fashionCatalogueSearchHint;

  /// No description provided for @fashionCatalogueNoStyles.
  ///
  /// In en, this message translates to:
  /// **'No styles yet'**
  String get fashionCatalogueNoStyles;

  /// No description provided for @fashionCatalogueNoStylesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a style to start building your catalogue.'**
  String get fashionCatalogueNoStylesSubtitle;

  /// No description provided for @fashionCatalogueLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading catalogue'**
  String get fashionCatalogueLoading;

  /// No description provided for @fashionCatalogueLoadingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please wait while your styles load.'**
  String get fashionCatalogueLoadingSubtitle;

  /// No description provided for @fashionProductDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Style detail'**
  String get fashionProductDetailTitle;

  /// No description provided for @fashionProductDetailNotFound.
  ///
  /// In en, this message translates to:
  /// **'Style not found'**
  String get fashionProductDetailNotFound;

  /// No description provided for @fashionProductDetailVariants.
  ///
  /// In en, this message translates to:
  /// **'Variants'**
  String get fashionProductDetailVariants;

  /// No description provided for @fashionProductDetailNoVariants.
  ///
  /// In en, this message translates to:
  /// **'No variants yet'**
  String get fashionProductDetailNoVariants;

  /// No description provided for @fashionProductDetailTotalStock.
  ///
  /// In en, this message translates to:
  /// **'Total stock'**
  String get fashionProductDetailTotalStock;

  /// No description provided for @fashionProductDetailLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low-stock variants'**
  String get fashionProductDetailLowStock;

  /// No description provided for @fashionProductDetailEditStyle.
  ///
  /// In en, this message translates to:
  /// **'Edit style'**
  String get fashionProductDetailEditStyle;

  /// No description provided for @fashionProductDetailEditVariant.
  ///
  /// In en, this message translates to:
  /// **'Edit variant'**
  String get fashionProductDetailEditVariant;

  /// No description provided for @fashionProductFormAddStyle.
  ///
  /// In en, this message translates to:
  /// **'Add style'**
  String get fashionProductFormAddStyle;

  /// No description provided for @fashionProductFormEditStyle.
  ///
  /// In en, this message translates to:
  /// **'Edit style'**
  String get fashionProductFormEditStyle;

  /// No description provided for @fashionProductFormAddStyleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a style and its size/colour variants.'**
  String get fashionProductFormAddStyleSubtitle;

  /// No description provided for @fashionProductFormEditStyleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Change the style\'s name, category, and variants.'**
  String get fashionProductFormEditStyleSubtitle;

  /// No description provided for @fashionProductFormProductInfo.
  ///
  /// In en, this message translates to:
  /// **'Product information'**
  String get fashionProductFormProductInfo;

  /// No description provided for @fashionProductFormStyleName.
  ///
  /// In en, this message translates to:
  /// **'Style name'**
  String get fashionProductFormStyleName;

  /// No description provided for @fashionProductFormStyleNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give the style a name'**
  String get fashionProductFormStyleNameRequired;

  /// No description provided for @fashionProductFormCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get fashionProductFormCategory;

  /// No description provided for @fashionProductFormBrand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get fashionProductFormBrand;

  /// No description provided for @fashionProductFormDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get fashionProductFormDescription;

  /// No description provided for @fashionProductFormVariants.
  ///
  /// In en, this message translates to:
  /// **'Variants'**
  String get fashionProductFormVariants;

  /// No description provided for @fashionProductFormAddVariant.
  ///
  /// In en, this message translates to:
  /// **'Add variant'**
  String get fashionProductFormAddVariant;

  /// No description provided for @fashionProductFormVariantName.
  ///
  /// In en, this message translates to:
  /// **'Variant name'**
  String get fashionProductFormVariantName;

  /// No description provided for @fashionProductFormSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get fashionProductFormSize;

  /// No description provided for @fashionProductFormColour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get fashionProductFormColour;

  /// No description provided for @fashionProductFormSKU.
  ///
  /// In en, this message translates to:
  /// **'SKU'**
  String get fashionProductFormSKU;

  /// No description provided for @fashionProductFormBarcode.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get fashionProductFormBarcode;

  /// No description provided for @fashionProductFormStock.
  ///
  /// In en, this message translates to:
  /// **'Starting stock'**
  String get fashionProductFormStock;

  /// No description provided for @fashionProductFormSellPrice.
  ///
  /// In en, this message translates to:
  /// **'Sell price'**
  String get fashionProductFormSellPrice;

  /// No description provided for @fashionProductFormCostPrice.
  ///
  /// In en, this message translates to:
  /// **'Cost price'**
  String get fashionProductFormCostPrice;

  /// No description provided for @fashionProductFormReorderLevel.
  ///
  /// In en, this message translates to:
  /// **'Reorder level'**
  String get fashionProductFormReorderLevel;

  /// No description provided for @reserveScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Reserves'**
  String get reserveScreenTitle;

  /// No description provided for @reserveScreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reserve a variant, take a deposit, collect when fully paid'**
  String get reserveScreenSubtitle;

  /// No description provided for @reserveNewReserve.
  ///
  /// In en, this message translates to:
  /// **'New reserve'**
  String get reserveNewReserve;

  /// No description provided for @reserveCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get reserveCustomer;

  /// No description provided for @reserveStyle.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get reserveStyle;

  /// No description provided for @reserveVariant.
  ///
  /// In en, this message translates to:
  /// **'Variant'**
  String get reserveVariant;

  /// No description provided for @reserveQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get reserveQuantity;

  /// No description provided for @reserveDeposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit (KES)'**
  String get reserveDeposit;

  /// No description provided for @reservePaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get reservePaymentMethod;

  /// No description provided for @reserveReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get reserveReference;

  /// No description provided for @reserveDueDays.
  ///
  /// In en, this message translates to:
  /// **'Due days'**
  String get reserveDueDays;

  /// No description provided for @reserveCreate.
  ///
  /// In en, this message translates to:
  /// **'Create reserve'**
  String get reserveCreate;

  /// No description provided for @reserveReservations.
  ///
  /// In en, this message translates to:
  /// **'Reservations'**
  String get reserveReservations;

  /// No description provided for @reserveNoReserves.
  ///
  /// In en, this message translates to:
  /// **'No reserves yet'**
  String get reserveNoReserves;

  /// No description provided for @reserveCustomerLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get reserveCustomerLabel;

  /// No description provided for @reserveDue.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get reserveDue;

  /// No description provided for @reservePaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get reservePaid;

  /// No description provided for @fashionAnalyticsFinancialPerformance.
  ///
  /// In en, this message translates to:
  /// **'Financial performance'**
  String get fashionAnalyticsFinancialPerformance;

  /// No description provided for @fashionAnalyticsNetProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get fashionAnalyticsNetProfit;

  /// No description provided for @fashionAnalyticsStockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock value'**
  String get fashionAnalyticsStockValue;

  /// No description provided for @fashionAnalyticsLowStockVariants.
  ///
  /// In en, this message translates to:
  /// **'Low-stock variants'**
  String get fashionAnalyticsLowStockVariants;

  /// No description provided for @fashionAnalyticsOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get fashionAnalyticsOutOfStock;

  /// No description provided for @exchangeFindSaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Find the sale to exchange'**
  String get exchangeFindSaleTitle;

  /// No description provided for @exchangeReturnLinesTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what comes back'**
  String get exchangeReturnLinesTitle;

  /// No description provided for @exchangeReplacementTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the replacement'**
  String get exchangeReplacementTitle;

  /// No description provided for @exchangeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm exchange'**
  String get exchangeConfirmTitle;

  /// No description provided for @exchangeSearchLabel.
  ///
  /// In en, this message translates to:
  /// **'Search sales'**
  String get exchangeSearchLabel;

  /// No description provided for @exchangeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Receipt, staff, date, or customer'**
  String get exchangeSearchHint;

  /// No description provided for @exchangeNoSalesFound.
  ///
  /// In en, this message translates to:
  /// **'No matching sales'**
  String get exchangeNoSalesFound;

  /// No description provided for @exchangeStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get exchangeStartOver;

  /// No description provided for @exchangeTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get exchangeTotal;

  /// No description provided for @exchangeReturning.
  ///
  /// In en, this message translates to:
  /// **'Returning from sale'**
  String get exchangeReturning;

  /// No description provided for @exchangeReturnTotal.
  ///
  /// In en, this message translates to:
  /// **'Return value'**
  String get exchangeReturnTotal;

  /// No description provided for @exchangeSold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get exchangeSold;

  /// No description provided for @exchangeAvailable.
  ///
  /// In en, this message translates to:
  /// **'available to return'**
  String get exchangeAvailable;

  /// No description provided for @exchangeLess.
  ///
  /// In en, this message translates to:
  /// **'Return less'**
  String get exchangeLess;

  /// No description provided for @exchangeMore.
  ///
  /// In en, this message translates to:
  /// **'Return more'**
  String get exchangeMore;

  /// No description provided for @exchangeRestock.
  ///
  /// In en, this message translates to:
  /// **'Put back on shelf'**
  String get exchangeRestock;

  /// No description provided for @exchangeWriteOff.
  ///
  /// In en, this message translates to:
  /// **'Write off'**
  String get exchangeWriteOff;

  /// No description provided for @exchangeChooseReplacement.
  ///
  /// In en, this message translates to:
  /// **'Choose replacement variants'**
  String get exchangeChooseReplacement;

  /// No description provided for @exchangeReplacementTotal.
  ///
  /// In en, this message translates to:
  /// **'Replacement value'**
  String get exchangeReplacementTotal;

  /// No description provided for @exchangeNoReplacements.
  ///
  /// In en, this message translates to:
  /// **'Add at least one replacement variant'**
  String get exchangeNoReplacements;

  /// No description provided for @exchangeReview.
  ///
  /// In en, this message translates to:
  /// **'Review exchange'**
  String get exchangeReview;

  /// No description provided for @exchangeReturned.
  ///
  /// In en, this message translates to:
  /// **'Goods returned'**
  String get exchangeReturned;

  /// No description provided for @exchangeDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get exchangeDifference;

  /// No description provided for @exchangeCommit.
  ///
  /// In en, this message translates to:
  /// **'Commit exchange'**
  String get exchangeCommit;

  /// No description provided for @exchangeNoLines.
  ///
  /// In en, this message translates to:
  /// **'This sale has no returnable lines'**
  String get exchangeNoLines;

  /// No description provided for @moreSwitchBusinessProfile.
  ///
  /// In en, this message translates to:
  /// **'Switch business profile'**
  String get moreSwitchBusinessProfile;

  /// No description provided for @moreFashionReserves.
  ///
  /// In en, this message translates to:
  /// **'Fashion reserves'**
  String get moreFashionReserves;

  /// No description provided for @moreExchanges.
  ///
  /// In en, this message translates to:
  /// **'Exchanges'**
  String get moreExchanges;

  /// No description provided for @moreOpenBusinessRecord.
  ///
  /// In en, this message translates to:
  /// **'Open business record'**
  String get moreOpenBusinessRecord;

  /// No description provided for @moreOpenBusinessRecordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Inventory, sales and owner money'**
  String get moreOpenBusinessRecordSubtitle;

  /// No description provided for @moreReportsExports.
  ///
  /// In en, this message translates to:
  /// **'Reports & exports'**
  String get moreReportsExports;

  /// No description provided for @moreHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get moreHelp;

  /// No description provided for @tankRegisterHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tankRegisterHistory;

  /// No description provided for @tankRegisterTankInventory.
  ///
  /// In en, this message translates to:
  /// **'Tank inventory'**
  String get tankRegisterTankInventory;

  /// No description provided for @tankRegisterPackagedBeverages.
  ///
  /// In en, this message translates to:
  /// **'Packaged beverages'**
  String get tankRegisterPackagedBeverages;

  /// No description provided for @tankRegisterMeasuredServings.
  ///
  /// In en, this message translates to:
  /// **'Measured servings'**
  String get tankRegisterMeasuredServings;

  /// No description provided for @tankDetailStockReceived.
  ///
  /// In en, this message translates to:
  /// **'Stock received'**
  String get tankDetailStockReceived;

  /// No description provided for @tankDetailMeasuredSales.
  ///
  /// In en, this message translates to:
  /// **'Measured sales'**
  String get tankDetailMeasuredSales;

  /// No description provided for @crossShopSaleNoLongerOnTill.
  ///
  /// In en, this message translates to:
  /// **'This sale is no longer on this till.'**
  String get crossShopSaleNoLongerOnTill;

  /// No description provided for @crossShopClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get crossShopClose;

  /// No description provided for @crossShopCouldNotLoadSale.
  ///
  /// In en, this message translates to:
  /// **'Could not load this sale.'**
  String get crossShopCouldNotLoadSale;

  /// No description provided for @crossShopAllShopsActivity.
  ///
  /// In en, this message translates to:
  /// **'All shops activity'**
  String get crossShopAllShopsActivity;

  /// No description provided for @crossShopCouldNotReadActivity.
  ///
  /// In en, this message translates to:
  /// **'Could not read shop activity. Pull to retry.'**
  String get crossShopCouldNotReadActivity;

  /// No description provided for @crossShopNoMatchingActivity.
  ///
  /// In en, this message translates to:
  /// **'No matching activity.'**
  String get crossShopNoMatchingActivity;

  /// No description provided for @crossShopLoadMoreActivity.
  ///
  /// In en, this message translates to:
  /// **'Load more activity'**
  String get crossShopLoadMoreActivity;

  /// No description provided for @expensesVoidExpenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Void expense?'**
  String get expensesVoidExpenseTitle;

  /// No description provided for @expensesVoidExpenseBody.
  ///
  /// In en, this message translates to:
  /// **'This keeps the record but removes it from totals.'**
  String get expensesVoidExpenseBody;

  /// No description provided for @expensesCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get expensesCancel;

  /// No description provided for @expensesVoid.
  ///
  /// In en, this message translates to:
  /// **'Void'**
  String get expensesVoid;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpTitle;

  /// No description provided for @cashControlTillCash.
  ///
  /// In en, this message translates to:
  /// **'Till cash'**
  String get cashControlTillCash;

  /// No description provided for @cashControlOtherFunds.
  ///
  /// In en, this message translates to:
  /// **'Other funds'**
  String get cashControlOtherFunds;

  /// No description provided for @cashControlPayLater.
  ///
  /// In en, this message translates to:
  /// **'Pay later'**
  String get cashControlPayLater;

  /// No description provided for @cashControlCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cashControlCash;

  /// No description provided for @cashControlMpesa.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa'**
  String get cashControlMpesa;

  /// No description provided for @cashControlBankTransfer.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer'**
  String get cashControlBankTransfer;

  /// No description provided for @cashControlRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get cashControlRecordPayment;

  /// No description provided for @productDrilldownCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load product analytics.'**
  String get productDrilldownCouldNotLoad;

  /// No description provided for @productDrilldownDetailForPeriod.
  ///
  /// In en, this message translates to:
  /// **'Product detail for the selected period'**
  String get productDrilldownDetailForPeriod;

  /// No description provided for @productDrilldownWhoSellsIt.
  ///
  /// In en, this message translates to:
  /// **'Who sells it'**
  String get productDrilldownWhoSellsIt;

  /// No description provided for @productDrilldownHowCustomersPay.
  ///
  /// In en, this message translates to:
  /// **'How customers pay'**
  String get productDrilldownHowCustomersPay;

  /// No description provided for @productDrilldownWhenItSells.
  ///
  /// In en, this message translates to:
  /// **'When it sells'**
  String get productDrilldownWhenItSells;

  /// No description provided for @productDrilldownBoughtTogether.
  ///
  /// In en, this message translates to:
  /// **'Bought together'**
  String get productDrilldownBoughtTogether;

  /// No description provided for @productDrilldownStockTimeline.
  ///
  /// In en, this message translates to:
  /// **'Stock timeline'**
  String get productDrilldownStockTimeline;

  /// No description provided for @productDrilldownPriceCostHistory.
  ///
  /// In en, this message translates to:
  /// **'Price and cost history'**
  String get productDrilldownPriceCostHistory;

  /// No description provided for @productDrilldownTransactionsContaining.
  ///
  /// In en, this message translates to:
  /// **'Transactions containing this product'**
  String get productDrilldownTransactionsContaining;

  /// No description provided for @productDrilldownProductSale.
  ///
  /// In en, this message translates to:
  /// **'Product sale'**
  String get productDrilldownProductSale;

  /// No description provided for @productDrilldownClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get productDrilldownClose;

  /// No description provided for @productDrilldownCouldNotLoadRemoteSale.
  ///
  /// In en, this message translates to:
  /// **'Could not load this remote sale.'**
  String get productDrilldownCouldNotLoadRemoteSale;

  /// No description provided for @productDrilldownSaleNoLongerOnTill.
  ///
  /// In en, this message translates to:
  /// **'This sale is no longer on this till.'**
  String get productDrilldownSaleNoLongerOnTill;

  /// No description provided for @ownerSetupCouldNotOpenDocument.
  ///
  /// In en, this message translates to:
  /// **'Could not open document'**
  String get ownerSetupCouldNotOpenDocument;

  /// No description provided for @ownerSetupAgreeTerms.
  ///
  /// In en, this message translates to:
  /// **'I agree to the Terms of Service'**
  String get ownerSetupAgreeTerms;

  /// No description provided for @ownerSetupAgreePrivacy.
  ///
  /// In en, this message translates to:
  /// **'I agree to the Privacy Policy'**
  String get ownerSetupAgreePrivacy;

  /// No description provided for @profileFormAddDrink.
  ///
  /// In en, this message translates to:
  /// **'Add drink'**
  String get profileFormAddDrink;

  /// No description provided for @profileFormBottle.
  ///
  /// In en, this message translates to:
  /// **'Bottle'**
  String get profileFormBottle;

  /// No description provided for @profileFormCrate.
  ///
  /// In en, this message translates to:
  /// **'Crate'**
  String get profileFormCrate;

  /// No description provided for @profileFormKeg.
  ///
  /// In en, this message translates to:
  /// **'Keg'**
  String get profileFormKeg;

  /// No description provided for @profileFormShot.
  ///
  /// In en, this message translates to:
  /// **'Shot'**
  String get profileFormShot;

  /// No description provided for @profileFormSingleBottle.
  ///
  /// In en, this message translates to:
  /// **'Single bottle'**
  String get profileFormSingleBottle;

  /// No description provided for @profileFormCrateOfBottles.
  ///
  /// In en, this message translates to:
  /// **'Crate of bottles'**
  String get profileFormCrateOfBottles;

  /// No description provided for @profileFormCarton.
  ///
  /// In en, this message translates to:
  /// **'Carton'**
  String get profileFormCarton;

  /// No description provided for @profileFormCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get profileFormCancel;

  /// No description provided for @profileFormSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get profileFormSave;

  /// No description provided for @profileFormAddProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get profileFormAddProduct;

  /// No description provided for @dukaFormTitle.
  ///
  /// In en, this message translates to:
  /// **'Add loose goods'**
  String get dukaFormTitle;

  /// No description provided for @dukaFormSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set the stock amount and how you sell this product.'**
  String get dukaFormSubtitle;

  /// No description provided for @dukaFieldProductName.
  ///
  /// In en, this message translates to:
  /// **'Product name'**
  String get dukaFieldProductName;

  /// No description provided for @dukaFieldProductNameHint.
  ///
  /// In en, this message translates to:
  /// **'Write the product name.'**
  String get dukaFieldProductNameHint;

  /// No description provided for @dukaFieldEach.
  ///
  /// In en, this message translates to:
  /// **'Each'**
  String get dukaFieldEach;

  /// No description provided for @dukaFieldContainerAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount in one full container (kg)'**
  String get dukaFieldContainerAmount;

  /// No description provided for @dukaFieldContainerAmountHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the weight in kilograms, for example 10 for a 10 kg bag.'**
  String get dukaFieldContainerAmountHint;

  /// No description provided for @dukaFieldContainerCost.
  ///
  /// In en, this message translates to:
  /// **'Cost of one full container (KSh)'**
  String get dukaFieldContainerCost;

  /// No description provided for @dukaFieldContainerCostHint.
  ///
  /// In en, this message translates to:
  /// **'Enter what you paid for one full container.'**
  String get dukaFieldContainerCostHint;

  /// No description provided for @dukaFieldContainerCount.
  ///
  /// In en, this message translates to:
  /// **'Full containers in stock'**
  String get dukaFieldContainerCount;

  /// No description provided for @dukaFieldContainerCountHint.
  ///
  /// In en, this message translates to:
  /// **'Enter how many full containers you have. Use 0 if stock has not arrived.'**
  String get dukaFieldContainerCountHint;

  /// No description provided for @dukaServingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Servings'**
  String get dukaServingsTitle;

  /// No description provided for @dukaServingsHint.
  ///
  /// In en, this message translates to:
  /// **'Add each way you sell this product, such as a small or large portion.'**
  String get dukaServingsHint;

  /// No description provided for @dukaServingLabel.
  ///
  /// In en, this message translates to:
  /// **'Serving {n}'**
  String dukaServingLabel(Object n);

  /// No description provided for @dukaServingRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove this serving'**
  String get dukaServingRemove;

  /// No description provided for @dukaServingAdd.
  ///
  /// In en, this message translates to:
  /// **'Add serving'**
  String get dukaServingAdd;

  /// No description provided for @dukaServingName.
  ///
  /// In en, this message translates to:
  /// **'Serving name'**
  String get dukaServingName;

  /// No description provided for @dukaServingNameHint.
  ///
  /// In en, this message translates to:
  /// **'For example: Small portion, Large portion.'**
  String get dukaServingNameHint;

  /// No description provided for @dukaServingAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount per serving (g)'**
  String get dukaServingAmount;

  /// No description provided for @dukaServingAmountHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the weight in grams, for example 500. Leave blank if you do not weigh servings.'**
  String get dukaServingAmountHint;

  /// No description provided for @dukaServingPrice.
  ///
  /// In en, this message translates to:
  /// **'Price per serving (KSh)'**
  String get dukaServingPrice;

  /// No description provided for @dukaServingPriceHint.
  ///
  /// In en, this message translates to:
  /// **'Enter what you charge for one serving.'**
  String get dukaServingPriceHint;

  /// No description provided for @dukaNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the product name.'**
  String get dukaNameRequired;

  /// No description provided for @dukaContainerAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount in one full container using numbers only.'**
  String get dukaContainerAmountInvalid;

  /// No description provided for @dukaContainerCountRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter how many full containers you have. Use 0 if none have arrived.'**
  String get dukaContainerCountRequired;

  /// No description provided for @dukaContainerCostInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the cost of one full container using numbers only.'**
  String get dukaContainerCostInvalid;

  /// No description provided for @dukaServingRequired.
  ///
  /// In en, this message translates to:
  /// **'Add at least one way to sell this product.'**
  String get dukaServingRequired;

  /// No description provided for @dukaServingNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name for this serving.'**
  String get dukaServingNameRequired;

  /// No description provided for @dukaServingPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the serving price using numbers only.'**
  String get dukaServingPriceInvalid;

  /// No description provided for @dukaServingAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid serving weight, or leave it blank.'**
  String get dukaServingAmountInvalid;

  /// No description provided for @dukaServingTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This serving cannot weigh more than the full container.'**
  String get dukaServingTooLarge;

  /// No description provided for @dukaProductCreated.
  ///
  /// In en, this message translates to:
  /// **'{name} was added. You can now sell it using the servings you set.'**
  String dukaProductCreated(Object name);

  /// No description provided for @dukaSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'This product could not be saved. Your entries are still here — try again.'**
  String get dukaSaveFailed;

  /// No description provided for @dukaSaveProduct.
  ///
  /// In en, this message translates to:
  /// **'Save product'**
  String get dukaSaveProduct;

  /// No description provided for @profileFormEach.
  ///
  /// In en, this message translates to:
  /// **'Each'**
  String get profileFormEach;

  /// No description provided for @profileFormKilogram.
  ///
  /// In en, this message translates to:
  /// **'Kilogram'**
  String get profileFormKilogram;

  /// No description provided for @profileFormLitre.
  ///
  /// In en, this message translates to:
  /// **'Litre'**
  String get profileFormLitre;

  /// No description provided for @profileFormPack.
  ///
  /// In en, this message translates to:
  /// **'Pack'**
  String get profileFormPack;

  /// No description provided for @profileFormTrackVariants.
  ///
  /// In en, this message translates to:
  /// **'Track variants (sizes/colours)'**
  String get profileFormTrackVariants;

  /// No description provided for @profileFormAddFashionStyle.
  ///
  /// In en, this message translates to:
  /// **'Add fashion style'**
  String get profileFormAddFashionStyle;

  /// No description provided for @profileFormVariants.
  ///
  /// In en, this message translates to:
  /// **'Variants'**
  String get profileFormVariants;

  /// No description provided for @profileFormAddVariant.
  ///
  /// In en, this message translates to:
  /// **'Add variant'**
  String get profileFormAddVariant;

  /// No description provided for @profileFormAddItemOrService.
  ///
  /// In en, this message translates to:
  /// **'Add item or service'**
  String get profileFormAddItemOrService;

  /// No description provided for @profileFormTrackStock.
  ///
  /// In en, this message translates to:
  /// **'Track stock'**
  String get profileFormTrackStock;

  /// No description provided for @receiveStockNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get receiveStockNeedsReview;

  /// No description provided for @receiveStockVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get receiveStockVerified;

  /// No description provided for @receiveStockValidException.
  ///
  /// In en, this message translates to:
  /// **'Valid exception'**
  String get receiveStockValidException;

  /// No description provided for @receiveStockUnmatched.
  ///
  /// In en, this message translates to:
  /// **'Unmatched'**
  String get receiveStockUnmatched;

  /// No description provided for @staffLoginChooseShop.
  ///
  /// In en, this message translates to:
  /// **'Choose shop'**
  String get staffLoginChooseShop;

  /// No description provided for @staffLoginCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get staffLoginCancel;

  /// No description provided for @stocktakeEnterAllCounts.
  ///
  /// In en, this message translates to:
  /// **'Enter every count before applying'**
  String get stocktakeEnterAllCounts;

  /// No description provided for @stocktakeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get stocktakeCancel;

  /// No description provided for @stocktakeSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get stocktakeSave;

  /// No description provided for @stocktakeBlindCount.
  ///
  /// In en, this message translates to:
  /// **'Blind count'**
  String get stocktakeBlindCount;

  /// No description provided for @stocktakeHideExpected.
  ///
  /// In en, this message translates to:
  /// **'Hide expected quantities while counting'**
  String get stocktakeHideExpected;

  /// No description provided for @stocktakeFreezeCounted.
  ///
  /// In en, this message translates to:
  /// **'Freeze counted items'**
  String get stocktakeFreezeCounted;

  /// No description provided for @stocktakeBlockSales.
  ///
  /// In en, this message translates to:
  /// **'Block sales for items in this count'**
  String get stocktakeBlockSales;

  /// No description provided for @stocktakeTankDip.
  ///
  /// In en, this message translates to:
  /// **'Tank dip'**
  String get stocktakeTankDip;

  /// No description provided for @stocktakeStart.
  ///
  /// In en, this message translates to:
  /// **'Start stocktake'**
  String get stocktakeStart;

  /// No description provided for @stocktakeRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent stocktakes'**
  String get stocktakeRecent;

  /// No description provided for @stocktakeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply stocktake'**
  String get stocktakeApply;

  /// No description provided for @termDrinksProduct.
  ///
  /// In en, this message translates to:
  /// **'Drink'**
  String get termDrinksProduct;

  /// No description provided for @termDrinksProductPlural.
  ///
  /// In en, this message translates to:
  /// **'Drinks'**
  String get termDrinksProductPlural;

  /// No description provided for @termDrinksSale.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get termDrinksSale;

  /// No description provided for @termDrinksStock.
  ///
  /// In en, this message translates to:
  /// **'Bar stock'**
  String get termDrinksStock;

  /// No description provided for @termDrinksPrimaryAction.
  ///
  /// In en, this message translates to:
  /// **'Start sale'**
  String get termDrinksPrimaryAction;

  /// No description provided for @termDukaProduct.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get termDukaProduct;

  /// No description provided for @termDukaProductPlural.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get termDukaProductPlural;

  /// No description provided for @termDukaSale.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get termDukaSale;

  /// No description provided for @termDukaStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get termDukaStock;

  /// No description provided for @termDukaPrimaryAction.
  ///
  /// In en, this message translates to:
  /// **'Start sale'**
  String get termDukaPrimaryAction;

  /// No description provided for @termFashionProduct.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get termFashionProduct;

  /// No description provided for @termFashionProductPlural.
  ///
  /// In en, this message translates to:
  /// **'Styles'**
  String get termFashionProductPlural;

  /// No description provided for @termFashionSale.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get termFashionSale;

  /// No description provided for @termFashionStock.
  ///
  /// In en, this message translates to:
  /// **'Catalogue'**
  String get termFashionStock;

  /// No description provided for @termFashionPrimaryAction.
  ///
  /// In en, this message translates to:
  /// **'Start sale'**
  String get termFashionPrimaryAction;

  /// No description provided for @termOpenProduct.
  ///
  /// In en, this message translates to:
  /// **'Item or service'**
  String get termOpenProduct;

  /// No description provided for @termOpenProductPlural.
  ///
  /// In en, this message translates to:
  /// **'Items and services'**
  String get termOpenProductPlural;

  /// No description provided for @termOpenSale.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get termOpenSale;

  /// No description provided for @termOpenStock.
  ///
  /// In en, this message translates to:
  /// **'Optional stock'**
  String get termOpenStock;

  /// No description provided for @termOpenPrimaryAction.
  ///
  /// In en, this message translates to:
  /// **'Record sale'**
  String get termOpenPrimaryAction;

  /// No description provided for @settingsCashierPayoutApprovalLimit.
  ///
  /// In en, this message translates to:
  /// **'Cashier payout approval limit'**
  String get settingsCashierPayoutApprovalLimit;

  /// No description provided for @settingsDiscountsPriceOverrides.
  ///
  /// In en, this message translates to:
  /// **'Discounts and price overrides'**
  String get settingsDiscountsPriceOverrides;

  /// No description provided for @settingsSetupMpesaPayHero.
  ///
  /// In en, this message translates to:
  /// **'Set up M-Pesa with PayHero'**
  String get settingsSetupMpesaPayHero;

  /// No description provided for @settingsMpesaTill.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa Till'**
  String get settingsMpesaTill;

  /// No description provided for @settingsMpesaPaybill.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa Paybill'**
  String get settingsMpesaPaybill;

  /// No description provided for @settingsSaveChannel.
  ///
  /// In en, this message translates to:
  /// **'Save channel'**
  String get settingsSaveChannel;

  /// No description provided for @settingsCouldNotOpenDocument.
  ///
  /// In en, this message translates to:
  /// **'Could not open document'**
  String get settingsCouldNotOpenDocument;

  /// No description provided for @settingsTermsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get settingsTermsOfService;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsDrawerConnector.
  ///
  /// In en, this message translates to:
  /// **'Drawer connector'**
  String get settingsDrawerConnector;

  /// No description provided for @settingsPulseTiming.
  ///
  /// In en, this message translates to:
  /// **'Pulse timing'**
  String get settingsPulseTiming;

  /// No description provided for @settingsPulseTimingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust only if the paired drawer needs it'**
  String get settingsPulseTimingSubtitle;

  /// No description provided for @settingsEnableDiscounts.
  ///
  /// In en, this message translates to:
  /// **'Enable discounts'**
  String get settingsEnableDiscounts;

  /// No description provided for @settingsRequireReason.
  ///
  /// In en, this message translates to:
  /// **'Require a reason'**
  String get settingsRequireReason;

  /// No description provided for @settingsAllowDiscountsBelowCost.
  ///
  /// In en, this message translates to:
  /// **'Allow discounts below cost'**
  String get settingsAllowDiscountsBelowCost;

  /// No description provided for @settingsIncomingMpesaPayments.
  ///
  /// In en, this message translates to:
  /// **'Incoming M-Pesa payments'**
  String get settingsIncomingMpesaPayments;

  /// No description provided for @settingsOpenSyncCenter.
  ///
  /// In en, this message translates to:
  /// **'Open Sync Center'**
  String get settingsOpenSyncCenter;

  /// No description provided for @settingsBackupAllShopData.
  ///
  /// In en, this message translates to:
  /// **'Back up all shop data'**
  String get settingsBackupAllShopData;

  /// No description provided for @settingsFullBackupDisclosure.
  ///
  /// In en, this message translates to:
  /// **'A full backup includes all saved shop records, including Business details. Anyone with the backup file and its passphrase can restore it.'**
  String get settingsFullBackupDisclosure;

  /// No description provided for @settingsRestoreAllShopData.
  ///
  /// In en, this message translates to:
  /// **'Restore all shop data'**
  String get settingsRestoreAllShopData;

  /// No description provided for @settingsUploadPortableCloudCopy.
  ///
  /// In en, this message translates to:
  /// **'Upload portable cloud copy'**
  String get settingsUploadPortableCloudCopy;

  /// No description provided for @settingsRestoreLatestCloudCopy.
  ///
  /// In en, this message translates to:
  /// **'Restore latest cloud copy'**
  String get settingsRestoreLatestCloudCopy;

  /// No description provided for @settingsSeedBlackbeeProducts.
  ///
  /// In en, this message translates to:
  /// **'Seed BlackBee products'**
  String get settingsSeedBlackbeeProducts;

  /// No description provided for @settingsAddVariant.
  ///
  /// In en, this message translates to:
  /// **'Add variant'**
  String get settingsAddVariant;

  /// No description provided for @settingsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get settingsCancel;

  /// No description provided for @settingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsSave;

  /// No description provided for @settingsPin1.
  ///
  /// In en, this message translates to:
  /// **'Pin 1'**
  String get settingsPin1;

  /// No description provided for @settingsPin2.
  ///
  /// In en, this message translates to:
  /// **'Pin 2'**
  String get settingsPin2;

  /// No description provided for @settingsSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsSaveButton;

  /// No description provided for @reportsDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get reportsDone;

  /// No description provided for @reportsCupSales.
  ///
  /// In en, this message translates to:
  /// **'Cup sales'**
  String get reportsCupSales;

  /// No description provided for @reportsTopMovers.
  ///
  /// In en, this message translates to:
  /// **'Top movers'**
  String get reportsTopMovers;

  /// No description provided for @reportsPdfReport.
  ///
  /// In en, this message translates to:
  /// **'PDF report'**
  String get reportsPdfReport;

  /// No description provided for @reportsEncryptedSalesExport.
  ///
  /// In en, this message translates to:
  /// **'Encrypted sales workbook'**
  String get reportsEncryptedSalesExport;

  /// No description provided for @reportsReadableWorkbook.
  ///
  /// In en, this message translates to:
  /// **'Readable business workbook (.xlsx)'**
  String get reportsReadableWorkbook;

  /// No description provided for @reportsChooseSections.
  ///
  /// In en, this message translates to:
  /// **'Choose report sections'**
  String get reportsChooseSections;

  /// No description provided for @reportsSectionsHint.
  ///
  /// In en, this message translates to:
  /// **'Choose the sections to include in both exports.'**
  String get reportsSectionsHint;

  /// No description provided for @reportsExportSelected.
  ///
  /// In en, this message translates to:
  /// **'Export selected sections'**
  String get reportsExportSelected;

  /// No description provided for @reportsSectionSummary.
  ///
  /// In en, this message translates to:
  /// **'Financial summary'**
  String get reportsSectionSummary;

  /// No description provided for @reportsSectionDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily sales and trend'**
  String get reportsSectionDaily;

  /// No description provided for @reportsSectionProducts.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get reportsSectionProducts;

  /// No description provided for @reportsSectionStaff.
  ///
  /// In en, this message translates to:
  /// **'Sales by cashier'**
  String get reportsSectionStaff;

  /// No description provided for @reportsSectionPayments.
  ///
  /// In en, this message translates to:
  /// **'Confirmed payments'**
  String get reportsSectionPayments;

  /// No description provided for @reportsSectionShifts.
  ///
  /// In en, this message translates to:
  /// **'Shift close reports'**
  String get reportsSectionShifts;

  /// No description provided for @reportsSectionDrawer.
  ///
  /// In en, this message translates to:
  /// **'Drawer activity'**
  String get reportsSectionDrawer;

  /// No description provided for @reportsSectionAudit.
  ///
  /// In en, this message translates to:
  /// **'Local audit trail'**
  String get reportsSectionAudit;

  /// No description provided for @reportsTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get reportsTabOverview;

  /// No description provided for @reportsTabSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get reportsTabSales;

  /// No description provided for @reportsTabProducts.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get reportsTabProducts;

  /// No description provided for @reportsTabPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get reportsTabPayments;

  /// No description provided for @reportsTabTeamAndTill.
  ///
  /// In en, this message translates to:
  /// **'Team & till'**
  String get reportsTabTeamAndTill;

  /// No description provided for @reportsTransactionsByDay.
  ///
  /// In en, this message translates to:
  /// **'Transactions by day'**
  String get reportsTransactionsByDay;

  /// No description provided for @reportsTransactionsByDayHint.
  ///
  /// In en, this message translates to:
  /// **'Daily count of recorded sales, not sales value.'**
  String get reportsTransactionsByDayHint;

  /// No description provided for @reportsDailyValues.
  ///
  /// In en, this message translates to:
  /// **'View daily values'**
  String get reportsDailyValues;

  /// No description provided for @reportsDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get reportsDate;

  /// No description provided for @reportsNoProductBreakdown.
  ///
  /// In en, this message translates to:
  /// **'No product breakdown is available for this period.'**
  String get reportsNoProductBreakdown;

  /// No description provided for @reportsCashierFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter sales and till activity by cashier'**
  String get reportsCashierFilterHint;

  /// No description provided for @reportsExport.
  ///
  /// In en, this message translates to:
  /// **'Export report'**
  String get reportsExport;

  /// No description provided for @reportsPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get reportsPeriod;

  /// No description provided for @reportsRangeDays.
  ///
  /// In en, this message translates to:
  /// **'Last {days} days'**
  String reportsRangeDays(int days);

  /// No description provided for @reportsRangeYear.
  ///
  /// In en, this message translates to:
  /// **'Last year'**
  String get reportsRangeYear;

  /// No description provided for @reportsRangeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom dates'**
  String get reportsRangeCustom;

  /// No description provided for @reportsSelectedPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period: {start} – {end}'**
  String reportsSelectedPeriod(Object start, Object end);

  /// No description provided for @reportsOverviewHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Net receipts'**
  String get reportsOverviewHeroTitle;

  /// No description provided for @reportsNetReceiptsBasis.
  ///
  /// In en, this message translates to:
  /// **'Gross sales less refunds; VAT included.'**
  String get reportsNetReceiptsBasis;

  /// No description provided for @reportsTrendSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Sales trend'**
  String get reportsTrendSectionTitle;

  /// No description provided for @reportsTrendNetReceipts.
  ///
  /// In en, this message translates to:
  /// **'Net receipts'**
  String get reportsTrendNetReceipts;

  /// No description provided for @reportsTrendGrossProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross profit'**
  String get reportsTrendGrossProfit;

  /// No description provided for @reportsTrendTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get reportsTrendTransactions;

  /// No description provided for @reportsTrendHint.
  ///
  /// In en, this message translates to:
  /// **'Switch between net receipts, gross profit, and sale counts. Refunds can make net receipts negative. Tap a point to filter sales.'**
  String get reportsTrendHint;

  /// No description provided for @reportsTrendValues.
  ///
  /// In en, this message translates to:
  /// **'View trend values'**
  String get reportsTrendValues;

  /// No description provided for @reportsGrossProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross profit'**
  String get reportsGrossProfit;

  /// No description provided for @reportsGrossProfitBasis.
  ///
  /// In en, this message translates to:
  /// **'After recorded product costs and returns'**
  String get reportsGrossProfitBasis;

  /// No description provided for @reportsNetProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get reportsNetProfit;

  /// No description provided for @reportsPostedExpenses.
  ///
  /// In en, this message translates to:
  /// **'Posted expenses: {amount}'**
  String reportsPostedExpenses(String amount);

  /// No description provided for @reportsSaleReceipts.
  ///
  /// In en, this message translates to:
  /// **'Sale receipts'**
  String get reportsSaleReceipts;

  /// No description provided for @reportsAverageReceipt.
  ///
  /// In en, this message translates to:
  /// **'Average receipt'**
  String get reportsAverageReceipt;

  /// No description provided for @reportsAverageReceiptBasis.
  ///
  /// In en, this message translates to:
  /// **'Average of original sale receipts'**
  String get reportsAverageReceiptBasis;

  /// No description provided for @reportsRefunds.
  ///
  /// In en, this message translates to:
  /// **'Refunds'**
  String get reportsRefunds;

  /// No description provided for @reportsRefundsBasis.
  ///
  /// In en, this message translates to:
  /// **'Issued during this period'**
  String get reportsRefundsBasis;

  /// No description provided for @reportsNetMargin.
  ///
  /// In en, this message translates to:
  /// **'Net margin'**
  String get reportsNetMargin;

  /// No description provided for @reportsNetMarginBasis.
  ///
  /// In en, this message translates to:
  /// **'Net profit divided by net receipts'**
  String get reportsNetMarginBasis;

  /// No description provided for @reportsPeriodChange.
  ///
  /// In en, this message translates to:
  /// **'{change} vs previous period'**
  String reportsPeriodChange(String change);

  /// No description provided for @reportsPreviousPeriodValue.
  ///
  /// In en, this message translates to:
  /// **'Previous period ({start} – {end}): {amount}'**
  String reportsPreviousPeriodValue(String start, String end, String amount);

  /// No description provided for @reportsComparisonUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Previous-period comparison unavailable'**
  String get reportsComparisonUnavailable;

  /// No description provided for @reportsViewSalesForPeriod.
  ///
  /// In en, this message translates to:
  /// **'View sales for {period}'**
  String reportsViewSalesForPeriod(String period);

  /// No description provided for @reportsSalesPeriodFilter.
  ///
  /// In en, this message translates to:
  /// **'Filtered to {period}'**
  String reportsSalesPeriodFilter(String period);

  /// No description provided for @reportsClearDateFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear date filter'**
  String get reportsClearDateFilter;

  /// No description provided for @reportsNoSalesForFilters.
  ///
  /// In en, this message translates to:
  /// **'No sales match the selected date, cashier, payment, and product filters.'**
  String get reportsNoSalesForFilters;

  /// No description provided for @reportsCashierFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Cashier'**
  String get reportsCashierFilterLabel;

  /// No description provided for @reportsAllCashiers.
  ///
  /// In en, this message translates to:
  /// **'All cashiers'**
  String get reportsAllCashiers;

  /// No description provided for @reportsPaymentFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get reportsPaymentFilterLabel;

  /// No description provided for @reportsAllPaymentMethods.
  ///
  /// In en, this message translates to:
  /// **'All payment methods'**
  String get reportsAllPaymentMethods;

  /// No description provided for @reportsProductFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get reportsProductFilterLabel;

  /// No description provided for @reportsAllProducts.
  ///
  /// In en, this message translates to:
  /// **'All products'**
  String get reportsAllProducts;

  /// No description provided for @reportsActiveFilters.
  ///
  /// In en, this message translates to:
  /// **'Active filters'**
  String get reportsActiveFilters;

  /// No description provided for @reportsResetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset all filters'**
  String get reportsResetFilters;

  /// No description provided for @reportsTrendSummary.
  ///
  /// In en, this message translates to:
  /// **'Across this period, {metric} totaled {total}. Highest bucket: {peak} ({peakValue}).'**
  String reportsTrendSummary(
      String metric, String total, String peak, String peakValue);

  /// No description provided for @reportsTrendSummaryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recorded activity in this period.'**
  String get reportsTrendSummaryEmpty;

  /// No description provided for @reportsProductSortLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort products by'**
  String get reportsProductSortLabel;

  /// No description provided for @reportsSortByRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get reportsSortByRevenue;

  /// No description provided for @reportsSortByUnits.
  ///
  /// In en, this message translates to:
  /// **'Units sold'**
  String get reportsSortByUnits;

  /// No description provided for @reportsSortByProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get reportsSortByProfit;

  /// No description provided for @reportsProductColumn.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get reportsProductColumn;

  /// No description provided for @reportsUnitsSold.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get reportsUnitsSold;

  /// No description provided for @reportsProductRevenue.
  ///
  /// In en, this message translates to:
  /// **'Net revenue'**
  String get reportsProductRevenue;

  /// No description provided for @reportsProductProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross profit'**
  String get reportsProductProfit;

  /// No description provided for @reportsProductContribution.
  ///
  /// In en, this message translates to:
  /// **'Revenue share'**
  String get reportsProductContribution;

  /// No description provided for @reportsProductContributionBasis.
  ///
  /// In en, this message translates to:
  /// **'Share of net revenue across listed products; returns are deducted.'**
  String get reportsProductContributionBasis;

  /// No description provided for @reportsPaymentBreakdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get reportsPaymentBreakdownTitle;

  /// No description provided for @reportsPaymentsBasis.
  ///
  /// In en, this message translates to:
  /// **'Confirmed tender amounts before refunds. Shares are of confirmed payments in this period.'**
  String get reportsPaymentsBasis;

  /// No description provided for @reportsPaymentAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount received'**
  String get reportsPaymentAmount;

  /// No description provided for @reportsPaymentShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get reportsPaymentShare;

  /// No description provided for @reportsPaymentTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get reportsPaymentTransactions;

  /// No description provided for @reportsSplitPayment.
  ///
  /// In en, this message translates to:
  /// **'Split payment'**
  String get reportsSplitPayment;

  /// No description provided for @reportsNoPayments.
  ///
  /// In en, this message translates to:
  /// **'No confirmed payments in this period.'**
  String get reportsNoPayments;

  /// No description provided for @reportsTeamSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get reportsTeamSales;

  /// No description provided for @reportsTeamProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get reportsTeamProfit;

  /// No description provided for @reportsTeamTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get reportsTeamTransactions;

  /// No description provided for @reportsTeamAverageReceipt.
  ///
  /// In en, this message translates to:
  /// **'Average receipt'**
  String get reportsTeamAverageReceipt;

  /// No description provided for @reportsStaffComparisonBasis.
  ///
  /// In en, this message translates to:
  /// **'Sales and profit are from original receipts; refunds are shown separately in the overview.'**
  String get reportsStaffComparisonBasis;

  /// No description provided for @reportsStaffComparisonSpoken.
  ///
  /// In en, this message translates to:
  /// **'{name}, {count, plural, =1{1 transaction} other{{count} transactions}}, sales {sales}, profit {profit}, average receipt {average}'**
  String reportsStaffComparisonSpoken(
      String name, int count, String sales, String profit, String average);

  /// No description provided for @reportsViewReconciliation.
  ///
  /// In en, this message translates to:
  /// **'View reconciliation'**
  String get reportsViewReconciliation;

  /// No description provided for @reportsReconciliationDetails.
  ///
  /// In en, this message translates to:
  /// **'Shift reconciliation'**
  String get reportsReconciliationDetails;

  /// No description provided for @reportsExpectedCash.
  ///
  /// In en, this message translates to:
  /// **'Expected cash'**
  String get reportsExpectedCash;

  /// No description provided for @reportsCountedCash.
  ///
  /// In en, this message translates to:
  /// **'Counted cash'**
  String get reportsCountedCash;

  /// No description provided for @reportsVariance.
  ///
  /// In en, this message translates to:
  /// **'Over / short'**
  String get reportsVariance;

  /// No description provided for @reportsReconciliationRecordedAt.
  ///
  /// In en, this message translates to:
  /// **'Recorded {date}'**
  String reportsReconciliationRecordedAt(String date);

  /// No description provided for @reportsNoReconciliationDetails.
  ///
  /// In en, this message translates to:
  /// **'This shift has not been reconciled.'**
  String get reportsNoReconciliationDetails;

  /// No description provided for @reportsReconciliationHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Count history'**
  String get reportsReconciliationHistoryTitle;

  /// No description provided for @reportsShiftOpen.
  ///
  /// In en, this message translates to:
  /// **'Still open'**
  String get reportsShiftOpen;

  /// No description provided for @reportsShiftNotReconciled.
  ///
  /// In en, this message translates to:
  /// **'Not reconciled'**
  String get reportsShiftNotReconciled;

  /// No description provided for @reportsShiftBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get reportsShiftBalanced;

  /// No description provided for @reportsShiftShort.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get reportsShiftShort;

  /// No description provided for @reportsShiftOver.
  ///
  /// In en, this message translates to:
  /// **'Over'**
  String get reportsShiftOver;

  /// No description provided for @reportsIncompleteWarning.
  ///
  /// In en, this message translates to:
  /// **'Some report sections could not load. The displayed figures may be incomplete; refresh to try again.'**
  String get reportsIncompleteWarning;

  /// No description provided for @reportsReconciledFinancialStatement.
  ///
  /// In en, this message translates to:
  /// **'Reconciled financial statement'**
  String get reportsReconciledFinancialStatement;

  /// No description provided for @reportsDirectCost.
  ///
  /// In en, this message translates to:
  /// **'Direct cost (COGS)'**
  String get reportsDirectCost;

  /// No description provided for @reportsOperatingExpenses.
  ///
  /// In en, this message translates to:
  /// **'Operating expenses'**
  String get reportsOperatingExpenses;

  /// No description provided for @reportsZReport.
  ///
  /// In en, this message translates to:
  /// **'Z report'**
  String get reportsZReport;

  /// No description provided for @transactionsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get transactionsAll;

  /// No description provided for @exchangeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Exchange #\$exchangeId recorded — return and replacement committed.'**
  String get exchangeRecorded;

  /// No description provided for @exchangeAddReplacement.
  ///
  /// In en, this message translates to:
  /// **'Add replacement variant'**
  String get exchangeAddReplacement;

  /// No description provided for @exchangeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get exchangeCancel;

  /// No description provided for @exchangeAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get exchangeAdd;

  /// No description provided for @exchangeVariantNotFound.
  ///
  /// In en, this message translates to:
  /// **'Variant not found'**
  String get exchangeVariantNotFound;

  /// No description provided for @exchangeInsufficientStock.
  ///
  /// In en, this message translates to:
  /// **'Insufficient stock'**
  String get exchangeInsufficientStock;

  /// No description provided for @exchangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: \$e'**
  String get exchangeFailed;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @closeShift.
  ///
  /// In en, this message translates to:
  /// **'Close shift'**
  String get closeShift;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @heldSalesRemain.
  ///
  /// In en, this message translates to:
  /// **'Held sales remain'**
  String get heldSalesRemain;

  /// No description provided for @keepShiftOpen.
  ///
  /// In en, this message translates to:
  /// **'Keep shift open'**
  String get keepShiftOpen;

  /// No description provided for @livePreviewNoReportNumberIsUsed.
  ///
  /// In en, this message translates to:
  /// **'Live preview · no report number is used'**
  String get livePreviewNoReportNumberIsUsed;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @openDrawer.
  ///
  /// In en, this message translates to:
  /// **'Open drawer'**
  String get openDrawer;

  /// No description provided for @xReportPreview.
  ///
  /// In en, this message translates to:
  /// **'X report preview'**
  String get xReportPreview;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @addMoreProducts.
  ///
  /// In en, this message translates to:
  /// **'Add more products'**
  String get addMoreProducts;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @attachACustomerToThisHeldSale.
  ///
  /// In en, this message translates to:
  /// **'Attach a customer to this held sale?'**
  String get attachACustomerToThisHeldSale;

  /// No description provided for @chooseCustomer.
  ///
  /// In en, this message translates to:
  /// **'Choose customer'**
  String get chooseCustomer;

  /// No description provided for @costNotRecordedProfitMayBeOverstated.
  ///
  /// In en, this message translates to:
  /// **'Cost not recorded; profit may be overstated.'**
  String get costNotRecordedProfitMayBeOverstated;

  /// No description provided for @couldnTCompleteTheSaleCheckStockAndTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t complete the sale. Check stock and product cost, then try again.'**
  String get couldnTCompleteTheSaleCheckStockAndTryAgain;

  /// No description provided for @firstTenderRemainingIsPaidByTheSecondTender.
  ///
  /// In en, this message translates to:
  /// **'First tender · remaining is paid by the second tender'**
  String get firstTenderRemainingIsPaidByTheSecondTender;

  /// No description provided for @holdSale.
  ///
  /// In en, this message translates to:
  /// **'Hold sale'**
  String get holdSale;

  /// No description provided for @incomingPayment.
  ///
  /// In en, this message translates to:
  /// **'Incoming payment'**
  String get incomingPayment;

  /// No description provided for @isThisANewProductAddCostPrice.
  ///
  /// In en, this message translates to:
  /// **'Is this a new product? Add cost price'**
  String get isThisANewProductAddCostPrice;

  /// No description provided for @keepHeldSale.
  ///
  /// In en, this message translates to:
  /// **'Keep held sale'**
  String get keepHeldSale;

  /// No description provided for @mPesaPaidToTill.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa paid to till'**
  String get mPesaPaidToTill;

  /// No description provided for @noCustomer.
  ///
  /// In en, this message translates to:
  /// **'No customer'**
  String get noCustomer;

  /// No description provided for @noHeldSales.
  ///
  /// In en, this message translates to:
  /// **'No held sales'**
  String get noHeldSales;

  /// No description provided for @noReason.
  ///
  /// In en, this message translates to:
  /// **'No reason'**
  String get noReason;

  /// No description provided for @noneNew.
  ///
  /// In en, this message translates to:
  /// **'None / new'**
  String get noneNew;

  /// No description provided for @orderDiscount.
  ///
  /// In en, this message translates to:
  /// **'Order discount'**
  String get orderDiscount;

  /// No description provided for @paymentCouldNotBeStartedCheckYourConnectionAndTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Payment could not be started. Check your connection and try again.'**
  String get paymentCouldNotBeStartedCheckYourConnectionAndTryAgain;

  /// No description provided for @paymentSucceededLocalRecordingFailedContactSupportBeforeReconcilingReports.
  ///
  /// In en, this message translates to:
  /// **'Payment succeeded. Local recording failed — contact support before reconciling reports.'**
  String
      get paymentSucceededLocalRecordingFailedContactSupportBeforeReconcilingReports;

  /// No description provided for @pricesChanged.
  ///
  /// In en, this message translates to:
  /// **'Prices changed'**
  String get pricesChanged;

  /// No description provided for @printReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print receipt'**
  String get printReceipt;

  /// No description provided for @quickSale.
  ///
  /// In en, this message translates to:
  /// **'Quick sale'**
  String get quickSale;

  /// No description provided for @quickSaleRecorded.
  ///
  /// In en, this message translates to:
  /// **'Quick sale recorded.'**
  String get quickSaleRecorded;

  /// No description provided for @quickSaleCreditCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer on account'**
  String get quickSaleCreditCustomer;

  /// No description provided for @quickSaleCreditCustomerHint.
  ///
  /// In en, this message translates to:
  /// **'Select customer'**
  String get quickSaleCreditCustomerHint;

  /// No description provided for @quickSaleLinkPool.
  ///
  /// In en, this message translates to:
  /// **'Link to cost group / bale (optional)'**
  String get quickSaleLinkPool;

  /// No description provided for @quickSalePaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get quickSalePaymentMethod;

  /// No description provided for @quickSalePaymentCredit.
  ///
  /// In en, this message translates to:
  /// **'credit (tab)'**
  String get quickSalePaymentCredit;

  /// No description provided for @quickSaleProduct.
  ///
  /// In en, this message translates to:
  /// **'Product (optional)'**
  String get quickSaleProduct;

  /// No description provided for @quickSaleProductName.
  ///
  /// In en, this message translates to:
  /// **'Product name (optional)'**
  String get quickSaleProductName;

  /// No description provided for @quickSaleUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit (optional)'**
  String get quickSaleUnit;

  /// No description provided for @quickSaleAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount (KES)'**
  String get quickSaleAmount;

  /// No description provided for @quickSaleReference.
  ///
  /// In en, this message translates to:
  /// **'Reference (optional)'**
  String get quickSaleReference;

  /// No description provided for @quickSaleSelectCustomer.
  ///
  /// In en, this message translates to:
  /// **'Select customer'**
  String get quickSaleSelectCustomer;

  /// No description provided for @bulkPurchase.
  ///
  /// In en, this message translates to:
  /// **'Record bulk purchase'**
  String get bulkPurchase;

  /// No description provided for @bulkPurchaseBale.
  ///
  /// In en, this message translates to:
  /// **'Bale'**
  String get bulkPurchaseBale;

  /// No description provided for @bulkPurchaseLot.
  ///
  /// In en, this message translates to:
  /// **'Lot'**
  String get bulkPurchaseLot;

  /// No description provided for @bulkPurchaseRollingStock.
  ///
  /// In en, this message translates to:
  /// **'Rolling stock'**
  String get bulkPurchaseRollingStock;

  /// No description provided for @bulkPurchaseName.
  ///
  /// In en, this message translates to:
  /// **'Bale / bulk name'**
  String get bulkPurchaseName;

  /// No description provided for @bulkPurchaseTotalCost.
  ///
  /// In en, this message translates to:
  /// **'Total cost (KES)'**
  String get bulkPurchaseTotalCost;

  /// No description provided for @bulkPurchasePaidFrom.
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get bulkPurchasePaidFrom;

  /// No description provided for @bulkPurchaseTillCash.
  ///
  /// In en, this message translates to:
  /// **'Till cash'**
  String get bulkPurchaseTillCash;

  /// No description provided for @bulkPurchaseOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get bulkPurchaseOther;

  /// No description provided for @bulkPurchaseCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get bulkPurchaseCredit;

  /// No description provided for @bulkPurchaseNote.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get bulkPurchaseNote;

  /// No description provided for @reorderLevel.
  ///
  /// In en, this message translates to:
  /// **'Reorder level'**
  String get reorderLevel;

  /// No description provided for @reorderLevelHelper.
  ///
  /// In en, this message translates to:
  /// **'Alert when stock drops to this level'**
  String get reorderLevelHelper;

  /// No description provided for @creditOverLimit.
  ///
  /// In en, this message translates to:
  /// **'Credit limit exceeded'**
  String get creditOverLimit;

  /// No description provided for @creditTab.
  ///
  /// In en, this message translates to:
  /// **'Credit (tab)'**
  String get creditTab;

  /// No description provided for @recordSaleAmount.
  ///
  /// In en, this message translates to:
  /// **'Record sale amount'**
  String get recordSaleAmount;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @sell.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get sell;

  /// No description provided for @sellShot.
  ///
  /// In en, this message translates to:
  /// **'Sell shot'**
  String get sellShot;

  /// No description provided for @sharePdf.
  ///
  /// In en, this message translates to:
  /// **'Share PDF'**
  String get sharePdf;

  /// No description provided for @shareReceipt.
  ///
  /// In en, this message translates to:
  /// **'Share receipt'**
  String get shareReceipt;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @splitPayment.
  ///
  /// In en, this message translates to:
  /// **'Split payment'**
  String get splitPayment;

  /// No description provided for @tendersMustEqualTheTotal.
  ///
  /// In en, this message translates to:
  /// **'Tenders must equal the total.'**
  String get tendersMustEqualTheTotal;

  /// No description provided for @useCurrentPrices.
  ///
  /// In en, this message translates to:
  /// **'Use current prices'**
  String get useCurrentPrices;

  /// No description provided for @heldSales.
  ///
  /// In en, this message translates to:
  /// **'Held sales'**
  String get heldSales;

  /// No description provided for @company.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get company;

  /// No description provided for @inProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get inProgress;

  /// No description provided for @individual.
  ///
  /// In en, this message translates to:
  /// **'Individual'**
  String get individual;

  /// No description provided for @needsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get needsReview;

  /// No description provided for @nonVatLite.
  ///
  /// In en, this message translates to:
  /// **'Non-VAT Lite'**
  String get nonVatLite;

  /// No description provided for @notStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get notStarted;

  /// No description provided for @oscu.
  ///
  /// In en, this message translates to:
  /// **'OSCU'**
  String get oscu;

  /// No description provided for @onboarded.
  ///
  /// In en, this message translates to:
  /// **'Onboarded'**
  String get onboarded;

  /// No description provided for @onlineEclient.
  ///
  /// In en, this message translates to:
  /// **'Online / eClient'**
  String get onlineEclient;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @partnership.
  ///
  /// In en, this message translates to:
  /// **'Partnership'**
  String get partnership;

  /// No description provided for @registeredObligations.
  ///
  /// In en, this message translates to:
  /// **'Registered obligations'**
  String get registeredObligations;

  /// No description provided for @saveMapping.
  ///
  /// In en, this message translates to:
  /// **'Save mapping'**
  String get saveMapping;

  /// No description provided for @soleProprietor.
  ///
  /// In en, this message translates to:
  /// **'Sole proprietor'**
  String get soleProprietor;

  /// No description provided for @taxEntityAndOutletMapping.
  ///
  /// In en, this message translates to:
  /// **'Tax entity and outlet mapping'**
  String get taxEntityAndOutletMapping;

  /// No description provided for @vscu.
  ///
  /// In en, this message translates to:
  /// **'VSCU'**
  String get vscu;

  /// No description provided for @addPack.
  ///
  /// In en, this message translates to:
  /// **'Add pack'**
  String get addPack;

  /// No description provided for @addPackOrCarton.
  ///
  /// In en, this message translates to:
  /// **'Add pack or carton'**
  String get addPackOrCarton;

  /// No description provided for @assignABarcodeBeforePrintingItsLabel.
  ///
  /// In en, this message translates to:
  /// **'Assign a barcode before printing its label.'**
  String get assignABarcodeBeforePrintingItsLabel;

  /// No description provided for @assignInternalBarcode.
  ///
  /// In en, this message translates to:
  /// **'Assign internal barcode'**
  String get assignInternalBarcode;

  /// No description provided for @createRepack.
  ///
  /// In en, this message translates to:
  /// **'Create & repack'**
  String get createRepack;

  /// No description provided for @each.
  ///
  /// In en, this message translates to:
  /// **'Each'**
  String get each;

  /// No description provided for @kilogram.
  ///
  /// In en, this message translates to:
  /// **'Kilogram'**
  String get kilogram;

  /// No description provided for @litre.
  ///
  /// In en, this message translates to:
  /// **'Litre'**
  String get litre;

  /// No description provided for @looseGoods.
  ///
  /// In en, this message translates to:
  /// **'Loose goods'**
  String get looseGoods;

  /// No description provided for @noPacksYetAddACaseCartonOrBundleBarcode.
  ///
  /// In en, this message translates to:
  /// **'No packs yet. Add a case, carton or bundle barcode.'**
  String get noPacksYetAddACaseCartonOrBundleBarcode;

  /// No description provided for @packsAndCartons.
  ///
  /// In en, this message translates to:
  /// **'Packs and cartons'**
  String get packsAndCartons;

  /// No description provided for @print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get print;

  /// No description provided for @printBarcodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Print barcode label'**
  String get printBarcodeLabel;

  /// No description provided for @printBarcodeLabels.
  ///
  /// In en, this message translates to:
  /// **'Print barcode labels'**
  String get printBarcodeLabels;

  /// No description provided for @recordWaste.
  ///
  /// In en, this message translates to:
  /// **'Record waste'**
  String get recordWaste;

  /// No description provided for @recordWasteSpillage.
  ///
  /// In en, this message translates to:
  /// **'Record waste/spillage'**
  String get recordWasteSpillage;

  /// No description provided for @reorder.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get reorder;

  /// No description provided for @repack.
  ///
  /// In en, this message translates to:
  /// **'Repack'**
  String get repack;

  /// No description provided for @repackCouldNotBeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Repack could not be recorded.'**
  String get repackCouldNotBeRecorded;

  /// No description provided for @repackRecorded.
  ///
  /// In en, this message translates to:
  /// **'Repack recorded.'**
  String get repackRecorded;

  /// No description provided for @repackToNewProduct.
  ///
  /// In en, this message translates to:
  /// **'Repack to new product'**
  String get repackToNewProduct;

  /// No description provided for @stocktake.
  ///
  /// In en, this message translates to:
  /// **'Stocktake'**
  String get stocktake;

  /// No description provided for @tankRegister.
  ///
  /// In en, this message translates to:
  /// **'Tank register'**
  String get tankRegister;

  /// No description provided for @trackExpiryDates.
  ///
  /// In en, this message translates to:
  /// **'Track expiry dates'**
  String get trackExpiryDates;

  /// No description provided for @wasteCannotBeGreaterThanCurrentStock.
  ///
  /// In en, this message translates to:
  /// **'Waste cannot be greater than current stock.'**
  String get wasteCannotBeGreaterThanCurrentStock;

  /// No description provided for @wasteCouldNotBeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Waste could not be recorded.'**
  String get wasteCouldNotBeRecorded;

  /// No description provided for @bankTransfer.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer'**
  String get bankTransfer;

  /// No description provided for @cancelLayBy.
  ///
  /// In en, this message translates to:
  /// **'Cancel lay-by'**
  String get cancelLayBy;

  /// No description provided for @cancelLayBy2.
  ///
  /// In en, this message translates to:
  /// **'Cancel lay-by?'**
  String get cancelLayBy2;

  /// No description provided for @cash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @mPesa.
  ///
  /// In en, this message translates to:
  /// **'M-Pesa'**
  String get mPesa;

  /// No description provided for @payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get payment;

  /// No description provided for @paymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get paymentMethod;

  /// No description provided for @paymentReferenceOptional.
  ///
  /// In en, this message translates to:
  /// **'Payment reference (optional)'**
  String get paymentReferenceOptional;

  /// No description provided for @createCostGroup.
  ///
  /// In en, this message translates to:
  /// **'Create cost group'**
  String get createCostGroup;

  /// No description provided for @addCost.
  ///
  /// In en, this message translates to:
  /// **'Add cost'**
  String get addCost;

  /// No description provided for @adjustStock.
  ///
  /// In en, this message translates to:
  /// **'Adjust stock'**
  String get adjustStock;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @receiveStock.
  ///
  /// In en, this message translates to:
  /// **'Receive stock'**
  String get receiveStock;

  /// No description provided for @viewSales.
  ///
  /// In en, this message translates to:
  /// **'View sales'**
  String get viewSales;

  /// No description provided for @linkASupplierBeforeCreatingAnOrder.
  ///
  /// In en, this message translates to:
  /// **'Link a supplier before creating an order.'**
  String get linkASupplierBeforeCreatingAnOrder;

  /// No description provided for @noProductsAreBelowTheirReorderLevel.
  ///
  /// In en, this message translates to:
  /// **'No products are below their reorder level.'**
  String get noProductsAreBelowTheirReorderLevel;

  /// No description provided for @receive.
  ///
  /// In en, this message translates to:
  /// **'Receive'**
  String get receive;

  /// No description provided for @receiveAllRemaining.
  ///
  /// In en, this message translates to:
  /// **'Receive all remaining'**
  String get receiveAllRemaining;

  /// No description provided for @reorderSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Reorder suggestions'**
  String get reorderSuggestions;

  /// No description provided for @saveShare.
  ///
  /// In en, this message translates to:
  /// **'Save & share'**
  String get saveShare;

  /// No description provided for @saveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get saveDraft;

  /// No description provided for @allProducts.
  ///
  /// In en, this message translates to:
  /// **'All products'**
  String get allProducts;

  /// No description provided for @copyCupToProduct.
  ///
  /// In en, this message translates to:
  /// **'Copy cup to product'**
  String get copyCupToProduct;

  /// No description provided for @copyToAnotherProduct.
  ///
  /// In en, this message translates to:
  /// **'Copy to another product'**
  String get copyToAnotherProduct;

  /// No description provided for @tankDetail.
  ///
  /// In en, this message translates to:
  /// **'Tank detail'**
  String get tankDetail;

  /// No description provided for @noTanksYet.
  ///
  /// In en, this message translates to:
  /// **'No tanks yet'**
  String get noTanksYet;

  /// No description provided for @revoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get revoke;

  /// No description provided for @sharedReceipts.
  ///
  /// In en, this message translates to:
  /// **'Shared receipts'**
  String get sharedReceipts;

  /// No description provided for @acceptSale.
  ///
  /// In en, this message translates to:
  /// **'Accept sale'**
  String get acceptSale;

  /// No description provided for @kraCouldNotBeReachedTheReceiptsRemainQueuedForTheNextConnection.
  ///
  /// In en, this message translates to:
  /// **'KRA could not be reached. The receipts remain queued for the next connection.'**
  String get kraCouldNotBeReachedTheReceiptsRemainQueuedForTheNextConnection;

  /// No description provided for @lastLocalBackup.
  ///
  /// In en, this message translates to:
  /// **'Last local backup'**
  String get lastLocalBackup;

  /// No description provided for @leaveOpen.
  ///
  /// In en, this message translates to:
  /// **'Leave open'**
  String get leaveOpen;

  /// No description provided for @localStorageAccess.
  ///
  /// In en, this message translates to:
  /// **'Local storage access'**
  String get localStorageAccess;

  /// No description provided for @onlyAManagerCanViewSyncCenter.
  ///
  /// In en, this message translates to:
  /// **'Only a manager can view Sync Center.'**
  String get onlyAManagerCanViewSyncCenter;

  /// No description provided for @rejectedReceiptsToRetry.
  ///
  /// In en, this message translates to:
  /// **'Rejected receipts to retry'**
  String get rejectedReceiptsToRetry;

  /// No description provided for @resolveStockConflict.
  ///
  /// In en, this message translates to:
  /// **'Resolve stock conflict'**
  String get resolveStockConflict;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @retryQueuedReceipts.
  ///
  /// In en, this message translates to:
  /// **'Retry queued receipts'**
  String get retryQueuedReceipts;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @syncCenter.
  ///
  /// In en, this message translates to:
  /// **'Sync Center'**
  String get syncCenter;

  /// No description provided for @theseOfflineSalesCouldNotReserveStockAfterAnotherTillSoldTheLastUnitsTheyRemainQueuedAndAreNotSilentlyDiscarded.
  ///
  /// In en, this message translates to:
  /// **'These offline sales could not reserve stock after another till sold the last units. They remain queued and are not silently discarded.'**
  String
      get theseOfflineSalesCouldNotReserveStockAfterAnotherTillSoldTheLastUnitsTheyRemainQueuedAndAreNotSilentlyDiscarded;

  /// No description provided for @unclaimedMPesa.
  ///
  /// In en, this message translates to:
  /// **'Unclaimed M-Pesa'**
  String get unclaimedMPesa;

  /// No description provided for @unverifiedPayments.
  ///
  /// In en, this message translates to:
  /// **'Unverified payments'**
  String get unverifiedPayments;

  /// No description provided for @voidSale.
  ///
  /// In en, this message translates to:
  /// **'Void sale'**
  String get voidSale;

  /// No description provided for @settingsSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get settingsSwitch;

  /// No description provided for @openCostGroupCouldNotCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create cost group: {error}'**
  String openCostGroupCouldNotCreate(Object error);

  /// No description provided for @inventoryCouldNotSavePack.
  ///
  /// In en, this message translates to:
  /// **'Could not save pack: {error}'**
  String inventoryCouldNotSavePack(Object error);

  /// No description provided for @syncCenterCouldNotResolveConflict.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve conflict: {error}'**
  String syncCenterCouldNotResolveConflict(Object error);

  /// No description provided for @setupIntroAddShopLabel.
  ///
  /// In en, this message translates to:
  /// **'ADD SHOP'**
  String get setupIntroAddShopLabel;

  /// No description provided for @setupIntroSetUpLabel.
  ///
  /// In en, this message translates to:
  /// **'SET UP'**
  String get setupIntroSetUpLabel;

  /// No description provided for @setupIntroAddShopTitle.
  ///
  /// In en, this message translates to:
  /// **'Add another shop'**
  String get setupIntroAddShopTitle;

  /// No description provided for @setupIntroSetUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your shop'**
  String get setupIntroSetUpTitle;

  /// No description provided for @setupIntroAddShopBody.
  ///
  /// In en, this message translates to:
  /// **'This shop gets its own admin PIN, so a PIN that opens one shop on this phone does not open another. Give the new shop its name and you will go straight into it.'**
  String get setupIntroAddShopBody;

  /// No description provided for @setupIntroSetUpBody.
  ///
  /// In en, this message translates to:
  /// **'Create the shop admin account. The admin can create managers and cashiers, manage stock, and connect optional services.'**
  String get setupIntroSetUpBody;

  /// No description provided for @productOnboardingPage1Label.
  ///
  /// In en, this message translates to:
  /// **'What is SimpleSales?'**
  String get productOnboardingPage1Label;

  /// No description provided for @productOnboardingPage1Title.
  ///
  /// In en, this message translates to:
  /// **'The till your shop already knows'**
  String get productOnboardingPage1Title;

  /// No description provided for @productOnboardingPage1Body.
  ///
  /// In en, this message translates to:
  /// **'SimpleSales is a point of sale built for Kenyan shops — record sales, track stock, and take payments on the counter or off it. Works on your phone, no extra hardware.'**
  String get productOnboardingPage1Body;

  /// No description provided for @productOnboardingPage2Label.
  ///
  /// In en, this message translates to:
  /// **'Choose your shop profile'**
  String get productOnboardingPage2Label;

  /// No description provided for @productOnboardingPage2Title.
  ///
  /// In en, this message translates to:
  /// **'Four profiles, one app'**
  String get productOnboardingPage2Title;

  /// No description provided for @productOnboardingPage2Body.
  ///
  /// In en, this message translates to:
  /// **'Pick the profile that matches your shop. Each one changes the words you see and the actions that matter most — but every profile uses the same simple POS.'**
  String get productOnboardingPage2Body;

  /// No description provided for @productOnboardingPage3Label.
  ///
  /// In en, this message translates to:
  /// **'Local first, always'**
  String get productOnboardingPage3Label;

  /// No description provided for @productOnboardingPage3Title.
  ///
  /// In en, this message translates to:
  /// **'Your shop, on your phone'**
  String get productOnboardingPage3Title;

  /// No description provided for @productOnboardingPage3Body.
  ///
  /// In en, this message translates to:
  /// **'Sales, stock and customer records live on this device. They sync when you are back online — nothing stops working when the network drops. M-Pesa and online reports need a connection; everything else does not.'**
  String get productOnboardingPage3Body;

  /// No description provided for @productOnboardingHeader.
  ///
  /// In en, this message translates to:
  /// **'SimpleSales product tour'**
  String get productOnboardingHeader;

  /// No description provided for @productOnboardingPageProgress.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get productOnboardingPageProgress;

  /// No description provided for @actionCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get actionCreateAccount;

  /// No description provided for @productOnboardingDukaTitle.
  ///
  /// In en, this message translates to:
  /// **'Duka'**
  String get productOnboardingDukaTitle;

  /// No description provided for @productOnboardingDukaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'General shop · products, stock, POS'**
  String get productOnboardingDukaSubtitle;

  /// No description provided for @productOnboardingDrinksTitle.
  ///
  /// In en, this message translates to:
  /// **'Drinks'**
  String get productOnboardingDrinksTitle;

  /// No description provided for @productOnboardingDrinksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Bar and drinks · tanks, pours, stock'**
  String get productOnboardingDrinksSubtitle;

  /// No description provided for @productOnboardingFashionTitle.
  ///
  /// In en, this message translates to:
  /// **'Fashion'**
  String get productOnboardingFashionTitle;

  /// No description provided for @productOnboardingFashionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fashion boutique · styles, sizes, colours'**
  String get productOnboardingFashionSubtitle;

  /// No description provided for @productOnboardingOpenTitle.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get productOnboardingOpenTitle;

  /// No description provided for @productOnboardingOpenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open commerce · inventory, sales, payments'**
  String get productOnboardingOpenSubtitle;

  /// No description provided for @actionSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get actionSignIn;

  /// No description provided for @dashboardNewSale.
  ///
  /// In en, this message translates to:
  /// **'New sale'**
  String get dashboardNewSale;

  /// No description provided for @dashboardGrossProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross profit'**
  String get dashboardGrossProfit;

  /// No description provided for @dashboardExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get dashboardExpenses;

  /// No description provided for @dashboardCreditOwed.
  ///
  /// In en, this message translates to:
  /// **'Credit owed'**
  String get dashboardCreditOwed;

  /// No description provided for @dashboardLowStockVariants.
  ///
  /// In en, this message translates to:
  /// **'Low-stock variants'**
  String get dashboardLowStockVariants;

  /// No description provided for @dashboardLaybyBalance.
  ///
  /// In en, this message translates to:
  /// **'Layby balance'**
  String get dashboardLaybyBalance;

  /// No description provided for @dashboardHeldCarts.
  ///
  /// In en, this message translates to:
  /// **'Held carts'**
  String get dashboardHeldCarts;

  /// No description provided for @dashboardParkedSales.
  ///
  /// In en, this message translates to:
  /// **'Parked sales'**
  String get dashboardParkedSales;

  /// No description provided for @dashboardMeasuredVolume.
  ///
  /// In en, this message translates to:
  /// **'Measured volume'**
  String get dashboardMeasuredVolume;

  /// No description provided for @dashboardWasteValue.
  ///
  /// In en, this message translates to:
  /// **'Waste value'**
  String get dashboardWasteValue;

  /// No description provided for @dashboardNetCashMovement.
  ///
  /// In en, this message translates to:
  /// **'Net cash movement'**
  String get dashboardNetCashMovement;

  /// No description provided for @dashboardRevenueToDate.
  ///
  /// In en, this message translates to:
  /// **'Revenue to date'**
  String get dashboardRevenueToDate;

  /// No description provided for @dashboardPaymentsReceived.
  ///
  /// In en, this message translates to:
  /// **'Payments received'**
  String get dashboardPaymentsReceived;

  /// No description provided for @dashboardStockStatus.
  ///
  /// In en, this message translates to:
  /// **'Stock status'**
  String get dashboardStockStatus;

  /// No description provided for @dashboardLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get dashboardLowStock;

  /// No description provided for @dashboardTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get dashboardTransactions;

  /// No description provided for @settingsStaffSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not sync to the server. The staff member was not saved.'**
  String get settingsStaffSyncFailed;

  /// No description provided for @productItemKind.
  ///
  /// In en, this message translates to:
  /// **'Item type'**
  String get productItemKind;

  /// No description provided for @productKindGood.
  ///
  /// In en, this message translates to:
  /// **'Physical good'**
  String get productKindGood;

  /// No description provided for @productKindService.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get productKindService;

  /// No description provided for @productKindFee.
  ///
  /// In en, this message translates to:
  /// **'Fee'**
  String get productKindFee;

  /// No description provided for @productKindUnknown.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get productKindUnknown;

  /// No description provided for @productKindNoStock.
  ///
  /// In en, this message translates to:
  /// **'Services and fees do not change stock.'**
  String get productKindNoStock;

  /// No description provided for @productMerchantSku.
  ///
  /// In en, this message translates to:
  /// **'Shop SKU (private)'**
  String get productMerchantSku;

  /// No description provided for @productBrandLabel.
  ///
  /// In en, this message translates to:
  /// **'Brand label (shop only)'**
  String get productBrandLabel;

  /// No description provided for @productGpcCode.
  ///
  /// In en, this message translates to:
  /// **'GS1 GPC code (optional)'**
  String get productGpcCode;

  /// No description provided for @productGpcVersion.
  ///
  /// In en, this message translates to:
  /// **'GPC version'**
  String get productGpcVersion;

  /// No description provided for @productGpcMappingStatus.
  ///
  /// In en, this message translates to:
  /// **'Taxonomy mapping status'**
  String get productGpcMappingStatus;

  /// No description provided for @productMappingMapped.
  ///
  /// In en, this message translates to:
  /// **'Mapped'**
  String get productMappingMapped;

  /// No description provided for @productMappingUnmapped.
  ///
  /// In en, this message translates to:
  /// **'Unmapped'**
  String get productMappingUnmapped;

  /// No description provided for @productMappingUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get productMappingUnknown;

  /// No description provided for @productMappingNotApplicable.
  ///
  /// In en, this message translates to:
  /// **'Not applicable'**
  String get productMappingNotApplicable;

  /// No description provided for @productMappingRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get productMappingRejected;

  /// No description provided for @productGpcVersionRequired.
  ///
  /// In en, this message translates to:
  /// **'Add the GPC version for this code.'**
  String get productGpcVersionRequired;

  /// No description provided for @productGpcCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a GPC code or change the mapping status.'**
  String get productGpcCodeRequired;

  /// No description provided for @productExternalUnitCode.
  ///
  /// In en, this message translates to:
  /// **'UNECE unit code (optional)'**
  String get productExternalUnitCode;

  /// No description provided for @productUnitVersion.
  ///
  /// In en, this message translates to:
  /// **'UNECE Rec.20 version'**
  String get productUnitVersion;

  /// No description provided for @productUnitMappingStatus.
  ///
  /// In en, this message translates to:
  /// **'Unit mapping status'**
  String get productUnitMappingStatus;

  /// No description provided for @productPackQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity per pack (optional)'**
  String get productPackQuantity;

  /// No description provided for @productPackUnitCode.
  ///
  /// In en, this message translates to:
  /// **'Pack unit code'**
  String get productPackUnitCode;

  /// No description provided for @productUnitCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Add an UNECE unit code or change the mapping status.'**
  String get productUnitCodeRequired;

  /// No description provided for @productPackMappingInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive pack quantity and its unit code.'**
  String get productPackMappingInvalid;

  /// No description provided for @productMappingReviewAction.
  ///
  /// In en, this message translates to:
  /// **'Review mappings'**
  String get productMappingReviewAction;

  /// No description provided for @productMappingReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Product mapping review'**
  String get productMappingReviewTitle;

  /// No description provided for @productMappingReviewHelp.
  ///
  /// In en, this message translates to:
  /// **'Unmapped products remain available for sales. Review the external product and unit codes when you have them.'**
  String get productMappingReviewHelp;

  /// No description provided for @productMappingReviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'All product mappings are reviewed.'**
  String get productMappingReviewEmpty;

  /// No description provided for @productMappingReviewLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load products for review. Try again.'**
  String get productMappingReviewLoadFailed;

  /// No description provided for @accountRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your shop'**
  String get accountRecoveryTitle;

  /// No description provided for @accountRecoveryDescription.
  ///
  /// In en, this message translates to:
  /// **'Sign in with the owner email and PIN. This device creates its local encryption key automatically. A backup passphrase is only needed to restore a portable backup you created. Leave it blank to connect the shop and download supported cloud-synced data. The full local sales history, device-only records, and anything not synced require a portable backup.'**
  String get accountRecoveryDescription;

  /// No description provided for @accountRecoveryEmail.
  ///
  /// In en, this message translates to:
  /// **'Owner email'**
  String get accountRecoveryEmail;

  /// No description provided for @accountRecoveryPin.
  ///
  /// In en, this message translates to:
  /// **'Owner PIN'**
  String get accountRecoveryPin;

  /// No description provided for @accountRecoveryForgotPin.
  ///
  /// In en, this message translates to:
  /// **'Forgot your owner PIN?'**
  String get accountRecoveryForgotPin;

  /// No description provided for @accountRecoveryPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Portable backup passphrase (optional)'**
  String get accountRecoveryPassphrase;

  /// No description provided for @accountRecoveryPassphraseHelp.
  ///
  /// In en, this message translates to:
  /// **'Only used to decrypt a portable backup locally; it is never sent to the server. Leave blank if you did not create one.'**
  String get accountRecoveryPassphraseHelp;

  /// No description provided for @accountRecoveryAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in to shop'**
  String get accountRecoveryAction;

  /// No description provided for @accountRecoveryWorking.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get accountRecoveryWorking;

  /// No description provided for @accountRecoveryInvalidPin.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit owner PIN.'**
  String get accountRecoveryInvalidPin;

  /// No description provided for @accountRecoveryInvalidPassphrase.
  ///
  /// In en, this message translates to:
  /// **'A backup passphrase must be at least 8 characters.'**
  String get accountRecoveryInvalidPassphrase;

  /// No description provided for @accountRecoverySignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not sign in. Check the owner email and PIN.'**
  String get accountRecoverySignInFailed;

  /// No description provided for @accountRecoveryNoOwnedShop.
  ///
  /// In en, this message translates to:
  /// **'No owner shop is linked to this account.'**
  String get accountRecoveryNoOwnedShop;

  /// No description provided for @accountRecoveryAlreadyOnDevice.
  ///
  /// In en, this message translates to:
  /// **'This shop is already registered on this device. Use its local sign-in instead.'**
  String get accountRecoveryAlreadyOnDevice;

  /// No description provided for @accountRecoveryNoBackup.
  ///
  /// In en, this message translates to:
  /// **'No portable cloud backup was found. This shop was not restored; a device-bound backup cannot be opened on a replacement phone.'**
  String get accountRecoveryNoBackup;

  /// No description provided for @accountRecoveryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect or restore the shop. Check your connection and try again; if restoring a backup, check its passphrase.'**
  String get accountRecoveryFailed;

  /// No description provided for @accountRecoveryEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter the owner email first.'**
  String get accountRecoveryEnterEmail;

  /// No description provided for @accountRecoveryChooseShop.
  ///
  /// In en, this message translates to:
  /// **'Choose the shop to connect'**
  String get accountRecoveryChooseShop;

  /// No description provided for @accountRecoveryCleanupFailed.
  ///
  /// In en, this message translates to:
  /// **'Recovery failed and this device could not return to its previous shop. Restart the app before trying again.'**
  String get accountRecoveryCleanupFailed;

  /// No description provided for @planDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan details'**
  String get planDetailsTitle;

  /// No description provided for @planDetailsDashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'My plan'**
  String get planDetailsDashboardTitle;

  /// No description provided for @planDetailsStatusAccessActive.
  ///
  /// In en, this message translates to:
  /// **'Access Active'**
  String get planDetailsStatusAccessActive;

  /// No description provided for @planDetailsUntilDate.
  ///
  /// In en, this message translates to:
  /// **'Until {date}'**
  String planDetailsUntilDate(String date);

  /// No description provided for @planDetailsCurrentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get planDetailsCurrentPlan;

  /// No description provided for @planDetailsAccessTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Access type'**
  String get planDetailsAccessTypeLabel;

  /// No description provided for @planDetailsVoucherAccessType.
  ///
  /// In en, this message translates to:
  /// **'Voucher'**
  String get planDetailsVoucherAccessType;

  /// No description provided for @planDetailsExpiryDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get planDetailsExpiryDateLabel;

  /// No description provided for @planDetailsPaymentDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment details'**
  String get planDetailsPaymentDetailsTitle;

  /// No description provided for @planDetailsNoExpiryDate.
  ///
  /// In en, this message translates to:
  /// **'No expiry date'**
  String get planDetailsNoExpiryDate;

  /// No description provided for @planDetailsIncludedTitle.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get planDetailsIncludedTitle;

  /// No description provided for @planDetailsFullAccess.
  ///
  /// In en, this message translates to:
  /// **'Full access'**
  String get planDetailsFullAccess;

  /// No description provided for @planDetailsNeedAnotherVoucher.
  ///
  /// In en, this message translates to:
  /// **'Need to use another voucher?'**
  String get planDetailsNeedAnotherVoucher;

  /// No description provided for @planDetailsClaimVoucher.
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get planDetailsClaimVoucher;

  /// No description provided for @planDetailsStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get planDetailsStatusLabel;

  /// No description provided for @planDetailsPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Plan price'**
  String get planDetailsPriceLabel;

  /// No description provided for @planDetailsBillingPeriodLabel.
  ///
  /// In en, this message translates to:
  /// **'Billing period'**
  String get planDetailsBillingPeriodLabel;

  /// No description provided for @planDetailsPeriodEndLabel.
  ///
  /// In en, this message translates to:
  /// **'Paid through'**
  String get planDetailsPeriodEndLabel;

  /// No description provided for @planDetailsNoPeriodEnd.
  ///
  /// In en, this message translates to:
  /// **'No end date recorded'**
  String get planDetailsNoPeriodEnd;

  /// No description provided for @planDetailsManageVoucher.
  ///
  /// In en, this message translates to:
  /// **'Manage vouchers'**
  String get planDetailsManageVoucher;

  /// No description provided for @planDetailsBillingPeriod.
  ///
  /// In en, this message translates to:
  /// **'Billing period: {period}'**
  String planDetailsBillingPeriod(String period);

  /// No description provided for @planDetailsStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get planDetailsStatusActive;

  /// No description provided for @planDetailsStatusGrace.
  ///
  /// In en, this message translates to:
  /// **'Grace period'**
  String get planDetailsStatusGrace;

  /// No description provided for @planDetailsStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get planDetailsStatusExpired;

  /// No description provided for @planDetailsStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Payment required'**
  String get planDetailsStatusPending;

  /// No description provided for @paywallVoucherRedemptionFailed.
  ///
  /// In en, this message translates to:
  /// **'Voucher could not be redeemed. Check the code and try again.'**
  String get paywallVoucherRedemptionFailed;

  /// No description provided for @paywallVoucherClaimFailed.
  ///
  /// In en, this message translates to:
  /// **'The issued voucher could not be claimed. Refresh and try again.'**
  String get paywallVoucherClaimFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'sw'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'sw':
      return AppLocalizationsSw();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
