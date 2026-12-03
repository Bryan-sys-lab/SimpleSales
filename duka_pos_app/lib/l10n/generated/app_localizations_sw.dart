// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Swahili (`sw`).
class AppLocalizationsSw extends AppLocalizations {
  AppLocalizationsSw([String locale = 'sw']) : super(locale);

  @override
  String get appName => 'SimpleSales';

  @override
  String get actionCancel => 'Ghairi';

  @override
  String get actionUndo => 'Tendua';

  @override
  String get actionSave => 'Hifadhi';

  @override
  String get actionRefresh => 'Onyesha upya';

  @override
  String get actionConfirm => 'Futa';

  @override
  String get actionRetry => 'Jaribu tena';

  @override
  String get actionPressBackAgainToExit => 'Bonyeza nyuma tena ili kutoka';

  @override
  String get errorDuplicateName =>
      'Jina hilo tayari limetumika. Jaribu jingine.';

  @override
  String get errorMissingField => 'Jaza kila sehemu inayohitajika.';

  @override
  String get errorWriteFailed =>
      'Haikuweza kuhifadhiwa. Jaribu tena; ikiendelea, wasiliana na usaidizi.';

  @override
  String get errorOffline =>
      'Hakuna muunganisho wa intaneti. Angalia mtandao kisha ujaribu tena.';

  @override
  String get errorTimedOut =>
      'Muunganisho umechelewa. Jaribu tena mawimbi yanapokuwa bora.';

  @override
  String get errorSessionExpired => 'Kipindi kimeisha. Ingia tena.';

  @override
  String get errorNotPermitted =>
      'Jukumu lako haliruhusu hilo. Muulize mmiliki akupatie ruhusa.';

  @override
  String get errorPaymentFailed =>
      'Malipo yameshindikana. Huenda mteja alighairi au fedha hazikutosha.';

  @override
  String get errorInsufficientStock =>
      'Bidhaa hazitoshi kukamilisha mauzo haya.';

  @override
  String get errorUnknown =>
      'Kuna hitilafu. Jaribu tena; ikiendelea, wasiliana na usaidizi.';

  @override
  String get validationProductNameRequired => 'Product name is required';

  @override
  String get validationProductNameTooShort =>
      'Product name must be at least 2 characters';

  @override
  String validationFieldRequired(Object field) {
    return '$field is required';
  }

  @override
  String validationFieldNotANumber(Object field) {
    return '$field must be a valid number';
  }

  @override
  String validationFieldNotNegative(Object field) {
    return '$field cannot be negative';
  }

  @override
  String validationProductNameTooLong(Object max) {
    return 'Product name must be $max characters or fewer';
  }

  @override
  String validationProductCategoryTooLong(Object max) {
    return 'Category must be $max characters or fewer';
  }

  @override
  String get validationProductCostPrice =>
      'Cost price must be a valid amount of 0 or more';

  @override
  String get validationProductSellPrice =>
      'Selling price must be a valid amount of 0 or more';

  @override
  String get validationProductStock => 'Stock quantity must be 0 or more';

  @override
  String get validationProductReorderLevel => 'Reorder level must be 0 or more';

  @override
  String validationProductSize(Object max, Object min) {
    return 'Size must be between $min and $max ml (a 50-litre keg is 50000)';
  }

  @override
  String get validationProductHalfPrice =>
      'Half price must be a valid amount of 0 or more';

  @override
  String get validationProductQuarterPrice =>
      'Quarter price must be a valid amount of 0 or more';

  @override
  String get validationStockRequired => 'Stock quantity is required';

  @override
  String get validationStockNotWhole => 'Stock must be a whole number';

  @override
  String get validationStockNotNegative => 'Stock cannot be negative';

  @override
  String get validationPinRequired => 'PIN is required';

  @override
  String get validationPinNotSixDigits => 'PIN must be exactly 6 digits';

  @override
  String get validationPinMustBeFourOrSixDigits => 'PIN must be 4 or 6 digits';

  @override
  String get validationPinConfirmRequired => 'Enter the PIN again';

  @override
  String get validationPinMismatch => 'PINs do not match';

  @override
  String get ownerSetupNameLabel => 'Your name (shop admin)';

  @override
  String get ownerSetupEmailLabel => 'Owner email';

  @override
  String get ownerSetupPinLabel => 'Set a 6-digit PIN';

  @override
  String get ownerSetupPinConfirmLabel => 'Confirm PIN';

  @override
  String get ownerSetupMissingDetails =>
      'Enter your name, email, and shop name';

  @override
  String get ownerSetupInvalidEmail => 'Enter a valid email address';

  @override
  String get shopProfileLabel => 'Business profile';

  @override
  String get shopProfileHelp =>
      'Choose this shop\'s profile once. You can change it later.';

  @override
  String get validationEmailRequired => 'Email is required';

  @override
  String get validationEmailInvalid => 'Enter a valid email address';

  @override
  String get validationPasswordRequired => 'Password is required';

  @override
  String get validationPasswordTooShort =>
      'Password must be at least 6 characters';

  @override
  String get validationPhoneRequired => 'Phone number is required';

  @override
  String get validationPhoneInvalid =>
      'Enter a valid phone number (9 to 12 digits)';

  @override
  String get validationChannelIdRequired => 'Channel ID is required';

  @override
  String get validationChannelIdNotANumber => 'Channel ID must be a number';

  @override
  String get validationLowPriceTitle => 'Warning: low price';

  @override
  String get validationLowPriceMessage =>
      'Sell price is below cost price. This sale will result in a loss. Continue anyway?';

  @override
  String get validationLowPriceConfirm => 'Sell below cost';

  @override
  String get validationDuplicateNameTitle => 'Duplicate product name';

  @override
  String get validationDuplicateNameMessage =>
      'A product with this name already exists. Create anyway?';

  @override
  String get validationDuplicateNameConfirm => 'Create it anyway';

  @override
  String get actionContinue => 'Endelea';

  @override
  String get poweredBy => 'A product of';

  @override
  String get actionDone => 'Imekamilika';

  @override
  String get shiftScreenTitle => 'Shift & reconciliation';

  @override
  String get shiftLoadFailedTitle => 'Could not load this till\'s shifts';

  @override
  String get shiftLoadFailedDetail =>
      'Nothing has been recorded against this screen. Try again.';

  @override
  String get shiftBannerRefresh => 'Refresh';

  @override
  String get shiftNoShiftSection => 'Your shift';

  @override
  String get shiftNoShiftTitle => 'No shift open';

  @override
  String get shiftNoShiftMessage =>
      'Open a shift to count the cash you start and end the day with. Without one there is nothing to reconcile against.';

  @override
  String get shiftNoShiftAction => 'Open shift';

  @override
  String get shiftNoShiftNoRoster =>
      'Sign in as someone on the staff roster to open a shift.';

  @override
  String get shiftOpenSection => 'Open shift';

  @override
  String get shiftOpenChip => 'Open';

  @override
  String shiftStartedAt(Object when) {
    return 'Started $when';
  }

  @override
  String get shiftExpectedLabel => 'Expected in the drawer';

  @override
  String get shiftOpeningFloat => 'Opening float';

  @override
  String get shiftCountAction => 'Count the till';

  @override
  String get shiftSellAction => 'New sale';

  @override
  String get shiftCloseAction => 'Close and reconcile';

  @override
  String shiftOpenCardSpoken(
      Object expected, Object name, Object variance, Object when) {
    return 'Shift open for $name, started $when. Expected in the drawer $expected. The drawer is $variance.';
  }

  @override
  String shiftRosterDialogTitle(Object name) {
    return 'Add $name to the staff list?';
  }

  @override
  String shiftRosterDialogMessage(Object name) {
    return '$name signs in as the shop owner, and the owner is not on the staff roster. A shift is recorded against a staff entry so sales can be counted against it, so $name needs a roster entry of their own. No PIN is set, so this cannot be signed in to on its own.';
  }

  @override
  String get shiftRosterDialogConfirm => 'Add me to the roster';

  @override
  String get shiftRosterDialogDecline => 'Not now';

  @override
  String shiftCountedSnack(Object amount) {
    return 'Counted $amount in the drawer.';
  }

  @override
  String get shiftClosedBalanced =>
      'Shift closed. The drawer balanced exactly.';

  @override
  String shiftClosedShort(Object amount) {
    return 'Shift closed. $amount short of the expected figure.';
  }

  @override
  String shiftClosedOver(Object amount) {
    return 'Shift closed. $amount over the expected figure.';
  }

  @override
  String get varianceBalanced => 'Balanced';

  @override
  String get varianceBalancedSpoken => 'balanced exactly, no difference';

  @override
  String get varianceShort => 'Short';

  @override
  String varianceShortSpoken(Object amount) {
    return '$amount short of the expected figure';
  }

  @override
  String get varianceOver => 'Over';

  @override
  String varianceOverSpoken(Object amount) {
    return '$amount over the expected figure';
  }

  @override
  String get varianceNotCounted => 'Not counted';

  @override
  String get varianceNotCountedSpoken => 'the drawer has not been counted yet';

  @override
  String get varianceDifferenceLabel => 'Difference';

  @override
  String get varianceShortByLabel => 'Short by';

  @override
  String get varianceOverByLabel => 'Over by';

  @override
  String varianceStripSpoken(Object variance) {
    return 'Difference between counted and expected: $variance';
  }

  @override
  String get shiftFloatAmountLabel => 'Amount (KSh)';

  @override
  String get shiftFloatInvalid => 'Enter a number, 0 or more.';

  @override
  String get shiftCountTitle => 'Count the till';

  @override
  String get shiftCountSubtitle =>
      'How many of each note and coin is in the drawer.';

  @override
  String get shiftCountPileLabel => 'How many';

  @override
  String get shiftCountTotalLabel => 'Counted so far';

  @override
  String shiftCountTotalSpoken(Object amount) {
    return 'Counted so far $amount';
  }

  @override
  String get shiftCountSaveFailed => 'Couldn\'t save the count. Try again.';

  @override
  String get shiftCloseTitle => 'Close shift';

  @override
  String get shiftCloseCashRungUp => 'Cash rung up this shift';

  @override
  String get shiftCloseCountedLabel => 'Counted in the drawer';

  @override
  String get shiftCloseCountedHelp =>
      'Pre-filled from your count. Correct it if it changed.';

  @override
  String get shiftCloseNextFloatLabel => 'Float for the next shift';

  @override
  String get shiftCloseNextFloatHelp => 'What stays in the drawer';

  @override
  String get shiftCloseKeepCounting => 'Keep counting';

  @override
  String get shiftCloseCommit => 'Close and reconcile';

  @override
  String get expensePayOutAction => 'Pay out';

  @override
  String get expensePayOutTitle => 'Pay out from till';

  @override
  String get expensePayOutSubtitle => 'Record money taken from the drawer.';

  @override
  String get expenseAmountLabel => 'Amount (KSh)';

  @override
  String get expenseCategoryLabel => 'Category';

  @override
  String get expenseNoteLabel => 'Note (optional)';

  @override
  String get expenseSaveAction => 'Record payout';

  @override
  String get expenseHistoryAction => 'Expense history';

  @override
  String get expenseHistoryTitle => 'Expenses';

  @override
  String get expenseHistoryEmpty => 'No payouts recorded yet.';

  @override
  String get expenseManagerOnly =>
      'Only the owner or manager can view expenses.';

  @override
  String get expenseHistoryTotal => 'Total paid out';

  @override
  String get tillMovementAction => 'Cash in/drop';

  @override
  String get tillMovementTitle => 'Cash in or drop';

  @override
  String get tillMovementSubtitle =>
      'Record cash entering or leaving this drawer.';

  @override
  String get tillMovementTypeLabel => 'Movement';

  @override
  String get tillCashInAction => 'Cash in';

  @override
  String get tillCashDropAction => 'Cash drop';

  @override
  String get tillMovementSaveAction => 'Record movement';

  @override
  String get shiftCloseCommitting => 'Closing';

  @override
  String get shiftCloseCountedMissing =>
      'Enter what is actually in the drawer.';

  @override
  String get shiftCloseFailed => 'Couldn\'t close the shift. Try again.';

