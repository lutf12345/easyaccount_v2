// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Malay (`ms`).
class AppLocalizationsMs extends AppLocalizations {
  AppLocalizationsMs([String locale = 'ms']) : super(locale);

  @override
  String get appTitle => 'EazyAccounting';

  @override
  String get dashboardTitle => 'Papan Pemuka';

  @override
  String get accountTitle => 'Akaun';

  @override
  String get settingsTitle => 'Tetapan';

  @override
  String get languageLabel => 'Bahasa';

  @override
  String get actionSave => 'Simpan';

  @override
  String get actionCancel => 'Batal';

  @override
  String get actionDelete => 'Padam';

  @override
  String get actionEdit => 'Sunting';

  @override
  String get actionRetry => 'Cuba Lagi';

  @override
  String get income => 'Pendapatan';

  @override
  String get expense => 'Perbelanjaan';

  @override
  String get balance => 'Baki';

  @override
  String get transactions => 'Transaksi';

  @override
  String greeting(String name) {
    return 'Hai, $name';
  }

  @override
  String transactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transaksi',
      zero: 'Tiada transaksi',
    );
    return '$_temp0';
  }

  @override
  String amount(double value) {
    final intl.NumberFormat valueNumberFormat = intl.NumberFormat.currency(
        locale: localeName, symbol: 'RM ', decimalDigits: 2);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString';
  }

  @override
  String lastUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Kemas kini terakhir $dateString';
  }

  @override
  String get errorGeneric => 'Sesuatu tidak kena. Sila cuba lagi.';

  @override
  String get actionOk => 'OK';

  @override
  String get errorTitle => 'Ralat';

  @override
  String get sessionExpiredTitle => 'Sesi tamat';

  @override
  String get sessionExpiredMessage =>
      'Sesi anda telah tamat. Sila log masuk semula.';

  @override
  String get chartOfAccountsTitle => 'Carta Akaun';

  @override
  String get navAccounts => 'Akaun';

  @override
  String get profileTitle => 'Profil';

  @override
  String get loginTitle => 'Log Masuk';

  @override
  String get loginSubtitle =>
      'Log masuk untuk mengurus buku akaun syarikat anda.';

  @override
  String get registerTitle => 'Daftar Akaun';

  @override
  String get registerSubtitle =>
      'Daftar dahulu, kemudian sediakan syarikat anda.';

  @override
  String get emailLabel => 'E-mel';

  @override
  String get passwordLabel => 'Kata laluan';

  @override
  String get confirmPasswordLabel => 'Sahkan kata laluan';

  @override
  String get fullNameLabel => 'Nama penuh';

  @override
  String get actionLogin => 'Log Masuk';

  @override
  String get actionRegister => 'Daftar Akaun';

  @override
  String get actionLogout => 'Log Keluar';

  @override
  String get noAccountPrompt => 'Belum mempunyai akaun?';

  @override
  String get actionSignUp => 'Daftar';

  @override
  String get haveAccountPrompt => 'Sudah mempunyai akaun?';

  @override
  String get checkEmailTitle => 'Sahkan e-mel anda';

  @override
  String checkEmailMessage(String email) {
    return 'Kami telah menghantar pautan pengesahan ke $email. Buka pautan itu, kemudian log masuk.';
  }

  @override
  String get validationRequired => 'Ruangan ini wajib diisi';

  @override
  String get validationEmail => 'Masukkan e-mel yang sah';

  @override
  String get validationPasswordLength => 'Gunakan sekurang-kurangnya 8 aksara';

  @override
  String get validationPasswordMatch => 'Kata laluan tidak sepadan';

  @override
  String get validationAccountCode =>
      'Gunakan 1–20 huruf, angka, titik atau sengkang';

  @override
  String get errorInvalidCredentials => 'E-mel atau kata laluan salah.';

  @override
  String get errorEmailNotConfirmed =>
      'Sila sahkan e-mel anda sebelum log masuk.';

  @override
  String get errorEmailTaken => 'Akaun dengan e-mel ini sudah wujud.';

  @override
  String get errorWeakPassword =>
      'Kata laluan ini terlalu lemah. Cuba yang lebih panjang.';

  @override
  String get errorTooManyAttempts =>
      'Terlalu banyak cubaan. Sila tunggu sebentar dan cuba lagi.';

  @override
  String get errorNetwork =>
      'Tidak dapat menghubungi pelayan. Semak sambungan anda.';

  @override
  String get errorNoPermission =>
      'Anda tidak mempunyai kebenaran untuk melakukan ini.';

  @override
  String get errorAlreadyHasCompany => 'Akaun anda sudah mempunyai syarikat.';

  @override
  String get errorAccountCodeTaken =>
      'Kod ini sudah digunakan oleh akaun lain.';

  @override
  String get errorAccountInUse =>
      'Akaun ini digunakan dalam catatan jurnal. Nyahaktifkannya sahaja.';

  @override
  String get companySetupTitle => 'Sediakan syarikat anda';

  @override
  String get companySetupSubtitle =>
      'Kami akan mencipta carta akaun standard yang boleh anda ubah kemudian.';

  @override
  String get companyNameLabel => 'Nama syarikat';

  @override
  String get registrationNoLabel => 'No. pendaftaran';

  @override
  String get fiscalYearStartLabel => 'Tahun kewangan bermula pada';

  @override
  String get actionCreateCompany => 'Cipta Syarikat';

  @override
  String get companyLoadFailed => 'Gagal memuatkan syarikat anda.';

  @override
  String get accountTypeAsset => 'Aset';

  @override
  String get accountTypeLiability => 'Liabiliti';

  @override
  String get accountTypeEquity => 'Ekuiti';

  @override
  String get accountTypeRevenue => 'Hasil';

  @override
  String get accountTypeExpense => 'Belanja';

  @override
  String get balanceDebit => 'Debit';

  @override
  String get balanceCredit => 'Kredit';

  @override
  String get contraLabel => 'Kontra';

  @override
  String get contraAccountLabel => 'Akaun kontra';

  @override
  String normalBalanceHint(String side) {
    return 'Baki normal: $side';
  }

  @override
  String get inactiveLabel => 'Tidak aktif';

  @override
  String get showInactiveLabel => 'Tunjuk tidak aktif';

  @override
  String get noResults => 'Tiada padanan.';

  @override
  String get searchHint => 'Cari';

  @override
  String get searchAccountsHint => 'Cari kod atau nama';

  @override
  String get accountCodeLabel => 'Kod';

  @override
  String get accountNameLabel => 'Nama akaun';

  @override
  String get accountTypeLabel => 'Jenis';

  @override
  String get descriptionLabel => 'Keterangan';

  @override
  String get activeLabel => 'Aktif';

  @override
  String get addAccountTitle => 'Akaun Baharu';

  @override
  String get editAccountTitle => 'Sunting Akaun';

  @override
  String get actionAddAccount => 'Tambah Akaun';

  @override
  String get actionDeactivate => 'Nyahaktif';

  @override
  String get actionActivate => 'Aktifkan';

  @override
  String get deleteAccountTitle => 'Padam akaun?';

  @override
  String deleteAccountMessage(String code, String name) {
    return 'Padam $code $name? Tindakan ini tidak boleh dibatalkan.';
  }

  @override
  String get accountSaved => 'Akaun disimpan';

  @override
  String get accountDeleted => 'Akaun dipadam';

  @override
  String get noAccountsFound => 'Tiada akaun yang sepadan dengan carian anda.';

  @override
  String accountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count akaun',
    );
    return '$_temp0';
  }

  @override
  String get roleLabel => 'Peranan';

  @override
  String get roleOwner => 'Pemilik';

  @override
  String get roleAccountant => 'Akauntan';

  @override
  String get roleViewer => 'Pemerhati';

  @override
  String get companyLabel => 'Syarikat';

  @override
  String get viewOnlyNotice => 'Anda hanya mempunyai akses lihat sahaja.';

  @override
  String get languageSystem => 'Ikut peranti';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageMalay => 'Bahasa Melayu';

  @override
  String get journalTitle => 'Jurnal Am';

  @override
  String get navJournal => 'Jurnal';

  @override
  String get filterAll => 'Semua';

  @override
  String get filterDrafts => 'Draf';

  @override
  String get filterPosted => 'Dipos';

  @override
  String get statusDraft => 'Draf';

  @override
  String get entryTypeGeneral => 'Am';

  @override
  String get entryTypeAdjusting => 'Pelarasan';

  @override
  String get entryTypeClosing => 'Penutup';

  @override
  String get entryTypeReversing => 'Pembalikan';

  @override
  String reversedByLabel(String no) {
    return 'Dibalikkan oleh $no';
  }

  @override
  String reversesLabel(String no) {
    return 'Membalikkan $no';
  }

  @override
  String get newEntryTitle => 'Catatan Jurnal Baharu';

  @override
  String get editEntryTitle => 'Sunting Draf';

  @override
  String get actionNewEntry => 'Catatan Baharu';

  @override
  String get actionSaveDraft => 'Simpan Draf';

  @override
  String get actionPost => 'Pos';

  @override
  String get actionReverse => 'Balikkan';

  @override
  String get actionAddLine => 'Tambah Baris';

  @override
  String get actionLoadMore => 'Muat lagi';

  @override
  String get entryDateLabel => 'Tarikh';

  @override
  String get entryTypeLabel => 'Jenis catatan';

  @override
  String get referenceLabel => 'Rujukan';

  @override
  String get explanationLabel => 'Keterangan';

  @override
  String get explanationHint =>
      'cth. Pemilik melaburkan tunai ke dalam perniagaan';

  @override
  String get journalLinesLabel => 'Baris';

  @override
  String get accountLabel => 'Akaun';

  @override
  String get selectAccountHint => 'Pilih akaun';

  @override
  String get totalLabel => 'Jumlah';

  @override
  String differenceLabel(String amount) {
    return 'Tidak seimbang sebanyak $amount';
  }

  @override
  String get balancedLabel => 'Seimbang';

  @override
  String get postBlockerDescription => 'Tambah keterangan untuk mengepos.';

  @override
  String get postBlockerIncompleteLine =>
      'Setiap baris perlu akaun dan sama ada debit atau kredit.';

  @override
  String get postBlockerTooFewLines =>
      'Tambah sekurang-kurangnya dua baris untuk mengepos.';

  @override
  String get postBlockerUnbalanced =>
      'Jumlah debit mesti sama dengan jumlah kredit untuk mengepos.';

  @override
  String get validationAmount => 'Amaun tidak sah';

  @override
  String get postEntryTitle => 'Pos catatan ini?';

  @override
  String get postEntryMessage =>
      'Catatan yang telah dipos tidak boleh disunting atau dipadam. Untuk membetulkannya kemudian, balikkannya.';

  @override
  String get deleteDraftTitle => 'Padam draf?';

  @override
  String get deleteDraftMessage => 'Draf ini akan dibuang.';

  @override
  String reverseEntryTitle(String no) {
    return 'Balikkan $no?';
  }

  @override
  String reverseEntryMessage(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Catatan baharu dengan debit dan kredit ditukar akan dipos pada $dateString.';
  }

  @override
  String get actionChangeDate => 'Tukar tarikh';

  @override
  String get reversalDateHelp => 'Tarikh pembalikan';

  @override
  String get entrySaved => 'Draf disimpan';

  @override
  String entryPosted(String no) {
    return 'Dipos sebagai $no';
  }

  @override
  String entryReversed(String no) {
    return 'Pembalikan dipos sebagai $no';
  }

  @override
  String get entryDeleted => 'Draf dipadam';

  @override
  String get noEntries => 'Belum ada catatan jurnal.';

  @override
  String get noEntriesHint =>
      'Rekod transaksi pertama anda dengan Catatan Baharu.';

  @override
  String get errorEntryNotBalanced =>
      'Jumlah debit mesti sama dengan jumlah kredit.';

  @override
  String get errorEntryNeedsTwoLines =>
      'Catatan memerlukan sekurang-kurangnya dua baris.';

  @override
  String get errorEntryAlreadyPosted =>
      'Catatan ini telah dipos dan tidak boleh diubah.';

  @override
  String get errorEntryInactiveAccount =>
      'Salah satu akaun tidak aktif. Aktifkannya atau pilih akaun lain.';

  @override
  String get errorFiscalYearClosed =>
      'Tarikh itu jatuh dalam tahun kewangan yang telah ditutup.';

  @override
  String get errorEntryAlreadyReversed => 'Catatan ini telah dibalikkan.';

  @override
  String get errorEntryNotReversible =>
      'Hanya catatan am atau pelarasan yang telah dipos boleh dibalikkan.';

  @override
  String get errorReversalBeforeOriginal =>
      'Tarikh pembalikan tidak boleh sebelum catatan asal.';

  @override
  String get navReports => 'Laporan';

  @override
  String get reportsTitle => 'Laporan';

  @override
  String get ledgerTitle => 'Lejar Am';

  @override
  String get ledgerSubtitle =>
      'Catatan yang dipos bagi setiap akaun dengan baki berjalan';

  @override
  String get trialBalanceTitle => 'Imbangan Duga';

  @override
  String get trialBalanceSubtitle =>
      'Baki setiap akaun pada suatu tarikh; debit mesti sama dengan kredit';

  @override
  String get fromDateLabel => 'Dari';

  @override
  String get toDateLabel => 'Hingga';

  @override
  String get asOfDateLabel => 'Pada';

  @override
  String asAtDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Pada $dateString';
  }

  @override
  String get entryNoLabel => 'Catatan';

  @override
  String get balanceLabel => 'Baki';

  @override
  String get drShort => 'Dt';

  @override
  String get crShort => 'Kt';

  @override
  String get balanceBroughtForward => 'Baki b/b';

  @override
  String get balanceCarriedDown => 'Baki h/b';

  @override
  String get ledgerChooseAccount => 'Pilih akaun untuk melihat lejarnya.';

  @override
  String get ledgerNoActivity => 'Tiada catatan dipos dalam tempoh ini.';

  @override
  String get adjustedLabel => 'Terlaras';

  @override
  String get unadjustedLabel => 'Belum terlaras';

  @override
  String get hideZeroBalancesLabel => 'Sembunyi baki sifar';

  @override
  String get trialBalanceEmpty => 'Tiada catatan dipos sehingga tarikh ini.';

  @override
  String get trialBalanceAgrees => 'Jumlah sepadan';

  @override
  String trialBalanceDisagrees(String amount) {
    return 'Jumlah berbeza sebanyak $amount';
  }

  @override
  String get abnormalBalanceHint =>
      'Baki berada di sebelah bertentangan dengan baki normal akaun ini';

  @override
  String get netProfit => 'Untung bersih';

  @override
  String get netLoss => 'Rugi bersih';

  @override
  String get profitAndLossLabel => 'Untung rugi';

  @override
  String get financialPositionLabel => 'Kedudukan kewangan';

  @override
  String get accountingEquation => 'Aset = Liabiliti + Ekuiti + Untung bersih';

  @override
  String get recentEntriesTitle => 'Catatan jurnal terkini';

  @override
  String get noPostedEntries => 'Belum ada catatan yang dipos.';

  @override
  String get skipLoginSigningIn => 'Membuka aplikasi…';

  @override
  String get skipLoginNotice =>
      'Mod pembangunan: log masuk dilangkau dan anda menggunakan akaun tanpa nama.';

  @override
  String get anonymousUser => 'Pengguna tanpa nama';

  @override
  String get errorAnonymousDisabled =>
      'Log masuk tanpa nama dimatikan dalam Supabase. Hidupkan \"Allow anonymous sign-ins\" di Authentication → Sign In / Providers, atau tetapkan SKIP_LOGIN kepada false.';

  @override
  String get postClosingLabel => 'Selepas tutup';

  @override
  String get worksheetTitle => 'Kertas Kerja';

  @override
  String get worksheetSubtitle =>
      'Kertas kerja 10 lajur daripada imbangan duga hingga kunci kira-kira';

  @override
  String get statementsTitle => 'Penyata Kewangan';

  @override
  String get statementsSubtitle =>
      'Untung rugi, perubahan ekuiti, kedudukan kewangan dan aliran tunai';

  @override
  String get closingTitle => 'Tutup Akaun Akhir Tahun';

  @override
  String get closingSubtitle =>
      'Tutup hasil, belanja dan ambilan ke modal, kemudian kunci tahun';

  @override
  String get fiscalYearLabel => 'Tahun kewangan';

  @override
  String fiscalYearRange(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return '$startString – $endString';
  }

  @override
  String get closedTag => 'Ditutup';

  @override
  String yearClosedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Ditutup pada $dateString';
  }

  @override
  String get wsTrialBalance => 'Imbangan duga';

  @override
  String get wsAdjustments => 'Pelarasan';

  @override
  String get wsAdjustedTrialBalance => 'Imbangan duga terlaras';

  @override
  String get wsIncomeStatement => 'Penyata pendapatan';

  @override
  String get wsBalanceSheet => 'Kunci kira-kira';

  @override
  String get worksheetBalances => 'Semua lajur sepadan';

  @override
  String get worksheetUnbalanced => 'Lajur tidak sepadan';

  @override
  String get worksheetEmpty =>
      'Belum ada catatan dipos dalam tahun kewangan ini.';

  @override
  String get incomeStatementTitle => 'Penyata Untung Rugi';

  @override
  String get changesInEquityTitle => 'Penyata Perubahan Ekuiti';

  @override
  String get financialPositionTitle => 'Penyata Kedudukan Kewangan';

  @override
  String forPeriodEnded(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Bagi tempoh berakhir $dateString';
  }

  @override
  String get totalRevenue => 'Jumlah hasil';

  @override
  String get totalExpenses => 'Jumlah belanja';

  @override
  String get openingCapital => 'Modal awal tempoh';

  @override
  String get capitalIntroduced => 'Tambah: Modal tambahan';

  @override
  String get addNetProfit => 'Tambah: Untung bersih';

  @override
  String get lessNetLoss => 'Tolak: Rugi bersih';

  @override
  String get lessDrawings => 'Tolak: Ambilan';

  @override
  String get closingCapital => 'Modal akhir tempoh';

  @override
  String get totalAssets => 'Jumlah aset';

  @override
  String get totalLiabilities => 'Jumlah liabiliti';

  @override
  String get ownersEquity => 'Ekuiti pemilik';

  @override
  String get totalLiabilitiesEquity => 'Jumlah liabiliti dan ekuiti';

  @override
  String get statementBalances => 'Aset = Liabiliti + Ekuiti';

  @override
  String statementUnbalanced(String amount) {
    return 'Aset dan liabiliti + ekuiti berbeza sebanyak $amount';
  }

  @override
  String get closingNoOpenYear =>
      'Tiada tahun kewangan terbuka yang mempunyai catatan dipos.';

  @override
  String get closingCapitalAccount => 'Akaun modal';

  @override
  String get closingIncomeSummaryAccount => 'Akaun Ikhtisar Pendapatan';

  @override
  String closingStepsTitle(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Catatan penutup yang akan dipos pada $dateString';
  }

  @override
  String get closingStep1 => 'Tutup akaun hasil ke Ikhtisar Pendapatan';

  @override
  String get closingStep2 => 'Tutup akaun belanja ke Ikhtisar Pendapatan';

  @override
  String get closingStep3 => 'Tutup Ikhtisar Pendapatan ke Modal';

  @override
  String get closingStep4 => 'Tutup Ambilan ke Modal';

  @override
  String get capitalAfterClosing => 'Modal selepas tutup';

  @override
  String get actionCloseYear => 'Tutup tahun kewangan';

  @override
  String get closeYearConfirmTitle => 'Tutup tahun kewangan ini?';

  @override
  String closeYearConfirmMessage(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return 'Ini akan mengepos catatan penutup dan mengunci $startString – $endString. Tiada catatan boleh dipos ke tahun ini selepas itu, dan ia tidak boleh dibatalkan.';
  }

  @override
  String get yearClosed => 'Tahun kewangan ditutup';

  @override
  String get actionViewPostClosingTb => 'Lihat imbangan duga selepas tutup';

  @override
  String get errorEarlierYearOpen => 'Tutup tahun kewangan sebelumnya dahulu.';

  @override
  String get errorDraftsInYear =>
      'Pos atau padam draf yang bertarikh dalam tahun ini dahulu.';

  @override
  String get errorInvalidClosingAccounts =>
      'Pilih dua akaun ekuiti berbeza yang berbaki normal kredit untuk Modal dan Ikhtisar Pendapatan.';

  @override
  String get optional => 'pilihan';

  @override
  String get actionExportPdf => 'Eksport PDF';

  @override
  String lessItem(String name) {
    return 'Tolak: $name';
  }

  @override
  String get netRevenue => 'Hasil bersih';

  @override
  String get lessCostOfSales => 'Tolak: Kos jualan';

  @override
  String get grossProfit => 'Untung kasar';

  @override
  String get grossLoss => 'Rugi kasar';

  @override
  String get addOtherIncome => 'Tambah: Pendapatan lain';

  @override
  String get totalOtherIncome => 'Jumlah pendapatan lain';

  @override
  String get lessExpenses => 'Tolak: Belanja';

  @override
  String get profitForPeriod => 'Untung bagi tempoh';

  @override
  String get lossForPeriod => 'Rugi bagi tempoh';

  @override
  String get assetsHeading => 'ASET';

  @override
  String get nonCurrentAssets => 'Aset bukan semasa';

  @override
  String get totalNonCurrentAssets => 'Jumlah aset bukan semasa';

  @override
  String get currentAssets => 'Aset semasa';

  @override
  String get totalCurrentAssets => 'Jumlah aset semasa';

  @override
  String get equityAndLiabilitiesHeading => 'EKUITI DAN LIABILITI';

  @override
  String get equityHeading => 'Ekuiti';

  @override
  String get capitalLine => 'Modal';

  @override
  String get closingEquity => 'Ekuiti akhir';

  @override
  String get nonCurrentLiabilities => 'Liabiliti bukan semasa';

  @override
  String get totalNonCurrentLiabilities => 'Jumlah liabiliti bukan semasa';

  @override
  String get currentLiabilities => 'Liabiliti semasa';

  @override
  String get totalCurrentLiabilities => 'Jumlah liabiliti semasa';

  @override
  String get cashFlowTitle => 'Penyata Aliran Tunai';

  @override
  String get cfOperating => 'Aliran tunai daripada aktiviti operasi';

  @override
  String get cfCustomers => 'Tunai diterima daripada pelanggan';

  @override
  String get cfSuppliers => 'Tunai dibayar kepada pembekal dan pekerja';

  @override
  String get cfOtherOperating => 'Aliran tunai operasi lain';

  @override
  String get cfNetOperating =>
      'Tunai bersih daripada / (digunakan dalam) aktiviti operasi';

  @override
  String get cfInvesting => 'Aliran tunai daripada aktiviti pelaburan';

  @override
  String get cfNetInvesting =>
      'Tunai bersih daripada / (digunakan dalam) aktiviti pelaburan';

  @override
  String get cfFinancing => 'Aliran tunai daripada aktiviti pembiayaan';

  @override
  String get cfNetFinancing =>
      'Tunai bersih daripada / (digunakan dalam) aktiviti pembiayaan';

  @override
  String get cfNetChange => 'Pertambahan / (pengurangan) bersih tunai';

  @override
  String get cfOpening => 'Tunai dan kesetaraan tunai awal';

  @override
  String get cfClosing => 'Tunai dan kesetaraan tunai akhir';

  @override
  String get cfReconciles => 'Sepadan dengan baki tunai dalam lejar';

  @override
  String cfNotReconciled(String amount) {
    return 'Berbeza daripada baki tunai dalam lejar sebanyak $amount';
  }

  @override
  String get ledgerViewRunning => 'Baki berjalan';

  @override
  String get ledgerViewTAccount => 'Akaun-T';

  @override
  String get sundries => 'Pelbagai';

  @override
  String get balanceBd => 'Baki b/b';

  @override
  String get balanceCd => 'Baki h/b';

  @override
  String get particularsLabel => 'Butiran';

  @override
  String get folioLabel => 'Folio';

  @override
  String get amountLabel => 'Amaun';

  @override
  String get accountGroupLabel => 'Kumpulan';

  @override
  String get actionPickFromList => 'Pilih daripada senarai akaun';

  @override
  String get templatePickerTitle => 'Senarai akaun';

  @override
  String get templateSearchHint => 'Cari, cth. sewa, gas, peralatan';

  @override
  String get templateNoMatch =>
      'Tiada akaun sepadan. Tutup senarai ini dan taip sendiri.';

  @override
  String get isCashLabel => 'Dikira sebagai tunai';

  @override
  String get isCashHint => 'Ditunjukkan dalam penyata aliran tunai';

  @override
  String get systemTag => 'Digunakan aplikasi';

  @override
  String get cashTag => 'Tunai';

  @override
  String get systemAccountNotice =>
      'Aplikasi merekod ke akaun ini secara automatik, jadi kumpulannya tidak boleh diubah dan ia tidak boleh dipadam atau dinyahaktifkan. Anda masih boleh menukar namanya.';

  @override
  String get errorSystemAccount =>
      'Aplikasi menggunakan akaun ini, jadi ia tidak boleh dipadam, dinyahaktifkan atau dipindahkan ke kumpulan lain.';

  @override
  String get accountSubtypeCurrentAsset => 'Aset semasa';

  @override
  String get accountSectionCurrentAsset =>
      'Tunai, stok dan wang yang dihutang kepada anda';

  @override
  String get accountSubtypeNonCurrentAsset => 'Aset bukan semasa';

  @override
  String get accountSectionNonCurrentAsset =>
      'Peralatan, perabot dan kenderaan';

  @override
  String get accountSubtypeIntangibleAsset => 'Aset tak ketara';

  @override
  String get accountSectionIntangibleAsset => 'Jenama, perisian dan lesen';

  @override
  String get accountSubtypeLongTermInvestment => 'Aset kewangan';

  @override
  String get accountSectionLongTermInvestment => 'Pelaburan jangka panjang';

  @override
  String get accountSubtypeCurrentLiability => 'Liabiliti semasa';

  @override
  String get accountSectionCurrentLiability =>
      'Bil dan hutang yang perlu dibayar dalam setahun';

  @override
  String get accountSubtypeNonCurrentLiability => 'Liabiliti bukan semasa';

  @override
  String get accountSectionNonCurrentLiability => 'Pinjaman jangka panjang';

  @override
  String get accountSubtypeCapital => 'Modal';

  @override
  String get accountSectionCapital => 'Wang pemilik dalam perniagaan';

  @override
  String get accountSubtypeDrawings => 'Ambilan';

  @override
  String get accountSectionDrawings => 'Wang yang diambil oleh pemilik';

  @override
  String get accountSubtypeIncomeSummary => 'Ikhtisar pendapatan';

  @override
  String get accountSectionIncomeSummary => 'Penutupan akhir tahun';

  @override
  String get accountSubtypeShareCapital => 'Modal saham';

  @override
  String get accountSectionShareCapital => 'Saham';

  @override
  String get accountSubtypeReserve => 'Rizab';

  @override
  String get accountSectionReserve => 'Rizab';

  @override
  String get accountSubtypeRetainedEarnings => 'Pendapatan tertahan';

  @override
  String get accountSectionRetainedEarnings =>
      'Keuntungan yang disimpan dalam perniagaan';

  @override
  String get accountSubtypeDividends => 'Dividen';

  @override
  String get accountSectionDividends => 'Dividen dibayar kepada pemilik';

  @override
  String get accountSubtypeSales => 'Jualan';

  @override
  String get accountSectionSales => 'Hasil jualan makanan dan minuman';

  @override
  String get accountSubtypeSalesContra => 'Pulangan dan diskaun jualan';

  @override
  String get accountSectionSalesContra =>
      'Bayaran balik dan diskaun yang diberi';

  @override
  String get accountSubtypeOtherIncome => 'Pendapatan lain';

  @override
  String get accountSectionOtherIncome => 'Wang masuk lain';

  @override
  String get accountSubtypeCostOfSales => 'Kos jualan';

  @override
  String get accountSectionCostOfSales => 'Kos makanan yang dijual';

  @override
  String get accountSubtypeOperatingExpense => 'Belanja operasi';

  @override
  String get accountSectionOperatingExpense => 'Kos menjalankan kedai';

  @override
  String get accountSubtypeFinanceCost => 'Kos kewangan';

  @override
  String get accountSectionFinanceCost => 'Faedah pinjaman';

  @override
  String get accountSubtypeTaxExpense => 'Belanja cukai';

  @override
  String get accountSectionTaxExpense => 'Cukai';

  @override
  String get navHome => 'Utama';

  @override
  String get navBooks => 'Buku Akaun';

  @override
  String get navMore => 'Lagi';

  @override
  String get booksTitle => 'Buku Akaun';

  @override
  String get journalHubSubtitle => 'Setiap catatan, oleh anda atau aplikasi';

  @override
  String get chartHubSubtitle => 'Senarai akaun yang digunakan kedai';

  @override
  String get moreTitle => 'Lagi';

  @override
  String get profileSubtitle => 'Bahasa, akaun anda dan log keluar';

  @override
  String get reportsShopSection => 'Laporan kedai';

  @override
  String get reportsAccountantSection => 'Untuk akauntan anda';

  @override
  String get reportPlSubtitle => 'Adakah kedai untung?';

  @override
  String get reportFpSubtitle => 'Apa yang kedai miliki dan hutang';

  @override
  String get reportCfSubtitle => 'Dari mana tunai datang dan ke mana ia pergi';

  @override
  String get reportEquitySubtitle => 'Bagaimana modal anda berubah';

  @override
  String get homeCashTitle => 'Wang yang ada sekarang';

  @override
  String get homeSalesToday => 'Jualan hari ini';

  @override
  String homeYesterday(String amount) {
    return 'Semalam: $amount';
  }

  @override
  String get homeThisMonth => 'Bulan ini';

  @override
  String get homeMonthSales => 'Jualan';

  @override
  String get homeMonthCosts => 'Kos';

  @override
  String get homeMonthProfit => 'Untung (anggaran)';

  @override
  String get homeMonthLoss => 'Rugi (anggaran)';

  @override
  String get homeProfitNote =>
      'Jualan tolak kos makanan yang dijual dan kos operasi. Laporan Untung Rugi mempunyai angka muktamad.';

  @override
  String get homeQuickActions => 'Tindakan pantas';

  @override
  String get actionOwnerIn => 'Pemilik masukkan wang';

  @override
  String get actionOwnerOut => 'Pemilik ambil wang';

  @override
  String get entrySourceManual => 'Catatan jurnal';

  @override
  String get entrySourceOpening => 'Baki pembukaan';

  @override
  String get entrySourceOwner => 'Wang pemilik';

  @override
  String get entrySourceSale => 'Jualan';

  @override
  String get entrySourceSaleCogs => 'Kos makanan dijual';

  @override
  String get entrySourceExpense => 'Perbelanjaan';

  @override
  String get entrySourceStockPurchase => 'Stok dibeli';

  @override
  String get entrySourceStockAdjustment => 'Pelarasan stok';

  @override
  String get accountingEntryTitle => 'Catatan perakaunan';

  @override
  String get accountingEntryHint => 'Apa yang direkodkan dalam buku akaun';

  @override
  String get onboardingTitle => 'Sediakan kedai anda';

  @override
  String onboardingStepOf(int step, int total) {
    return 'Langkah $step daripada $total';
  }

  @override
  String get onboardingPaymentsTitle => 'Bagaimana pelanggan membayar?';

  @override
  String get onboardingPaymentsHint =>
      'Tunai sentiasa aktif. Yang lain boleh diubah kemudian di Lagi → Kaedah bayaran.';

  @override
  String get paymentKindCash => 'Tunai';

  @override
  String get paymentKindDuitnow => 'DuitNow QR';

  @override
  String get paymentKindCard => 'Kad';

  @override
  String get paymentKindBank => 'Pindahan bank';

  @override
  String get paymentKindEwallet => 'E-dompet';

  @override
  String get onboardingMoneyTitle => 'Berapa banyak wang kedai hari ini?';

  @override
  String get onboardingMoneyHint =>
      'Kira tunai dalam laci dan semak baki bank kedai. Biarkan kosong jika tiada.';

  @override
  String get openingCashDrawer => 'Tunai dalam laci';

  @override
  String get openingBank => 'Wang dalam bank';

  @override
  String get onboardingOwnedTitle => 'Apa yang kedai sudah miliki?';

  @override
  String get onboardingOwnedHint =>
      'Anggaran nilai setiap satu hari ini. Langkau yang kedai tiada.';

  @override
  String get openingStock => 'Bahan dan pembungkusan dalam stok';

  @override
  String get openingKitchen => 'Peralatan dapur (gril, penggoreng, peti sejuk)';

  @override
  String get openingFurniture => 'Meja, kerusi dan papan tanda';

  @override
  String get openingVehicles => 'Motosikal atau van';

  @override
  String get openingPos => 'POS, tablet atau pencetak';

  @override
  String get openingRenovation => 'Ubah suai kedai';

  @override
  String get onboardingOwedTitle => 'Adakah kedai berhutang dengan sesiapa?';

  @override
  String get onboardingOwedHint =>
      'Bil pembekal belum bayar dan pinjaman. Biarkan kosong jika tiada.';

  @override
  String get openingSuppliers => 'Bil pembekal belum bayar';

  @override
  String get openingShortLoan => 'Pinjaman perlu dibayar dalam setahun';

  @override
  String get openingBankLoan => 'Pinjaman bank jangka panjang';

  @override
  String get onboardingSummaryTitle => 'Kedudukan permulaan anda';

  @override
  String get onboardingHas => 'Kedai ada';

  @override
  String get onboardingOwes => 'Kedai berhutang';

  @override
  String get onboardingCapital => 'Modal anda (apa yang anda masukkan)';

  @override
  String get onboardingCapitalNegative =>
      'Kedai berhutang lebih daripada yang ada, jadi modal anda bermula di bawah sifar.';

  @override
  String get onboardingDateLabel => 'Tarikh mula';

  @override
  String get actionNext => 'Seterusnya';

  @override
  String get actionBack => 'Kembali';

  @override
  String get actionFinishSetup => 'Mula guna BurgerBoss';

  @override
  String get errorAlreadyOnboarded => 'Kedai ini sudah disediakan.';

  @override
  String get errorPaymentAccount =>
      'Pilih akaun tunai, bank atau penyelesaian kad.';

  @override
  String get ownerMoneyInHint =>
      'Wang anda sendiri yang dimasukkan ke kedai, cth. untuk beli peralatan atau tambah baki bank.';

  @override
  String get ownerMoneyOutHint =>
      'Wang yang anda ambil dari kedai untuk kegunaan peribadi. Ia bukan perbelanjaan kedai.';

  @override
  String get ownerMoneyIntoLabel => 'Masuk ke';

  @override
  String get ownerMoneyFromLabel => 'Diambil dari';

  @override
  String get noteLabel => 'Nota';

  @override
  String ownerMoneyInSaved(String amount) {
    return 'Disimpan. RM $amount dimasukkan ke kedai.';
  }

  @override
  String ownerMoneyOutSaved(String amount) {
    return 'Disimpan. RM $amount diambil dari kedai.';
  }

  @override
  String get paymentMethodsTitle => 'Kaedah bayaran';

  @override
  String get paymentMethodsSubtitle =>
      'Cara pelanggan bayar dan ke mana wang pergi';

  @override
  String get paymentLandsIn => 'Wang masuk ke';

  @override
  String get navSpend => 'Belanja';

  @override
  String get spendTitle => 'Perbelanjaan';

  @override
  String get actionRecordExpense => 'Rekod perbelanjaan';

  @override
  String get expenseWhatFor => 'Untuk apa?';

  @override
  String get expensePaidFrom => 'Dibayar dari';

  @override
  String get expenseNotPaidYet => 'Belum bayar';

  @override
  String get expenseNotPaidHint =>
      'Disimpan sebagai bil untuk dibayar kemudian. Lihat di bawah Bil belum bayar.';

  @override
  String get expensePayee => 'Dibayar kepada';

  @override
  String get expensePayeeHint => 'cth. TNB, tuan rumah, pembekal';

  @override
  String get receiptLabel => 'Gambar resit';

  @override
  String get actionTakePhoto => 'Ambil gambar';

  @override
  String get actionChoosePhoto => 'Pilih gambar';

  @override
  String get actionRemove => 'Buang';

  @override
  String get actionViewReceipt => 'Lihat resit';

  @override
  String expenseSaved(String amount) {
    return 'Disimpan. RM $amount dibelanjakan.';
  }

  @override
  String expenseBillSaved(String amount) {
    return 'Disimpan. Bil RM $amount untuk dibayar kemudian.';
  }

  @override
  String spendInMonth(String month) {
    return 'Dibelanjakan pada $month';
  }

  @override
  String get spendByCategory => 'Mengikut kategori';

  @override
  String get spendUnpaidTitle => 'Bil belum bayar';

  @override
  String spendUnpaidTotal(String amount) {
    return '$amount perlu dibayar';
  }

  @override
  String get spendHistory => 'Semua perbelanjaan bulan ini';

  @override
  String get spendEmpty => 'Tiada perbelanjaan direkod bulan ini.';

  @override
  String expenseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count perbelanjaan',
    );
    return '$_temp0';
  }

  @override
  String get statusUnpaid => 'Belum bayar';

  @override
  String get statusVoided => 'Dibatalkan';

  @override
  String get statusPaid => 'Dibayar';

  @override
  String get actionPayNow => 'Bayar sekarang';

  @override
  String get payBillTitle => 'Bayar bil ini';

  @override
  String get actionCancelExpense => 'Batalkan perbelanjaan';

  @override
  String get cancelExpenseTitle => 'Batalkan perbelanjaan ini?';

  @override
  String get cancelExpenseMessage =>
      'Gunakan ini untuk kesilapan. Perbelanjaan kekal dalam sejarah sebagai dibatalkan, dan buku akaun diperbetulkan.';

  @override
  String get reasonLabel => 'Sebab';

  @override
  String get actionConfirm => 'Sahkan';

  @override
  String expensePaidOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Dibayar $dateString';
  }

  @override
  String expenseCancelledBecause(String reason) {
    return 'Dibatalkan: $reason';
  }

  @override
  String get errorReceiptUpload =>
      'Gambar resit tidak dapat dimuat naik. Semak sambungan anda dan cuba lagi.';

  @override
  String get errorExpenseCategory => 'Pilih untuk apa perbelanjaan ini.';

  @override
  String get errorExpenseChanged =>
      'Perbelanjaan ini sudah berubah. Tarik ke bawah untuk muat semula.';

  @override
  String get errorDateBeforeExpense =>
      'Tarikh tidak boleh sebelum tarikh perbelanjaan.';

  @override
  String get errorCategoryNameTaken => 'Kategori dengan nama ini sudah wujud.';

  @override
  String get expenseCategoriesTitle => 'Kategori perbelanjaan';

  @override
  String get expenseCategoriesSubtitle =>
      'Apa yang anda belanjakan, dan akaun setiap satu direkod';

  @override
  String get addCategoryTitle => 'Kategori baharu';

  @override
  String get editCategoryTitle => 'Ubah kategori';

  @override
  String get categoryNameLabel => 'Nama';

  @override
  String get categoryAccountLabel => 'Direkod dalam akaun';

  @override
  String get actionAddCategory => 'Tambah kategori';

  @override
  String get spendingReportTitle => 'Perbelanjaan mengikut kategori';

  @override
  String get spendingReportSubtitle =>
      'Ke mana wang dibelanjakan, bulan demi bulan';

  @override
  String expenseCategoryName(String key) {
    String _temp0 = intl.Intl.selectLogic(
      key,
      {
        'rent': 'Sewa',
        'electricity': 'Elektrik',
        'water': 'Air',
        'gas': 'Gas memasak',
        'internet': 'Internet dan telefon',
        'wages': 'Upah pekerja',
        'salaries': 'Gaji pekerja',
        'packaging': 'Pembungkusan',
        'repairs': 'Pembaikan',
        'cleaning': 'Pembersihan',
        'marketing': 'Pengiklanan',
        'delivery': 'Penghantaran',
        'commission': 'Komisen aplikasi penghantaran',
        'card_fees': 'Caj kad dan QR',
        'bank_charges': 'Caj bank',
        'licences': 'Lesen dan permit',
        'insurance': 'Insurans',
        'other': 'Lain-lain',
      },
    );
    return '$_temp0';
  }

  @override
  String get navSell => 'Jual';

  @override
  String get posNewSale => 'Jualan baharu';

  @override
  String get posToday => 'Jualan hari ini';

  @override
  String get allCategories => 'Semua';

  @override
  String productCategoryName(String key) {
    String _temp0 = intl.Intl.selectLogic(
      key,
      {
        'burgers': 'Burger',
        'sides': 'Sampingan',
        'drinks': 'Minuman',
        'add_ons': 'Tambahan',
        'other': 'Lain-lain',
      },
    );
    return '$_temp0';
  }

  @override
  String cartItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count item',
    );
    return '$_temp0';
  }

  @override
  String actionCharge(String amount) {
    return 'Caj $amount';
  }

  @override
  String get cartTitle => 'Pesanan';

  @override
  String get discountLabel => 'Diskaun';

  @override
  String get subtotalLabel => 'Jumlah kecil';

  @override
  String get actionClearCart => 'Kosongkan';

  @override
  String get checkoutTitle => 'Bayaran';

  @override
  String get payWith => 'Dibayar dengan';

  @override
  String get actionSplitPayment => 'Bayaran berpecah';

  @override
  String remainingLabel(String amount) {
    return 'Baki perlu dibayar: $amount';
  }

  @override
  String overpaidLabel(String amount) {
    return 'Lebih $amount';
  }

  @override
  String get cashGivenLabel => 'Tunai diberi pelanggan';

  @override
  String changeLabel(String amount) {
    return 'Baki untuk dipulangkan: $amount';
  }

  @override
  String get actionCompleteSale => 'Selesaikan jualan';

  @override
  String saleDoneTitle(int no) {
    return 'Jualan #$no selesai';
  }

  @override
  String saleNo(int no) {
    return 'Jualan #$no';
  }

  @override
  String get saleStatusRefunded => 'Dipulangkan';

  @override
  String get actionVoidSale => 'Batalkan jualan';

  @override
  String get voidSaleTitle => 'Batalkan jualan ini?';

  @override
  String get voidSaleMessage =>
      'Untuk jualan yang direkod secara silap. Ia kekal dalam senarai sebagai dibatalkan, dan buku akaun diperbetulkan.';

  @override
  String get actionRefundSale => 'Pulangkan wang';

  @override
  String get refundTitle => 'Pulangkan wang jualan ini?';

  @override
  String refundMessage(String amount) {
    return 'Pelanggan menerima $amount semula. Ia direkod sebagai pulangan jualan.';
  }

  @override
  String get refundFrom => 'Wang dipulangkan dari';

  @override
  String get posTodayEmpty => 'Belum ada jualan hari ini.';

  @override
  String posTodayTotal(String amount) {
    return 'Setakat ini hari ini: $amount';
  }

  @override
  String get noProductsYet => 'Belum ada produk dalam menu.';

  @override
  String get actionEditMenu => 'Ubah menu';

  @override
  String get menuTitle => 'Menu';

  @override
  String get menuSubtitle => 'Produk, harga dan kategori';

  @override
  String get addProductTitle => 'Produk baharu';

  @override
  String get editProductTitle => 'Ubah produk';

  @override
  String get productNameLabel => 'Nama produk';

  @override
  String get priceLabel => 'Harga';

  @override
  String get categoryLabel => 'Kategori';

  @override
  String get actionAddProduct => 'Tambah produk';

  @override
  String get addMenuCategoryTitle => 'Kategori menu baharu';

  @override
  String get cardPayoutTitle => 'Bayaran kad diterima';

  @override
  String get cardPayoutHint =>
      'Apabila bank membayar jualan kad anda. Masukkan amaun yang sampai ke bank dan caj yang diambil.';

  @override
  String get cardPayoutReceived => 'Diterima dalam bank';

  @override
  String get cardPayoutFee => 'Caj diambil';

  @override
  String get cardPayoutInto => 'Ke';

  @override
  String get cardPayoutSaved => 'Bayaran kad direkod.';

  @override
  String get salesReportTitle => 'Laporan jualan';

  @override
  String get salesReportSubtitle =>
      'Produk terlaris, hari sibuk dan cara pelanggan bayar';

  @override
  String get rpSalesCount => 'Bilangan jualan';

  @override
  String get rpNetSales => 'Jualan selepas diskaun';

  @override
  String get rpRefunds => 'Bayaran balik';

  @override
  String get rpKept => 'Bersih selepas bayaran balik';

  @override
  String get rpAverage => 'Purata jualan';

  @override
  String get rpBestSellers => 'Paling laris';

  @override
  String get rpByDay => 'Mengikut hari';

  @override
  String get rpByPayment => 'Cara pelanggan bayar';

  @override
  String get rpByHour => 'Waktu sibuk';

  @override
  String rpQty(int qty) {
    return '$qty dijual';
  }

  @override
  String get rpNoSales => 'Tiada jualan bulan ini.';

  @override
  String get errorEmptySale => 'Tambah sesuatu ke pesanan dahulu.';

  @override
  String get errorSaleItems =>
      'Sesuatu dalam pesanan tiada lagi dalam menu. Muat semula dan cuba lagi.';

  @override
  String get errorSaleDiscount => 'Diskaun tidak boleh melebihi pesanan.';

  @override
  String get errorSalePayments =>
      'Jumlah bayaran mesti sama dengan jumlah pesanan.';

  @override
  String get errorSaleChanged =>
      'Jualan ini sudah dibatalkan atau dipulangkan.';

  @override
  String get errorNothingToRefund => 'Tiada bayaran untuk jualan ini.';

  @override
  String get errorDateBeforeSale => 'Tarikh tidak boleh sebelum jualan.';

  @override
  String get errorNameTaken => 'Nama itu sudah digunakan.';

  @override
  String get navStock => 'Stok';

  @override
  String stockValue(String amount) {
    return 'Nilai stok $amount';
  }

  @override
  String stockLowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count item hampir habis',
      zero: 'Tiada yang hampir habis',
    );
    return '$_temp0';
  }

  @override
  String get stockLowOnly => 'Hampir habis sahaja';

  @override
  String get stockLowTag => 'Rendah';

  @override
  String stockOwedSuppliers(String amount) {
    return 'Hutang kepada pembekal: $amount';
  }

  @override
  String get actionPaySupplier => 'Bayar pembekal';

  @override
  String get supplierLabel => 'Pembekal';

  @override
  String get supplierHint => 'cth. Kedai Roti Ali';

  @override
  String get actionBuyStock => 'Beli stok';

  @override
  String get actionStockCount => 'Kira stok';

  @override
  String get actionAddItem => 'Tambah item';

  @override
  String get addItemTitle => 'Item stok baharu';

  @override
  String get editItemTitle => 'Ubah item stok';

  @override
  String get itemNameLabel => 'Nama item';

  @override
  String get unitLabel => 'Unit';

  @override
  String get minLevelLabel => 'Beri amaran apabila stok pada atau di bawah';

  @override
  String stockUnitName(String unit) {
    String _temp0 = intl.Intl.selectLogic(
      unit,
      {
        'unit': 'unit',
        'piece': 'biji',
        'pack': 'pek',
        'kg': 'kg',
        'g': 'g',
        'l': 'L',
        'ml': 'ml',
        'other': 'unit',
      },
    );
    return '$_temp0';
  }

  @override
  String onHand(String qty, String unit) {
    return '$qty $unit dalam stok';
  }

  @override
  String avgCostEach(String amount, String unit) {
    return 'Kos purata $amount setiap $unit';
  }

  @override
  String get actionRecordWaste => 'Rekod pembaziran';

  @override
  String get wasteQtyLabel => 'Berapa banyak dibazir';

  @override
  String get wasteReasonExpired => 'Tamat tempoh';

  @override
  String get wasteReasonSpoiled => 'Rosak';

  @override
  String get wasteReasonDropped => 'Terjatuh';

  @override
  String get wasteSaved => 'Pembaziran direkod.';

  @override
  String get actionStartingStock => 'Tetapkan stok permulaan';

  @override
  String get startingStockHint =>
      'Stok yang sudah ada sebelum menggunakan BurgerBoss. Ia direkod sebagai modal yang anda bawa ke kedai.';

  @override
  String get qtyLabel => 'Kuantiti';

  @override
  String get unitCostLabel => 'Kos seunit';

  @override
  String get stockHistory => 'Sejarah';

  @override
  String movementKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'opening': 'Stok permulaan',
        'purchase': 'Dibeli',
        'sale': 'Dijual',
        'sale_void': 'Jualan dibatalkan',
        'waste': 'Dibazir',
        'other': 'Dikira',
      },
    );
    return '$_temp0';
  }

  @override
  String get noStockItems => 'Belum ada item stok.';

  @override
  String get lineTotalCost => 'Jumlah dibayar untuk item ini';

  @override
  String perUnit(String amount) {
    return '$amount seunit';
  }

  @override
  String get owedToSupplier => 'Hutang pembekal';

  @override
  String get owedHint =>
      'Disimpan sebagai hutang kepada pembekal. Bayar kemudian di tab Stok.';

  @override
  String get stockBoughtSaved => 'Stok disimpan.';

  @override
  String get countHint =>
      'Masukkan apa yang ada di rak sekarang. Biarkan item kosong untuk melangkaunya.';

  @override
  String onRecordLabel(String qty) {
    return 'Dalam rekod: $qty';
  }

  @override
  String countDifference(String value) {
    return 'Perbezaan: $value';
  }

  @override
  String get countSaved => 'Kiraan stok disimpan.';

  @override
  String recipeTitle(String name) {
    return '$name: bahan';
  }

  @override
  String get recipeHint =>
      'Apa yang digunakan untuk satu, supaya stok dan kos jualan dikemas kini apabila dijual.';

  @override
  String recipeCost(String amount) {
    return 'Kos membuat satu: $amount';
  }

  @override
  String recipeMargin(String amount, int percent) {
    return 'Untung setiap jualan: $amount ($percent%)';
  }

  @override
  String get actionIngredients => 'Bahan';

  @override
  String get recipeSaved => 'Bahan disimpan.';

  @override
  String get errorEmptyPurchase => 'Tambah sekurang-kurangnya satu item.';

  @override
  String get errorRecipe => 'Semak bahan dan kuantiti.';

  @override
  String get errorItemHasMovements =>
      'Item ini sudah ada rekod stok, jadi stok permulaan tidak boleh ditetapkan. Gunakan Kira stok.';

  @override
  String get errorInventoryAccount => 'Pilih akaun inventori.';

  @override
  String get roleManager => 'Pengurus';

  @override
  String get roleCashier => 'Juruwang';

  @override
  String get roleInventoryStaff => 'Kakitangan stok';

  @override
  String get roleOwnerHint => 'Semua, termasuk pengguna dan tetapan';

  @override
  String get roleManagerHint =>
      'Jualan, perbelanjaan, stok, menu dan laporan; boleh batalkan jualan';

  @override
  String get roleAccountantHint =>
      'Buku akaun, jurnal dan penutupan, serta semua yang pengurus boleh buat';

  @override
  String get roleCashierHint => 'Merekod jualan sahaja';

  @override
  String get roleInventoryStaffHint =>
      'Membeli stok, merekod pembaziran dan mengira stok';

  @override
  String get roleViewerHint => 'Boleh lihat tetapi tidak boleh ubah apa-apa';

  @override
  String get membersTitle => 'Pengguna';

  @override
  String get membersSubtitle =>
      'Siapa boleh guna kedai ini, dan apa yang mereka boleh buat';

  @override
  String get actionInvite => 'Jemput seseorang';

  @override
  String get inviteRoleTitle => 'Apa tugas mereka?';

  @override
  String get inviteCodeTitle => 'Kod jemputan';

  @override
  String inviteCodeHint(String role) {
    return 'Kongsi kod ini. Mereka mendaftar, pilih Sertai kedai dan masukkan kod. Mereka menyertai sebagai $role. Kod sah sekali sahaja, selama 7 hari.';
  }

  @override
  String get openInvites => 'Kod belum digunakan';

  @override
  String inviteExpires(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Tamat $dateString';
  }

  @override
  String get youLabel => '(anda)';

  @override
  String get actionRemoveMember => 'Buang dari kedai';

  @override
  String removeMemberTitle(String email) {
    return 'Buang $email?';
  }

  @override
  String get removeMemberMessage =>
      'Mereka tidak lagi boleh membuka kedai ini. Rekod lama mereka kekal.';

  @override
  String get actionCopy => 'Salin';

  @override
  String get copiedLabel => 'Disalin';

  @override
  String get joinShopTitle => 'Sertai kedai';

  @override
  String get joinShopHint =>
      'Ada kod jemputan daripada pemilik kedai? Masukkan di sini.';

  @override
  String get inviteCodeLabel => 'Kod jemputan';

  @override
  String get actionJoin => 'Sertai';

  @override
  String get orCreateShop => 'Atau cipta kedai anda sendiri:';

  @override
  String get errorInvalidInvite =>
      'Kod itu salah, sudah digunakan atau telah tamat.';

  @override
  String get waitingOwnerTitle => 'Menunggu pemilik';

  @override
  String get waitingOwnerMessage =>
      'Pemilik belum selesai menyediakan kedai ini. Cuba lagi kemudian.';

  @override
  String get auditTitle => 'Log audit';

  @override
  String get auditSubtitle =>
      'Siapa membatalkan, memulangkan, mengubah harga atau melaras stok';

  @override
  String get auditEmpty => 'Belum ada rekod.';

  @override
  String auditAction(String action) {
    String _temp0 = intl.Intl.selectLogic(
      action,
      {
        'sale_voided': 'Jualan dibatalkan',
        'sale_refunded': 'Jualan dipulangkan',
        'expense_voided': 'Perbelanjaan dibatalkan',
        'expense_paid': 'Bil dibayar',
        'price_changed': 'Harga diubah',
        'product_added': 'Produk ditambah',
        'product_deactivated': 'Produk dinyahaktifkan',
        'stock_waste': 'Stok dibazir',
        'stock_count': 'Stok dikira',
        'stock_opening': 'Stok permulaan ditetapkan',
        'entry_reversed': 'Catatan jurnal diterbalikkan',
        'year_closed': 'Tahun ditutup',
        'member_joined': 'Menyertai kedai',
        'role_changed': 'Peranan diubah',
        'member_removed': 'Dibuang dari kedai',
        'account_added': 'Akaun ditambah',
        'account_changed': 'Akaun diubah',
        'account_deleted': 'Akaun dipadam',
        'payment_method_changed': 'Kaedah bayaran diubah',
        'other': 'Perubahan',
      },
    );
    return '$_temp0';
  }

  @override
  String auditBy(String email) {
    return 'oleh $email';
  }

  @override
  String get guidedTitle => 'Catatan berpandu';

  @override
  String get guidedSubtitle =>
      'Transaksi biasa dengan debit dan kredit sudah diisi';

  @override
  String guidedName(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment': 'Beli peralatan',
        'takeLoan': 'Ambil pinjaman',
        'repayLoan': 'Bayar balik pinjaman',
        'depreciation': 'Rekod susut nilai',
        'prepay': 'Bayar pendahuluan',
        'usePrepaid': 'Guna bayaran pendahuluan',
        'other': 'Catatan',
      },
    );
    return '$_temp0';
  }

  @override
  String guidedHint(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment':
            'Gril, peti sejuk, perabot atau kenderaan yang digunakan kedai bertahun-tahun.',
        'takeLoan': 'Wang yang dipinjam daripada bank atau orang lain.',
        'repayLoan': 'Sebahagian pinjaman dibayar balik, termasuk faedah.',
        'depreciation':
            'Susut nilai peralatan bagi tempoh ini (catatan pelarasan).',
        'prepay': 'Sewa atau insurans yang dibayar lebih awal.',
        'usePrepaid':
            'Bahagian bayaran pendahuluan yang digunakan tempoh ini (catatan pelarasan).',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String guidedDebitLabel(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment': 'Apa yang dibeli?',
        'takeLoan': 'Wang masuk ke',
        'repayLoan': 'Pinjaman yang mana?',
        'depreciation': 'Akaun belanja',
        'prepay': 'Dibayar lebih awal untuk',
        'usePrepaid': 'Digunakan sebagai',
        'other': 'Debit',
      },
    );
    return '$_temp0';
  }

  @override
  String guidedCreditLabel(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment': 'Dibayar dari',
        'takeLoan': 'Pinjaman yang mana?',
        'repayLoan': 'Dibayar dari',
        'depreciation': 'Susut nilai untuk',
        'prepay': 'Dibayar dari',
        'usePrepaid': 'Diambil dari',
        'other': 'Kredit',
      },
    );
    return '$_temp0';
  }

  @override
  String get interestLabel => 'Faedah dibayar';

  @override
  String get guidedNoAccounts =>
      'Belum ada akaun yang sesuai. Tambah dalam Carta Akaun dahulu.';

  @override
  String get accountPendingTitle => 'Menunggu kelulusan';

  @override
  String get accountPendingMessage =>
      'Akaun anda sudah sedia. Admin perlu meluluskannya sebelum anda boleh menggunakan aplikasi. Tekan Muat semula selepas diluluskan.';

  @override
  String get accountDisabledTitle => 'Akaun dinyahaktifkan';

  @override
  String get accountDisabledMessage =>
      'Admin telah menyahaktifkan akaun anda. Hubungi admin jika anda rasa ini satu kesilapan.';

  @override
  String accountDisabledReason(String reason) {
    return 'Sebab: $reason';
  }

  @override
  String get accountLoadFailed =>
      'Tidak dapat menyemak akaun anda. Semak sambungan dan cuba lagi.';

  @override
  String get actionRefresh => 'Muat semula';

  @override
  String get usersTitle => 'Pengguna';

  @override
  String get usersSubtitle =>
      'Luluskan pendaftaran dan pilih siapa boleh menggunakan aplikasi';

  @override
  String get userStatusPending => 'Menunggu';

  @override
  String get userStatusActive => 'Aktif';

  @override
  String get userStatusDisabled => 'Dinyahaktif';

  @override
  String get usersSearchHint => 'Cari mengikut e-mel atau nama';

  @override
  String get usersEmpty => 'Tiada pengguna di sini.';

  @override
  String get userNoShop => 'Belum ada kedai';

  @override
  String userSignedUp(String date) {
    return 'Mendaftar $date';
  }

  @override
  String get adminBadge => 'Admin';

  @override
  String get actionApprove => 'Luluskan';

  @override
  String get actionDisableUser => 'Nyahaktifkan';

  @override
  String get actionEnableUser => 'Aktifkan semula';

  @override
  String get actionMakeAdmin => 'Jadikan admin';

  @override
  String get actionRemoveAdmin => 'Buang admin';

  @override
  String approveUserTitle(String email) {
    return 'Luluskan $email?';
  }

  @override
  String get approveUserMessage =>
      'Mereka boleh log masuk dan mencipta atau menyertai kedai.';

  @override
  String disableUserTitle(String email) {
    return 'Nyahaktifkan $email?';
  }

  @override
  String get disableUserMessage =>
      'Mereka masih boleh log masuk, tetapi tidak akan melihat sebarang data kedai sehingga anda mengaktifkan akaun semula.';

  @override
  String get disableReasonLabel => 'Sebab (dipaparkan kepada mereka)';

  @override
  String enableUserTitle(String email) {
    return 'Aktifkan semula $email?';
  }

  @override
  String makeAdminTitle(String email) {
    return 'Jadikan $email admin?';
  }

  @override
  String get makeAdminMessage =>
      'Admin boleh meluluskan, menyahaktifkan dan mengurus semua akaun.';

  @override
  String removeAdminTitle(String email) {
    return 'Buang admin daripada $email?';
  }

  @override
  String get errorCannotChangeSelf =>
      'Anda tidak boleh menukar akaun anda sendiri di sini. Minta admin lain.';

  @override
  String get errorAccountNotActive => 'Akaun ini belum diluluskan.';

  @override
  String get adminHomeTitle => 'Apa yang anda mahu lakukan?';

  @override
  String get adminApproveUsers => 'Luluskan pengguna';

  @override
  String get adminApproveUsersHint => 'Luluskan atau tolak pendaftaran baharu';

  @override
  String get adminEnterDashboard => 'Masuk papan pemuka';

  @override
  String get adminEnterDashboardHint =>
      'Gunakan aplikasi perakaunan seperti biasa';

  @override
  String adminPendingCount(String count) {
    return '$count menunggu';
  }

  @override
  String get adminMenuTitle => 'Menu admin';

  @override
  String get adminMenuSubtitle =>
      'Kembali untuk meluluskan pengguna atau ke papan pemuka';
}
