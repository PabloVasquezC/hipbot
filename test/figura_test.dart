import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/widgets/figura.dart';

void main() {
  test('solo se mueve la cabeza: del pecho para abajo queda quieto', () {
    const pose = Pose(baja: 0.21, gira: 0.09, ladea: 0.035);
    for (var y = 640.0; y <= 923; y += 20) {
      for (var x = 0.0; x <= 900; x += 50) {
        expect(mover(x, y, pose), Offset(x, y));
      }
    }
    const nariz = Offset(450, 340);
    expect(mover(nariz.dx, nariz.dy, pose).dy, greaterThan(nariz.dy + 20));
  });

  test('sin movimiento es la foto tal cual', () {
    expect(mover(300, 200, const Pose()), const Offset(300, 200));
  });

  test('la cabeza llega abajo justo en el golpe', () {
    expect(cabeceo(0), 1);
    expect(cabeceo(1), 1);
    expect(cabeceo(0.5), closeTo(0, 1e-9));
  });
}
