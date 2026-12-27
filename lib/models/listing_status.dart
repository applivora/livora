/// What the owner sees about a listing's state. The server decides the state.
String listingStatusLabel(Map<String, dynamic> listing) {
  if (listing['hidden'] == true) return 'Hidden by our team';
  if (listing['visibility'] == true) return 'Active';
  return switch (listing['status']) {
    'draft' => 'Not posted',
    'payment_pending' => 'Payment pending',
    _ => 'Expired',
  };
}

/// Paying puts a listing up, puts it back up, or adds time.
String relistLabel(Map<String, dynamic> listing) {
  if (listing['visibility'] == true) return 'Add more days';
  return switch (listing['status']) {
    'draft' || 'payment_pending' => 'Pay and post',
    _ => 'Relist',
  };
}
