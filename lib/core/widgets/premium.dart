import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accidents/domain/accident.dart';
import '../../features/auth/domain/app_user.dart';
import '../config/app_config.dart';
import '../theme/app_theme.dart';
import 'state_views.dart';

String price(int n) =>
    'EGP ${n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},')} / year';

String displayTime(BuildContext context, String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return value;
  final format = MaterialLocalizations.of(context);
  return '${format.formatMediumDate(date)} ${date.year}   ${TimeOfDay.fromDateTime(date).format(context)}';
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.inverse = false});
  final bool inverse;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: inverse ? Colors.transparent : AppTheme.navy,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Image.asset(
          'assets/brand/shield.png',
          width: 40,
          height: 40,
          cacheWidth: 160,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          'Cairo Auto Shield',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: inverse ? Colors.white : null),
        ),
      ),
    ],
  );
}

class Skyline extends StatelessWidget {
  const Skyline({super.key, this.title, this.trailing});
  final String? title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: Image.asset(
          'assets/brand/cairo.png',
          fit: BoxFit.cover,
          alignment: const Alignment(.6, 0),
          cacheWidth: 1400,
          excludeFromSemantics: true,
        ),
      ),
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppTheme.navy,
                AppTheme.navy.withValues(alpha: .15),
                AppTheme.navy,
              ],
            ),
          ),
        ),
      ),
      SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Brand(inverse: true)),
                  if (trailing != null)
                    IconTheme(
                      data: const IconThemeData(color: Colors.white),
                      child: trailing!,
                    ),
                ],
              ),
              const SizedBox(height: 48),
              if (title != null)
                Text(
                  title!,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    shadows: const [Shadow(blurRadius: 6)],
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class LaunchView extends StatelessWidget {
  const LaunchView({super.key, required this.message, required this.onRetry});
  final VoidCallback onRetry;
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.navy,
    body: Stack(
      children: [
        Align(
          alignment: Alignment.bottomCenter,
          child: Image.asset(
            'assets/brand/cairo.png',
            width: double.infinity,
            fit: BoxFit.fitWidth,
            cacheWidth: 1400,
            excludeFromSemantics: true,
          ),
        ),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/brand/shield.png',
                  width: 112,
                  cacheWidth: 400,
                  excludeFromSemantics: true,
                ),
                Text(
                  'Cairo Auto Shield',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 24),
                Theme(
                  data: AppTheme.dark,
                  child: LoadingView(message: message, onRetry: onRetry),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.onTap});
  final List<Widget> children;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class DetailLine extends StatelessWidget {
  const DetailLine(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 21, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final Enum status;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final night = c.brightness == Brightness.dark;
    final (label, icon, color) = switch (status) {
      ApplicationStatus.active ||
      AccidentStatus.accepted ||
      AccidentStatus.assigned ||
      AccidentStatus.completed ||
      AccidentStatus.readyForPickup => (
        status == ApplicationStatus.active
            ? 'Active'
            : (status as AccidentStatus).label,
        Icons.check_circle_outline,
        night ? const Color(0xff55deb0) : const Color(0xff006344),
      ),
      ApplicationStatus.rejected || AccidentStatus.declined => (
        status == ApplicationStatus.rejected ? 'Rejected' : 'Declined',
        Icons.cancel_outlined,
        c.error,
      ),
      AccidentStatus.submitted => (
        'Pending review',
        Icons.schedule,
        night ? const Color(0xffffcc75) : const Color(0xff804900),
      ),
      ApplicationStatus.pending ||
      ApplicationStatus.approvedAwaitingPayment => (
        status == ApplicationStatus.pending
            ? 'Pending review'
            : 'Awaiting payment',
        Icons.schedule,
        night ? const Color(0xffffcc75) : const Color(0xff804900),
      ),
      AccidentStatus a => (
        a.label,
        a.isLiveTrackingStage
            ? Icons.local_shipping_outlined
            : a == AccidentStatus.beingFixed
            ? Icons.build_outlined
            : Icons.send_outlined,
        c.primary,
      ),
      _ => throw ArgumentError.value(status),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          border: Border.all(color: color.withValues(alpha: .55)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 17),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.bold, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PolicyCard extends StatelessWidget {
  const PolicyCard(this.user, {super.key});
  final AppUser user;
  @override
  Widget build(BuildContext context) {
    final plan = AppConfig.findPlan(user.planId);
    final v = user.vehicle;
    return Card(
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/brand/cairo.png',
              alignment: Alignment.centerRight,
              fit: BoxFit.cover,
              cacheWidth: 1200,
              excludeFromSemantics: true,
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xff092749),
                    Color(0xcf051832),
                    Color(0x66071324),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: DefaultTextStyle(
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: Colors.white,
                fontSize: 15,
                height: 1.5,
                shadows: const [Shadow(blurRadius: 4)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(plan?.name ?? 'My insurance'),
                      if (user.applicationStatus == ApplicationStatus.active)
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified,
                              size: 18,
                              color: Color(0xff55deb0),
                            ),
                            SizedBox(width: 5),
                            Text('Active'),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (v != null && v.photoUrls.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          v.photoUrls.first,
                          height: 96,
                          width: 150,
                          fit: BoxFit.cover,
                          cacheWidth: 440,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  if (v != null)
                    Text(
                      '${v.year} ${v.model}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 21,
                      ),
                    ),
                  if (user.insuranceId != null) Text(user.insuranceId!),
                  if (v != null) Text(v.plate),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PrimaryAction extends StatefulWidget {
  const PrimaryAction(
    this.label, {
    super.key,
    required this.onTap,
    this.busy = false,
    this.icon,
  });
  final String label;
  final Future<void> Function()? onTap;
  final bool busy;
  final IconData? icon;
  @override
  State<PrimaryAction> createState() => _PrimaryActionState();
}

class _PrimaryActionState extends State<PrimaryAction> {
  bool waiting = false;
  Future<void> _run() async {
    if (waiting || widget.busy || widget.onTap == null) return;
    setState(() => waiting = true);
    try {
      await widget.onTap!();
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = waiting || widget.busy;
    return FilledButton(
      onPressed: busy || widget.onTap == null ? null : _run,
      child: busy
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: widget.label,
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(widget.label, textAlign: TextAlign.center),
                ),
              ],
            ),
    );
  }
}

class PhotoPicker extends StatefulWidget {
  const PhotoPicker({
    super.key,
    required this.title,
    required this.photos,
    required this.add,
    required this.remove,
  });
  final String title;
  final List<XFile> photos;
  final Future<void> Function() add;
  final ValueChanged<int> remove;
  @override
  State<PhotoPicker> createState() => _PhotoPickerState();
}

class _PhotoPickerState extends State<PhotoPicker> {
  bool picking = false;
  Future<void> _pick() async {
    if (picking) return;
    setState(() => picking = true);
    try {
      await widget.add();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open photos. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              widget.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Text('${widget.photos.length}/4'),
        ],
      ),
      const SizedBox(height: 10),
      if (widget.photos.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, file) in widget.photos.indexed)
              _Preview(
                key: ObjectKey(file),
                file: file,
                onRemove: () => widget.remove(i),
              ),
          ],
        ),
      if (widget.photos.length < 4)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: picking ? null : _pick,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Add photos'),
          ),
        ),
    ],
  );
}

class _Preview extends StatefulWidget {
  const _Preview({super.key, required this.file, required this.onRemove});
  final XFile file;
  final VoidCallback onRemove;
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  late final bytes = widget.file.readAsBytes();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: SizedBox.square(
      dimension: 98,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FutureBuilder(
            future: bytes,
            builder: (context, snapshot) => snapshot.hasData
                ? Image.memory(
                    snapshot.data!,
                    cacheWidth: 320,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  )
                : Icon(
                    snapshot.hasError
                        ? Icons.broken_image_outlined
                        : Icons.photo_outlined,
                  ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: IconButton.filled(
              tooltip: 'Remove photo',
              onPressed: widget.onRemove,
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    ),
  );
}

class ProgressSteps extends StatelessWidget {
  const ProgressSteps(this.step, {super.key});
  final int step;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            for (int i = 0; i < 3; i++) ...[
              if (i > 0)
                Expanded(
                  child: Container(
                    height: 2,
                    color: i <= step ? c.primary : c.outline,
                  ),
                ),
              Icon(
                i < step
                    ? Icons.check_circle
                    : i == step
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: i <= step ? c.primary : c.outline,
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Step ${step + 1} of 3',
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }
}
