import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/admin_alert.dart';
import '../models/reservation.dart';
import '../services/admin_service.dart';
import '../theme/app_theme.dart';

class AdminWhatsAppTab extends StatefulWidget {
  const AdminWhatsAppTab({super.key});

  @override
  State<AdminWhatsAppTab> createState() => _AdminWhatsAppTabState();
}

class _AdminWhatsAppTabState extends State<AdminWhatsAppTab> {
  final _svc = AdminService();

  List<AdminAlert> _alerts = [];
  List<Reservation> _pastReservations = [];
  int _flaggedCount = 0;
  int _botUsersCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final results = await Future.wait([
      _svc.getUnresolvedAlerts(),
      _svc.getPastReservations(days: 7),
      _svc.getFlaggedUsersCount(),
      _svc.getWhatsAppUsersCount(),
    ]);
    if (!mounted) return;
    setState(() {
      _alerts = results[0] as List<AdminAlert>;
      _pastReservations = results[1] as List<Reservation>;
      _flaggedCount = results[2] as int;
      _botUsersCount = results[3] as int;
      _loading = false;
    });
  }

  // ── Resolve alert ────────────────────────────────────────────────────

  Future<void> _resolveAlert(AdminAlert alert) async {
    await _svc.resolveAlert(alert.id);
    setState(() => _alerts.removeWhere((a) => a.id == alert.id));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Alerte résolue ✅'),
        backgroundColor: Colors.green,
      ));
    }
  }

  // ── Block user from alert ────────────────────────────────────────────

  Future<void> _blockFromAlert(AdminAlert alert) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bloquer cet utilisateur ?'),
        content: Text(
          '${alert.name} sera bloqué et ne pourra plus utiliser le bot.\n\n'
          'Raison : ${alert.message}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Bloquer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _svc.changeUserStatus(alert.uid, 'blocked');
    await _svc.resolveAlert(alert.id);
    setState(() => _alerts.removeWhere((a) => a.id == alert.id));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${alert.name} bloqué'),
        backgroundColor: Colors.red,
      ));
    }
  }

  // ── Mark no-show ─────────────────────────────────────────────────────

  Future<void> _markNoShow(Reservation res) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Marquer comme absent'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Joueur : ${res.playerName}'),
            Text('Terrain : ${res.courtName}'),
            Text(
                'Créneau : ${DateFormat('dd/MM/yyyy').format(res.date)} ${res.timeSlot}'),
            const SizedBox(height: 12),
            const Text('⚠️ Cela déduira 1 crédit et incrémentera le compteur d\'absences.',
                style: TextStyle(fontSize: 12, color: Colors.orange)),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Raison (optionnel)',
                hintText: 'Ex: absent sans prévenir',
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _svc.markNoShow(
      reservationId: res.id,
      userId: res.userId,
      reason: reasonCtrl.text.trim().isEmpty
          ? 'Absent sans justification'
          : reasonCtrl.text.trim(),
    );

    setState(() {
      _pastReservations.removeWhere((r) => r.id == res.id);
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${res.playerName} marqué absent (-1 crédit)'),
        backgroundColor: Colors.orange,
      ));
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildStats(),
          const SizedBox(height: 20),
          _buildAlertsSection(),
          const SizedBox(height: 20),
          _buildPastReservationsSection(),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildStats() {
    return Row(
      children: [
        _statChip(
          label: 'Alertes',
          value: '${_alerts.length}',
          icon: Icons.warning_amber_rounded,
          color: _alerts.isEmpty ? Colors.grey : Colors.red,
        ),
        const SizedBox(width: 8),
        _statChip(
          label: 'Signalés',
          value: '$_flaggedCount',
          icon: Icons.flag_outlined,
          color: _flaggedCount == 0 ? Colors.grey : Colors.orange,
        ),
        const SizedBox(width: 8),
        _statChip(
          label: 'Utilisateurs Bot',
          value: '$_botUsersCount',
          icon: Icons.smart_toy_outlined,
          color: const Color(0xFF25D366),
        ),
      ],
    );
  }

  Widget _statChip({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color)),
            Text(label,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20),
            const SizedBox(width: 6),
            const Text('Alertes non résolues',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const Spacer(),
            if (_alerts.isNotEmpty)
              Text('${_alerts.length}',
                  style: const TextStyle(
                      color: Colors.red, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 10),
        if (_alerts.isEmpty)
          _emptyCard(
              Icons.check_circle_outline, Colors.green, 'Aucune alerte active')
        else
          ...(_alerts.map(_buildAlertCard)),
      ],
    );
  }

  Widget _buildAlertCard(AdminAlert alert) {
    final isLateCancel = alert.type == 'late_cancellations';
    final color = isLateCancel ? Colors.orange : Colors.red;
    final icon = isLateCancel ? Icons.timer_off_outlined : Icons.person_off_outlined;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(alert.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14)),
                      Text(alert.phone,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                _statusBadge(isLateCancel ? 'Annulations' : 'Absence', color),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(alert.message,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade800)),
            ),
            const SizedBox(height: 4),
            Text(
              DateFormat('dd/MM/yyyy à HH:mm').format(alert.createdAt),
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('Résoudre', style: TextStyle(fontSize: 13)),
                  onPressed: () => _resolveAlert(alert),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.green,
                    side: const BorderSide(color: Colors.green),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.block, size: 16),
                  label: const Text('Bloquer', style: TextStyle(fontSize: 13)),
                  onPressed: () => _blockFromAlert(alert),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPastReservationsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.event_busy_outlined, color: Colors.deepOrange, size: 20),
            SizedBox(width: 6),
            Text('Absences à signaler',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 4),
        Text('Réservations passées (7 derniers jours) non marquées',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 10),
        if (_pastReservations.isEmpty)
          _emptyCard(
              Icons.check_circle_outline, AppTheme.primary, 'Aucune absence à signaler')
        else
          ...(_pastReservations.map(_buildReservationCard)),
      ],
    );
  }

  Widget _buildReservationCard(Reservation res) {
    final isWhatsApp = res.source == 'whatsapp';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: isWhatsApp
                ? const Color(0xFF25D366).withOpacity(0.1)
                : AppTheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            isWhatsApp ? Icons.chat_outlined : Icons.smartphone_outlined,
            color: isWhatsApp ? const Color(0xFF25D366) : AppTheme.primary,
            size: 20,
          ),
        ),
        title: Text(res.playerName,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(res.courtName,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            Text(
              '${DateFormat('dd/MM').format(res.date)}  ${res.timeSlot}  ·  ${res.totalPrice.toStringAsFixed(0)} MAD',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
        isThreeLine: true,
        trailing: ElevatedButton(
          onPressed: () => _markNoShow(res),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepOrange,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Absent', style: TextStyle(fontSize: 12)),
        ),
      ),
    );
  }

  Widget _emptyCard(IconData icon, Color color, String text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _statusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 10, color: color, fontWeight: FontWeight.bold)),
    );
  }
}
