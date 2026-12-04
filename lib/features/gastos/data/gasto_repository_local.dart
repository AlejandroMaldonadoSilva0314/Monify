import 'dart:convert';

import '../../../core/utils/fecha_civil.dart';
import '../../../core/utils/montos.dart';

import '../models/bolsillo.dart';
import '../models/categoria.dart';
import '../models/fiado.dart';
import '../models/gasto.dart';
import '../models/meta_ahorro.dart';
import 'almacen_local.dart';
import 'gasto_repository.dart';

/// Conserva las colecciones JSON y claves usadas por las versiones anteriores.
class GastoRepositoryLocal implements GastoRepository {
  @override
  Future<double> obtenerPresupuestoSemanal() =>
      AlmacenLocal.usar(AlmacenLocal.leerPresupuesto);

  @override
  Future<void> guardarPresupuestoSemanal(double monto) => AlmacenLocal.usar(
    (prefs) => AlmacenLocal.guardarPresupuesto(prefs, monto),
  );

  Future<List<T>> _obtener<T>(
    String clave,
    T Function(String, Map<String, dynamic>) leer,
  ) => AlmacenLocal.usar(
    (prefs) => [
      for (final fila in AlmacenLocal.leerFilas(prefs, clave))
        leer(fila['id'] as String, fila),
    ],
  );

  Future<void> _agregar(String clave, Map<String, dynamic> registro) =>
      _editar(clave, (filas) => filas.add(registro));

  Future<void> _actualizar(String clave, Map<String, dynamic> registro) =>
      _editar(clave, (filas) {
        final indice = filas.indexWhere((fila) => fila['id'] == registro['id']);
        if (indice != -1) filas[indice] = registro;
      });

  Future<void> _eliminar(String clave, String id) =>
      _editar(clave, (filas) => filas.removeWhere((fila) => fila['id'] == id));

  Future<void> _editar(
    String clave,
    void Function(List<Map<String, dynamic>>) cambiar,
  ) => AlmacenLocal.usar((prefs) async {
    final filas = AlmacenLocal.leerFilas(prefs, clave);
    cambiar(filas);
    await AlmacenLocal.escribir(prefs, clave, jsonEncode(filas));
  });

  @override
  Future<List<Gasto>> obtenerGastos() =>
      _obtener(AlmacenLocal.gastos, Gasto.fromMap);

  @override
  Future<void> agregarGasto(Gasto gasto) =>
      _guardarMovimiento(gasto, editar: false);

  @override
  Future<void> actualizarGasto(Gasto gasto) =>
      _guardarMovimiento(gasto, editar: true);

  Future<void> _guardarMovimiento(
    Gasto gasto, {
    required bool editar,
  }) => AlmacenLocal.usar((prefs) async {
    if (!Montos.valido(gasto.monto) ||
        Montos.centavos(gasto.monto) <= 0 ||
        gasto.titulo.trim().isEmpty ||
        FechaCivil.dia(gasto.fecha).isAfter(FechaCivil.dia(DateTime.now()))) {
      throw ArgumentError(
        'El monto, la descripción o la fecha no son válidos.',
      );
    }
    final categorias = AlmacenLocal.leerFilas(prefs, AlmacenLocal.categorias);
    final categoriaExiste =
        Categoria.predeterminadas.any((c) => c.id == gasto.categoriaId) ||
        categorias.any((c) => c['id'] == gasto.categoriaId);
    final bolsillo = gasto.bolsilloId;
    if (!categoriaExiste ||
        (bolsillo != null &&
            !AlmacenLocal.leerFilas(
              prefs,
              AlmacenLocal.bolsillos,
            ).any((b) => b['id'] == bolsillo))) {
      throw StateError('La categoría o el bolsillo seleccionado ya no existe.');
    }
    final filas = AlmacenLocal.leerFilas(prefs, AlmacenLocal.gastos);
    final indices = [
      for (var i = 0; i < filas.length; i++)
        if (filas[i]['id'] == gasto.id) i,
    ];
    if (indices.length != (editar ? 1 : 0)) {
      throw StateError('No se puede guardar este identificador de movimiento.');
    }
    final registro = {'id': gasto.id, ...gasto.toMap()};
    if (editar) {
      filas[indices.single] = registro;
    } else {
      filas.add(registro);
    }
    await AlmacenLocal.escribir(prefs, AlmacenLocal.gastos, jsonEncode(filas));
  });

