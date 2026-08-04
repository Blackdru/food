import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/api_config.dart';
import '../config/app_colors.dart';
import '../config/app_localizations.dart';
import '../models/meal_plan.dart';
import '../providers/theme_provider.dart';

class AIService {
  static String get _baseUrl => ApiConfig.baseUrl;
  static const String _apiKey = ApiConfig.apiKey;
  static const String _model = ApiConfig.model;

  late final Dio _dio;

  AIService() {
    _dio = Dio();
    _dio.options.connectTimeout = const Duration(seconds: 30);
    _dio.options.receiveTimeout = const Duration(seconds: 30);
    _dio.options.sendTimeout = const Duration(seconds: 30);

    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          handler.next(error);
        },
      ),
    );
  }

  static String _mimeTypeFromFile(File file) {
    final path = file.path.toLowerCase();
    if (path.endsWith('.png')) return 'image/png';
    if (path.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  static int? _findMatchingBraceEnd(String content, int start) {
    int depth = 0;
    bool inDouble = false;
    bool escape = false;
    for (int i = start; i < content.length; i++) {
      final c = content[i];
      if (escape) {
        escape = false;
        continue;
      }
      if (inDouble) {
        if (c == '\\') {
          escape = true;
        } else if (c == '"') {
          inDouble = false;
        }
        continue;
      }
      if (c == '"') {
        inDouble = true;
        continue;
      }
      if (c == '{') {
        depth++;
      } else if (c == '}') {
        depth--;
        if (depth == 0) return i + 1;
      }
    }
    return null;
  }

  static String _extractContentFromResponse(dynamic data) {
    if (data == null ||
        data['choices'] == null ||
        (data['choices'] as List).isEmpty) {
      return '';
    }
    final message = data['choices'][0]['message'];
    final rawContent = message?['content'];
    if (rawContent is String) return rawContent.trim();
    if (rawContent is List && rawContent.isNotEmpty) {
      final textPart = rawContent.firstWhere(
        (p) => p is Map && p['type'] == 'text',
        orElse: () => rawContent[0],
      );
      if (textPart is Map && textPart['text'] is String) {
        return (textPart['text'] as String).trim();
      }
      return rawContent.join('\n').toString().trim();
    }
    return '';
  }

  Future<bool> isFoodImage(File imageFile, {String language = 'en'}) async {
    try {
      if (!await _checkNetworkConnectivity()) {
        throw Exception(getLocalizedErrorMessage('no_internet', language));
      }
      if (!await imageFile.exists()) return false;

      int fileSize = await imageFile.length();
      if (fileSize > 10 * 1024 * 1024) return false;

      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final mimeType = _mimeTypeFromFile(imageFile);
      final prompt = _getFoodValidationPrompt(language);

      final requestBody = {
        "model": _model,
        "messages": [
          {
            "role": "user",
            "content": [
              {"type": "text", "text": prompt},
              {
                "type": "image_url",
                "image_url": {"url": "data:$mimeType;base64,$base64Image"},
              },
            ],
          },
        ],
        "temperature": 0.1,
        "top_p": 1,
        "max_tokens": 256,
      };

      final response = await _dio.post(
        _baseUrl,
        data: requestBody,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': 'CalorieTracker/1.0',
            'Authorization': 'Bearer $_apiKey',
            'HTTP-Referer': 'https://foodiescan.app',
            'X-OpenRouter-Title': 'FoodieScan',
          },
        ),
      );

      if (response.statusCode != 200) return _fallbackAllow(imageFile);

      String content = _extractContentFromResponse(response.data);
      if (content.isEmpty) return true;

      content = content
          .replaceAll(RegExp(r'^```(?:json)?\s*'), '')
          .replaceAll(RegExp(r'\s*```$'), '')
          .trim();

      int jsonStart = content.indexOf('{');
      int jsonEnd = content.lastIndexOf('}') + 1;
      if (jsonStart != -1 && jsonEnd > jsonStart) {
        try {
          String jsonString = content.substring(jsonStart, jsonEnd);
          Map<String, dynamic> result = json.decode(jsonString);
          if (result['is_food'] == true) return true;
          if (result['is_food'] == false) return false;
        } catch (_) {}
      }

      final lower = content.toLowerCase();
      if (lower.contains('"is_food":true') ||
          lower.contains('"is_food": true')) {
        return true;
      }
      if (lower.contains('"is_food":false') ||
          lower.contains('"is_food": false')) {
        return false;
      }

      final notFood =
          lower.contains('not a food') ||
          lower.contains('not food') ||
          lower.contains('no food') ||
          lower.contains('খাবারের ছবি নয়') ||
          lower.contains('not a food image');
      if (notFood) return false;

      if (lower.contains('is_food') && lower.contains('true')) return true;
      if (RegExp(r'\b(true|yes)\b').hasMatch(lower) &&
          (lower.contains('food') ||
              lower.contains('খাবার') ||
              lower.contains('dish') ||
              lower.contains('meal'))) {
        return true;
      }
      if (lower.contains('this is food') ||
          lower.contains('contains food') ||
          lower.contains('it is food') ||
          lower.contains('খাবারের ছবি') ||
          lower.contains('food image') ||
          lower.contains('image of food')) {
        return true;
      }

      return false;
    } catch (e) {
      try {
        return await _fallbackFoodDetection(imageFile);
      } catch (_) {
        return true;
      }
    }
  }

  Future<bool> _fallbackAllow(File imageFile) async {
    try {
      return await _fallbackFoodDetection(imageFile);
    } catch (_) {
      return true;
    }
  }

  Future<bool> _fallbackFoodDetection(File imageFile) async {
    try {
      String fileName = imageFile.path.toLowerCase();
      List<String> foodKeywords = [
        'food',
        'meal',
        'lunch',
        'dinner',
        'breakfast',
        'snack',
        'খাবার',
        'খাওয়া',
        'রান্না',
        'ভাত',
        'রুটি',
        'মাছ',
        'মাংস',
      ];

      for (String keyword in foodKeywords) {
        if (fileName.contains(keyword)) {
          return true;
        }
      }

      int fileSize = await imageFile.length();
      if (fileSize < 1024) {
        return false;
      }

      if (fileSize > 5 * 1024 * 1024) {
        return false;
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>> analyzeFoodImage(
    File imageFile, {
    String language = 'en',
  }) async {
    try {
      if (!await _checkNetworkConnectivity()) {
        throw Exception(getLocalizedErrorMessage('no_internet', language));
      }

      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final mimeType = _mimeTypeFromFile(imageFile);
      final prompt = _getLocalizedPrompt(language);

      final requestBody = {
        "model": _model,
        "messages": [
          {
            "role": "user",
            "content": [
              {"type": "text", "text": prompt},
              {
                "type": "image_url",
                "image_url": {"url": "data:$mimeType;base64,$base64Image"},
              },
            ],
          },
        ],
        "temperature": 0.4,
        "top_p": 1,
        "max_tokens": 2048,
      };

      final response = await _dio.post(
        _baseUrl,
        data: requestBody,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': 'CalorieTracker/1.0',
            'Authorization': 'Bearer $_apiKey',
            'HTTP-Referer': 'https://foodiescan.app',
            'X-OpenRouter-Title': 'FoodieScan',
          },
        ),
      );

      if (response.statusCode == 200) {
        final content = _extractContentFromResponse(response.data);
        if (content.isEmpty) {
          throw Exception(getLocalizedErrorMessage('parse_error', language));
        }
        final jsonStart = content.indexOf('{');
        final jsonEnd = content.lastIndexOf('}') + 1;
        if (jsonStart != -1 && jsonEnd > jsonStart) {
          final jsonString = content.substring(jsonStart, jsonEnd);
          final Map<String, dynamic> result =
              json.decode(jsonString) as Map<String, dynamic>;
          return result;
        }
        throw Exception(getLocalizedErrorMessage('parse_error', language));
      } else {
        throw Exception(
          getLocalizedErrorMessage('api_failed', language, {
            'status': response.statusCode.toString(),
          }),
        );
      }
    } on DioException catch (e) {
      String errorMessage = getLocalizedErrorMessage('network_error', language);

      switch (e.type) {
        case DioExceptionType.connectionTimeout:
          errorMessage = getLocalizedErrorMessage(
            'connection_timeout',
            language,
          );
          break;
        case DioExceptionType.receiveTimeout:
          errorMessage = getLocalizedErrorMessage('response_timeout', language);
          break;
        case DioExceptionType.connectionError:
          errorMessage = getLocalizedErrorMessage(
            'connection_failed',
            language,
          );
          break;
        case DioExceptionType.badResponse:
          if (e.response?.statusCode == 400) {
            errorMessage = getLocalizedErrorMessage(
              'invalid_request',
              language,
            );
          } else if (e.response?.statusCode == 401) {
            errorMessage = getLocalizedErrorMessage(
              'invalid_api_key',
              language,
            );
          } else if (e.response?.statusCode == 403) {
            errorMessage = getLocalizedErrorMessage('access_denied', language);
          } else if (e.response?.statusCode == 429) {
            errorMessage = getLocalizedErrorMessage('rate_limit', language);
          } else {
            errorMessage = getLocalizedErrorMessage('server_error', language, {
              'status': e.response?.statusCode.toString() ?? 'unknown',
            });
          }
          break;
        default:
          errorMessage = getLocalizedErrorMessage(
            'network_error_generic',
            language,
            {'message': e.message ?? 'unknown'},
          );
      }

      throw Exception(errorMessage);
    } catch (e) {
      rethrow;
    }
  }

  String getLocalizedErrorMessage(
    String errorKey,
    String language, [
    Map<String, String>? params,
  ]) {
    Map<String, Map<String, String>> errorMessages = {
      'en': {
        'no_internet':
            'No internet connection. Please check your network and try again.',
        'parse_error': 'Could not parse JSON response from AI',
        'api_failed': 'API request failed with status: {status}',
        'network_error': 'Network error occurred',
        'connection_timeout':
            'Connection timeout. Please check your internet speed and try again.',
        'response_timeout':
            'Response timeout. The server is taking too long to respond.',
        'connection_failed':
            'Connection failed. Please check your internet connection and try again.',
        'invalid_request':
            'Invalid request. Please try with a different image.',
        'invalid_api_key':
            'API key is invalid. Please check your configuration.',
        'access_denied':
            'Access denied. Please check your API key permissions.',
        'rate_limit':
            'Rate limit exceeded. Please wait a moment and try again.',
        'server_error': 'Server error ({status}). Please try again later.',
        'network_error_generic': 'Network error: {message}',
      },
      'bn': {
        'no_internet':
            'ইন্টারনেট সংযোগ নেই। অনুগ্রহ করে আপনার নেটওয়ার্ক পরীক্ষা করুন এবং আবার চেষ্টা করুন।',
        'parse_error': 'AI থেকে JSON প্রতিক্রিয়া পার্স করতে পারেনি',
        'api_failed': 'API অনুরোধ ব্যর্থ হয়েছে স্ট্যাটাস: {status}',
        'network_error': 'নেটওয়ার্ক ত্রুটি ঘটেছে',
        'connection_timeout':
            'সংযোগ টাইমআউট। অনুগ্রহ করে আপনার ইন্টারনেট গতি পরীক্ষা করুন এবং আবার চেষ্টা করুন।',
        'response_timeout':
            'প্রতিক্রিয়া টাইমআউট। সার্ভার প্রতিক্রিয়া দিতে খুব বেশি সময় নিচ্ছে।',
        'connection_failed':
            'সংযোগ ব্যর্থ হয়েছে। অনুগ্রহ করে আপনার ইন্টারনেট সংযোগ পরীক্ষা করুন এবং আবার চেষ্টা করুন।',
        'invalid_request':
            'অবৈধ অনুরোধ। অনুগ্রহ করে একটি ভিন্ন ছবি দিয়ে চেষ্টা করুন।',
        'invalid_api_key':
            'API কী অবৈধ। অনুগ্রহ করে আপনার কনফিগারেশন পরীক্ষা করুন।',
        'access_denied':
            'অ্যাক্সেস অস্বীকৃত। অনুগ্রহ করে আপনার API কী অনুমতি পরীক্ষা করুন।',
        'rate_limit':
            'হার সীমা অতিক্রম করেছে। অনুগ্রহ করে একটু অপেক্ষা করুন এবং আবার চেষ্টা করুন।',
        'server_error':
            'সার্ভার ত্রুটি ({status})। অনুগ্রহ করে পরে আবার চেষ্টা করুন।',
        'network_error_generic': 'নেটওয়ার্ক ত্রুটি: {message}',
      },
      'hi': {
        'no_internet':
            'कोई इंटरनेट कनेक्शन नहीं। कृपया अपना नेटवर्क जांचें और पुनः प्रयास करें।',
        'parse_error': 'AI से JSON प्रतिक्रिया को पार्स नहीं कर सका',
        'api_failed': 'API अनुरोध स्थिति के साथ विफल: {status}',
        'network_error': 'नेटवर्क त्रुटि हुई',
        'connection_timeout':
            'कनेक्शन टाइमआउट। कृपया अपनी इंटरनेट गति जांचें और पुनः प्रयास करें।',
        'response_timeout':
            'प्रतिक्रिया टाइमआउट। सर्वर प्रतिक्रिया देने में बहुत अधिक समय ले रहा है।',
        'connection_failed':
            'कनेक्शन विफल। कृपया अपना इंटरनेट कनेक्शन जांचें और पुनः प्रयास करें।',
        'invalid_request':
            'अमान्य अनुरोध। कृपया एक अलग छवि के साथ प्रयास करें।',
        'invalid_api_key':
            'API कुंजी अमान्य है। कृपया अपनी कॉन्फ़िगरेशन जांचें।',
        'access_denied':
            'पहुंच अस्वीकृत। कृपया अपनी API कुंजी अनुमतियां जांचें।',
        'rate_limit':
            'दर सीमा पार हो गई। कृपया एक क्षण प्रतीक्षा करें और पुनः प्रयास करें।',
        'server_error':
            'सर्वर त्रुटि ({status})। कृपया बाद में पुनः प्रयास करें।',
        'network_error_generic': 'नेटवर्क त्रुटि: {message}',
      },
      'es': {
        'no_internet':
            'Sin conexión a internet. Verifique su red e intente de nuevo.',
        'parse_error': 'No se pudo analizar la respuesta JSON de la IA',
        'api_failed': 'La solicitud de la API falló con estado: {status}',
        'network_error': 'Ocurrió un error de red',
        'connection_timeout':
            'Tiempo de espera de conexión. Verifique su velocidad de internet.',
        'response_timeout':
            'Tiempo de espera de respuesta. El servidor tarda demasiado.',
        'connection_failed':
            'Conexión fallida. Verifique su conexión a internet.',
        'invalid_request':
            'Solicitud inválida. Intente con una imagen diferente.',
        'invalid_api_key': 'La clave de la API no es válida.',
        'access_denied': 'Acceso denegado.',
        'rate_limit':
            'Límite de tasa excedido. Espere un momento e intente de nuevo.',
        'server_error': 'Error del servidor ({status}). Intente más tarde.',
        'network_error_generic': 'Error de red: {message}',
      },
      'fr': {
        'no_internet':
            'Aucune connexion internet. Vérifiez votre réseau et réessayez.',
        'parse_error': 'Impossible d\'analyser la réponse JSON de l\'IA',
        'api_failed': 'La requête API a échoué avec le statut: {status}',
        'network_error': 'Une erreur réseau s\'est produite',
        'connection_timeout': 'Délai de connexion dépassé.',
        'response_timeout': 'Délai de réponse dépassé.',
        'connection_failed': 'La connexion a échoué.',
        'invalid_request':
            'Requête invalide. Essayez avec une image différente.',
        'invalid_api_key': 'La clé API n\'est pas valide.',
        'access_denied': 'Accès refusé.',
        'rate_limit': 'Limite de taux dépassée. Réessayez dans un moment.',
        'server_error': 'Erreur du serveur ({status}). Réessayez plus tard.',
        'network_error_generic': 'Erreur réseau: {message}',
      },
      'de': {
        'no_internet':
            'Keine Internetverbindung. Bitte Netzwerk prüfen und erneut versuchen.',
        'parse_error': 'JSON-Antwort der KI konnte nicht analysiert werden',
        'api_failed': 'API-Anfrage fehlgeschlagen mit Status: {status}',
        'network_error': 'Ein Netzwerkfehler ist aufgetreten',
        'connection_timeout': 'Verbindungs-Timeout.',
        'response_timeout': 'Antwort-Timeout.',
        'connection_failed': 'Verbindung fehlgeschlagen.',
        'invalid_request': 'Ungültige Anfrage. Versuchen Sie ein anderes Bild.',
        'invalid_api_key': 'API-Schlüssel ist ungültig.',
        'access_denied': 'Zugriff verweigert.',
        'rate_limit':
            'Rate-Limit überschritten. Bitte später erneut versuchen.',
        'server_error':
            'Serverfehler ({status}). Bitte später erneut versuchen.',
        'network_error_generic': 'Netzwerkfehler: {message}',
      },
      'zh': {
        'no_internet': '没有网络连接。请检查网络后重试。',
        'parse_error': '无法解析AI的JSON响应',
        'api_failed': 'API请求失败，状态: {status}',
        'network_error': '发生网络错误',
        'connection_timeout': '连接超时。',
        'response_timeout': '响应超时。',
        'connection_failed': '连接失败。',
        'invalid_request': '无效请求。请尝试使用不同的图片。',
        'invalid_api_key': 'API密钥无效。',
        'access_denied': '访问被拒绝。',
        'rate_limit': '超过速率限制。请稍后重试。',
        'server_error': '服务器错误 ({status})。请稍后重试。',
        'network_error_generic': '网络错误: {message}',
      },
      'ar': {
        'no_internet':
            'لا يوجد اتصال بالإنترنت. يرجى التحقق من الشبكة والمحاولة مرة أخرى.',
        'parse_error': 'تعذر تحليل استجابة JSON من الذكاء الاصطناعي',
        'api_failed': 'فشل طلب API بالحالة: {status}',
        'network_error': 'حدث خطأ في الشبكة',
        'connection_timeout': 'انتهت مهلة الاتصال.',
        'response_timeout': 'انتهت مهلة الاستجابة.',
        'connection_failed': 'فشل الاتصال.',
        'invalid_request': 'طلب غير صالح. جرب صورة مختلفة.',
        'invalid_api_key': 'مفتاح API غير صالح.',
        'access_denied': 'تم رفض الوصول.',
        'rate_limit': 'تجاوز حد المعدل. يرجى المحاولة لاحقاً.',
        'server_error': 'خطأ في الخادم ({status}). يرجى المحاولة لاحقاً.',
        'network_error_generic': 'خطأ في الشبكة: {message}',
      },
      'tr': {
        'no_internet':
            'İnternet bağlantısı yok. Lütfen ağınızı kontrol edip tekrar deneyin.',
        'parse_error': 'AI JSON yanıtı ayrıştırılamadı',
        'api_failed': 'API isteği başarısız, durum: {status}',
        'network_error': 'Ağ hatası oluştu',
        'connection_timeout': 'Bağlantı zaman aşımı.',
        'response_timeout': 'Yanıt zaman aşımı.',
        'connection_failed': 'Bağlantı başarısız.',
        'invalid_request': 'Geçersiz istek. Farklı bir görsel deneyin.',
        'invalid_api_key': 'API anahtarı geçersiz.',
        'access_denied': 'Erişim reddedildi.',
        'rate_limit': 'Oran limiti aşıldı. Lütfen biraz sonra tekrar deneyin.',
        'server_error':
            'Sunucu hatası ({status}). Lütfen daha sonra tekrar deneyin.',
        'network_error_generic': 'Ağ hatası: {message}',
      },
      'ko': {
        'no_internet': '인터넷 연결이 없습니다. 네트워크를 확인한 후 다시 시도하세요.',
        'parse_error': 'AI JSON 응답을 구문 분석할 수 없습니다',
        'api_failed': 'API 요청 실패, 상태: {status}',
        'network_error': '네트워크 오류가 발생했습니다',
        'connection_timeout': '연결 시간 초과.',
        'response_timeout': '응답 시간 초과.',
        'connection_failed': '연결에 실패했습니다.',
        'invalid_request': '잘못된 요청입니다. 다른 이미지로 시도하세요.',
        'invalid_api_key': 'API 키가 유효하지 않습니다.',
        'access_denied': '액세스가 거부되었습니다.',
        'rate_limit': '요청 한도를 초과했습니다. 잠시 후 다시 시도하세요.',
        'server_error': '서버 오류 ({status}). 나중에 다시 시도하세요.',
        'network_error_generic': '네트워크 오류: {message}',
      },
      'id': {
        'no_internet':
            'Tidak ada koneksi internet. Periksa jaringan dan coba lagi.',
        'parse_error': 'Tidak dapat mengurai respons JSON dari AI',
        'api_failed': 'Permintaan API gagal dengan status: {status}',
        'network_error': 'Terjadi kesalahan jaringan',
        'connection_timeout': 'Waktu koneksi habis.',
        'response_timeout': 'Waktu respons habis.',
        'connection_failed': 'Koneksi gagal.',
        'invalid_request': 'Permintaan tidak valid. Coba dengan gambar lain.',
        'invalid_api_key': 'Kunci API tidak valid.',
        'access_denied': 'Akses ditolak.',
        'rate_limit': 'Batas rate terlampaui. Silakan coba lagi nanti.',
        'server_error': 'Kesalahan server ({status}). Silakan coba lagi nanti.',
        'network_error_generic': 'Kesalahan jaringan: {message}',
      },
      'ja': {
        'no_internet': 'インターネット接続がありません。ネットワークを確認して再試行してください。',
        'parse_error': 'AIのJSON応答を解析できませんでした',
        'api_failed': 'APIリクエストが失敗しました。ステータス: {status}',
        'network_error': 'ネットワークエラーが発生しました',
        'connection_timeout': '接続がタイムアウトしました。',
        'response_timeout': '応答がタイムアウトしました。',
        'connection_failed': '接続に失敗しました。',
        'invalid_request': '無効なリクエストです。別の画像でお試しください。',
        'invalid_api_key': 'APIキーが無効です。',
        'access_denied': 'アクセスが拒否されました。',
        'rate_limit': 'レート制限を超えました。しばらくしてから再試行してください。',
        'server_error': 'サーバーエラー ({status})。後でもう一度お試しください。',
        'network_error_generic': 'ネットワークエラー: {message}',
      },
      'ru': {
        'no_internet':
            'Нет подключения к интернету. Проверьте сеть и повторите попытку.',
        'parse_error': 'Не удалось разобрать JSON-ответ ИИ',
        'api_failed': 'Ошибка запроса API, статус: {status}',
        'network_error': 'Произошла сетевая ошибка',
        'connection_timeout': 'Истекло время подключения.',
        'response_timeout': 'Истекло время ответа.',
        'connection_failed': 'Не удалось подключиться.',
        'invalid_request':
            'Недопустимый запрос. Попробуйте другое изображение.',
        'invalid_api_key': 'Недействительный API-ключ.',
        'access_denied': 'Доступ запрещён.',
        'rate_limit': 'Превышен лимит запросов. Повторите попытку позже.',
        'server_error': 'Ошибка сервера ({status}). Повторите попытку позже.',
        'network_error_generic': 'Сетевая ошибка: {message}',
      },
      'ur': {
        'no_internet':
            'انٹرنیٹ کنکشن نہیں ہے۔ براہ کرم نیٹ ورک چیک کریں اور دوبارہ کوشش کریں۔',
        'parse_error': 'AI سے JSON جواب پارس نہیں ہو سکا',
        'api_failed': 'API درخواست ناکام، حیثیت: {status}',
        'network_error': 'نیٹ ورک خرابی ہوئی',
        'connection_timeout': 'کنکشن ٹائم آؤٹ۔',
        'response_timeout': 'جواب ٹائم آؤٹ۔',
        'connection_failed': 'کنکشن ناکام۔',
        'invalid_request': 'غلط درخواست۔ مختلف تصویر سے کوشش کریں۔',
        'invalid_api_key': 'API کلید غلط ہے۔',
        'access_denied': 'رسائی مسترد۔',
        'rate_limit': 'حد سے تجاوز۔ بعد میں دوبارہ کوشش کریں۔',
        'server_error': 'سرور خرابی ({status})۔ بعد میں دوبارہ کوشش کریں۔',
        'network_error_generic': 'نیٹ ورک خرابی: {message}',
      },
      'pt': {
        'no_internet':
            'Sem conexão com a internet. Verifique sua rede e tente novamente.',
        'parse_error': 'Não foi possível analisar a resposta JSON da IA',
        'api_failed': 'Falha na solicitação da API, status: {status}',
        'network_error': 'Ocorreu um erro de rede',
        'connection_timeout': 'Tempo de conexão esgotado.',
        'response_timeout': 'Tempo de resposta esgotado.',
        'connection_failed': 'Falha na conexão.',
        'invalid_request':
            'Solicitação inválida. Tente com uma imagem diferente.',
        'invalid_api_key': 'Chave da API inválida.',
        'access_denied': 'Acesso negado.',
        'rate_limit': 'Limite de taxa excedido. Tente novamente mais tarde.',
        'server_error':
            'Erro do servidor ({status}). Tente novamente mais tarde.',
        'network_error_generic': 'Erro de rede: {message}',
      },
      'pt-BR': {
        'no_internet':
            'Sem conexão com a internet. Verifique sua rede e tente novamente.',
        'parse_error': 'Não foi possível analisar a resposta JSON da IA',
        'api_failed': 'Falha na solicitação da API, status: {status}',
        'network_error': 'Ocorreu um erro de rede',
        'connection_timeout': 'Tempo de conexão esgotado.',
        'response_timeout': 'Tempo de resposta esgotado.',
        'connection_failed': 'Falha na conexão.',
        'invalid_request':
            'Solicitação inválida. Tente com uma imagem diferente.',
        'invalid_api_key': 'Chave da API inválida.',
        'access_denied': 'Acesso negado.',
        'rate_limit': 'Limite de taxa excedido. Tente novamente mais tarde.',
        'server_error':
            'Erro do servidor ({status}). Tente novamente mais tarde.',
        'network_error_generic': 'Erro de rede: {message}',
      },
    };

    final langMap = errorMessages[language] ?? errorMessages['en']!;
    String message = langMap[errorKey] ?? langMap['network_error']!;

    params?.forEach((key, value) {
      message = message.replaceAll('{$key}', value);
    });

    return message;
  }

  String _getFoodValidationPrompt(String language) {
    switch (language) {
      case 'bn':
        return """ছবিতে খাবার আছে কিনা যাচাই করুন। উত্তর শুধুমাত্র এই JSON ফরম্যাটে দিন:
{"is_food": true/false, "confidence": 0.95}

নিয়ম:
- ছবিতে যেকোনো খাবার থাকলে is_food: true দিন (ভাত, রুটি, মাছ, মাংস, সবজি, ফল, পানীয়, স্ন্যাকস, প্যাকেট/ক্যান/বোতলের খাবার, প্লেটে খাবার, টেবিলে খাবার, মানুষ সহ খাবারের ছবি)
- শুধুমাত্র যখন ছবিতে কোনো খাবার নেই (শুধু মানুষ, প্রাণী, গাড়ি, দৃশ্য, বস্তু) তখনই is_food: false দিন
- সন্দেহ থাকলে true দিন। শুধুমাত্র JSON লিখুন।""";
      case 'hi':
        return """इस छवि में खाना है या नहीं जांचें। केवल इस JSON में उत्तर दें:
{"is_food": true/false, "confidence": 0.95}

नियम: खाना दिखे तो is_food: true; बिल्कुल खाना न हो तो false। संदेह में true। केवल JSON।""";
      case 'es':
        return """Compruebe si esta imagen contiene comida. Responda SOLO con este JSON:
{"is_food": true/false, "confidence": 0.95}

Reglas: true si hay comida; false solo si no hay comida. En duda, true. Solo JSON.""";
      case 'fr':
        return """Vérifiez si cette image contient de la nourriture. Répondez UNIQUEMENT par ce JSON:
{"is_food": true/false, "confidence": 0.95}

Règles: true si nourriture présente; false sinon. En cas de doute, true. JSON uniquement.""";
      case 'zh':
        return """判断此图是否包含食物。仅用此JSON回复：
{"is_food": true/false, "confidence": 0.95}

规则：有食物则true；明确无食物则false。不确定用true。仅输出JSON。""";
      case 'de':
        return """Prüfen Sie, ob dieses Bild Essen enthält. Antworten Sie NUR mit diesem JSON:
{"is_food": true/false, "confidence": 0.95}

Regeln: true bei Essen; false nur ohne Essen. Bei Zweifel true. Nur JSON.""";
      case 'tr':
        return """Bu görüntüde yemek var mı kontrol edin. Sadece bu JSON ile yanıt verin:
{"is_food": true/false, "confidence": 0.95}

Kurallar: yemek varsa true; yoksa false. Emin değilseniz true. Sadece JSON.""";
      case 'ko':
        return """이 이미지에 음식이 있는지 판단하세요. 다음 JSON으로만 답하세요:
{"is_food": true/false, "confidence": 0.95}

규칙: 음식이 있으면 true; 없으면 false. 확실하지 않으면 true. JSON만 출력.""";
      case 'id':
        return """Periksa apakah gambar ini berisi makanan. Jawab HANYA dengan JSON ini:
{"is_food": true/false, "confidence": 0.95}

Aturan: true jika ada makanan; false jika tidak. Ragu-ragu pakai true. Hanya JSON.""";
      case 'ja':
        return """この画像に食べ物が含まれるか判定してください。このJSONのみで返答してください：
{"is_food": true/false, "confidence": 0.95}

ルール：食べ物があればtrue；なければfalse。不明ならtrue。JSONのみ出力。""";
      case 'ru':
        return """Определите, есть ли на изображении еда. Ответьте ТОЛЬКО этим JSON:
{"is_food": true/false, "confidence": 0.95}

Правила: true если еда есть; false если нет. При сомнении true. Только JSON.""";
      case 'ur':
        return """چیک کریں کہ اس تصویر میں کھانا ہے یا نہیں۔ صرف اس JSON میں جواب دیں:
{"is_food": true/false, "confidence": 0.95}

قواعد: کھانا ہو تو true؛ نہ ہو تو false۔ شک میں true۔ صرف JSON۔""";
      case 'pt':
      case 'pt-BR':
        return """Verifique se esta imagem contém comida. Responda APENAS com este JSON:
{"is_food": true/false, "confidence": 0.95}

Regras: true se houver comida; false se não. Em dúvida, true. Apenas JSON.""";
      case 'ar':
        return """حدد ما إذا كانت هذه الصورة تحتوي على طعام. أجب فقط بهذا JSON:
{"is_food": true/false, "confidence": 0.95}

القواعد: true إذا كان هناك طعام؛ false إذا لم يكن. عند الشك استخدم true. JSON فقط.""";
      default:
        return """Decide if this image contains any food. Reply with ONLY this JSON (no other text):
{"is_food": true/false, "confidence": 0.95}

Rules:
- Set is_food to true if the image shows ANY food: meals, dishes, drinks, snacks, fruits, vegetables, packaged food, food on plate/table, or person with food.
- Set is_food to false ONLY when there is clearly NO food (e.g. only person, animal, car, landscape, object with no food).
- When unsure, use true. Output only the JSON object.""";
    }
  }

  static const String _foodAnalysisJsonSchema = '''
{
  "is_food": true,
  "id": "string",
  "food_name": "string",
  "description": "string",
  "calories": 0,
  "protein": 0,
  "carbs": 0,
  "fat": 0,
  "fiber": 0,
  "sugar": 0,
  "healthScore": 0,
  "serving_size": "string",
  "meal_type": "breakfast/lunch/dinner/snack",
  "notes": "string"
}''';

  static String _languageNameForModel(String code) {
    switch (code) {
      case 'bn':
        return 'Bangla';
      case 'hi':
        return 'Hindi';
      case 'es':
        return 'Spanish';
      case 'fr':
        return 'French';
      case 'de':
        return 'German';
      case 'zh':
        return 'Chinese';
      case 'tr':
        return 'Turkish';
      case 'ko':
        return 'Korean';
      case 'id':
        return 'Indonesian';
      case 'ja':
        return 'Japanese';
      case 'ru':
        return 'Russian';
      case 'ur':
        return 'Urdu';
      case 'pt':
      case 'pt-BR':
        return 'Portuguese';
      case 'ar':
        return 'Arabic';
      default:
        return 'English';
    }
  }

  String _getLocalizedPrompt(String language) {
    final langName = _languageNameForModel(language);
    return '''You are a nutrition expert. Analyze the image and return exactly one JSON object.

CRITICAL FOOD CHECK RULE:
- First, determine if the image contains any food.
- If the image does NOT contain food, or food cannot be detected:
  - You MUST set "is_food" to false.
  - You MUST set "food_name" to "No food identified in the image" or "Food not detected".
  - You can leave other fields empty or 0.
- If the image DOES contain food:
  - You MUST set "is_food" to true.
  - You MUST return complete nutritional details for all fields. Do NOT leave fields incomplete or omit them.

CRITICAL PORTION & SERVING SIZE RULE (only when "is_food" is true):
- All nutritional values (calories, protein, carbs, fat, fiber, sugar, sodium) MUST be calculated specifically for a standard portion of 100g (for solid foods) or 100ml (for liquids/drinks). Do NOT calculate per 1 cup, per bowl, or per full plate serving.
- Set "serving_size" to "100g" for solid food items or "100ml" for liquids/drinks (translated into $langName if applicable).

CRITICAL LANGUAGE RULE: The user's app language is $langName (code: $language). You MUST write ALL text fields (like "food_name", "description", "serving_size", "notes") in $langName only—no English for bn/hi/es/fr/de/zh/tr/ko/id/ja/ru/ur/pt/ar.
- "description" in $langName: 1–3 sentences speaking directly to the user as advice—e.g. "This is good for you / beneficial"; "You should eat this in moderation"; "This has [sugar/salt/fat] so have less"; portion or pairing tips. Be supportive and helpful. Always provide this.

Schema:
$_foodAnalysisJsonSchema

Rules:
- healthScore: integer 1–10 based on nutrition (e.g. vegetables/lean protein 7–10, fried/sugary 3–6, very processed 1–4). Vary by food; do not always use 5.
- Other numeric values realistic per 100g or 100ml. Return ONLY one valid JSON object. No markdown, no extra text.''';
  }

  Future<MealPlan> generateMealPlan({
    required int targetCalories,
    required String dietStyle,
    required int mealsPerDay,
    List<String> restrictions = const [],
    String language = 'en',
    String? userNutritionContext,
  }) async {
    try {
      if (!await _checkNetworkConnectivity()) {
        throw Exception(getLocalizedErrorMessage('no_internet', language));
      }

      final prompt = _getMealPlanPrompt(
        language: language,
        targetCalories: targetCalories,
        dietStyle: dietStyle,
        mealsPerDay: mealsPerDay,
        restrictions: restrictions,
        userNutritionContext: userNutritionContext,
      );

      final requestBody = {
        "model": _model,
        "messages": [
          {"role": "user", "content": prompt},
        ],
        "temperature": 0.45,
        "top_p": 0.95,
        "max_tokens": 8192,
      };

      final response = await _dio.post(
        _baseUrl,
        data: requestBody,
        options: Options(
          receiveTimeout: const Duration(seconds: 90),
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': 'CalorieTracker/1.0',
            'Authorization': 'Bearer $_apiKey',
            'HTTP-Referer': 'https://foodiescan.app',
            'X-OpenRouter-Title': 'FoodieScan',
          },
        ),
      );

      if (response.statusCode == 200) {
        String content = _extractContentFromResponse(response.data);
        if (content.isEmpty) {
          throw Exception(getLocalizedErrorMessage('parse_error', language));
        }
        content = content
            .replaceAll(RegExp(r'^```(?:json)?\s*'), '')
            .replaceAll(RegExp(r'\s*```\s*$'), '')
            .replaceAll(RegExp(r'^```\s*'), '')
            .trim();
        final jsonStart = content.indexOf('{');
        if (jsonStart == -1) {
          throw Exception(getLocalizedErrorMessage('parse_error', language));
        }
        final jsonEnd = _findMatchingBraceEnd(content, jsonStart);
        if (jsonEnd == -1) {
          throw Exception(getLocalizedErrorMessage('parse_error', language));
        }
        final jsonString = content.substring(jsonStart, jsonEnd);
        final Map<String, dynamic> result =
            json.decode(jsonString) as Map<String, dynamic>;
        return MealPlan.fromMap(result);
      } else {
        throw Exception(
          getLocalizedErrorMessage('api_failed', language, {
            'status': response.statusCode.toString(),
          }),
        );
      }
    } on DioException catch (e) {
      String errorMessage = getLocalizedErrorMessage('network_error', language);

      switch (e.type) {
        case DioExceptionType.connectionTimeout:
          errorMessage = getLocalizedErrorMessage(
            'connection_timeout',
            language,
          );
          break;
        case DioExceptionType.receiveTimeout:
          errorMessage = getLocalizedErrorMessage('response_timeout', language);
          break;
        case DioExceptionType.connectionError:
          errorMessage = getLocalizedErrorMessage(
            'connection_failed',
            language,
          );
          break;
        case DioExceptionType.badResponse:
          if (e.response?.statusCode == 400) {
            errorMessage = getLocalizedErrorMessage(
              'invalid_request',
              language,
            );
          } else if (e.response?.statusCode == 401) {
            errorMessage = getLocalizedErrorMessage(
              'invalid_api_key',
              language,
            );
          } else if (e.response?.statusCode == 403) {
            errorMessage = getLocalizedErrorMessage('access_denied', language);
          } else if (e.response?.statusCode == 429) {
            errorMessage = getLocalizedErrorMessage('rate_limit', language);
          } else {
            errorMessage = getLocalizedErrorMessage('server_error', language, {
              'status': e.response?.statusCode.toString() ?? 'unknown',
            });
          }
          break;
        default:
          errorMessage = getLocalizedErrorMessage(
            'network_error_generic',
            language,
            {'message': e.message ?? 'unknown'},
          );
      }

      throw Exception(errorMessage);
    } catch (e) {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> fetchInsights(
    List<Map<String, dynamic>> foodData, {
    String language = 'en',
  }) async {
    try {
      if (!await _checkNetworkConnectivity()) {
        throw Exception(getLocalizedErrorMessage('no_internet', language));
      }

      final requestBody = {
        "model": _model,
        "messages": [
          {"role": "user", "content": _getInsightsPrompt(language, foodData)},
        ],
        "temperature": 0.3,
        "top_p": 1,
        "max_tokens": 2048,
      };

      final response = await _dio.post(
        _baseUrl,
        data: requestBody,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': 'CalorieTracker/1.0',
            'Authorization': 'Bearer $_apiKey',
            'HTTP-Referer': 'https://foodiescan.app',
            'X-OpenRouter-Title': 'FoodieScan',
          },
        ),
      );

      if (response.statusCode == 200) {
        final content = _extractContentFromResponse(response.data);
        if (content.isEmpty) {
          throw Exception(getLocalizedErrorMessage('parse_error', language));
        }
        final jsonStart = content.indexOf('[');
        final jsonEnd = content.lastIndexOf(']') + 1;
        if (jsonStart != -1 && jsonEnd > jsonStart) {
          final jsonString = content.substring(jsonStart, jsonEnd);
          final List<dynamic> result = json.decode(jsonString) as List<dynamic>;
          return result.cast<Map<String, dynamic>>();
        }
        throw Exception(getLocalizedErrorMessage('parse_error', language));
      }
      throw Exception(
        getLocalizedErrorMessage('api_failed', language, {
          'status': response.statusCode.toString(),
        }),
      );
    } on DioException catch (e) {
      String errorMessage = getLocalizedErrorMessage('network_error', language);
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
          errorMessage = getLocalizedErrorMessage(
            'connection_timeout',
            language,
          );
          break;
        case DioExceptionType.receiveTimeout:
          errorMessage = getLocalizedErrorMessage('response_timeout', language);
          break;
        case DioExceptionType.connectionError:
          errorMessage = getLocalizedErrorMessage(
            'connection_failed',
            language,
          );
          break;
        case DioExceptionType.badResponse:
          if (e.response?.statusCode == 400) {
            errorMessage = getLocalizedErrorMessage(
              'invalid_request',
              language,
            );
          } else if (e.response?.statusCode == 401) {
            errorMessage = getLocalizedErrorMessage(
              'invalid_api_key',
              language,
            );
          } else if (e.response?.statusCode == 403) {
            errorMessage = getLocalizedErrorMessage('access_denied', language);
          } else if (e.response?.statusCode == 429) {
            errorMessage = getLocalizedErrorMessage('rate_limit', language);
          } else {
            errorMessage = getLocalizedErrorMessage('server_error', language, {
              'status': e.response?.statusCode.toString() ?? 'unknown',
            });
          }
          break;
        default:
          errorMessage = getLocalizedErrorMessage(
            'network_error_generic',
            language,
            {'message': e.message ?? 'unknown'},
          );
      }
      throw Exception(errorMessage);
    } catch (e) {
      rethrow;
    }
  }

  String _getMealPlanPrompt({
    required String language,
    required int targetCalories,
    required String dietStyle,
    required int mealsPerDay,
    required List<String> restrictions,
    String? userNutritionContext,
  }) {
    final restrictionsStr = restrictions.isEmpty
        ? 'None'
        : restrictions.join(', ');
    final contextStr = userNutritionContext?.trim().isNotEmpty == true
        ? userNutritionContext!
        : 'General balanced diet';
    const dietHelp =
        'balanced=varied; high_protein=emphasis on protein; '
        'vegetarian=plant-based; low_carb=reduce carbs; keto=very low carb';
    final langName = _languageNameForModel(language);
    return '''You are a professional nutritionist. Generate a daily meal plan.

CRITICAL: The user's app is in $langName (code: $language). You MUST write ALL of the following in $langName only—no English (except proper nouns): plan_title, goal_summary, every meal "name" and "description", every item in ingredients, every step in instructions, hydration_reminders, lifestyle_tips, grocery_list.

Requirements:
- Target calories: $targetCalories kcal per day
- Diet style: $dietStyle ($dietHelp)
- Number of meals per day: $mealsPerDay
- Dietary restrictions or avoidances: $restrictionsStr
- User context: $contextStr

Respond with ONLY one valid JSON object (no markdown, no extra text). Use this exact structure:
{
  "plan_title": "string",
  "goal_summary": "string",
  "target_calories": number,
  "nutrition_overview": {
    "total_calories": number,
    "protein": number,
    "carbs": number,
    "fat": number,
    "fiber": number,
    "sugar": number
  },
  "meals": [
    {
      "name": "meal name",
      "type": "breakfast|lunch|dinner|snack",
      "description": "short description",
      "calories": number,
      "protein": number,
      "carbs": number,
      "fat": number,
      "ingredients": ["item1", "item2"],
      "instructions": ["step1", "step2"]
    }
  ],
  "hydration_reminders": ["tip1", "tip2"],
  "lifestyle_tips": ["tip1", "tip2"],
  "grocery_list": ["item1", "item2"]
}''';
  }

  String _getInsightsPrompt(
    String language,
    List<Map<String, dynamic>> foodData,
  ) {
    final langName = _languageNameForModel(language);
    return '''You are a nutrition expert. Analyze the user's recent food history and generate 2-4 clear, actionable insights.

CRITICAL: The user's app is in $langName (code: $language). You MUST write every "title" and "description" in $langName only—no English (except proper nouns).

Food data:
${jsonEncode(foodData)}

Return ONLY a JSON array. Each object must have: "title", "description", "icon", "color".
- icon: one of health_and_safety, thumb_up, warning, diversity_3, repeat, local_fire_department, info
- color: one of green, orange, red, blue, purple

Example: [{"title":"...","description":"...","icon":"health_and_safety","color":"green"}]''';
  }

  Future<bool> _checkNetworkConnectivity() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      bool isConnected = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      return isConnected;
    } on SocketException {
      return false;
    }
  }

  static const Map<String, Map<String, String>> _nonFoodDialogStrings = {
    'en': {
      'title': 'Not a food image',
      'message':
          'Please take a clear photo of food so we can analyze its nutrition.',
    },
    'bn': {
      'title': 'খাবারের ছবি নয়',
      'message':
          'খাবারের পুষ্টি বিশ্লেষণের জন্য অনুগ্রহ করে খাবারের একটি স্পষ্ট ছবি তুলুন।',
    },
    'hi': {
      'title': 'खाने की छवि नहीं',
      'message': 'पोषण विश्लेषण के लिए कृपया खाने की स्पष्ट तस्वीर लें।',
    },
    'es': {
      'title': 'No es una imagen de comida',
      'message':
          'Por favor tome una foto clara de la comida para analizar su nutrición.',
    },
    'fr': {
      'title': 'Ce n\'est pas une image de nourriture',
      'message':
          'Veuillez prendre une photo claire des aliments pour en analyser la nutrition.',
    },
    'de': {
      'title': 'Kein Lebensmittelbild',
      'message':
          'Bitte machen Sie ein klares Foto der Lebensmittel zur Nährwertanalyse.',
    },
    'zh': {'title': '不是食物图片', 'message': '请拍摄清晰的食物照片以便我们分析其营养。'},
    'ar': {
      'title': 'ليست صورة طعام',
      'message': 'يرجى التقاط صورة واضحة للطعام لتحليل قيمته الغذائية.',
    },
    'tr': {
      'title': 'Yemek görüntüsü değil',
      'message':
          'Besin değerini analiz etmemiz için lütfen yemeğin net bir fotoğrafını çekin.',
    },
    'ko': {'title': '음식 이미지가 아닙니다', 'message': '영양 분석을 위해 음식의 선명한 사진을 찍어 주세요.'},
    'id': {
      'title': 'Bukan gambar makanan',
      'message':
          'Silakan ambil foto makanan yang jelas untuk analisis nutrisi.',
    },
    'ja': {'title': '食べ物の画像ではありません', 'message': '栄養分析のため、食べ物の鮮明な写真を撮ってください。'},
    'ru': {
      'title': 'Это не изображение еды',
      'message':
          'Сделайте чёткое фото еды для анализа её питательной ценности.',
    },
    'ur': {
      'title': 'کھانے کی تصویر نہیں',
      'message': 'غذائیت کے تجزیے کے لیے کھانے کی واضح تصویر لیں۔',
    },
    'pt': {
      'title': 'Não é uma imagem de comida',
      'message':
          'Por favor, tire uma foto clara da comida para analisarmos sua nutrição.',
    },
    'pt-BR': {
      'title': 'Não é uma imagem de comida',
      'message':
          'Por favor, tire uma foto clara da comida para analisarmos sua nutrição.',
    },
  };

  static void showNonFoodImageDialog(
    BuildContext context, {
    String language = 'en',
  }) {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final isDarkMode = themeProvider.isDarkMode;
    final strings =
        _nonFoodDialogStrings[language] ?? _nonFoodDialogStrings['en']!;
    final buttonText = AppLocalizations.getString('got_it', language);

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkMode
            ? AppColors.surfaceDark
            : AppColors.surfaceLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          strings['title']!,
          style: themeProvider.getFontForCurrentLanguage(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isDarkMode
                ? AppColors.textPrimaryDark
                : AppColors.textPrimaryLight,
          ),
        ),
        content: Text(
          strings['message']!,
          style: themeProvider.getFontForCurrentLanguage(
            fontSize: 14,
            color: isDarkMode
                ? AppColors.textSecondaryDark
                : AppColors.textSecondaryLight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              buttonText,
              style: themeProvider.getFontForCurrentLanguage(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
