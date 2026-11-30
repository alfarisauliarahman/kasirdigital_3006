import 'store_product.dart';

/// Active line item in the POS cart before checkout.
class CartItem {
  const CartItem({required this.storeProduct, required this.quantity});

  final StoreProduct storeProduct;
  final int quantity;

  int get subtotal => storeProduct.salePrice * quantity;

  CartItem copyWith({StoreProduct? storeProduct, int? quantity}) {
    return CartItem(
      storeProduct: storeProduct ?? this.storeProduct,
      quantity: quantity ?? this.quantity,
    );
  }
}
