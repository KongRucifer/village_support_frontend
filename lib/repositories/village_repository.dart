import '../models/account_owner.dart';
import '../models/transaction_item.dart';
import '../models/vb_code.dart';
import '../models/withdrawal.dart'; // Withdrawal + PaymentMethodType
import '../services/api_client.dart';
import '../services/connectivity_service.dart';
import '../services/local_db.dart';

/// Result of a withdraw attempt.
class WithdrawOutcome {
  final bool synced; // reached the server (a 3101 transaction was created)
  final int newBalance;
  WithdrawOutcome({required this.synced, required this.newBalance});
}

/// Fixed deposit added to a member's savings balance on every check-in.
/// Single source of truth for both the UI and the queued offline write.
const int kCheckInDeposit = 195000;

/// Description stored for a payment — mirrors the backend's wording so the
/// offline history shows the same text the server records.
String paymentDescriptionFor(PaymentMethodType pm) =>
    pm == PaymentMethodType.bankTransfer
        ? 'disbursement money for member by Bank Transfer'
        : 'disbursement money for member by Cash';

/// Result of a check-in attempt.
class CheckInOutcome {
  final bool synced;     // reached the server (vbc_arrangement row created)
  final int newBalance;  // savings balance after the deposit
  CheckInOutcome({required this.synced, required this.newBalance});
}

/// Local today's date as 'YYYY-MM-DD' (device-local, matches backend's
/// per-day check-in semantics).
String _todayStr() {
  final n = DateTime.now();
  final mm = n.month.toString().padLeft(2, '0');
  final dd = n.day.toString().padLeft(2, '0');
  return '${n.year}-$mm-$dd';
}

/// Offline-first data access. Tries the API when online (and caches the
/// results into SQLite); falls back to SQLite when offline or on error.
class VillageRepository {
  final ApiClient api;
  final LocalDb db;
  final ConnectivityService connectivity;

  VillageRepository({required this.api, required this.db, required this.connectivity});

  Future<PagedResult<VbCode>> vbCodes({
    required String token,
    String? search,
    int page = 1,
    int limit = 12,
  }) async {
    // Direct to URL only — SQLite fallback disabled.
    final result =
        await api.getVbCodes(token: token, search: search, page: page, limit: limit);
    await db.upsertVbCodes(result.items); // opportunistic cache (harmless)
    return result;
    // return db.queryVbCodes(search: search, page: page, limit: limit);
  }

  Future<VbCode?> vbCodeDetail({required String token, required String vbCode}) async {
    // Direct to URL only — SQLite fallback disabled.
    final v = await api.getVbCode(token: token, vbCode: vbCode);
    await db.upsertVbCodes([v]);
    return v;
    // return db.getVbCode(vbCode);
  }

  /// Edit a savings balance. Updates the local cache immediately, then either
  /// pushes to the server (online) or queues it in the outbox (offline).
  /// Returns true if it reached the server, false if it was queued.
  Future<bool> editSavings({
    required String token,
    required AccountOwner owner,
    required int newBalance,
    String? note,
  }) async {
    // Direct to URL only — no offline queue / SQLite fallback. Throws on failure.
    await api.updateSavings(
      token: token,
      accNumber: owner.accNumber,
      vbCode: owner.vbCode,
      currentBalance: newBalance,
      note: note,
    );
    await db.applyLocalSavingsEdit(
      accNumber: owner.accNumber,
      clientId: owner.clientId,
      bankbookNumber: owner.bankbookNumber,
      newBalance: newBalance,
      pending: false,
    );
    return true;
  }

  Future<int> pendingCount() => db.pendingOutboxCount();

  /// Find an account owner by ID-document number.
  /// Online  → server (and caches the owner into SQLite).
  /// Offline → resolves via the mirrored id_documents → account_owners tables,
  ///           so document lookup keeps working with no internet.
  /// Returns null when no matching account is found anywhere.
  Future<AccountOwner?> findOwnerByDocument({
    required String token,
    required String idNumber,
    String? vbCode,
    String? qrVersion,           // optional filter
    String? fambookIndivNumber,  // optional filter
  }) async {
    // Direct to URL only — no offline mirror lookup.
    final owner = await api.findByDocumentId(
      token: token,
      idNumber: idNumber,
      vbCode: vbCode,
      qrVersion: qrVersion,
      fambookIndivNumber: fambookIndivNumber,
    );
    if (owner != null) await db.upsertAccountOwners([owner]);
    return owner;
    // final clientId = await db.clientIdByDocument(idNumber, vbCode: vbCode);
    // if (clientId == null) return null;
    // return db.getAccountOwnerByClientId(clientId, vbCode: vbCode);
  }

