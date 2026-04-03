import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';

class MeshStatusScreen extends StatelessWidget {
  const MeshStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final status = state.meshStatus;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Mesh Status', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Live indicator banner
            _LiveBanner(active: status.nearbyCount > 0),
            const SizedBox(height: 20),

            // Stats grid
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.devices,
                    iconColor: const Color(0xFF3ECFCF),
                    label: 'Nearby Devices',
                    value: '${status.nearbyCount}',
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _StatCard(
                    icon: Icons.alt_route,
                    iconColor: const Color(0xFF6C63FF),
                    label: 'Packets Relayed',
                    value: '${status.relayedCount}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _StatCard(
              icon: Icons.access_time_rounded,
              iconColor: const Color(0xFFFFB347),
              label: 'Last Relay',
              value: status.lastRelayAt != null
                  ? _formatRelayTime(status.lastRelayAt!)
                  : 'Never',
              fullWidth: true,
            ),
            const SizedBox(height: 28),

            // User info section
            const Text(
              'My Identity',
              style: TextStyle(color: Color(0xFF8A8AA0), fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            _InfoCard(
              rows: [
                _InfoRow(label: 'Nickname', value: state.currentUser?.nickname ?? '—'),
                _InfoRow(
                  label: 'User ID',
                  value: state.currentUser?.userId ?? '—',
                  mono: true,
                ),
                _InfoRow(label: 'Groups joined', value: '${state.groups.length}'),
              ],
            ),
            const SizedBox(height: 28),

            // Mesh behavior info
            const Text(
              'How the Mesh Works',
              style: TextStyle(color: Color(0xFF8A8AA0), fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            _InfoCard(
              rows: [
                _InfoRow(label: 'Protocol', value: 'BLE + GATT store-and-forward'),
                _InfoRow(label: 'Default TTL', value: '10 hops'),
                _InfoRow(label: 'Scan interval (normal)', value: '3 s'),
                _InfoRow(label: 'Scan interval (battery < 20%)', value: '10 s'),
                _InfoRow(label: 'Scan interval (background)', value: '30 s'),
                _InfoRow(label: 'Seen-ID cache limit', value: '500 entries'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatRelayTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}

class _LiveBanner extends StatefulWidget {
  final bool active;
  const _LiveBanner({required this.active});

  @override
  State<_LiveBanner> createState() => _LiveBannerState();
}

class _LiveBannerState extends State<_LiveBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        duration: const Duration(milliseconds: 1200), vsync: this)
      ..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.5, end: 1.0).animate(_anim);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? const Color(0xFF3ECFCF) : const Color(0xFF8A8AA0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) => Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(_pulse.value),
                boxShadow: widget.active
                    ? [BoxShadow(color: color.withOpacity(_pulse.value * 0.6), blurRadius: 8, spreadRadius: 2)]
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            widget.active ? 'Mesh Active — Nearby devices found' : 'Scanning… No devices detected',
            style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final bool fullWidth;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Color(0xFF8A8AA0), fontSize: 12)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final List<_InfoRow> rows;
  const _InfoCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Column(
        children: rows
            .asMap()
            .entries
            .map((e) => Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 140,
                            child: Text(e.value.label,
                                style: const TextStyle(color: Color(0xFF8A8AA0), fontSize: 13)),
                          ),
                          Expanded(
                            child: Text(
                              e.value.value,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontFamily: e.value.mono ? 'monospace' : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (e.key < rows.length - 1)
                      const Divider(color: Colors.white10, height: 1),
                  ],
                ))
            .toList(),
      ),
    );
  }
}

class _InfoRow {
  final String label;
  final String value;
  final bool mono;
  const _InfoRow({required this.label, required this.value, this.mono = false});
}
