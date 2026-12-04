import 'package:flutter/material.dart';

import '../../../core/utils/montos.dart';

Future<double?> editarPresupuesto(BuildContext context, double presupuesto) {
  final form = GlobalKey<FormState>();
  var texto = presupuesto > 0 ? Montos.paraEditar(presupuesto) : '';

  return showDialog<double>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Presupuesto semanal'),
      content: Form(
        key: form,
        child: TextFormField(
          initialValue: texto,
          onChanged: (valor) => texto = valor,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Monto semanal (COP)',
            helperText: 'Usa 0 para desactivar.',
          ),
          validator: (valor) {
            if (Montos.interpretar(valor ?? '') == null) {
              return 'Usa un importe como 150.000 o 0.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(context, Montos.interpretar(texto));
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}
