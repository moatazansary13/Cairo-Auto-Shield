import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../auth/domain/app_user.dart';
import '../domain/accident.dart';
import 'accident_detail_screen.dart';

class ClaimCard extends StatelessWidget {
  const ClaimCard(this.claim, {super.key, required this.role});
  final Accident claim;
  final UserRole role;
  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final company = role == UserRole.company;
    return Panel(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              AccidentDetailScreen(accidentId: claim.id, viewerRole: role),
        ),
      ),
      children: [
        if (claim.photoUrls.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              claim.photoUrls.first,
              height: company ? 92 : 140,
              cacheWidth: 800,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image_outlined),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                company ? claim.customerName : claim.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: type.titleMedium,
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
        if (company)
          Text(
            [
              claim.insuranceId,
              claim.description,
            ].where((e) => e.isNotEmpty).join('  /  '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        if (claim.incidentAt.isNotEmpty)
          DetailLine(
            Icons.calendar_today_outlined,
            displayTime(context, claim.incidentAt),
          ),
        const SizedBox(height: 8),
        StatusBadge(claim.displayStatus),
        if (claim.status.isLiveTrackingStage && !company)
          DetailLine(Icons.near_me_outlined, 'Track truck'),
      ],
    );
  }
}