  /// Overdue summary for the checkout screen. Online → live from the server
  /// (and cached locally so it works offline); offline → the last cached value.
  Future<OverdueInfo> overdueFor({
    required String token,
    required AccountOwner owner,
  }) async {
    // Direct to URL only — no cached fallback.
    final info = await api.getOverdue(
      token: token,
      accNumber: owner.accNumber,
      vbCode: owner.vbCode,
    );
    await db.setOverduePaymentForAccount(
      accNumber: owner.accNumber,
      clientId: owner.clientId,
      bankbookNumber: owner.bankbookNumber,
      overduePayment: info.overduePayment,
    );
    return info; // overdueCount is already the decremented backlog count
  }

  /// Check in a member. Online → inserts a vbc_arrangement row on the server.
  /// Offline (or server unreachable) → enforces the same guards locally and
  /// queues the check-in for sync. Throws [ApiException] (with an error `code`)
  /// when a guard fails, so the UI can show a localized message.
  Future<CheckInOutcome> checkInAccount({
    required String token,
    required AccountOwner owner,
    int amount = kCheckInDeposit,
  }) async {
    final today = _todayStr();
    // Direct to URL only — the backend enforces all guards; no offline queue.
    // Any ApiException (e.g. ALREADY_CHECKED_IN) propagates to the UI; a network
    // failure also throws (no SQLite fallback).
    final serverBalance = await api.checkIn(
      token: token,
      accNumber: owner.accNumber,
      vbCode: owner.vbCode,
      amount: amount,
    );
    // Mirror the state locally (harmless cache).
    await db.upsertCheckinStatus(
      bankbookNumber: owner.bankbookNumber,
      vbCode: owner.vbCode,
      date: today,
      points: 1,
      needSync: 'i',
    );
    await db.applyLocalSavingsEdit(
      accNumber: owner.accNumber,
      clientId: owner.clientId,
      bankbookNumber: owner.bankbookNumber,
      newBalance: serverBalance,
      pending: false,
    );
    await db.bumpOverdueOnCheckin(
      accNumber: owner.accNumber,
      clientId: owner.clientId,
      bankbookNumber: owner.bankbookNumber,
      amount: amount,
    );
    return CheckInOutcome(synced: true, newBalance: serverBalance);
  }

  /// Throws 'NOT_ACTIVE' unless the account is active (status_id == '2') —
  /// mirrors the backend checkout guard. Kept for restore of offline mode.
  // ignore: unused_element
  void _guardActiveForCheckout(AccountOwner owner) {
    if (owner.statusId?.trim() != '2') {
      throw ApiException('Account is not active', 400, 'NOT_ACTIVE');
    }
  }

  /// Build the debit/credit account shown for a payment: vbCode prefixed onto the
  /// cached tx-code (6607) base. Returns null when the base hasn't synced yet
  /// (the display then falls back to the member account number).
  Future<String?> _displayAcc(String vbCode) async {
    final base = await db.getMeta('withdraw_debit_base');
    if (base == null || base.trim().isEmpty) return null;
    return vbCode.trim() + base.trim();
  }

