import 'package:flutter_test/flutter_test.dart';
import 'package:serv_oeste/shared/utils/formatters/formatters.dart';

void main() {
  test('history dates are converted from US order to Brazilian order once', () {
    const history = '[11/16/26] - ABERTURA: AGUARDANDO AGENDAMENTO - Aberto';

    expect(Formatters.parseServiceHistory(history).single['data'], '16/11/26');
    expect(
      Formatters.extractDateFromDescription(history),
      DateTime(2026, 11, 16),
    );
  });
}
