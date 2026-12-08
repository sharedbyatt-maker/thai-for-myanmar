import 'package:flutter/material.dart';

import '../data/phrase_repository.dart';
import '../models/phrase.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import 'phrase_browser_screen.dart';

const commonSituations = <String, ({String label, IconData icon, Color color})>{
  'food': (
    label: 'စားသောက်',
    icon: Icons.ramen_dining_rounded,
    color: Color(0xFFFFE2D3),
  ),
  'workplace': (
    label: 'အလုပ်',
    icon: Icons.work_rounded,
    color: Color(0xFFDFE5FF),
  ),
  'transport': (
    label: 'သွားလာ',
    icon: Icons.directions_bus_rounded,
    color: Color(0xFFD7F0EA),
  ),
  'shopping': (
    label: 'ဈေးဝယ်',
    icon: Icons.shopping_bag_rounded,
    color: Color(0xFFF9E1EF),
  ),
  'health': (
    label: 'ကျန်းမာရေး',
    icon: Icons.medical_services_rounded,
    color: Color(0xFFE2E8FF),
  ),
  'emergency': (
    label: 'အရေးပေါ်',
    icon: Icons.sos_rounded,
    color: Color(0xFFFFDEDE),
  ),
};

class SituationsScreen extends StatefulWidget {
  const SituationsScreen({
    required this.repository,
    required this.appState,
    required this.playbackService,
    super.key,
  });

  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  State<SituationsScreen> createState() => _SituationsScreenState();
}

class _SituationsScreenState extends State<SituationsScreen> {
  final _search = TextEditingController();
  String _query = '';

  static const _icons = {
    'food': Icons.lunch_dining_outlined,
    'shopping': Icons.shopping_cart_outlined,
    'convenience_store': Icons.store_outlined,
    'transport': Icons.directions_car_outlined,
    'directions': Icons.signpost_outlined,
    'workplace': Icons.business_center_outlined,
    'boss_supervisor': Icons.supervisor_account_outlined,
    'factory': Icons.factory_outlined,
    'accommodation': Icons.bed_outlined,
    'apartment_landlord': Icons.vpn_key_outlined,
    'restaurant': Icons.restaurant_menu_outlined,
    'street_food': Icons.takeout_dining_outlined,
    'taxi': Icons.local_taxi_outlined,
    'public_transport': Icons.directions_railway_outlined,
    'health': Icons.monitor_heart_outlined,
    'hospital_clinic': Icons.local_hospital_outlined,
    'pharmacy': Icons.medication_outlined,
    'emergency': Icons.emergency_outlined,
    'police': Icons.local_police_outlined,
    'immigration_documents': Icons.assignment_ind_outlined,
    'bank': Icons.account_balance_outlined,
    'phone_sim': Icons.sim_card_outlined,
    'job_search': Icons.person_search_outlined,
    'salary': Icons.paid_outlined,
    'overtime': Icons.more_time_outlined,
    'leave': Icons.event_busy_outlined,
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _situationCard(BuildContext context, PhraseCategory category) {
    final phraseCount = widget.repository.inCategory(category.id).length;
    final theme = Theme.of(context);
    final common = commonSituations[category.id];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          FocusScope.of(context).unfocus();
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PhraseBrowserScreen(
                repository: widget.repository,
                appState: widget.appState,
                playbackService: widget.playbackService,
                title: category.my,
                categoryId: category.id,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: common?.color ?? const Color(0xFFE1DEF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _icons[category.id] ?? Icons.chat_bubble_outline_rounded,
                  color: const Color(0xFF34315B),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.my,
                      style: theme.textTheme.titleSmall,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text('$phraseCount ခု', style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.repository;
    final categories = repository.categories
        .where(
          (category) =>
              category.kind != 'learn' &&
              PhraseRepository.normalize(
                '${category.my} ${category.th} ${category.en}',
              ).contains(_query),
        )
        .toList();
    final textScaler = MediaQuery.textScalerOf(context);
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) => CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    key: const ValueKey('situation-search'),
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    onChanged: (value) => setState(
                      () => _query = PhraseRepository.normalize(value),
                    ),
                    decoration: InputDecoration(
                      hintText: 'အခြေအနေ ရှာရန်',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'ဖျက်ရန်',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${categories.length} ခုတွေ့သည်',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ),
          if (categories.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'အခြေအနေ မတွေ့ပါဘူး။ အခြားစကားလုံးနဲ့ ရှာကြည့်ပါ။',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
              sliver: SliverGrid.builder(
                itemCount: categories.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: constraints.maxWidth >= textScaler.scale(370)
                      ? 2
                      : 1,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  mainAxisExtent: 36 + textScaler.scale(64),
                ),
                itemBuilder: (context, index) =>
                    _situationCard(context, categories[index]),
              ),
            ),
        ],
      ),
    );
  }
}
