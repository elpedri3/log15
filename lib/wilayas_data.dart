import 'package:flutter/material.dart';

class AlgerianWilaya {
  final int code;
  final String name;
  final double defaultHomeFee;
  final double defaultDeskFee;

  const AlgerianWilaya({
    required this.code,
    required this.name,
    this.defaultHomeFee = 600,
    this.defaultDeskFee = 400,
  });

  String get displayName => '${code.toString().padLeft(2, '0')} - $name';
}

const List<String> algerianCouriers = [
  'Yalidine',
  'ZR Express',
  'Maystro Delivery',
  'Guepex',
  'EcoTrack',
  'Anderson',
  'Nord et Ouest',
  'Kazi Tour',
  'Autre / أخرى',
];

class CourierCompanyMeta {
  final String name;
  final String shortTag;
  final Color color;
  final IconData icon;
  final double homeOffset;
  final double deskOffset;
  final String coverageNote;

  const CourierCompanyMeta({
    required this.name,
    required this.shortTag,
    required this.color,
    required this.icon,
    required this.homeOffset,
    required this.deskOffset,
    required this.coverageNote,
  });
}

const List<CourierCompanyMeta> majorAlgerianCouriers = [
  CourierCompanyMeta(
    name: 'Yalidine',
    shortTag: 'Yalidine',
    color: Color(0xFFD32F2F),
    icon: Icons.local_shipping_rounded,
    homeOffset: 50,
    deskOffset: 0,
    coverageNote: 'تغطية 58 ولاية • مكاتب Stop Desk واسعة وربط API مباشر',
  ),
  CourierCompanyMeta(
    name: 'ZR Express',
    shortTag: 'ZR Express',
    color: Color(0xFF1976D2),
    icon: Icons.bolt_rounded,
    homeOffset: 0,
    deskOffset: -50,
    coverageNote: 'توصيل سريع • أسعار تنافسية للمكاتب (Stop Desk)',
  ),
  CourierCompanyMeta(
    name: 'Maystro Delivery',
    shortTag: 'Maystro',
    color: Color(0xFF7B1FA2),
    icon: Icons.speed_rounded,
    homeOffset: 0,
    deskOffset: 0,
    coverageNote: 'تغطية 58 ولاية • تتبع دقيق للطرود',
  ),
  CourierCompanyMeta(
    name: 'Guepex',
    shortTag: 'Guepex',
    color: Color(0xFFE65100),
    icon: Icons.inventory_2_rounded,
    homeOffset: 50,
    deskOffset: 0,
    coverageNote: 'شبكة واسعة في الشمال والهضاب والجنوب',
  ),
  CourierCompanyMeta(
    name: 'EcoTrack',
    shortTag: 'EcoTrack',
    color: Color(0xFF2E7D32),
    icon: Icons.route_rounded,
    homeOffset: -50,
    deskOffset: -50,
    coverageNote: 'أسعار اقتصادية • مكاتب متعددة في الولايات',
  ),
];

class CourierWilayaQuote {
  final CourierCompanyMeta company;
  final double homeFee;
  final double deskFee;

  const CourierWilayaQuote({
    required this.company,
    required this.homeFee,
    required this.deskFee,
  });
}

List<CourierWilayaQuote> getCourierQuotesForWilaya(
  AlgerianWilaya wilaya, {
  bool sortByDesk = false,
}) {
  final quotes = majorAlgerianCouriers.map((c) {
    final home = (wilaya.defaultHomeFee + c.homeOffset).clamp(250, 2000).toDouble();
    final desk = (wilaya.defaultDeskFee + c.deskOffset).clamp(200, 1500).toDouble();
    return CourierWilayaQuote(company: c, homeFee: home, deskFee: desk);
  }).toList();

  quotes.sort((a, b) => sortByDesk
      ? a.deskFee.compareTo(b.deskFee)
      : a.homeFee.compareTo(b.homeFee));
  return quotes;
}

String buildCourierMapsUrl(String courierName, String wilayaName) {
  final cleanWilaya = wilayaName.contains(' - ')
      ? wilayaName.split(' - ').last.trim()
      : wilayaName.trim();
  final q = Uri.encodeComponent('$courierName $cleanWilaya Algérie');
  return 'https://www.google.com/maps/search/?api=1&query=$q';
}

