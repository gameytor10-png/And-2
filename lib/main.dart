// Andamion Tracker - main.dart (con sqflite, export CSV y ajustes básicos)
// Nota: Este código está listo para compilar en un entorno Flutter local.
// Añade permisos de almacenamiento en AndroidManifest si es necesario para tu versión de Android.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DBProvider.db.initDB();
  runApp(AndamionApp());
}

class AndamionApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Andamion Tracker',
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: HomePage(),
    );
  }
}

class WorkEntry {
  int? id;
  DateTime date;
  double hours;
  double overtime;
  double mileageKm;
  String? notes;
  bool paid;

  WorkEntry({
    this.id,
    required this.date,
    required this.hours,
    required this.overtime,
    required this.mileageKm,
    this.notes,
    this.paid = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'hours': hours,
      'overtime': overtime,
      'mileageKm': mileageKm,
      'notes': notes,
      'paid': paid ? 1 : 0,
    };
  }

  static WorkEntry fromMap(Map<String, dynamic> m) {
    return WorkEntry(
      id: m['id'] as int?,
      date: DateTime.parse(m['date'] as String),
      hours: (m['hours'] as num).toDouble(),
      overtime: (m['overtime'] as num).toDouble(),
      mileageKm: (m['mileageKm'] as num).toDouble(),
      notes: m['notes'] as String?,
      paid: (m['paid'] as int) == 1,
    );
  }
}

