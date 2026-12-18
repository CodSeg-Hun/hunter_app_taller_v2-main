/// Estado del [CircuitBreaker].
enum CircuitState {
  /// Normal: las llamadas pasan.
  closed,

  /// Demasiados fallos seguidos: las llamadas se rechazan sin ir a la red.
  open,

  /// Terminó la espera: se deja pasar UNA llamada de prueba.
  halfOpen,
}

/// Circuit breaker para el backend: tras [failureThreshold] fallos seguidos
/// (red, timeout o 5xx) deja de llamar al servidor durante [openDuration] y
/// responde de inmediato. Luego permite una llamada de prueba: si funciona se
/// cierra; si falla vuelve a abrirse.
///
/// Evita saturar un servidor caído y que el usuario espere el timeout en cada
/// intento. Los errores 4xx no cuentan como fallo (el servidor respondió).
class CircuitBreaker {
  CircuitBreaker({
    this.failureThreshold = 3,
    this.openDuration = const Duration(seconds: 30),
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final int failureThreshold;
  final Duration openDuration;
  final DateTime Function() _now;

  int _failures = 0;
  DateTime? _openedAt;
  bool _probing = false;

  CircuitState get state {
    final opened = _openedAt;
    if (opened == null) return CircuitState.closed;
    return _now().difference(opened) >= openDuration
        ? CircuitState.halfOpen
        : CircuitState.open;
  }

  /// Tiempo que falta para permitir la llamada de prueba.
  Duration get retryIn {
    final opened = _openedAt;
    if (opened == null) return Duration.zero;
    final left = openDuration - _now().difference(opened);
    return left.isNegative ? Duration.zero : left;
  }

  /// Indica si la llamada puede salir. En [CircuitState.halfOpen] solo
  /// autoriza una llamada de prueba a la vez.
  bool tryAcquire() {
    switch (state) {
      case CircuitState.closed:
        return true;
      case CircuitState.open:
        return false;
      case CircuitState.halfOpen:
        if (_probing) return false;
        _probing = true;
        return true;
    }
  }

  void onSuccess() {
    _failures = 0;
    _openedAt = null;
    _probing = false;
  }

  void onFailure() {
    _probing = false;
    _failures++;
    if (_openedAt != null || _failures >= failureThreshold) {
      _openedAt = _now();
    }
  }
}
