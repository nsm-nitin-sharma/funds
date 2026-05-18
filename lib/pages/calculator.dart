import 'package:flutter/material.dart';

/// CalculatorPage – simple full‑screen calculator for FUNDS app
class CalculatorPage extends StatefulWidget {
  const CalculatorPage({Key? key}) : super(key: key);

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String _expression = '';
  String _result = '0';

  final buttons = [
    'C', '⌫', '%', '/',
    '7', '8', '9', '×',
    '4', '5', '6', '−',
    '1', '2', '3', '+',
    '00', '0', '.', '='
  ];

  void _onButtonTap(String label) {
    setState(() {
      if (label == 'C') {
        _expression = '';
        _result = '0';
      } else if (label == '⌫') {
        if (_expression.isNotEmpty) {
          _expression = _expression.substring(0, _expression.length - 1);
        }
      } else if (label == '=') {
        _evaluate();
      } else {
        _expression += label == '×'
            ? '*'
            : label == '−'
            ? '-'
            : label;
      }
    });
  }

  void _evaluate() {
    try {
      final String exp = _expression.replaceAll('×', '*').replaceAll('−', '-');
      final result = _calculate(exp);
      _result = result.toString();
    } catch (_) {
      _result = 'Error';
    }
  }

  double _calculate(String exp) {
    // Very small expression evaluator (handles + - * / % and decimals)
    // This is **not** for production‑grade math but works for a simple calculator.
    List<String> tokens = _tokenize(exp);
    List<double> values = [];
    List<String> ops = [];

    int precedence(String op) => (op == '+' || op == '-') ? 1 : 2;

    void apply() {
      double b = values.removeLast();
      double a = values.removeLast();
      String op = ops.removeLast();
      switch (op) {
        case '+':
          values.add(a + b);
          break;
        case '-':
          values.add(a - b);
          break;
        case '*':
          values.add(a * b);
          break;
        case '/':
          values.add(a / b);
          break;
        case '%':
          values.add(a % b);
          break;
      }
    }

    for (var tok in tokens) {
      if (double.tryParse(tok) != null) {
        values.add(double.parse(tok));
      } else {
        while (ops.isNotEmpty && precedence(ops.last) >= precedence(tok)) {
          apply();
        }
        ops.add(tok);
      }
    }
    while (ops.isNotEmpty) apply();

    return values.isEmpty ? 0 : values.first;
  }

  List<String> _tokenize(String exp) {
    final List<String> tokens = [];
    final buffer = StringBuffer();
    for (int i = 0; i < exp.length; i++) {
      final ch = exp[i];
      if ('0123456789.'.contains(ch)) {
        buffer.write(ch);
      } else {
        if (buffer.isNotEmpty) {
          tokens.add(buffer.toString());
          buffer.clear();
        }
        tokens.add(ch);
      }
    }
    if (buffer.isNotEmpty) tokens.add(buffer.toString());
    return tokens;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final txtColor = dark ? Colors.white : Colors.black;
    return Scaffold(
      backgroundColor: dark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: txtColor),
        title: Text('Calculator', style: TextStyle(color: txtColor)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Expanded(
              child: Container(
                alignment: Alignment.bottomRight,
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _expression.replaceAll('*', '×').replaceAll('-', '−'),
                      style: TextStyle(color: txtColor, fontSize: 28),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _result,
                      style: TextStyle(
                          color: dark ? Colors.greenAccent : Colors.green,
                          fontSize: 36,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            GridView.builder(
              shrinkWrap: true,
              itemCount: buttons.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4, childAspectRatio: 1.2),
              itemBuilder: (context, i) {
                final label = buttons[i];
                final isOperator = '÷×−+/%'.contains(label) || label == '=';
                final bgColor = isOperator
                    ? (dark ? Colors.orange[800] : Colors.orange[300])
                    : (dark ? Colors.grey[850] : Colors.grey[300]);
                return Padding(
                  padding: const EdgeInsets.all(6.0),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: bgColor,
                      foregroundColor: dark ? Colors.white : Colors.black,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _onButtonTap(label),
                    child: Text(
                      label,
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