// ------------------ DB Provider (sqflite) ------------------
class DBProvider {
  static final DBProvider db = DBProvider._();
  DBProvider._();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    await initDB();
    return _database!;
  }

  Future<void> initDB() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final path = p.join(documentsDirectory.path, "andamion_tracker.db");
    _database = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE entries (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT,
          hours REAL,
          overtime REAL,
          mileageKm REAL,
          notes TEXT,
          paid INTEGER
        )
      ''');
    });
  }

  Future<List<WorkEntry>> getAllEntries() async {
    final db = await database;
    final res = await db.query('entries', orderBy: 'date DESC');
    return res.map((m) => WorkEntry.fromMap(m)).toList();
  }

  Future<WorkEntry> insertEntry(WorkEntry e) async {
    final db = await database;
    e.id = await db.insert('entries', e.toMap());
    return e;
  }

  Future<int> updateEntry(WorkEntry e) async {
    final db = await database;
    return await db.update('entries', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
  }

  Future<int> deleteEntry(int id) async {
    final db = await database;
    return await db.delete('entries', where: 'id = ?', whereArgs: [id]);
  }
}

// ------------------ Settings (SharedPreferences) ------------------
class Settings {
  static const _hourKey = 'rate_hour';
  static const _overtimeKey = 'rate_overtime';
  static const _kmKey = 'rate_km';

  static Future<void> saveRates(double hour, double overtime, double km) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_hourKey, hour);
    await prefs.setDouble(_overtimeKey, overtime);
    await prefs.setDouble(_kmKey, km);
  }

  static Future<List<double>> loadRates() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getDouble(_hourKey) ?? 10.0;
    final overtime = prefs.getDouble(_overtimeKey) ?? 15.0;
    final km = prefs.getDouble(_kmKey) ?? 0.2;
    return [hour, overtime, km];
  }
}

// ------------------ Home Page ------------------
class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<WorkEntry> entries = [];
  bool loading = true;
  double rateHour = 10.0, rateOvertime = 15.0, rateKm = 0.2;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final rates = await Settings.loadRates();
    rateHour = rates[0];
    rateOvertime = rates[1];
    rateKm = rates[2];
    entries = await DBProvider.db.getAllEntries();
    setState(() { loading = false; });
  }

  double getTotalUnpaidAmount() {
    double total = 0.0;
    for (var e in entries) {
      if (!e.paid) {
        total += e.hours * rateHour + e.overtime * rateOvertime + e.mileageKm * rateKm;
      }
    }
    return total;
  }

  Future<void> _exportCsv() async {
    if (entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No hay registros para exportar.')));
      return;
    }
    List<List<dynamic>> rows = [
      ['id','fecha','horas','horas_extra','km','notas','pagado']
    ];
    for (var e in entries) {
      rows.add([e.id, DateFormat('yyyy-MM-dd').format(e.date), e.hours, e.overtime, e.mileageKm, e.notes ?? '', e.paid ? 1 : 0]);
    }
    String csv = const ListToCsvConverter().convert(rows);
    final dir = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'andamion_entries_${DateTime.now().millisecondsSinceEpoch}.csv');
    final file = File(path);
    await file.writeAsString(csv);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('CSV exportado: ' + path)));
  }

  @override
  Widget build(BuildContext context) {
    final unpaid = getTotalUnpaidAmount();
    return Scaffold(
      appBar: AppBar(
        title: Text('Andamion Tracker'),
        actions: [
          IconButton(icon: Icon(Icons.save_alt), onPressed: _exportCsv, tooltip: 'Exportar CSV'),
          IconButton(icon: Icon(Icons.settings), onPressed: () async {
            final res = await Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsPage()));
            if (res == true) _loadAll();
          }),
        ],
      ),
      body: loading ? Center(child: CircularProgressIndicator()) : Column(
        children: [
          Card(
            margin: EdgeInsets.all(8),
            child: ListTile(
              leading: Icon(Icons.account_balance_wallet),
              title: Text('Total pendiente'),
              subtitle: Text('€ ' + unpaid.toStringAsFixed(2)),
            ),
          ),
          Expanded(
            child: entries.isEmpty ? Center(child: Text('No hay registros. Pulsa + para añadir.')) :
            ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final e = entries[i];
                return Dismissible(
                  key: ValueKey(e.id ?? i),
                  background: Container(color: Colors.red, child: Icon(Icons.delete, color: Colors.white)),
                  onDismissed: (_) async { if (e.id != null) await DBProvider.db.deleteEntry(e.id!); _loadAll(); },
                  child: ListTile(
                    title: Text('${DateFormat.yMMMd().format(e.date)} — ${e.hours} h'),
                    subtitle: Text('Extras: ${e.overtime} h • Km: ${e.mileageKm} • ${e.paid ? "Pagado" : "Pendiente"}'),
                    onTap: () async { final updated = await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditEntryPage(entry: e))); if (updated == true) _loadAll(); },
                    trailing: IconButton(icon: Icon(e.paid ? Icons.check_circle : Icons.circle_outlined), onPressed: () async { e.paid = !e.paid; await DBProvider.db.updateEntry(e); _loadAll(); }),
                  ),
                );
              }
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async { final created = await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditEntryPage())); if (created == true) _loadAll(); },
        child: Icon(Icons.add),
      ),
    );
  }
}

// ------------------ Add / Edit Page ------------------
class AddEditEntryPage extends StatefulWidget {
  final WorkEntry? entry;
  AddEditEntryPage({this.entry});
  @override
  _AddEditEntryPageState createState() => _AddEditEntryPageState();
}

class _AddEditEntryPageState extends State<AddEditEntryPage> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _date;
  late TextEditingController _hoursCtrl;
  late TextEditingController _overtimeCtrl;
  late TextEditingController _kmCtrl;
  late TextEditingController _notesCtrl;
  bool _paid = false;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _date = e?.date ?? DateTime.now();
    _hoursCtrl = TextEditingController(text: e != null ? e.hours.toString() : '8');
    _overtimeCtrl = TextEditingController(text: e != null ? e.overtime.toString() : '0');
    _kmCtrl = TextEditingController(text: e != null ? e.mileageKm.toString() : '0');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _paid = e?.paid ?? false;
  }

  @override
  void dispose() {
    _hoursCtrl.dispose();
    _overtimeCtrl.dispose();
    _kmCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final e = WorkEntry(
      id: widget.entry?.id,
      date: _date,
      hours: double.parse(_hoursCtrl.text),
      overtime: double.parse(_overtimeCtrl.text),
      mileageKm: double.parse(_kmCtrl.text),
      notes: _notesCtrl.text,
      paid: _paid,
    );
    if (widget.entry == null) {
      await DBProvider.db.insertEntry(e);
    } else {
      await DBProvider.db.updateEntry(e);
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.entry == null ? 'Añadir registro' : 'Editar registro')),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              ListTile(title: Text(DateFormat.yMMMMd().format(_date)), trailing: Icon(Icons.calendar_today), onTap: _pickDate),
              TextFormField(controller: _hoursCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Horas trabajadas'), validator: (v) => v == null || v.isEmpty ? 'Introduce horas' : null),
              TextFormField(controller: _overtimeCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Horas extras')),
              TextFormField(controller: _kmCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Kilometraje (km)')),
              TextFormField(controller: _notesCtrl, decoration: InputDecoration(labelText: 'Notas')),
              SwitchListTile(title: Text('Marcar como pagado por la empresa'), value: _paid, onChanged: (v) => setState(() => _paid = v)),
              SizedBox(height: 12),
              ElevatedButton(onPressed: _save, child: Text('Guardar')),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------ Settings Page ------------------
class SettingsPage extends StatefulWidget {
  @override
  _SettingsPageState createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late TextEditingController _hourCtrl;
  late TextEditingController _overtimeCtrl;
  late TextEditingController _kmCtrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rates = await Settings.loadRates();
    _hourCtrl = TextEditingController(text: rates[0].toString());
    _overtimeCtrl = TextEditingController(text: rates[1].toString());
    _kmCtrl = TextEditingController(text: rates[2].toString());
    setState((){});
  }

  Future<void> _save() async {
    final hour = double.tryParse(_hourCtrl.text) ?? 10.0;
    final overtime = double.tryParse(_overtimeCtrl.text) ?? 15.0;
    final km = double.tryParse(_kmCtrl.text) ?? 0.2;
    await Settings.saveRates(hour, overtime, km);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ajustes guardados')));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Ajustes')),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(controller: _hourCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Tarifa por hora (€)')),
            TextField(controller: _overtimeCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Tarifa hora extra (€)')),
            TextField(controller: _kmCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Precio por km (€)')),
            SizedBox(height: 12),
            ElevatedButton(onPressed: _save, child: Text('Guardar ajustes')),
          ],
        ),
      ),
    );
  }
}