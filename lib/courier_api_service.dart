import 'dart:convert';
import 'package:http/http.dart' as http;
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';

class CourierApiService {
  static Future<String> sendOrderToYalidine(SalesOrder order) async {
    final db = FbSalesDatabase.instance;
    final apiId = (await db.getSetting('yalidine_api_id'))?.trim() ?? '';
    final apiToken = (await db.getSetting('yalidine_api_token'))?.trim() ?? '';

    if (apiId.isEmpty || apiToken.isEmpty) {
      throw StateError(
        'أدخل Yalidine API ID و API Token أولاً في الإعدادات العامة.',
      );
    }

    final wilayaCode = _extractWilayaCode(order.wilaya);
    final wilayaName = order.wilaya.contains(' - ')
        ? order.wilaya.split(' - ').last.trim()
        : order.wilaya;

    final productSummary = order.items
        .map((i) => '${i.productName ?? 'منتج'} x${i.quantity}')
        .join(', ');

    final payload = [
      {
        'order_id': 'LB-${order.id ?? DateTime.now().millisecondsSinceEpoch}',
        'firstname': order.customerName,
        'familyname': '-',
        'contact_phone': order.phone,
        'address': order.wilaya,
        'to_commune_name': wilayaName,
        'to_wilaya_id': wilayaCode,
        'product_list': productSummary,
        'price': order.totalAmount.round(),
        'freeshipping': order.freeDelivery || order.deliveryFee == 0,
        'is_stopdesk': false,
        'has_exchange': false,
      }
    ];

    final response = await http
        .post(
          Uri.parse('https://api.yalidine.app/v1/parcels/'),
          headers: {
            'Content-Type': 'application/json',
            'X-API-ID': apiId,
            'X-API-TOKEN': apiToken,
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 12));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded.values.isNotEmpty) {
        final first = decoded.values.first;
        if (first is Map && first['tracking'] != null) {
          return first['tracking'].toString();
        }
      }
      return 'SENT-${order.id ?? ''}';
    }

    throw StateError('فشل الإرسال (${response.statusCode}): ${response.body}');
  }

  static Future<int> syncYalidineStatuses() async {
    final db = FbSalesDatabase.instance;
    final apiId = (await db.getSetting('yalidine_api_id'))?.trim() ?? '';
    final apiToken = (await db.getSetting('yalidine_api_token'))?.trim() ?? '';

    if (apiId.isEmpty || apiToken.isEmpty) {
      throw StateError(
        'أدخل Yalidine API ID و API Token أولاً في الإعدادات العامة.',
      );
    }

    final shippedOrders = await db.getOrders(status: OrderStatus.shipped);
    final trackable = shippedOrders
        .where((o) => o.trackingCode.trim().isNotEmpty && o.id != null)
        .toList();
    if (trackable.isEmpty) return 0;

    int updated = 0;
    for (final order in trackable) {
      try {
        final uri = Uri.parse(
          'https://api.yalidine.app/v1/parcels/${Uri.encodeComponent(order.trackingCode.trim())}',
        );
        final res = await http.get(
          uri,
          headers: {
            'X-API-ID': apiId,
            'X-API-TOKEN': apiToken,
          },
        ).timeout(const Duration(seconds: 10));

        if (res.statusCode >= 200 && res.statusCode < 300) {
          final data = jsonDecode(res.body);
          String rawStatus = '';
          if (data is Map && data['data'] is List && (data['data'] as List).isNotEmpty) {
            rawStatus = ((data['data'] as List).first['last_status'] ?? '').toString().toLowerCase();
          } else if (data is Map && data['last_status'] != null) {
            rawStatus = data['last_status'].toString().toLowerCase();
          }

          if (rawStatus.contains('livré') || rawStatus.contains('livre')) {
            await db.updateOrderStatus(orderId: order.id!, newStatus: OrderStatus.delivered);
            updated++;
          } else if (rawStatus.contains('retour') || rawStatus.contains('echou') || rawStatus.contains('échou')) {
            await db.updateOrderStatus(orderId: order.id!, newStatus: OrderStatus.retour);
            updated++;
          }
        }
      } catch (_) {}
    }
    return updated;
  }

  static int _extractWilayaCode(String wilayaText) {
    final match = RegExp(r'^(\d{1,2})').firstMatch(wilayaText.trim());
    if (match != null) {
      return int.tryParse(match.group(1)!) ?? 16;
    }
    return 16;
  }
}
