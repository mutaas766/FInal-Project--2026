import 'package:cloud_firestore/cloud_firestore.dart';

/// Fetches safety tips from Firestore so they can be updated remotely
/// without shipping a new app build.
///
/// Firestore structure:
///   safety_tips (collection)
///     └── <docId>
///           title: String
///           tip: String
///           moreInfoUrl: String  (external site for more information)
///           createdAt: Timestamp
class SafetyTipsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _tipsCollection =>
      _firestore.collection('safety_tips');

  Stream<QuerySnapshot> getTips() {
    return _tipsCollection.orderBy('createdAt', descending: true).snapshots();
  }

  /// The featured tip for the home screen — rotates roughly every 30 days
  /// rather than daily, so the same tip stays up long enough to actually
  /// be read/acted on, while still cycling through the full pool over time.
  Future<Map<String, dynamic>?> getFeaturedTip() async {
    final snapshot = await _tipsCollection
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();

    if (snapshot.docs.isEmpty) return null;

    final dayOfYear = DateTime.now()
        .difference(DateTime(DateTime.now().year, 1, 1))
        .inDays;
    // Roughly monthly rotation: a new tip becomes featured every ~30 days.
    final monthIndex = dayOfYear ~/ 30;
    final index = monthIndex % snapshot.docs.length;
    final doc = snapshot.docs[index];
    return {'id': doc.id, ...doc.data() as Map<String, dynamic>};
  }

  /// Seeds a broader starter set (with external info links) — call once
  /// so the collection isn't empty. Safe to call repeatedly; skips if
  /// tips already exist.
  Future<void> seedDefaultTips() async {
    final existing = await _tipsCollection.limit(1).get();
    if (existing.docs.isNotEmpty) return;

    final defaults = [
      {
        'title': 'Share Your Route',
        'tip': 'Always let a trusted contact know where you\'re headed and when to expect you, especially when traveling alone at night.',
        'moreInfoUrl': 'https://www.unwomen.org/en/what-we-do/ending-violence-against-women',
      },
      {
        'title': 'Stay Aware',
        'tip': 'Keep your phone charged and easily accessible. Avoid distractions like headphones at full volume in unfamiliar areas.',
        'moreInfoUrl': 'https://www.who.int/health-topics/violence-against-women',
      },
      {
        'title': 'Trust Your Instincts',
        'tip': 'If a situation or person feels unsafe, remove yourself immediately. It\'s always okay to leave, even if it feels awkward.',
        'moreInfoUrl': 'https://www.unwomen.org/en/what-we-do/ending-violence-against-women/faqs/types-of-violence',
      },
      {
        'title': 'Well-Lit Routes',
        'tip': 'Choose well-lit, populated streets over shortcuts through quiet or unfamiliar areas, particularly after dark.',
        'moreInfoUrl': 'https://www.who.int/news-room/fact-sheets/detail/violence-against-women',
      },
      {
        'title': 'Emergency Contacts Ready',
        'tip': 'Keep your BSafe emergency contacts up to date, and make sure they know they may receive an SOS alert from you.',
        'moreInfoUrl': 'https://www.icrc.org/en/data/somalia',
      },
      {
        'title': 'Recognize Warning Signs',
        'tip': 'Learn to recognize early signs of an unsafe situation — a change in someone\'s tone, isolation attempts, or pressure to keep secrets.',
        'moreInfoUrl': 'https://www.unwomen.org/en/what-we-do/ending-violence-against-women/faqs/types-of-violence',
      },
      {
        'title': 'Digital Safety',
        'tip': 'Be cautious about sharing your live location publicly on social media. Share only with people you trust directly.',
        'moreInfoUrl': 'https://www.icrc.org/en/data/somalia',
      },
      {
        'title': 'Know Nearby Safe Zones',
        'tip': 'Familiarize yourself with the nearest hospitals, police stations, and pharmacies in your area using the Safe Zones map.',
        'moreInfoUrl': 'https://www.who.int/health-topics/violence-against-women',
      },
      {
        'title': 'Travel in Groups',
        'tip': 'Whenever possible, travel with someone else, especially at night or in unfamiliar areas.',
        'moreInfoUrl': 'https://www.unwomen.org/en/what-we-do/ending-violence-against-women',
      },
      {
        'title': 'Practice Your Escape Plan',
        'tip': 'Think through in advance how you would leave a dangerous situation quickly — knowing exits, transport options, and who to call.',
        'moreInfoUrl': 'https://www.icrc.org/en/data/somalia',
      },
    ];

    for (final tip in defaults) {
      await _tipsCollection.add({
        ...tip,
        'createdAt': Timestamp.now(),
      });
    }
  }
}