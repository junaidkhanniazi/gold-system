class CartItemModel {

  final int itemId;

  final String name;

  final double weight;

  final double makingCharge;

  final double stonePrice;

  final double price;

  CartItemModel({
    required this.itemId,
    required this.name,
    required this.weight,
    required this.makingCharge,
    required this.stonePrice,
    required this.price,
  });

  CartItemModel copyWith({
    int? itemId,
    String? name,
    double? weight,
    double? makingCharge,
    double? stonePrice,
    double? price,
  }) {
    return CartItemModel(
      itemId: itemId ?? this.itemId,
      name: name ?? this.name,
      weight: weight ?? this.weight,
      makingCharge: makingCharge ?? this.makingCharge,
      stonePrice: stonePrice ?? this.stonePrice,
      price: price ?? this.price,
    );
  }
}