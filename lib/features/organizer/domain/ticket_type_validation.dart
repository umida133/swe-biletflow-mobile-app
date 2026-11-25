import 'package:biletflow/core/format/formatters.dart';

/// Raw ticket type form values.
class TicketTypeFormValues {
  const TicketTypeFormValues({
    required this.name,
    required this.kind,
    required this.price,
    required this.quantity,
    required this.maxPerOrder,
    this.salesStart,
    this.salesEnd,
  });

  final String name;
  final String kind;
  final String price;
  final String quantity;
  final String maxPerOrder;
  final DateTime? salesStart;
  final DateTime? salesEnd;
}

/// Parsed tenge price in minor units, or null when [input] is not a number.
int? priceMinor(String kind, String input) =>
    kind == 'free' ? 0 : parseMoneyToMinor(input);

/// Field -> English message, mirroring backend TicketTypeCreate. [minQuantity]
/// is the number already sold or reserved when editing.
Map<String, String> validateTicketTypeForm(
  TicketTypeFormValues v, {
  int minQuantity = 0,
}) {
  final errors = <String, String>{};
  final name = v.name.trim();
  if (name.isEmpty) {
    errors['name'] = 'Enter a name.';
  } else if (name.length > 100) {
    errors['name'] = 'Name must be 100 characters or fewer.';
  }
  if (v.kind == 'paid') {
    final minor = parseMoneyToMinor(v.price);
    if (minor == null || minor <= 0) {
      errors['price'] = 'Paid tickets must cost more than 0.';
    }
  }
  final quantity = int.tryParse(v.quantity.trim());
  if (quantity == null || quantity < 1 || quantity > 1000000) {
    errors['quantity'] = 'Enter a quantity between 1 and 1,000,000.';
  } else if (quantity < minQuantity) {
    errors['quantity'] =
        'Quantity cannot be below the tickets already sold or reserved.';
  }
  final perOrder = int.tryParse(v.maxPerOrder.trim());
  if (perOrder == null || perOrder < 1 || perOrder > 100) {
    errors['maxPerOrder'] = 'Max per order must be between 1 and 100.';
  }
  if (v.salesStart != null &&
      v.salesEnd != null &&
      !v.salesEnd!.isAfter(v.salesStart!)) {
    errors['salesEnd'] = 'Sales must end after they start.';
  }
  return errors;
}