const List<AlgerianWilaya> algerianWilayas = [
  AlgerianWilaya(code: 1, name: 'أدرار', defaultHomeFee: 1200, defaultDeskFee: 800),
  AlgerianWilaya(code: 2, name: 'الشلف'),
  AlgerianWilaya(code: 3, name: 'الأغواط', defaultHomeFee: 800, defaultDeskFee: 500),
  AlgerianWilaya(code: 4, name: 'أم البواقي'),
  AlgerianWilaya(code: 5, name: 'باتنة'),
  AlgerianWilaya(code: 6, name: 'بجاية'),
  AlgerianWilaya(code: 7, name: 'بسكرة', defaultHomeFee: 700, defaultDeskFee: 450),
  AlgerianWilaya(code: 8, name: 'بشار', defaultHomeFee: 1000, defaultDeskFee: 650),
  AlgerianWilaya(code: 9, name: 'البليدة', defaultHomeFee: 500, defaultDeskFee: 350),
  AlgerianWilaya(code: 10, name: 'البويرة'),
  AlgerianWilaya(code: 11, name: 'تمنراست', defaultHomeFee: 1400, defaultDeskFee: 900),
  AlgerianWilaya(code: 12, name: 'تبسة', defaultHomeFee: 700, defaultDeskFee: 450),
  AlgerianWilaya(code: 13, name: 'تلمسان', defaultHomeFee: 700, defaultDeskFee: 450),
  AlgerianWilaya(code: 14, name: 'تيارت'),
  AlgerianWilaya(code: 15, name: 'تيزي وزو'),
  AlgerianWilaya(code: 16, name: 'الجزائر العاصمة', defaultHomeFee: 450, defaultDeskFee: 300),
  AlgerianWilaya(code: 17, name: 'الجلفة', defaultHomeFee: 750, defaultDeskFee: 500),
  AlgerianWilaya(code: 18, name: 'جيجل'),
  AlgerianWilaya(code: 19, name: 'سطيف', defaultHomeFee: 400, defaultDeskFee: 250),
  AlgerianWilaya(code: 20, name: 'سعيدة', defaultHomeFee: 700, defaultDeskFee: 450),
  AlgerianWilaya(code: 21, name: 'سكيكدة'),
  AlgerianWilaya(code: 22, name: 'سيدي بلعباس', defaultHomeFee: 700, defaultDeskFee: 450),
  AlgerianWilaya(code: 23, name: 'عنابة'),
  AlgerianWilaya(code: 24, name: 'قالمة'),
  AlgerianWilaya(code: 25, name: 'قسنطينة'),
  AlgerianWilaya(code: 26, name: 'المدية'),
  AlgerianWilaya(code: 27, name: 'مستغانم'),
  AlgerianWilaya(code: 28, name: 'المسيلة'),
  AlgerianWilaya(code: 29, name: 'معسكر', defaultHomeFee: 700, defaultDeskFee: 450),
  AlgerianWilaya(code: 30, name: 'ورقلة', defaultHomeFee: 900, defaultDeskFee: 600),
  AlgerianWilaya(code: 31, name: 'وهران', defaultHomeFee: 600, defaultDeskFee: 400),
  AlgerianWilaya(code: 32, name: 'البيض', defaultHomeFee: 900, defaultDeskFee: 600),
  AlgerianWilaya(code: 33, name: 'إليزي', defaultHomeFee: 1500, defaultDeskFee: 1000),
  AlgerianWilaya(code: 34, name: 'برج بوعريريج'),
  AlgerianWilaya(code: 35, name: 'بومرداس', defaultHomeFee: 500, defaultDeskFee: 350),
  AlgerianWilaya(code: 36, name: 'الطارف'),
  AlgerianWilaya(code: 37, name: 'تندوف', defaultHomeFee: 1400, defaultDeskFee: 900),
  AlgerianWilaya(code: 38, name: 'تيسمسيلت'),
  AlgerianWilaya(code: 39, name: 'الوادي', defaultHomeFee: 850, defaultDeskFee: 550),
  AlgerianWilaya(code: 40, name: 'خنشلة'),
  AlgerianWilaya(code: 41, name: 'سوق أهراس'),
  AlgerianWilaya(code: 42, name: 'تيبازة', defaultHomeFee: 500, defaultDeskFee: 350),
  AlgerianWilaya(code: 43, name: 'ميلة'),
  AlgerianWilaya(code: 44, name: 'عين الدفلى'),
  AlgerianWilaya(code: 45, name: 'النعامة', defaultHomeFee: 950, defaultDeskFee: 650),
  AlgerianWilaya(code: 46, name: 'عين تموشنت', defaultHomeFee: 700, defaultDeskFee: 450),
  AlgerianWilaya(code: 47, name: 'غرداية', defaultHomeFee: 900, defaultDeskFee: 600),
  AlgerianWilaya(code: 48, name: 'غليزان'),
  AlgerianWilaya(code: 49, name: 'تيميمون', defaultHomeFee: 1200, defaultDeskFee: 800),
  AlgerianWilaya(code: 50, name: 'برج باجي مختار', defaultHomeFee: 1500, defaultDeskFee: 1000),
  AlgerianWilaya(code: 51, name: 'أولاد جلال', defaultHomeFee: 800, defaultDeskFee: 500),
  AlgerianWilaya(code: 52, name: 'بني عباس', defaultHomeFee: 1100, defaultDeskFee: 750),
  AlgerianWilaya(code: 53, name: 'عين صالح', defaultHomeFee: 1300, defaultDeskFee: 850),
  AlgerianWilaya(code: 54, name: 'عين قزام', defaultHomeFee: 1500, defaultDeskFee: 1000),
  AlgerianWilaya(code: 55, name: 'تقرت', defaultHomeFee: 850, defaultDeskFee: 550),
  AlgerianWilaya(code: 56, name: 'جانت', defaultHomeFee: 1500, defaultDeskFee: 1000),
  AlgerianWilaya(code: 57, name: 'المغير', defaultHomeFee: 850, defaultDeskFee: 550),
  AlgerianWilaya(code: 58, name: 'المنيعة', defaultHomeFee: 1000, defaultDeskFee: 650),
];
