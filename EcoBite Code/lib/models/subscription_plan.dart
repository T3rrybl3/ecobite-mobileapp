class SubscriptionPlan {
  final String planId;
  final String name;
  final int durationDays;
  final double price;

  SubscriptionPlan({
    required this.planId,
    required this.name,
    required this.durationDays,
    required this.price,
  });
}
