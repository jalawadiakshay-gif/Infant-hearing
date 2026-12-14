import '../../models/v2/child.dart';

/// Babies from one Firestore answer, and whether that answer came only from
/// the phone's cache (then an empty list may just mean "not loaded yet").
typedef ChildrenSnapshot = ({List<Child> children, bool fromCache});

/// Newest first. Records without a date (very old ones) are listed first.
List<Child> sortNewestFirst(Iterable<Child> children) {
  return children.toList()
    ..sort((a, b) {
      final ta = a.createdAt, tb = b.createdAt;
      if (ta == null && tb == null) return 0;
      if (ta == null) return -1;
      if (tb == null) return 1;
      return tb.compareTo(ta);
    });
}

/// An ASHA worker's list: the babies they registered and the babies the
/// programme assigned to them, each baby once, newest first. The result counts
/// as cached until both answers came from the server.
ChildrenSnapshot mergeOwnAndAssigned(ChildrenSnapshot own, ChildrenSnapshot assigned) {
  final byId = <String, Child>{
    for (final c in assigned.children) c.childId: c,
    for (final c in own.children) c.childId: c,
  };
  return (children: sortNewestFirst(byId.values), fromCache: own.fromCache || assigned.fromCache);
}
