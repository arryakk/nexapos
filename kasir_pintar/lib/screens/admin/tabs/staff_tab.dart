import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/staff.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/common/confirmation_dialog.dart';

class StaffTab extends StatefulWidget {
  const StaffTab({super.key});

  @override
  State<StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends State<StaffTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  String _primaryRole = AppConstants.roleKasir;
  List<String> _selectedRoles = [AppConstants.roleKasir];
  bool _isSaving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _createStaff() async {
    if (!_formKey.currentState!.validate()) return;
    final storeId = context.read<AuthProvider>().profile?.storeId;
    if (storeId == null) return;

    setState(() => _isSaving = true);
    try {
      await context.read<AdminProvider>().createStaff(
            storeId: storeId,
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
            fullName: _nameCtrl.text,
            phone: _phoneCtrl.text,
            role: _primaryRole,
            roles: _selectedRoles.isEmpty ? [_primaryRole] : _selectedRoles,
          );
      if (!mounted) return;
      _nameCtrl.clear();
      _emailCtrl.clear();
      _passwordCtrl.clear();
      _phoneCtrl.clear();
      setState(() {
        _primaryRole = AppConstants.roleKasir;
        _selectedRoles = [AppConstants.roleKasir];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun staff berhasil dibuat dan siap digunakan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _showEditRolesDialog(StaffModel s) async {
    if (s.userId == null) return;
    final storeId = context.read<AuthProvider>().profile?.storeId;
    if (storeId == null) return;

    String role = AppConstants.staffRoles.contains(s.position)
        ? s.position
        : AppConstants.roleKasir;
    final roles = List<String>.from(s.roles);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Ubah Role: ${s.employeeName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Role Utama Login'),
                items: AppConstants.staffRoles
                    .map((r) => DropdownMenuItem(
                          value: r,
                          child: Text(r.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    role = v;
                    if (!roles.contains(v)) roles.add(v);
                  });
                },
              ),
              const SizedBox(height: 12),
              const Text('Peran Tambahan:'),
              ...AppConstants.staffRoles.map(
                (r) => CheckboxListTile(
                  value: roles.contains(r),
                  title: Text(r.toUpperCase()),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      if (!roles.contains(r)) roles.add(r);
                    } else {
                      roles.remove(r);
                    }
                  }),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Simpan Role'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await context.read<AdminProvider>().updateStaffRoles(
              storeId: storeId,
              userId: s.userId!,
              role: role,
              roles: roles.isEmpty ? [role] : roles,
            );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final staff = context.watch<AdminProvider>().staff;
    final storeId = auth.profile?.storeId ?? '';
    final isOwner = auth.profile?.isOwner == true;

    final availableRoles = isOwner
        ? AppConstants.staffRoles
        : AppConstants.staffRoles
            .where((r) => r != AppConstants.roleAdmin)
            .toList();

    final formCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Tambah Akun Staff Baru',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1D4ED8),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Staff *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Login *'),
                validator: (v) => (v == null || !v.contains('@'))
                    ? 'Email tidak valid'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password Awal (min. 6 karakter) *',
                ),
                validator: (v) => (v == null || v.length < 6)
                    ? 'Minimal 6 karakter'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'No. Telepon'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: availableRoles.contains(_primaryRole)
                    ? _primaryRole
                    : availableRoles.first,
                decoration: const InputDecoration(labelText: 'Role Utama *'),
                items: availableRoles
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(r.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _primaryRole = v;
                    if (!_selectedRoles.contains(v)) {
                      _selectedRoles = [..._selectedRoles, v];
                    }
                  });
                },
              ),
              const SizedBox(height: 10),
              const Text('Peran Operasional:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Wrap(
                spacing: 8,
                children: availableRoles.map((r) {
                  final selected = _selectedRoles.contains(r);
                  return FilterChip(
                    label: Text(r.toUpperCase()),
                    selected: selected,
                    onSelected: (val) => setState(() {
                      if (val) {
                        _selectedRoles = [..._selectedRoles, r];
                      } else {
                        _selectedRoles =
                            _selectedRoles.where((e) => e != r).toList();
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _isSaving ? null : _createStaff,
                icon: const Icon(Icons.person_add),
                label: _isSaving
                    ? const Text('Membuat Akun...')
                    : const Text('Tambah Akun Staff'),
              ),
            ],
          ),
        ),
      ),
    );

    final listCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Daftar Staff Toko (${staff.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (staff.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Belum ada staff terdaftar.')),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: staff.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final s = staff[i];
                  final isSelf = s.userId == auth.profile?.id;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: s.isActive
                          ? Colors.blue.shade50
                          : Colors.grey.shade200,
                      child: Icon(
                        Icons.person,
                        color: s.isActive ? Colors.blue.shade700 : Colors.grey,
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.employeeName,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (!s.isActive)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.red.shade100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'NONAKTIF',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.red.shade800,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Role Utama: ${s.position.toUpperCase()}'),
                        if (s.phone.isNotEmpty) Text('Telp: ${s.phone}'),
                      ],
                    ),
                    trailing: isSelf || s.position == 'owner'
                        ? null
                        : Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                tooltip: 'Ubah Role',
                                icon: const Icon(Icons.manage_accounts_outlined),
                                onPressed: () => _showEditRolesDialog(s),
                              ),
                              IconButton(
                                tooltip: s.isActive
                                    ? 'Nonaktifkan Akun'
                                    : 'Aktifkan Akun',
                                icon: Icon(
                                  s.isActive
                                      ? Icons.block_rounded
                                      : Icons.check_circle_outline,
                                  color:
                                      s.isActive ? Colors.red : Colors.green,
                                ),
                                onPressed: s.userId == null
                                    ? null
                                    : () async {
                                        final adminProvider =
                                            context.read<AdminProvider>();
                                        final ok = await showAppConfirmDialog(
                                          context,
                                          title: s.isActive
                                              ? 'Nonaktifkan Staff'
                                              : 'Aktifkan Staff',
                                          message: s.isActive
                                              ? 'Nonaktifkan akun ${s.employeeName}?'
                                              : 'Aktifkan kembali akun ${s.employeeName}?',
                                          confirmColor: s.isActive
                                              ? Colors.red
                                              : Colors.green,
                                        );
                                        if (!ok || !mounted) return;
                                        await adminProvider.toggleStaffActive(
                                          storeId: storeId,
                                          userId: s.userId!,
                                          isActive: !s.isActive,
                                        );
                                      },
                              ),
                            ],
                          ),
                  );
                },
              ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 390, child: formCard),
                const SizedBox(width: 20),
                Expanded(child: listCard),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [formCard, const SizedBox(height: 16), listCard],
          ),
        );
      },
    );
  }
}
