import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/job_model.dart';
import '../providers/job_provider.dart';

class JobFormScreen extends StatefulWidget {
  final Job? jobToEdit;
  final DateTime? initialDate;

  const JobFormScreen({super.key, this.jobToEdit, this.initialDate});

  @override
  State<JobFormScreen> createState() => _JobFormScreenState();
}

class _JobFormScreenState extends State<JobFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _locationController;
  late TextEditingController _clientNameController;
  late TextEditingController _clientPhoneController;
  late TextEditingController _clientEmailController;
  late TextEditingController _priceController;

  late DateTime _startDate;
  late TimeOfDay _startTime;
  late DateTime _endDate;
  late TimeOfDay _endTime;

  late bool _isPaid;
  late int _reminderMinutes;

  final List<Map<String, dynamic>> _reminderOptions = [
    {'label': 'Brak powiadomienia', 'minutes': 0},
    {'label': '15 minut wcześniej', 'minutes': 15},
    {'label': '30 minut wcześniej', 'minutes': 30},
    {'label': '1 godzina wcześniej', 'minutes': 60},
    {'label': '2 godziny wcześniej', 'minutes': 120},
    {'label': '1 dzień wcześniej', 'minutes': 1440},
  ];

  @override
  void initState() {
    super.initState();
    final editJob = widget.jobToEdit;

    final initialBaseDate = editJob?.startDateTime ??
        widget.initialDate ??
        DateTime.now().add(const Duration(hours: 1));

    _startDate = DateTime(
      initialBaseDate.year,
      initialBaseDate.month,
      initialBaseDate.day,
    );
    _startTime = TimeOfDay(
      hour: initialBaseDate.hour,
      minute: (initialBaseDate.minute ~/ 5) * 5,
    );

    final endBaseDate = editJob?.endDateTime ??
        initialBaseDate.add(const Duration(hours: 2));

    _endDate = DateTime(
      endBaseDate.year,
      endBaseDate.month,
      endBaseDate.day,
    );
    _endTime = TimeOfDay(
      hour: endBaseDate.hour,
      minute: (endBaseDate.minute ~/ 5) * 5,
    );

    _titleController = TextEditingController(text: editJob?.title ?? '');
    _descriptionController =
        TextEditingController(text: editJob?.description ?? '');
    _locationController = TextEditingController(text: editJob?.location ?? '');
    _clientNameController =
        TextEditingController(text: editJob?.clientName ?? '');
    _clientPhoneController =
        TextEditingController(text: editJob?.clientPhone ?? '');
    _clientEmailController =
        TextEditingController(text: editJob?.clientEmail ?? '');
    _priceController = TextEditingController(
      text: editJob != null ? editJob.price.toStringAsFixed(2) : '',
    );

    _isPaid = editJob?.isPaid ?? false;
    _reminderMinutes = editJob?.reminderMinutesBefore ?? 60;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _clientNameController.dispose();
    _clientPhoneController.dispose();
    _clientEmailController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  DateTime _combineDateAndTime(DateTime date, TimeOfDay time) {
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      locale: const Locale('pl', 'PL'),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
        // Jeśli data zakończenia była wcześniejsza, dopasuj
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      });
    }
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null) {
      setState(() {
        _startTime = picked;
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2040),
      locale: const Locale('pl', 'PL'),
    );
    if (picked != null) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked != null) {
      setState(() {
        _endTime = picked;
      });
    }
  }

  void _saveJob() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final startDateTime = _combineDateAndTime(_startDate, _startTime);
    final endDateTime = _combineDateAndTime(_endDate, _endTime);

    if (endDateTime.isBefore(startDateTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Czas zakończenia nie może być wcześniejszy niż rozpoczęcia!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final price = double.tryParse(_priceController.text.replaceAll(',', '.')) ?? 0.0;

    final provider = Provider.of<JobProvider>(context, listen: false);

    if (widget.jobToEdit != null) {
      final updatedJob = widget.jobToEdit!.copyWith(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        startDateTime: startDateTime,
        endDateTime: endDateTime,
        location: _locationController.text.trim(),
        clientName: _clientNameController.text.trim(),
        clientPhone: _clientPhoneController.text.trim(),
        clientEmail: _clientEmailController.text.trim(),
        price: price,
        isPaid: _isPaid,
        reminderMinutesBefore: _reminderMinutes,
      );
      await provider.updateJob(updatedJob);
    } else {
      final newJob = Job(
        id: const Uuid().v4(),
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        startDateTime: startDateTime,
        endDateTime: endDateTime,
        location: _locationController.text.trim(),
        clientName: _clientNameController.text.trim(),
        clientPhone: _clientPhoneController.text.trim(),
        clientEmail: _clientEmailController.text.trim(),
        price: price,
        isPaid: _isPaid,
        reminderMinutesBefore: _reminderMinutes,
      );
      await provider.addJob(newJob);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.jobToEdit != null
                ? 'Zlecenie zostało zaktualizowane'
                : 'Nowe zlecenie zostało zapisane',
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd.MM.yyyy');
    final isEditing = widget.jobToEdit != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edycja Zlecenia' : 'Nowe Zlecenie'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: 'Zapisz',
            onPressed: _saveJob,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // Karta danych podstawowych zlecenia
            Card(
              elevation: 0,
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.35),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Szczegóły zlecenia',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Tytuł zlecenia *',
                        hintText: 'np. Montaż instalacji elektrycznej',
                        prefixIcon: Icon(Icons.work_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Proszę podać tytuł zlecenia';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Opis prac / uwagi',
                        hintText: 'np. Przywieźć kable 3x2.5, kontaktować się z kierownikiem',
                        prefixIcon: Icon(Icons.notes_rounded),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _locationController,
                      decoration: const InputDecoration(
                        labelText: 'Lokalizacja prac',
                        hintText: 'np. Hala nr 3, Podwilk lub Marszałkowska 10, Warszawa',
                        prefixIcon: Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Karta Czasu i Terminu
            Card(
              elevation: 0,
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.35),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Termin i Czas trwania',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                    const SizedBox(height: 12),
                    // Start
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: OutlinedButton.icon(
                            onPressed: _pickStartDate,
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: Text('Od: ${dateFormat.format(_startDate)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: _pickStartTime,
                            icon: const Icon(Icons.access_time, size: 18),
                            label: Text(_startTime.format(context)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Koniec
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: OutlinedButton.icon(
                            onPressed: _pickEndDate,
                            icon: const Icon(Icons.event_available, size: 18),
                            label: Text('Do: ${dateFormat.format(_endDate)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: _pickEndTime,
                            icon: const Icon(Icons.access_time_filled, size: 18),
                            label: Text(_endTime.format(context)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Powiadomienie PUSH
                    DropdownButtonFormField<int>(
                      value: _reminderMinutes,
                      decoration: const InputDecoration(
                        labelText: 'Przypomnienie (Push Notification)',
                        prefixIcon: Icon(Icons.notifications_active_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: _reminderOptions.map((opt) {
                        return DropdownMenuItem<int>(
                          value: opt['minutes'] as int,
                          child: Text(opt['label'] as String),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _reminderMinutes = val;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Karta Klienta
            Card(
              elevation: 0,
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.35),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dane klienta',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _clientNameController,
                      decoration: const InputDecoration(
                        labelText: 'Imię i nazwisko / Firma',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _clientPhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Numer telefonu',
                        hintText: '+48 500 600 700',
                        prefixIcon: Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _clientEmailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Adres e-mail',
                        hintText: 'klient@example.com',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Karta Finansów
            Card(
              elevation: 0,
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.35),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rozliczenie',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _priceController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Stawka za zlecenie',
                        suffixText: 'PLN',
                        prefixIcon: Icon(Icons.payments_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val != null && val.isNotEmpty) {
                          final parsed = double.tryParse(val.replaceAll(',', '.'));
                          if (parsed == null) {
                            return 'Wprowadź prawidłową kwotę';
                          }
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Status zlecenia: Zapłacone',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _isPaid
                            ? 'Płatność została w całości uregulowana'
                            : 'Należność pozostaje do zapłaty',
                        style: TextStyle(
                          color: _isPaid ? Colors.green.shade700 : Colors.amber.shade900,
                        ),
                      ),
                      value: _isPaid,
                      activeColor: Colors.green,
                      onChanged: (val) {
                        setState(() {
                          _isPaid = val;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            FilledButton.icon(
              onPressed: _saveJob,
              icon: const Icon(Icons.save_rounded),
              label: Text(
                isEditing ? 'Zapisz zmiany' : 'Utwórz zlecenie',
                style: const TextStyle(fontSize: 16),
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
