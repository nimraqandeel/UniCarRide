
import 'package:flutter/material.dart';

import '../../models/emergency_contact.dart';
import '../../services/emergency_contact_service.dart';
import '../../theme/app_theme.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState
    extends State<EmergencyContactsScreen> {
  final EmergencyContactService _service = EmergencyContactService();

  List<EmergencyContact> _contacts = [];
  bool _isLoading = true;

  static const List<String> _relationships = [
    'Father',
    'Mother',
    'Brother',
    'Sister',
    'Friend',
    'Guardian',
    'Roommate',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    try {
      final contacts = await _service.getContacts();

      if (!mounted) return;

      setState(() {
        _contacts = contacts;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);
      _showMessage('Could not load contacts: $e');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showContactDialog({
    EmergencyContact? contact,
  }) async {
    final nameController = TextEditingController(
      text: contact?.contactName ?? '',
    );

    final phoneController = TextEditingController(
      text: contact?.phoneNumber ?? '',
    );

    String selectedRelationship =
        contact?.relationship != null &&
                _relationships.contains(contact!.relationship)
            ? contact.relationship!
            : 'Friend';

    bool isPrimary = contact?.isPrimary ?? false;
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: AppTheme.card,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(
                  color: AppTheme.border,
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 430,
                  maxHeight: MediaQuery.of(context).size.height * 0.82,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: AppTheme.cyan.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.contact_emergency_rounded,
                              color: AppTheme.cyan,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              contact == null
                                  ? 'Add Emergency Contact'
                                  : 'Edit Emergency Contact',
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () => Navigator.pop(dialogContext),
                            icon: Icon(
                              Icons.close_rounded,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'CONTACT INFORMATION',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(color: AppTheme.textPrimary),
                        decoration: _inputDecoration(
                          label: 'Contact Name',
                          hint: 'Enter full name',
                          icon: Icons.person_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        style: TextStyle(color: AppTheme.textPrimary),
                        decoration: _inputDecoration(
                          label: 'Phone Number',
                          hint: '+92 300 1234567',
                          icon: Icons.phone_outlined,
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: selectedRelationship,
                        dropdownColor: AppTheme.card,
                        style: TextStyle(color: AppTheme.textPrimary),
                        decoration: _inputDecoration(
                          label: 'Relationship',
                          hint: 'Select relationship',
                          icon: Icons.people_outline_rounded,
                        ),
                        items: _relationships.map((relationship) {
                          return DropdownMenuItem<String>(
                            value: relationship,
                            child: Text(relationship),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedRelationship = value ?? 'Friend';
                          });
                        },
                      ),
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: CheckboxListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          activeColor: AppTheme.cyan,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            'Primary Contact',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            'Mark as your main emergency contact.',
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          value: isPrimary,
                          onChanged: (value) {
                            setDialogState(() {
                              isPrimary = value ?? false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.pop(dialogContext),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.textSecondary,
                                side: BorderSide(color: AppTheme.border),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.cyan,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      setDialogState(() {
                                        isSaving = true;
                                      });

                                      try {
                                        if (contact == null) {
                                          await _service.addContact(
                                            contactName: nameController.text,
                                            phoneNumber: phoneController.text,
                                            relationship:
                                                selectedRelationship,
                                            isPrimary: isPrimary,
                                          );
                                        } else {
                                          await _service.updateContact(
                                            contactId: contact.id,
                                            contactName: nameController.text,
                                            phoneNumber: phoneController.text,
                                            relationship:
                                                selectedRelationship,
                                            isPrimary: isPrimary,
                                          );
                                        }

                                        if (!mounted) return;

                                        Navigator.pop(dialogContext);

                                        _showMessage(
                                          contact == null
                                              ? 'Emergency contact added.'
                                              : 'Emergency contact updated.',
                                        );

                                        await _loadContacts();
                                      } catch (e) {
                                        setDialogState(() {
                                          isSaving = false;
                                        });

                                        if (!mounted) return;

                                        _showMessage('Error: $e');
                                      }
                                    },
                              child: isSaving
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.black,
                                      ),
                                    )
                                  : const Text(
                                      'Save Contact',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nameController.dispose();
    phoneController.dispose();
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: AppTheme.cyan, size: 21),
      labelStyle: TextStyle(color: AppTheme.textSecondary),
      hintStyle: TextStyle(
        color: AppTheme.textSecondary.withValues(alpha: 0.6),
        fontSize: 12,
      ),
      filled: true,
      fillColor: AppTheme.background,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: AppTheme.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: AppTheme.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(
          color: AppTheme.cyan,
          width: 1.5,
        ),
      ),
    );
  }

  Future<void> _deleteContact(EmergencyContact contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'Delete Contact?',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        content: Text(
          'Delete ${contact.contactName} from emergency contacts?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _service.deleteContact(contact.id);

      if (!mounted) return;

      _showMessage('Contact deleted.');
      await _loadContacts();
    } catch (e) {
      if (!mounted) return;

      _showMessage('Could not delete contact: $e');
    }
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.card,
            AppTheme.cyan.withValues(alpha: 0.10),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.cyan.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.cyan.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.shield_rounded,
                  color: AppTheme.cyan,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Your Safety Network',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Add trusted people who can be contacted in an emergency. '
            'Keep their phone numbers up to date.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.people_alt_outlined,
                color: AppTheme.cyan,
                size: 18,
              ),
              const SizedBox(width: 7),
              Text(
                '${_contacts.length} saved contact${_contacts.length == 1 ? '' : 's'}',
                style: TextStyle(
                  color: AppTheme.cyan,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              if (_contacts.any((contact) => contact.isPrimary))
                Row(
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      color: Colors.greenAccent,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Primary set',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard(EmergencyContact contact) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: contact.isPrimary
              ? AppTheme.cyan.withValues(alpha: 0.5)
              : AppTheme.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 14,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: contact.isPrimary
                    ? AppTheme.cyan.withValues(alpha: 0.15)
                    : AppTheme.purple.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                contact.isPrimary
                    ? Icons.star_rounded
                    : Icons.person_rounded,
                color: contact.isPrimary
                    ? AppTheme.cyan
                    : AppTheme.purple,
                size: 23,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        contact.contactName,
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (contact.isPrimary)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.cyan.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'PRIMARY',
                            style: TextStyle(
                              color: AppTheme.cyan,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(
                        Icons.phone_outlined,
                        size: 14,
                        color: AppTheme.cyan,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          contact.phoneNumber,
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: 14,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        contact.relationship ?? 'Emergency contact',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              icon: Icon(
                Icons.more_vert_rounded,
                color: AppTheme.textSecondary,
              ),
              color: AppTheme.card,
              onSelected: (value) {
                if (value == 'edit') {
                  _showContactDialog(contact: contact);
                } else if (value == 'delete') {
                  _deleteContact(contact);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        color: AppTheme.cyan,
                        size: 19,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Edit',
                        style: TextStyle(color: AppTheme.textPrimary),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                        size: 19,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Delete',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 25,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppTheme.cyan.withValues(alpha: 0.09),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.contact_emergency_rounded,
              size: 48,
              color: AppTheme.cyan,
            ),
          ),
          const SizedBox(height: 17),
          Text(
            'No Emergency Contacts',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add someone you trust so they can be contacted '
            'in an emergency.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: () => _showContactDialog(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Your First Contact'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.cyan,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF666F9A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF666F9A),
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Emergency Contacts',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      floatingActionButton: _contacts.isEmpty || _isLoading
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showContactDialog(),
              backgroundColor: AppTheme.cyan,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Add Contact',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: AppTheme.cyan,
              ),
            )
          : RefreshIndicator(
              color: AppTheme.cyan,
              onRefresh: _loadContacts,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 100),
                children: [
                  _buildHeader(),
                  if (_contacts.isEmpty) ...[
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.10,
                    ),
                    _buildEmptyState(),
                  ] else ...[
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Text(
                          'SAVED CONTACTS',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${_contacts.length} total',
                          style: TextStyle(
                            color: AppTheme.cyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ..._contacts.map(_buildContactCard),
                  ],
                ],
              ),
            ),
    );
  }
}
