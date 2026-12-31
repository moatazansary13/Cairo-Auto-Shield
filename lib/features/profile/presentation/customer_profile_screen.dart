import '../../../core/utils/date_format.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';

class CustomerProfileScreen extends ConsumerStatefulWidget {
  const CustomerProfileScreen({
    super.key,
    required this.user,
    this.forceCompletion = false,
  });

  final AppUser user;
  final bool forceCompletion;

  @override
  ConsumerState<CustomerProfileScreen> createState() =>
      _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends ConsumerState<CustomerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _address;
  late String _savedAddress;
  late bool _editing;
  bool _saving = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _savedAddress = widget.user.address?.trim() ?? '';
    _address = TextEditingController(text: _savedAddress);
    _editing = _savedAddress.isEmpty;
  }

  @override
  void didUpdateWidget(covariant CustomerProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final address = widget.user.address?.trim() ?? '';
    if (address != (oldWidget.user.address?.trim() ?? '') && !_editing) {
      _savedAddress = address;
      _address.text = address;
      _editing = address.isEmpty;
    }
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _saveAddress() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final address = _address.text.trim();
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
            'address': address,
            'updatedAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 25));
      if (!mounted) return;
      setState(() {
        _savedAddress = address;
        _editing = false;
        _changed = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile address saved.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save address. ${mapErrorToMessage(error)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _section(
    BuildContext context,
    String title,
    IconData icon,
    List<Widget> children,
  ) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: widget.forceCompletion && title == 'Home address',
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.titleMedium),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: children,
      ),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 100, child: Text(label)),
        Expanded(
          child: Text(
            value.isEmpty ? 'Not provided' : value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final theme = Theme.of(context);
    final plan = AppConfig.findPlan(user.planId);
    final vehicle = user.vehicle;
    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!widget.forceCompletion) ...[
              Text('My profile', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 20),
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    child: Text(
                      user.name
                          .split(' ')
                          .where((e) => e.isNotEmpty)
                          .take(2)
                          .map((e) => e.characters.first)
                          .join()
                          .toUpperCase(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: theme.textTheme.titleLarge),
                        Text(user.email),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ] else
              const Skyline(),
            PolicyCard(user),
            const SizedBox(height: 16),
            if (widget.forceCompletion)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Add your home address to complete your profile.',
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            if (!widget.forceCompletion) ...[
              _section(context, 'Personal details', Icons.badge_outlined, [
                _detail('Name', user.name),
                _detail('Email', user.email),
                _detail('Phone', user.phone),
              ]),
              _section(context, 'Insurance', Icons.verified_user_outlined, [
                _detail('Insurance ID', user.insuranceId ?? ''),
                _detail(
                  'Plan',
                  plan == null
                      ? ''
                      : '${plan.name} · EGP ${plan.priceEgp}/year',
                ),
                _detail(
                  'Status',
                  user.isPolicyExpired
                      ? 'Expired'
                      : user.applicationStatus.label,
                ),
                if (user.policyExpiresAt != null)
                  _detail('Valid until', formatDate(user.policyExpiresAt!)),
              ]),
              if (vehicle != null)
                _section(context, 'Vehicle', Icons.directions_car_outlined, [
                  _detail('Model', vehicle.model),
                  _detail('Year', vehicle.year.toString()),
                  _detail('Plate', vehicle.plate),
                  _detail('Color', vehicle.color),
                  if (vehicle.photoUrls.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 84,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: vehicle.photoUrls.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            vehicle.photoUrls[i],
                            width: 110,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                    ),
                  ],
                ]),
            ],
            _section(context, 'Home address', Icons.home_outlined, [
              if (!_editing) ...[
                Text(_savedAddress, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 8),
                Text(
                  'Address saved. Contact your insurance company to request a change.',
                  style: theme.textTheme.bodySmall,
                ),
              ] else
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _address,
                        enabled: !_saving,
                        maxLines: 2,
                        maxLength: 500,
                        decoration: const InputDecoration(
                          labelText: 'Home address',
                        ),
                        onChanged: (value) => setState(
                          () => _changed = value.trim() != _savedAddress,
                        ),
                        validator: (value) =>
                            (value == null || value.trim().length < 5)
                            ? 'Enter your full address'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      const DetailLine(
                        Icons.info_outline,
                        'To change your address later, contact your insurer.',
                      ),
                      FilledButton(
                        onPressed: _saving || !_changed ? null : _saveAddress,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                widget.forceCompletion
                                    ? 'Complete profile'
                                    : 'Save address',
                              ),
                      ),
                    ],
                  ),
                ),
            ]),
            if (!widget.forceCompletion)
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
          ],
        ),
      ),
    );
    if (!widget.forceCompletion) return content;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete your profile'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(child: content),
    );
  }
}
