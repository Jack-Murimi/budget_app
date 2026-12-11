// ignore_for_file: experimental_member_use
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import '../../features/categories/models/category_system_keys.dart';
import '../../shared/utils/currency_converter.dart';
import 'converters/cents_converter.dart';
import 'tables/accounts_table.dart';
import 'tables/budget_categories_table.dart';
import 'tables/budgets_table.dart';
import 'tables/categories_table.dart';
import 'tables/debts_table.dart';
import 'tables/exchange_rates_table.dart';
import 'tables/fuliza_records_table.dart';
import 'tables/payee_category_rules_table.dart';
import 'tables/recurring_transactions_table.dart';
import 'tables/savings_goals_table.dart';
import 'tables/sms_inbox_items_table.dart';
import 'tables/transaction_splits_table.dart';
import 'tables/transactions_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [
  Transactions,
  TransactionSplits,
  Categories,
  FulizaRecords,
  Accounts,
  Budgets,
  BudgetCategories,
  RecurringTransactions,
  Debts,
  DebtRepayments,
  SavingsGoals,
  GoalContributions,
  PayeeCategoryRules,
  SmsInboxItems,
  ExchangeRates,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// For use in tests only — uses provided executor directly.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 24;

  Future<bool> _tableExists(String table) async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(table)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<bool> _columnExists(String table, String column) async {
    final rows = await customSelect('PRAGMA table_info("$table")').get();
    return rows.any((row) => row.read<String>('name') == column);
  }

  static Expression<int> _realToCents(String columnName) =>
      CustomExpression<int>('CAST(ROUND("$columnName" * 100) AS INTEGER)');

  static Expression<int> _nullableRealToCents(String columnName) =>
      CustomExpression<int>(
        'CASE WHEN "$columnName" IS NULL THEN NULL '
        'ELSE CAST(ROUND("$columnName" * 100) AS INTEGER) END',
      );

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createPerformanceIndexes();
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_categories_system_key ON categories (system_key)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_budget_categories_category_id ON budget_categories (category_id)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transaction_splits_transaction_id ON transaction_splits (transaction_id)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transaction_splits_category_id ON transaction_splits (category_id)',
          );
          await _seedDefaultCategories();
          await _seedDefaultAccounts();
          await _seedDefaultExchangeRates();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createIndex(
              Index('transactions',
                  'CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_mpesa_ref ON transactions (mpesa_ref) WHERE mpesa_ref IS NOT NULL'),
            );
          }
          if (from < 3) {
            await m.addColumn(transactions, transactions.fulizaAmount);
            await m.addColumn(transactions, transactions.fulizaFee);
            await m.createTable(fulizaRecords);
          }
          if (from < 4) {
            await customStatement(
              'DELETE FROM fuliza_records WHERE id NOT IN (SELECT MAX(id) FROM fuliza_records GROUP BY mpesa_ref)',
            );
            await m.createIndex(
              Index('fuliza_records',
                  'CREATE UNIQUE INDEX IF NOT EXISTS idx_fuliza_records_mpesa_ref ON fuliza_records (mpesa_ref)'),
            );
          }
          if (from < 5) {
            await m.addColumn(categories, categories.isArchived);
            await m.addColumn(categories, categories.sortOrder);
          }
          if (from < 6) {
            await m.createTable(accounts);
            await m.addColumn(transactions, transactions.accountId);
            await m.addColumn(transactions, transactions.toAccountId);
            final mpesaId = await into(accounts).insert(
              AccountsCompanion.insert(
                name: 'M-Pesa',
                type: const Value('mpesa'),
                colorHex: const Value('#1B5E20'),
                icon: const Value('phone_android'),
                isDefault: const Value(true),
              ),
            );
            await into(accounts).insert(
              AccountsCompanion.insert(
                name: 'Cash',
                type: const Value('cash'),
                colorHex: const Value('#4CAF50'),
                icon: const Value('payments'),
              ),
            );
            await into(accounts).insert(
              AccountsCompanion.insert(
                name: 'Bank',
                type: const Value('bank'),
                colorHex: const Value('#1976D2'),
                icon: const Value('account_balance'),
              ),
            );
            await customUpdate(
              'UPDATE transactions SET account_id = ? WHERE account_id IS NULL',
              variables: [Variable.withInt(mpesaId)],
              updates: {transactions},
            );
          }
          if (from < 7) {
            await m.createTable(budgets);
            await m.addColumn(transactions, transactions.excludeFromBudget);
          }
          if (from < 8) {
            await customStatement('''
          CREATE TABLE IF NOT EXISTS recurring_transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER REFERENCES accounts(id),
            category_id INTEGER REFERENCES categories(id),
            amount REAL NOT NULL,
            type TEXT NOT NULL DEFAULT 'expense',
            payee TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            frequency TEXT NOT NULL DEFAULT 'monthly',
            interval_count INTEGER NOT NULL DEFAULT 1,
            start_date INTEGER NOT NULL,
            end_date INTEGER,
            next_due_date INTEGER NOT NULL,
            auto_record INTEGER NOT NULL DEFAULT 0,
            notify INTEGER NOT NULL DEFAULT 1,
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
            if (!await _columnExists('transactions', 'recurrence_id')) {
              await customStatement(
                'ALTER TABLE transactions ADD COLUMN recurrence_id INTEGER REFERENCES recurring_transactions(id)',
              );
            }
            if (!await _columnExists('transactions', 'is_recurring')) {
              await customStatement(
                'ALTER TABLE transactions ADD COLUMN is_recurring INTEGER NOT NULL DEFAULT 0',
              );
            }
          }
          if (from < 9) {
            await m.createTable(debts);
            await m.createTable(debtRepayments);
          }
          if (from < 10) {
            await m.addColumn(transactions, transactions.debtId);
          }
          if (from < 11) {
            await m.createTable(savingsGoals);
            await m.createTable(goalContributions);
          }
          if (from < 12) {
            await m.createTable(payeeCategoryRules);
            await m.createTable(smsInboxItems);
          }
          if (from < 13) {
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_transactions_header ON transactions (header)',
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_transactions_header_cat ON transactions (header, category_id)',
            );
          }
          if (from < 14) {
            if (!await _columnExists('categories', 'transaction_type')) {
              await m.addColumn(categories, categories.transactionType);
            }
            if (!await _columnExists('categories', 'system_key')) {
              await m.addColumn(categories, categories.systemKey);
            }
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_categories_type ON categories (transaction_type)',
            );
            // Re-seed taxonomy for existing users
            await _seedDefaultCategories();
          }
          if (from < 15) {
            await customStatement('''
              INSERT INTO categories (name, icon, color_hex, transaction_type, is_default, parent_id, sort_order)
              SELECT 'Loan Given', 'handshake', '#00838F', 'expense', 1, NULL, 0
              WHERE NOT EXISTS (
                SELECT 1 FROM categories WHERE name = 'Loan Given' AND transaction_type = 'expense'
              );
            ''');
            await customStatement('''
              INSERT INTO categories (name, icon, color_hex, transaction_type, is_default, parent_id, sort_order)
              SELECT 'Loan Repayment Received', 'handshake', '#43A047', 'income', 1, NULL, 0
              WHERE NOT EXISTS (
                SELECT 1 FROM categories WHERE name = 'Loan Repayment Received' AND transaction_type = 'income'
              );
            ''');
            await customStatement('''
              INSERT INTO categories (name, icon, color_hex, transaction_type, is_default, parent_id, sort_order)
              SELECT 'Loan Received', 'handshake', '#00838F', 'income', 1, NULL, 0
              WHERE NOT EXISTS (
                SELECT 1 FROM categories WHERE name = 'Loan Received' AND transaction_type = 'income'
              );
            ''');
          }
          if (from < 16) {
            if (!await _columnExists('debts', 'disbursement_shortfall')) {
              await m.addColumn(debts, debts.disbursementShortfall);
            }
          }
          if (from < 17) {
            // Convert all monetary REAL columns to exact INTEGER cents (KES * 100)
            // using Drift's TableMigration so SQLite column affinity becomes INTEGER.
            await m.alterTable(
              TableMigration(
                accounts,
                columnTransformer: {
                  accounts.initialBalance: _realToCents('initial_balance'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                budgets,
                columnTransformer: {
                  budgets.amount: _realToCents('amount'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                fulizaRecords,
                columnTransformer: {
                  fulizaRecords.fulizaAmount: _realToCents('fuliza_amount'),
                  fulizaRecords.accessFee: _realToCents('access_fee'),
                  fulizaRecords.outstandingTotal:
                      _realToCents('outstanding_total'),
                },
              ),
            );
            await customStatement(
              'CREATE UNIQUE INDEX IF NOT EXISTS idx_fuliza_records_mpesa_ref ON fuliza_records (mpesa_ref)',
            );
            await m.alterTable(
              TableMigration(
                recurringTransactions,
                columnTransformer: {
                  recurringTransactions.amount: _realToCents('amount'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                debts,
                columnTransformer: {
                  debts.principal: _realToCents('principal'),
                  debts.outstanding: _realToCents('outstanding'),
                  debts.interest: _realToCents('interest'),
                  debts.disbursementShortfall:
                      _realToCents('disbursement_shortfall'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                debtRepayments,
                columnTransformer: {
                  debtRepayments.amount: _realToCents('amount'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                savingsGoals,
                columnTransformer: {
                  savingsGoals.targetAmount: _realToCents('target_amount'),
                  savingsGoals.currentAmount: _realToCents('current_amount'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                goalContributions,
                columnTransformer: {
                  goalContributions.amount: _realToCents('amount'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                smsInboxItems,
                columnTransformer: {
                  smsInboxItems.parsedAmount:
                      _nullableRealToCents('parsed_amount'),
                },
              ),
            );
            await m.alterTable(
              TableMigration(
                transactions,
                columnTransformer: {
                  transactions.amount: _realToCents('amount'),
                  transactions.transactionCost:
                      _realToCents('transaction_cost'),
                  transactions.fulizaAmount: _realToCents('fuliza_amount'),
                  transactions.fulizaFee: _realToCents('fuliza_fee'),
                },
              ),
            );
            await customStatement(
              'CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_mpesa_ref ON transactions (mpesa_ref) WHERE mpesa_ref IS NOT NULL',
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_transactions_header ON transactions (header)',
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_transactions_header_cat ON transactions (header, category_id)',
            );
          }
          if (from < 18) {
            await _createPerformanceIndexes();
            await _cleanupLegacyDuplicateCategories();
            final catCount = await customSelect(
              'SELECT COUNT(*) AS cnt FROM categories',
            ).getSingle();
            if (catCount.read<int>('cnt') == 0) {
              if (!await _columnExists('categories', 'system_key')) {
                await m.addColumn(categories, categories.systemKey);
              }
              await _seedDefaultCategories();
            }
          }
          if (from < 19) {
            if (!await _columnExists('categories', 'system_key')) {
              await m.addColumn(categories, categories.systemKey);
            }
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_categories_system_key ON categories (system_key)',
            );
            await backfillCategorySystemKeys();
          }
          if (from < 20) {
            if (await _tableExists('budgets')) {
              await m.createTable(budgetCategories);
              await customStatement(
                'CREATE INDEX IF NOT EXISTS idx_budget_categories_category_id ON budget_categories (category_id)',
              );
              await customStatement(
                'INSERT OR IGNORE INTO budget_categories (budget_id, category_id) '
                'SELECT id, category_id FROM budgets WHERE category_id IS NOT NULL',
              );
            }
            await _seedV20Categories();
          }
          if (from < 21) {
            if (await _tableExists('accounts')) {
              await customStatement(
                "UPDATE accounts SET icon = 'brand_mpesa', color_hex = '#008A45' "
                "WHERE LOWER(name) = 'm-pesa' AND (icon = 'phone_android' OR color_hex = '#1B5E20')",
              );
              await customStatement(
                "UPDATE accounts SET icon = 'brand_cash', color_hex = '#2E7D32' "
                "WHERE LOWER(name) = 'cash' AND (icon = 'payments' OR color_hex = '#4CAF50')",
              );

              final bankRows = await customSelect(
                "SELECT id FROM accounts WHERE name = 'Bank' AND type = 'bank' AND is_default = 0 AND initial_balance = 0",
              ).get();
              if (bankRows.isNotEmpty) {
                final hasTxnTable = await _tableExists('transactions');
                final hasRecurringTable =
                    await _tableExists('recurring_transactions');
                final hasDebtsTable = await _tableExists('debts');
                final hasRepaymentsTable =
                    await _tableExists('debt_repayments');
                final hasGoalsTable = await _tableExists('goal_contributions');

                for (final row in bankRows) {
                  final bankId = row.read<int>('id');
                  var isReferenced = false;
                  if (hasTxnTable) {
                    final ref = await customSelect(
                      'SELECT 1 FROM transactions WHERE account_id = ? OR to_account_id = ? LIMIT 1',
                      variables: [
                        Variable.withInt(bankId),
                        Variable.withInt(bankId),
                      ],
                    ).getSingleOrNull();
                    if (ref != null) isReferenced = true;
                  }
                  if (!isReferenced && hasRecurringTable) {
                    final ref = await customSelect(
                      'SELECT 1 FROM recurring_transactions WHERE account_id = ? LIMIT 1',
                      variables: [Variable.withInt(bankId)],
                    ).getSingleOrNull();
                    if (ref != null) isReferenced = true;
                  }
                  if (!isReferenced && hasDebtsTable) {
                    final ref = await customSelect(
                      'SELECT 1 FROM debts WHERE account_id = ? LIMIT 1',
                      variables: [Variable.withInt(bankId)],
                    ).getSingleOrNull();
                    if (ref != null) isReferenced = true;
                  }
                  if (!isReferenced && hasRepaymentsTable) {
                    final ref = await customSelect(
                      'SELECT 1 FROM debt_repayments WHERE account_id = ? LIMIT 1',
                      variables: [Variable.withInt(bankId)],
                    ).getSingleOrNull();
                    if (ref != null) isReferenced = true;
                  }
                  if (!isReferenced && hasGoalsTable) {
                    final ref = await customSelect(
                      'SELECT 1 FROM goal_contributions WHERE account_id = ? LIMIT 1',
                      variables: [Variable.withInt(bankId)],
                    ).getSingleOrNull();
                    if (ref != null) isReferenced = true;
                  }
                  if (!isReferenced) {
                    await customStatement(
                      'DELETE FROM accounts WHERE id = ?',
                      [bankId],
                    );
                  }
                }
              }
            }
          }
          if (from < 22) {
            if (await _tableExists('transactions')) {
              await m.createTable(transactionSplits);
              await customStatement(
                'CREATE INDEX IF NOT EXISTS idx_transaction_splits_transaction_id ON transaction_splits (transaction_id)',
              );
              await customStatement(
                'CREATE INDEX IF NOT EXISTS idx_transaction_splits_category_id ON transaction_splits (category_id)',
              );
            }
          }
          if (from < 23) {
            if (await _tableExists('budget_categories') &&
                !await _columnExists('budget_categories', 'cap_amount')) {
              await m.addColumn(budgetCategories, budgetCategories.capAmount);
            }
          }
          if (from < 24) {
            if (!await _tableExists('exchange_rates')) {
              await m.createTable(exchangeRates);
            }
            await _seedDefaultExchangeRates();
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _createPerformanceIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_header ON transactions (header)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_header_cat ON transactions (header, category_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_categories_type ON categories (transaction_type)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions (transaction_date)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_account_id ON transactions (account_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_to_account_id ON transactions (to_account_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_category_id ON transactions (category_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_debt_id ON transactions (debt_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_debt_repayments_debt_id ON debt_repayments (debt_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_goal_contributions_goal_id ON goal_contributions (goal_id)',
    );
  }

  Future<void> _cleanupLegacyDuplicateCategories() async {
    // Cleanup: migrate foreign keys pointing to legacy duplicate categories, then remove them
    await customStatement('''
      UPDATE transactions
      SET category_id = (
        SELECT new_c.id FROM categories new_c
        JOIN categories old_c ON old_c.name = new_c.name
        WHERE old_c.id = transactions.category_id
          AND old_c.id != new_c.id
          AND old_c.name IN ('Transport', 'Health', 'Education', 'Other')
        ORDER BY new_c.id DESC LIMIT 1
      )
      WHERE category_id IN (
        SELECT old_c.id FROM categories old_c
        WHERE old_c.name IN ('Transport', 'Health', 'Education', 'Other')
          AND old_c.id NOT IN (
            SELECT MAX(id) FROM categories GROUP BY name
          )
      );
    ''');

    await customStatement('''
      UPDATE recurring_transactions
      SET category_id = (
        SELECT new_c.id FROM categories new_c
        JOIN categories old_c ON old_c.name = new_c.name
        WHERE old_c.id = recurring_transactions.category_id
          AND old_c.id != new_c.id
          AND old_c.name IN ('Transport', 'Health', 'Education', 'Other')
        ORDER BY new_c.id DESC LIMIT 1
      )
      WHERE category_id IN (
        SELECT old_c.id FROM categories old_c
        WHERE old_c.name IN ('Transport', 'Health', 'Education', 'Other')
          AND old_c.id NOT IN (
            SELECT MAX(id) FROM categories GROUP BY name
          )
      );
    ''');

    await customStatement('''
      UPDATE budgets
      SET category_id = (
        SELECT new_c.id FROM categories new_c
        JOIN categories old_c ON old_c.name = new_c.name
        WHERE old_c.id = budgets.category_id
          AND old_c.id != new_c.id
          AND old_c.name IN ('Transport', 'Health', 'Education', 'Other')
        ORDER BY new_c.id DESC LIMIT 1
      )
      WHERE category_id IN (
        SELECT old_c.id FROM categories old_c
        WHERE old_c.name IN ('Transport', 'Health', 'Education', 'Other')
          AND old_c.id NOT IN (
            SELECT MAX(id) FROM categories GROUP BY name
          )
      );
    ''');

    // Delete obsolete and duplicate old categories
    await customStatement('''
      DELETE FROM categories
      WHERE name IN ('Food & Dining', 'Shopping', 'Bills & Utilities', 'Entertainment', 'Savings', 'Income', 'Transfer')
        AND is_default = 1
        AND id NOT IN (SELECT DISTINCT category_id FROM transactions WHERE category_id IS NOT NULL);
    ''');

    // Remove duplicate older rows of Transport, Health, Education, Other (keep the newest)
    await customStatement('''
      DELETE FROM categories
      WHERE name IN ('Transport', 'Health', 'Education', 'Other')
        AND is_default = 1
        AND id NOT IN (
          SELECT MAX(id) FROM categories GROUP BY name, transaction_type
        )
        AND id NOT IN (SELECT DISTINCT category_id FROM transactions WHERE category_id IS NOT NULL);
    ''');
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'budget_app_db',
      native: DriftNativeOptions(
        setup: (db) {
          db.execute('PRAGMA journal_mode = WAL;');
          db.execute('PRAGMA synchronous = NORMAL;');
          db.execute('PRAGMA temp_store = MEMORY;');
          db.execute('PRAGMA cache_size = -4000;');
          db.execute('PRAGMA foreign_keys = ON;');
        },
      ),
    );
  }

  /// Populates [Categories.systemKey] on built-in loan categories when missing
  /// (e.g. during v19 migration or after restoring an older backup snapshot).
  Future<void> backfillCategorySystemKeys() async {
    const entries = <(String key, String name, String type)>[
      (CategorySystemKeys.loanGiven, 'loan given', 'expense'),
      (CategorySystemKeys.loanReceived, 'loan received', 'income'),
      (CategorySystemKeys.loanRepayment, 'loan repayment', 'expense'),
      (
        CategorySystemKeys.loanRepaymentReceived,
        'loan repayment received',
        'income',
      ),
    ];
    for (final (key, name, type) in entries) {
      await customUpdate(
        'UPDATE categories SET system_key = ? '
        'WHERE system_key IS NULL AND LOWER(name) = ? AND transaction_type = ?',
        variables: [
          Variable.withString(key),
          Variable.withString(name),
          Variable.withString(type),
        ],
        updates: {categories},
      );
    }
  }

  Future<void> _seedDefaultCategories() async {
    CategoriesCompanion cat(
      String name,
      String icon,
      String color, {
      int? parentId,
      String type = 'expense',
      String? systemKey,
    }) =>
        CategoriesCompanion.insert(
          name: name,
          icon: Value(icon),
          colorHex: Value(color),
          transactionType: Value(type),
          systemKey: Value(systemKey),
          isDefault: const Value(true),
          parentId: Value(parentId),
        );

    Future<int> addParent(
      String name,
      String icon,
      String color, {
      String type = 'expense',
    }) =>
        into(categories).insert(cat(name, icon, color, type: type));

    // Insert parent categories that need generated IDs for subcategories.
    final food = await addParent('Food & Groceries', 'local_grocery_store', '#E53935');
    final housing = await addParent('Housing', 'home', '#5D4037');
    final utilities = await addParent('Utilities & Bills', 'bolt', '#F4511E');
    final transport = await addParent('Transport', 'directions_car', '#1E88E5');
    final health = await addParent('Health', 'favorite', '#E91E63');
    final education = await addParent('Education', 'school', '#00897B');
    final family = await addParent('Family & Dependants', 'groups', '#8E24AA');
    final lifestyle = await addParent('Personal & Lifestyle', 'checkroom', '#D81B60');
    final fees = await addParent('Fees & Charges', 'money_off', '#78909C');
    final debtRepay = await addParent('Debt Repayment', 'credit_card', '#C62828');
    final business = await addParent('Business', 'store', '#00ACC1');
    final gifts = await addParent('Gifts & Treats', 'card_giftcard', '#FB8C00');
    final misc = await addParent('Miscellaneous', 'widgets', '#5E35B1');
    final otherExp = await addParent('Other', 'more_horiz', '#757575');
    final investments = await addParent('Investments', 'savings', '#1B5E20', type: 'income');

    // Batch-insert all remaining subcategories & standalone categories in one round-trip.
    await batch((b) {
      b.insertAll(categories, [
        // 1. Food & Groceries
        cat('Supermarket', 'shopping_cart', '#E53935', parentId: food),
        cat('Market / Mama Mboga', 'store', '#E53935', parentId: food),
        cat('Eating Out', 'restaurant', '#E53935', parentId: food),
        cat('Delivery (Glovo/Uber Eats)', 'delivery_dining', '#E53935', parentId: food),
        cat('Snacks & Drinks', 'local_cafe', '#E53935', parentId: food),

        // 2. Housing
        cat('Rent', 'home', '#5D4037', parentId: housing),
        cat('Service Charge', 'receipt_long', '#5D4037', parentId: housing),
        cat('Repairs & Maintenance', 'build', '#5D4037', parentId: housing),
        cat('Furniture & Household Items', 'chair', '#5D4037', parentId: housing),

        // 3. Utilities & Bills
        cat('Electricity (KPLC tokens)', 'bolt', '#F4511E', parentId: utilities),
        cat('Water', 'water_drop', '#F4511E', parentId: utilities),
        cat('Internet / WiFi', 'wifi', '#F4511E', parentId: utilities),
        cat('Airtime & Bundles', 'phone_android', '#F4511E', parentId: utilities),
        cat('TV (DStv/Showmax)', 'tv', '#F4511E', parentId: utilities),

        // 4. Transport
        cat('Matatu / Bus', 'directions_bus', '#1E88E5', parentId: transport),
        cat('Boda / Uber / Bolt', 'local_taxi', '#1E88E5', parentId: transport),
        cat('Fuel', 'local_gas_station', '#1E88E5', parentId: transport),
        cat('Parking', 'local_parking', '#1E88E5', parentId: transport),
        cat('Car Maintenance & Insurance', 'build', '#1E88E5', parentId: transport),

        // 5. Health
        cat('Hospital / Clinic', 'local_hospital', '#E91E63', parentId: health),
        cat('Pharmacy', 'medication', '#E91E63', parentId: health),
        cat('SHA / Insurance', 'security', '#E91E63', parentId: health),
        cat('Fitness', 'fitness_center', '#E91E63', parentId: health),

        // 6. Education
        cat('School Fees', 'school', '#00897B', parentId: education),
        cat('Books & Supplies', 'menu_book', '#00897B', parentId: education),
        cat('Courses & Training', 'laptop', '#00897B', parentId: education),

        // 7. Family & Dependants
        cat('Upkeep / Remittances', 'send', '#8E24AA', parentId: family),
        cat('Childcare', 'face', '#8E24AA', parentId: family),
        cat('Gifts & Support', 'card_giftcard', '#8E24AA', parentId: family),
        cat('Harambee / Contributions', 'groups', '#8E24AA', parentId: family),

        // 8. Personal & Lifestyle
        cat('Clothing', 'checkroom', '#D81B60', parentId: lifestyle),
        cat('Beauty & Grooming', 'face', '#D81B60', parentId: lifestyle),
        cat('Entertainment', 'movie', '#D81B60', parentId: lifestyle),
        cat('Subscriptions', 'repeat', '#D81B60', parentId: lifestyle),
        cat('Travel & Holidays', 'flight', '#D81B60', parentId: lifestyle),
        cat('Betting / Gaming', 'videogame_asset', '#D81B60', parentId: lifestyle),

        // 9. Fees & Charges
        cat('M-Pesa Transaction Fees', 'receipt_long', '#78909C', parentId: fees),
        cat('Withdrawal Fees', 'payments', '#78909C', parentId: fees),
        cat('Bank Fees', 'account_balance', '#78909C', parentId: fees),
        cat('Fuliza / Overdraft Fees', 'sync_problem', '#78909C', parentId: fees),
        cat('Excise Duty', 'account_balance_wallet', '#78909C', parentId: fees),

        // 10. Debt Repayment
        cat(
          'Loan Repayment',
          'handshake',
          '#C62828',
          parentId: debtRepay,
          systemKey: CategorySystemKeys.loanRepayment,
        ),
        cat('Fuliza Repayment', 'sync', '#C62828', parentId: debtRepay),
        cat('Mobile Loans (Tala/Branch/M-Shwari)', 'phone_android', '#C62828', parentId: debtRepay),
        cat('Credit Card', 'credit_card', '#C62828', parentId: debtRepay),

        // 11. Business
        cat('Stock / Supplies', 'inventory_2', '#00ACC1', parentId: business),
        cat('Operating Costs', 'receipt_long', '#00ACC1', parentId: business),
        cat('Staff', 'groups', '#00ACC1', parentId: business),
        cat('Licences & Taxes', 'account_balance', '#00ACC1', parentId: business),

        // 12. Gifts & Treats
        cat('Treats & Buying for Friends', 'volunteer_activism', '#FB8C00', parentId: gifts),
        cat('Gifts & Presents', 'card_giftcard', '#FB8C00', parentId: gifts),
        cat('Donations & Charity', 'favorite', '#FB8C00', parentId: gifts),

        // 13. Miscellaneous
        cat('Impulse / Unplanned', 'shopping_bag', '#5E35B1', parentId: misc),
        cat('Random / One-off', 'more_horiz', '#5E35B1', parentId: misc),

        // 14. Other (Expense)
        cat('Uncategorized', 'help_outline', '#757575', parentId: otherExp),
        cat(
          'Loan Given',
          'handshake',
          '#00838F',
          systemKey: CategorySystemKeys.loanGiven,
        ),

        // INCOME CATEGORIES & SUBCATEGORIES
        cat('Salary', 'work', '#43A047', type: 'income'),
        cat('Business / Side Hustle', 'store', '#2E7D32', type: 'income'),
        cat('Received Money', 'volunteer_activism', '#388E3C', type: 'income'),
        cat('Interest', 'trending_up', '#1B5E20', parentId: investments, type: 'income'),
        cat('Dividends', 'attach_money', '#1B5E20', parentId: investments, type: 'income'),
        cat('Sacco Returns', 'groups', '#1B5E20', parentId: investments, type: 'income'),
        cat('Money Market (MMF)', 'account_balance', '#1B5E20', parentId: investments, type: 'income'),
        cat('Rent Received', 'home', '#1B5E20', parentId: investments, type: 'income'),
        cat('Gifts & Refunds', 'card_giftcard', '#66BB6A', type: 'income'),
        cat('Other Income', 'add_circle_outline', '#81C784', type: 'income'),
        cat(
          'Loan Repayment Received',
          'handshake',
          '#43A047',
          type: 'income',
          systemKey: CategorySystemKeys.loanRepaymentReceived,
        ),
        cat(
          'Loan Received',
          'handshake',
          '#00838F',
          type: 'income',
          systemKey: CategorySystemKeys.loanReceived,
        ),

        // TRANSFER CATEGORIES
        cat('Savings / Chama / Sacco Contribution', 'savings', '#0277BD', type: 'transfer'),
        cat('Own-account transfer (M-Pesa ↔ bank ↔ cash)', 'swap_horiz', '#455A64', type: 'transfer'),
        cat('Loan received (borrowed principal)', 'account_balance', '#00838F', type: 'transfer'),
      ]);
    });
  }

  Future<void> _seedV20Categories() async {
    Future<int> ensureParent(String name, String icon, String color) async {
      final existing = await customSelect(
        "SELECT id FROM categories WHERE LOWER(name) = ? AND transaction_type = 'expense' LIMIT 1",
        variables: [Variable.withString(name.toLowerCase())],
      ).getSingleOrNull();
      if (existing != null) return existing.read<int>('id');
      return into(categories).insert(
        CategoriesCompanion.insert(
          name: name,
          icon: Value(icon),
          colorHex: Value(color),
          transactionType: const Value('expense'),
          isDefault: const Value(true),
        ),
      );
    }

    Future<void> ensureChild(
      int parentId,
      String name,
      String icon,
      String color,
    ) async {
      final existing = await customSelect(
        'SELECT id FROM categories WHERE parent_id = ? AND LOWER(name) = ? LIMIT 1',
        variables: [
          Variable.withInt(parentId),
          Variable.withString(name.toLowerCase()),
        ],
      ).getSingleOrNull();
      if (existing != null) return;
      await into(categories).insert(
        CategoriesCompanion.insert(
          name: name,
          icon: Value(icon),
          colorHex: Value(color),
          transactionType: const Value('expense'),
          isDefault: const Value(true),
          parentId: Value(parentId),
        ),
      );
    }

    final giftsId = await ensureParent('Gifts & Treats', 'card_giftcard', '#FB8C00');
    await ensureChild(giftsId, 'Treats & Buying for Friends', 'volunteer_activism', '#FB8C00');
    await ensureChild(giftsId, 'Gifts & Presents', 'card_giftcard', '#FB8C00');
    await ensureChild(giftsId, 'Donations & Charity', 'favorite', '#FB8C00');

    final miscId = await ensureParent('Miscellaneous', 'widgets', '#5E35B1');
    await ensureChild(miscId, 'Impulse / Unplanned', 'shopping_bag', '#5E35B1');
    await ensureChild(miscId, 'Random / One-off', 'more_horiz', '#5E35B1');
  }

  Future<void> _seedDefaultAccounts() async {
    final existing = await (select(accounts)..limit(1)).get();
    if (existing.isNotEmpty) return;
    await batch((b) {
      b.insertAll(accounts, [
        AccountsCompanion.insert(
          name: 'M-Pesa',
          type: const Value('mpesa'),
          colorHex: const Value('#008A45'),
          icon: const Value('brand_mpesa'),
          isDefault: const Value(true),
        ),
        AccountsCompanion.insert(
          name: 'Cash',
          type: const Value('cash'),
          colorHex: const Value('#2E7D32'),
          icon: const Value('brand_cash'),
        ),
      ]);
    });
  }

  Future<void> _seedDefaultExchangeRates() async {
    await batch((b) {
      b.insertAll(
        exchangeRates,
        [
          for (final entry in CurrencyConverter.defaultRatesScaled.entries)
            ExchangeRatesCompanion.insert(
              currencyCode: entry.key,
              rateToKesScaled: entry.value,
            ),
        ],
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Wipes all user data across every table in foreign-key-safe order and
  /// re-seeds default categories, accounts, and exchange rates.
  Future<void> resetAllData() async {
    await transaction(() async {
      await delete(transactionSplits).go();
      await delete(budgetCategories).go();
      await delete(debtRepayments).go();
      await delete(goalContributions).go();
      await delete(fulizaRecords).go();
      await delete(transactions).go();
      await delete(budgets).go();
      await delete(debts).go();
      await delete(savingsGoals).go();
      await delete(recurringTransactions).go();
      await delete(payeeCategoryRules).go();
      await delete(smsInboxItems).go();
      await delete(accounts).go();
      await delete(categories).go();
      await delete(exchangeRates).go();
    });
    await _seedDefaultCategories();
    await _seedDefaultAccounts();
    await _seedDefaultExchangeRates();
  }

  /// Watches [tables] using a unique SQL cache key per sorted table set so
  /// unrelated watchers never collide in Drift's `StreamQueryStore`.
  Stream<T> watchTables<T>(
    Set<ResultSetImplementation> tables,
    Future<T> Function() fetch,
  ) {
    final sortedNames = tables.map((t) => t.entityName).toList()..sort();
    final key = sortedNames.join(',');
    return customSelect(
      'SELECT 1 /* watch:$key */',
      readsFrom: tables,
    ).watch().asyncMap((_) => fetch());
  }
}