  @override
  Future<void> eliminarGasto(String id) => _eliminar(AlmacenLocal.gastos, id);

  @override
  Future<List<Bolsillo>> obtenerBolsillos() =>
      _obtener(AlmacenLocal.bolsillos, Bolsillo.fromMap);

  @override
  Future<void> agregarBolsillo(Bolsillo bolsillo) => _agregar(
    AlmacenLocal.bolsillos,
    {'id': bolsillo.id, ...bolsillo.toMap()},
  );

  @override
  Future<void> actualizarBolsillo(Bolsillo bolsillo) => _actualizar(
    AlmacenLocal.bolsillos,
    {'id': bolsillo.id, ...bolsillo.toMap()},
  );

  @override
  Future<void> eliminarBolsillo(String id) => AlmacenLocal.usar((prefs) async {
    final bolsillos = AlmacenLocal.leerFilas(prefs, AlmacenLocal.bolsillos);
    if (!bolsillos.any((fila) => fila['id'] == id)) return;
    bolsillos.removeWhere((fila) => fila['id'] == id);

    final gastos = AlmacenLocal.leerFilas(prefs, AlmacenLocal.gastos);
    final asociados = gastos.where((fila) => fila['bolsilloId'] == id).toList();
    for (final gasto in asociados) {
      gasto.remove('bolsilloId');
    }
    // Los movimientos siguen existiendo y conservan su importe y su categoría.
    await AlmacenLocal.aplicarRespaldo(prefs, {
      AlmacenLocal.bolsillos: jsonEncode(bolsillos),
      if (asociados.isNotEmpty) AlmacenLocal.gastos: jsonEncode(gastos),
    });
  });

  @override
  Future<List<Fiado>> obtenerFiados() =>
      _obtener(AlmacenLocal.fiados, Fiado.fromMap);

  @override
  Future<void> agregarFiado(Fiado fiado) =>
      _agregar(AlmacenLocal.fiados, {'id': fiado.id, ...fiado.toMap()});

  @override
  Future<void> actualizarFiado(Fiado fiado) =>
      _actualizar(AlmacenLocal.fiados, {'id': fiado.id, ...fiado.toMap()});

  @override
  Future<void> eliminarFiado(String id) => _eliminar(AlmacenLocal.fiados, id);

  @override
  Future<List<MetaAhorro>> obtenerMetas() =>
      _obtener(AlmacenLocal.metas, MetaAhorro.fromMap);

  @override
  Future<void> agregarMeta(MetaAhorro meta) =>
      _agregar(AlmacenLocal.metas, {'id': meta.id, ...meta.toMap()});

  @override
  Future<void> actualizarMeta(MetaAhorro meta) =>
      _actualizar(AlmacenLocal.metas, {'id': meta.id, ...meta.toMap()});

  @override
  Future<void> eliminarMeta(String id) => _eliminar(AlmacenLocal.metas, id);

  @override
  Future<List<Categoria>> obtenerCategorias() async => [
    ...Categoria.predeterminadas,
    ...await _obtener(AlmacenLocal.categorias, Categoria.fromMap),
  ];

  @override
  Future<void> agregarCategoria(Categoria categoria) => _agregar(
    AlmacenLocal.categorias,
    {'id': categoria.id, ...categoria.toMap()},
  );

  @override
  Future<void> actualizarCategoria(Categoria categoria) => _actualizar(
    AlmacenLocal.categorias,
    {'id': categoria.id, ...categoria.toMap()},
  );

  @override
  Future<void> eliminarCategoria(String id) =>
      _eliminar(AlmacenLocal.categorias, id);
}
