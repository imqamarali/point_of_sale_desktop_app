import 'package:flutter/material.dart';
import '../../services/crm_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/sales_management_service.dart';
import '../../models/customer.dart';
import '../../models/customer_ledger_entry.dart';
import '../../models/pos_billing.dart';
import '../../models/sales_invoice.dart';
import '../../models/receipt.dart';
import '../../models/sales_return.dart';
import '../../widgets/custom_dialog.dart';
import 'package:point_of_sale/theme/ace.dart';

class CustomerLedgerScreen extends StatefulWidget {
  const CustomerLedgerScreen({super.key});

  @override
  State<CustomerLedgerScreen> createState() => _CustomerLedgerScreenState();
}

class _CustomerLedgerScreenState extends State<CustomerLedgerScreen> {
  List<Customer> _customers = [];
  List<CustomerLedgerEntry> _ledgerEntries = [];
  List<CustomerLedgerEntry> _displayedLedgerEntries = [];
  String? _selectedCustomerId;
  bool _isLoading = true;
  bool _isSearching = false;
  String _currencySymbol = '\$';
  DateTime? _startDate;
  DateTime? _endDate;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _loadCurrencySymbol();
    _loadData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload data when screen becomes visible to show real-time updates
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadData();
      }
    });
  }

  List<CustomerLedgerEntry> _filterLedgerEntries() {
    var entries = _ledgerEntries;

    // Filter by date range if set
    if (_startDate != null || _endDate != null) {
      entries = entries.where((entry) {
        if (_startDate != null) {
          final startDateOnly =
              DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
          final entryDateOnly =
              DateTime(entry.date.year, entry.date.month, entry.date.day);
          if (entryDateOnly.isBefore(startDateOnly)) {
            return false;
          }
        }
        if (_endDate != null) {
          final endDateOnly =
              DateTime(_endDate!.year, _endDate!.month, _endDate!.day);
          final entryDateOnly =
              DateTime(entry.date.year, entry.date.month, entry.date.day);
          if (entryDateOnly.isAfter(endDateOnly)) {
            return false;
          }
        }
        return true;
      }).toList();
    }

    return entries;
  }

  Future<void> _performSearch() async {
    if (_selectedCustomerId == null) {
      if (mounted) {
        setState(() {
          _displayedLedgerEntries = [];
          _hasSearched = true;
          _isSearching = false;
        });
      }
      return;
    }

    setState(() {
      _isSearching = true;
    });

    // Sync ledger from sales and payment transactions before searching
    final customer = _customers.firstWhere(
      (c) => c.id == _selectedCustomerId,
      orElse: () => Customer(
        id: '',
        name: '',
        createdAt: DateTime.now(),
      ),
    );
    if (customer.id.isNotEmpty) {
      // Sync ledger from all sources: POS billings, sales invoices, returns, and payment transactions
      await CrmManagementService.syncLedgerFromSales(
          customer.name, customer.id);
      if (mounted) {
        setState(() {
          _ledgerEntries =
              CrmManagementService.getCustomerLedger(_selectedCustomerId!);
          _displayedLedgerEntries = _filterLedgerEntries();
          _hasSearched = true;
          _isSearching = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _loadCurrencySymbol() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      if (mounted) {
        setState(() {
          _currencySymbol = SettingsService.getCurrencySymbol();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _currencySymbol = '\$';
        });
      }
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await CrmManagementService.initialize();
      if (mounted) {
        setState(() {
          _customers = CrmManagementService.getCustomers();
        });

        // Sync ledger from sales if customer is selected
        if (_selectedCustomerId != null) {
          final customer = _customers.firstWhere(
            (c) => c.id == _selectedCustomerId,
            orElse: () => Customer(
              id: '',
              name: '',
              createdAt: DateTime.now(),
            ),
          );
          if (customer.id.isNotEmpty) {
            await CrmManagementService.syncLedgerFromSales(
                customer.name, customer.id);
          }
        }

        if (mounted) {
          setState(() {
            if (_selectedCustomerId != null) {
              _ledgerEntries =
                  CrmManagementService.getCustomerLedger(_selectedCustomerId!);
            } else {
              _ledgerEntries = [];
            }
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _onCustomerSelected(String? customerId) async {
    setState(() {
      _selectedCustomerId = customerId;
      _isLoading = true;
      _displayedLedgerEntries = [];
      _ledgerEntries = [];
    });

    if (customerId != null) {
      // Sync ledger from sales before loading
      final customer = _customers.firstWhere(
        (c) => c.id == customerId,
        orElse: () => Customer(
          id: '',
          name: '',
          createdAt: DateTime.now(),
        ),
      );
      if (customer.id.isNotEmpty) {
        // Sync ledger from sales and payment transactions
        await CrmManagementService.syncLedgerFromSales(
            customer.name, customer.id);
      }

      if (mounted) {
        setState(() {
          _ledgerEntries = CrmManagementService.getCustomerLedger(customerId);
          _displayedLedgerEntries = _filterLedgerEntries();
          _hasSearched = true;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasSearched = false;
        });
      }
    }
  }

  Future<void> _selectStartDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
      });
    }
  }

  Future<void> _selectEndDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? (_startDate ?? DateTime.now()),
      firstDate: _startDate ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  void _clearDates() {
    setState(() {
      _startDate = null;
      _endDate = null;
      _hasSearched = false;
      _displayedLedgerEntries = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Customer Selector, Date Filters, and Search
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Column(
              children: [
                // Title Row
                const Row(
                  children: [
                    Text(
                      'Customer Ledger',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Customer Dropdown, Date Filters, and Search Button Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Customer Dropdown
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 40,
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedCustomerId,
                          decoration: InputDecoration(
                            hintText: 'Select Customer',
                            hintStyle: const TextStyle(fontSize: 11),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                              borderSide: BorderSide(color: theme.dividerColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                              borderSide: BorderSide(
                                  color: theme.primaryColor, width: 1.2),
                            ),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.0,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                          items: _customers.map((customer) {
                            return DropdownMenuItem<String>(
                              value: customer.id,
                              child: Text(
                                customer.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (customerId) {
                            _onCustomerSelected(customerId);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Date From
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _selectStartDate();
                          _performSearch();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: theme.dividerColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.calendar_today, size: 14),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _startDate != null
                                    ? _startDate!.toString().split(' ')[0]
                                    : 'Date From',
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Date To
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _selectEndDate();
                          _performSearch();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: theme.dividerColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.calendar_today, size: 14),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _endDate != null
                                    ? _endDate!.toString().split(' ')[0]
                                    : 'Date To',
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Search/Refresh Button
                    SizedBox(
                      height: 40,
                      width: 40,
                      child: IconButton(
                        onPressed: () {
                          _performSearch();
                        },
                        icon: _isSearching
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      theme.primaryColor),
                                ),
                              )
                            : const Icon(Icons.search, size: 18),
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor:
                              theme.primaryColor.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Ledger Table
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _selectedCustomerId == null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_search,
                                size: 64,
                                color: theme.textTheme.bodyMedium?.color
                                    ?.withValues(alpha: 0.3)),
                            const SizedBox(height: 10),
                            Text(
                              'Select a customer to view ledger',
                              style: TextStyle(
                                  fontSize: 16,
                                  color: theme.textTheme.bodyMedium?.color),
                            ),
                          ],
                        ),
                      )
                    : _displayedLedgerEntries.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.receipt_long_outlined,
                                    size: 64,
                                    color: theme.textTheme.bodyMedium?.color
                                        ?.withValues(alpha: 0.3)),
                                const SizedBox(height: 10),
                                Text(
                                  _ledgerEntries.isEmpty
                                      ? 'No ledger entries found for this customer'
                                      : 'No ledger entries found for the selected date range',
                                  style: TextStyle(
                                      fontSize: 16,
                                      color: theme.textTheme.bodyMedium?.color),
                                ),
                                if (_ledgerEntries.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      'Ledger entries are created from POS sales and payment transactions',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: theme
                                              .textTheme.bodyMedium?.color
                                              ?.withValues(alpha: 0.7)),
                                    ),
                                  ),
                              ],
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              return Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  border: Border.all(color: theme.dividerColor),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.vertical,
                                  child: SizedBox(
                                    width: constraints.maxWidth,
                                    child: DataTable(
                                      border: Ace.tableBorder(context),
                                      columnSpacing: 12,
                                      horizontalMargin: 16,
                                      columns: const [
                                        DataColumn(
                                            label: Text('Date',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Type',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Time',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Debit',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Credit',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Balance',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Reference',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Description',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                        DataColumn(
                                            label: Text('Action',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13))),
                                      ],
                                      rows:
                                          _displayedLedgerEntries.map((entry) {
                                        return DataRow(
                                          onSelectChanged: (selected) {
                                            if (selected == true) {
                                              _showLedgerEntryDetails(entry);
                                            }
                                          },
                                          cells: [
                                            DataCell(Text(
                                                '${entry.date.day}/${entry.date.month}/${entry.date.year}',
                                                style: const TextStyle(
                                                    fontSize: 12))),
                                            DataCell(
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                  color:
                                                      _getTypeColor(entry.type)
                                                          .withValues(
                                                              alpha: 0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  border: Border.all(
                                                    color: _getTypeColor(
                                                            entry.type)
                                                        .withValues(alpha: 0.3),
                                                  ),
                                                ),
                                                child: Text(
                                                  entry.type,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: _getTypeColor(
                                                        entry.type),
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            DataCell(Text(
                                                '${entry.date.hour.toString().padLeft(2, '0')}:${entry.date.minute.toString().padLeft(2, '0')}',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: theme.textTheme
                                                        .bodyMedium?.color
                                                        ?.withValues(
                                                            alpha: 0.7)))),
                                            DataCell(Text(
                                                entry.debit > 0
                                                    ? '$_currencySymbol${entry.debit.toStringAsFixed(2)}'
                                                    : '-',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: entry.debit > 0
                                                        ? Colors.green.shade700
                                                        : null))),
                                            DataCell(Text(
                                                entry.credit > 0
                                                    ? '$_currencySymbol${entry.credit.toStringAsFixed(2)}'
                                                    : '-',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: entry.credit > 0
                                                        ? Colors.red.shade700
                                                        : null))),
                                            DataCell(Text(
                                                '$_currencySymbol${entry.balance.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight:
                                                        FontWeight.w500))),
                                            DataCell(Text(
                                                entry.reference ?? '-',
                                                style: const TextStyle(
                                                    fontSize: 12))),
                                            DataCell(ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                  maxWidth: 200),
                                              child: Text(
                                                  entry.description ?? '-',
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1),
                                            )),
                                            DataCell(
                                              entry.reference != null
                                                  ? IconButton(
                                                      icon: const Icon(
                                                          Icons.open_in_new,
                                                          size: 18),
                                                      onPressed: () {
                                                        _showLedgerEntryDetails(
                                                            entry);
                                                      },
                                                      tooltip: 'View Details',
                                                      padding: EdgeInsets.zero,
                                                      constraints:
                                                          const BoxConstraints(),
                                                    )
                                                  : const SizedBox.shrink(),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLedgerEntryDetails(CustomerLedgerEntry entry) async {
    // Load the corresponding sale/billing/receipt/return based on entry type and reference
    if (entry.type == 'Sale' && entry.reference != null) {
      await SalesManagementService.initialize();

      // Try to find POS Billing first
      final posBillings = SalesManagementService.getPosBillings();
      final posBilling = posBillings.firstWhere(
        (b) => b.saleNumber == entry.reference,
        orElse: () => PosBilling(
          id: '',
          saleNumber: '',
          items: [],
          subtotal: 0.0,
          taxAmount: 0.0,
          discountAmount: 0.0,
          totalAmount: 0.0,
          paymentMethod: '',
          status: '',
          createdAt: DateTime.now(),
          createdBy: '',
        ),
      );

      if (posBilling.id.isNotEmpty) {
        await _showPosBillingDetails(posBilling);
        return;
      }

      // Try to find Sales Invoice
      final salesInvoices = SalesManagementService.getSalesInvoices();
      final salesInvoice = salesInvoices.firstWhere(
        (inv) => inv.invoiceNumber == entry.reference,
        orElse: () => SalesInvoice(
          id: '',
          invoiceNumber: '',
          items: [],
          subtotal: 0.0,
          taxAmount: 0.0,
          discountAmount: 0.0,
          shippingAmount: 0.0,
          totalAmount: 0.0,
          invoiceDate: DateTime.now(),
          dueDate: DateTime.now(),
          status: '',
          createdAt: DateTime.now(),
          createdBy: '',
        ),
      );

      if (salesInvoice.id.isNotEmpty) {
        await _showSalesInvoiceDetails(salesInvoice);
        return;
      }
    } else if (entry.type == 'Payment' && entry.reference != null) {
      await SalesManagementService.initialize();
      final receipts = SalesManagementService.getReceipts();
      final receipt = receipts.firstWhere(
        (r) => r.receiptNumber == entry.reference,
        orElse: () => Receipt(
          id: '',
          receiptNumber: '',
          saleId: '',
          amount: 0.0,
          paymentMethod: '',
          paymentDate: DateTime.now(),
          status: '',
          createdAt: DateTime.now(),
          createdBy: '',
        ),
      );

      if (receipt.id.isNotEmpty) {
        await _showReceiptDetails(receipt);
        return;
      }
    } else if (entry.type == 'Return' && entry.reference != null) {
      await SalesManagementService.initialize();
      final salesReturns = SalesManagementService.getSalesReturns();
      final salesReturn = salesReturns.firstWhere(
        (sr) => sr.returnNumber == entry.reference,
        orElse: () => SalesReturn(
          id: '',
          returnNumber: '',
          originalSaleId: '',
          items: [],
          subtotal: 0.0,
          taxAmount: 0.0,
          totalAmount: 0.0,
          reason: '',
          status: '',
          createdAt: DateTime.now(),
          createdBy: '',
        ),
      );

      if (salesReturn.id.isNotEmpty) {
        await _showSalesReturnDetails(salesReturn);
        return;
      }
    }

    _viewReferenceDetails(entry);
  }

  Future<void> _showPosBillingDetails(PosBilling billing) async {
    final theme = Theme.of(context);

    Widget kv(String k, String v) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                k,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
                ),
              ),
            ),
            Expanded(
              child: Text(
                v,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.textTheme.bodyMedium?.color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget totalRow(String label, String value, {bool isBold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    await CustomDialog.show(
      context: context,
      title: 'POS Sale: ${billing.saleNumber}',
      icon: Icons.point_of_sale,
      width: 860,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          kv('Customer', billing.customerName ?? 'Walk-in'),
          kv('Payment Method', billing.paymentMethod),
          kv(
            'Payment Ref',
            (billing.paymentReference ?? '').trim().isEmpty
                ? '-'
                : billing.paymentReference!.trim(),
          ),
          kv('Status', billing.status),
          if ((billing.notes ?? '').trim().isNotEmpty)
            kv('Notes', billing.notes!.trim()),
          kv(
            'Date',
            '${billing.createdAt.day}/${billing.createdAt.month}/${billing.createdAt.year} ${billing.createdAt.hour.toString().padLeft(2, '0')}:${billing.createdAt.minute.toString().padLeft(2, '0')}',
          ),
          const Divider(height: 24),
          Text(
            'Items',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              border: Ace.tableBorder(context),
              headingRowHeight: 34,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 44,
              columns: const [
                DataColumn(label: Text('Product')),
                DataColumn(label: Text('SKU')),
                DataColumn(label: Text('Qty')),
                DataColumn(label: Text('Unit')),
                DataColumn(label: Text('Discount')),
                DataColumn(label: Text('Total')),
              ],
              rows: billing.items.map((it) {
                return DataRow(
                  cells: [
                    DataCell(Text(it.productName)),
                    DataCell(Text(it.productSku)),
                    DataCell(Text('${it.quantity}')),
                    DataCell(Text(
                        '$_currencySymbol${it.unitPrice.toStringAsFixed(2)}')),
                    DataCell(Text(
                        '$_currencySymbol${it.discount.toStringAsFixed(2)}')),
                    DataCell(
                        Text('$_currencySymbol${it.total.toStringAsFixed(2)}')),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 260,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Column(
                children: [
                  totalRow(
                    'Subtotal',
                    '$_currencySymbol${billing.subtotal.toStringAsFixed(2)}',
                  ),
                  totalRow(
                    'Tax',
                    '$_currencySymbol${billing.taxAmount.toStringAsFixed(2)}',
                  ),
                  totalRow(
                    'Discount',
                    '$_currencySymbol${billing.discountAmount.toStringAsFixed(2)}',
                  ),
                  const Divider(height: 16),
                  totalRow(
                    'Total',
                    '$_currencySymbol${billing.totalAmount.toStringAsFixed(2)}',
                    isBold: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      actions: const [
        CustomDialogAction(label: 'Close', isPrimary: true),
      ],
    );
  }

  Future<void> _showSalesInvoiceDetails(SalesInvoice invoice) async {
    final theme = Theme.of(context);

    Widget kv(String k, String v) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                k,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
                ),
              ),
            ),
            Expanded(
              child: Text(
                v,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.textTheme.bodyMedium?.color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget totalRow(String label, String value, {bool isBold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    await CustomDialog.show(
      context: context,
      title: 'Sales Invoice: ${invoice.invoiceNumber}',
      icon: Icons.receipt_long,
      width: 860,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          kv('Customer', invoice.customerName ?? 'Walk-in'),
          if (invoice.customerEmail != null)
            kv('Email', invoice.customerEmail!),
          if (invoice.customerPhone != null)
            kv('Phone', invoice.customerPhone!),
          if (invoice.customerAddress != null)
            kv('Address', invoice.customerAddress!),
          kv('Status', invoice.status),
          kv('Invoice Date',
              '${invoice.invoiceDate.day}/${invoice.invoiceDate.month}/${invoice.invoiceDate.year}'),
          kv('Due Date',
              '${invoice.dueDate.day}/${invoice.dueDate.month}/${invoice.dueDate.year}'),
          if (invoice.paymentTerms != null)
            kv('Payment Terms', invoice.paymentTerms!),
          if ((invoice.notes ?? '').trim().isNotEmpty)
            kv('Notes', invoice.notes!.trim()),
          const Divider(height: 24),
          Text(
            'Items',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              border: Ace.tableBorder(context),
              headingRowHeight: 34,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 44,
              columns: const [
                DataColumn(label: Text('Product')),
                DataColumn(label: Text('SKU')),
                DataColumn(label: Text('Qty')),
                DataColumn(label: Text('Unit')),
                DataColumn(label: Text('Discount')),
                DataColumn(label: Text('Total')),
              ],
              rows: invoice.items.map((it) {
                return DataRow(
                  cells: [
                    DataCell(Text(it.productName)),
                    DataCell(Text(it.productSku)),
                    DataCell(Text('${it.quantity}')),
                    DataCell(Text(
                        '$_currencySymbol${it.unitPrice.toStringAsFixed(2)}')),
                    DataCell(Text(
                        '$_currencySymbol${it.discount.toStringAsFixed(2)}')),
                    DataCell(
                        Text('$_currencySymbol${it.total.toStringAsFixed(2)}')),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 260,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Column(
                children: [
                  totalRow(
                    'Subtotal',
                    '$_currencySymbol${invoice.subtotal.toStringAsFixed(2)}',
                  ),
                  totalRow(
                    'Tax',
                    '$_currencySymbol${invoice.taxAmount.toStringAsFixed(2)}',
                  ),
                  totalRow(
                    'Discount',
                    '$_currencySymbol${invoice.discountAmount.toStringAsFixed(2)}',
                  ),
                  if (invoice.shippingAmount > 0)
                    totalRow(
                      'Shipping',
                      '$_currencySymbol${invoice.shippingAmount.toStringAsFixed(2)}',
                    ),
                  const Divider(height: 16),
                  totalRow(
                    'Total',
                    '$_currencySymbol${invoice.totalAmount.toStringAsFixed(2)}',
                    isBold: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      actions: const [
        CustomDialogAction(label: 'Close', isPrimary: true),
      ],
    );
  }

  Future<void> _showReceiptDetails(Receipt receipt) async {
    final theme = Theme.of(context);

    Widget kv(String k, String v) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                k,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
                ),
              ),
            ),
            Expanded(
              child: Text(
                v,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.textTheme.bodyMedium?.color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    await CustomDialog.show(
      context: context,
      title: 'Payment Receipt: ${receipt.receiptNumber}',
      icon: Icons.payment,
      width: 600,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          kv('Receipt Number', receipt.receiptNumber),
          kv('Customer', receipt.customerName ?? '-'),
          kv('Sale Number', receipt.saleNumber ?? receipt.saleId),
          kv('Payment Method', receipt.paymentMethod),
          if (receipt.paymentReference != null)
            kv('Payment Reference', receipt.paymentReference!),
          if (receipt.bankName != null) kv('Bank Name', receipt.bankName!),
          if (receipt.checkNumber != null)
            kv('Check Number', receipt.checkNumber!),
          kv('Amount', '$_currencySymbol${receipt.amount.toStringAsFixed(2)}'),
          kv('Status', receipt.status),
          kv('Payment Date',
              '${receipt.paymentDate.day}/${receipt.paymentDate.month}/${receipt.paymentDate.year}'),
          if ((receipt.notes ?? '').trim().isNotEmpty)
            kv('Notes', receipt.notes!.trim()),
        ],
      ),
      actions: const [
        CustomDialogAction(label: 'Close', isPrimary: true),
      ],
    );
  }

  Future<void> _showSalesReturnDetails(SalesReturn salesReturn) async {
    final theme = Theme.of(context);

    Widget kv(String k, String v) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                k,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
                ),
              ),
            ),
            Expanded(
              child: Text(
                v,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.textTheme.bodyMedium?.color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget totalRow(String label, String value, {bool isBold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    await CustomDialog.show(
      context: context,
      title: 'Sales Return: ${salesReturn.returnNumber}',
      icon: Icons.assignment_return,
      width: 860,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          kv('Return Number', salesReturn.returnNumber),
          kv('Customer', salesReturn.customerName ?? '-'),
          kv('Original Sale',
              salesReturn.originalSaleNumber ?? salesReturn.originalSaleId),
          kv('Reason', salesReturn.reason),
          kv('Status', salesReturn.status),
          kv('Date',
              '${salesReturn.createdAt.day}/${salesReturn.createdAt.month}/${salesReturn.createdAt.year}'),
          if ((salesReturn.notes ?? '').trim().isNotEmpty)
            kv('Notes', salesReturn.notes!.trim()),
          const Divider(height: 24),
          Text(
            'Returned Items',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              border: Ace.tableBorder(context),
              headingRowHeight: 34,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 44,
              columns: const [
                DataColumn(label: Text('Product')),
                DataColumn(label: Text('SKU')),
                DataColumn(label: Text('Qty')),
                DataColumn(label: Text('Unit')),
                DataColumn(label: Text('Total')),
              ],
              rows: salesReturn.items.map((it) {
                return DataRow(
                  cells: [
                    DataCell(Text(it.productName)),
                    DataCell(Text(it.productSku)),
                    DataCell(Text('${it.quantity}')),
                    DataCell(Text(
                        '$_currencySymbol${it.unitPrice.toStringAsFixed(2)}')),
                    DataCell(
                        Text('$_currencySymbol${it.total.toStringAsFixed(2)}')),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 260,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Column(
                children: [
                  totalRow(
                    'Subtotal',
                    '$_currencySymbol${salesReturn.subtotal.toStringAsFixed(2)}',
                  ),
                  totalRow(
                    'Tax',
                    '$_currencySymbol${salesReturn.taxAmount.toStringAsFixed(2)}',
                  ),
                  const Divider(height: 16),
                  totalRow(
                    'Total',
                    '$_currencySymbol${salesReturn.totalAmount.toStringAsFixed(2)}',
                    isBold: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      actions: const [
        CustomDialogAction(label: 'Close', isPrimary: true),
      ],
    );
  }

  void _viewReferenceDetails(CustomerLedgerEntry entry) {
    // Show details dialog based on entry type
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('${entry.type} Details'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Type', entry.type),
              _buildDetailRow('Reference', entry.reference ?? '-'),
              _buildDetailRow('Date',
                  '${entry.date.day}/${entry.date.month}/${entry.date.year}'),
              _buildDetailRow(
                  'Debit',
                  entry.debit > 0
                      ? '$_currencySymbol${entry.debit.toStringAsFixed(2)}'
                      : '-'),
              _buildDetailRow(
                  'Credit',
                  entry.credit > 0
                      ? '$_currencySymbol${entry.credit.toStringAsFixed(2)}'
                      : '-'),
              _buildDetailRow('Balance',
                  '$_currencySymbol${entry.balance.toStringAsFixed(2)}'),
              if (entry.description != null)
                _buildDetailRow('Description', entry.description!),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'sale':
        return Colors.blue;
      case 'payment':
        return Colors.green;
      case 'return':
        return Colors.orange;
      case 'voucher':
        return Colors.purple;
      case 'adjustment':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
