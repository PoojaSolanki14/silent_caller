import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import 'models.dart';

/// Searchable contact list. Pops with the chosen [SilentRule], or null.
class PickContactPage extends StatefulWidget {
  const PickContactPage({super.key});

  @override
  State<PickContactPage> createState() => _PickContactPageState();
}

class _PickContactPageState extends State<PickContactPage> {
  List<Contact> _contacts = const [];
  String _query = '';
  bool _loading = true;
  bool _denied = false;
  bool _permanentlyDenied = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _denied = false;
      _permanentlyDenied = false;
    });

    final status = await FlutterContacts.permissions.request(
      PermissionType.read,
    );
    final allowed =
        status == PermissionStatus.granted || status == PermissionStatus.limited;
    if (!allowed) {
      if (mounted) {
        setState(() {
          _denied = true;
          _permanentlyDenied = status == PermissionStatus.permanentlyDenied;
          _loading = false;
        });
      }
      return;
    }

    final contacts = await FlutterContacts.getAll(
      properties: {ContactProperty.phone},
    );
    contacts.removeWhere((c) => c.phones.isEmpty);
    contacts.sort(
      (a, b) => _nameOf(a).toLowerCase().compareTo(_nameOf(b).toLowerCase()),
    );
    if (mounted) {
      setState(() {
        _contacts = contacts;
        _loading = false;
      });
    }
  }

  static String _nameOf(Contact c) {
    final name = c.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return c.phones.isEmpty ? '(no name)' : c.phones.first.number;
  }

  static String _digits(String value) => value.replaceAll(RegExp(r'[^0-9]'), '');

  List<Contact> get _visible {
    if (_query.isEmpty) return _contacts;
    final q = _query.toLowerCase();
    final digits = _digits(_query);
    return _contacts.where((c) {
      if (_nameOf(c).toLowerCase().contains(q)) return true;
      if (digits.isEmpty) return false;
      return c.phones.any((p) => _digits(p.number).contains(digits));
    }).toList();
  }

  Future<void> _choose(Contact contact) async {
    var phone = contact.phones.first;
    if (contact.phones.length > 1) {
      final picked = await showDialog<Phone>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(_nameOf(contact)),
          children: [
            for (final p in contact.phones)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, p),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.number),
                  subtitle: Text(p.label.customLabel ?? p.label.label.name),
                ),
              ),
          ],
        ),
      );
      if (picked == null) return;
      phone = picked;
    }
    if (!mounted) return;
    Navigator.pop(
      context,
      SilentRule(name: _nameOf(contact), number: phone.number),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose a contact')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_denied) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.contacts_outlined, size: 48),
            const SizedBox(height: 16),
            Text(
              _permanentlyDenied
                  ? 'Contacts access is blocked in system settings.\n'
                        'You can still add a number by hand.'
                  : 'Contacts permission was denied.\n'
                        'You can still add a number by hand.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            if (_permanentlyDenied)
              FilledButton(
                onPressed: FlutterContacts.permissions.openSettings,
                child: const Text('Open settings'),
              )
            else
              FilledButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }

    final visible = _visible;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name or number',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const Center(child: Text('No contacts with phone numbers'))
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) {
                    final c = visible[i];
                    final name = _nameOf(c);
                    return ListTile(
                      leading: CircleAvatar(
                        child: Text(name.substring(0, 1).toUpperCase()),
                      ),
                      title: Text(name),
                      subtitle: Text(
                        c.phones.map((p) => p.number).join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _choose(c),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
