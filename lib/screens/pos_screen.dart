import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/constants.dart';
import '../core/product_initials.dart';
import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../providers/product_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/shift_provider.dart';
import '../providers/stock_provider.dart';
import '../providers/pos_stock_config_provider.dart';
// stockByIdProvider masih dipakai di inventory, stockAvailableByIdProvider dipakai di POS
import '../models/product.dart';
import '../services/printer_service.dart';
import 'widgets/cart_panel.dart';
import 'widgets/skeleton_screens.dart';
import 'widgets/open_shift_bottom_sheet.dart';
import 'widgets/manual_cash_entry_dialog.dart';
import 'package:go_router/go_router.dart';

class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late AnimationController _staggerController;
  bool _staggerPlayed = false;
  Timer? _shiftTickTimer;

  @override
  void initState() {
    super.initState();
    _staggerController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkShift());
    // Tick every minute to refresh shift duration display
    _shiftTickTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _checkShift() async {
    await ref.read(shiftProvider.notifier).checkActiveShift();
    if (!mounted) return;
    final shiftState = ref.read(shiftProvider);
    if (!shiftState.hasActiveShift) {
      await showOpenShiftSheet(context);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _staggerController.dispose();
    _shiftTickTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final products = ref.watch(filteredProductsProvider);
    final categories = ref.watch(categoriesProvider);
    final activeCategory = ref.watch(categoryFilterProvider);
    final sortBy = ref.watch(sortByProvider);
    final cartCount = ref.watch(cartItemCountProvider);
    final productsAsync = ref.watch(productsProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= Constants.posSideCartMinWidth;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.posBg,
      body: SafeArea(
        child: isWide
            ? _buildTabletLayout(
                auth,
                products,
                categories,
                activeCategory,
                sortBy,
                cartCount,
                productsAsync,
              )
            : _buildPhoneLayout(
                auth,
                products,
                categories,
                activeCategory,
                sortBy,
                cartCount,
                productsAsync,
              ),
      ),
      endDrawer: isWide ? null : const CartPanel(isDrawer: true),
      floatingActionButton: !isWide && cartCount > 0
          ? FloatingActionButton.extended(
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
              backgroundColor: AppColors.primary,
              icon: Badge(
                label: Text('$cartCount', style: const TextStyle(fontSize: 10)),
                child: const Icon(
                  LucideIcons.shoppingBag,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              label: Text(
                'Rp ${NumberFormat('#,###', 'id').format(ref.watch(cartTotalProvider))}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            )
          : null,
    );
  }

  // ── Tablet: Content + Cart (NavRail handled by ShellRoute) ──
  Widget _buildTabletLayout(
    AuthState auth,
    List<Product> products,
    List<String> categories,
    String activeCategory,
    SortBy sortBy,
    int cartCount,
    AsyncValue<List<Product>> productsAsync,
  ) {
    return Row(
      children: [
        // Main Content
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _buildTabletHeader(auth),
              _buildFilters(categories, activeCategory, sortBy),
              Expanded(
                child: ClipRect(
                  child: productsAsync.when(
                    data: (_) => _buildProductGrid(products, isTablet: true),
                    loading: () => PosSkeleton(isTablet: true),
                    error: (e, _) => Center(child: Text('Error: $e')),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Cart Panel (always visible on tablet)
        const SizedBox(width: 380, child: CartPanel()),
      ],
    );
  }

  // ── Phone: Standard scaffold ──
  Widget _buildPhoneLayout(
    AuthState auth,
    List<Product> products,
    List<String> categories,
    String activeCategory,
    SortBy sortBy,
    int cartCount,
    AsyncValue<List<Product>> productsAsync,
  ) {
    return Column(
      children: [
        _buildPhoneHeader(auth, cartCount),
        _buildFilters(categories, activeCategory, sortBy),
        Expanded(
          child: ClipRect(
            child: productsAsync.when(
              data: (_) => _buildProductGrid(products, isTablet: false),
              loading: () => PosSkeleton(isTablet: false),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openCashDialog() async {
    final shift = ref.read(shiftProvider);
    if (!shift.hasActiveShift) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Buka shift terlebih dahulu untuk mencatat kas.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => const ManualCashEntryDialog(),
    );
    if (result == true) {
      ref.read(shiftProvider.notifier).refreshExpectedCash();
    }
  }

  // ── Tablet Header ──
  Widget _buildTabletHeader(AuthState auth) {
    final printerService = PrinterService();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.posCardBg,
        border: Border(bottom: BorderSide(color: AppColors.posDivider)),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  style: GoogleFonts.spaceMono(
                    fontWeight: FontWeight.w700,
                    fontSize: 22,
                    letterSpacing: -0.5,
                    color: Colors.white,
                  ),
                  children: const [
                    TextSpan(
                      text: '.',
                      style: TextStyle(color: AppColors.reserve),
                    ),
                    TextSpan(text: 'NOL POS'),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${auth.branchName ?? ''} • ${auth.userName ?? ''}',
                style: GoogleFonts.inter(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ShiftStatusBadge(onTap: () => context.go('/close-shift')),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _openCashDialog,
                    child: const Icon(
                      LucideIcons.wallet,
                      size: 18,
                      color: AppColors.reserve,
                    ),
                  ),
                  const SizedBox(width: 8),
                  StreamBuilder<bool>(
                    stream: printerService.connectionState,
                    initialData: printerService.isConnected,
                    builder: (context, snapshot) {
                      final connected = snapshot.data ?? false;
                      return Icon(
                        LucideIcons.printer,
                        size: 18,
                        color: connected ? AppColors.success : AppColors.danger,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Phone Header ──
  Widget _buildPhoneHeader(AuthState auth, int cartCount) {
    final printerService = PrinterService();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.posCardBg,
        border: Border(bottom: BorderSide(color: AppColors.posDivider)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.posBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text.rich(
              TextSpan(
                style: GoogleFonts.spaceMono(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
                children: const [
                  TextSpan(
                    text: '.',
                    style: TextStyle(color: AppColors.reserve),
                  ),
                  TextSpan(text: 'NOL'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    style: GoogleFonts.spaceMono(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      letterSpacing: -0.5,
                      color: Colors.white,
                    ),
                    children: const [
                      TextSpan(
                        text: '.',
                        style: TextStyle(color: AppColors.reserve),
                      ),
                      TextSpan(text: 'NOL POS'),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${auth.branchName ?? ''} • ${auth.userName ?? ''}',
                  style: GoogleFonts.inter(fontSize: 10, color: Colors.white70),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ShiftStatusBadge(
                    compact: true,
                    onTap: () => context.go('/close-shift'),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: _openCashDialog,
                    child: const Icon(
                      LucideIcons.wallet,
                      size: 16,
                      color: AppColors.reserve,
                    ),
                  ),
                  const SizedBox(width: 6),
                  StreamBuilder<bool>(
                    stream: printerService.connectionState,
                    initialData: printerService.isConnected,
                    builder: (context, snapshot) {
                      final connected = snapshot.data ?? false;
                      return Icon(
                        LucideIcons.printer,
                        size: 16,
                        color: connected ? AppColors.success : AppColors.danger,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          if (cartCount > 0) ...[
            const SizedBox(width: 8),
            Builder(
              builder: (ctx) => GestureDetector(
                onTap: () => Scaffold.of(ctx).openEndDrawer(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.reserve,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.shoppingBag,
                        color: Colors.black,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$cartCount',
                        style: GoogleFonts.inter(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Filters ──
  Widget _buildFilters(
    List<String> categories,
    String activeCategory,
    SortBy sortBy,
  ) {
    // Check if search has text to show clear button
    final hasSearchText = ref.watch(searchQueryProvider).isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Search + Sort Button
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) =>
                        ref.read(searchQueryProvider.notifier).set(v),
                    decoration: InputDecoration(
                      hintText: 'Cari menu...',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 13,
                        color: Colors.white54,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 18,
                        color: Colors.white70,
                      ),
                      suffixIcon: hasSearchText
                          ? IconButton(
                              icon: const Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.white70,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                _searchController.clear();
                                ref.read(searchQueryProvider.notifier).set('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: AppColors.posCardBg,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppColors.posDivider,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppColors.posDivider,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppColors.reserve,
                          width: 1.5,
                        ),
                      ),
                    ),
                    style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Compact Sort Button
              _buildSortButton(sortBy),
            ],
          ),
          const SizedBox(height: 10),
          // Row 2: Category Pills
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final cat = categories[i];
                final isActive = cat == activeCategory;
                return GestureDetector(
                  onTap: () =>
                      ref.read(categoryFilterProvider.notifier).set(cat),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeInOut,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: isActive ? AppColors.reserve : AppColors.posCardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isActive
                            ? AppColors.reserve
                            : AppColors.posDivider,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      cat == 'ALL' ? 'Semua' : cat,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isActive ? Colors.black : Colors.white70,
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

  Widget _buildSortButton(SortBy currentSort) {
    final isDefault = currentSort == SortBy.name;

    return PopupMenuButton<SortBy>(
      initialValue: currentSort,
      onSelected: (SortBy result) {
        ref.read(sortByProvider.notifier).set(result);
      },
      color: AppColors.posCardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      offset: const Offset(0, 45),
      itemBuilder: (BuildContext context) => <PopupMenuEntry<SortBy>>[
        PopupMenuItem<SortBy>(
          value: SortBy.name,
          child: _buildSortMenuItem('Nama (A-Z)', SortBy.name, currentSort),
        ),
        PopupMenuItem<SortBy>(
          value: SortBy.priceAsc,
          child: _buildSortMenuItem(
            'Harga Terendah',
            SortBy.priceAsc,
            currentSort,
          ),
        ),
        PopupMenuItem<SortBy>(
          value: SortBy.priceDesc,
          child: _buildSortMenuItem(
            'Harga Tertinggi',
            SortBy.priceDesc,
            currentSort,
          ),
        ),
      ],
      child: Container(
        height: 40,
        width: 44,
        decoration: BoxDecoration(
          color: AppColors.posCardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDefault ? AppColors.posDivider : AppColors.reserve,
            width: isDefault ? 1 : 1.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              LucideIcons.arrowUpDown,
              size: 18,
              color: isDefault ? Colors.white70 : AppColors.reserve,
            ),
            if (!isDefault)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.reserve,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortMenuItem(String label, SortBy value, SortBy currentSort) {
    final isActive = value == currentSort;
    return Row(
      children: [
        Icon(
          isActive ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: isActive ? AppColors.reserve : Colors.white54,
          size: 18,
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: GoogleFonts.inter(
            color: isActive ? AppColors.reserve : Colors.white,
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }

  // ── Product Grid (Responsive + Staggered) ──
  Widget _buildProductGrid(List<Product> products, {required bool isTablet}) {
    if (products.isEmpty) {
      final searchQuery = ref.read(searchQueryProvider);
      final activeCategory = ref.read(categoryFilterProvider);
      final hasFilter = searchQuery.isNotEmpty || activeCategory != 'ALL';
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasFilter ? LucideIcons.searchX : LucideIcons.coffee,
              size: 48,
              color: Colors.white30,
            ),
            const SizedBox(height: 12),
            Text(
              hasFilter ? 'Tidak ada produk yang cocok' : 'Belum ada produk',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: Colors.white54,
              ),
            ),
            if (hasFilter) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  ref.read(searchQueryProvider.notifier).set('');
                  ref.read(categoryFilterProvider.notifier).set('ALL');
                  _searchController.clear();
                },
                child: Text(
                  'Reset filter',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.reserve,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Trigger stagger animation
    if (!_staggerPlayed) {
      _staggerPlayed = true;
      _staggerController.forward(from: 0);
    }
    // Reset on data change
    ref.listen(productsProvider, (prev, next) {
      if (next.hasValue) {
        _staggerPlayed = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _staggerPlayed = true;
            _staggerController.forward(from: 0);
          }
        });
      }
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount;
        if (isTablet) {
          crossAxisCount = constraints.maxWidth > 1100 ? 6 : 5;
        } else {
          crossAxisCount = 3;
        }

        final disableAnim = MediaQuery.disableAnimationsOf(context);

        return GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 0.72,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
          ),
          itemCount: products.length,
          itemBuilder: (context, index) {
            if (disableAnim) {
              return _ProductCard(product: products[index]);
            }

            final start = (index * 0.06).clamp(0.0, 0.6);
            final end = (start + 0.4).clamp(0.0, 1.0);
            final opacity = Tween<double>(begin: 0, end: 1).animate(
              CurvedAnimation(
                parent: _staggerController,
                curve: Interval(start, end, curve: Curves.easeOut),
              ),
            );
            final slide =
                Tween<Offset>(
                  begin: const Offset(0, 0.15),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: _staggerController,
                    curve: Interval(start, end, curve: Curves.easeOut),
                  ),
                );

            return AnimatedBuilder(
              animation: _staggerController,
              builder: (context, child) {
                return FadeTransition(
                  opacity: opacity,
                  child: SlideTransition(position: slide, child: child),
                );
              },
              child: _ProductCard(product: products[index]),
            );
          },
        );
      },
    );
  }
}

// ── Product Card ──
class _ProductCard extends ConsumerStatefulWidget {
  final Product product;
  const _ProductCard({required this.product});

  @override
  ConsumerState<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends ConsumerState<_ProductCard> {
  double _scale = 1.0;
  bool _isPressed = false;

  void _onTap() {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final ignoreStock = ref.read(ignoreStockProvider);
    final maxQty = ref.read(stockByIdProvider(widget.product.id));
    if (widget.product.hasCustomization) {
      _showCustomizationSheet(context, ref);
    } else {
      final added = ref
          .read(cartProvider.notifier)
          .addItem(widget.product, maxQty: ignoreStock ? 9999 : maxQty);
      if (added && !disableAnim) {
        setState(() => _scale = 0.93);
        Future.delayed(const Duration(milliseconds: 80), () {
          if (mounted) setState(() => _scale = 1.0);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final qtyInCart = ref.watch(cartProductQtyProvider(widget.product.id));
    final ignoreStock = ref.watch(ignoreStockProvider);
    final stock = ref.watch(stockAvailableByIdProvider(widget.product.id));
    final isOutOfStock = stock == 0 || !widget.product.isAvailable;

    return GestureDetector(
      onTapDown: (_) {
        final disableAnim = MediaQuery.disableAnimationsOf(context);
        setState(() {
          _isPressed = true;
          if (!isOutOfStock && !disableAnim) _scale = 0.93;
        });
      },
      onTapUp: (_) {
        setState(() {
          _isPressed = false;
          _scale = 1.0;
        });
        if (!isOutOfStock) _onTap();
      },
      onTapCancel: () => setState(() {
        _isPressed = false;
        _scale = 1.0;
      }),
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutBack,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.posCardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.posDivider),
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 3,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(10),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          widget.product.image != null &&
                                  widget.product.image!.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: widget.product.image!,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) => _ProductThumbFallback(
                                    productName: widget.product.name,
                                  ),
                                  errorWidget: (_, _, _) =>
                                      _ProductThumbFallback(
                                        productName: widget.product.name,
                                      ),
                                )
                              : _ProductThumbFallback(
                                  productName: widget.product.name,
                                ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 80),
                            color: _isPressed
                                ? AppColors.reserve.withValues(alpha: 0.25)
                                : Colors.transparent,
                          ),
                          if (isOutOfStock)
                            Container(
                              color: Colors.black.withValues(alpha: 0.55),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'OUT OF\nSTOCK',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.spaceMono(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.5,
                                      color: AppColors.reserve,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(5, 4, 5, 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              widget.product.name,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                color: Colors.white,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (widget.product.hasCustomization &&
                              (widget
                                      .product
                                      .customizationOptions
                                      ?.sizes
                                      .isNotEmpty ??
                                  false))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                widget.product.customizationOptions!.sizes.join(
                                  '/',
                                ),
                                style: GoogleFonts.spaceMono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.reserve,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${(widget.product.displayPrice / 1000).toStringAsFixed(0)}K',
                              style: GoogleFonts.spaceMono(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              // Stock badge (top-left)
              if (!ignoreStock && !isOutOfStock)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Stok: $stock',
                      style: GoogleFonts.spaceMono(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              // Cart badge with AnimatedSwitcher
              Positioned(
                top: 4,
                right: 4,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) {
                    return ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    );
                  },
                  child: qtyInCart > 0 && !isOutOfStock
                      ? Container(
                          key: ValueKey(qtyInCart),
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(
                            color: AppColors.reserve,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '$qtyInCart',
                              style: GoogleFonts.spaceMono(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey(0)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCustomizationSheet(BuildContext context, WidgetRef ref) {
    final formatter = NumberFormat('#,###', 'id');
    final product = widget.product;
    String? selectedTemp =
        product.customizationOptions?.temps.isNotEmpty == true
        ? product.customizationOptions!.temps.first
        : null;
    String? selectedSize =
        product.customizationOptions?.sizes.isNotEmpty == true
        ? product.customizationOptions!.sizes.first
        : 'REGULAR';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.posCartBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              24,
              24,
              MediaQuery.of(ctx).viewInsets.bottom +
                  MediaQuery.of(ctx).padding.bottom +
                  24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Rp ${formatter.format(product.posPriceForSize(selectedSize))}',
                    style: GoogleFonts.spaceMono(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (product.customizationOptions?.temps.isNotEmpty ==
                      true) ...[
                    Text(
                      'Temperature',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      children: product.customizationOptions!.temps.map((t) {
                        final isSelected = selectedTemp == t;
                        // ICE tetap amber (identitas dingin) dan HOT memakai
                        // merah gelap. Merah terang lama (#FD5A46) dengan teks
                        // putih hanya 3,1:1; merah gelap ini 6,5:1.
                        final selectedBg = t == 'ICE'
                            ? AppColors.reserve
                            : AppColors.dangerDeep;
                        final selectedFg = t == 'ICE'
                            ? Colors.black
                            : Colors.white;
                        return GestureDetector(
                          onTap: () => setState(() => selectedTemp = t),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            curve: Curves.easeInOut,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? selectedBg
                                  : AppColors.posCardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? selectedBg
                                    : AppColors.posDivider,
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  t == 'ICE'
                                      ? LucideIcons.snowflake
                                      : LucideIcons.flame,
                                  size: 16,
                                  color: isSelected
                                      ? selectedFg
                                      : Colors.white54,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  t,
                                  style: GoogleFonts.spaceMono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1,
                                    color: isSelected
                                        ? selectedFg
                                        : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (product.customizationOptions?.sizes.isNotEmpty ==
                      true) ...[
                    Text(
                      'Size',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      children: product.customizationOptions!.sizes.map((s) {
                        final isSelected = selectedSize == s;
                        return GestureDetector(
                          onTap: () => setState(() => selectedSize = s),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            curve: Curves.easeInOut,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            // Pil terpilih memakai amber penuh dengan teks hitam
                            // (12,7:1). Versi lama memakai amber 20% di atas
                            // kartu gelap dengan teks hitam, hasilnya 2,4:1 dan
                            // nyaris tak terbaca. Pil tidak terpilih tetap
                            // netral, teks 6,6:1 dan harga 5,2:1.
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.reserve
                                  : AppColors.posCardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.reserve
                                    : AppColors.posDivider,
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  s,
                                  style: GoogleFonts.spaceMono(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1,
                                    color: isSelected
                                        ? Colors.black
                                        : Colors.white70,
                                  ),
                                ),
                                Text(
                                  'Rp ${formatter.format(product.posPriceForSize(s))}',
                                  style: GoogleFonts.spaceMono(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? Colors.black87
                                        : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        final maxQty = ref.read(ignoreStockProvider)
                            ? 9999
                            : ref.read(stockByIdProvider(product.id));
                        ref
                            .read(cartProvider.notifier)
                            .addItem(
                              product,
                              temp: selectedTemp,
                              size: selectedSize,
                              maxQty: maxQty,
                            );
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.reserve,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'TAMBAH • Rp ${formatter.format(product.posPriceForSize(selectedSize))}',
                        style: GoogleFonts.spaceMono(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Thumbnail pengganti untuk produk tanpa foto (atau foto gagal dimuat).
///
/// Dulu isinya ikon cangkir kopi, sehingga semua produk tanpa foto terlihat
/// sama: kasir harus membaca nama di bawahnya untuk membedakan. Sekarang
/// thumbnail menampilkan inisial nama item (`Klepon Kopi` -> `KK`), jadi item
/// tanpa foto tetap punya penanda sendiri tanpa menambah warna baru: amber
/// tetap milik badge harga.
class _ProductThumbFallback extends StatelessWidget {
  final String productName;

  const _ProductThumbFallback({required this.productName});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.posBg,
      alignment: Alignment.center,
      // Inisial hanya mengulang nama di bawah kartu, jadi disembunyikan dari
      // pembaca layar agar tidak dibaca dua kali.
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Ukuran mengikuti lebar kartu: 26px tetap terlalu kecil di grid
            // tablet (kartu sekitar 140px), sedangkan ukuran tetap besar akan
            // meluber di layar ponsel tiga kolom.
            final available = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 140.0;
            final fontSize = (available * 0.42).clamp(30.0, 72.0);
            return Text(
              productInitials(productName),
              style: GoogleFonts.spaceMono(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
                height: 1,
                color: Colors.white70,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Status shift: OPEN/CLOSED beserta durasi berjalan.
///
/// Tapping navigates to the close-shift screen (Rekap & Tutup Shift).
class _ShiftStatusBadge extends ConsumerWidget {
  final bool compact;
  final VoidCallback onTap;

  const _ShiftStatusBadge({this.compact = false, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shiftState = ref.watch(shiftProvider);
    final isOpen = shiftState.hasActiveShift;
    final color = isOpen ? AppColors.success : AppColors.danger;

    String label = isOpen ? 'OPEN' : 'NO SHIFT';
    if (isOpen && shiftState.currentShift != null) {
      final duration = DateTime.now().difference(
        shiftState.currentShift!.startTime,
      );
      final h = duration.inHours;
      final m = duration.inMinutes % 60;
      label = 'OPEN • ${h}j ${m}m';
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(compact ? 6 : 8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 5 : 6,
              height: compact ? 5 : 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            SizedBox(width: compact ? 4 : 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: compact ? 9 : 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