  @override
  String shiftHistoryShiftCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shifts',
      one: '1 shift',
    );
    return '$_temp0';
  }

  @override
  String shiftHistoryOpener(Object amount) {
    return 'Opened with $amount';
  }

  @override
  String get shiftHistoryHiddenOne => 'and 1 earlier shift not shown';

  @override
  String shiftHistoryHiddenMany(Object count) {
    return 'and $count earlier shifts not shown';
  }

  @override
  String get shiftHistoryUnknownCashier => 'Unknown cashier';

  @override
  String shiftReconciliationsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count counts',
      one: '1 count',
    );
    return '$_temp0';
  }

  @override
  String get shiftReconciliationsAllBalanced =>
      'Every count on record balanced';

  @override
  String get shiftReconciliationsDidNotBalance => 'Did not balance';

  @override
  String get shiftReconciliationsAllBalancedChip => 'All balanced';

  @override
  String shiftReconciliationsOutOfCount(Object bad, Object total) {
    return '$bad of $total';
  }

  @override
  String get shiftReconciliationsNoneYet =>
      'No drawer has been counted and reconciled yet.';

  @override
  String shiftReconciliationsCountedOf(Object counted, Object expected) {
    return 'Counted $counted of $expected expected';
  }

  @override
  String get shiftCountSave => 'Save count';

  @override
  String get shiftCountSaving => 'Saving the count';

  @override
  String get navDashboard => 'Dashibodi';

  @override
  String get navDashboardShort => 'Nyumbani';

  @override
  String get navSell => 'Uza';

  @override
  String get navSellShort => 'Kauzo';

  @override
  String get navInventory => 'Hesabu ya bidhaa';

  @override
  String get navInventoryShort => 'Bidhaa';

  @override
  String get navAnalytics => 'Uchambuzi';

  @override
  String get navAnalyticsShort => 'Ripoti';

  @override
  String get navSettings => 'Mipangilio';

  @override
  String get navSettingsShort => 'Duka';

  @override
  String get navMore => 'Zaidi';

  @override
  String get navMoreShort => 'Zaidi';

  @override
  String get navSupport => 'Usaidizi';

  @override
  String get navSupportShort => 'Msaada';

  @override
  String get navOpenBusiness => 'Biashara';

  @override
  String get navOpenBusinessShort => 'Biz';

  @override
  String get shellRoleOwner => 'Mmiliki';

  @override
  String get shellAccountMenuLabel => 'Akaunti na kutoka';

  @override
  String get shellCreditMenuLabel => 'Wateja wa mkopo';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsEmpty => 'Nothing needs your attention right now.';

  @override
  String get notificationsLoadFailed =>
      'Notifications are unavailable right now.';

  @override
  String get businessToolsMarketplace => 'Business tools marketplace';

  @override
  String get marketplaceTitle => 'Zana za biashara';

  @override
  String get marketplaceIntro => 'Lifanya duka lako liwe na nguvu zaidi';

  @override
  String get marketplaceDescription =>
      'Unganisha zana salama za akili, ripoti, watu, fedha na wateja. Data ya POS yako inabaki yako.';

  @override
  String get marketplaceComingSoon => 'Inakuja hivi karibuni';

  @override
  String get marketplaceStamp => 'INAKUJA HIVI KARIBUNI';

  @override
  String get actionClose => 'Funga';

  @override
  String get shellSignOutTooltip => 'Toka';

  @override
  String shellSignedInAs(Object role, Object title) {
    return '$title, signed in as $role';
  }

  @override
  String get notFoundTitle => 'Page not found';

  @override
  String get notFoundHeading => 'That link does not go anywhere';

  @override
  String get notFoundBody => 'It may be from an older version of the app.';

  @override
  String notFoundPathLabel(Object path) {
    return 'Requested path: $path';
  }

  @override
  String get notFoundAction => 'Back to the till';

  @override
  String get databaseErrorTitle => 'This app could not open its data';

  @override
  String get databaseErrorBody =>
      'Nothing has been changed or deleted, but the app cannot read your inventory or sales right now.';

  @override
  String get databaseErrorAdvice =>
      'Do not clear app data or uninstall; that can erase the only copy of your shop records. Try again, then copy diagnostics and contact support before restoring a backup.';

  @override
  String get databaseErrorRetryAction => 'Try again';

  @override
  String get databaseErrorShareAction => 'Copy diagnostics';

  @override
  String get databaseErrorSharedMessage =>
      'Diagnostics copied. Send them to support.';

  @override
  String get configurationErrorTitle => 'This build is not configured';

  @override
  String get configurationErrorBody =>
      'The app cannot reach your shop\'s server, so it cannot issue KRA receipts, take M-Pesa payments or sync.';

  @override
  String get configurationNoticeBody =>
      'This build has no server address, so KRA receipts, M-Pesa payments and syncing will not work. Selling, stock and reports work as usual, on this phone.';

  @override
  String get configurationErrorAdvice =>
      'This is a problem with how the app was built, not with your data. Your sales, stock and settings are safe on this phone.';

  @override
  String configurationErrorDetail(Object detail) {
    return 'Technical detail: $detail';
  }

  @override
  String get configurationErrorShareAction => 'Copy the details';

  @override
  String get configurationErrorSharedMessage =>
      'Details copied. Send them to whoever builds your app releases.';

  @override
  String get databaseErrorRetryFailed =>
      'Still cannot open the data. Free some storage, then try again.';

  @override
  String get sellBrowseProductsAction => 'Browse products';

  @override
  String get sellCompleteTitle => 'Sale recorded';

  @override
  String get sellCompleteFactPaid => 'Paid';

  @override
  String get sellCompleteFactChange => 'Change';

  @override
  String get sellCompleteFactTotal => 'Total';

  @override
  String get sellCompletePaidCash => 'Paid in cash';

  @override
  String get sellCompletePaidMpesa => 'Paid by M-Pesa';

  @override
  String get sellCompletePaidCard => 'Paid by card';

  @override
  String get sellCompletePaidBank => 'Paid by bank transfer';

  @override
  String get sellCompletePaidMobileMoney => 'Paid by mobile money';

  @override
  String get sellCompletePaidOtherGeneric => 'Paid';

  @override
  String sellCompletePaidOther(Object amount, Object method) {
    return '$method - $amount';
  }

  @override
  String get sellCompleteNext => 'Next sale';

  @override
  String get sellCompleteReceiptPending => 'The receipt is still printing.';

  @override
  String get sellCartEmptyHint => 'Tap products to add';

  @override
  String get sellCartEmptyMessage =>
      'Tap a product to add it, or scan its barcode. Nothing is charged until you press Charge.';

  @override
  String get sellCartEmptyTitle => 'The cart is empty';

  @override
  String get sellCartTitle => 'Cart';

  @override
  String sellTileStockCount(Object quantity) {
    return '$quantity in stock';
  }

  @override
  String get sellTileNoVariants => 'No variants yet';

  @override
  String sellTileFromPrice(Object price) {
    return 'From $price';
  }

  @override
  String sellTileSpokenProduct(Object name, Object price, Object stock) {
    return '$name, $price, $stock';
  }

  @override
  String sellTileSpokenVariants(
      Object name, Object price, Object stock, Object variants) {
    return '$name, from $price, $variants, $stock';
  }

  @override
  String get sellTileHintAddsToCart => 'Adds it to the cart';

  @override
  String get sellTileHintChoosesVariant => 'Opens the variants';

  @override
  String sellTileCartCount(Object count) {
    return '$count in the cart';
  }

  @override
  String get sellCatalogueEmptyMessage =>
      'Add products in Inventory and they can be sold here straight away.';

  @override
  String get sellCatalogueEmptyTitle => 'No products yet';

  @override
  String get sellCatalogueLoadFailedDetail =>
      'Selling needs the catalogue. Nothing has been charged.';

  @override
  String get sellCatalogueLoadFailedMessage =>
      'The product catalogue could not be read.';

  @override
  String sellCategorySpoken(Object category, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products',
      one: '1 product',
    );
    return '$category, $_temp0';
  }

  @override
  String sellChargingAmount(Object amount) {
    return 'Charging $amount…';
  }

  @override
  String get sellCheckAgainAction => 'Check again';

  @override
  String get sellCheckAgainLater => 'Later';

  @override
  String sellCheckingPayment(Object reference) {
    return 'Checking payment $reference…';
  }

  @override
  String sellCheckPhoneForStk(Object phone) {
    return 'Check phone $phone for STK push';
  }

  @override
  String get sellShowQrAction => 'Onyesha QR';

  @override
  String get sellScanWithMpesaApp => 'Changanua kwa programu ya M-Pesa kulipa';

  @override
  String sellChooseServingTitle(Object product) {
    return 'Choose serving · $product';
  }

  @override
  String get sellClearFilterAction => 'Clear the filter';

  @override
  String get sellClearSearchTooltip => 'Clear product search';

  @override
  String get sellCustomerNameOptionalLabel => 'Customer Name (optional)';

  @override
  String sellDecreaseItem(Object item) {
    return 'Decrease $item';
  }

  @override
  String sellDecreaseQuantityOf(Object item) {
    return 'Decrease quantity of $item';
  }

  @override
  String sellIncreaseItem(Object item) {
    return 'Increase $item';
  }

  @override
  String sellIncreaseQuantityOf(Object item) {
    return 'Increase quantity of $item';
  }

  @override
  String get sellMpesaPaymentSuccessful =>
      'M-Pesa payment successful. Sale recorded.';

  @override
  String get sellMpesaPaymentTitle => 'M-Pesa Payment';

  @override
  String get sellNoMatchFilter => 'Nothing matches this filter';

  @override
  String sellNoMatchInCategory(Object category, Object query) {
    return 'Nothing matches \"$query\" in $category';
  }

  @override
  String get sellNoMatchMessage =>
      'Try a shorter name, or clear the filter to see everything in the catalogue.';

  @override
  String sellNoMatchQuery(Object query) {
    return 'Nothing matches \"$query\"';
  }

  @override
  String sellNoVariantsYetTitle(Object product) {
    return '$product has no variants yet';
  }

  @override
  String sellNothingInCategoryYet(Object category) {
    return 'Nothing in $category yet';
  }

  @override
  String get sellOfflinePaymentAction => 'Offline payment';

  @override
  String get sellOfflinePaymentTitle => 'Record offline payment';

  @override
  String get sellOutOfStock => 'Out of stock';

  @override
  String get sellPayAction => 'Pay';

  @override
  String sellPayByMethod(Object method) {
    return 'Pay by $method';
  }

  @override
  String get sellPaymentMethodLabel => 'Payment method';

  @override
  String sellPaymentReceivedSaleRecorded(Object reference) {
    return 'Payment $reference was received. The sale is now recorded.';
  }

  @override
  String get sellPaymentUnconfirmedTitle => 'Payment still unconfirmed';

  @override
  String get sellPhoneNumberLabel => 'Phone Number';

  @override
  String get sellProcessingMpesaTitle => 'Processing M-Pesa Payment';

  @override
  String get sellReceiptDidNotPrint =>
      'The sale is recorded, but the receipt did not print.';

  @override
  String get sellRecordSaleAction => 'Record sale';

  @override
  String sellReferenceDeclined(Object reference) {
    return 'Reference $reference was declined. Safe to retry.';
  }

  @override
  String get sellReferenceLabel => 'Reference (optional)';

  @override
  String sellReferenceValue(Object reference) {
    return 'Reference: $reference';
  }

  @override
  String get sellReloadCatalogueAction => 'Reload the catalogue';

  @override
  String sellRemoveItem(Object item) {
    return 'Remove $item';
  }

  @override
  String sellRemoveLineFromCart(Object item) {
    return 'Remove $item from the cart';
  }

  @override
  String get sellSaleNotRecordedNothingCharged =>
      'Mauzo hayakurekodiwa. Hakuna malipo yaliyotumwa. Kagua bidhaa kisha ujaribu tena.';

  @override
  String get sellCostPoolUnavailable =>
      'Mauzo hayakurekodiwa. Kundi la gharama lililounganishwa halina gharama ya kutosha iliyobaki. Kagua salio lake kisha ujaribu tena.';

  @override
  String get sellCostPoolNeedsUnitCost =>
      'Weka gharama ya bidhaa kabla ya kuiuza kupitia kundi lake la gharama.';

  @override
  String sellItemNeedsCost(Object item) {
    return 'Weka gharama ya $item kabla ya kuiuza katika wasifu huu.';
  }

  @override
  String sellTileCostPoolBalance(Object amount) {
    return 'Salio la kundi la gharama: $amount';
  }

  @override
  String sellTileStockAndCostPool(Object amount, Object quantity) {
    return '$quantity kwenye hisa · kundi la gharama $amount';
  }

  @override
  String sellSaleTotalLabel(Object amount) {
    return 'Sale total: $amount';
  }

  @override
  String get sellScanBarcode => 'Scan barcode';

  @override
  String get sellScanCameraHint =>
      'Adds one scanned product to the cart as a full bottle';

  @override
  String get sellScanCameraLabel => 'Scan a barcode with the camera';

  @override
  String get sellScanCameraError =>
      'Could not open the camera scanner. Try scanning with the hardware scanner, or pick the product by name.';

  @override
  String get sellPhoneNumberHint => '0712345678';

  @override
  String get sellScanNoProductBarcode =>
      'No product carries that barcode. Add it in Inventory — on the product or on one of its variants — or pick the product by name.';

  @override
  String get sellSearchNameOrCategory => 'Name or category';

  @override
  String get sellSearchProducts => 'Search products';

  @override
  String get sellCategoryAll => 'Vinywaji zote';

  @override
  String get sellShotsSection => 'Cups';

  @override
  String sellVariantCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count variants',
      one: '1 variant',
    );
    return '$_temp0';
  }

  @override
  String sellCartItemCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get inventoryAddAnotherVariant => 'Add another variant';

  @override
  String get inventoryAddBarcode => 'Add a barcode';

  @override
  String get inventoryAddFirstVariant => 'Add its first variant';

  @override
  String get inventoryAddProduct => 'Add product';

  @override
  String get inventoryManualRestock => 'Restock manually';

  @override
  String get inventoryPackagedStock => 'Hisa za kipaketi';

  @override
  String get inventoryPackagedStockDetail => 'Bobilu, kannu na units';

  @override
  String get inventoryTankInventory => 'Hisa ya matenki';

  @override
  String get inventoryTankInventoryDetail => 'Sikio kubwa na mifereji';

  @override
  String get settingsCreditSection => 'Credit sales';

  @override
  String get settingsCreditOffSummary =>
      'Off — on-account sales are not offered.';

  @override
  String settingsCreditOnSummary(Object limit) {
    return 'On — default limit $limit.';
  }

  @override
  String get settingsCreditEnabledLabel => 'Allow sales on account';

  @override
  String get settingsCreditDefaultLimitLabel => 'Default credit limit (KSh)';

  @override
  String get settingsCreditLimitModeLabel => 'Over-limit sales';

  @override
  String get settingsCreditLimitBlock => 'Require manager approval';

  @override
  String get settingsCreditLimitWarn => 'Warn, then allow';

  @override
  String get settingsCreditCashiersLabel => 'Allow cashiers to sell on account';

  @override
  String get settingsCreditReminderLabel => 'Payment reminder message';

  @override
  String get settingsCreditReminderHelper =>
      'Leave blank to use the default reminder.';

  @override
  String get settingsCreditSaveAction => 'Save credit settings';

  @override
  String get settingsCreditInvalidLimit => 'Enter a limit of 0 or more.';

  @override
  String get settingsCreditSaved => 'Credit settings saved.';

  @override
  String get inventoryEmptyTitle => 'No products yet';

  @override
  String get inventoryEmptyBody =>
      'Add your first product to start tracking stock and sales.';

  @override
  String inventoryAddVariantsFirst(Object name) {
    return 'Add $name\'s variants first — its stock is their total.';
  }

  @override
  String get inventoryAdjustAction => 'Adjust stock';

  @override
  String get inventoryAdjustStockFailed => 'Couldn’t adjust stock. Try again.';

  @override
  String inventoryAdjustStockTitle(Object name) {
    return 'Adjust stock — $name';
  }

  @override
  String get inventoryBarcodeHint => '6001234567892';

  @override
  String get inventoryBarcodeOnOtherProduct =>
      'That barcode is already on another product.';

  @override
  String get inventoryBarcodesHelp =>
      'A code on the product adds the whole product. A code on a variant — entered in that variant\'s own form — adds that variant, at its price and from its stock. Each code can only ever resolve to one of them.';

  @override
  String get inventoryBarcodesSection => 'Barcodes';

  @override
  String inventoryChooseVariantTitle(Object name) {
    return 'Which variant? · $name';
  }

  @override
  String get inventoryDefaultCategory => 'General';

  @override
  String get inventoryDeleteAction => 'Delete';

  @override
  String inventoryDeleteMessage(Object name) {
    return 'Remove $name from inventory? Its past sales stay on record.';
  }

  @override
  String inventoryDeactivatedProduct(Object name) {
    return 'deactivated $name';
  }

  @override
  String get inventoryDeleteTitle => 'Delete product?';

  @override
  String get inventoryDeltaLabel => 'Change (+50 restock, -2 breakage)';

  @override
  String get inventoryEditAction => 'Edit';

  @override
  String get inventoryActionsTooltip => 'Product actions';

  @override
  String get inventoryEditProduct => 'Edit product';

  @override
  String get inventoryExciseStampField => 'Excise stamp batch (optional)';

  @override
  String get inventoryFieldCategory => 'Category';

  @override
  String get inventoryFieldCostPrice => 'Cost price';

  @override
  String get inventoryFieldHalfPrice => 'Half price';

  @override
  String get inventoryFieldHalfPriceOptional => 'Half price (optional)';

  @override
  String get inventoryFieldHalfPriceHelper =>
      'Only products with a half price are sold in halves. Leave it empty and the till will not offer a half.';

  @override
  String get inventoryFieldName => 'Name';

  @override
  String get inventoryFieldQuarterPrice => 'Quarter price';

  @override
  String get inventoryFieldQuarterPriceOptional => 'Quarter price (optional)';

  @override
  String get inventoryFieldQuarterPriceHelper =>
      'Only products with a quarter price are sold in quarters. Leave it empty and the till will not offer a quarter.';

  @override
  String get inventoryPhotoSection => 'Photograph';

  @override
  String get inventoryPhotoHelp =>
      'Shown on the till so a cashier can match the shelf. Not shown anywhere else in the app.';

  @override
  String get inventoryPhotoFromGallery => 'Choose from gallery';

  @override
  String get inventoryPhotoFromCamera => 'Take a photo';

  @override
  String get inventoryPhotoAdd => 'Add a photograph';

  @override
  String get inventoryPhotoRemovedNote =>
      'The photograph will be removed when you save.';

  @override
  String get inventoryPhotoChange => 'Change photograph';

  @override
  String get inventoryPhotoRemove => 'Remove photograph';

  @override
  String get inventoryPhotoAddFailed =>
      'The photograph could not be saved. Check the phone has storage space free, then try again.';

  @override
  String get inventoryPhotoRemoveFailed =>
      'The photograph could not be removed. Try again.';

  @override
  String get inventoryFieldReorderLevel => 'Reorder level';

  @override
  String get inventoryFieldSellPrice => 'Sell price';

  @override
  String get inventoryFieldSizeMl => 'Size (ml)';

  @override
  String get inventoryFieldSizeMlHelper =>
      'Bottle, keg or tank — 330, 500, 50000';

  @override
  String get productUnitPickerLabel => 'How this product is measured';

  @override
  String get productUnitEach => 'Counted';

  @override
  String get productUnitLitre => 'By the litre';

  @override
  String get productUnitMillilitre => 'By the millilitre';

  @override
  String get productUnitCup => 'By the cup';

  @override
  String get productSizeLabelLitre => 'How many ml one litre holds';

  @override
  String get productSizeLabelMillilitre => 'How many ml one unit holds';

  @override
  String get productSizeLabelCup => 'How many ml one cup holds';

  @override
  String get productUnitCupPourHint =>
      'Cups are poured from a bigger container: add that container, then configure its cups in Inventory.';

  @override
  String get inventoryFieldStock => 'Stock';

  @override
  String get inventoryFieldStockQty => 'Stock qty';

  @override
  String inventoryFieldStockQtyUnit(Object unit) {
    return 'Stock qty ($unit)';
  }

  @override
  String inventoryFieldReorderLevelUnit(Object unit) {
    return 'Reorder level ($unit)';
  }

  @override
  String get unitSuffixEach => 'items';

  @override
  String get unitSuffixLitre => 'L';

  @override
  String get unitSuffixMillilitre => 'ml';

  @override
  String get unitSuffixCup => 'cups';

  @override
  String get unitSuffixKilogram => 'kg';

  @override
  String get unitSuffixPack => 'pk';

  @override
  String get unitSuffixCarton => 'ctn';

  @override
  String get inventoryFieldTotalStock => 'Total stock (from variants)';

  @override
  String get inventoryGoBack => 'Go back';

  @override
  String get inventoryLowStockLimitTitle => 'Low stock limit';

  @override
  String inventoryLowStockLimitSubtitle(Object limit) {
    return 'Every product warns below $limit. Tap to change.';
  }

  @override
  String inventoryLowStockLimitAudit(num count, Object limit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products',
      one: '1 product',
      zero: 'No products',
    );
    return '$_temp0 low-stock limit set to $limit';
  }

  @override
  String inventoryLowStockLimitApplied(num count, Object limit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products now warn below $limit',
      one: '1 product now warns below $limit',
      zero: 'No products to set',
    );
    return '$_temp0';
  }

  @override
  String get importsTitle => 'Import problems';

  @override
  String get importsEmptyTitle => 'Nothing waiting on you';

  @override
  String get importsEmptyMessage =>
      'Every row from the last import was either written or answered. Import a spreadsheet to add stock in bulk.';

  @override
  String get importsLoadFailed =>
      'Couldn\'t read the import list. Try again; if it keeps happening, contact support.';

  @override
  String get importsCompleteAction => 'Fill in what\'s missing';

  @override
  String get importsCompleteTitle => 'Finish this row';

  @override
  String get importsPriceLabel => 'This price';

  @override
  String get importSaveFailed =>
      'That row could not be saved. Try again; if it keeps happening, contact support.';

  @override
  String inventoryLowPriceMessage(Object cost, Object name, Object price) {
    return '$name would sell at a loss (KSh $price vs cost KSh $cost). Save anyway?';
  }

  @override
  String get inventoryLowPriceTitle => 'Sell price is below cost';

  @override
  String get inventoryInStock => 'In stock';

  @override
  String get inventoryLowStock => 'low stock';

  @override
  String get inventoryOutOfStock => 'Out of stock';

  @override
  String get inventoryNewVariantName => 'New variant';

  @override
  String get inventoryNoBarcodesYet =>
      'No barcodes yet — this product is sold by name only.';

  @override
  String get inventoryNoVariantsYet => 'no variants yet';

  @override
  String get inventoryReasonLabel => 'Reason';

  @override
  String get inventoryRemoveAction => 'Remove';

  @override
  String get inventoryRemoveVariantBarcodeFreed =>
      'Its barcode is freed so another variant can use it. Sales already recorded keep the name they were sold under.';

  @override
  String get inventoryRemoveVariantStopsSelling =>
      'It stops being offered at the till. Sales already recorded keep the name they were sold under.';

  @override
  String inventoryRemoveVariantTitle(Object name) {
    return 'Remove $name?';
  }

  @override
  String get inventorySaveAction => 'Save';

  @override
  String get inventorySaveAnyway => 'Save anyway';

  @override
  String get inventorySaveBeforeBarcode =>
      'Save the product first, then add its barcode(s).';

  @override
  String get inventorySaveFailed =>
      'Couldn’t save — check the phone has storage space free, then try again.';

  @override
  String inventorySaveProductAndVariants(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Save product and $count variants',
      one: 'Save product and 1 variant',
      zero: 'Save product',
    );
    return '$_temp0';
  }

  @override
  String get inventoryServingsSpoken =>
      'Servings. Fixed-size servings of any drink in your inventory.';

  @override
  String get inventoryServingsTitle => 'Servings';

  @override
  String get inventorySizeSuggestionsSpoken => 'Sizes you have used before';

  @override
  String get inventorySoldAsVariants => 'Sold as variants';

  @override
  String get inventorySoldAsVariantsOffSubtitle =>
      'For Dark and Regular, or a big cup and a small cup, at different prices';

  @override
  String get inventorySoldAsVariantsOnSubtitle =>
      'The till offers Dark, Regular, Big cup… instead of the whole product';

  @override
  String get inventoryStockCannotGoBelowZero =>
      'Stock cannot go below zero. Check the current quantity and try again.';

  @override
  String get inventoryStockSavedLocally =>
      'Stock updated on this till. The online count will catch up on the next sync.';

  @override
  String get inventoryStockUpdateFailed =>
      'Stock update failed. Refresh the inventory and try again.';

  @override
  String get inventoryThisProduct => 'This product';

  @override
  String inventoryUnnamedVariant(Object position) {
    return 'Give every variant a name — one of them has none (position $position).';
  }

  @override
  String inventoryVariantStockNow(Object count, Object name) {
    return '$name is now $count in stock.';
  }

  @override
  String get inventoryVariantsSection => 'Variants';

  @override
  String get settingsAddShopOnDeviceAction => 'Add another shop on this device';

  @override
  String get settingsAddShopTitle => 'Add another shop';

  @override
  String get settingsAddStaffAction => 'Add staff';

  @override
  String get settingsAutoBackupSync => 'Automatic backup and online sync';

  @override
  String get settingsAutoBackupSyncDisclosure =>
      'Rekodi za duka, pamoja na Maelezo ya biashara, husawazishwa na akaunti ya uendeshaji ya duka. Hii haiwashi uchangiaji wa kibiashara.';

  @override
  String get settingsBackupSection => 'Backup';

  @override
  String get profileTitle => 'Your account';

  @override
  String get profileNoAccountYet => 'No account is set up yet.';

  @override
  String get profileEditAction => 'Edit';

  @override
  String get profileEditTitle => 'Edit your details';

  @override
  String get profileEditNameLabel => 'Your name';

  @override
  String get profileEditNameHelp => 'Shown on the till and on the receipts.';

  @override
  String get profileEditShopNameLabel => 'Shop name';

  @override
  String get profileEditEmailLabel => 'Email';

  @override
  String get profileEditEmailHelp =>
      'Where PIN-recovery and verification codes are sent.';

  @override
  String get profileEditEmailWarning =>
      'Changing the email moves where recovery codes are sent. A new address has to be verified before it can be used to recover the PIN, and until it is, keep the old one working.';

  @override
  String get profileEditSave => 'Save';

  @override
  String get profileEditSaved => 'Your details were saved.';

  @override
  String get profileEditFailed =>
      'Your details could not be saved. Nothing was changed.';

  @override
  String get profilePhotoLabel => 'Photograph';

  @override
  String get profilePhotoHelp =>
      'Shown next to your name. Pick one from the gallery or take a photo.';

  @override
  String get profilePhotoChange => 'Choose';

  @override
  String get profilePhotoSaved => 'Photograph saved.';

  @override
  String get profileEmailLabel => 'Email';

  @override
  String get profileVerifiedLabel => 'Verified';

  @override
  String get profileVerifiedYes => 'Verified';

  @override
  String get profileVerifiedNo => 'Not verified yet';

  @override
  String get profileSinceLabel => 'Selling since';

  @override
  String get profileShopLabel => 'Shop';

  @override
  String get profileBackToSettings => 'Back to settings';

  @override
  String get statusDeletionPending =>
      'Your online account could not be deleted yet. It will be deleted the next time this till can reach the server.';

  @override
  String get statusBackupOverdue =>
      'This phone has not been backed up for a while.';

  @override
  String get statusOffline =>
      'This till is offline. Sales are still being recorded.';

  @override
  String get statusConnecting => 'Inakagua muunganisho wa seva.';

  @override
  String get statusOnline => 'Mtandaoni - imeunganishwa kwenye seva.';

  @override
  String get importRepairedTitle => 'Row repaired';

  @override
  String get importRepairFailedTitle => 'The row was not repaired';

  @override
  String get profileEditSavedTitle => 'Details saved';

  @override
  String get profileEditFailedTitle => 'The details were not saved';

  @override
  String get inventoryProductSavedTitle => 'Product saved';

  @override
  String get inventoryProductUpdatedTitle => 'Product updated';

  @override
  String get inventoryStockSavedTitle => 'Stock updated';

  @override
  String get settingsBackupsErasedTitle => 'Backups erased';

  @override
  String get settingsBackupsEraseFailedTitle =>
      'Some backups could not be erased';

  @override
  String get settingsMpesaUpdateFailedTitle => 'The setting was not saved';

  @override
  String get settingsIdentityVerifiedTitle => 'Identity verified';

  @override
  String get settingsSyncDoneTitle => 'Sync finished';

  @override
  String get settingsSyncFailedTitle => 'Usawazishaji haujakamilika';

  @override
  String settingsStaffSavedTitle(Object role) {
    return '$role ameongezwa';
  }

  @override
  String get settingsStaffSaveFailedTitle => 'Haikuweza kuhifadhi mfanyakazi';

  @override
  String settingsStaffRemovedTitle(Object role) {
    return '$role ameondolewa';
  }

  @override
  String get settingsStaffRemoveFailedTitle => 'Haikuweza kuondoa mfanyakazi';

  @override
  String get settingsPinResetTitle => 'PIN reset';

  @override
  String get settingsBackupDoneTitle => 'Backup made';

  @override
  String get settingsBackupDone =>
      'The encrypted backup was made and is ready to share.';

  @override
  String get settingsBackupFailedTitle => 'The backup failed';

  @override
  String get settingsBackupFailed =>
      'The backup could not be made. The data on this phone is unchanged, and nothing was shared.';

  @override
  String get settingsExportDoneTitle => 'Export ready';

  @override
  String get settingsExportEncryptedDone =>
      'The encrypted backup file is ready to share.';

  @override
  String get settingsExportInventoryDone =>
      'The inventory workbook is ready to share.';

  @override
  String get settingsExportFailedTitle => 'The export failed';

  @override
  String get settingsExportFailed =>
      'The file could not be made. Nothing was shared.';

  @override
  String get settingsRestoreDoneTitle => 'Backup restored';

  @override
  String get settingsRestoreFailedTitle => 'The backup was not restored';

  @override
  String get settingsImportDoneTitle => 'Import complete';

  @override
  String get settingsImportFailedTitle => 'The import failed';

  @override
  String get settingsUpdateFailedTitle => 'The update was not installed';

  @override
  String get settingsAccountSection => 'Your account';

  @override
  String get settingsProfileRow => 'Your account';

  @override
  String get settingsUpdatesSection => 'App updates';

  @override
  String get settingsUpdatesCheck => 'Check for updates';

  @override
  String settingsUpdatesAvailable(Object version) {
    return 'Version $version is ready';
  }

  @override
  String settingsUpdatesFailed(Object reason) {
    return 'Could not check for updates: $reason';
  }

  @override
  String get settingsUpdatesReasonUnreachable =>
      'the server could not be reached';

  @override
  String get settingsUpdatesReasonMalformed =>
      'the server did not send a release';

  @override
  String settingsUpdatesCurrent(Object version) {
    return 'You are on the newest version ($version)';
  }

  @override
  String get settingsUpdatesUnknownVersion => 'unknown';

  @override
  String get settingsUpdatesInstall => 'Install now';

  @override
  String settingsUpdatesDownloading(Object percent) {
    return 'Downloading $percent%';
  }

  @override
  String get settingsUpdatesDownloadingUnknown => 'Downloading…';

  @override
  String get settingsUpdatesReady => 'Downloaded. Tap install to apply it.';

  @override
  String get settingsUpdatesNoNotes =>
      'No release notes were published for this version.';

  @override
  String get settingsUpdatesRefused =>
      'The phone refused this update. It can only be installed over the same signing key and a higher build number — ask the shop\'s developer.';

  @override
  String get settingsUpdatesPermissionNeeded =>
      'This phone needs permission to install apps. Settings has opened.';

  @override
  String get settingsUpdatesPermissionManual =>
      'This phone needs permission to install apps. Allow it in Settings, then tap install again.';

  @override
  String get settingsUpdatesRestart => 'Restart to update';

  @override
  String settingsUpdatesPromptBody(Object version) {
    return 'Version $version is ready. Your shop\'s data is kept — this updates the app in place instead of replacing it.';
  }

  @override
  String get settingsUpdatesAutoLabel => 'Auto-update when idle';

  @override
  String get settingsUpdatesAutoSubtitle =>
      'Downloads and installs updates while the till is quiet, so the shop never has to stop selling.';

  @override
  String get supportTitle => 'Support';

  @override
  String get supportTicketsSection => 'Support tickets';

  @override
  String get supportTicketsSubtitle =>
      'Tell us what is broken so we can fix it.';

  @override
  String get supportNoTickets => 'No support tickets yet. File one below.';

  @override
  String get supportFileTicketLabel => 'What is wrong?';

  @override
  String get supportTicketHint =>
      'Describe the problem — what you were doing, what happened, and what you expected instead.';

  @override
  String get supportFileTicketAction => 'File ticket';

  @override
  String get supportFeatureRequestsSection => 'Feature requests';

  @override
  String get supportFeatureRequestsSubtitle => 'Tell us what you need next.';

  @override
  String get supportNoRequests => 'No feature requests yet. File one below.';

  @override
  String get supportFileRequestLabel => 'What would you like?';

  @override
  String get supportRequestHint =>
      'Describe the feature — what it should do, and when you would use it.';

  @override
  String get supportFileRequestAction => 'File request';

  @override
  String get supportUploadDisclosure =>
      'Ukiwa umeunganishwa, kutuma tiketi au ombi jipya hutuma kichwa na maelezo yake kwa wasimamizi walioidhinishwa wa SimpleSales. Maingizo yaliyohifadhiwa kabla ya sasisho hili hubaki kwenye simu hii.';

  @override
  String get supportUploadPending =>
      'Maombi yako yamehifadhiwa kwenye simu hii na yanasubiri kuwasilishwa kwa wasimamizi.';

  @override
  String get supportUploadFailed =>
      'Maombi hayakutumwa. Yamehifadhiwa kwenye simu hii.';

  @override
  String get supportUploadRetry => 'Jaribu kutuma tena';

  @override
  String get supportUploadInProgress => 'Inatuma…';

  @override
  String get supportDescriptionLabel => 'Description';

  @override
  String get supportDescriptionHint => 'More detail helps us fix it faster.';

  @override
  String get settingsCashMethod => 'Cash';

  @override
  String get settingsPrinterRescan => 'Look again';

  @override
  String get settingsPrinterScanFailed =>
      'Could not read the Bluetooth devices. Check Bluetooth is on, then look again.';

  @override
  String get settingsNoPairedPrintersHint =>
      'Pair the printer in this phone\'s Bluetooth settings first, then look again.';

  @override
  String get settingsChoosePrinter => 'Choose printer';

  @override
  String get settingsConnectAction => 'Connect';

  @override
  String get settingsConnectFailed =>
      'Couldn’t connect. Check the identity login and internet connection.';

  @override
  String get settingsConnectMpesaTitle => 'Connect M-Pesa';

  @override
  String get settingsCreateShopFailed =>
      'Couldn’t create the shop. Check the phone has storage free, then try again.';

  @override
  String get settingsDecryptBackupFailed => 'Couldn’t decrypt the backup.';

  @override
  String get settingsEnterStaffName => 'Enter a staff name';

  @override
  String get settingsEraseBackupsConfirm => 'Erase local backups';

  @override
  String get settingsEraseBackupsMessage =>
      'This permanently removes this phone’s backup key and encrypted backup files. Copies already shared to another device or cloud storage are not erased.';

  @override
  String get settingsEraseBackupsTitle => 'Erase encrypted backups?';

  @override
  String get settingsEraseLocalBackupsAction => 'Erase local encrypted backups';

  @override
  String get settingsDeleteAccountAction => 'Delete account';

  @override
  String get accountDeleteLocalAccountsTitle =>
      'Delete the cashier logins on this phone?';

  @override
  String get accountDeleteLocalAccountsMessage =>
      'The cashiers’ sign-in details are removed from this phone, so nobody can sign in to this till afterwards. Their names on past sales stay, because those are the shop’s records.';

  @override
  String get accountDeleteLocalAccountsDelete => 'Delete them';

  @override
  String get accountDeleteLocalAccountsKeep => 'Keep them';

  @override
  String get accountDeleteLocalAccountsRemoved =>
      'The cashier logins on this phone were deleted. Nobody can sign in to this till.';

  @override
  String get accountDeleteLocalAccountsSealed =>
      'The cashier logins on this phone were sealed: they cannot be used, but the records of them were kept.';

  @override
  String settingsBackupsErasedCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backup files were erased.',
      one: 'One backup file was erased.',
      zero: 'No backup files were on this phone.',
    );
    return '$_temp0';
  }

  @override
  String get settingsBackupsEraseFailed =>
      'The backup files could not all be erased. The key is gone, so anything left cannot be read, but there may be a file left on the phone.';

  @override
  String get accountDeleteConfirmTitle => 'Delete this account for good?';

  @override
  String get accountDeleteConfirmMessage =>
      'Your online account and this shop’s record of it are deleted. Everything on this phone that names or contacts a person — your name, your email, your PIN, the cashiers, the till numbers — is overwritten with unreadable data, and the key that would read it back is destroyed. The takings and stock figures themselves are left alone, because those are your books.\n\nAny encrypted backup taken before today is also made unreadable. This cannot be undone.';

  @override
  String get accountDeleteConfirmAction => 'Delete and erase';

  @override
  String get accountDeleteDoneTitle => 'Account deleted';

  @override
  String get accountDeleteDoneRemote =>
      'The online account is deleted on the server as well as on this phone. Keep the receipt below.';

  @override
  String get accountDeleteDoneLocalOnly =>
      'This phone no longer holds any of your details. The server could not be reached, so ask it to finish the deletion when you are back online — the receipt below is what to quote.';

  @override
  String accountDeleteReceipt(Object at, Object id) {
    return 'Deletion reference: $id\nCompleted: $at';
  }

  @override
  String get accountDeleteCompactionPending =>
      'The data is unreadable, but the file was never fully rewritten. Open the app again with free storage to finish the job.';

  @override
  String get accountDeleteErasureFailed =>
      'The account was not deleted because the erasure could not finish. Nothing was changed.';

  @override
  String get settingsForgotPinAction => 'Forgot PIN?';

  @override
  String get staffForgotPinNotifyOwner => 'Forgot PIN? Notify owner';

  @override
  String get pinResetRowSubtitle => 'Email a code and set a new owner PIN';

  @override
  String get pinResetTitle => 'Set a new owner PIN';

  @override
  String pinResetIntro(Object email) {
    return 'We will email a 6-digit code to $email. It proves the phone belongs to you, which is the only way a forgotten PIN can be reset.';
  }

  @override
  String get pinResetSendCode => 'Email me a code';

  @override
  String get pinResetSending => 'Sending…';

  @override
  String get pinResetResend => 'Send another code';

  @override
  String get pinResetSaving => 'Saving…';

  @override
  String pinResetSentTo(Object email) {
    return 'Code sent to $email. Enter it here, then your new PIN. Check spam if you don’t see it.';
  }

  @override
  String get pinResetCodeLabel => 'Code from the email';

  @override
  String get pinResetNewPinLabel => 'New PIN';

  @override
  String get pinResetNewPinAgainLabel => 'New PIN again';

  @override
  String get pinResetPinsDiffer => 'The two PINs do not match.';

  @override
  String get pinResetPinShape => 'A PIN is exactly six digits.';

  @override
  String get pinResetCodeWrong =>
      'That code is not right. Check your email and try again.';

  @override
  String get pinResetOffline =>
      'No connection. A PIN reset needs the server to email you a code, so it cannot run offline.';

  @override
  String get pinResetTimeout => 'The server did not answer in time. Try again.';

  @override
  String get pinResetTooMany =>
      'Too many attempts. Wait a few minutes, then ask for a new code.';

  @override
  String get pinResetNoEmail =>
      'This shop has no email on record, so there is nowhere to send a code. Add and verify an email first.';

  @override
  String get pinResetStartOver => 'That code has expired. Ask for a new one.';

  @override
  String get pinResetServer =>
      'The server refused the reset. Try again shortly.';

  @override
  String get pinResetDone =>
      'Your owner PIN has been changed. Use the new one from now on.';

  @override
  String get settingsExportEncrypted => 'Export encrypted backup (.duka)';

  @override
  String get settingsExportInventory => 'Export inventory (.xlsx)';

  @override
  String get settingsIdentityLinkFailed =>
      'Could not link your online account. Check your connection and sign in with the same email you entered during setup.';

  @override
  String get settingsIdentityLinked =>
      'Online identity linked. M-Pesa and analytics are now available.';

  @override
  String get settingsIdentityVerified =>
      'Signed in. Auto-backups, analytics and auto-update are now on.';

  @override
  String get settingsIdentityNotLinkedMessage =>
      'Selling works fully offline. Verify your email to switch on auto-backups, analytics and auto-update.';

  @override
  String get settingsIdentityNotLinkedTitle =>
      'Verify your email to finish setup';

  @override
  String get settingsVerifyPinTitle => 'Enter your admin PIN';

  @override
  String settingsVerifyPinMessage(Object email) {
    return 'Confirm you are the shop admin with your 6-digit PIN. Your online account is created for $email, and we will send a 6-digit code to that address to prove it is yours.';
  }

  @override
  String get settingsVerifyPinWrong =>
      'That is not the admin PIN for this shop.';

  @override
  String get settingsVerifyPinLabel => '6-digit admin PIN';

  @override
  String get settingsVerifyPinInvalid => 'Enter the 6-digit admin PIN';

  @override
  String get settingsVerifyCodeTitle => 'Enter the code we emailed';

  @override
  String settingsVerifyCodeMessage(Object email, Object minutes) {
    return 'We sent a 6-digit code to $email. It expires in $minutes minutes.\n\nAfter you enter it, sign in with your email and the same 6-digit PIN you use on this till.';
  }

  @override
  String settingsVerifyPinLocked(Object seconds) {
    return 'Too many wrong PINs on this till. Try again in ${seconds}s.';
  }

  @override
  String get settingsVerifyCodeLabel => '6-digit code';

  @override
  String get settingsVerifyCodeInvalid => 'Enter the 6-digit code';

  @override
  String settingsVerifyCodeSent(Object email) {
    return 'Code sent to $email. Check spam if you don’t see it.';
  }

  @override
  String settingsVerifyCodeWrong(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'That code is not right. $count attempts left.',
      one: 'That code is not right. 1 attempt left.',
    );
    return '$_temp0';
  }

  @override
  String get settingsVerifyCodeExpired =>
      'That code has expired. Send a new one and try again.';

  @override
  String get settingsVerifyCodeBurnt =>
      'Too many wrong attempts. Send a new code and try again.';

  @override
  String get settingsVerifyResendAction => 'Send a new code';

  @override
  String get settingsVerifyTooManyCodes =>
      'Too many codes requested. Wait a few minutes before asking for another.';

  @override
  String get settingsVerifyNotConfigured =>
      'This server cannot verify emails yet. Try again later.';

  @override
  String get settingsVerifyEmailFailed =>
      'The email could not be sent. Check your connection and send a new code.';

  @override
  String get settingsVerifyIdentityUnavailable =>
      'Could not reach the account server. Try again when you have signal.';

  @override
  String get settingsVerifyShopMissing =>
      'This account has no shop yet. Finish shop setup first.';

  @override
  String get signupPaywallVoucherInvalid =>
      'That voucher is invalid, expired, already used, or belongs to another email. Check it and try again.';

  @override
  String get supportContactOpenFailed =>
      'WhatsApp haikufunguka. Tafadhali jaribu tena.';

  @override
  String get paywallWhatsAppMessage =>
      'Hello, I need help with my SimpleSales subscription.';

  @override
  String get paywallWhatsAppSales => 'Zungumza kuhusu mipango kupitia WhatsApp';

  @override
  String get paywallSalesMessage =>
      'Habari, ningependa kujadili mipango na bei za SimpleSales.';

  @override
  String get paywallCheckVoucher => 'Angalia kama vocha imetolewa';

  @override
  String get paywallClaimVoucher => 'Dai vocha iliyopo';

  @override
  String paywallVoucherReady(int duration) {
    return 'Vocha ya miezi $duration iliyotolewa na msimamizi iko tayari kudaiwa.';
  }

  @override
  String paywallAvailableDiscountVoucher(int percent, int duration) {
    return 'Punguzo la $percent% lililotolewa na msimamizi kwa mpango wa miezi $duration liko tayari kudaiwa.';
  }

  @override
  String paywallDiscountVoucherClaimed(int percent, int duration) {
    return 'Punguzo lako la $percent% limehifadhiwa kwa mpango wa miezi $duration. Kamilisha malipo ili kuwasha ufikiaji.';
  }

  @override
  String get paywallDiscountVoucherHelp =>
      'Vocha hii isiyo na tarehe ya mwisho hutumika mara moja kwa mpango unaolingana. Haitoi ufikiaji bila malipo.';

  @override
  String get paywallDuration => 'Muda wa usajili';

  @override
  String get paywallOneMonth => 'Mwezi 1';

  @override
  String get paywallThreeMonths => 'Miezi 3';

  @override
  String get paywallSixMonths => 'Miezi 6';

  @override
  String get paywallTwelveMonths => 'Miezi 12';

  @override
  String get paywallQuoteBase => 'Bei ya msingi';

  @override
  String paywallDiscount(int percent) {
    return 'Punguzo la msimamizi ($percent%)';
  }

  @override
  String get paywallAccessTitle => 'Fungua zaidi ukitumia SimpleSales';

  @override
  String get paywallAccessMessage => 'Pata ufikiaji mpana na vipengele zaidi.';

  @override
  String get paywallViewPlan => 'Angalia mpango';

  @override
  String get paywallApplyVoucher => 'Tumia';

  @override
  String get paywallEnterVoucherTitle => 'Weka msimbo wa vocha';

  @override
  String get paywallOr => 'au';

  @override
  String get paywallContinue => 'Endelea';

  @override
  String get paywallAmountDue => 'Kiasi cha kulipa';

  @override
  String get paywallAdminPriceTitle =>
      'Bei ya usajili iliyowekwa na msimamizi wako';

  @override
  String paywallAssignedPrice(Object currency, Object amount, Object interval) {
    return '$currency $amount / $interval';
  }

  @override
  String get paywallActivateTitle => 'Washa ufikiaji wa duka hili';

  @override
  String get paywallVoucherChooseText =>
      'Bei na kipindi cha malipo kilichowekwa kwa duka hili vimeonyeshwa hapo juu. Weka vocha iliyotolewa na msimamizi ili kuwezesha ufikiaji.';

  @override
  String get paywallVoucherClaimText =>
      'Dai vocha iliyotolewa sasa, au weka msimbo wake hapa chini. Muda wake huanza unapoidai.';

  @override
  String get paywallVoucherSectionTitle => 'Una vocha?';

  @override
  String get paywallVoucherManualHelp =>
      'Weka msimbo kutoka kwenye barua pepe ikiwa kitufe cha kudai hakionekani.';

  @override
  String get paywallVoucherPlaceholder => 'Weka msimbo wa vocha';

  @override
  String get paywallRedeemVoucher => 'Tumia vocha';

  @override
  String get paywallCheckingVoucher => 'Inakagua...';

  @override
  String get paywallAgreedPrice => 'Bei mliyokubaliana';

  @override
  String get paywallPayMpesa => 'Lipa kwa M-Pesa';

  @override
  String paywallPaymentPrompt(String currency, String amount, int duration) {
    return 'Ombi la malipo: $currency $amount kwa miezi $duration';
  }

  @override
  String get paywallPaymentMethodTitle => 'Njia ya malipo';

  @override
  String get paywallPaymentMethodMpesa => 'Ombi la M-Pesa';

  @override
  String get paywallPaymentDestinationTitle =>
      'Mahali pa PayHero pa kupokea malipo';

  @override
  String paywallPaymentTillDestination(String code) {
    return 'Till: $code';
  }

  @override
  String paywallPaymentPaybillDestination(String code) {
    return 'Paybill: $code';
  }

  @override
  String paywallPaymentBankDestination(String code, String account) {
    return 'Nambari ya benki: $code · Akaunti: $account';
  }

  @override
  String get paywallPaymentUnavailable =>
      'Msimamizi bado hajakamilisha mipangilio ya malipo. Tafadhali jaribu tena baadaye.';

  @override
  String get paywallPaymentPhone => 'Nambari ya simu ya M-Pesa';

  @override
  String get paywallPaymentPhoneInvalid =>
      'Weka nambari sahihi ya simu ili kupokea ombi la M-Pesa.';

  @override
  String paywallPaymentReference(String reference) {
    return 'Rejeleo la malipo: $reference';
  }

  @override
  String get paywallPaymentPending =>
      'Malipo bado yanasubiri. Kubali ombi la M-Pesa kisha uangalie tena.';

  @override
  String get paywallPaymentFailed =>
      'Malipo hayakukamilika. Unaweza kujaribu tena.';

  @override
  String get paywallPaymentReceived =>
      'Malipo yamepokelewa, lakini hali ya usajili haikuweza kusasishwa. Onyesha upya kisha ujaribu tena.';

  @override
  String paywallPaymentDuration(int months) {
    return 'Kila miezi $months';
  }

  @override
  String get paywallCheckingPayment => 'Inaangalia malipo…';

  @override
  String get paywallCheckPaymentStatus => 'Angalia hali ya malipo';

  @override
  String paywallVoucherPeriodMismatch(int months) {
    return 'Vocha yako ya punguzo ya miezi $months hailingani na kipindi cha malipo kilichowekwa na msimamizi; itabaki tayari kwa mpango unaolingana.';
  }

  @override
  String get billingIntervalMonthly => 'Kila mwezi';

  @override
  String get billingIntervalQuarterly => 'Kila robo mwaka (miezi 3)';

  @override
  String get billingIntervalSemiannual => 'Kila miezi 6';

  @override
  String get billingIntervalAnnual => 'Kila mwaka (miezi 12)';

  @override
  String get membershipTitle => 'Uanachama';

  @override
  String get membershipPlans => 'Mipango';

  @override
  String get membershipQuote => 'Bei yako';

  @override
  String get membershipVouchers => 'Vocha';

  @override
  String get membershipHelp => 'Msaada';

  @override
  String get membershipHeroTitle => 'Mpango wako, kwa njia yako.';

  @override
  String get membershipHeroDescription =>
      'Tuambie unachohitaji. Tutakuandalia uanachama unaokufaa.';

  @override
  String get membershipGetStarted => 'Anza';

  @override
  String get membershipAvailableFeatures => 'Vipengele vinavyopatikana';

  @override
  String get membershipAvailableFeaturesDescription =>
      'Angalia zana zinazopatikana kwenye uanachama wako.';

  @override
  String get membershipMemberRewards => 'Zawadi za wanachama';

  @override
  String get membershipMemberRewardsDescription =>
      'Angalia ofa na vocha unazoweza kutumia.';

  @override
  String get membershipStepLabel => 'JENGA MPANGO WAKO · HATUA YA 1';

  @override
  String get membershipWhatDoYouNeed => 'Unahitaji nini?';

  @override
  String get membershipChooseFeatures =>
      'Chagua unachotaka kujumuisha. Unaweza kubadilisha chaguo zako kabla ya kutuma ombi.';

  @override
  String get membershipCoreFeatures => 'Vipengele vya msingi';

  @override
  String get membershipCoreDescription =>
      'Mambo muhimu ya kuendesha duka lako.';

  @override
  String get membershipAdditionalFeatures => 'Vipengele vya ziada';

  @override
  String get membershipAdditionalDescription =>
      'Ongeza zana zaidi kwenye uanachama wako.';

  @override
  String get membershipExtraSupport => 'Msaada wa ziada';

  @override
  String get membershipSupportDescription =>
      'Chagua msaada ambao timu yako inahitaji.';

  @override
  String get membershipCustomRequirements => 'Mahitaji maalum';

  @override
  String get membershipCustomRequirementsHint =>
      'Tuambie jambo lingine ungependa kujumuisha.';

  @override
  String get membershipRequestOffer => 'Omba ofa yako';

  @override
  String get membershipBackToExplore => 'Rudi kutazama';

  @override
  String get membershipFeatureSales => 'Mauzo na malipo';

  @override
  String get membershipFeatureInventory => 'Usimamizi wa bidhaa';

  @override
  String get membershipFeatureReports => 'Ripoti za biashara';

  @override
  String get membershipFeatureStaff => 'Akaunti za wafanyakazi';

  @override
  String get membershipFeatureProductTools => 'Zana za bidhaa na stoo';

  @override
  String get membershipFeatureCustomers => 'Rekodi za wateja';

  @override
  String get membershipFeatureSetupHelp => 'Msaada wa kuanzisha';

  @override
  String get membershipFeatureTraining => 'Mafunzo ya timu';

  @override
  String get membershipFeaturePrioritySupport => 'Msaada wa kipaumbele';

  @override
  String get membershipChooseSomething =>
      'Chagua kipengele au tuambie unachohitaji.';

  @override
  String get membershipRequestFailed =>
      'Ombi lako halikutumwa. Angalia mtandao kisha ujaribu tena.';

  @override
  String get membershipActiveDescription => 'Uanachama wako unatumika.';

  @override
  String membershipRenewalDate(String date) {
    return 'Usasishaji unaofuata: $date';
  }

  @override
  String get membershipMySubscription => 'Uanachama wangu';

  @override
  String get membershipExistingOffer => 'Tayari una ofa?';

  @override
  String get membershipExistingOfferDescription =>
      'Tazama maelezo ya malipo yaliyowekwa kwa duka hili.';

  @override
  String get membershipConfiguredPrice => 'Bei ya uanachama wa duka';

  @override
  String get membershipMpesaPhone => 'Nambari ya simu ya M-Pesa';

  @override
  String get membershipCheckPayment => 'Angalia hali ya malipo';

  @override
  String get membershipMpesaReceipt =>
      'Msimbo wa risiti ya M-Pesa (ikihitajika)';

  @override
  String get membershipVerifyReceipt => 'Thibitisha msimbo wa risiti';

  @override
  String get membershipVoucherDescription =>
      'Weka msimbo, dai ofa, au tazama punguzo lililohifadhiwa kwa duka hili.';

  @override
  String get membershipHelpDescription =>
      'Chagua timu unayohitaji na uanze mazungumzo ya WhatsApp.';

  @override
  String get membershipSales => 'Mauzo';

  @override
  String get membershipSalesDescription =>
      'Zungumza kuhusu ombi au ofa yako ya uanachama.';

  @override
  String get membershipContactSales => 'Wasiliana na Mauzo kwa WhatsApp';

  @override
  String get membershipSupport => 'Usaidizi';

  @override
  String get membershipSupportContactDescription =>
      'Pata msaada wa kutumia au kusanidi programu.';

  @override
  String get membershipContactSupport => 'Wasiliana na Usaidizi kwa WhatsApp';

  @override
  String get membershipContactUnavailable =>
      'Mawasiliano haya ya WhatsApp hayapatikani kwa sasa.';

  @override
  String get membershipQuoteDescription => 'Ofa yako binafsi, sehemu moja.';

  @override
  String get membershipRequestSentTitle => 'Ombi lako limetumwa.';

  @override
  String get membershipRequestSentDescription =>
      'Timu yetu imepokea ombi lako. Wasiliana na Mauzo kwa WhatsApp ikiwa ungependa kulijadili.';

  @override
  String get membershipQuoteEmptyTitle => 'Anza na unachohitaji.';

  @override
  String get membershipQuoteEmptyDescription =>
      'Tuambie cha kujumuisha na timu yetu itakuandalia ofa binafsi.';

  @override
  String get membershipDiscussOnWhatsApp => 'Endelea kwa WhatsApp';

  @override
  String get diagnosticsTitle => 'Diagnostics';

  @override
  String get diagnosticsRecentTitle => 'Recent failures';

  @override
  String diagnosticsRecentCount(Object cap, num count, Object days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count failures kept',
      one: '1 failure kept',
    );
    return '$_temp0 — the last $days weeks, newer than $cap rows are not kept';
  }

  @override
  String get diagnosticsEmptyTitle => 'Nothing has gone wrong lately';

  @override
  String get diagnosticsEmptyMessage =>
      'When something fails, the app records what it was doing and keeps it here. The newest failures replace the oldest, so this list never grows without limit.';

  @override
  String get diagnosticsUnreadableTitle => 'The failure log could not be read';

  @override
  String get diagnosticsUnreadableMessage =>
      'The log is on this phone, but it did not open. That is itself worth reporting — refresh to try again, and send this screen to the shop\'s developer.';

  @override
  String get diagnosticsTrailTitle => 'What the shop was doing';

  @override
  String get diagnosticsStackTitle => 'Stack trace';

  @override
  String get diagnosticsCopyReport => 'Copy report';

  @override
  String get diagnosticsLedgerCheckTitle => 'Stock ledger';

  @override
  String get diagnosticsLedgerCheckSubtitle =>
      'Every stock count, checked against the history that produced it.';

  @override
  String get diagnosticsLedgerHealthy => 'Every count agrees with its history.';

  @override
  String get diagnosticsLedgerChecking => 'Checking the stock ledger…';

  @override
  String diagnosticsLedgerDifferences(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products do not agree',
      one: '1 product does not agree',
    );
    return '$_temp0';
  }

  @override
  String diagnosticsLedgerDifferenceRow(
      Object counted, Object ledger, Object name) {
    return '$name: the till says $counted, the history says $ledger';
  }

  @override
  String get diagnosticsLedgerRepairAction => 'Fix';

  @override
  String diagnosticsLedgerRepaired(Object name) {
    return '$name now agrees with its history.';
  }

  @override
  String diagnosticsLedgerRepairFailed(Object name) {
    return 'Could not correct $name. Try again.';
  }

  @override
  String get diagnosticsClear => 'Clear log';

  @override
  String get diagnosticsClearConfirmTitle => 'Clear the failure log?';

  @override
  String get diagnosticsClearConfirmMessage =>
      'The recorded failures will be deleted from this device. This cannot be undone.';

  @override
  String get diagnosticsReportCopied => 'Report copied to the clipboard.';

  @override
  String get diagnosticsCleared => 'Failure log cleared.';

  @override
  String get diagnosticsUpload => 'Send to admin';

  @override
  String get diagnosticsUploading => 'Sending…';

  @override
  String get diagnosticsUploaded => 'Report sent to the admin panel.';

  @override
  String diagnosticsUploadFailed(Object error) {
    return 'Upload failed: $error';
  }

  @override
  String get diagnosticsRouteUnknown => 'unknown screen';

  @override
  String get diagnosticsActorUnknown => 'unknown user';

  @override
  String get diagnosticsActionUnknown => 'nothing in particular';

  @override
  String diagnosticsEntryContext(Object action, Object actor, Object route) {
    return 'on $route · $actor · $action';
  }

  @override
  String get settingsImportInventory => 'Import inventory (.xlsx)';

  @override
  String get settingsImportStageReading => 'Reading the workbook…';

  @override
  String get settingsImportStageParsing => 'Reading the rows…';

  @override
  String get settingsImportStageWriting => 'Writing the products…';

  @override
  String get settingsImportStageBarcodes => 'Attaching the barcodes…';

  @override
  String get settingsImportStageVariants => 'Attaching the variants…';

  @override
  String get settingsImportStageDone => 'Done.';

  @override
  String settingsImportProgressPercent(Object percent, Object stage) {
    return '$stage $percent%';
  }

  @override
  String get settingsImportWorkbookFailed =>
      'Couldn’t import the workbook. Check the file and try again.';

  @override
  String get importNotOurFormat =>
      'That file isn’t in this app’s inventory format, so nothing was imported. Add a header row to the sheet — Name, Cost price, Selling price, Stock qty — or export a template from Settings and paste your rows into it.';

  @override
  String get settingsIncluded => 'Included';

  @override
  String get settingsInvalidEncryptedBackup =>
      'That encrypted backup is invalid or belongs to another installation.';

  @override
  String get settingsInvalidWorkbook =>
      'That workbook has invalid inventory data. No products were imported.';

  @override
  String get settingsLoadShopsFailed =>
      'Could not read the shops on this device.';

  @override
  String get settingsOneShopOnDevice =>
      'Only one shop is set up on this device. Add another here and you can move between them.';

  @override
  String get settingsCurrentShop => 'Current shop';

  @override
  String get settingsLinkedShop => 'Linked to the backend';

  @override
  String get settingsLocalOnlyShop => 'On this device only';

  @override
  String settingsSwitchedToShop(Object name) {
    return 'Switched to $name. Its stock, sales and staff are kept separate.';
  }

  @override
  String get settingsMpesaMethod => 'M-Pesa';

  @override
  String get settingsMpesaOffSubtitle =>
      'Excluded — turn on to accept M-Pesa. Requires a one-time backend connection.';

  @override
  String get settingsMpesaOnSubtitle =>
      'Included — customers can pay by M-Pesa STK push. Requires internet at checkout.';

  @override
  String get settingsMpesaUpdateFailed =>
      'Couldn’t update M-Pesa setting — check your connection and try again.';

  @override
  String get settingsNoOnlineShops =>
      'No online shops are linked to this identity yet.';

  @override
  String get settingsPairAPrinter => 'Pair a printer';

  @override
  String get settingsPairAPrinterFirst => 'Pair a printer first.';

  @override
  String get settingsPairAnotherPrinter => 'Pair another';

  @override
  String get settingsPaymentChannelId => 'Payment channel ID';

  @override
  String get settingsPaymentMethodsSection => 'Payment methods';

  @override
  String get settingsPinLabel => '6-digit PIN';

  @override
  String get settingsPrintAfterSale => 'Print after every sale';

  @override
  String get settingsPrinterConnectionDropped =>
      'The printer connection dropped. Check the printer is on, then print again.';

  @override
  String get settingsPrinterDisabled => 'Printing is switched off.';

  @override
  String get settingsPrinterNotPaired =>
      'That printer is not paired with this phone. Pair it from the phone\'s Bluetooth settings first.';

  @override
  String settingsPrinterPermissionDenied(Object app) {
    return 'Bluetooth permission was turned off for $app. Open the phone’s app settings and allow Bluetooth.';
  }

  @override
  String settingsPrinterPermissionNeeded(Object app) {
    return '$app needs permission to use Bluetooth. Allow it in Settings, then try again.';
  }

  @override
  String get settingsPrinterSection => 'Receipt printer';

  @override
  String get settingsPrinterUnavailable =>
      'Bluetooth is switched off on this phone, or it has no Bluetooth.';

  @override
  String get settingsPrinterUnreachable =>
      'Could not reach the printer. Check it is switched on and in range, then try again.';

  @override
  String get settingsPrintingEnabled => 'Printing enabled';

  @override
  String get settingsPrintingOnSubtitle => 'This till can print receipts.';

  @override
  String get settingsPrintingPairedOffSubtitle =>
      'Paired, but switched off. Reprints still work.';

  @override
  String get settingsRemoveAction => 'Remove';

  @override
  String get settingsRemoveStaffTitle => 'Remove staff member?';

  @override
  String get settingsResetPinAction => 'Reset PIN';

  @override
  String get settingsRestoreEncrypted => 'Restore encrypted backup';

  @override
  String get settingsRoleCashier => 'Muuza bidhaa';

  @override
  String get settingsRoleLabel => 'Role';

  @override
  String get settingsRoleManager => 'Msimamizi';

  @override
  String get settingsSaveAction => 'Save';

  @override
  String get settingsSeparateOfflineDataTitle =>
      'Each shop has separate offline data';

  @override
  String get settingsShopNameLabel => 'Shop name';

  @override
  String get settingsShopNotOnDevice => 'Set this shop up on this device first';

  @override
  String get settingsSignInBeforeAddingShop =>
      'Sign in as the shop admin before adding another shop.';

  @override
  String get settingsStaffNameLabel => 'Name';

  @override
  String get settingsStaffRemovedOffline =>
      'Cashier removed locally. Backend access will be updated on the next successful sync.';

  @override
  String get settingsStaffSavedOffline =>
      'Staff member saved on this till. It will sync to the backend once the online owner session is available.';

  @override
  String get settingsStaffEmpty => 'No managers or cashiers yet.';

  @override
  String settingsStaffActionsTooltip(Object name) {
    return 'Actions for $name';
  }

  @override
  String settingsStaffNameTaken(Object name) {
    return 'A staff member named \"$name\" already exists';
  }

  @override
  String get settingsAddStaffFailed => 'Couldn’t add staff — try again.';

  @override
  String get settingsResetPinFailed => 'Couldn’t reset PIN — try again.';

  @override
  String get settingsRemoveStaffFailed => 'Couldn’t remove staff — try again.';

  @override
  String settingsRemoveStaffMessage(Object name) {
    return '$name will no longer be able to sign in. Their past sales stay on record.';
  }

  @override
  String get settingsPayHeroGuideTitle =>
      'Mwongozo wa kupokea malipo kwa PayHero';

  @override
  String get settingsPayHeroGuideSummary =>
      'Chagua njia inayolingana na mahali unapotaka malipo ya wateja yafike.';

  @override
  String get settingsPayHeroGuideIntro =>
      'PayHero huunganisha Till, Paybill au Paybill ya benki ya duka lako. Programu husajili njia uliyochagua; usiweke funguo za API za PayHero au PIN yako ya M-Pesa hapa.';

  @override
  String get settingsPayHeroTillGuide =>
      'M-Pesa Till: chagua hii kwa Buy Goods Till na uweke namba ya Till ya biashara yako. Wateja hupokea ombi la M-Pesa STK na malipo huenda kwenye Till hiyo. Namba ya akaunti haihitajiki.';

  @override
  String get settingsPayHeroPaybillGuide =>
      'M-Pesa Paybill: weka namba ya Paybill ya biashara yako. Ikiwa Paybill yako inahitaji namba ya akaunti au rejea ili kuelekeza malipo, iweke kwenye sehemu ya akaunti ya hiari; vinginevyo iache wazi.';

  @override
  String get settingsPayHeroBankGuide =>
      'Benki: weka namba ya Paybill ya M-Pesa ya benki pamoja na namba ya akaunti ya benki inayopaswa kupokea malipo. PayHero hutumia zote mbili kuelekeza malipo ya STK kwenye akaunti hiyo.';

  @override
  String get settingsPayHeroActivationGuide =>
      'Hifadhi njia ili isajiliwe kwa PayHero na kuwasha M-Pesa. Usanidi na maombi ya STK yanahitaji intaneti. Jaribu kwa simu yako na uthibitishe kuwa malipo yamefika kwenye sehemu uliyochagua.';

  @override
  String get settingsPayHeroSubscriptionNote =>
      'Njia hii hupokea malipo ya mauzo ya duka lako. Malipo ya uanachama hutumia sehemu tofauti iliyowekwa na mfumo.';

  @override
  String get settingsPayHeroCollectionType => 'Sehemu ya kupokea malipo';

  @override
  String get settingsPayHeroBankChannel =>
      'Akaunti ya benki (kupitia M-Pesa Paybill)';

  @override
  String get settingsPayHeroBankPaybillNumber =>
      'Namba ya M-Pesa Paybill ya benki';

  @override
  String get settingsPayHeroBankAccountNumber =>
      'Namba ya akaunti ya benki inayopokea fedha';

  @override
  String get settingsPayHeroPaybillAccountNumber =>
      'Namba ya akaunti ya Paybill (si lazima)';

  @override
  String get settingsPayHeroShortCodeHint =>
      'Weka namba ya Till au Paybill iliyosajiliwa kwa biashara yako.';

  @override
  String get settingsPayHeroPaybillAccountHint =>
      'Weka namba ya akaunti tu ikiwa Paybill yako inaihitaji; vinginevyo iache wazi.';

  @override
  String get settingsPayHeroBankAccountHint =>
      'Weka akaunti ya benki inayopaswa kupokea malipo kupitia Paybill hii.';

  @override
  String get settingsConnectMpesaMessage =>
      'Mfumo huunganisha Till, Paybill au Paybill ya benki ya duka hili kupitia PayHero. Weka maelezo ya sehemu ya kupokea malipo kwenye fomu ya usanidi; funguo za PayHero hubaki kwenye seva. Wafanyakazi wataendelea kutumia PIN zao za hapa kwenye kifaa.';

  @override
  String get settingsPaymentChannelHint =>
      'Enter the shop Till or Paybill number. The platform registers the payment channel for you.';

  @override
  String get settingsStaffSection => 'Managers and cashiers';

  @override
  String get settingsSwitchAction => 'Switch';

  @override
  String get settingsSwitchShopAction => 'Switch linked shop';

  @override
  String get settingsSwitchShopFailed => 'Could not switch shops';

  @override
  String get settingsSyncFailed =>
      'Sync failed — try again when you have signal.';

  @override
  String get settingsSyncNowAction => 'Sync now';

  @override
  String get settingsSyncOfflineExcel =>
      'No internet — saved an Excel file instead. Share it from the prompt that opened.';

  @override
  String get settingsSyncSection => 'Sync — Google Sheets & Excel';

  @override
  String get settingsSyncSheets => 'Synced to Google Sheets just now.';

  @override
  String get settingsSyncing => 'Syncing…';

  @override
  String get settingsTestPrintAction => 'Test print';

  @override
  String get settingsTestReceiptSent => 'Test receipt sent.';

  @override
  String get settingsVerifyAction => 'Verify';

  @override
  String settingsShopReady(Object name) {
    return '$name is ready. Your admin account and PIN carried across.';
  }

  @override
  String settingsPaperRoll(Object size) {
    return '${size}mm roll';
  }

  @override
  String settingsTaxSummary(Object rate, Object till) {
    return 'VAT $rate% · receipts numbered $till-000001';
  }

  @override
  String settingsTaxSummaryWithTin(Object rate, Object till, Object tin) {
    return 'VAT $rate% · TIN $tin · receipts numbered $till-000001';
  }

  @override
  String settingsRestoredProducts(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restored $count products',
      one: 'Restored 1 product',
    );
    return '$_temp0';
  }

  @override
  String settingsImportedProducts(num products) {
    String _temp0 = intl.Intl.pluralLogic(
      products,
      locale: localeName,
      other: 'Imported $products products',
      one: 'Imported 1 product',
    );
    return '$_temp0';
  }

  @override
  String settingsImportedProductsWithRefused(
      Object detail, num products, Object refused) {
    String _temp0 = intl.Intl.pluralLogic(
      products,
      locale: localeName,
      other: 'Imported $products products.',
      one: 'Imported 1 product.',
    );
    return '$_temp0 $refused: $detail';
  }

  @override
  String settingsBarcodesRefusedList(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count barcodes',
      one: '1 barcode',
    );
    return '$_temp0 were already on another product';
  }

  @override
  String get settingsNoPairedPrinters =>
      'No Bluetooth printers are paired with this phone. Pair one from the phone\'s Bluetooth settings, then try again.';

  @override
  String get settingsPairingCancelled =>
      'Pairing was cancelled. Pair the printer from the phone\'s Bluetooth settings, then try again.';

  @override
  String settingsPrinterPaired(Object name) {
    return '$name paired.';
  }

  @override
  String settingsResetPinTitle(Object name) {
    return 'Reset PIN for $name';
  }

  @override
  String settingsPinResetFor(Object name) {
    return 'PIN reset for $name';
  }

  @override
  String settingsRoleAdminFull(Object role) {
    return '$role (haki zote)';
  }

  @override
  String settingsVersionLabel(Object version) {
    return 'v$version';
  }

  @override
  String get settingsYourShopsTitle => 'Your shops';

  @override
  String get settingsSubscriptionSection => 'Mpango na malipo';

  @override
  String get settingsSubscriptionTitle => 'Usajili wa duka';

  @override
  String get settingsSubscriptionLoading => 'Inapakia mpango wako wa sasa...';

  @override
  String get settingsSubscriptionUnavailable =>
      'Maelezo ya mpango hayapatikani. Fungua ukurasa wa mpango ujaribu tena.';

  @override
  String get settingsSubscriptionNotConfigured =>
      'Msimamizi wa mfumo bado hajaweka bei ya usajili.';

  @override
  String settingsSubscriptionPrice(
      Object currency, Object amount, Object interval) {
    return 'Bei ya mpango: $currency $amount / $interval';
  }

  @override
  String settingsSubscriptionAmountDue(
      Object currency, Object amount, Object interval, int percent) {
    return 'Baada ya punguzo: $currency $amount / $interval ($percent% punguzo)';
  }

  @override
  String get settingsBusinessProfile => 'Business profile';

  @override
  String get settingsBusinessProfileChangeTitle => 'Change business profile';

  @override
  String get settingsBusinessProfileChangeWarning =>
      'This changes navigation and terminology for this shop. Existing sales, stock, tax snapshots, cash balances and financial results stay unchanged.';

  @override
  String get settingsBusinessProfileChangeAction => 'Apply profile';

  @override
  String settingsBusinessProfileChanged(Object profile) {
    return 'Business profile changed to $profile';
  }

  @override
  String get settingsBusinessProfilePreviewTitle => 'What will change';

  @override
  String settingsBusinessProfilePreviewNavigation(Object after, Object before) {
    return 'Navigation: $before → $after';
  }

  @override
  String settingsBusinessProfilePreviewTerminology(
      Object after, Object before) {
    return 'Product wording: $before → $after';
  }

  @override
  String get settingsBusinessProfileStock => 'Stock';

  @override
  String get settingsBusinessProfileMoneyFirst => 'Money-first records';

  @override
  String get settingsInstitutionDataSharing => 'Kushiriki data na taasisi';

  @override
  String get merchantDataSharingTitle => 'Kushiriki ushahidi wa biashara';

  @override
  String get merchantDataSharingDescription =>
      'Chagua mkopeshaji au kampuni ya bima iliyoidhinishwa, aina za data, kipindi cha ripoti na muda wa ruhusa. Unaweza kuondoa ruhusa wakati wowote.';

  @override
  String get merchantDataSharingPurpose => 'Madhumuni';

  @override
  String get merchantDataSharingLending => 'Tathmini ya mkopo';

  @override
  String get merchantDataSharingInsurance => 'Tathmini ya bima';

  @override
  String get merchantDataSharingInstitution => 'Taasisi iliyoidhinishwa';

  @override
  String get merchantDataSharingNoInstitutions =>
      'Hakuna taasisi iliyoidhinishwa kwa madhumuni haya kwa sasa.';

  @override
  String get merchantDataSharingDisabled =>
      'Ufikiaji wa moja kwa moja wa taasisi umezimwa na huduma. Hakuna ruhusa mpya ya kushiriki inayoweza kuundwa sasa.';

  @override
  String get merchantDataSharingScopeHeading =>
      'Chagua ushahidi ambao taasisi hii inaweza kusoma';

  @override
  String get merchantDataSharingScopeBusinessProfile =>
      'Uainishaji wa biashara';

  @override
  String get merchantDataSharingScopeFinancialActivity =>
      'Jumla za shughuli za kifedha';

  @override
  String get merchantDataSharingScopeFinancingHistory =>
      'Mtiririko wa mikopo iliyorekodiwa';

  @override
  String get merchantDataSharingScopeLiabilities =>
      'Shughuli za mikopo ya wateja na madai ya wasambazaji';

  @override
  String get merchantDataSharingScopeOperational =>
      'Shughuli za uendeshaji na bidhaa';

  @override
  String get merchantDataSharingPeriodStart => 'Kipindi kinaanza';

  @override
  String get merchantDataSharingPeriodEnd =>
      'Kipindi kinaisha (pamoja na tarehe hii)';

  @override
  String get merchantDataSharingExpiry => 'Ruhusa inaisha';

  @override
  String get merchantDataSharingAgree =>
      'Ninaidhinisha taasisi hii kusoma ushahidi uliochaguliwa pekee kwa madhumuni na kipindi kilichoelezwa. Ninaelewa huu si alama ya mkopo wala uamuzi wa kuidhinisha.';

  @override
  String get merchantDataSharingRevokeConfirm =>
      'Kuondoa ruhusa kutazuia taasisi hii kusoma kifurushi kupitia SimpleSales. Nakala ambazo taasisi tayari imepakua haziwezi kurejeshwa.';

  @override
  String get merchantDataSharingRequiredFields =>
      'Chagua taasisi, angalau aina moja ya data, na uthibitishe ilani ya kushiriki.';

  @override
  String get merchantDataSharingGrant => 'Unda ruhusa ya kushiriki';

  @override
  String get merchantDataSharingActiveGrants => 'Ruhusa za taasisi';

  @override
  String get merchantDataSharingEmpty =>
      'Bado hakuna ruhusa za kushiriki data na taasisi.';

  @override
  String get merchantDataSharingRevoke => 'Ondoa ufikiaji';

  @override
  String get merchantDataSharingRevoked => 'Ufikiaji umeondolewa.';

  @override
  String merchantDataSharingCreated(Object institution) {
    return 'Kifurushi cha ushahidi kimeundwa kwa $institution.';
  }

  @override
  String get merchantDataSharingHash => 'Hashi ya kifurushi cha ushahidi';

  @override
  String merchantDataSharingLoadError(Object error) {
    return 'Imeshindwa kupakia maelezo ya kushiriki na taasisi: $error';
  }

  @override
  String get merchantDataSharingNoticeLabel => 'Ilani ya idhini (Kiingereza)';

  @override
  String get merchantDataSharingPeriodHelp =>
      'Ni rekodi ambazo tayari zimesawazishwa na SimpleSales pekee zitakazojumuishwa. Huenda data ya zamani au isiyosawazishwa ikakosekana; maelezo ya wateja, wafanyakazi, wasambazaji, risiti, simu au maandishi huru hayatashirikiwa.';

  @override
  String get activityProfileChanged => 'Business profile changed';

  @override
  String transactionsExpenseTitle(Object category) {
    return 'Expense · $category';
  }

  @override
  String get transactionsExpenseSourceTill => 'Till cash';

  @override
  String get transactionsExpenseSourceOther => 'Other funds';

  @override
  String get servingsActionsLabel => 'Serving actions';

  @override
  String get servingsAddAction => 'Add a serving';

  @override
  String get servingsCapacityHelper =>
      'Leave it empty if you do not know the size. With a size, the app works out what each serving cost you to pour.';

  @override
  String get servingsCapacityHint => '30';

  @override
  String get servingsCapacityLabel => 'Size (optional)';

  @override
  String servingsCapacityMax(Object max) {
    return 'Capacity must be $max or less.';
  }

  @override
  String get servingsCapacityPositive => 'The size cannot be less than zero.';

  @override
  String servingsCapacityValue(Object capacity) {
    return '$capacity ml';
  }

  @override
  String get servingsCapacityWholeMl =>
      'Capacity must be whole millilitres, for example 30 or 45.';

  @override
  String servingsCardName(Object capacity, Object label) {
    return '$label · $capacity ml';
  }

  @override
  String servingsCardSpoken(Object detail, Object name, Object price) {
    return '$name, $detail, $price';
  }

  @override
  String servingsCardSpokenInactive(Object detail, Object name, Object price) {
    return '$name, $detail, $price, not sold';
  }

  @override
  String get servingsChooseDrink =>
      'Choose the drink this serving is poured from.';

  @override
  String get servingsDefaultName => 'Small serving';

  @override
  String get servingsEditAction => 'Edit';

  @override
  String get servingsFilterByProduct => 'Filter by product';

  @override
  String get servingsEmptyMessageNoPermission =>
      'No servings have been set up for this shop.';

  @override
  String get servingsEmptyMessageOwner =>
      'Add one to sell fixed-size servings of any drink in your inventory.';

  @override
  String get servingsEmptyTitle => 'No servings yet';

  @override
  String get servingsLoadFailed => 'Couldn’t load the servings. Try again.';

  @override
  String get servingsNameAtTillLabel => 'Name at the till';

  @override
  String get servingsNameHelper => 'What the cashier taps';

  @override
  String get servingsNameHint => 'Small serving, Big serving';

  @override
  String get servingsNameRequired =>
      'Give the serving a name, like Small serving or Big serving.';

  @override
  String get servingsNotSold => 'Not sold';

  @override
  String servingsPerBottle(Object count) {
    return '$count servings per bottle';
  }

  @override
  String get servingsPouredFromLabel => 'Poured from';

  @override
  String get servingsPriceHelper => 'For one serving';

  @override
  String get servingsPriceInvalid => 'Price must be a number, 0 or more.';

  @override
  String get servingsPriceLabel => 'Price (KSh)';

  @override
  String get servingsRetryLoading => 'Try loading again';

  @override
  String get servingsSaveFailed => 'Couldn’t save the serving. Try again.';

  @override
  String get servingsStopSellingAction => 'Stop selling';

  @override
  String servingsStopSellingMessage(Object product) {
    return '$product servings stop appearing at the till. Sales already recorded are untouched.';
  }

  @override
  String servingsStopSellingTitle(Object name) {
    return 'Stop selling $name?';
  }

  @override
  String get servingsTitle => 'Servings / Bottles';

  @override
  String get taxSettingsAdminOnly =>
      'Only the shop admin can change tax settings.';

  @override
  String taxSettingsVatRateLine(Object percent) {
    return 'VAT rate $percent%';
  }

  @override
  String taxSettingsVatRateSpoken(Object percent) {
    return 'VAT rate $percent percent';
  }

  @override
  String taxSettingsWorkedExample(Object net, Object vat) {
    return 'A KSh 100 sale carries KSh $vat VAT, leaving KSh $net net.';
  }

  @override
  String get taxSettingsPricesIncludeVatSubtitle =>
      'On: you type the shelf price and VAT is extracted from it. Off: you type the net price and VAT is added on top.';

  @override
  String taxSettingsTillCodeHelp(Object tillCode) {
    return 'Receipts are numbered $tillCode-000001, and KRA needs that number to match the sequence it has on file. Give each till its own code.';
  }

  @override
  String get taxSettingsEtimsOnSubtitle =>
      'On — every sale is filed with KRA. Sales keep working with no signal; receipts upload as soon as there is a connection.';

  @override
  String get taxSettingsEtimsOffSubtitle =>
      'Off — sales are recorded and VAT reports remain available. KRA eTIMS is not activated.';

  @override
  String get taxSettingsTinNotRegisteredHelp =>
      'Receipts cannot be issued until this shop\'s KRA PIN is registered. Until then, sales are recorded but no tax invoice is issued.';

  @override
  String get taxSettingsWaitForReceiptsSubtitle =>
      'Queued automatically after every sale while online. Sales never wait for it.';

  @override
  String get taxSettingsTillCodeDialogHelp =>
      'Letters and digits only. Every till in a shop needs its own code, because KRA rejects two tills issuing the same receipt number.';

  @override
  String get taxSettingsKraPinDialogHelp =>
      'Enter the PIN exactly as printed on this shop\'s KRA certificate, including the P0 prefix. A PIN issued to the wrong business puts invoices on someone else\'s return.';

  @override
  String get taxSettingsSaveFailed =>
      'Couldn\'t save. Check the phone has storage free.';

  @override
  String get taxSettingsApplyAction => 'Apply';

  @override
  String get taxSettingsChangeAction => 'Change';

  @override
  String get taxSettingsEtimsOff => 'eTIMS receipts switched off';

  @override
  String get taxSettingsEtimsOn => 'eTIMS receipts switched on';

  @override
  String get taxSettingsEtimsSection => 'Tax reporting';

  @override
  String get taxSettingsEtimsUpdateFailed =>
      'Couldn’t update eTIMS. Check your connection and try again.';

  @override
  String get taxSettingsEtimsNotLinked =>
      'Link this shop to the backend before switching eTIMS on.';

  @override
  String get taxSettingsIssueEtimsTitle => 'Issue tax receipts';

  @override
  String get taxSettingsKraPinTitle => 'KRA taxpayer PIN';

  @override
  String get taxSettingsKraUnreachable =>
      'Couldn’t reach KRA. Check the shop is linked and you have a connection, then try again.';

  @override
  String get taxSettingsKraUnreachableRetry =>
      'Couldn’t reach KRA. Try again when you have a connection.';

  @override
  String get taxSettingsNotActivatedStatus => 'KRA eTIMS not activated';

  @override
  String get taxSettingsNotActivatedSubtitle =>
      'Risiti by PesaStack Limited is the planned provider. Activation stays off until the shop is onboarded and approved.';

  @override
  String get taxSettingsPricesIncludeVat => 'Prices include VAT';

  @override
  String get taxSettingsReceiptNumberingSection => 'Receipt numbering';

  @override
  String get taxSettingsRegisterAction => 'Register';

  @override
  String get taxSettingsRegisterPinFirst =>
      'Register your KRA taxpayer PIN first.';

  @override
  String get taxSettingsRegisteredDevice => 'Registered device';

  @override
  String get taxSettingsSaved => 'Saved';

  @override
  String get taxSettingsTillCode => 'Till code';

  @override
  String get taxSettingsTillCodeRequired =>
      'Enter at least one letter or digit';

  @override
  String get taxSettingsTinLabel => 'TIN (PIN)';

  @override
  String get taxSettingsTinNotRegistered => 'TIN not registered';

  @override
  String get taxSettingsTinRegisteredHelp =>
      'Invoices are issued against this PIN.';

  @override
  String get taxSettingsTinTooShort => 'A TIN is at least 4 characters';

  @override
  String get taxSettingsTinInvalid =>
      'A KRA PIN is A or P, nine digits, then one letter.';

  @override
  String get taxSettingsTitle => 'Tax settings';

  @override
  String get taxSettingsVatExempt =>
      'Exempt — receipts omit the VAT line entirely.';

  @override
  String get taxSettingsVatSection => 'Value Added Tax';

  @override
  String get taxSettingsExportVatCsv =>
      'Hamisha ripoti ya VAT (CSV) — takwimu za kifaa hiki pekee';

  @override
  String taxSettingsVatExported(String path) {
    return 'Faili ya VAT imehifadhiwa: $path';
  }

  @override
  String get taxSettingsVatExportFailed =>
      'Ripoti ya VAT haikuweza kuhifadhiwa. Kagua nafasi ya hifadhi kisha ujaribu tena.';

  @override
  String get taxSettingsWaitForReceipts => 'Wait for receipts to be issued';

  @override
  String get variantAddTitle => 'Add variant';

  @override
  String get variantBarcodeHelper =>
      'Scanning this adds this variant, not the product';

  @override
  String get variantBarcodeHint => '6001234567892';

  @override
  String get variantBarcodeLabel => 'Barcode (optional)';

  @override
  String variantCostPriceHelper(Object amount) {
    return 'Empty keeps $amount';
  }

  @override
  String get variantCostPriceLabel => 'Cost price';

  @override
  String variantCostPriceNotANumber(Object amount) {
    return 'Cost price must be a number, or empty to use $amount';
  }

  @override
  String get variantCostPriceNotNegative => 'Cost price must be 0 or more';

  @override
  String get variantCountableNote =>
      'Countable — no serving size. One bottle is one Dark.';

  @override
  String get variantEditTitle => 'Edit variant';

  @override
  String get variantNameHint => 'Dark, Regular, Big cup';

  @override
  String get variantNameLabel => 'Name';

  @override
  String get variantNameRequired =>
      'Give the variant a name, like Dark or Big cup';

  @override
  String variantNameTooLong(Object max) {
    return 'Name must be $max characters or fewer';
  }

  @override
  String get variantReorderLevelHelper => 'Warn at or below';

  @override
  String get variantReorderLevelLabel => 'Reorder level';

  @override
  String get variantReorderLevelNotNegative =>
      'Reorder level must be 0 or more';

  @override
  String get variantSaveAction => 'Save variant';

  @override
  String get variantSellPriceLabel => 'Sell price';

  @override
  String get variantSellPriceNotANumber => 'Selling price must be a number';

  @override
  String get variantSellPriceNotNegative => 'Selling price must be 0 or more';

  @override
  String get variantSizeHelper => 'Millilitres or litres — 500ml, 0.5L, 1.5 L.';

  @override
  String get variantSizeLeaveBlankHelper =>
      'Leave blank if it isn\'t sold by volume';

  @override
  String get variantSizeHintLitre => '0.5L';

  @override
  String get variantSizeHintMillilitre => '500ml';

  @override
  String get variantSizeInvalid =>
      'Size must be a number, optionally with ml or L — for example 500ml';

  @override
  String get variantSizeLabel => 'Serving size';

  @override
  String get variantSizeRequired => 'Enter the serving size, for example 500ml';

  @override
  String get variantSizeSuggestionsSpoken => 'Cup sizes you have used before';

  @override
  String get variantSkuHelper => 'Your own reference for this variant';

  @override
  String get variantSkuLabel => 'Stock-keeping code (optional)';

  @override
  String get variantStartingStockHelper => 'How many you have now';

  @override
  String get variantStartingStockLabel => 'Starting stock';

  @override
  String get variantUnitCup => 'Per cup';

  @override
  String get variantUnitEach => 'Each (countable)';

  @override
  String get variantUnitLabel => 'Measured in';

  @override
  String get variantUnitLitre => 'Per litre';

  @override
  String get variantUnitMillilitre => 'Per millilitre';

  @override
  String chooserSignedInShop(Object shop) {
    return 'Signed-in shop: $shop';
  }

  @override
  String get chooserHeading => 'Choose how you want to start';

  @override
  String get chooserHasShopWarning =>
      'This device already runs a shop. Setting up again adds a second one, on the same admin account and the same PIN.';

  @override
  String get chooserSignInAction => 'Sign in';

  @override
  String get chooserSignInAsStaffAction => 'Sign in as staff';

  @override
  String get chooserSetupAnother => 'Set up another shop on this device';

  @override
  String get chooserSetupFirst => 'Set up a shop on this device';

  @override
  String get chooserSignInHelp =>
      'Cashiers, managers and admins all sign in with the PIN their shop gave them.';

  @override
  String get loginRoleAdmins => 'Admins';

  @override
  String get loginRoleManagers => 'Managers';

  @override
  String get loginRoleCashiers => 'Cashiers';

  @override
  String loginRoleAccountsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
      zero: 'No accounts',
    );
    return '$_temp0';
  }

  @override
  String get chooserSetupHelp =>
      'A shop admin sets this device up once. After that, everyone signs in with the PIN they are given. No internet is needed.';

  @override
  String get chartNothingToShow => 'Nothing to show yet.';

  @override
  String chartSpokenNoValues(Object title) {
    return '$title. No values.';
  }

  @override
  String chartSpokenPeak(num count, Object peak, Object title, Object value) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count values',
      one: '1 value',
    );
    return '$title. $_temp0. Highest is $peak at $value.';
  }

  @override
  String chartSpokenSelected(Object label, Object title, Object value) {
    return '$title. Selected $label. $value.';
  }

  @override
  String chartSpokenBar(Object label, Object value) {
    return '$label, $value';
  }

  @override
  String get variantAllSizesLabel => 'All sizes';

  @override
  String get variantOneVariantLabel => 'One variant';

  @override
  String get backupLaterAction => 'Later';

  @override
  String get backupNowAction => 'Back up now';

  @override
  String get backupFailedMessage =>
      'Backup could not be completed. Check storage and try again.';

  @override
  String get scanTitle => 'Scan barcode';

  @override
  String get scanHoldInsideFrame => 'Hold the barcode inside the frame';

  @override
  String get scanUnavailableTitle => 'The camera is not available';

  @override
  String get scanUnavailableMessage =>
      'You can still sell this product. Search for it by name on the Sell screen, or use a Bluetooth or USB barcode scanner, which types the code straight into the till.';

  @override
  String get scanBackToSelling => 'Back to selling';

  @override
  String get scanRetryCamera => 'Try camera again';

  @override
  String get scanPointAtBarcode => 'Point the camera at the barcode';

  @override
  String scanCodesRead(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count codes read',
      one: '1 code read',
    );
    return '$_temp0';
  }

  @override
  String get scanDone => 'Done';

  @override
  String get scanEnterCodeManually => 'Enter code manually';

  @override
  String get scanFlashOnTooltip => 'Turn the flash on';

  @override
  String get scanFlashOffTooltip => 'Turn the flash off';

  @override
  String get scanPermissionDeniedTitle => 'Camera access is off';

  @override
  String get scanPermissionDeniedMessage =>
      'The camera needs permission to read a barcode. Turn camera access on for this app in your phone\'s settings, then try again.';

  @override
  String get scanManualTitle => 'Enter barcode';

  @override
  String get scanManualLabel => 'Barcode';

  @override
  String get scanManualHint => 'Type the digits printed under the barcode';

  @override
  String get scanManualAdd => 'Add';

  @override
  String get scanManualInvalidCode =>
      'That is not a barcode this till can read';

  @override
  String signOutTitleNamed(Object name) {
    return 'Sign out $name';
  }

  @override
  String get signOutTitle => 'Sign out';

  @override
  String get signOutDetail => 'The PIN pad comes back for the next person.';

  @override
  String signOutCartWarningTitle(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You have $count items in the cart',
      one: 'You have 1 item in the cart',
    );
    return '$_temp0';
  }

  @override
  String get signOutCartWarningDetail =>
      'Nothing has been charged, and signing out clears the cart.';

  @override
  String get signOutShiftWarningTitle => 'Your shift is still open';

  @override
  String get signOutShiftWarningDetail =>
      'The cash you started with is still counted against your shift. You can sign out and reconcile later, but the shift stays open until someone closes it.';

  @override
  String get signOutStayAction => 'Stay signed in';

  @override
  String get signOutConfirmAction => 'Sign out';

  @override
  String signOutWarningSpoken(Object detail, Object title) {
    return '$title. $detail';
  }

  @override
  String get sellScanHintSearchProducts => 'Search products...';

  @override
  String get sellEnterValidPhone => 'Enter a valid phone number';

  @override
  String get sellTotalOnly => 'Total:';

  @override
  String sellScanVariantOnlyMessage(Object product) {
    return '$product is sold as variants, so its own barcode is not enough. Scan one of its variant barcodes, or tap the product to choose.';
  }

  @override
  String sellScanVariantOutOfStockMessage(Object variant) {
    return '$variant is out of stock.';
  }

  @override
  String get sellNoVariantsYetHint =>
      'Add them in Inventory, for example Dark, Regular or Big cup, and they will appear here.';

  @override
  String sellPourOptionTitle(Object label, Object ml) {
    return '$label · $ml ml';
  }

  @override
  String get settingsBackupsErased =>
      'Local encrypted backups and their key were erased.';

  @override
  String get settingsPaymentChannelIdRequired =>
      'Enter a numeric Till or Paybill number';

  @override
  String get settingsCloseAction => 'Close';

  @override
  String inventoryRemoveTitle(Object product) {
    return 'Remove $product from inventory?';
  }

  @override
  String get inventoryCostPriceNotANumber => 'Cost price must be a number';

  @override
  String get inventorySellPriceNotANumber => 'Sell price must be a number';

  @override
  String get inventoryStockNotANumber => 'Stock must be a number';

  @override
  String get inventoryNoVariantsHelper =>
      'No variants yet. The till will ask for one instead of selling the whole product.';

  @override
  String get inventoryStockIsDerived =>
      'The variants\' total, kept in step for you';

  @override
  String dashboardStaffNameSince(Object staffName, Object startTime) {
    return '$staffName, since $startTime';
  }

  @override
  String dashboardSalesToday(Object scopeLabel) {
    return 'Sales today · $scopeLabel';
  }

  @override
  String dashboardSee(Object totalCount) {
    return 'See all $totalCount';
  }

  @override
  String get dashboardSalesLabel => 'Sales';

  @override
  String get dashboardProfitLabel => 'Profit';

  @override
  String get dashboardAverageSaleLabel => 'Average sale';

  @override
  String dashboardLowStockNoun(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'products low',
      one: 'product low',
    );
    return '$_temp0';
  }

  @override
  String get dashboardExpectedInDrawer => 'Expected in drawer';

  @override
  String get dashboardNoShiftMessage =>
      'No shift open. Sales still record, but they will not appear in a shift report.';

  @override
  String get dashboardOpenShiftAction => 'Open';

  @override
  String dashboardOpenShiftSpoken(Object expected, Object since) {
    return 'Open shift since $since. Expected in drawer $expected. Open the shift.';
  }

  @override
  String get dashboardReorderSection => 'Reorder';

  @override
  String dashboardUnitsInStock(Object qty) {
    return '$qty in stock';
  }

  @override
  String analyticsAgainstDaysBefore(Object days) {
    return 'against the $days days before';
  }

  @override
  String dashboardId(Object id) {
    return '$id';
  }

  @override
  String loginName(Object name, Object roleLabel) {
    return '$name, $roleLabel';
  }

  @override
  String loginFilledPINDigitsEntered(Object filled, Object length) {
    return '$filled of $length PIN digits entered';
  }

  @override
  String loginDigit(Object digit) {
    return 'Digit $digit';
  }

  @override
  String fieldRequired(Object label) {
    return '$label is required';
  }

  @override
  String get loginSignInAction => 'Sign in';

  @override
  String get approvalTitle => 'Manager approval';

  @override
  String get approvalWrongPin => 'That PIN is not the one on file. Try again.';

  @override
  String get approvalNoManagers =>
      'Nobody can approve this yet: add a manager or use the owner sign-in.';

  @override
  String get approvalPinLabel => 'Your 6-digit PIN';

  @override
  String get approvalConfirmAction => 'Approve';

  @override
  String get roleNameOwner => 'Owner';

  @override
  String get roleNameManager => 'Manager';

  @override
  String get roleNameCashier => 'Cashier';

  @override
  String get sellPaymentOnAccount => 'On account';

  @override
  String get sellCreditNoCustomer => 'Tap to choose the customer';

  @override
  String get sellCreditPickCustomer => 'Who takes this on account?';

  @override
  String sellCreditOverLimit(Object name, Object total) {
    return '$name would owe $total.';
  }

  @override
  String sellCreditOverLimitAsk(Object name, Object total) {
    return '$name would owe $total.';
  }

  @override
  String get sellCreditLimitWarningTitle => 'Mteja amezidi kikomo cha mkopo';

  @override
  String get customerAddInlineAction => 'Add a new customer';

  @override
  String get customerSavedTitle => 'Customer saved';

  @override
  String get customerAddedMessage => 'The customer is on the list.';

  @override
  String get customerEditAction => 'Edit';

  @override
  String get customersTitle => 'Customers';

  @override
  String get creditOwedToYou => 'Owed to you';

  @override
  String creditOwedByCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count customers owe',
      one: 'One customer owes',
      zero: 'No one owes anything',
    );
    return '$_temp0';
  }

  @override
  String get creditAging7 => '0–7 days';

  @override
  String get creditAging30 => '8–30 days';

  @override
  String get creditAging60 => '31–60 days';

  @override
  String get creditAgingOver => '60+ days';

  @override
  String get creditDueDateLabel => 'Contractual due date (optional)';

  @override
  String get creditDueDateNotRecorded => 'Not recorded';

  @override
  String get creditDueDateClear => 'Clear due date';

  @override
  String creditDueDateEntry(String date) {
    return 'Due $date';
  }

  @override
  String get creditDueAgingTitle => 'Age by contractual due date';

  @override
  String get creditDueCurrent => 'Not past due';

  @override
  String get creditDueUpTo7 => '1–7 days overdue';

  @override
  String get creditDueUpTo30 => '8–30 days overdue';

  @override
  String get creditDueOver30 => '31+ days overdue';

  @override
  String get creditDueUnknown => 'No due date';

  @override
  String get customersFilterOwes => 'Owes money';

  @override
  String get customersSortName => 'By name';

  @override
  String get customerSearchHint => 'Search by name or number';

  @override
  String get customersEmptyTitle => 'No customers yet';

  @override
  String get customersEmptyMessage =>
      'Sell on account and the till keeps the balance here instead of on paper.';

  @override
  String get customersNoMatchesTitle => 'No matches';

  @override
  String get customersNoMatchesMessage => 'Nobody matches that search.';

  @override
  String customerOwesChip(Object amount) {
    return 'Owes $amount';
  }

  @override
  String customerCreditChip(Object amount) {
    return 'Credit with them $amount';
  }

  @override
  String get customerAddAction => 'Add customer';

  @override
  String get customerNameLabel => 'Customer name';

  @override
  String get customerLimitLabel => 'Credit limit (KSh)';

  @override
  String get customerLimitHelper => 'Blank uses the shop default.';

  @override
  String get customerLimitInvalid => 'A limit is a number of shillings.';

  @override
  String get customerNotesLabel => 'Notes';

  @override
  String get customerSaveAction => 'Save customer';

  @override
  String get customerBalanceOwedHeading => 'Owed to the shop';

  @override
  String get customerBalanceCreditHeading => 'In credit with the shop';

  @override
  String get customerBalanceClearHeading => 'Nothing owed';

  @override
  String customerBalanceLimitHeading(Object headroom, Object limit) {
    return 'Limit $limit. Room $headroom.';
  }

  @override
  String get customerAddPayment => 'Add payment';

  @override
  String get customerRemindAction => 'Remind';

  @override
  String get customerStatementAction => 'Statement';

  @override
  String get customerDeactivateAction => 'Remove';

  @override
  String customerDeactivateError(Object message) {
    return '$message';
  }

  @override
  String creditDeactivateFailed(Object message) {
    return '$message';
  }

  @override
  String get customerReminderFailed =>
      'There is no app that could open the message.';

  @override
  String get creditHistoryLabel => 'History';

  @override
  String get creditHistoryEmptyTitle => 'Nothing on this account yet';

  @override
  String get creditHistoryEmptyMessage =>
      'A sale on account or a first payment starts the history.';

  @override
  String get creditEntryCharge => 'Bought on account';

  @override
  String get creditEntryPayment => 'Paid';

  @override
  String get creditEntryAdjustment => 'Corrected';

  @override
  String get creditEntryWriteoff => 'Written off';

  @override
  String get creditEntryReturn => 'Returned';

  @override
  String customerStatementTitle(Object name) {
    return 'Statement — $name';
  }

  @override
  String customerStatementBalance(Object balance) {
    return 'Balance: $balance';
  }

  @override
  String get customerStatementShareHint =>
      'Copy the text, then paste it wherever the customer will read it.';

  @override
  String get customerCopyStatement => 'Copy';

  @override
  String creditPaymentOwes(Object amount) {
    return 'Currently owes $amount';
  }

  @override
  String get creditPaymentAmountLabel => 'The amount being paid';

  @override
  String get creditPaymentAmountHelper => 'The full balance is pre-filled.';

  @override
  String get creditPaymentAmountInvalid => 'A payment is more than zero.';

  @override
  String get creditPaymentCash => 'Cash';

  @override
  String get creditPaymentMpesa => 'M-Pesa';

  @override
  String get creditPaymentCodeLabel => 'M-Pesa code';

  @override
  String get creditPaymentConfirmAction => 'Take the payment';

  @override
  String creditPaymentTaken(Object amount, Object name) {
    return '$name paid $amount.';
  }

  @override
  String get creditRepaymentTakenTitle => 'Payment taken';

  @override
  String get activityCreditRepayment => 'Credit payment taken';

  @override
  String get activityCreditAdjusted => 'Credit account adjusted';

  @override
  String get loginPinLabel => 'PIN';

  @override
  String get analyticsYourSalesTitle => 'Your sales';

  @override
  String get receiveTitle => 'Receive stock';

  @override
  String get receiveSubtitle => 'Record what arrived and what you paid for it.';

  @override
  String get receiveSupplierLabel => 'Supplier';

  @override
  String get receiveNoSupplier => 'No supplier';

  @override
  String get receivePaymentSourceLabel => 'How the delivery is funded';

  @override
  String get receivePaidNow => 'Paid now';

  @override
  String get receiveSupplierCredit => 'Owe the supplier';

  @override
  String get receiveOtherFunding => 'Paid from another source';

  @override
  String get supplierDueDateLabel => 'Supplier invoice due date';

  @override
  String get supplierDueDateNotRecorded => 'Not recorded';

  @override
  String get supplierDueDateClear => 'Clear supplier due date';

  @override
  String get supplierCreditRequiresSupplier =>
      'Choose a supplier before recording this delivery on credit.';

  @override
  String supplierOutstanding(Object amount) {
    return 'Outstanding: $amount';
  }

  @override
  String supplierInvoiceDueDate(Object date) {
    return 'Due date: $date';
  }

  @override
  String get supplierInvoiceDueDateUnknown => 'Due date not recorded';

  @override
  String get supplierPayAction => 'Record payment';

  @override
  String get supplierPaymentTitle => 'Pay supplier';

  @override
  String get supplierPaymentAmount => 'Payment amount (KSh)';

  @override
  String get supplierPaymentMethod => 'Payment method';

  @override
  String get supplierPaymentCash => 'Cash';

  @override
  String get supplierPaymentMpesa => 'M-Pesa';

  @override
  String get supplierPaymentBankTransfer => 'Bank transfer';

  @override
  String get supplierPaymentReference => 'Reference (optional)';

  @override
  String get supplierPaymentSave => 'Save payment';

  @override
  String get supplierPaymentSaved => 'Supplier payment recorded.';

  @override
  String get supplierPaymentFailure =>
      'The supplier payment could not be recorded.';

  @override
  String get supplierPayablesFromOtherDevices =>
      'Madeni ya wasambazaji kutoka vifaa vingine';

  @override
  String get supplierPayableSyncedFromAnotherDevice =>
      'Yamesawazishwa kutoka kifaa kingine. Rekodi malipo kwenye kifaa cha awali.';

  @override
  String get receiveSupplierRefLabel => 'Invoice or delivery note number';

  @override
  String get receiveSupplierRefHint => 'The number on the supplier\'s paper.';

  @override
  String get receiveLinesLabel => 'What arrived';

  @override
  String get receiveAddProductAction => 'Add a product';

  @override
  String get receiveQtyLabel => 'How many';

  @override
  String get receiveUnitCostLabel => 'Cost each (KSh)';

  @override
  String receiveLineTotal(Object total) {
    return 'Line total: $total';
  }

  @override
  String get receiveTotalLabel => 'What the delivery cost';

  @override
  String get receivePostAction => 'Post it';

  @override
  String get receiveRemoveLineAction => 'Remove this line';

  @override
  String get receiveSearchLabel => 'Search the catalogue';

  @override
  String receiveAlreadyOn(Object count) {
    return 'Already on this delivery: $count';
  }

  @override
  String get receiveNoLines => 'Add at least one thing that arrived.';

  @override
  String get receiveFailed =>
      'The delivery could not be recorded. Nothing has changed.';

  @override
  String get receiveDone =>
      'The stock is on the shelf and the costs are up to date.';

  @override
  String get receiveAddSupplierAction => 'Add a supplier';

  @override
  String get receiveDraftRestored =>
      'A half-finished delivery was brought back.';

  @override
  String get receiveDraftDiscarded =>
      'The half-finished delivery was thrown away.';

  @override
  String get receiveDraftDiscardAction => 'Discard';

  @override
  String get receiveDraftDiscardTitle => 'Discard this half-finished delivery?';

  @override
  String get receiveDraftDiscardMessage =>
      'What you scanned in goes away for good. The stock and the costs are untouched.';

  @override
  String get receiveDraftDiscardConfirm => 'Discard it';

  @override
  String get receiveDraftAction => 'Resume delivery';

  @override
  String receiveQtyValue(Object qty) {
    return '$qty';
  }

  @override
  String get receiveDeliveriesAction => 'Deliveries';

  @override
  String get receiveHistoryTitle => 'Deliveries';

  @override
  String get receiveHistoryEmpty =>
      'No deliveries recorded yet. Receiving stock gets you one here.';

  @override
  String receiveReceiptCost(Object total) {
    return 'Cost $total';
  }

  @override
  String get receiveViewAction => 'View';

  @override
  String get supplierAddTitle => 'Add a supplier';

  @override
  String get supplierAddSubtitle =>
      'The name of the shop or person you buy from, and the number to order on.';

  @override
  String get supplierNameLabel => 'Supplier name';

  @override
  String get supplierNameTooShort => 'Enter the supplier\'s name.';

  @override
  String get supplierNameAlreadyOnList =>
      'That supplier is already on the list.';

  @override
  String get supplierPhoneLabel => 'Phone number';

  @override
  String get supplierPhoneHelper => 'For ordering later. 07…, 01… or 254…';

  @override
  String get supplierPhoneInvalid =>
      'That is not a Kenyan number. Use 07…, 01…, +254… or 254…';

  @override
  String get supplierSaveAction => 'Save supplier';

  @override
  String supplierSaveFailed(Object message) {
    return '$message';
  }

  @override
  String get receiveVoidAction => 'Void delivery';

  @override
  String get receiveVoidTitle => 'Void this delivery?';

  @override
  String get receiveVoidMessage =>
      'The stock it brought goes back off the shelf, and its cost comes off the history. This cannot be undone.';

  @override
  String get receiveVoidConfirm => 'Void delivery';

  @override
  String get receiveVoided =>
      'The delivery was voided. The stock went back off the shelf.';

  @override
  String receiveVoidFailed(Object message) {
    return '$message';
  }

  @override
  String get receiveVoidedBy => 'Voided';

  @override
  String get transactionsReturnedBadge => 'Returned';

  @override
  String get transactionsPartlyReturnedBadge => 'Partly returned';

  @override
  String get returnTitle => 'Return items';

  @override
  String get returnHistoryLabel => 'Already returned';

  @override
  String get returnSubtitle =>
      'Choose what is coming back, say why, and choose how the money goes back.';

  @override
  String get returnReasonLabel => 'Why is it coming back?';

  @override
  String get returnReasonHint =>
      'For example: the customer changed their mind.';

  @override
  String get returnMethodLabel => 'How should the money go back?';

  @override
  String get returnMethodCash => 'Cash';

  @override
  String get returnMethodMpesa => 'M-Pesa';

  @override
  String get returnRefundLabel => 'Money to give back';

  @override
  String get returnConfirmAction => 'Give it back';

  @override
  String get returnNoLines => 'Choose at least one thing to give back.';

  @override
  String get returnReasonRequired => 'Say why it is coming back.';

  @override
  String get returnFailed =>
      'The return could not be recorded. Nothing has changed.';

  @override
  String get returnNoShiftOpen =>
      'Open a shift first, so the money can come out of the drawer.';

  @override
  String get returnUnverifiedPayment =>
      'That payment was never confirmed, so it cannot be given back yet.';

  @override
  String get returnMoreThanSold =>
      'More was returned than was sold on that line.';

  @override
  String get returnLineGone => 'That line is no longer on the sale.';

  @override
  String get returnLineAllReturned => 'All returned';

  @override
  String returnLineRemaining(Object qty) {
    return '$qty left';
  }

  @override
  String get returnRestockLabel => 'Put it back on the shelf';

  @override
  String get returnWriteOffLabel => 'Write it off (damaged or expired)';

  @override
  String get returnLessAction => 'Return less';

  @override
  String get returnMoreAction => 'Return more';

  @override
  String get returnDone => 'Returned. The money is on its way back.';

  @override
  String get analyticsShiftsSection => 'Shifts';

  @override
  String get analyticsShiftsCount => 'Shifts';

  @override
  String analyticsShiftsClosed(Object closed) {
    return '$closed closed';
  }

  @override
  String get analyticsShiftsExpected => 'Cash expected';

  @override
  String get analyticsShiftsCounted => 'Cash counted';

  @override
  String get analyticsNoShifts => 'No shifts in this period';

  @override
  String get analyticsNoShiftsHint =>
      'When a shift is opened and counted, it appears here with what the drawer should have held and what was actually in it.';

  @override
  String get loginChooseShopTitle => 'Which shop are you opening?';

  @override
  String loginChooseShopSubtitle(Object count) {
    return 'This phone has $count shops. Choose the one you are working in.';
  }

  @override
  String get loginChooseShopAction => 'Choose a different shop';

  @override
  String loginCurrentShopLabel(Object shop) {
    return 'Now signing in to $shop';
  }

  @override
  String get backToPinPadAction => 'Back to PIN pad';

  @override
  String get staffLoginTitle => 'Sign in as staff';

  @override
  String get staffUsernameLabel => 'Username';

  @override
  String get staffPasswordLabel => 'Password';

  @override
  String get loginWrongCredentials => 'Wrong username or password';

  @override
  String get loginNetworkError => 'Could not reach the shop server. Try again.';

  @override
  String get loginAccountAccessRevoked =>
      'Wasifu wa duka hili hauna ruhusa tena. Unganisha kwenye seva au wasiliana na msimamizi kabla ya kuingia.';

  @override
  String get permissionsTitle => 'Set up your till';

  @override
  String get permissionsSubtitle =>
      'These two let the till do its job. You can skip either one and change it later in Settings.';

  @override
  String get permissionsCameraTitle => 'Camera';

  @override
  String get permissionsCameraWhy =>
      'Scan barcodes with the handset camera, and photograph a product for its tile.';

  @override
  String get permissionsBluetoothTitle => 'Bluetooth';

  @override
  String get permissionsBluetoothWhy =>
      'Send receipts to a Bluetooth receipt printer.';

  @override
  String get permissionsAllow => 'Allow';

  @override
  String get permissionsAllowed => 'Allowed';

  @override
  String get permissionsOpenSettings => 'Open Settings';

  @override
  String get permissionsContinue => 'Continue';

  @override
  String get permissionsOptionalNote =>
      'None of these are required. A till with a barcode scanner and no camera can still sell everything.';

  @override
  String get permissionsMatrixTitle => 'Ruhusa';

  @override
  String get permissionsMatrixOwnerOnly =>
      'Mmiliki pekee anaweza kubadilisha ruhusa.';

  @override
  String get permissionsMatrixRolePermissions => 'Ruhusa za jukumu';

  @override
  String get permissionsMatrixManager => 'Msimamizi';

  @override
  String get permissionsMatrixCashier => 'Muuza bidhaa';

  @override
  String get permissionsMatrixStaffOverrides => 'Marekebisho ya wafanyakazi';

  @override
  String get permissionsMatrixStaffMember => 'Mfanyakazi';

  @override
  String get permissionsMatrixNoOverride => 'Hakuna marekebisho binafsi';

  @override
  String get permissionsMatrixIndividualOverride => 'Marekebisho binafsi';

  @override
  String get permissionsMatrixRoleDefault => 'Tumia ruhusa ya jukumu';

  @override
  String get permissionsMatrixReset => 'Rudisha ruhusa ya jukumu';

  @override
  String get permissionsMatrixAllow => 'Ruhusu';

  @override
  String get permissionsMatrixApproval => 'Idhini';

  @override
  String get permissionsMatrixDeny => 'Kataa';

  @override
  String get blackbeeSeedTitle => 'Ongeza bidhaa za BlackBee';

  @override
  String get blackbeeSeedAdded => 'Imeongezwa';

  @override
  String get blackbeeSeedPriceRequired =>
      'Bei ya ununuzi na ya kuuza inahitajika';

  @override
  String get incomingPaymentsTitle => 'M-Pesa inayoingia';

  @override
  String get incomingPaymentsManagerOnly =>
      'Msimamizi pekee anaweza kuona malipo yanayoingia.';

  @override
  String get incomingPaymentsUnclaimed => 'Hayajadaiwa';

  @override
  String get incomingPaymentsClaimed => 'Yamedaiwa';

  @override
  String get incomingPaymentsIgnored => 'Yamepuuzwa';

  @override
  String get incomingPaymentsDisputed => 'Yamepingwa';

  @override
  String get incomingPaymentsNewNotice =>
      'Malipo mapya ya M-Pesa ambayo hayajadaiwa yamepokelewa.';

  @override
  String get incomingPaymentsLoadFailed =>
      'Malipo yanayoingia hayakuweza kupakiwa.';

  @override
  String get incomingPaymentsSetAsideTitle => 'Weka malipo kando';

  @override
  String get incomingPaymentsReason => 'Sababu';

  @override
  String get incomingPaymentsSetAsideAction => 'Weka kando';

  @override
  String get incomingPaymentsEmpty => 'Hakuna malipo hapa.';

  @override
  String get incomingPaymentsSetAsideFailed =>
      'Malipo hayakuweza kuwekwa kando.';

  @override
  String onboardingImportedProducts(Object products) {
    return 'Imported $products products.';
  }

  @override
  String ownerLabelRequired(Object label) {
    return '$label is required';
  }

  @override
  String reportsShowingSales(Object length, Object unfilteredCount) {
    return 'Showing $length of $unfilteredCount sales.';
  }

  @override
  String reportsChange(Object amount) {
    return 'change $amount';
  }

  @override
  String reportsStaffName(Object amount, Object detail, Object staffName) {
    return '$staffName, $detail, $amount';
  }

  @override
  String reportsExpectedTill(Object amount) {
    return 'Expected in till $amount';
  }

  @override
  String taxVatRatePercent(Object vatRatePercent) {
    return '$vatRatePercent%';
  }

  @override
  String taxTaxpayerPIN(Object tin) {
    return 'Taxpayer PIN $tin';
  }

  @override
  String inventoryStockqtyStock(Object stockqty) {
    return '$stockqty in stock';
  }

  @override
  String inventoryNameStock(Object amount, Object name, Object stockqty) {
    return '$name, $amount, $stockqty in stock';
  }

  @override
  String inventoryBarcodeAlready(Object name) {
    return 'That barcode is already on $name.';
  }

  @override
  String inventoryEdit(Object name) {
    return 'Edit $name';
  }

  @override
  String inventoryBarcodeAlreadyUsedAnother(Object code) {
    return 'Barcode $code is already used by another product or variant.';
  }

  @override
  String inventoryBarcodeAlready2(Object code, Object name) {
    return 'Barcode $code is already on $name.';
  }

  @override
  String inventoryLabelMustNumberEmpty(Object label) {
    return '$label must be a number, or empty if not sold in portions';
  }

  @override
  String inventoryLabelMust0(Object label) {
    return '$label must be 0 or more';
  }

  @override
  String inventoryRemove(Object barcode) {
    return 'Remove $barcode';
  }

  @override
  String inventoryQuantity(Object quantity) {
    return '$quantity';
  }

  @override
  String dashboardGreetingAnonymous(Object greeting) {
    return '$greeting.';
  }

  @override
  String dashboardGreetingNamed(Object greeting, Object name) {
    return '$greeting, $name.';
  }

  @override
  String get dashboardScopeShop => 'the whole shop';

  @override
  String get dashboardScopeOwn => 'just you';

  @override
  String get dashboardGreetingMorning => 'Good morning';

  @override
  String get dashboardGreetingAfternoon => 'Good afternoon';

  @override
  String get dashboardGreetingEvening => 'Good evening';

  @override
  String get dashboardSalesByHour => 'Sales by hour';

  @override
  String dashboardPeakHourSpoken(Object amount, Object hour) {
    return 'Busiest at $hour, $amount.';
  }

  @override
  String get dashboardNoSalesTitle => 'No sales today';

  @override
  String get dashboardNoSalesTodayBody =>
      'That\'s normal if you haven\'t opened yet.';

  @override
  String get dashboardNoSalesFirstBody =>
      'Sales will appear here as soon as the first sale goes through the till.';

  @override
  String get liveStatusConnected => 'Live';

  @override
  String liveStatusUpdated(Object when) {
    return 'Updated $when';
  }

  @override
  String get liveStatusJustNow => 'just now';

  @override
  String liveStatusMinutes(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0 ago';
  }

  @override
  String liveStatusHours(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0 ago';
  }

  @override
  String get liveStatusConnecting => 'Connecting…';

  @override
  String get liveStatusReconnecting => 'Reconnecting…';

  @override
  String get dashboardAllClear => 'All clear';

  @override
  String analyticsTransactionCaption(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$_temp0';
  }

  @override
  String analyticsMarginCaption(Object margin) {
    return '$margin% margin';
  }

  @override
  String get analyticsAvgBasketCaption => 'per sale';

  @override
  String get analyticsSalesLabel => 'Sales';

  @override
  String analyticsTopProductsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products sold',
      one: '1 product sold',
    );
    return '$_temp0';
  }

  @override
  String get saleDetailsTitle => 'Sale details';

  @override
  String get saleDetailsWhen => 'When';

  @override
  String get saleDetailsWhere => 'Where';

  @override
  String get saleDetailsHow => 'How it was paid';

  @override
  String get saleDetailsWho => 'Who sold it';

  @override
  String get saleDetailsWhat => 'What was sold';

  @override
  String get saleDetailsNoItems => 'No items were recorded on this sale.';

  @override
  String saleDetailsReference(Object reference) {
    return 'Reference $reference';
  }

  @override
  String saleDetailsTendered(Object change, Object tendered) {
    return 'Tendered $tendered · change $change';
  }

  @override
  String saleDetailsQuantity(Object quantity) {
    return '$quantity ×';
  }

  @override
  String get transactionsTitle => 'Transactions';

  @override
  String transactionsSubtitle(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sales in the last 14 days',
      one: '1 sale in the last 14 days',
    );
    return '$_temp0';
  }

  @override
  String get transactionsEmptyTitle => 'No sales yet';

  @override
  String get transactionsEmptyMessage =>
      'Every sale rung up at this till is listed here, with who sold it.';

  @override
  String get transactionsEmptyOwnTitle => 'Nothing sold yet today';

  @override
  String get transactionsEmptyOwnMessage =>
      'You have not rung up any sales on this till yet. Sign in as a manager or owner to see the whole shop.';

  @override
  String get transactionsLoadFailed => 'That list could not be loaded.';

  @override
  String transactionsSoldBy(Object name) {
    return 'Sold by $name';
  }

  @override
  String transactionsAuditBy(Object name) {
    return 'Logged as $name';
  }

  @override
  String transactionsMethod(Object method) {
    return '$method';
  }

  @override
  String transactionsItemsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'Nothing',
    );
    return '$_temp0';
  }

  @override
  String transactionsMinutesAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: 'Just now',
    );
    return '$_temp0';
  }

  @override
  String transactionsHoursAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: 'An hour ago',
    );
    return '$_temp0';
  }

  @override
  String transactionsOn(Object day, Object month) {
    return '$day/$month';
  }

  @override
  String get dashboardTransactionsLabel => 'Transactions';

  @override
  String get analyticsTopProductsEmpty => 'Nothing sold in this period.';

  @override
  String get analyticsProfitLabel => 'Profit';

  @override
  String get analyticsCogsLabel => 'Gharama ya bidhaa zilizouzwa (COGS)';

  @override
  String get analyticsNetProfitLabel => 'Net profit';

  @override
  String get analyticsNetProfitCaption => 'After posted expenses';

  @override
  String get analyticsAvgBasketLabel => 'Avg basket';

  @override
  String analyticsSortedBy(Object direction, Object label) {
    return '$label, sorted $direction';
  }

  @override
  String analyticsNotSorted(Object label) {
    return '$label column, not sorted';
  }

  @override
  String get analyticsSortedAscending => 'ascending';

  @override
  String get analyticsSortedDescending => 'descending';

  @override
  String analyticsRowSpokenFull(Object margin, Object product, Object profit,
      Object revenue, Object units) {
    return '$product, $units units, $revenue revenue, $profit profit, $margin margin';
  }

  @override
  String analyticsRowSpokenCompact(Object margin, Object profit, Object units) {
    return '$units units · $profit profit · $margin margin';
  }

  @override
  String get analyticsTransactionsLabel => 'Transactions';

  @override
  String get analyticsPaymentMethodsSection => 'Payment methods';

  @override
  String get analyticsNothingTaken => 'Nothing taken in this period.';

  @override
  String get analyticsPaymentMixTotal => 'Total';

  @override
  String get analyticsPaymentMethodCash => 'Cash';

  @override
  String get analyticsPaymentMethodMpesa => 'M-Pesa';

  @override
  String get analyticsPaymentMethodMobileMoney => 'Mobile money';

  @override
  String get analyticsPaymentMethodCard => 'Card';

  @override
  String get analyticsPaymentMethodBankTransfer => 'Bank transfer';

  @override
  String analyticsPaymentRowSpoken(
      Object amount, num count, Object label, Object share) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sales',
      one: '1 sale',
    );
    return '$label, $share of takings, $amount across $_temp0';
  }

  @override
  String attentionItemsToFix(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to fix',
      one: '1 to fix',
    );
    return '$_temp0';
  }

  @override
  String attentionCountBadge(Object count) {
    return '$count';
  }

  @override
  String attentionSpoken(Object detail, Object label) {
    return '$label. $detail';
  }

  @override
  String get attentionSectionTitleNeedsAttention => 'Needs attention';

  @override
  String get attentionDismissAction => 'Dismiss';

  @override
  String attentionKraRefused(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count receipts',
      one: '1 receipt',
    );
    return 'KRA refused $_temp0';
  }

  @override
  String get attentionKraRefusedDetail =>
      'The shop details KRA is using need correcting.';

  @override
  String get attentionKraRefusedFixAction => 'Fix details';

  @override
  String get attentionKraRefusedRetryAction => 'Try again';

  @override
  String attentionKraPending(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count receipts',
      one: '1 receipt',
    );
    return 'Waiting on KRA for $_temp0';
  }

  @override
  String get attentionKraPendingDetail =>
      'These are recorded locally. They will issue on their own.';

  @override
  String get attentionKraRetryAction => 'Retry now';

  @override
  String get attentionKraRetryFailed =>
      'Could not reach KRA. The receipts stay queued and will go up on the next connection.';

  @override
  String attentionUnverifiedPayments(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0 not confirmed';
  }

  @override
  String get attentionUnverifiedPaymentsDetail =>
      'Taken while offline. Check each one against the till roll.';

  @override
  String attentionImportProblems(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows',
      one: '1 row',
    );
    return '$_temp0 failed to import';
  }

  @override
  String get attentionImportProblemsDetail =>
      'Fill in what the file was missing and they are imported.';

  @override
  String get attentionImportProblemsAction => 'Finish now';

  @override
  String get analyticsChartTitleSalesByDay => 'Sales by day';

  @override
  String get analyticsDrinksTitle => 'Drinks analytics';

  @override
  String get loginNoAccountsYetTitle => 'This till has no accounts yet';

  @override
  String reportsTransactionCaption(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$_temp0';
  }

  @override
  String get activityTitle => 'Activity';

  @override
  String activitySummary(num entries, num shops) {
    String _temp0 = intl.Intl.pluralLogic(
      shops,
      locale: localeName,
      other: 'maduka $shops',
      one: 'duka 1',
    );
    return '$_temp0, matukio $entries';
  }

  @override
  String get activityViewMerged => 'Everything';

  @override
  String get activityViewByShop => 'By shop';

  @override
  String get activityEmptyTitle => 'No activity yet';

  @override
  String get activityEmptyMessage =>
      'Mabadiliko muhimu na matukio ya usalama ya kuingia kwa wafanyakazi yataonekana hapa kwa kila duka kwenye simu hii.';

  @override
  String get activityLoadFailed =>
      'Could not read the activity log for your shops.';

  @override
  String get activityShopEmpty => 'Nothing yet in this shop.';

  @override
  String get activityShopUnreadable => 'Unreadable';

  @override
  String get activityShopUnreadableDetail =>
      'This shop\'s activity log could not be read on this phone. Its changes are still recorded; the log simply cannot be shown here.';

  @override
  String get activityProductCreated => 'Product added';

  @override
  String get activityProductUpdated => 'Product changed';

  @override
  String get activityBarcodeAdded => 'Barcode added';

  @override
  String get activityBarcodeRemoved => 'Barcode removed';

  @override
  String get activityBarcodeKindChanged => 'Barcode label changed';

  @override
  String get activityStockAdjusted => 'Stock adjusted';

  @override
  String get activitySaleRecorded => 'Sale recorded';

  @override
  String get activityServingSold => 'Serving sold';

  @override
  String get activityStaffAdded => 'Staff added';

  @override
  String get activityStaffRemoved => 'Staff removed';

  @override
  String get activityStaffPinReset => 'PIN reset';

  @override
  String get activityStaffLoginSucceeded => 'Mfanyakazi ameingia';

  @override
  String get activityStaffLoginDenied => 'Kuingia kwa mfanyakazi kumekataliwa';

  @override
  String get activityStaffLoginLocked =>
      'Kuingia kwa mfanyakazi kumezuiwa kwa muda';

  @override
  String get activityPaymentChanged => 'Payment method changed';

  @override
  String get activityPrinterPaired => 'Printer paired';

  @override
  String get activityPrinterSaved => 'Printer settings saved';

  @override
  String get activityTaxChanged => 'Tax settings changed';

  @override
  String get activitySyncChanged => 'Backup sync settings changed';

  @override
  String get activityBackupExported => 'Backup exported';

  @override
  String get activityBackupRestored => 'Backup restored';

  @override
  String get activityBackupErased => 'Backup erased';

  @override
  String get activityShopSwitched => 'Switched shop';

  @override
  String get activityShopCreated => 'Shop created';

  @override
  String get activityShiftOpened => 'Shift opened';

  @override
  String get activityShiftClosed => 'Shift closed';

  @override
  String get activityIdentityLinked => 'Online account linked';

  @override
  String get activityProductPhotoSet => 'Product photo added';

  @override
  String get activityProductPhotoRemoved => 'Product photo removed';

  @override
  String get activityOwnerPinReset => 'Owner PIN reset';

  @override
  String get activityAccountDeleted => 'Account deleted and data erased';

  @override
  String get activityVariantAdded => 'Variant added';

  @override
  String get activityVariantUpdated => 'Variant changed';

  @override
  String get activityVariantRemoved => 'Variant removed';

  @override
  String reportsStaffRowSpoken(
      num count, Object name, Object profit, Object total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$name, $_temp0, taking $total, profit $profit';
  }

  @override
  String get portfolioTitle => 'All shops';

  @override
  String get portfolioOpenAction => 'How all my shops are doing';

  @override
  String get portfolioRangeWeek => '7 days';

  @override
  String get portfolioRangeLabel => 'Date range';

  @override
  String get portfolioRangeCurrent => 'current range';

  @override
  String get portfolioRangeMonth => '30 days';

  @override
  String get portfolioRangeQuarter => '90 days';

  @override
  String get portfolioSharedTitle => 'Who\'s taking what';

  @override
  String get portfolioShopsTitle => 'Shops';

  @override
  String get portfolioTotalRevenue => 'Total takings';

  @override
  String get portfolioProfit => 'Profit';

  @override
  String get portfolioTransactions => 'Sales';

  @override
  String get portfolioAvgBasket => 'Avg basket';

  @override
  String portfolioTopShop(Object amount, Object shop) {
    return 'Busiest: $shop at $amount';
  }

  @override
  String get portfolioEmptyTitle => 'No shops to report yet';

  @override
  String get portfolioEmptyMessage =>
      'Add a shop on this device, or check the internet connection and try again.';

  @override
  String get portfolioFailureMessage =>
      'Couldn\'t load the shop figures. This view needs a connection.';

  @override
  String portfolioShopRowSpoken(
      num count, Object profit, Object revenue, Object share, Object shop) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$shop, $revenue takings, $profit profit, $_temp0, $share of all shops';
  }

  @override
  String get portfolioShopDetails => 'Maelezo ya duka';

  @override
  String portfolioRevenueShare(Object share) {
    return '$share ya mapato yote';
  }

  @override
  String get portfolioRevenueShareLabel => 'Sehemu ya mapato';

  @override
  String get portfolioShiftsTitle => 'Zamu';

  @override
  String get portfolioTopPaymentMethod => 'Njia kuu ya malipo';

  @override
  String get portfolioFinancialDetails => 'Maelezo ya kifedha';

  @override
  String get portfolioOperatingExpenses => 'Gharama za uendeshaji';

  @override
  String get portfolioNetProfit => 'Faida halisi';

  @override
  String get portfolioNetCashFlow => 'Mtiririko halisi wa pesa';

  @override
  String get portfolioReceivablesChange => 'Mabadiliko ya madeni ya wateja';

  @override
  String get portfolioPayablesChange => 'Mabadiliko ya madeni kwa wasambazaji';

  @override
  String get portfolioStockValue => 'Thamani ya hisa';

  @override
  String get portfolioFinancialDataIncomplete =>
      'Maelezo ya kifedha hayajakamilika kwa baadhi ya maduka';

  @override
  String portfolioRank(Object rank) {
    return 'Nafasi $rank';
  }

  @override
  String get productSizeLabelKilogram => 'How many litres the tank holds (ml)';

  @override
  String get productUnitKilogram => 'Tank (kg)';

  @override
  String get productUnitPack => 'Pekee paketi';

  @override
  String get productUnitCarton => 'Pekee karton';

  @override
  String get variantUnitKilogram => 'Tank (kg)';

  @override
  String get tankFormTitle => 'Add a tank';

  @override
  String get tankFormSubtitle =>
      'A tank is a big container you pour drinks from. It can hold beer, soda or anything else you sell by the cup. Write what is in it and how you sell it. You can add as many tanks as you want.';

  @override
  String get tankFieldName => 'What is in the tank?';

  @override
  String get tankFieldNameHint =>
      'Write the name of the drink. For example: Tusker.';

  @override
  String get tankFieldCapacityL => 'How much the tank holds (litres)';

  @override
  String get tankFieldCapacityLHint =>
      'Write a number. A big drum holds 50 litres — write 50.';

  @override
  String get tankFieldTankCount => 'How many full tanks you have now';

  @override
  String get tankFieldTankCountHint =>
      'Write a number, like 1 or 2. Use 0 if the delivery has not arrived yet.';

  @override
  String get tankFieldTankCost => 'What one full tank cost you (KSh)';

  @override
  String get tankFieldTankCostHint =>
      'The money you paid for the whole tank. We use it to work out the profit on every cup.';

  @override
  String get tankCapacityInvalid =>
      'Write how much the tank holds. Only numbers, like 50.';

  @override
  String get tankCountRequired =>
      'Write how many tanks you have. Use 0 if none have arrived yet.';

  @override
  String get tankNameRequired => 'Write what is in the tank.';

  @override
  String get tankAddAction => 'Save this tank';

  @override
  String get tankPriceInvalid =>
      'Write what one full tank cost you. Only numbers.';

  @override
  String get tankSaveFailed =>
      'That tank could not be saved. Your numbers are still here — try again.';

  @override
  String get tankAddEntry => 'Add a tank';

  @override
  String get tankServingsTitle => 'How do you sell it?';

  @override
  String get tankServingsHint =>
      'Write each cup you sell. For example a small cup and a big cup.';

  @override
  String tankServingLabel(Object n) {
    return 'Cup $n';
  }

  @override
  String get tankFieldServingName => 'What do you call it?';

  @override
  String get tankFieldServingNameHint => 'For example: Small cup, Big cup.';

  @override
  String get tankFieldServingMl => 'How much is in one cup (ml)';

  @override
  String get tankFieldServingMlHint =>
      'For example: 330. Leave it empty if you do not know.';

  @override
  String get tankFieldServingPrice => 'Price for one cup (KSh)';

  @override
  String get tankFieldServingPriceHint => 'What you sell one cup for.';

  @override
  String get tankServingAdd => 'Add another cup';

  @override
  String get tankServingRemove => 'Remove this cup';

  @override
  String get tankServingNameRequired => 'Write what you call this cup.';

  @override
  String get tankServingPriceInvalid =>
      'Write the price for one cup. Only numbers.';

  @override
  String get tankServingSizeInvalid =>
      'Write how much is in one cup, or leave it empty.';

  @override
  String get tankServingTooBig => 'That serving is bigger than the tank.';

  @override
  String get tankServingMinOne => 'Write at least one cup you sell.';

  @override
  String tankCreated(Object name) {
    return '$name is added. You can now sell it in the cups you set.';
  }

  @override
  String get tankRegisterTitle => 'Hisa ya matenki';

  @override
  String get tankRegisterSubtitle =>
      'Mifereji yote na kazi yao, na ambayo bado ni baki kila mfereji.';

  @override
  String get tankRegisterTanks => 'Matenki';

  @override
  String get tankRegisterTanksLower => 'matenki';

  @override
  String get tankRegisterCapacity => 'Uwezo';

  @override
  String get tankRegisterInvested => 'Uwekezaji';

  @override
  String get tankRegisterRemaining => 'Baki';

  @override
  String tankRegisterNeedingAttention(Object count) {
    return 'Mifereji $count hiviinifu';
  }

  @override
  String get tankRegisterSection => 'Matenki';

  @override
  String get tankRegisterEmptyTitle => 'Hakuna matenki tena';

  @override
  String get tankRegisterEmptyMessage =>
      'Ongeza mfereji wa kwanza. Mfereji ni kifundo unachopinda vinywaji kila kikombe.';

  @override
  String get tankDetailSubtitle =>
      'Uwezo, uwekezaji, ambayo bado ni baki — na vitendo tatu: pokea, angalia, historia.';

  @override
  String get tankActionReceive => 'Pokea / ongeza stock';

  @override
  String get tankActionMeasure => 'Rejesta ukubwa';

  @override
  String get tankActionHistory => 'Angalia historia';

  @override
  String get tankActionViewAll => 'Ona zote';

  @override
  String get tankDetailActivity => 'Serikali ya mfereji';

  @override
  String get tankDetailMeasuredRemaining => 'Baki iliyopimwa';

  @override
  String get tankDetailCapacity => 'Uwezo';

  @override
  String get tankDetailCapacityDetail => 'Kiasi cha mfereji';

  @override
  String get tankDetailInvested => 'Uwekezaji';

  @override
  String get tankDetailInvestedDetail => 'Gharama ya stock iliyo sehemu';

  @override
  String get tankDetailSales => 'Mauzo';

  @override
  String get tankDetailSalesDetail => 'Kiasi cha vinywaji vilivyopindwa';

  @override
  String tankDetailLastMeasured(Object date) {
    return 'Ilipimwa $date';
  }

  @override
  String get tankActionViewDetails => 'Tazama maelezo';

  @override
  String get tankRegisterSold => 'Ilionekana jumla';

  @override
  String get dashboardLooseGoods => 'Mambo yaliyopandishwa';

  @override
  String get dashboardLooseGoodsRemaining => 'mpaka kuweka faida';

  @override
  String get dashboardLooseGoodsSold => 'Ulitajumla';

  @override
  String get dashboardLooseGoodsViewDetails => 'Tazama maelezo';

  @override
  String get tankStatusActive => 'Inaendeshwa';

  @override
  String get tankStatusHealthy => 'Nzuri';

  @override
  String get tankStatusLow => 'Chini';

  @override
  String get tankStatusCritical => 'Mwelekeo';

  @override
  String get actionTryAgain => 'Try again';

  @override
  String get actionBack => 'Back';

  @override
  String get actionSkip => 'Skip';

  @override
  String get actionSendCopy => 'Send a copy';

  @override
  String get loginWhoAreYou => 'Who are you?';

  @override
  String get supportMarkResolved => 'Mark as solved';

  @override
  String get analyticsReorderInInventory => 'Ask for more in Stock';

  @override
  String get reportsShiftAndTillSection => 'Money in the till';

  @override
  String inventoryWhichVariant(Object name) {
    return 'Which size of $name?';
  }

  @override
  String inventoryRemoveConfirm(Object name) {
    return 'Remove $name?';
  }

  @override
  String get servingAllInCart => 'Everything left is already in the cart';

  @override
  String servingFractionLeft(Object count) {
    return 'Only $count of a bottle is left';
  }

  @override
  String sellAllVariantInCart(Object name) {
    return 'All of $name is already in the cart.';
  }

  @override
  String sellNoVariantLeft(Object name) {
    return 'There is no $name left. Take some out of the cart first.';
  }

  @override
  String sellNotEnoughForShot(Object name) {
    return 'There is not enough $name left for another cup. Take some out of the cart first.';
  }

  @override
  String sellNotEnoughLeft(Object name) {
    return 'There is not enough $name left. Take some out of the cart first.';
  }

  @override
  String shotNoVolume(Object name) {
    return '$name has no size written, so a cup cannot be taken from it';
  }

  @override
  String shotNoneLeft(Object name) {
    return 'There is no $name left';
  }

  @override
  String get servingNoSize =>
      'This serving has no size, so the container will not go down when you sell it';

  @override
  String servingTooBig(Object ml) {
    return 'This serving is bigger than the container ($ml ml)';
  }

  @override
  String shotCountLeft(Object count) {
    return '$count cups left in the container';
  }

  @override
  String get reportsPrinterOffPairFirst =>
      'Printing is switched off. Join a printer in Settings first.';

  @override
  String get reportsPrinterOff => 'Printing is switched off.';

  @override
  String get reportsSendingToPrinter => 'Sending the receipt to the printer…';

  @override
  String get reportsReceiptReprinted => 'The receipt printed again.';

  @override
  String reportsPrintFailedWith(Object advice) {
    return 'Could not print. $advice';
  }

  @override
  String get reportsNoSalesByCashier =>
      'Nothing on this till was sold by that person.';

  @override
  String get reportsCashierReportWaiting =>
      'Once a shift is opened and a sale is rung up, this report has something to show.';

  @override
  String get shiftNeedsStaffEntry =>
      'A shift needs a worker. Add yourself in Settings, then open the shift again.';

  @override
  String sellTileStockCountLow(Object quantity) {
    return '$quantity in stock · running low';
  }

  @override
  String get sellNoStockLeft => 'There is none left';

  @override
  String get portionFullLabel => 'Full';

  @override
  String get portionHalfLabel => 'Half';

  @override
  String get portionQuarterLabel => 'Quarter';

  @override
  String get supportStatusOpen => 'Open';

  @override
  String get supportStatusInProgress => 'Being worked on';

  @override
  String get supportStatusResolved => 'Done';

  @override
  String get reportsNoSalesTitle => 'No sales written yet';

  @override
  String get reportsOpenTillReport => 'Open the till report';

  @override
  String get reportsClearSearch => 'Clear the search';

  @override
  String get dashboardCouldNotLoad => 'Could not read today\'s numbers.';

  @override
  String get dashboardStillWorksDetail =>
      'The till still works. Pull to try again, or look at the data in Settings.';

  @override
  String get analyticsReportingPeriod => 'Shown for';

  @override
  String get analyticsCustomRangeHelp => 'Chagua hadi siku 366';

  @override
  String get analyticsNothingToCompare => 'nothing to compare against';

  @override
  String get analyticsNoChange => 'no change';

  @override
  String portfolioShiftsCounted(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shifts counted',
      one: '1 shift counted',
    );
    return '$_temp0';
  }

  @override
  String portfolioShiftsOpenNow(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open now',
      one: '1 open now',
    );
    return '$_temp0';
  }

  @override
  String portfolioDrawerShort(Object amount) {
    return 'drawer short $amount';
  }

  @override
  String portfolioDrawerOver(Object amount) {
    return 'drawer over $amount';
  }

  @override
  String get portfolioShiftsNone => 'no shifts yet';

  @override
  String get sellOutOfStockHint => 'Tap to see why it cannot be sold';

  @override
  String get sellNoPriceSetYet =>
      'This item has no price and no cup to sell by yet. Set a price in Stock.';

  @override
  String get loginNotInThisShop =>
      'That person is not in this shop. Pick the shop they work in.';

  @override
  String get analyticsMarginLabel => 'Margin';

  @override
  String get inventoryRepackAction => 'Fungasha upya bidhaa';

  @override
  String get inventoryRepackTitle => 'Fungasha upya bidhaa';

  @override
  String get inventoryRepackSourceProduct => 'Bidhaa ya chanzo';

  @override
  String get inventoryRepackSourceQuantity => 'Kiasi kilichotumika';

  @override
  String get inventoryRepackSourceHelp => 'Kwa mfano, kilo 10 za sukari nyingi';

  @override
  String get inventoryRepackOutputProduct => 'Bidhaa inayotengenezwa';

  @override
  String get inventoryRepackOutputQuantity => 'Kiasi kilichotengenezwa';

  @override
  String get inventoryRepackOutputHelp => 'Kwa mfano, pakiti 20 za gramu 500';

  @override
  String get inventoryRepackCancel => 'Ghairi';

  @override
  String get inventoryRepackRecord => 'Rekodi ufungashaji';

  @override
  String get inventoryRepackSaved =>
      'Ufungashaji umerekodiwa. Usawazishaji utajumuisha mizunguko yote miwili.';

  @override
  String get inventoryRepackInsufficientStock =>
      'Huwezi kutumia bidhaa nyingi kuliko zilizo kwenye hisa.';

  @override
  String get inventoryRepackFailed => 'Ufungashaji haukuweza kurekodiwa.';

  @override
  String get drinksAnalyticsTitle => 'Uendeshaji wa vinywaji';

  @override
  String get drinksAnalyticsLitresSold => 'Lita zilizouzwa';

  @override
  String get drinksAnalyticsPourSales => 'Mauzo ya vipimo';

  @override
  String get drinksAnalyticsMeasuredLines => 'Vipimo vilivyouzwa';

  @override
  String get drinksAnalyticsOpenTabs => 'Tabs zilizo wazi';

  @override
  String get drinksAnalyticsTankBalance => 'Salio la matenki';

  @override
  String get drinksAnalyticsWaste => 'Upotevu/mwagiko';

  @override
  String get drinksAnalyticsDipVariance => 'Tofauti ya dip';

  @override
  String get drinksAnalyticsDipBelow => 'chini ya matarajio';

  @override
  String get drinksAnalyticsDipAbove => 'juu ya matarajio';

  @override
  String get drinksAnalyticsNoTankData =>
      'Hakuna salio la tanki lililorekodiwa';

  @override
  String drinksAnalyticsLitres(Object amount) {
    return '$amount L';
  }

  @override
  String get dashboardNetSalesToday => 'Mauzo ya leo';

  @override
  String get dashboardPeriodToday => 'Leo';

  @override
  String get dashboardVersusPreviousDay => '12.8% compared with previous day';

  @override
  String get dashboardSupportingMetrics => 'Mtaa wa sawa';

  @override
  String get dashboardBeverageStock => 'Hisa ya vinywaji';

  @override
  String get dashboardViewAll => 'Ona zote';

  @override
  String get dashboardTankInventory => 'Hisa ya matenki';

  @override
  String get dashboardPackagedBeverages => 'Vinywaji vipakete';

  @override
  String get dashboardPackagedDetail => 'Bobilu, kannu na hisa nyingine';

  @override
  String get dashboardMeasuredServings => 'Vipimo';

  @override
  String get dashboardMeasuredDetail => 'Ukubwa wa kipimo na mipango ya kupima';

  @override
  String dashboardCurrentBusiness(Object shopName) {
    return 'Biashara ya sasa — $shopName';
  }

  @override
  String get dashboardCurrentBusinessLabel => 'Biashara ya sasa';

  @override
  String get dashboardSellAction => 'Anza mauzo';

  @override
  String get dashboardQuickActions => 'Quick actions';

  @override
  String get dashboardInventory => 'Inventory';

  @override
  String get dashboardShiftAction => 'Shift';

  @override
  String get dashboardStockOverview => 'Muhtasari wa hisa';

  @override
  String dashboardStockAvailability(int available, int total) {
    return 'Bidhaa zenye hisa: $available kati ya $total';
  }

  @override
  String get dashboardTotalProducts => 'Bidhaa zote';

  @override
  String get dashboardLowStockCount => 'Bidhaa hasi';

  @override
  String get dashboardOutOfStockCount => 'Bidhaa haipo';

  @override
  String get dashboardStockValue => 'Thamani ya hisa';

  @override
  String get dashboardQuickAddProduct => 'Ongeza bidhaa';

  @override
  String get dashboardQuickReceiveStock => 'Pokea hisa';

  @override
  String get dashboardQuickStocktake => 'Angalia hisa';

  @override
  String get sellRecentlySold => 'Viliyouzwa hivi karibuni';

  @override
  String get sellFrequentlySold => 'Vinavyouzwa mara nyingi';

  @override
  String get inventorySearchProducts => 'Bafadhili bidhaa';

  @override
  String get inventoryFilterAll => 'Bidhaa zote';

  @override
  String get inventoryFilterCounted => 'Bidhaa ya kiasi';

  @override
  String get inventoryFilterMeasured => 'Bidhaa ya ukota';

  @override
  String get inventoryFilterLow => 'Hiasi chini';

  @override
  String get inventoryFilterOut => 'Haipo';

  @override
  String get inventoryUnitEach => 'ila';

  @override
  String get inventoryUnitKilogram => 'kg';

  @override
  String get inventoryUnitLitre => 'litre';

  @override
  String get inventoryUnitPack => 'pack';

  @override
  String get inventoryUnitCarton => 'carton';

  @override
  String get inventoryProductDetail => 'Product detail';

  @override
  String get inventoryProductInformation => 'Taarifa za bidhaa';

  @override
  String get inventoryProductLoadFailed =>
      'Maelezo ya bidhaa hayakuweza kupakiwa. Jaribu tena.';

  @override
  String get inventoryAvailableStock => 'Bidhaa zilizopo';

  @override
  String get inventoryReservedStock => 'Bidhaa zilizohifadhiwa';

  @override
  String get inventoryStockNotTracked => 'Hisa haifuatiliwi';

  @override
  String get inventoryTracked => 'Inafuatiliwa';

  @override
  String get inventoryCostPrice => 'Gharama za kuunga';

  @override
  String get inventorySellingPrice => 'Gharama ya kuuza';

  @override
  String get inventoryReorderLevel => 'Kiwango cha kuongeza';

  @override
  String get inventoryStockValue => 'Thamani ya hisa';

  @override
  String get inventoryLinkedCostGroupBalance =>
      'Salio la kundi la gharama lililounganishwa';

  @override
  String get inventoryStockMovement => 'Unganisho wa hisa';

  @override
  String get inventoryNoMovement => 'Hakuna mzunguko wa hisa ya hivi';

  @override
  String get inventorySalesPerformance => 'Ufikiaji wa uuzaji';

  @override
  String inventoryUnitsSold(Object count) {
    return '$count vya kiasi vliyuuziwa';
  }

  @override
  String get inventoryRevenue => 'Mapato';

  @override
  String get openDashboardGreeting => 'Karibu tena';

  @override
  String get openDashboardScopeShop => 'Duka yote';

  @override
  String get openDashboardScopeOwn => 'Mwenendo wako';

  @override
  String get openDashboardFinancialOverview => 'Muhtasari wa fedha';

  @override
  String get openDashboardRevenue => 'Mapato';

  @override
  String get openDashboardNetProfit => 'Faida yote';

  @override
  String get openDashboardCashPosition => 'Hali ya pesa';

  @override
  String get openDashboardReceivables => 'Watu wanaolipia';

  @override
  String get openDashboardProfit => 'Faida';

  @override
  String get openDashboardNotInProfitYet => 'Hajasidi faida tena';

  @override
  String get openDashboardBreakEven => 'Isipofaa isipunguu';

  @override
  String get openDashboardSurplus => 'Ziada';

  @override
  String get openDashboardShortfall => 'Ukosa';

  @override
  String get openDashboardOwedToYou => 'Watu wanaolipia';

  @override
  String get openDashboardYouOwe => 'Unalipia';

  @override
  String get openDashboardOperationalOverview => 'Muhtasari wa kazi';

  @override
  String get openDashboardCostGroups => 'Kundi la gharama';

  @override
  String get openDashboardRecordSale => 'Rekodi uuzaji';

  @override
  String get openDashboardRecordPayment => 'Rekodi malipo';

  @override
  String get openDashboardNewCostGroup => 'Kundi la gharama mpya';

  @override
  String get openDashboardRecentActivity => 'Shughuli hivi karibuni';

  @override
  String get openDashboardViewAll => 'Tangulia zote';

  @override
  String get openDashboardGoodMorning => 'Bwakia asubuhi';

  @override
  String get openDashboardGoodAfternoon => 'Bwakia mchana';

  @override
  String get openDashboardGoodEvening => 'Bwakia jioni';

  @override
  String get openCostGroupsTitle => 'Kundi za gharama';

  @override
  String get openCostGroupFormTitle => 'Kundi la gharama mpya';

  @override
  String get openCostGroupDetailTitle => 'Muhtasari wa kundi la gharama';

  @override
  String get openReceivablesTitle => 'Watu wanaolipia';

  @override
  String get openCostGroupsSubtitle =>
      'Gharama zilizokusanywa zinazorejeshwa kupitia mauzo';

  @override
  String get openCostGroupsNewGroup => 'Kundi la gharama mpya';

  @override
  String get openCostGroupsInvested => 'Ilivunajiwa';

  @override
  String get openCostGroupsRecovered => 'Ilipigwa mkato';

  @override
  String get openCostGroupsProfit => 'Faida';

  @override
  String get openCostGroupsWrittenOff => 'Imeondolewa';

  @override
  String get openCostGroupsRemaining => 'Baki';

  @override
  String get openCostGroupsHasRemaining => 'Haiwezekanishiwa';

  @override
  String get openCostGroupsFullyAllocated => 'Imewekwa mkato';

  @override
  String get openCostGroupsNoGroups => 'Hakuna kundi la gharama hivi';

  @override
  String get openCostGroupsNoGroupsSubtitle =>
      'Unda kundi la gharama ili kufuatilia gharama zinazorejeshwa kupitia mauzo.';

  @override
  String get openCostGroupsLoading => 'Inapakia kundi la gharama';

  @override
  String get openCostGroupsLoadingSubtitle =>
      'Subiri kidogo kundi la gharama zinakuatwa.';

  @override
  String get openCostGroupsLoadFailed =>
      'Makundi ya gharama hayakuweza kupakiwa. Angalia hifadhi yako na ujaribu tena.';

  @override
  String get openCostGroupsRetry => 'Jaribu tena';

  @override
  String get openCostGroupDetailLoadFailed =>
      'This cost group could not be loaded. Check your storage and try again.';

  @override
  String get openCostGroupDetailRetry => 'Try again';

  @override
  String get openCostGroupDetailLinkedItems => 'Linked items';

  @override
  String get openCostGroupDetailNoLinkedItems =>
      'No stock items are linked to this group yet. Link an item when adding or editing it.';

  @override
  String get openCostGroupDetailNoProductsForReload =>
      'Link a stock item to this group before reloading its stock.';

  @override
  String get openCostGroupDetailReloaded =>
      'Bidhaa zimeongezwa kwenye hisa kwa mafanikio.';

  @override
  String get openCostGroupDetailReloadFailed =>
      'Hisa hazikuweza kuongezwa. Kagua bidhaa na ujaribu tena.';

  @override
  String get openCostGroupDetailNotFound => 'Kundi la gharama haijapatikana';

  @override
  String get openCostGroupDetailNoNote => 'Hakuna takwimu';

  @override
  String get openCostGroupDetailInvestment => 'Uwekezaji';

  @override
  String get openCostGroupDetailInitialInvestment => 'Uwekezaji wa awali';

  @override
  String get openCostGroupDetailAllocated => 'Imewekwa mkato';

  @override
  String get openCostGroupDetailRemaining => 'Baki';

  @override
  String get openCostGroupDetailHasRemaining => 'Haiwezekanishiwa';

  @override
  String get openCostGroupDetailFullyAllocated => 'Imewekwa mkato kabisa';

  @override
  String get openCostGroupDetailMovementHistory => 'Historia ya mzunguko';

  @override
  String get openCostGroupDetailNoMovements => 'Hakuna mzunguko hivi';

  @override
  String get openCostGroupDetailEntry => 'Eneo';

  @override
  String get openReceivablesSubtitle => 'Pesa wateja wanaolipia biashara';

  @override
  String get openReceivablesTotalOutstanding => 'Kiasi kilichopatikana jumla';

  @override
  String get openReceivablesCustomersOwed => 'Wateja wanaolipiwa';

  @override
  String get openReceivablesCustomers => 'Wateja wenye saldo';

  @override
  String get openReceivablesOutstanding => 'Kiasi kilipatika';

  @override
  String get openReceivablesOldestUnpaid => 'La zamani lisilo lipwa';

  @override
  String get openReceivablesNoOutstanding => 'Hakuna salio kilipatika';

  @override
  String get openReceivablesNoOutstandingSubtitle => 'Wateja wote wamelepea.';

  @override
  String get openReceivablesLoading => 'Inapakia malipo ya mwisho';

  @override
  String get openReceivablesLoadingSubtitle =>
      'Subiri kidogo malipo ya mwisho yanaulizwa.';

  @override
  String get openAnalyticsFinancialPerformance => 'Ufikiaji wa fedha';

  @override
  String get openAnalyticsNetProfit => 'Faida yote';

  @override
  String get openAnalyticsCashPosition => 'Hali ya pesa';

  @override
  String get openAnalyticsPooledCosts => 'Gharama zilipangwa';

  @override
  String get openAnalyticsReceivables => 'Watu wanaolipia';

  @override
  String get shiftStartTitle => 'Fungua mfuasi';

  @override
  String get shiftStartSubtitle => 'Hakuna mfuasi uliopangwa';

  @override
  String shiftStartPurpose(Object purpose) {
    return 'Unahitaji mfuasi uliopangwa ili $purpose.';
  }

  @override
  String get shiftStartNeedDrawer =>
      'Pesa ya roho hushuka kwenye mfuasi, mfuasi haitakuwa uliofungwa kwanza.';

  @override
  String get shiftStartOpenShift => 'Floati ya pembejeo';

  @override
  String get shiftStartStartShift => 'Funga mfuasi';

  @override
  String get fashionDashboardSellAction => 'Uuza';

  @override
  String get fashionDashboardAddProduct => 'Ongeza fungu';

  @override
  String get fashionDashboardReceiveStock => 'Pokea hisa';

  @override
  String get fashionDashboardCreateReserve => 'Funga hifadhi';

  @override
  String get fashionDashboardViewCatalogue => 'Angalia katalo';

  @override
  String get fashionDashboardLowStockVariants => 'Hiasi zisipo';

  @override
  String get fashionDashboardReserves => 'Hifadhi';

  @override
  String get fashionDashboardReservesOpen => 'Hifadhi zote';

  @override
  String get fashionDashboardReservesAwaitingPayment => 'Malipo yasubiri';

  @override
  String get fashionDashboardReservesReady => 'Tayari kwa kuwa chukua';

  @override
  String get fashionDashboardViewAll => 'Angalia zote';

  @override
  String get fashionCatalogueTitle => 'Katalo';

  @override
  String get fashionCatalogueSubtitle => 'Fungu na hiasi zake';

  @override
  String get fashionCatalogueAddStyle => 'Ongeza fungu';

  @override
  String get fashionCatalogueSearch => 'Bafadhili fungu';

  @override
  String get fashionCatalogueSearchHint => 'Anwa au SKU';

  @override
  String get fashionCatalogueNoStyles => 'Hakuna fungu hivi';

  @override
  String get fashionCatalogueNoStylesSubtitle =>
      'Ongeza fungu ili kuanziana katalo.';

  @override
  String get fashionCatalogueLoading => 'Inapakia katalo';

  @override
  String get fashionCatalogueLoadingSubtitle =>
      'Subiri kidogo fungu zinakuatwa.';

  @override
  String get fashionProductDetailTitle => 'Muhtasari wa fungu';

  @override
  String get fashionProductDetailNotFound => 'Fungu haijapatikana';

  @override
  String get fashionProductDetailVariants => 'Hiasi';

  @override
  String get fashionProductDetailNoVariants => 'Hakuna hiasi hivi';

  @override
  String get fashionProductDetailTotalStock => 'Hisa jumla';

  @override
  String get fashionProductDetailLowStock => 'Hiasi zisipo';

  @override
  String get fashionProductDetailEditStyle => 'Hariri fungu';

  @override
  String get fashionProductDetailEditVariant => 'Hariri hiasi';

  @override
  String get fashionProductFormAddStyle => 'Ongeza fungu';

  @override
  String get fashionProductFormEditStyle => 'Hariri fungu';

  @override
  String get fashionProductFormAddStyleSubtitle =>
      'Unda fungu na hiasi za uzigo/rangi.';

  @override
  String get fashionProductFormEditStyleSubtitle =>
      'Badiliza jina, kategori na hiasi za fungu.';

  @override
  String get fashionProductFormProductInfo => 'Muhtasari wa bidhaa';

  @override
  String get fashionProductFormStyleName => 'Jina la fungu';

  @override
  String get fashionProductFormStyleNameRequired => 'Peana jina la fungu';

  @override
  String get fashionProductFormCategory => 'Kategoria';

  @override
  String get fashionProductFormBrand => 'Yombo';

  @override
  String get fashionProductFormDescription => 'Elezo';

  @override
  String get fashionProductFormVariants => 'Hiasi';

  @override
  String get fashionProductFormAddVariant => 'Ongeza hiasi';

  @override
  String get fashionProductFormVariantName => 'Jina la hiasi';

  @override
  String get fashionProductFormSize => 'Uzigo';

  @override
  String get fashionProductFormColour => 'Rangi';

  @override
  String get fashionProductFormSKU => 'SKU';

  @override
  String get fashionProductFormBarcode => 'Barcode';

  @override
  String get fashionProductFormStock => 'Hisa ya awali';

  @override
  String get fashionProductFormSellPrice => 'Gharama ya kuuza';

  @override
  String get fashionProductFormCostPrice => 'Gharama ya kuunga';

  @override
  String get fashionProductFormReorderLevel => 'Kiwango cha kuongeza';

  @override
  String get reserveScreenTitle => 'Hifadhi';

  @override
  String get reserveScreenSubtitle =>
      'Funga hiasi, pokea uleketa, chukua kiapo kabisa';

  @override
  String get reserveNewReserve => 'Hifadhi mpya';

  @override
  String get reserveCustomer => 'Mteja';

  @override
  String get reserveStyle => 'Fungu';

  @override
  String get reserveVariant => 'Hiasi';

  @override
  String get reserveQuantity => 'Kiasi';

  @override
  String get reserveDeposit => 'Uleketa (KES)';

  @override
  String get reservePaymentMethod => 'Nguzo ya malipo';

  @override
  String get reserveReference => 'Nambari ya mambo';

  @override
  String get reserveDueDays => 'Siku za malipo';

  @override
  String get reserveCreate => 'Unda hifadhi';

  @override
  String get reserveReservations => 'Magazi';

  @override
  String get reserveNoReserves => 'Hakuna hifadhi hivi';

  @override
  String get reserveCustomerLabel => 'Mteja';

  @override
  String get reserveDue => 'Inapigwa';

  @override
  String get reservePaid => 'Lipwa';

  @override
  String get fashionAnalyticsFinancialPerformance => 'Ufikiaji wa fedha';

  @override
  String get fashionAnalyticsNetProfit => 'Faida yote';

  @override
  String get fashionAnalyticsStockValue => 'Thamani ya hisa';

  @override
  String get fashionAnalyticsLowStockVariants => 'Hiasi zisipo';

  @override
  String get fashionAnalyticsOutOfStock => 'Haipo';

  @override
  String get exchangeFindSaleTitle => 'Pata uuzaji kubadiliwa';

  @override
  String get exchangeReturnLinesTitle => 'Chagua kinachorudi';

  @override
  String get exchangeReplacementTitle => 'Chagua mabadiliko';

  @override
  String get exchangeConfirmTitle => 'Thibitisha kubadiliko';

  @override
  String get exchangeSearchLabel => 'Tafuta mauzo';

  @override
  String get exchangeSearchHint => 'Resepi, mtu, taraji, au mteja';

  @override
  String get exchangeNoSalesFound => 'Hakuna mauzo yaliyokumbuka';

  @override
  String get exchangeStartOver => 'Zingatia tena';

  @override
  String get exchangeTotal => 'Jumla';

  @override
  String get exchangeReturning => 'Kurudi kutoka kiuzaji';

  @override
  String get exchangeReturnTotal => 'Thamani ya kurudi';

  @override
  String get exchangeSold => 'Uliuziwa';

  @override
  String get exchangeAvailable => 'inayopatikana kuwasilisha tena';

  @override
  String get exchangeLess => 'Rudisha kidogo';

  @override
  String get exchangeMore => 'Rudisha zaidi';

  @override
  String get exchangeRestock => 'Rudi kwenye taka';

  @override
  String get exchangeWriteOff => 'Rudi';

  @override
  String get exchangeChooseReplacement => 'Chagua hiasi za mabadiliko';

  @override
  String get exchangeReplacementTotal => 'Thamani ya mabadiliko';

  @override
  String get exchangeNoReplacements =>
      'Ongeza hiasi ya mabadiliko angalau moja';

  @override
  String get exchangeReview => 'Angalia kubadiliko';

  @override
  String get exchangeReturned => 'Vilivorudi';

  @override
  String get exchangeDifference => 'Tofauti';

  @override
  String get exchangeCommit => 'Thibitisha kubadiliko';

  @override
  String get exchangeNoLines => 'Kiuzaji hiki haina mstari inayorudishiwa';

  @override
  String get moreSwitchBusinessProfile => 'Badilisha wasifu wa biashara';

  @override
  String get moreFashionReserves => 'Hifadhi za mitindo';

  @override
  String get moreExchanges => 'Mabadilishano';

  @override
  String get moreOpenBusinessRecord => 'Rekodi ya biashara wazi';

  @override
  String get moreOpenBusinessRecordSubtitle =>
      'Hifadhi, mauzo na pesa ya mmiliki';

  @override
  String get moreReportsExports => 'Ripoti na usafirishaji';

  @override
  String get moreHelp => 'Msaada';

  @override
  String get tankRegisterHistory => 'Historia';

  @override
  String get tankRegisterTankInventory => 'Hifadhi ya vinywaji';

  @override
  String get tankRegisterPackagedBeverages => 'Vinywaji vilivyopakwa';

  @override
  String get tankRegisterMeasuredServings => 'Matoleo yaliyopimwa';

  @override
  String get tankDetailStockReceived => 'Stoki iliyopokelewa';

  @override
  String get tankDetailMeasuredSales => 'Mauzo yaliyopimwa';

  @override
  String get crossShopSaleNoLongerOnTill =>
      'Uuzaji huu haupo tena kwenye tilia.';

  @override
  String get crossShopClose => 'Funga';

  @override
  String get crossShopCouldNotLoadSale => 'Haikuweza kupakia uuzaji huu.';

  @override
  String get crossShopAllShopsActivity => 'Shughuli za maduka yote';

  @override
  String get crossShopCouldNotReadActivity =>
      'Haikuweza kusoma shughuli. Vuta ili kujaribu tena.';

  @override
  String get crossShopNoMatchingActivity => 'Hakuna shughuli inayolingana.';

  @override
  String get crossShopLoadMoreActivity => 'Pakia shughuli zaidi';

  @override
  String get expensesVoidExpenseTitle => 'Futa gharama?';

  @override
  String get expensesVoidExpenseBody =>
      'Hii inahifadhi rekodi lakini inaiondoa kwenye jumla.';

  @override
  String get expensesCancel => 'Ghairi';

  @override
  String get expensesVoid => 'Futa';

  @override
  String get helpTitle => 'Msaada';

  @override
  String get cashControlTillCash => 'Pesa ya tilia';

  @override
  String get cashControlOtherFunds => 'Fedha nyingine';

  @override
  String get cashControlPayLater => 'Lipa baadaye';

  @override
  String get cashControlCash => 'Pesa taslimu';

  @override
  String get cashControlMpesa => 'M-Pesa';

  @override
  String get cashControlBankTransfer => 'Uhamisho wa benki';

  @override
  String get cashControlRecordPayment => 'Rekodi malipo';

  @override
  String get productDrilldownCouldNotLoad =>
      'Haikuweza kupakia uchanganuzi wa bidhaa.';

  @override
  String get productDrilldownDetailForPeriod =>
      'Maelezo ya bidhaa kwa kipindi kilichochaguliwa';

  @override
  String get productDrilldownWhoSellsIt => 'Nani anauza';

  @override
  String get productDrilldownHowCustomersPay => 'Jinsi wateja wanavyolipa';

  @override
  String get productDrilldownWhenItSells => 'Linapouzwa';

  @override
  String get productDrilldownBoughtTogether => 'Linanunuliwa pamoja';

  @override
  String get productDrilldownStockTimeline => 'Mfuatano wa stoki';

  @override
  String get productDrilldownPriceCostHistory => 'Historia ya bei na gharama';

  @override
  String get productDrilldownTransactionsContaining =>
      'Miamala inayojumuisha bidhaa hii';

  @override
  String get productDrilldownProductSale => 'Uuzaji wa bidhaa';

  @override
  String get productDrilldownClose => 'Funga';

  @override
  String get productDrilldownCouldNotLoadRemoteSale =>
      'Haikuweza kupakia uuzaji huu wa mbali.';

  @override
  String get productDrilldownSaleNoLongerOnTill =>
      'Uuzaji huu haupo tena kwenye tilia.';

  @override
  String get ownerSetupCouldNotOpenDocument => 'Haikuweza kufungua hati';

  @override
  String get ownerSetupAgreeTerms => 'Nakubali Masharti ya Huduma';

  @override
  String get ownerSetupAgreePrivacy => 'Nakubali Sera ya Faragha';

  @override
  String get profileFormAddDrink => 'Ongeza kinywaji';

  @override
  String get profileFormBottle => 'Chupa';

  @override
  String get profileFormCrate => 'Kasha';

  @override
  String get profileFormKeg => 'Kegi';

  @override
  String get profileFormShot => 'Shoti';

  @override
  String get profileFormSingleBottle => 'Chupa moja';

  @override
  String get profileFormCrateOfBottles => 'Kasha la chupa';

  @override
  String get profileFormCarton => 'Kartoni';

  @override
  String get profileFormCancel => 'Ghairi';

  @override
  String get profileFormSave => 'Hifadhi';

  @override
  String get profileFormAddProduct => 'Ongeza bidhaa';

  @override
  String get dukaFormTitle => 'Ongeza bidhaa za kupima';

  @override
  String get dukaFormSubtitle =>
      'Weka kiasi cha hisa na namna unavyouza bidhaa hii.';

  @override
  String get dukaFieldProductName => 'Jina la bidhaa';

  @override
  String get dukaFieldProductNameHint => 'Andika jina la bidhaa.';

  @override
  String get dukaFieldEach => 'Kila moja';

  @override
  String get dukaFieldContainerAmount => 'Uzito wa kifungashio kizima (kg)';

  @override
  String get dukaFieldContainerAmountHint =>
      'Andika uzito kwa kilo, kwa mfano 10 kwa mfuko wa kilo 10.';

  @override
  String get dukaFieldContainerCost => 'Gharama ya kifungashio kizima (KSh)';

  @override
  String get dukaFieldContainerCostHint =>
      'Andika kiasi ulicholipa kwa kifungashio kizima.';

  @override
  String get dukaFieldContainerCount => 'Vifungashio kamili vilivyopo';

  @override
  String get dukaFieldContainerCountHint =>
      'Andika idadi ya vifungashio kamili. Tumia 0 ikiwa hisa bado haijafika.';

  @override
  String get dukaServingsTitle => 'Vipimo';

  @override
  String get dukaServingsHint =>
      'Ongeza kila namna unavyouza bidhaa hii, kama kipimo kidogo au kikubwa.';

  @override
  String dukaServingLabel(Object n) {
    return 'Kipimo $n';
  }

  @override
  String get dukaServingRemove => 'Ondoa kipimo hiki';

  @override
  String get dukaServingAdd => 'Ongeza kipimo';

  @override
  String get dukaServingName => 'Jina la kipimo';

  @override
  String get dukaServingNameHint => 'Kwa mfano: Kipimo kidogo, Kipimo kikubwa.';

  @override
  String get dukaServingAmount => 'Uzito kwa kipimo (g)';

  @override
  String get dukaServingAmountHint =>
      'Andika uzito kwa gramu, kwa mfano 500. Acha wazi ikiwa hupimi.';

  @override
  String get dukaServingPrice => 'Bei ya kipimo (KSh)';

  @override
  String get dukaServingPriceHint => 'Andika bei unayotoza kwa kipimo kimoja.';

  @override
  String get dukaNameRequired => 'Andika jina la bidhaa.';

  @override
  String get dukaContainerAmountInvalid =>
      'Andika uzito wa kifungashio kizima kwa nambari pekee.';

  @override
  String get dukaContainerCountRequired =>
      'Andika idadi ya vifungashio kamili. Tumia 0 ikiwa hakuna kilichofika.';

  @override
  String get dukaContainerCostInvalid =>
      'Andika gharama ya kifungashio kizima kwa nambari pekee.';

  @override
  String get dukaServingRequired =>
      'Ongeza angalau namna moja ya kuuza bidhaa hii.';

  @override
  String get dukaServingNameRequired => 'Andika jina la kipimo hiki.';

  @override
  String get dukaServingPriceInvalid =>
      'Andika bei ya kipimo kwa nambari pekee.';

  @override
  String get dukaServingAmountInvalid =>
      'Andika uzito sahihi wa kipimo, au acha wazi.';

  @override
  String get dukaServingTooLarge =>
      'Uzito wa kipimo hauwezi kuzidi kifungashio kizima.';

  @override
  String dukaProductCreated(Object name) {
    return 'Bidhaa ya $name imeongezwa. Sasa unaweza kuiuza kwa vipimo ulivyoweka.';
  }

  @override
  String get dukaSaveFailed =>
      'Bidhaa hii haikuweza kuhifadhiwa. Ulichoweka bado kipo — jaribu tena.';

  @override
  String get dukaSaveProduct => 'Hifadhi bidhaa';

  @override
  String get profileFormEach => 'Kila mmoja';

  @override
  String get profileFormKilogram => 'Kilogramu';

  @override
  String get profileFormLitre => 'Lita';

  @override
  String get profileFormPack => 'Pakiti';

  @override
  String get profileFormTrackVariants => 'Fuatilia hiasi (saizi/rangi)';

  @override
  String get profileFormAddFashionStyle => 'Ongeza mtindo wa mitindo';

  @override
  String get profileFormVariants => 'Hiasi';

  @override
  String get profileFormAddVariant => 'Ongeza hiasco';

  @override
  String get profileFormAddItemOrService => 'Ongeza bidhaa au huduma';

  @override
  String get profileFormTrackStock => 'Fuatilia stoki';

  @override
  String get receiveStockNeedsReview => 'Inahitaji ukaguzi';

  @override
  String get receiveStockVerified => 'Imethibitishwa';

  @override
  String get receiveStockValidException => 'Kiasi halali';

  @override
  String get receiveStockUnmatched => 'Haijaoanishwa';

  @override
  String get staffLoginChooseShop => 'Chagua duka';

  @override
  String get staffLoginCancel => 'Ghairi';

  @override
  String get stocktakeEnterAllCounts => 'Ingiza kila hesabu kabla ya kutumia';

  @override
  String get stocktakeCancel => 'Ghairi';

  @override
  String get stocktakeSave => 'Hifadhi';

  @override
  String get stocktakeBlindCount => 'Hesabu ya siri';

  @override
  String get stocktakeHideExpected =>
      'Ficha kiasi kinachotarajiwa wakati wa kuhesabu';

  @override
  String get stocktakeFreezeCounted => 'Ganda bidhaa zilizohesabiwa';

  @override
  String get stocktakeBlockSales => 'Zuia mauzo ya bidhaa katika hesabu hii';

  @override
  String get stocktakeTankDip => 'Kupima tanki';

  @override
  String get stocktakeStart => 'Anza stocktake';

  @override
  String get stocktakeRecent => 'Stocktake za hivi karibuni';

  @override
  String get stocktakeApply => 'Tumia stocktake';

  @override
  String get termDrinksProduct => 'Drink';

  @override
  String get termDrinksProductPlural => 'Drinks';

  @override
  String get termDrinksSale => 'Sale';

  @override
  String get termDrinksStock => 'Bar stock';

  @override
  String get termDrinksPrimaryAction => 'Start sale';

  @override
  String get termDukaProduct => 'Product';

  @override
  String get termDukaProductPlural => 'Products';

  @override
  String get termDukaSale => 'Sale';

  @override
  String get termDukaStock => 'Stock';

  @override
  String get termDukaPrimaryAction => 'Start sale';

  @override
  String get termFashionProduct => 'Style';

  @override
  String get termFashionProductPlural => 'Styles';

  @override
  String get termFashionSale => 'Sale';

  @override
  String get termFashionStock => 'Catalogue';

  @override
  String get termFashionPrimaryAction => 'Start sale';

  @override
  String get termOpenProduct => 'Item or service';

  @override
  String get termOpenProductPlural => 'Items and services';

  @override
  String get termOpenSale => 'Record';

  @override
  String get termOpenStock => 'Optional stock';

  @override
  String get termOpenPrimaryAction => 'Record sale';

  @override
  String get settingsCashierPayoutApprovalLimit => 'Limu ya malipo ya kabla';

  @override
  String get settingsDiscountsPriceOverrides => 'Ubakaji na mabadiliko ya bei';

  @override
  String get settingsSetupMpesaPayHero => 'Sanidi M-Pesa kupitia PayHero';

  @override
  String get settingsMpesaTill => 'Till ya M-Pesa';

  @override
  String get settingsMpesaPaybill => 'M-Pesa Paybill (Lipa na M-Pesa)';

  @override
  String get settingsSaveChannel => 'Hifadhi njia';

  @override
  String get settingsCouldNotOpenDocument => 'Haikuweza kufungua hati';

  @override
  String get settingsTermsOfService => 'Masharti ya Huduma';

  @override
  String get settingsPrivacyPolicy => 'Sera ya Faragha';

  @override
  String get settingsDrawerConnector => 'Megandiko';

  @override
  String get settingsPulseTiming => 'Muda wa pulu';

  @override
  String get settingsPulseTimingSubtitle =>
      'Badilisha ikiwa tu kifuniko cha pamoja kinahitaji';

  @override
  String get settingsEnableDiscounts => 'Weka ubakaji';

  @override
  String get settingsRequireReason => 'Inahitaki sababu';

  @override
  String get settingsAllowDiscountsBelowCost =>
      'Ichukuze ubakaji chini ya gharama';

  @override
  String get settingsIncomingMpesaPayments => 'Malipo ya M-Pesa yenye kuingia';

  @override
  String get settingsOpenSyncCenter => 'Funga Kituo cha Usawazishaji';

  @override
  String get settingsBackupAllShopData => 'Hifadhi data yote ya duka';

  @override
  String get settingsFullBackupDisclosure =>
      'Hifadhi rudufu kamili inajumuisha rekodi zote za duka zilizohifadhiwa, pamoja na Maelezo ya biashara. Mtu yeyote aliye na faili na kaulisiri yake anaweza kurejesha data hiyo.';

  @override
  String get settingsRestoreAllShopData => 'Rudisha data yote ya duka';

  @override
  String get settingsUploadPortableCloudCopy =>
      'Pakua nakili ya mawimbi ya wingu';

  @override
  String get settingsRestoreLatestCloudCopy =>
      'Rudisha nakili ya mwisho ya mawimbi';

  @override
  String get settingsSeedBlackbeeProducts => 'Zao za BlackBee';

  @override
  String get settingsAddVariant => 'Ongeza hiasco';

  @override
  String get settingsCancel => 'Ghairi';

  @override
  String get settingsSave => 'Hifadhi';

  @override
  String get settingsPin1 => 'Pini 1';

  @override
  String get settingsPin2 => 'Pini 2';

  @override
  String get settingsSaveButton => 'Hifadhi';

  @override
  String get reportsDone => 'Funga';

  @override
  String get reportsCupSales => 'Mauzo ya bakuli';

  @override
  String get reportsTopMovers => 'Vifaa vya kuanza';

  @override
  String get reportsPdfReport => 'Ripoti ya PDF';

  @override
  String get reportsEncryptedSalesExport => 'Faili ya mauzo iliyosimbwa';

  @override
  String get reportsReadableWorkbook => 'Kitabu cha biashara (.xlsx)';

  @override
  String get reportsChooseSections => 'Chagua sehemu za ripoti';

  @override
  String get reportsSectionsHint =>
      'Chagua sehemu zitakazojumuishwa katika faili zote mbili.';

  @override
  String get reportsExportSelected => 'Hamisha sehemu zilizochaguliwa';

  @override
  String get reportsSectionSummary => 'Muhtasari wa kifedha';

  @override
  String get reportsSectionDaily => 'Mauzo ya kila siku na mwenendo';

  @override
  String get reportsSectionProducts => 'Bidhaa';

  @override
  String get reportsSectionStaff => 'Mauzo kwa mhudumu';

  @override
  String get reportsSectionPayments => 'Malipo yaliyothibitishwa';

  @override
  String get reportsSectionShifts => 'Ripoti za kufunga zamu';

  @override
  String get reportsSectionDrawer => 'Shughuli za droo';

  @override
  String get reportsSectionAudit => 'Rekodi ya ukaguzi ya kifaa';

  @override
  String get reportsTabOverview => 'Muhtasari';

  @override
  String get reportsTabSales => 'Mauzo';

  @override
  String get reportsTabProducts => 'Bidhaa';

  @override
  String get reportsTabPayments => 'Malipo';

  @override
  String get reportsTabTeamAndTill => 'Timu na droo';

  @override
  String get reportsTransactionsByDay => 'Miamala kwa siku';

  @override
  String get reportsTransactionsByDayHint =>
      'Idadi ya mauzo yaliyorekodiwa kila siku, si thamani ya mauzo.';

  @override
  String get reportsDailyValues => 'Tazama takwimu za kila siku';

  @override
  String get reportsDate => 'Tarehe';

  @override
  String get reportsNoProductBreakdown =>
      'Hakuna muhtasari wa bidhaa unaopatikana kwa kipindi hiki.';

  @override
  String get reportsCashierFilterHint =>
      'Chuja mauzo na shughuli za droo kwa mhudumu';

  @override
  String get reportsExport => 'Hamisha ripoti';

  @override
  String get reportsPeriod => 'Muda';

  @override
  String reportsRangeDays(int days) {
    return 'Siku $days zilizopita';
  }

  @override
  String get reportsRangeYear => 'Mwaka uliopita';

  @override
  String get reportsRangeCustom => 'Tarehe maalum';

  @override
  String reportsSelectedPeriod(Object start, Object end) {
    return 'Kipindi: $start – $end';
  }

  @override
  String get reportsOverviewHeroTitle => 'Mapokezi halisi';

  @override
  String get reportsNetReceiptsBasis =>
      'Mauzo ghafi ukiondoa marejesho; yanajumuisha VAT.';

  @override
  String get reportsTrendSectionTitle => 'Mwenendo wa mauzo';

  @override
  String get reportsTrendNetReceipts => 'Mapokezi halisi';

  @override
  String get reportsTrendGrossProfit => 'Faida ghafi';

  @override
  String get reportsTrendTransactions => 'Miamala';

  @override
  String get reportsTrendHint =>
      'Chagua mapokezi halisi, faida ghafi au idadi ya mauzo. Marejesho yanaweza kufanya mapokezi halisi yawe hasi. Gusa nukta ili kuchuja mauzo.';

  @override
  String get reportsTrendValues => 'Tazama thamani za mwenendo';

  @override
  String get reportsGrossProfit => 'Faida ghafi';

  @override
  String get reportsGrossProfitBasis =>
      'Baada ya gharama za bidhaa zilizouzwa na marejesho';

  @override
  String get reportsNetProfit => 'Faida halisi';

  @override
  String reportsPostedExpenses(String amount) {
    return 'Gharama zilizorekodiwa: $amount';
  }

  @override
  String get reportsSaleReceipts => 'Risiti za mauzo';

  @override
  String get reportsAverageReceipt => 'Wastani wa risiti';

  @override
  String get reportsAverageReceiptBasis =>
      'Wastani wa risiti za mauzo ya awali';

  @override
  String get reportsRefunds => 'Marejesho';

  @override
  String get reportsRefundsBasis => 'Yaliyotolewa katika kipindi hiki';

  @override
  String get reportsNetMargin => 'Asilimia ya faida halisi';

  @override
  String get reportsNetMarginBasis =>
      'Faida halisi ikigawanywa kwa mapokezi halisi';

  @override
  String reportsPeriodChange(String change) {
    return '$change ikilinganishwa na kipindi kilichopita';
  }

  @override
  String reportsPreviousPeriodValue(String start, String end, String amount) {
    return 'Kipindi kilichotangulia ($start – $end): $amount';
  }

  @override
  String get reportsComparisonUnavailable =>
      'Ulinganisho na kipindi kilichotangulia haupatikani';

  @override
  String reportsViewSalesForPeriod(String period) {
    return 'Tazama mauzo ya $period';
  }

  @override
  String reportsSalesPeriodFilter(String period) {
    return 'Yaliyochujwa kwa $period';
  }

  @override
  String get reportsClearDateFilter => 'Ondoa kichujio cha tarehe';

  @override
  String get reportsNoSalesForFilters =>
      'Hakuna mauzo yanayolingana na vichujio vya tarehe, mhudumu, malipo na bidhaa.';

  @override
  String get reportsCashierFilterLabel => 'Mhudumu';

  @override
  String get reportsAllCashiers => 'Wahudumu wote';

  @override
  String get reportsPaymentFilterLabel => 'Njia ya malipo';

  @override
  String get reportsAllPaymentMethods => 'Njia zote za malipo';

  @override
  String get reportsProductFilterLabel => 'Bidhaa';

  @override
  String get reportsAllProducts => 'Bidhaa zote';

  @override
  String get reportsActiveFilters => 'Vichujio vinavyotumika';

  @override
  String get reportsResetFilters => 'Ondoa vichujio vyote';

  @override
  String reportsTrendSummary(
      String metric, String total, String peak, String peakValue) {
    return 'Katika kipindi hiki, $metric zilikuwa $total. Kipindi chenye thamani ya juu zaidi: $peak ($peakValue).';
  }

  @override
  String get reportsTrendSummaryEmpty =>
      'Hakuna shughuli iliyorekodiwa katika kipindi hiki.';

  @override
  String get reportsProductSortLabel => 'Panga bidhaa kwa';

  @override
  String get reportsSortByRevenue => 'Mapato';

  @override
  String get reportsSortByUnits => 'Idadi ya bidhaa';

  @override
  String get reportsSortByProfit => 'Faida';

  @override
  String get reportsProductColumn => 'Bidhaa';

  @override
  String get reportsUnitsSold => 'Idadi';

  @override
  String get reportsProductRevenue => 'Mapato halisi';

  @override
  String get reportsProductProfit => 'Faida ghafi';

  @override
  String get reportsProductContribution => 'Sehemu ya mapato';

  @override
  String get reportsProductContributionBasis =>
      'Sehemu ya mapato halisi ya bidhaa zilizoonyeshwa; marejesho yameondolewa.';

  @override
  String get reportsPaymentBreakdownTitle => 'Njia za malipo';

  @override
  String get reportsPaymentsBasis =>
      'Kiasi cha malipo yaliyothibitishwa kabla ya marejesho. Asilimia ni sehemu ya malipo yaliyothibitishwa katika kipindi hiki.';

  @override
  String get reportsPaymentAmount => 'Kiasi kilichopokelewa';

  @override
  String get reportsPaymentShare => 'Asilimia';

  @override
  String get reportsPaymentTransactions => 'Miamala';

  @override
  String get reportsSplitPayment => 'Malipo ya sehemu';

  @override
  String get reportsNoPayments =>
      'Hakuna malipo yaliyothibitishwa katika kipindi hiki.';

  @override
  String get reportsTeamSales => 'Mauzo';

  @override
  String get reportsTeamProfit => 'Faida';

  @override
  String get reportsTeamTransactions => 'Miamala';

  @override
  String get reportsTeamAverageReceipt => 'Wastani wa risiti';

  @override
  String get reportsStaffComparisonBasis =>
      'Mauzo na faida zinatokana na risiti za awali; marejesho yanaonyeshwa kando kwenye muhtasari.';

  @override
  String reportsStaffComparisonSpoken(
      String name, int count, String sales, String profit, String average) {
    return '$name, miamala $count, mauzo $sales, faida $profit, wastani wa risiti $average';
  }

  @override
  String get reportsViewReconciliation => 'Tazama upatanisho';

  @override
  String get reportsReconciliationDetails => 'Upatanisho wa zamu';

  @override
  String get reportsExpectedCash => 'Fedha iliyotarajiwa';

  @override
  String get reportsCountedCash => 'Fedha iliyohesabiwa';

  @override
  String get reportsVariance => 'Tofauti ya droo';

  @override
  String reportsReconciliationRecordedAt(String date) {
    return 'Imerekodiwa $date';
  }

  @override
  String get reportsNoReconciliationDetails => 'Zamu hii haijapatanishwa.';

  @override
  String get reportsReconciliationHistoryTitle => 'Historia ya hesabu';

  @override
  String get reportsShiftOpen => 'Bado wazi';

  @override
  String get reportsShiftNotReconciled => 'Haijapatanishwa';

  @override
  String get reportsShiftBalanced => 'Imesawazishwa';

  @override
  String get reportsShiftShort => 'Pungufu';

  @override
  String get reportsShiftOver => 'Ziada';

  @override
  String get reportsIncompleteWarning =>
      'Baadhi ya sehemu za ripoti hazikupakiwa. Takwimu zinaweza kuwa pungufu; onyesha upya ili kujaribu tena.';

  @override
  String get reportsReconciledFinancialStatement =>
      'Huduma ya kifedha iliyosawazisha';

  @override
  String get reportsDirectCost => 'Gharama ya moja kwa moja (COGS)';

  @override
  String get reportsOperatingExpenses => 'Gharama za uendeshaji';

  @override
  String get reportsZReport => 'Ripoti Z';

  @override
  String get transactionsAll => 'Yote';

  @override
  String get exchangeRecorded =>
      'Ufuasho #\$exchangeId imerekodi — kurudi na mabadilishano yameshatikishwa.';

  @override
  String get exchangeAddReplacement => 'Ongeza hiasco ya kubadili';

  @override
  String get exchangeCancel => 'Ghairi';

  @override
  String get exchangeAdd => 'Ongeza';

  @override
  String get exchangeVariantNotFound => 'Hiasco haijapatikana';

  @override
  String get exchangeInsufficientStock => 'Sio sawa stoki';

  @override
  String get exchangeFailed => 'Kushindani: \$e';

  @override
  String get cancel => 'Cancel';

  @override
  String get closeShift => 'Close shift';

  @override
  String get done => 'Done';

  @override
  String get heldSalesRemain => 'Held sales remain';

  @override
  String get keepShiftOpen => 'Keep shift open';

  @override
  String get livePreviewNoReportNumberIsUsed =>
      'Live preview · no report number is used';

  @override
  String get open => 'Open';

  @override
  String get openDrawer => 'Open drawer';

  @override
  String get xReportPreview => 'X report preview';

  @override
  String get add => 'Add';

  @override
  String get addMoreProducts => 'Add more products';

  @override
  String get apply => 'Apply';

  @override
  String get attachACustomerToThisHeldSale =>
      'Attach a customer to this held sale?';

  @override
  String get chooseCustomer => 'Choose customer';

  @override
  String get costNotRecordedProfitMayBeOverstated =>
      'Cost not recorded; profit may be overstated.';

  @override
  String get couldnTCompleteTheSaleCheckStockAndTryAgain =>
      'Mauzo hayakukamilika. Kagua akiba ya bidhaa na gharama yake, kisha ujaribu tena.';

  @override
  String get firstTenderRemainingIsPaidByTheSecondTender =>
      'First tender · remaining is paid by the second tender';

  @override
  String get holdSale => 'Hold sale';

  @override
  String get incomingPayment => 'Incoming payment';

  @override
  String get isThisANewProductAddCostPrice =>
      'Is this a new product? Add cost price';

  @override
  String get keepHeldSale => 'Keep held sale';

  @override
  String get mPesaPaidToTill => 'M-Pesa paid to till';

  @override
  String get noCustomer => 'No customer';

  @override
  String get noHeldSales => 'No held sales';

  @override
  String get noReason => 'No reason';

  @override
  String get noneNew => 'None / new';

  @override
  String get orderDiscount => 'Order discount';

  @override
  String get paymentCouldNotBeStartedCheckYourConnectionAndTryAgain =>
      'Payment could not be started. Check your connection and try again.';

  @override
  String get paymentSucceededLocalRecordingFailedContactSupportBeforeReconcilingReports =>
      'Payment succeeded. Local recording failed — contact support before reconciling reports.';

  @override
  String get pricesChanged => 'Prices changed';

  @override
  String get printReceipt => 'Print receipt';

  @override
  String get quickSale => 'Quick sale';

  @override
  String get quickSaleRecorded => 'Mauzo ya haraka yamerekodiwa.';

  @override
  String get quickSaleCreditCustomer => 'Customer on account';

  @override
  String get quickSaleCreditCustomerHint => 'Select customer';

  @override
  String get quickSaleLinkPool => 'Link to cost group / bale (optional)';

  @override
  String get quickSalePaymentMethod => 'Payment method';

  @override
  String get quickSalePaymentCredit => 'credit (tab)';

  @override
  String get quickSaleProduct => 'Product (optional)';

  @override
  String get quickSaleProductName => 'Product name (optional)';

  @override
  String get quickSaleUnit => 'Unit (optional)';

  @override
  String get quickSaleAmount => 'Amount (KES)';

  @override
  String get quickSaleReference => 'Reference (optional)';

  @override
  String get quickSaleSelectCustomer => 'Select customer';

  @override
  String get bulkPurchase => 'Record bulk purchase';

  @override
  String get bulkPurchaseBale => 'Bale';

  @override
  String get bulkPurchaseLot => 'Lot';

  @override
  String get bulkPurchaseRollingStock => 'Rolling stock';

  @override
  String get bulkPurchaseName => 'Bale / bulk name';

  @override
  String get bulkPurchaseTotalCost => 'Total cost (KES)';

  @override
  String get bulkPurchasePaidFrom => 'Paid from';

  @override
  String get bulkPurchaseTillCash => 'Till cash';

  @override
  String get bulkPurchaseOther => 'Other';

  @override
  String get bulkPurchaseCredit => 'Credit';

  @override
  String get bulkPurchaseNote => 'Note (optional)';

  @override
  String get reorderLevel => 'Reorder level';

  @override
  String get reorderLevelHelper => 'Alert when stock drops to this level';

  @override
  String get creditOverLimit => 'Credit limit exceeded';

  @override
  String get creditTab => 'Credit (tab)';

  @override
  String get recordSaleAmount => 'Record sale amount';

  @override
  String get save => 'Save';

  @override
  String get sell => 'Sell';

  @override
  String get sellShot => 'Sell shot';

  @override
  String get sharePdf => 'Share PDF';

  @override
  String get shareReceipt => 'Share receipt';

  @override
  String get skip => 'Skip';

  @override
  String get splitPayment => 'Split payment';

  @override
  String get tendersMustEqualTheTotal => 'Tenders must equal the total.';

  @override
  String get useCurrentPrices => 'Use current prices';

  @override
  String get heldSales => 'Held sales';

  @override
  String get company => 'Company';

  @override
  String get inProgress => 'In progress';

  @override
  String get individual => 'Individual';

  @override
  String get needsReview => 'Needs review';

  @override
  String get nonVatLite => 'Non-VAT Lite';

  @override
  String get notStarted => 'Not started';

  @override
  String get oscu => 'OSCU';

  @override
  String get onboarded => 'Onboarded';

  @override
  String get onlineEclient => 'Online / eClient';

  @override
  String get other => 'Other';

  @override
  String get partnership => 'Partnership';

  @override
  String get registeredObligations => 'Registered obligations';

  @override
  String get saveMapping => 'Save mapping';

  @override
  String get soleProprietor => 'Sole proprietor';

  @override
  String get taxEntityAndOutletMapping => 'Tax entity and outlet mapping';

  @override
  String get vscu => 'VSCU';

  @override
  String get addPack => 'Add pack';

  @override
  String get addPackOrCarton => 'Add pack or carton';

  @override
  String get assignABarcodeBeforePrintingItsLabel =>
      'Assign a barcode before printing its label.';

  @override
  String get assignInternalBarcode => 'Assign internal barcode';

  @override
  String get createRepack => 'Create & repack';

  @override
  String get each => 'Each';

  @override
  String get kilogram => 'Kilogram';

  @override
  String get litre => 'Litre';

  @override
  String get looseGoods => 'Loose goods';

  @override
  String get noPacksYetAddACaseCartonOrBundleBarcode =>
      'No packs yet. Add a case, carton or bundle barcode.';

  @override
  String get packsAndCartons => 'Packs and cartons';

  @override
  String get print => 'Print';

  @override
  String get printBarcodeLabel => 'Print barcode label';

  @override
  String get printBarcodeLabels => 'Print barcode labels';

  @override
  String get recordWaste => 'Record waste';

  @override
  String get recordWasteSpillage => 'Record waste/spillage';

  @override
  String get reorder => 'Reorder';

  @override
  String get repack => 'Repack';

  @override
  String get repackCouldNotBeRecorded => 'Repack could not be recorded.';

  @override
  String get repackRecorded => 'Repack recorded.';

  @override
  String get repackToNewProduct => 'Repack to new product';

  @override
  String get stocktake => 'Stocktake';

  @override
  String get tankRegister => 'Tank register';

  @override
  String get trackExpiryDates => 'Track expiry dates';

  @override
  String get wasteCannotBeGreaterThanCurrentStock =>
      'Waste cannot be greater than current stock.';

  @override
  String get wasteCouldNotBeRecorded => 'Waste could not be recorded.';

  @override
  String get bankTransfer => 'Bank transfer';

  @override
  String get cancelLayBy => 'Cancel lay-by';

  @override
  String get cancelLayBy2 => 'Cancel lay-by?';

  @override
  String get cash => 'Cash';

  @override
  String get complete => 'Complete';

  @override
  String get keep => 'Keep';

  @override
  String get mPesa => 'M-Pesa';

  @override
  String get payment => 'Payment';

  @override
  String get paymentMethod => 'Payment method';

  @override
  String get paymentReferenceOptional => 'Payment reference (optional)';

  @override
  String get createCostGroup => 'Create cost group';

  @override
  String get addCost => 'Add cost';

  @override
  String get adjustStock => 'Adjust stock';

  @override
  String get edit => 'Edit';

  @override
  String get receiveStock => 'Receive stock';

  @override
  String get viewSales => 'View sales';

  @override
  String get linkASupplierBeforeCreatingAnOrder =>
      'Link a supplier before creating an order.';

  @override
  String get noProductsAreBelowTheirReorderLevel =>
      'No products are below their reorder level.';

  @override
  String get receive => 'Receive';

  @override
  String get receiveAllRemaining => 'Receive all remaining';

  @override
  String get reorderSuggestions => 'Reorder suggestions';

  @override
  String get saveShare => 'Save & share';

  @override
  String get saveDraft => 'Save draft';

  @override
  String get allProducts => 'All products';

  @override
  String get copyCupToProduct => 'Copy cup to product';

  @override
  String get copyToAnotherProduct => 'Copy to another product';

  @override
  String get tankDetail => 'Tank detail';

  @override
  String get noTanksYet => 'No tanks yet';

  @override
  String get revoke => 'Revoke';

  @override
  String get sharedReceipts => 'Shared receipts';

  @override
  String get acceptSale => 'Accept sale';

  @override
  String get kraCouldNotBeReachedTheReceiptsRemainQueuedForTheNextConnection =>
      'KRA could not be reached. The receipts remain queued for the next connection.';

  @override
  String get lastLocalBackup => 'Last local backup';

  @override
  String get leaveOpen => 'Leave open';

  @override
  String get localStorageAccess => 'Local storage access';

  @override
  String get onlyAManagerCanViewSyncCenter =>
      'Only a manager can view Sync Center.';

  @override
  String get rejectedReceiptsToRetry => 'Rejected receipts to retry';

  @override
  String get resolveStockConflict => 'Resolve stock conflict';

  @override
  String get retry => 'Retry';

  @override
  String get retryQueuedReceipts => 'Retry queued receipts';

  @override
  String get review => 'Review';

  @override
  String get syncCenter => 'Sync Center';

  @override
  String get theseOfflineSalesCouldNotReserveStockAfterAnotherTillSoldTheLastUnitsTheyRemainQueuedAndAreNotSilentlyDiscarded =>
      'These offline sales could not reserve stock after another till sold the last units. They remain queued and are not silently discarded.';

  @override
  String get unclaimedMPesa => 'Unclaimed M-Pesa';

  @override
  String get unverifiedPayments => 'Unverified payments';

  @override
  String get voidSale => 'Void sale';

  @override
  String get settingsSwitch => 'Aldisha';

  @override
  String openCostGroupCouldNotCreate(Object error) {
    return 'Haikuweza kuunda kundi la gharama: $error';
  }

  @override
  String inventoryCouldNotSavePack(Object error) {
    return 'Haikuweza hifadhi kifungo: $error';
  }

  @override
  String syncCenterCouldNotResolveConflict(Object error) {
    return 'Haikuweza kutatua mgogoro: $error';
  }

  @override
  String get setupIntroAddShopLabel => 'ONGEZA DUKA';

  @override
  String get setupIntroSetUpLabel => 'WASILISHA DUKA';

  @override
  String get setupIntroAddShopTitle => 'Ongeza duka nyingine';

  @override
  String get setupIntroSetUpTitle => 'Wasilisha duka yako';

  @override
  String get setupIntroAddShopBody =>
      'Duka hii ina PIN yake ya msimamizi, kwa hivyo PIN inayafungua duka moja kwenye simu hii haifungui nyingine. Peana jina la duka mpya na utaenda moja kwa moja kwenye yale.';

  @override
  String get setupIntroSetUpBody =>
      'Unda akaunti ya msimamizi wa duka. Msimamizi anaweza kuunda mabunifu na washara, usimamizie malipo, na kuunganika na huduma za kisheria.';

  @override
  String get productOnboardingPage1Label => 'Ni nini SimpleSales?';

  @override
  String get productOnboardingPage1Title => 'Kifedha iliyojua na duka yako';

  @override
  String get productOnboardingPage1Body =>
      'SimpleSales ni kifedha ilengwa kwa duka za Kenya — Rekodi mauzo, usimamizie malipo, na pokea malipo kwenye kauta au nje yake. Inafanya kazi kwenye simu yako, si na vifaa vyengine.';

  @override
  String get productOnboardingPage2Label => 'Chagua profa ya duka';

  @override
  String get productOnboardingPage2Title => 'Profa nne, app moja';

  @override
  String get productOnboardingPage2Body =>
      'Chagua profa inayofanana na duka yako. Kila profa inabadilisha neno linalotoka na matumizi yanayategemea zaidi — lakini kila profa hii hufanya kazi na POS rahisi pekee.';

  @override
  String get productOnboardingPage3Label => 'Eliye ya mwenyewe, daima';

  @override
  String get productOnboardingPage3Title => 'Duka yako, kwenye simu yako';

  @override
  String get productOnboardingPage3Body =>
      'Mauzo, malipo na rekodi za wateja husika kwenye simu hii. Huishirika uliopata mailingiliano — kitu haliishi kuwa jamii ikafikiwa. M-Pesa na ripoti za mtandaoni hutakiwa na mailingiliano; kila kitu kingine si.';

  @override
  String get productOnboardingHeader => 'Mafundisho ya utumiaji wa SimpleSales';

  @override
  String get productOnboardingPageProgress => 'Ukurasa';

  @override
  String get actionCreateAccount => 'Unda akaunti';

  @override
  String get productOnboardingDukaTitle => 'Duka';

  @override
  String get productOnboardingDukaSubtitle =>
      'Duka ya jumla · bidhaa, malipo, kifedha';

  @override
  String get productOnboardingDrinksTitle => 'Dawa';

  @override
  String get productOnboardingDrinksSubtitle =>
      'Bar na dawa · tiba, kuchemsha, malipo';

  @override
  String get productOnboardingFashionTitle => 'Fashion';

  @override
  String get productOnboardingFashionSubtitle =>
      'Duka ya nguo · mabinti, saizo, rangi';

  @override
  String get productOnboardingOpenTitle => 'Open';

  @override
  String get productOnboardingOpenSubtitle =>
      'Biashara wazi · hifadhi, mauzo, malipo';

  @override
  String get actionSignIn => 'Ingia';

  @override
  String get dashboardNewSale => 'New sale';

  @override
  String get dashboardGrossProfit => 'Gross profit';

  @override
  String get dashboardExpenses => 'Expenses';

  @override
  String get dashboardCreditOwed => 'Credit owed';

  @override
  String get dashboardLowStockVariants => 'Low-stock variants';

  @override
  String get dashboardLaybyBalance => 'Layby balance';

  @override
  String get dashboardHeldCarts => 'Held carts';

  @override
  String get dashboardParkedSales => 'Parked sales';

  @override
  String get dashboardMeasuredVolume => 'Measured volume';

  @override
  String get dashboardWasteValue => 'Waste value';

  @override
  String get dashboardNetCashMovement => 'Net cash movement';

  @override
  String get dashboardRevenueToDate => 'Revenue to date';

  @override
  String get dashboardPaymentsReceived => 'Payments received';

  @override
  String get dashboardStockStatus => 'Stock status';

  @override
  String get dashboardLowStock => 'Low stock';

  @override
  String get dashboardTransactions => 'Transactions';

  @override
  String get settingsStaffSyncFailed =>
      'Could not sync to the server. The staff member was not saved.';

  @override
  String get productItemKind => 'Aina ya bidhaa';

  @override
  String get productKindGood => 'Bidhaa halisi';

  @override
  String get productKindService => 'Huduma';

  @override
  String get productKindFee => 'Ada';

  @override
  String get productKindUnknown => 'Inahitaji kukaguliwa';

  @override
  String get productKindNoStock =>
      'Huduma na ada hazibadilishi hesabu ya bidhaa.';

  @override
  String get productMerchantSku => 'Nambari ya duka (ya faragha)';

  @override
  String get productBrandLabel => 'Jina la chapa (duka pekee)';

  @override
  String get productGpcCode => 'Msimbo wa GS1 GPC (si lazima)';

  @override
  String get productGpcVersion => 'Toleo la GPC';

  @override
  String get productGpcMappingStatus => 'Hali ya uainishaji';

  @override
  String get productMappingMapped => 'Imeainishwa';

  @override
  String get productMappingUnmapped => 'Haijaainishwa';

  @override
  String get productMappingUnknown => 'Haijulikani';

  @override
  String get productMappingNotApplicable => 'Haitumiki';

  @override
  String get productMappingRejected => 'Imekataliwa';

  @override
  String get productGpcVersionRequired => 'Weka toleo la GPC la msimbo huu.';

  @override
  String get productGpcCodeRequired =>
      'Weka msimbo wa GPC au ubadilishe hali ya uainishaji.';

  @override
  String get productExternalUnitCode => 'Msimbo wa kipimo wa UNECE (si lazima)';

  @override
  String get productUnitVersion => 'Toleo la UNECE Rec.20';

  @override
  String get productUnitMappingStatus => 'Hali ya ulinganishaji wa kipimo';

  @override
  String get productPackQuantity => 'Kiasi kwa pakiti (si lazima)';

  @override
  String get productPackUnitCode => 'Msimbo wa kipimo cha pakiti';

  @override
  String get productUnitCodeRequired =>
      'Weka msimbo wa kipimo wa UNECE au ubadilishe hali ya ulinganishaji.';

  @override
  String get productPackMappingInvalid =>
      'Weka kiasi chanya cha pakiti pamoja na msimbo wake wa kipimo.';

  @override
  String get productMappingReviewAction => 'Kagua ulinganishaji';

  @override
  String get productMappingReviewTitle => 'Kagua ulinganishaji wa bidhaa';

  @override
  String get productMappingReviewHelp =>
      'Bidhaa zisizoainishwa bado zinaweza kuuzwa. Kagua misimbo ya bidhaa na vipimo ukiwa nayo.';

  @override
  String get productMappingReviewEmpty =>
      'Ulinganishaji wote wa bidhaa umekaguliwa.';

  @override
  String get productMappingReviewLoadFailed =>
      'Haikuwezekana kupakia bidhaa za kukaguliwa. Jaribu tena.';

  @override
  String get accountRecoveryTitle => 'Ingia kwenye duka lako';

  @override
  String get accountRecoveryDescription =>
      'Ingia kwa barua pepe ya mmiliki na PIN. Kifaa hiki huunda ufunguo wake wa ndani wa usimbaji kiotomatiki. Kaulisiri ya nakala inahitajika tu kurejesha nakala inayoweza kuhamishwa uliyounda. Iache wazi ili kuunganisha duka na kupakua data inayoweza kusawazishwa kutoka wingu. Historia yote ya mauzo ya ndani, rekodi za kifaa pekee, na data ambayo haijasawazishwa vinahitaji nakala ya kuhamisha.';

  @override
  String get accountRecoveryEmail => 'Barua pepe ya mmiliki';

  @override
  String get accountRecoveryPin => 'PIN ya mmiliki';

  @override
  String get accountRecoveryForgotPin => 'Umesahau PIN ya mmiliki?';

  @override
  String get accountRecoveryPassphrase =>
      'Kaulisiri ya nakala ya kuhamisha (si lazima)';

  @override
  String get accountRecoveryPassphraseHelp =>
      'Hutumika tu kufungua nakala kwenye kifaa hiki na haitumwi kwa seva. Iache wazi ikiwa hukutengeneza nakala.';

  @override
  String get accountRecoveryAction => 'Ingia kwenye duka';

  @override
  String get accountRecoveryWorking => 'Inaingia na kurejesha…';

  @override
  String get accountRecoveryInvalidPin =>
      'Weka PIN ya mmiliki yenye tarakimu 6.';

  @override
  String get accountRecoveryInvalidPassphrase =>
      'Kaulisiri ya nakala lazima iwe na angalau herufi 8.';

  @override
  String get accountRecoverySignInFailed =>
      'Imeshindwa kuingia. Kagua barua pepe na PIN ya mmiliki.';

  @override
  String get accountRecoveryNoOwnedShop =>
      'Hakuna duka la mmiliki lililounganishwa na akaunti hii.';

  @override
  String get accountRecoveryAlreadyOnDevice =>
      'Duka hili tayari limesajiliwa kwenye kifaa hiki. Tumia ukurasa wake wa kawaida wa kuingia.';

  @override
  String get accountRecoveryNoBackup =>
      'Hakuna nakala ya wingu inayoweza kuhamishwa. Duka halikurejeshwa; nakala inayotegemea kifaa haiwezi kufunguliwa kwenye simu mpya.';

  @override
  String get accountRecoveryFailed =>
      'Duka halikuweza kuunganishwa au kurejeshwa. Kagua muunganisho kisha ujaribu tena; ikiwa unarejesha nakala, hakikisha kaulisiri ni sahihi.';

  @override
  String get accountRecoveryEnterEmail => 'Weka barua pepe ya mmiliki kwanza.';

  @override
  String get accountRecoveryChooseShop => 'Chagua duka la kuunganisha';

  @override
  String get accountRecoveryCleanupFailed =>
      'Urejeshaji umeshindwa na kifaa hakikuweza kurudi kwenye duka lake la awali. Anzisha programu upya kabla ya kujaribu tena.';

  @override
  String get planDetailsTitle => 'Maelezo ya mpango';

  @override
  String get planDetailsDashboardTitle => 'Mpango wangu';

  @override
  String get planDetailsStatusAccessActive => 'Ufikiaji unatumika';

  @override
  String planDetailsUntilDate(String date) {
    return 'Hadi $date';
  }

  @override
  String get planDetailsCurrentPlan => 'Mpango wa sasa';

  @override
  String get planDetailsAccessTypeLabel => 'Aina ya ufikiaji';

  @override
  String get planDetailsVoucherAccessType => 'Vocha';

  @override
  String get planDetailsExpiryDateLabel => 'Tarehe ya mwisho';

  @override
  String get planDetailsPaymentDetailsTitle => 'Maelezo ya malipo';

  @override
  String get planDetailsNoExpiryDate => 'Hakuna tarehe ya mwisho';

  @override
  String get planDetailsIncludedTitle => 'Vilivyomo';

  @override
  String get planDetailsFullAccess => 'Ufikiaji kamili';

  @override
  String get planDetailsNeedAnotherVoucher =>
      'Unahitaji kutumia vocha nyingine?';

  @override
  String get planDetailsClaimVoucher => 'Dai';

  @override
  String get planDetailsStatusLabel => 'Hali';

  @override
  String get planDetailsPriceLabel => 'Bei ya mpango';

  @override
  String get planDetailsBillingPeriodLabel => 'Kipindi cha malipo';

  @override
  String get planDetailsPeriodEndLabel => 'Imelipiwa hadi';

  @override
  String get planDetailsNoPeriodEnd => 'Hakuna tarehe ya mwisho iliyorekodiwa';

  @override
  String get planDetailsManageVoucher => 'Dhibiti vocha';

  @override
  String planDetailsBillingPeriod(String period) {
    return 'Kipindi cha malipo: $period';
  }

  @override
  String get planDetailsStatusActive => 'Inatumika';

  @override
  String get planDetailsStatusGrace => 'Kipindi cha nyongeza';

  @override
  String get planDetailsStatusExpired => 'Muda umeisha';

  @override
  String get planDetailsStatusPending => 'Malipo yanahitajika';

  @override
  String get paywallVoucherRedemptionFailed =>
      'Vocha haikuweza kutumika. Kagua msimbo kisha ujaribu tena.';

  @override
  String get paywallVoucherClaimFailed =>
      'Vocha iliyotolewa haikuweza kudaiwa. Onyesha upya kisha ujaribu tena.';
}
