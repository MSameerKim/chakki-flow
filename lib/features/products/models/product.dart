class ProductModel {
  final String id;
  final String name;

  // Price charged for the configured pricing quantity.
  final int priceInPaisa;

  // For example: 1, 5, 10, or 40 kg.
  final double pricingQuantityKg;

  final bool isActive;

  const ProductModel({
    required this.id,
    required this.name,
    required this.priceInPaisa,
    required this.pricingQuantityKg,
    this.isActive = true,
  });

  // Convert the price into rupees for display.
  double get priceInRupees => priceInPaisa / 100;

  // Calculate the price for an entered quantity.
  int calculatePriceInPaisa(double quantityKg) {
    if (quantityKg <= 0) {
      throw ArgumentError('Quantity must be greater than zero.');
    }

    if (pricingQuantityKg <= 0) {
      throw StateError('Pricing quantity must be greater than zero.');
    }

    return (priceInPaisa * quantityKg / pricingQuantityKg).round();
  }
}
