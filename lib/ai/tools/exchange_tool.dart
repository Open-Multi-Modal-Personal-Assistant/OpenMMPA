import 'dart:convert';

import 'package:dart_helper_utils/dart_helper_utils.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:http/http.dart' as http;
import 'package:inspector_gadget/ai/tools/currency_request.dart';
import 'package:inspector_gadget/ai/tools/function_tool.dart';
import 'package:inspector_gadget/preferences/service/preferences.dart';

class ExchangeTool implements FunctionTool {
  ExchangeTool({http.Client? httpClient}) : _httpClient = httpClient;

  static const _requestTimeout = Duration(seconds: 10);

  final http.Client? _httpClient;

  Future<http.Response> _httpGet(Uri uri) {
    final request = _httpClient != null ? _httpClient.get(uri) : http.get(uri);
    return request.timeout(_requestTimeout);
  }

  @override
  bool isAvailable(PreferencesService preferences) {
    return true;
  }

  @override
  List<FunctionDeclaration> getFunctionDeclarations(
    PreferencesService preferences,
  ) {
    return [
      FunctionDeclaration(
        'fetchCurrencyExchangeRate',
        'Fetch the exchange rate between two currencies.',
        parameters: {
          'currencyDate': Schema.string(
            description:
                'A date or the value "latest" '
                'if a time period is not specified',
          ),
          'currencyFrom': Schema.string(
            description: 'The currency to convert from in ISO 4217 format',
          ),
          'currencyTo': Schema.string(
            description: 'The currency to convert to in ISO 4217 format',
          ),
          'amountFrom': Schema.number(
            description:
                'The amount which needs to be converted, '
                'defaults to 1.0',
          ),
        },
        optionalParameters: ['currencyDate', 'amountFrom'],
      ),
      FunctionDeclaration(
        'fetchCryptoExchangeRate',
        'Fetch the immediate exchange rate between two crypto currencies '
            'or a crypto currency and a money currency.',
        parameters: {
          'cryptoFromTicker': Schema.string(
            description: 'The crypto currency ticker symbol to convert from',
          ),
          'currencyToTicker': Schema.string(
            description:
                'The money currency to convert to in ISO 4217 '
                'format or crypto currency ticker symbol',
          ),
        },
      ),
    ];
  }

  @override
  Tool getTool(PreferencesService preferences) {
    return Tool.functionDeclarations(getFunctionDeclarations(preferences));
  }

  @override
  bool canDispatchFunctionCall(FunctionCall call) {
    return [
      'fetchCurrencyExchangeRate',
      'fetchCryptoExchangeRate',
    ].contains(call.name);
  }

  @override
  Future<FunctionResponse> dispatchFunctionCall(
    FunctionCall call,
    PreferencesService preferences,
  ) async {
    final result = switch (call.name) {
      'fetchCurrencyExchangeRate' => {
        'exchangeRate': await _fetchCurrencyExchangeRate(
          CurrencyRequest.fromJson(call.args),
        ),
      },
      'fetchCryptoExchangeRate' => {
        'exchangeRate': await _fetchCryptoExchangeRate(
          CurrencyRequest.fromJson(call.args),
        ),
      },
      _ => <String, String>{},
    };

    return FunctionResponse(call.name, result);
  }

  Future<double> _fetchCurrencyExchangeRate(
    CurrencyRequest currencyRequest,
  ) async {
    const frankfurterHost = 'api.frankfurter.dev';
    final formattedDate = currencyRequest.currencyDate.format('yyyy-MM-dd');
    final frankfurterUrl = Uri(
      scheme: 'https',
      host: frankfurterHost,
      pathSegments: [
        'v2',
        'rate',
        currencyRequest.currencyFrom,
        currencyRequest.currencyTo,
      ],
      queryParameters: {'date': formattedDate},
    );
    try {
      final exchangeResult = await _httpGet(frankfurterUrl);
      if (exchangeResult.statusCode == 200) {
        final decoded = json.decode(exchangeResult.body);
        if (decoded is Map<String, dynamic>) {
          final rate = decoded['rate'];
          if (rate is num && rate.isFinite && rate >= 0) {
            return rate.toDouble() * currencyRequest.amountFrom;
          }
        }
      }
    } on Exception {
      return 0.0;
    }

    return 0.0;
  }

  Future<double> _fetchCryptoExchangeRate(
    CurrencyRequest currencyRequest,
  ) async {
    const cryptoCompareBaseUrl = 'min-api.cryptocompare.com';
    const cryptoComparePath = '/data/price';
    final cryptoCompareUrl = Uri.https(
      cryptoCompareBaseUrl,
      cryptoComparePath,
      {
        'fsym': currencyRequest.currencyFrom,
        'tsyms': currencyRequest.currencyTo,
      },
    );
    try {
      final exchangeResult = await _httpGet(cryptoCompareUrl);
      if (exchangeResult.statusCode == 200) {
        final decoded = json.decode(exchangeResult.body);
        if (decoded is Map<String, dynamic>) {
          final rate = decoded[currencyRequest.currencyTo];
          if (rate is num && rate.isFinite && rate >= 0) {
            return rate.toDouble();
          }
        }
      }
    } on Exception {
      return 0.0;
    }

    return 0.0;
  }
}
