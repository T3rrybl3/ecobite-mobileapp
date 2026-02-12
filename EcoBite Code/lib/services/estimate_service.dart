import '../models/order.dart';

class EstimateService {
  int stallQueuedWorkMins(List<Order> stallOrders) {
    return stallOrders
        .where((o) => o.status == OrderStatus.queued)
        .fold<int>(0, (acc, o) => acc + o.workMins);
  }

  ({int minMins, int maxMins}) displayRange(int mins) {
    if (mins <= 0) return (minMins: 0, maxMins: 5);
    //final min = (mins * 0.8).round();
    //final max = (mins * 1.2).round();
    return (minMins: mins, maxMins: mins + 5);
  }
}