  /// Withdraw (cut) money from savings. Online → creates a 3101 transaction on
  /// the server; offline → queues the withdraw and records it locally as pending.
  Future<WithdrawOutcome> withdrawSavings({
    required String token,
    required AccountOwner owner,
    required int amount,
    required int currentBalance,
    required PaymentMethodType paymentMethod,
    String? note,
    String? requestName,       // Bank Transfer only
    String? requestAccNumber,  // Bank Transfer only
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final today = _todayStr();

    // Direct to URL only — the backend enforces all guards (active, cash,
    // check-in state, balance); no offline queue. Any ApiException propagates;
    // a network failure also throws (no SQLite fallback).
    final r = await api.withdraw(
      token: token,
      accNumber: owner.accNumber,
      vbCode: owner.vbCode,
      amount: amount,
      paymentMethod: paymentMethod,
      note: note,
      requestName: requestName,
      requestAccNumber: requestAccNumber,
    );
    // Mirror the result locally (harmless cache).
    await db.applyLocalSavingsEdit(
      accNumber: owner.accNumber,
      clientId: owner.clientId,
      bankbookNumber: owner.bankbookNumber,
      newBalance: r.newBalance,
      pending: false,
    );
    await db.clearOverdueOnCheckout(
      accNumber: owner.accNumber,
      clientId: owner.clientId,
      bankbookNumber: owner.bankbookNumber,
    );
    await db.upsertCheckinStatus(
      bankbookNumber: owner.bankbookNumber,
      vbCode: owner.vbCode,
      date: today,
      points: 0,
      needSync: 'u',
      lastUpdate: nowIso,
    );
    await db.insertLocalWithdrawal(Withdrawal(
      txId: r.transactionId.isNotEmpty ? r.transactionId : 'srv-$nowIso',
      accNumber: owner.accNumber,
      vbCode: owner.vbCode,
      bankbookNumber: owner.bankbookNumber,
      amount: amount,
      date: r.date.isNotEmpty ? r.date : nowIso,
      description: note ?? paymentDescriptionFor(paymentMethod),
      paymentMethod: r.paymentMethod,
      pending: false,
      displayAccNumber: await _displayAcc(owner.vbCode),
    ));
    return WithdrawOutcome(synced: true, newBalance: r.newBalance);
  }

  /// List withdrawals (tx 3101) for an account. Online fetches from the server
  /// (and refreshes the cache on page 1); offline reads the local cache.
  Future<PagedResult<Withdrawal>> withdrawals({
    required String token,
    required AccountOwner owner,
    int page = 1,
    int limit = 15,
  }) async {
    // Direct to URL only — SQLite fallback disabled.
    final result = await api.getWithdrawals(
      token: token,
      accNumber: owner.accNumber,
      page: page,
      limit: limit,
    );
    if (page == 1) {
      await db.replaceWithdrawalsForAccount(owner.accNumber, result.items);
    }
    return result;
    // return db.queryWithdrawals(accNumber: owner.accNumber, page: page, limit: limit);
  }

  /// Fetch transactions for an account.
  /// Online  → calls the API (page 1 result is also written to the JSON cache).
  /// Offline → reads the JSON-blob cache; returns an empty list if nothing cached.
  Future<PagedResult<TransactionItem>> transactions({
    required String token,
    required String accNumber,
    int page = 1,
    int limit = 15,
  }) async {
    // Direct to URL only — no offline cache/merge.
    final result = await api.getTransactions(
      token: token,
      accNumber: accNumber,
      page: page,
      limit: limit,
    );
    if (page == 1) {
      // Cache the first page as raw JSON maps (harmless mirror).
      final raw = result.items
          .map((t) => {
                'id': t.id,
                'date': t.date,
                'bankbookNumber': t.bankbookNumber,
                'transactionCodeId': t.txCode,
                'transactionCode': {'nameLao': t.txNameLao, 'nameEng': t.txNameEng},
                'amount': t.amount,
                'debitAccNumber': t.debitAccNumber,
                'debitAccount': {'accNameLao': t.debitAccNameLao},
                'creditAccNumber': t.creditAccNumber,
                'description': t.description,
                'paymentMethod': t.paymentMethod,
              })
          .toList();
      await db.saveTxCache(accNumber, raw);
    }
    return result;
  }

  Future<PagedResult<AccountOwner>> accountOwners({
    required String token,
    String? vbCode,
    String? bankbookNumber,
    int page = 1,
    int limit = 12,
  }) async {
    // Direct to URL only — SQLite fallback disabled.
    final result = await api.getAccountOwners(
      token: token,
      vbCode: vbCode,
      bankbookNumber: bankbookNumber,
      page: page,
      limit: limit,
    );
    await db.upsertAccountOwners(result.items);
    return result;
    // return db.queryAccountOwners(
    //   vbCode: vbCode, bankbookNumber: bankbookNumber, page: page, limit: limit);
  }
}
