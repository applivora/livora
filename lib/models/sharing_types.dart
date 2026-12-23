class SharingType {
  final String id;
  final String label;

  /// Key in the stored `roomTypes` map. Old listings and filters use it.
  final String roomTypeKey;

  const SharingType(this.id, this.label, this.roomTypeKey);
}

const sharingTypes = [
  SharingType('single', 'Single room', '1 Bed Room (Private)'),
  SharingType('double', 'Double sharing', '2 Bed Room'),
  SharingType('triple', 'Triple sharing', '3 Bed Room'),
  SharingType('fourPlus', '4 or more sharing', '4+ Bed Room'),
];
