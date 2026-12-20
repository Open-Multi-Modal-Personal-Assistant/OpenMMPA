import 'dart:async';
import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inspector_gadget/ai/tools/exchange_tool.dart';

import '../../helpers/mock_preferences.dart';

void main() {
  late MockPreferencesService preferences;

  setUp(() {
    preferences = MockPreferencesService();
  });

  group('ExchangeTool.fetchCurrencyExchangeRate', () {
    test('uses api.frankfurter.dev v2 and multiplies by amountFrom', () async {
      Uri? requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          json.encode({
            'date': '2026-12-01',
            'base': 'USD',
            'quote': 'EUR',
            'rate': 0.91718,
          }),
          200,
        );
      });

      final tool = ExchangeTool(httpClient: client);
      final response = await tool.dispatchFunctionCall(
        const FunctionCall('fetchCurrencyExchangeRate', {
          'currencyDate': '2026-12-01',
          'currencyFrom': 'USD',
          'currencyTo': 'EUR',
          'amountFrom': 100.0,
        }),
        preferences,
      );

      expect(requestedUri?.scheme, 'https');
      expect(requestedUri?.host, 'api.frankfurter.dev');
      expect(requestedUri?.path, '/v2/rate/USD/EUR');
      expect(requestedUri?.queryParameters, {'date': '2026-12-01'});
      expect(response.response['exchangeRate'], closeTo(91.718, 0.0001));
    });

    test('handles integer JSON rate and integer amountFrom', () async {
      final client = MockClient((request) async {
        return http.Response(
          json.encode({
            'date': '2026-12-01',
            'base': 'USD',
            'quote': 'USD',
            'rate': 1,
          }),
          200,
        );
      });

      final tool = ExchangeTool(httpClient: client);
      final response = await tool.dispatchFunctionCall(
        const FunctionCall('fetchCurrencyExchangeRate', {
          'currencyDate': '2026-12-01',
          'currencyFrom': 'USD',
          'currencyTo': 'USD',
          'amountFrom': 50,
        }),
        preferences,
      );

      expect(response.response['exchangeRate'], 50.0);
    });

    test('returns 0.0 on non-200 status', () async {
      final client = MockClient((request) async {
        return http.Response(
          json.encode({'status': 422, 'message': 'invalid currency'}),
          422,
        );
      });

      final tool = ExchangeTool(httpClient: client);
      final response = await tool.dispatchFunctionCall(
        const FunctionCall('fetchCurrencyExchangeRate', {
          'currencyFrom': 'USD',
          'currencyTo': 'INVALID',
        }),
        preferences,
      );

      expect(response.response['exchangeRate'], 0.0);
    });

    test('returns 0.0 on malformed JSON body', () async {
      final client = MockClient((request) async {
        return http.Response('not json', 200);
      });

      final tool = ExchangeTool(httpClient: client);
      final response = await tool.dispatchFunctionCall(
        const FunctionCall('fetchCurrencyExchangeRate', {
          'currencyFrom': 'USD',
          'currencyTo': 'EUR',
        }),
        preferences,
      );

      expect(response.response['exchangeRate'], 0.0);
    });

    test('returns 0.0 on non-Map JSON body', () async {
      final client = MockClient((request) async {
        return http.Response(json.encode([1, 2, 3]), 200);
      });

      final tool = ExchangeTool(httpClient: client);
      final response = await tool.dispatchFunctionCall(
        const FunctionCall('fetchCurrencyExchangeRate', {
          'currencyFrom': 'USD',
          'currencyTo': 'EUR',
        }),
        preferences,
      );

      expect(response.response['exchangeRate'], 0.0);
    });

    test('returns 0.0 on negative or non-numeric rate', () async {
      final negativeClient = MockClient((request) async {
        return http.Response(json.encode({'rate': -0.5}), 200);
      });
      final stringClient = MockClient((request) async {
        return http.Response(json.encode({'rate': '0.91'}), 200);
      });

      final negativeResponse = await ExchangeTool(httpClient: negativeClient)
          .dispatchFunctionCall(
            const FunctionCall('fetchCurrencyExchangeRate', {
              'currencyFrom': 'USD',
              'currencyTo': 'EUR',
            }),
            preferences,
          );
      final stringResponse = await ExchangeTool(httpClient: stringClient)
          .dispatchFunctionCall(
            const FunctionCall('fetchCurrencyExchangeRate', {
              'currencyFrom': 'USD',
              'currencyTo': 'EUR',
            }),
            preferences,
          );

      expect(negativeResponse.response['exchangeRate'], 0.0);
      expect(stringResponse.response['exchangeRate'], 0.0);
    });

    test('returns 0.0 on network or timeout exceptions', () async {
      final networkClient = MockClient((request) async {
        throw http.ClientException('connection failed');
      });
      final timeoutClient = MockClient((request) async {
        throw TimeoutException('timed out');
      });

      final networkResponse = await ExchangeTool(httpClient: networkClient)
          .dispatchFunctionCall(
            const FunctionCall('fetchCurrencyExchangeRate', {
              'currencyFrom': 'USD',
              'currencyTo': 'EUR',
            }),
            preferences,
          );
      final timeoutResponse = await ExchangeTool(httpClient: timeoutClient)
          .dispatchFunctionCall(
            const FunctionCall('fetchCurrencyExchangeRate', {
              'currencyFrom': 'USD',
              'currencyTo': 'EUR',
            }),
            preferences,
          );

      expect(networkResponse.response['exchangeRate'], 0.0);
      expect(timeoutResponse.response['exchangeRate'], 0.0);
    });
  });

  group('ExchangeTool.fetchCryptoExchangeRate', () {
    test('returns double rate including integer JSON values', () async {
      final client = MockClient((request) async {
        return http.Response(json.encode({'USD': 100000}), 200);
      });

      final tool = ExchangeTool(httpClient: client);
      final response = await tool.dispatchFunctionCall(
        const FunctionCall('fetchCryptoExchangeRate', {
          'cryptoFromTicker': 'BTC',
          'currencyToTicker': 'USD',
        }),
        preferences,
      );

      expect(response.response['exchangeRate'], 100000.0);
    });

    test('returns 0.0 on non-200 status and exceptions', () async {
      final errorClient = MockClient((request) async {
        return http.Response('server error', 500);
      });
      final throwingClient = MockClient((request) async {
        throw http.ClientException('network down');
      });

      final errorResponse = await ExchangeTool(httpClient: errorClient)
          .dispatchFunctionCall(
            const FunctionCall('fetchCryptoExchangeRate', {
              'cryptoFromTicker': 'BTC',
              'currencyToTicker': 'USD',
            }),
            preferences,
          );
      final throwingResponse = await ExchangeTool(httpClient: throwingClient)
          .dispatchFunctionCall(
            const FunctionCall('fetchCryptoExchangeRate', {
              'cryptoFromTicker': 'BTC',
              'currencyToTicker': 'USD',
            }),
            preferences,
          );

      expect(errorResponse.response['exchangeRate'], 0.0);
      expect(throwingResponse.response['exchangeRate'], 0.0);
    });
  });
}
