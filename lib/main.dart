import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'dart:math';

void main() => runApp(MaterialApp(
      home: FinanceApp(),
      debugShowCheckedModeBanner: false,
    ));

// Модель одной записи расхода
class Expense {
  final String date;
  final double amount;
  final String comment;

  Expense({required this.date, required this.amount, required this.comment});

  // Из строки файла: "12.05.2026 17:25|500|такси"
  factory Expense.fromLine(String line) {
    final parts = line.split('|');
    if (parts.length < 2) return Expense(date: '', amount: 0, comment: '');
    return Expense(
      date: parts[0].trim(),
      amount: double.tryParse(parts[1].replaceAll(',', '.')) ?? 0,
      comment: parts.length >= 3 ? parts[2].trim() : '',
    );
  }

  // В строку файла
  String toLine() {
    return '$date|${amount.toStringAsFixed(0)}|$comment';
  }
}

class FinanceApp extends StatefulWidget {
  @override
  _FinanceAppState createState() => _FinanceAppState();
}

class _FinanceAppState extends State<FinanceApp> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _commentController = TextEditingController();

  List<double> monthlyStats = List.filled(12, 0.0);
  List<Expense> _expenses = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  // Путь к файлу expenses.txt
  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/expenses.txt');
  }

  // Загрузка всех данных
  Future<void> _loadAll() async {
    final file = await _getFile();
    List<Expense> loaded = [];
    List<double> stats = List.filled(12, 0.0);

    if (await file.exists()) {
      final lines = await file.readAsLines();
      for (final line in lines) {
        if (line.trim().isEmpty) continue;
        final e = Expense.fromLine(line);
        if (e.amount > 0) {
          loaded.add(e);
          // Парсим месяц из даты формата "dd.MM.yyyy HH:mm"
          if (e.date.length >= 7) {
            final mStr = e.date.substring(3, 5);
            final m = int.tryParse(mStr);
            if (m != null && m >= 1 && m <= 12) {
              stats[m - 1] += e.amount;
            }
          }
        }
      }
    }

    setState(() {
      _expenses = loaded.reversed.toList(); // свежие сверху
      monthlyStats = stats;
    });
  }

  // Сохранение новой записи
  Future<void> _saveData() async {
    final amt = double.tryParse(_amountController.text.replaceAll(',', '.'));
    if (amt == null || amt <= 0) return;

    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final expense = Expense(
      date: dateStr,
      amount: amt,
      comment: _commentController.text.trim(),
    );

    final file = await _getFile();
    await file.writeAsString('${expense.toLine()}\n', mode: FileMode.append);

    _amountController.clear();
    _commentController.clear();
    FocusScope.of(context).unfocus();

    await _loadAll(); // Перезагружаем всё
  }

  // Экспорт TXT файла
  Future<void> _exportFile() async {
    final file = await _getFile();
    if (!await file.exists() || _expenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Нет данных для экспорта')),
      );
      return;
    }
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Мои расходы',
    );
  }

  @override
  Widget build(BuildContext context) {
    double maxVal = monthlyStats.reduce(max);
    if (maxVal < 100) maxVal = 100;

    return Scaffold(
      appBar: AppBar(
        title: Text('Мои Финансы'),
        backgroundColor: Colors.green[700],
        actions: [
          IconButton(
            icon: Icon(Icons.upload_file, color: Colors.white),
            tooltip: 'Экспорт TXT',
            onPressed: _exportFile,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── ГРАФИК ──────────────────────────────────────────
              Text('РАСХОДЫ ПО МЕСЯЦАМ',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Container(
                height: 220,
                padding: EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(12, (i) {
                    double heightFactor = (monthlyStats[i] / maxVal);
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (monthlyStats[i] > 0)
                          Text(
                            monthlyStats[i].toStringAsFixed(0),
                            style: TextStyle(fontSize: 8, color: Colors.green[700]),
                          ),
                        Container(
                          width: 20,
                          height: heightFactor * 150,
                          color: Colors.blue[400],
                        ),
                        SizedBox(height: 4),
                        Text(
                          ['Я','Ф','М','А','М','И','И','А','С','О','Н','Д'][i],
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    );
                  }),
                ),
              ),

              SizedBox(height: 24),

              // ── ВВОД ────────────────────────────────────────────
              TextField(
                controller: _amountController,
                decoration: InputDecoration(
                  labelText: 'Сумма (руб)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.attach_money),
                ),
                keyboardType: TextInputType.numberWithOptions(decimal: true),
              ),
              SizedBox(height: 12),
              TextField(
                controller: _commentController,
                decoration: InputDecoration(
                  labelText: 'Комментарий',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.comment),
                ),
              ),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: _saveData,
                child: Text('СОХРАНИТЬ',
                    style: TextStyle(fontSize: 18, color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  minimumSize: Size(double.infinity, 60),
                  backgroundColor: Colors.green[600],
                ),
              ),

              SizedBox(height: 28),

              // ── ИСТОРИЯ ─────────────────────────────────────────
              Row(
                children: [
                  Text('ИСТОРИЯ',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  SizedBox(width: 8),
                  Text('(${_expenses.length} записей)',
                      style: TextStyle(color: Colors.grey, fontSize: 13)),
                ],
              ),
              SizedBox(height: 8),

              _expenses.isEmpty
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Записей пока нет',
                            style: TextStyle(color: Colors.grey)),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: NeverScrollableScrollPhysics(),
                      itemCount: _expenses.length,
                      separatorBuilder: (_, __) => Divider(height: 1),
                      itemBuilder: (context, i) {
                        final e = _expenses[i];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          leading: Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.red[50],
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${e.amount.toStringAsFixed(0)} ₽',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.red[700],
                                fontSize: 14,
                              ),
                            ),
                          ),
                          title: Text(
                            e.comment.isEmpty ? '—' : e.comment,
                            style: TextStyle(fontSize: 14),
                          ),
                          subtitle: Text(
                            e.date,
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        );
                      },
                    ),

              SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
