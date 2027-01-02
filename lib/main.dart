
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app_links/app_links.dart';
import 'package:dio/dio.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:video_player/video_player.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:just_audio_background/just_audio_background.dart';

const MethodChannel downloadStorageChannel = MethodChannel('videohub_pro/download_storage');
const String youtubeApiKey = String.fromEnvironment(
  'YOUTUBE_API_KEY',
);
final FlutterLocalNotificationsPlugin notificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> initializeNotifications() async {
  const androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const iosSettings = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );

  const settings = InitializationSettings(
    android: androidSettings,
    iOS: iosSettings,
  );

    await notificationsPlugin.initialize(
    settings,
  );
}
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.example.videohub_pro.channel.audio',
    androidNotificationChannelName: 'VideoHub Pro Music',
    androidNotificationOngoing: true,
  );
  await initializeNotifications();
  await Firebase.initializeApp();
  await GoogleSignIn.instance.initialize();

  final prefs = await SharedPreferences.getInstance();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  runApp(VideoHubProApp(prefs: prefs));
}


class DownloadItem {
  DownloadItem({
    required this.url,
    required this.name,
    required this.path,
    required this.kind,
    this.progress = 0,
    this.status = 'Queued',
    this.error,
    this.publicUri,
    this.downloadedBytes = 0,
    this.totalBytes = -1,
    this.speedBytesPerSecond = 0,
  });

  final String url;
  final String name;
  final String path;
  final String kind;
  double progress;
  String status;
  String? error;
  String? publicUri;
  int downloadedBytes;
  int totalBytes;
  double speedBytesPerSecond;
  DateTime? startedAt;

  String get partialPath => '$path.part';

  Map<String, dynamic> toJson() => {
        'url': url,
        'name': name,
        'path': path,
        'kind': kind,
        'progress': progress,
        'status': status,
        'error': error,
        'publicUri': publicUri,
        'downloadedBytes': downloadedBytes,
        'totalBytes': totalBytes,
      };

  factory DownloadItem.fromJson(Map<String, dynamic> json) => DownloadItem(
        url: json['url'] as String,
        name: json['name'] as String,
        path: json['path'] as String,
        kind: json['kind'] as String? ?? 'Video / Media',
        progress: (json['progress'] as num?)?.toDouble() ?? 0,
        status: json['status'] as String? ?? 'Queued',
        error: json['error'] as String?,
        publicUri: json['publicUri'] as String?,
        downloadedBytes: (json['downloadedBytes'] as num?)?.toInt() ?? 0,
        totalBytes: (json['totalBytes'] as num?)?.toInt() ?? -1,
      );
}

class VideoHubProApp extends StatefulWidget {
  const VideoHubProApp({super.key, required this.prefs});
  final SharedPreferences prefs;

  @override
  State<VideoHubProApp> createState() => _VideoHubProAppState();
}

class _VideoHubProAppState extends State<VideoHubProApp> {
  late bool darkMode;
  late String lightStyle;

  @override
  void initState() {
    super.initState();
    darkMode = widget.prefs.getBool('darkMode') ?? false;
    lightStyle = widget.prefs.getString('lightStyle') ?? 'Classic';
  }

  Color get seedColor => switch (lightStyle) {
        'Ocean' => const Color(0xFF087E8B),
        'Minimal' => const Color(0xFF596275),
        _ => const Color(0xFF6558E8),
      };

  Future<void> setDarkMode(bool value) async {
    setState(() => darkMode = value);
    await widget.prefs.setBool('darkMode', value);
  }

  Future<void> setLightStyle(String value) async {
    setState(() => lightStyle = value);
    await widget.prefs.setString('lightStyle', value);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'VideoHub Pro',
        debugShowCheckedModeBanner: false,
        themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: seedColor,
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: const Color(0xFFF5F6FA),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF8274FF),
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: const Color(0xFF0B0D18),
        ),
        home: VideoHubHome(
          prefs: widget.prefs,
          darkMode: darkMode,
          lightStyle: lightStyle,
          onDarkModeChanged: setDarkMode,
          onLightStyleChanged: setLightStyle,
        ),
      );
}class VideoHubHome extends StatefulWidget {
  const VideoHubHome({
    super.key,
    required this.prefs,
    required this.darkMode,
    required this.lightStyle,
    required this.onDarkModeChanged,
    required this.onLightStyleChanged,
  });

  final SharedPreferences prefs;
  final bool darkMode;
  final String lightStyle;
  final ValueChanged<bool> onDarkModeChanged;
  final ValueChanged<String> onLightStyleChanged;

  @override
  State<VideoHubHome> createState() => _VideoHubHomeState();
}

class _VideoHubHomeState extends State<VideoHubHome> {
  int selectedTab = 0;
  int searchHistoryClearVersion = 0;
  final urlController = TextEditingController();
  final nameController = TextEditingController();
  final List<DownloadItem> items = [];
  final Dio dio = Dio();
  String sourceInfo = 'Source information not checked yet.';
  String sourceCheckedUrl = '';
  bool sourceIsWebPage = false;
  bool sourceIsUnavailable = false;
  bool isCheckingSource = false;
  String sourceContentType = '';
  String sourceSuggestedExtension = '';
  final Map<DownloadItem, CancelToken> cancelTokens = {};

  int activeDownloads = 0;
  int maxConcurrentDownloads = 2;

  bool loaded = false;
  bool processingQueue = false;
  bool wifiOnly = true;
  bool networkReady = false;
bool notificationsEnabled = true;
bool autoPlayEnabled = true;
  List<ConnectivityResult> connectivityResults = [
    ConnectivityResult.none,
  ];

  StreamSubscription<List<ConnectivityResult>>?
      connectivitySubscription;

  bool get _hasWifi =>
      connectivityResults.contains(ConnectivityResult.wifi);

  @override
  void initState() {
    super.initState();

    maxConcurrentDownloads =
        widget.prefs.getInt('maxConcurrentDownloads') ?? 2;
notificationsEnabled =
    widget.prefs.getBool('notificationsEnabled') ?? true;

autoPlayEnabled =
    widget.prefs.getBool('autoPlayEnabled') ?? true;
    wifiOnly = widget.prefs.getBool('wifiOnly') ?? true;

    connectivitySubscription =
        Connectivity().onConnectivityChanged.listen(
      _handleConnectivityChanged,
    );

    _initializeConnectivity();
    _loadItems();
  }

  Future<void> _initializeConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _handleConnectivityChanged(results);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        connectivityResults = [ConnectivityResult.none];
        networkReady = true;
      });
      _processQueue();
    }
  }

  void _handleConnectivityChanged(
    List<ConnectivityResult> results,
  ) {
    connectivityResults = results;
    networkReady = true;

    if (wifiOnly && !_hasWifi) {
      for (final item in items) {
        if (item.status == 'Downloading') {
          item.status = 'Queued';
          cancelTokens[item]?.cancel('Waiting for Wi-Fi');
        }
      }
      _saveItems();
    }

    if (mounted) {
      setState(() {});
    }

    _processQueue();
  }

  @override
  void dispose() {
    connectivitySubscription?.cancel();

    for (final token in cancelTokens.values) {
      token.cancel('App screen disposed');
    }

    urlController.dispose();
    nameController.dispose();
    dio.close(force: true);

    super.dispose();
  }

  Future<void> _loadItems() async {
    final saved = widget.prefs.getStringList('downloadItems') ?? [];
    for (final entry in saved) {
      try {
        final item = DownloadItem.fromJson(
          jsonDecode(entry) as Map<String, dynamic>,
        );
        if (item.status == 'Downloading') item.status = 'Queued';
        if (item.status == 'Completed' &&
            !File(item.path).existsSync()) {
          continue;
        }
        items.add(item);
      } catch (_) {
        // Ignore damaged old preference entries.
      }
    }
    if (!mounted) return;
    setState(() => loaded = true);
    await _saveItems();
    _processQueue();
  }

  Future<void> _saveItems() async {
    await widget.prefs.setStringList(
      'downloadItems',
      items.map((item) => jsonEncode(item.toJson())).toList(),
    );
  }

  String _safeFileName(String value) {
    final cleaned = value.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return cleaned.isEmpty ? 'videohub_media' : cleaned;
  }

  String _fileNameFromUrl(String url) {
    final uri = Uri.parse(url);
    var name = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
    try {
      name = Uri.decodeComponent(name);
    } catch (_) {}
    if (name.isEmpty || !name.contains('.')) {
      name = 'media_${DateTime.now().millisecondsSinceEpoch}.mp4';
    }
    return _safeFileName(name);
  }

  String _kindFor(String name) {
    final ext = name.toLowerCase().split('.').last;
    const audio = {'mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac', 'opus'};
    return audio.contains(ext) ? 'Audio' : 'Video / Media';
  }

  Future<void> _addDownload() async {
    final rawUrl = urlController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty) {
      _message('Enter a valid direct HTTP or HTTPS media URL.');
      return;
    }

    final pending = items
        .where((item) =>
            item.status == 'Queued' || item.status == 'Downloading')
        .length;
    if (pending >= 5) {
      _message('Maximum 5 active or queued tasks are allowed.');
      return;
    }

    var fileName = _fileNameFromUrl(rawUrl);
    final pathHasMediaExtension = RegExp(r'\\.(mp3|m4a|aac|wav|ogg|flac|opus|mp4|webm|mov)
    if (customName.isNotEmpty) {
      final extension =
          fileName.contains('.') ? '.${fileName.split('.').last}' : '';
      fileName = _safeFileName(customName);
      if (!fileName.contains('.') && extension.isNotEmpty) {
        fileName += extension;
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final uniqueName =
        '${DateTime.now().millisecondsSinceEpoch}_$fileName';
    final item = DownloadItem(
      url: rawUrl,
      name: fileName,
      path: '${dir.path}/$uniqueName',
      kind: _kindFor(fileName),
    );

    if (!mounted) return;
    setState(() {
      items.insert(0, item);
      selectedTab = 3;
      urlController.clear();
      nameController.clear();
    });
    await _saveItems();
    _processQueue();
  }
void _setMaxConcurrentDownloads(int value) {
  setState(() {
    maxConcurrentDownloads = value;
  });
  widget.prefs.setInt('maxConcurrentDownloads', value);
  _processQueue();
}
  Future<void> _setWifiOnly(bool value) async {
  setState(() {
    wifiOnly = value;
  });

  await widget.prefs.setBool('wifiOnly', value);

  if (value && !_hasWifi) {
    for (final item in items) {
      if (item.status == 'Downloading') {
        item.status = 'Queued';
        cancelTokens[item]?.cancel('Waiting for Wi-Fi');
      }
    }

    await _saveItems();
  }

  _processQueue();
  }
 
  Future<void> _setNotificationsEnabled(bool value) async {
    bool permissionGranted = true;

    if (value) {
      final android = notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      permissionGranted =
          await android?.requestNotificationsPermission() ?? true;
    }

    if (!mounted) return;

    setState(() {
      notificationsEnabled = value && permissionGranted;
    });

    await widget.prefs.setBool(
      'notificationsEnabled',
      notificationsEnabled,
    );

    if (value && !permissionGranted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification permission was not granted.'),
        ),
      );
    }
  }


Future<void> _setAutoPlayEnabled(bool value) async {
  setState(() {
    autoPlayEnabled = value;
  });
  await widget.prefs.setBool('autoPlayEnabled', value);
}
  Future<void> _moveQueuedDownload(DownloadItem item, int direction) async {
    if (item.status != 'Queued') return;
    final queuedIndexes = <int>[];
    for (var i = 0; i < items.length; i++) {
      if (items[i].status == 'Queued') queuedIndexes.add(i);
    }
    final currentIndex = queuedIndexes.indexOf(items.indexOf(item));
    final targetIndex = currentIndex + direction;
    if (currentIndex < 0 || targetIndex < 0 || targetIndex >= queuedIndexes.length) return;
    final from = queuedIndexes[currentIndex];
    final to = queuedIndexes[targetIndex];
    setState(() {
      final moved = items.removeAt(from);
      items.insert(to, moved);
    });
    await _saveItems();
    _processQueue();
  }

  void _processQueue() {
  if (processingQueue || !loaded || !networkReady) return;

  if (wifiOnly && !_hasWifi) return;

  processingQueue = true;

  while (activeDownloads < maxConcurrentDownloads) {
    if (wifiOnly && !_hasWifi) break;

    final index = items.indexWhere(
      (item) => item.status == 'Queued',
    );

    if (index == -1) break;

    final item = items[index];

    activeDownloads++;
    item.status = 'Downloading';
    _saveItems();

    _download(item).whenComplete(() {
      activeDownloads--;
      cancelTokens.remove(item);
      processingQueue = false;

      if (mounted) {
        setState(() {});
        _processQueue();
      }
    });
  }

  processingQueue = false;

  if (mounted) setState(() {});
  }
  Future<void> _download(DownloadItem item) async {
    final token = CancelToken();
    final stopwatch = Stopwatch()..start();
    var lastSampleTime = stopwatch.elapsedMilliseconds;
    var lastSampleBytes = 0;
    item.startedAt = DateTime.now();
    item.speedBytesPerSecond = 0;
    cancelTokens[item] = token;
    try {
      final partial = File(item.partialPath);
      var offset = await partial.exists() ? await partial.length() : 0;

      final response = await dio.get<ResponseBody>(
        item.url,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 10),
          headers: {
            'Accept': '*/*',
            if (offset > 0) 'Range': 'bytes=$offset-',
          },
        ),
      );

      final responseContentType =
          (response.headers.value(Headers.contentTypeHeader) ?? '').toLowerCase();
      final responseIsWebPage = responseContentType.contains('text/html') ||
          responseContentType.contains('application/xhtml+xml');
      if (responseIsWebPage) {
        await response.data?.stream.drain<void>();
        throw Exception(
          'The server returned a web page instead of a media file. Download cancelled.',
        );
      }

      final supportsResume = response.statusCode == 206;
      if (offset > 0 && !supportsResume) {
        offset = 0;
        if (await partial.exists()) await partial.delete();
      }

      final contentLength = int.tryParse(
            response.headers.value(Headers.contentLengthHeader) ?? '',
          ) ??
          -1;
      var total = contentLength > 0 ? contentLength + offset : -1;
      item.totalBytes = total;
      item.downloadedBytes = offset;
      final contentRange =
          response.headers.value('content-range') ?? '';
      final rangeMatch = RegExp(r'/(\d+)$').firstMatch(contentRange);
      if (rangeMatch != null) {
        total = int.tryParse(rangeMatch.group(1)!) ?? total;
      }
      item.totalBytes = total;

      final sink = partial.openSync(
        mode: offset > 0 ? FileMode.append : FileMode.write,
      );
      var received = offset;
      try {
        final stream = response.data?.stream;
        if (stream == null) {
          throw Exception('The server returned no file data.');
        }
        await for (final chunk in stream) {
          if (token.isCancelled) break;
          sink.writeFromSync(chunk);
          received += chunk.length;
          item.downloadedBytes = received;
          final nowMs = stopwatch.elapsedMilliseconds;
          final sampleMs = nowMs - lastSampleTime;
          if (sampleMs >= 400) {
            item.speedBytesPerSecond =
                (received - lastSampleBytes) * 1000 / sampleMs;
            lastSampleTime = nowMs;
            lastSampleBytes = received;
          }
          if (total > 0) {
            item.progress = (received / total).clamp(0.0, 1.0);
          }
          if (mounted) setState(() {});
        }
      } finally {
        sink.closeSync();
      }

      if (item.status == 'Paused' || token.isCancelled) {
        await _saveItems();
        return;
      }

      if (total > 0 && received < total) {
        throw Exception('Download ended before the full file was received.');
      }

      final destination = File(item.path);
      if (await destination.exists()) await destination.delete();
      await partial.rename(item.path);
      item.progress = 1;
      item.downloadedBytes = received;
      if (total > 0) item.totalBytes = total;
      item.speedBytesPerSecond = 0;
      item.status = 'Completed';
      item.error = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        final customTreeUri = prefs.getString('customDownloadTreeUri');
        if (customTreeUri != null && customTreeUri.isNotEmpty) {
          item.publicUri = await downloadStorageChannel.invokeMethod<String>(
            'copyToChosenFolder',
            {
              'treeUri': customTreeUri,
              'sourcePath': item.path,
              'fileName': item.name,
              'mimeType': item.kind == 'Audio' ? 'audio/*' : 'video/*',
            },
          );
        } else {
          item.publicUri = await downloadStorageChannel.invokeMethod<String>(
            'copyToPublicDownloads',
            {
              'sourcePath': item.path,
              'fileName': item.name,
              'folder': item.kind == 'Audio' ? 'Music' : 'Videos',
            },
          );
        }
      } on PlatformException catch (e) {
        item.error = 'Saved in app storage; selected folder copy unavailable: ${e.message ?? 'Unknown error'}';
      }
    } on DioException catch (e) {
      if (item.status != 'Paused' && item.status != 'Cancelled' && !CancelToken.isCancel(e)) {
        item.status = 'Failed';
        item.error = e.message ?? 'Download failed';
      }
    } catch (e) {
      if (item.status != 'Paused') {
        item.status = 'Failed';
        item.error = e.toString();
      }
    }
    
    if (notificationsEnabled &&
        (item.status == 'Completed' || item.status == 'Failed')) {
      try {
        await notificationsPlugin.show(
          DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
          item.status == 'Completed'
              ? 'Download complete'
              : 'Download failed',
          item.status == 'Completed'
              ? '${item.name} is ready.'
              : '${item.name}: ${item.error ?? 'Download failed'}',
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'download_updates',
              'Download updates',
              channelDescription:
                  'Download completion and failure alerts',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
          ),
        );
      } catch (_) {}
    }

    stopwatch.stop();
    item.speedBytesPerSecond = 0;
    await _saveItems();
    if (mounted) setState(() {});

  
  }

  Future<void> _pauseItem(DownloadItem item) async {
    if (item.status != 'Downloading') return;
    setState(() => item.status = 'Paused');
    cancelTokens[item]?.cancel('Paused by user');
    await _saveItems();
  }

  Future<void> _resumeItem(DownloadItem item) async {
    if (item.status != 'Paused' && item.status != 'Failed' && item.status != 'Cancelled') return;
    final pending = items
        .where((entry) =>
            entry.status == 'Queued' || entry.status == 'Downloading')
        .length;
    if (pending >= 5) {
      _message('The queue already has 5 active or queued tasks.');
      return;
    }
    setState(() {
      item.status = 'Queued';
      item.error = null;
    });
    await _saveItems();
    _processQueue();
  }

  Future<void> _pauseAllDownloads() async {
    final activeItems = items.where((item) =>
        item.status == 'Downloading' || item.status == 'Queued').toList();
    if (activeItems.isEmpty) return;
    setState(() {
      for (final item in activeItems) {
        item.status = 'Paused';
        cancelTokens[item]?.cancel('Paused all by user');
      }
    });
    await _saveItems();
    if (mounted) _message('All active and queued downloads paused.');
  }

  Future<void> _resumeAllDownloads() async {
    final pending = items.where((item) =>
        item.status == 'Queued' || item.status == 'Downloading').length;
    final availableSlots = 5 - pending;
    if (availableSlots <= 0) {
      _message('The queue already has 5 active or queued tasks.');
      return;
    }
    final pausedItems = items.where((item) => item.status == 'Paused').take(availableSlots).toList();
    if (pausedItems.isEmpty) return;
    setState(() {
      for (final item in pausedItems) {
        item.status = 'Queued';
        item.error = null;
      }
    });
    await _saveItems();
    _processQueue();
    if (mounted) _message('Resumed ' + pausedItems.length.toString() + ' download(s).');
  }

  Future<void> _cancelItem(DownloadItem item) async {
    if (item.status != 'Queued' && item.status != 'Downloading') return;
    setState(() {
      item.status = 'Cancelled';
      item.error = null;
    });
    cancelTokens[item]?.cancel('Cancelled by user');
    await _saveItems();
    if (mounted) _message('Download cancelled. You can retry it from the menu.');
  }

  Future<void> _deleteItem(DownloadItem item) async {
    if (item.status == 'Downloading') {
      _message('Pause this download before deleting it.');
      return;
    }
    if (item.publicUri != null) {
      try {
        await downloadStorageChannel.invokeMethod<bool>(
          'deletePublicDownload', {'uri': item.publicUri},
        );
      } on PlatformException catch (_) {}
    }
    for (final path in [item.path, item.partialPath]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    setState(() => items.remove(item));
    await _saveItems();
  }

  Future<void> _openDownload(DownloadItem item) async {
    if (item.status != 'Completed') return;
    if (item.kind == 'Audio') {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [File(item.path)],
          titles: [item.name],
        ),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: File(item.path), title: item.name),
      ));
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  Future<void> _inspectMediaSource() async {
    final rawUrl = urlController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme) || uri.host.isEmpty) {
      _message('Enter a valid direct media URL first.');
      return;
    }
    if (isCheckingSource) return;
    if (mounted) {
      setState(() {
        isCheckingSource = true;
        sourceInfo = 'Checking source information...';
      });
    }
    try {
      final response = await dio.head<dynamic>(
        rawUrl,
        options: Options(
          followRedirects: true,
          receiveTimeout: const Duration(seconds: 8),
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final statusCode = response.statusCode ?? 0;
      final isUnavailable = statusCode < 200 || statusCode >= 400;
      final contentType = response.headers.value(Headers.contentTypeHeader) ?? 'Unavailable';
      final isWebPage = contentType.toLowerCase().contains('text/html') ||
          contentType.toLowerCase().contains('application/xhtml+xml');
      final normalizedType = contentType.toLowerCase().split(';').first.trim();
      final suggestedExtension = switch (normalizedType) {
        'audio/mpeg' => 'mp3',
        'audio/mp4' => 'm4a',
        'audio/aac' || 'audio/aacp' => 'aac',
        'audio/wav' || 'audio/x-wav' => 'wav',
        'audio/ogg' => 'ogg',
        'audio/flac' || 'audio/x-flac' => 'flac',
        'audio/opus' => 'opus',
        'video/mp4' => 'mp4',
        'video/webm' => 'webm',
        'video/quicktime' => 'mov',
        _ => '',
      };
      final rawLength = response.headers.value(Headers.contentLengthHeader);
      final length = int.tryParse(rawLength ?? '');
      final acceptsRanges = (response.headers.value('accept-ranges') ?? '').toLowerCase() == 'bytes';
      String sizeLabel = 'Unavailable';
      if (length != null && length >= 0) {
        final mb = length / (1024 * 1024);
        sizeLabel = mb >= 1 ? '${mb.toStringAsFixed(2)} MB' : '${(length / 1024).toStringAsFixed(1)} KB';
      }
      final result = isUnavailable
          ? 'Source check failed (HTTP $statusCode). Check the URL or access permission before queueing.'
          : isWebPage
              ? 'This link appears to be a web page, not a direct media file. Use an authorized direct media URL.'
              : 'Estimated file size: $sizeLabel\nMedia type: $contentType\nDetected type: ${normalizedType.startsWith('audio/') ? 'Audio' : normalizedType.startsWith('video/') ? 'Video' : 'Media (unconfirmed)'}\nResume support: ${acceptsRanges ? 'Reported by source' : 'Not reported'}\nQuality: Original source quality (no selectable variants reported).';
      if (mounted && urlController.text.trim() == rawUrl) {
        setState(() {
          sourceInfo = result;
          sourceCheckedUrl = rawUrl;
          sourceIsWebPage = isWebPage;
          sourceIsUnavailable = isUnavailable;
          sourceContentType = normalizedType;
          sourceSuggestedExtension = suggestedExtension;
        });
      }
    } catch (_) {
      if (mounted && urlController.text.trim() == rawUrl) {
        setState(() {
          sourceInfo = 'Source information unavailable. The server may not support HEAD requests. File size and quality options cannot be confirmed before download.';
          sourceCheckedUrl = rawUrl;
          sourceIsWebPage = false;
          sourceIsUnavailable = false;
          sourceContentType = '';
          sourceSuggestedExtension = '';
        });
      }
    } finally {
      if (mounted) setState(() => isCheckingSource = false);
    }
  }

  Future<void> _showAddDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add authorized media download'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlController,
                keyboardType: TextInputType.url,
                onChanged: (_) {
                  setState(() {
                    sourceInfo = 'Source information not checked yet.';
                    sourceCheckedUrl = '';
                    sourceIsWebPage = false;
                    sourceIsUnavailable = false;
                    sourceContentType = '';
                    sourceSuggestedExtension = '';
                  });
                },
                decoration: const InputDecoration(
                  labelText: 'Direct media URL',
                  hintText: 'https://example.com/video.mp4',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'File name (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: isCheckingSource ? null : _inspectMediaSource,
                  icon: isCheckingSource
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.info_outline),
                  label: Text(isCheckingSource ? 'Checking source...' : 'Check source information'),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(sourceInfo, style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Use a direct media file link that you own or are allowed to save. '
                'Protected streaming pages and restricted platform links are not supported. This direct-link downloader uses the source original quality; quality choices and estimated size are unavailable unless the source provides selectable variants or size metadata.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: isCheckingSource || sourceIsWebPage || sourceIsUnavailable ||
                    sourceCheckedUrl != urlController.text.trim()
                ? null
                : () {
                    Navigator.pop(dialogContext);
                    _addDownload();
                  },
            child: const Text('Add to queue'),
          ),
        ],
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    try {
      final GoogleSignInAccount googleUser =
          await GoogleSignIn.instance.authenticate();

      final GoogleSignInAuthentication googleAuth =
          googleUser.authentication;

      final idToken = googleAuth.idToken;

      if (idToken == null) {
        throw Exception('Google ID token is missing.');
      }

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );

      await FirebaseAuth.instance.signInWithCredential(
        credential,
      );

      if (!mounted) return;

      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Signed in as ${FirebaseAuth.instance.currentUser?.email ?? 'Google account'}',
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Firebase sign-in failed.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Google sign-in failed. Please try again.'),
        ),
      );
    }
  }
Future<void> _clearSearchHistory() async {
  await widget.prefs.remove('searchHistory');

  if (!mounted) return;

  setState(() {
    searchHistoryClearVersion++;
  });

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Search history cleared.'),
    ),
  );
}
  @override
  Widget build(BuildContext context) {
    final completed =
        items.where((item) => item.status == 'Completed').toList();
    final pages = [
        HomeTab(
    autoPlayEnabled: autoPlayEnabled,
          searchHistoryClearVersion: searchHistoryClearVersion,
    onExplore: () => setState(() => selectedTab = 1),
    onDownloads: () => setState(() => selectedTab = 3),
    onLibrary: () => setState(() => selectedTab = 3),
  ),
  ExploreTab(onAdd: () => setState(() => selectedTab = 3)),
  const EmptyTab(
    icon: Icons.sports_esports_outlined,
    title: 'Games',
    message: 'The Game Hub is coming soon.',
  ),
  DownloadsTab(
    items: items,
    onOpen: _openDownload,
    onPause: _pauseItem,
    onResume: _resumeItem,
    onCancel: _cancelItem,
    onPauseAll: _pauseAllDownloads,
    onResumeAll: _resumeAllDownloads,
    onDelete: _deleteItem,
    onMoveQueued: _moveQueuedDownload,
    onAdd: _showAddDialog,
  ),
  SettingsTab(
    darkMode: widget.darkMode,
    lightStyle: widget.lightStyle,
    onDarkModeChanged: widget.onDarkModeChanged,
    onLightStyleChanged: widget.onLightStyleChanged,
    maxConcurrentDownloads: maxConcurrentDownloads,
onMaxConcurrentDownloadsChanged: _setMaxConcurrentDownloads,
wifiOnly: wifiOnly,
onWifiOnlyChanged: _setWifiOnly,
    notificationsEnabled: notificationsEnabled,
onNotificationsChanged: _setNotificationsEnabled,
autoPlayEnabled: autoPlayEnabled,
onAutoPlayChanged: _setAutoPlayEnabled,
onGoogleSignIn: _signInWithGoogle,
    onClearSearchHistory: _clearSearchHistory,
    downloads: items,
    onDeleteDownload: _deleteItem,
  ),
];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'VideoHub Pro',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => selectedTab = 1),
            icon: const Icon(Icons.search),
            tooltip: 'Explore',
          ),
        ],
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(index: selectedTab, children: pages),
      floatingActionButton: selectedTab == 3
          ? FloatingActionButton.extended(
              onPressed: _showAddDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add download'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (value) =>
            setState(() => selectedTab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports),
            label: 'Game',
          ),
          NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download),
            label: 'Media',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
class PlatformWebViewScreen extends StatefulWidget {
  const PlatformWebViewScreen({
    super.key,
    required this.url,
    required this.title,
  });

  final String url;
  final String title;

  @override
  State<PlatformWebViewScreen> createState() =>
      _PlatformWebViewScreenState();
}

class _PlatformWebViewScreenState
    extends State<PlatformWebViewScreen> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
      ),
      body: WebViewWidget(controller: controller),
    );
  }
}
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.autoPlayEnabled,
    required this.searchHistoryClearVersion,
    required this.onExplore,
    required this.onDownloads,
    required this.onLibrary,
  });

  final bool autoPlayEnabled;
  final int searchHistoryClearVersion;
  final VoidCallback onExplore;
  final VoidCallback onDownloads;
  final VoidCallback onLibrary;

  @override
  State<HomeTab> createState() => _HomeTabState();
}


class _HomeTabState extends State<HomeTab> {
  final TextEditingController searchController =
      TextEditingController();
final ScrollController homeScrollController =
    ScrollController();


  
  final Dio youtubeDio = Dio();
    final stt.SpeechToText speech = stt.SpeechToText();
  bool isListening = false;
void handleHomeScroll() {
  if (!homeScrollController.hasClients) return;

  if (homeScrollController.position.pixels >=
          homeScrollController.position.maxScrollExtent - 300 &&
      !isLoadingMore &&
      nextPageToken != null &&
      nextPageToken!.isNotEmpty) {
    searchYouTube(searchText, loadMore: true);
  }
}
  Future<void> startVoiceSearch() async {
  final available = await speech.initialize(
    onStatus: (status) {
      if (status == 'notListening' && mounted) {
        setState(() {
          isListening = false;
        });
      }
    },
  );

  if (!available) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Voice search is not available.'),
      ),
    );
    return;
  }

  setState(() {
    isListening = true;
  });

  await speech.listen(
    onResult: (result) {
      setState(() {
        searchController.text = result.recognizedWords;
        searchText = result.recognizedWords;
      });
    },
  );
  }
  Future<void> stopVoiceSearch() async {
        await speech.stop();

    if (mounted) {
      setState(() {
        isListening = false;
      });
    }
  }
  String searchText = '';
  List<String> searchHistory = [];
Timer? suggestionTimer;
List<String> searchSuggestions = [];
bool isLoadingSuggestions = false;

bool showSearchPage = false;
bool showVoiceSearchPage = false;
bool isSearching = false;
String? searchError;
  List<Map<String, String>> searchResults = [];
String? nextPageToken;
bool isLoadingMore = false;
  final List<String> hotSearches = [
  'movie',
  'song',
  'sad song',
  'drama',
  'meri zindagi hai tu',
  'naat',
];
final List<Map<String, dynamic>> shortcuts = [
  {
    'name': 'YouTube',
    'icon': Icons.play_circle_fill,
    'url': 'https://www.youtube.com',
  },
  {
    'name': 'Facebook',
    'icon': Icons.facebook,
    'url': 'https://www.facebook.com',
  },
  {
    'name': 'WhatsApp',
    'icon': Icons.chat,
    'url': 'https://www.whatsapp.com',
  },
  {
    'name': 'Instagram',
    'icon': Icons.camera_alt,
    'url': 'https://www.instagram.com',
  },
  {
    'name': 'Google',
    'icon': Icons.language,
    'url': 'https://www.google.com',
  },
  {
    'name': 'Dailymotion',
    'icon': Icons.ondemand_video,
    'url': 'https://www.dailymotion.com',
  },
  {
    'name': 'More Sites',
    'icon': Icons.apps,
    'url': 'https://www.google.com',
  },
];

  
  @override
  void initState() {
    super.initState();
    homeScrollController.addListener(handleHomeScroll);
    _loadSearchHistory();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      searchYouTube('trending');
    });
  }

  Future<void> _loadSearchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final savedHistory =
        prefs.getStringList('searchHistory') ?? [];

    if (!mounted) return;

    setState(() {
      searchHistory = savedHistory;
    });
  }
  void dispose() {
    homeScrollController.dispose();
    searchController.dispose();
    youtubeDio.close();
    super.dispose();
  }
  String formatVideoDuration(String value) {
    final match = RegExp(
      r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
    ).firstMatch(value);

    if (match == null) return '';

    final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
    final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
    final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String formatPublishedDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return '';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
  Future<void> submitSearchOrUrl(String value) async {
    final text = value.trim();

    if (text.isEmpty) return;

    final uri = Uri.tryParse(
      text.contains('://') ? text : 'https://$text',
    );

    if (uri != null &&
        uri.hasAuthority &&
        uri.host.contains('.')) {
      await openPlatform(uri.toString());
    } else {
      await searchYouTube(text);
    }
  }
void updateSearchSuggestions(String value) {
  suggestionTimer?.cancel();

  final query = value.trim();

  if (query.isEmpty) {
    setState(() {
      searchSuggestions = [];
      isLoadingSuggestions = false;
    });
    return;
  }

  suggestionTimer = Timer(
    const Duration(milliseconds: 350),
    () async {
      if (!mounted) return;

      setState(() => isLoadingSuggestions = true);

      try {
        final response = await youtubeDio.get(
          'https://suggestqueries.google.com/complete/search',
          queryParameters: {
            'client': 'firefox',
            'ds': 'yt',
            'q': query,
          },
        );

        final data = response.data;
        final suggestions = data is List && data.length > 1
            ? (data[1] as List)
                .map((item) => item.toString())
                .take(8)
                .toList()
            : <String>[];

        if (!mounted || searchController.text.trim() != query) {
          return;
        }

        setState(() {
          searchSuggestions = suggestions;
          isLoadingSuggestions = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          searchSuggestions = [];
          isLoadingSuggestions = false;
        });
      }
    },
  );
}
  Future<void> searchYouTube(String value, {bool loadMore = false}) async {
    final query = value.trim();

    if (query.isEmpty) return;

    if (youtubeApiKey.isEmpty) {
      setState(() {
        searchError = 'YouTube API key is missing.';
      });
      return;
    }

        if (!loadMore) {
      searchHistory.remove(query);
      searchHistory.insert(0, query);

      if (searchHistory.length > 20) {
        searchHistory.removeLast();
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('searchHistory', searchHistory);
        }
    setState(() {
  searchError = null;

  if (loadMore) {
    isLoadingMore = true;
  } else {
    searchText = query;
    isSearching = true;
    nextPageToken = null;
    searchResults = [];
  }
});

    try {
      final response = await youtubeDio.get(
        'https://www.googleapis.com/youtube/v3/search',
        queryParameters: {
         'part': 'snippet',
'type': 'video',
'videoEmbeddable': 'true',

'maxResults': 20,
'order': query.toLowerCase() == 'trending'
    ? 'viewCount'
    : 'relevance',
'q': query,
'key': youtubeApiKey,
'pageToken': nextPageToken,
        },
      );

      final data =
          Map<String, dynamic>.from(response.data as Map);
nextPageToken = data['nextPageToken']?.toString();
      final items = data['items'] as List<dynamic>? ?? [];

      final results = <Map<String, String>>[];

      for (final raw in items) {
        final item = Map<String, dynamic>.from(raw as Map);

        final id =
            Map<String, dynamic>.from(item['id'] as Map);

        final snippet =
            Map<String, dynamic>.from(item['snippet'] as Map);

        final videoId = id['videoId']?.toString() ?? '';

        if (videoId.isEmpty) continue;

        final thumbnails =
            Map<String, dynamic>.from(
          snippet['thumbnails'] as Map? ?? {},
        );

        final thumbnail =
            thumbnails['high'] ??
            thumbnails['medium'] ??
            thumbnails['default'];

        results.add({
          'id': videoId,
          'title': snippet['title']?.toString() ?? '',
          'channel': snippet['channelTitle']?.toString() ?? '',
          'publishedAt': snippet['publishedAt']?.toString() ?? '',
          'thumbnail': thumbnail is Map
              ? thumbnail['url']?.toString() ?? ''
              : '',
        });
      }

      final videoIds = results.map((video) => video['id']!).join(',');
      if (videoIds.isNotEmpty) {
        final detailsResponse = await youtubeDio.get(
          'https://www.googleapis.com/youtube/v3/videos',
          queryParameters: {
            'part': 'contentDetails',
            'id': videoIds,
            'key': youtubeApiKey,
          },
        );

        final detailsData =
            Map<String, dynamic>.from(detailsResponse.data as Map);

        final detailItems =
            detailsData['items'] as List<dynamic>? ?? [];

        for (final raw in detailItems) {
          final detail = Map<String, dynamic>.from(raw as Map);
          final videoId = detail['id']?.toString() ?? '';
          final contentDetails =
              Map<String, dynamic>.from(
            detail['contentDetails'] as Map? ?? {},
          );

          final resultIndex =
              results.indexWhere((video) => video['id'] == videoId);

          if (resultIndex != -1) {
            results[resultIndex]['duration'] =
                contentDetails['duration']?.toString() ?? '';
          }
        }
      }

      if (!mounted) return;

      setState(() {
  if (loadMore) {
    final existingIds =
        searchResults.map((video) => video['id']).toSet();

    for (final video in results) {
      if (existingIds.add(video['id'])) {
        searchResults.add(video);
      }
    }
    isLoadingMore = false;
  } else {
    searchResults = results;
    isSearching = false;
  }

  if (searchResults.isEmpty) {
    searchError = 'No videos found.';
  }
});
    } catch (e) {
      if (!mounted) return;

      setState(() {
  if (loadMore) {
    isLoadingMore = false;
  } else {
    isSearching = false;
  }

  searchError = 'Search failed. Check internet or API settings.';
});
    }
  }

  Future<void> openPlatform(String url) async {
  final site = shortcuts.firstWhere(
    (item) => item['url'] == url,
    orElse: () => {'name': 'Website'},
  );

  if (!mounted) return;

  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PlatformWebViewScreen(
        url: url,
        title: site['name'] as String,
      ),
    ),
  );
  }

  Future<void> openVideo(String id) async {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => YouTubePlayerScreen(
        videoId: id,
        autoPlay: widget.autoPlayEnabled,
      ),
    ),
  );
  }
  Widget buildPlatformExploration() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Text(
          'Explore Platforms',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shortcuts.length,
            separatorBuilder: (_, __) =>
                const SizedBox(width: 18),
            itemBuilder: (context, index) {
              final site = shortcuts[index];
              return InkWell(
                onTap: () => openPlatform(site['url'] as String),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        child: Icon(site['icon'] as IconData, size: 29),
                      ),
                      const SizedBox(height: 8),
                      Text(site['name'] as String),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
  Widget _buildSearchPage() {
  return Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() => showSearchPage = false);
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    autofocus: true,
                  onChanged: (value) {
  setState(() => searchText = value);
  updateSearchSuggestions(value);
},
                    onSubmitted: (value) async {
                      await searchYouTube(value);
                      if (mounted) {
                        setState(() => showSearchPage = false);
                      }
                    },
                    decoration: InputDecoration(
  hintText: 'Search videos...',
  prefixIcon: const Icon(Icons.search),
  suffixIcon: IconButton(
    icon: Icon(
      isListening ? Icons.mic : Icons.mic_none,
      color: isListening ? Colors.red : null,
    ),
    onPressed: isListening
        ? stopVoiceSearch
        : startVoiceSearch,
  ),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
  ),
),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () async {
                    await searchYouTube(searchController.text);
                    if (mounted) {
                      setState(() => showSearchPage = false);
                    }
                  },
                ),
              ],
            ),
          ),
          if (searchText.trim().isNotEmpty) ...[
  if (isLoadingSuggestions)
    const Padding(
      padding: EdgeInsets.all(16),
      child: CircularProgressIndicator(),
    ),
  ...searchSuggestions.map(
    (item) => ListTile(
      leading: const Icon(Icons.search),
      title: Text(item),
      onTap: () async {
        searchController.text = item;
        searchText = item;
        await searchYouTube(item);
        if (mounted) {
          setState(() => showSearchPage = false);
        }
      },
    ),
  ),
] else ...[
  const Padding(
    padding: EdgeInsets.all(16),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Hot Searches',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  ),
  Wrap(
    spacing: 10,
    runSpacing: 10,
    children: hotSearches.map(
      (item) => ActionChip(
        label: Text(item),
        onPressed: () async {
          searchController.text = item;
          await searchYouTube(item);
          if (mounted) {
            setState(() => showSearchPage = false);
          }
        },
      ),
    ).toList(),
  ),
],
          
        ],
      ),
    ),
  );
  }
  @override
  Widget build(BuildContext context) {
    
if (showSearchPage) {
  return _buildSearchPage();
}
    return RefreshIndicator(
  onRefresh: () async {
    final query = searchText.trim().isEmpty
        ? 'trending'
        : searchText.trim();

    await searchYouTube(query);
  },
  child: ListView(
      controller: homeScrollController,
padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
TextField(
  controller: searchController,
  readOnly: true,
  onTap: () {
    setState(() => showSearchPage = true);
  },
  decoration: InputDecoration(
    hintText: 'Search videos or enter URL...',
    prefixIcon: const Icon(Icons.search),
    filled: true,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
  ),
),

        const SizedBox(height: 18),

        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF1565C0),
                  Color(0xFF4527A0),
                ],
              ),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DISCOVER MORE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Your world of videos',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Explore videos and platforms in one place.',
                        style: TextStyle(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.ondemand_video,
                  color: Colors.white,
                  size: 58,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

const Align(
  alignment: Alignment.centerLeft,
  child: Text(
    'Explore Categories',
    style: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
    ),
  ),
),
const SizedBox(height: 12),


SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      ActionChip(
        avatar: const Icon(Icons.play_circle_outline, size: 18),
        label: const Text('Shorts'),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Shorts')),
                body: SafeArea(
                  child: ClipsTab(
                    videos: searchResults,
                    onVideoTap: openVideo,
                  ),
                ),
              ),
            ),
          );
        },
      ),
      const SizedBox(width: 8),
      ActionChip(
        label: const Text('All'),
        onPressed: () {
          searchController.clear();
          searchYouTube('trending');
        },
      ),
      const SizedBox(width: 8),
      ...[
        'Entertainment',
        'Music',
        'Comedy',
        'Sports',
        'Education',
        'Gaming',
        'News',
      ].map((category) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ActionChip(
            label: Text(category),
            onPressed: () {
              searchController.text = category;
              searchYouTube(category);
            },
          ),
        );
      }),
    ],
  ),
),

  

        const SizedBox(height: 16),
        if (isSearching)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          ),
const SizedBox(height: 20),
        buildPlatformExploration(),
        if (searchError != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              searchError!,
              style: const TextStyle(color: Colors.red),
            ),
          ),

        if (searchResults.isNotEmpty) ...[
          const Text(
            'Discover Videos',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          
          ...searchResults.map((video) {
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => openVideo(video['id']!),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (video['thumbnail']!.isNotEmpty)
                          Image.network(
                            video['thumbnail']!,
                            width: double.infinity,
                            height: 190,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(
                              height: 190,
                              child: Center(
                                child: Icon(Icons.video_library, size: 45),
                              ),
                            ),
                          )
                        else
                          const SizedBox(
                            height: 190,
                            child: Center(
                              child: Icon(Icons.video_library, size: 45),
                            ),
                          ),                      
                        if ((video['duration'] ?? '').isNotEmpty)
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                formatVideoDuration(video['duration']!),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        const Icon(
                          Icons.play_circle_fill,
                          size: 58,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    title: Text(
                      video['title']!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(video['channel']!),
    const SizedBox(height: 4),
    Text(
      '${formatVideoDuration(video['duration'] ?? '')}  •  ${formatPublishedDate(video['publishedAt'] ?? '')}',
      style: const TextStyle(
        fontSize: 12,
        color: Colors.grey,
      ),
    ),
  ],
),
                    trailing: IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          builder: (context) => SafeArea(
                            child: ListTile(
                              leading: const Icon(Icons.play_arrow),
                              title: const Text('Play video'),
                              onTap: () {
                                Navigator.pop(context);
                                openVideo(video['id']!);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                    onTap: () => openVideo(video['id']!),
                  ),
                ],
              ),
            );
          }),
          
          const SizedBox(height: 12),

          Center(
            child: Text(
              '${searchResults.length} Videos Loaded',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),

                    if (nextPageToken != null &&
              nextPageToken!.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: isLoadingMore
                      ? null
                      : () => searchYouTube(
                            searchText,
                            loadMore: true,
                          ),
                  child: isLoadingMore
                      ? const CircularProgressIndicator()
                      : const Text('Load More Videos'),
                ),
              ),
            ),
                ],
      ],
    ),
    );

        }

}

class YouTubePlayerScreen extends StatefulWidget {
  const YouTubePlayerScreen({
    super.key,
    required this.videoId,
    required this.autoPlay,
  });

  final String videoId;
  final bool autoPlay;

  @override
  State<YouTubePlayerScreen> createState() =>
      _YouTubePlayerScreenState();
}

class _YouTubePlayerScreenState
    extends State<YouTubePlayerScreen> {
  late final YoutubePlayerController controller;

  @override
  void initState() {
    super.initState();

    controller = YoutubePlayerController.fromVideoId(
  videoId: widget.videoId,
  autoPlay: widget.autoPlay,
  params: const YoutubePlayerParams(
  showControls: true,
  showFullscreenButton: true,
  origin: 'https://www.youtube-nocookie.com',
),
);
   controller.setFullScreenListener((isFullScreen) {
  if (isFullScreen) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  } else {
    SystemChrome.setPreferredOrientations([]);
  }
}); 
  }

  @override
  void dispose() {
    controller.close();
    super.dispose();
  }

  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('VideoHub Pro Player'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            YoutubePlayer(
              controller: controller,
              aspectRatio: 16 / 9,
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Now Playing',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class ExploreTab extends StatelessWidget {
  const ExploreTab({super.key, required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link, size: 60),
              const SizedBox(height: 12),
              const Text(
                'Add a direct media link',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Use an authorized direct audio or video file URL. '
                'This app does not extract media from streaming websites.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.download),
                label: const Text('Open Downloads'),
              ),
            ],
          ),
        ),
      );
}

class DownloadsTab extends StatefulWidget {
  const DownloadsTab({
    super.key,
    required this.items,
    required this.onOpen,
    required this.onPause,
    required this.onResume,
    required this.onCancel,
    required this.onPauseAll,
    required this.onResumeAll,
    required this.onDelete,
    required this.onMoveQueued,
    required this.onAdd,
  });

  final List<DownloadItem> items;
  final ValueChanged<DownloadItem> onOpen;
  final ValueChanged<DownloadItem> onPause;
  final ValueChanged<DownloadItem> onResume;
  final ValueChanged<DownloadItem> onCancel;
  final VoidCallback onPauseAll;
  final VoidCallback onResumeAll;
  final ValueChanged<DownloadItem> onDelete;
  final void Function(DownloadItem, int) onMoveQueued;
  final VoidCallback onAdd;

  @override
  State<DownloadsTab> createState() => _DownloadsTabState();
}

class _DownloadsTabState extends State<DownloadsTab>
    with SingleTickerProviderStateMixin {
  late final TabController tabController;
  Timer? elapsedRefreshTimer;
  static const FlutterSecureStorage _privatePinStorage = FlutterSecureStorage();
  final AppLinks _privateAppLinks = AppLinks();
  StreamSubscription<Uri>? _privateResetLinkSubscription;
  bool _handlingPrivateResetLink = false;
  bool privatePinLoading = true;
  bool privatePinConfigured = false;

  bool privateUnlocked = false;
  String privateSelectedCategory = 'Videos';
  List<Map<String, dynamic>> privateFiles = [];
  static const Map<String, List<String>> _privateExtensions = {
    'Videos': ['mp4', 'mkv', 'avi', 'mov', 'webm', '3gp', 'm4v'],
    'Audio': ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac', 'opus', 'wma'],
    'Photos': ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'],
    'Applications': ['apk'],
  };
  static final AesGcm _privateCipher = AesGcm.with256bits();

  Future<void> _loadPrivateFiles() async {
    try {
      final raw = await _privatePinStorage.read(key: 'private_space_items');
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
      if (!mounted) return;
      setState(() {
        privateFiles = decoded
            .whereType<Map>()
            .map((entry) => Map<String, dynamic>.from(entry))
            .toList();
      });
    } catch (_) {
      if (mounted) setState(() => privateFiles = []);
    }
  }

  Future<void> _savePrivateFiles() async {
    await _privatePinStorage.write(
      key: 'private_space_items',
      value: jsonEncode(privateFiles),
    );
  }

  Future<List<int>> _privateEncryptionKey() async {
    final saved = await _privatePinStorage.read(key: 'private_space_key');
    if (saved != null) return base64Decode(saved);
    final key = await _privateCipher.newSecretKey();
    final bytes = await key.extractBytes();
    await _privatePinStorage.write(
      key: 'private_space_key',
      value: base64Encode(bytes),
    );
    return bytes;
  }

  Future<void> _encryptPrivateFile(File source, String destination) async {
    final keyBytes = await _privateEncryptionKey();
    final input = await source.open(mode: FileMode.read);
    final output = await File(destination).open(mode: FileMode.write);
    try {
      while (true) {
        final chunk = await input.read(1024 * 1024);
        if (chunk.isEmpty) break;
        final nonce = await _privateCipher.newNonce();
        final box = await _privateCipher.encrypt(
          chunk,
          secretKey: SecretKey(keyBytes),
          nonce: nonce,
        );
        final header = ByteData(4)..setUint32(0, box.cipherText.length, Endian.big);
        await output.writeFrom(header.buffer.asUint8List());
        await output.writeFrom(box.nonce);
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
      }
    } finally {
      await input.close();
      await output.close();
    }
  }

  Future<File> _decryptPrivateFile(
    Map<String, dynamic> item, {
    required bool preview,
  }) async {
    final keyBytes = await _privateEncryptionKey();
    final source = await File(item['encryptedPath'] as String).open(mode: FileMode.read);
    final base = preview
        ? await getTemporaryDirectory()
        : await getApplicationDocumentsDirectory();
    final folder = Directory('${base.path}/${preview ? 'private_preview' : 'Private Restored'}');
    await folder.create(recursive: true);
    final safeName = _safePrivateName(item['name'] as String);
    final destination = File('${folder.path}/${DateTime.now().microsecondsSinceEpoch}_$safeName');
    final output = await destination.open(mode: FileMode.write);
    try {
      while (true) {
        final header = await source.read(4);
        if (header.isEmpty) break;
        if (header.length != 4) throw const FormatException('Private file header is damaged.');
        final length = ByteData.sublistView(header).getUint32(0, Endian.big);
        if (length > 1024 * 1024) throw const FormatException('Private file block is invalid.');
        final nonce = await source.read(12);
        final cipherText = await source.read(length);
        final mac = await source.read(16);
        if (nonce.length != 12 || cipherText.length != length || mac.length != 16) {
          throw const FormatException('Private file data is incomplete.');
        }
        final plain = await _privateCipher.decrypt(
          SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
          secretKey: SecretKey(keyBytes),
        );
        await output.writeFrom(plain);
      }
    } catch (_) {
      await output.close();
      await source.close();
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
    await output.close();
    await source.close();
    return destination;
  }

  String _safePrivateName(String value) =>
      value.replaceAll(RegExp(r'[\\\\/:*?"<>|]'), '_').trim();

  Future<void> _importPrivateFiles() async {
    final extensions = _privateExtensions[privateSelectedCategory]!;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
        allowMultiple: true,
        withData: false,
      );
      if (picked == null) return;
      var added = 0;
      final folder = Directory('${(await getApplicationSupportDirectory()).path}/private_vault');
      await folder.create(recursive: true);
      for (final selected in picked.files) {
        final sourcePath = selected.path;
        if (sourcePath == null) continue;
        final extension = selected.extension?.toLowerCase() ?? '';
        if (!extensions.contains(extension)) continue;
        final id = DateTime.now().microsecondsSinceEpoch.toString() + '_$added';
        final encryptedPath = '${folder.path}/$id.vhp';
        await _encryptPrivateFile(File(sourcePath), encryptedPath);
        privateFiles.insert(0, {
          'id': id,
          'name': selected.name,
          'category': privateSelectedCategory,
          'encryptedPath': encryptedPath,
          'size': selected.size,
        });
        added++;
      }
      await _savePrivateFiles();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$added file(s) encrypted and added to Private Space.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $error')),
        );
      }
    }
  }

  Future<void> _openPrivateFile(Map<String, dynamic> item) async {
    try {
      final restored = await _decryptPrivateFile(item, preview: true);
      if (item['category'] == 'Videos') {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => VideoPlayerScreen(file: restored, title: item['name'] as String),
        ));
      } else if (item['category'] == 'Audio') {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MusicPlayerScreen(
            files: [restored],
            titles: [item['name'] as String],
            temporaryPreview: true,
          ),
        ));
      } else {
        await OpenFilex.open(restored.path);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open private file: $error')),
        );
      }
    }
  }

  Future<void> _restorePrivateFile(Map<String, dynamic> item) async {
    File? restored;
    try {
      restored = await _decryptPrivateFile(item, preview: false);
      final bytes = await restored.readAsBytes();
      final destination = await FilePicker.platform.saveFile(
        dialogTitle: 'Save restored private file',
        fileName: _safePrivateName(item['name'] as String),
        bytes: bytes,
      );
      if (destination == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Export cancelled.')),
          );
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File exported successfully: $destination')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $error')),
        );
      }
    } finally {
      if (restored != null && await restored.exists()) {
        await restored.delete();
      }
    }
  }

  Future<void> _deletePrivateFile(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete private file?'),
        content: Text('Permanently delete "${item['name']}" from Private Space?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final file = File(item['encryptedPath'] as String);
      if (await file.exists()) await file.delete();
      privateFiles.removeWhere((entry) => entry['id'] == item['id']);
      await _savePrivateFiles();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $error')),
        );
      }
    }
  }

  Future<void> _clearPrivatePreviewCache() async {
    try {
      final temp = await getTemporaryDirectory();
      final preview = Directory('${temp.path}/private_preview');
      if (await preview.exists()) await preview.delete(recursive: true);
    } catch (_) {}
  }

  Future<void> _loadPrivatePinState() async {
    final pin = await _privatePinStorage.read(key: 'private_space_pin');
    if (!mounted) return;
    setState(() {
      privatePinConfigured = pin != null && pin.isNotEmpty;
      privatePinLoading = false;
    });
  }

  Future<void> _initPrivateResetLinks() async {
    _privateResetLinkSubscription =
        _privateAppLinks.uriLinkStream.listen((uri) {
      _handlePrivatePinResetLink(uri);
    });
    try {
      final initialLink = await _privateAppLinks.getInitialLink();
      if (initialLink != null) {
        await _handlePrivatePinResetLink(initialLink);
      }
    } catch (_) {
      // Ignore malformed or unavailable launch links.
    }
  }

  Future<void> _sendPrivatePinResetLink() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email?.trim();
    if (user == null || email == null || email.isEmpty ||
        !user.providerData.any((provider) => provider.providerId == 'password')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in with your registered email and password first.')),
        );
      }
      return;
    }

    try {
      final settings = ActionCodeSettings(
        url: 'https://videohub-pro-b01ae.firebaseapp.com',
        handleCodeInApp: true,
        androidPackageName: 'com.example.videohub_pro',
        androidInstallApp: true,
        androidMinimumVersion: '1',
        linkDomain: 'videohub-pro-b01ae.firebaseapp.com',
      );
      await FirebaseAuth.instance.sendSignInLinkToEmail(
        email: email,
        actionCodeSettings: settings,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('private_pin_reset_email', email);
      await prefs.setString('private_pin_reset_uid', user.uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('A secure reset link was sent to $email. Open it on this device.')),
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Could not send the verification link.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send the verification link. Please try again.')),
        );
      }
    }
  }

  Future<void> _handlePrivatePinResetLink(Uri uri) async {
    if (_handlingPrivateResetLink) return;
    final emailLink = uri.toString();
    final auth = FirebaseAuth.instance;
    if (!auth.isSignInWithEmailLink(emailLink)) return;
    _handlingPrivateResetLink = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString('private_pin_reset_email');
      final expectedUid = prefs.getString('private_pin_reset_uid');
      final currentUser = auth.currentUser;
      if (email == null || expectedUid == null ||
          currentUser == null || currentUser.uid != expectedUid) {
        throw StateError('Open this link on the same device while signed in to the original account.');
      }

      final credential = EmailAuthProvider.credentialWithLink(
        email: email,
        emailLink: emailLink,
      );
      final result = await currentUser.reauthenticateWithCredential(credential);
      if (result.user?.uid != expectedUid ||
          auth.currentUser?.uid != expectedUid) {
        throw StateError('The account could not be verified for this PIN reset.');
      }

      await prefs.remove('private_pin_reset_email');
      await prefs.remove('private_pin_reset_uid');
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).maybePop();
      await _showPrivatePinDialog(setup: true, isReset: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PIN reset verification failed: $error')),
        );
      }
    } finally {
      _handlingPrivateResetLink = false;
    }
  }

  Future<void> _showPrivatePinDialog({required bool setup, bool isReset = false}) async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refreshDialog) => AlertDialog(
          title: Text(isReset ? 'Set New Private PIN' : (setup ? 'Create Private PIN' : 'Unlock Private Space')),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: '6-digit PIN'),
                  validator: (value) {
                    if (value == null ||
                        value.length != 6 ||
                        int.tryParse(value) == null) {
                      return 'Enter exactly 6 digits';
                    }
                    return null;
                  },
                ),
                if (setup)
                  TextFormField(
                    controller: confirmController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(labelText: 'Confirm PIN'),
                    validator: (value) => value != pinController.text
                        ? 'PINs do not match'
                        : null,
                  ),
                if (!setup)
                  TextButton(
                    onPressed: saving ? null : _sendPrivatePinResetLink,
                    child: const Text('Forgot PIN? Email me a secure link'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      refreshDialog(() => saving = true);
                      final savedPin = await _privatePinStorage.read(
                        key: 'private_space_pin',
                      );
                      if (setup) {
                        await _privatePinStorage.write(
                          key: 'private_space_pin',
                          value: pinController.text,
                        );
                        if (mounted) {
                          setState(() {
                            privatePinConfigured = true;
                            privateUnlocked = true;
                          });
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } else if (savedPin == pinController.text) {
                        if (mounted) setState(() => privateUnlocked = true);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } else {
                        refreshDialog(() => saving = false);
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(content: Text('Incorrect PIN')),
                        );
                      }
                    },
              child: Text(isReset ? 'Save New PIN' : (setup ? 'Save PIN' : 'Unlock')),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    confirmController.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadPrivatePinState();
    _loadPrivateFiles();
    _initPrivateResetLinks();
    tabController = TabController(length: 4, vsync: this);
    elapsedRefreshTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.items.any((item) =>
          item.status == 'Downloading' && item.startedAt != null)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    elapsedRefreshTimer?.cancel();
    _privateResetLinkSubscription?.cancel();
    tabController.dispose();
    super.dispose();
  }

  Widget _emptyState(IconData icon, String title, String message,
      {Widget? action}) {
    return EmptyTab(
      icon: icon,
      title: title,
      message: message,
      action: action,
    );
  }

  String downloadSearch = '';
  String downloadStatusFilter = 'All';
  String downloadSort = 'Newest';

  Future<void> _confirmDelete(DownloadItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete download?'),
        content: Text(
          'Delete "${item.name}" from this device? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onDelete(item);
  }

  Widget _buildDownloads() {
    if (widget.items.isEmpty) {
      return _emptyState(
        Icons.download_outlined,
        'No downloads yet',
        'Add an authorized direct media URL to start a download.',
        action: FilledButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Add download'),
        ),
      );
    }

    final query = downloadSearch.trim().toLowerCase();
    final filteredItems = widget.items.where((item) {
      final matchesQuery = query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.kind.toLowerCase().contains(query) ||
          item.status.toLowerCase().contains(query);
      final matchesStatus = downloadStatusFilter == 'All' ||
          item.status == downloadStatusFilter;
      return matchesQuery && matchesStatus;
    }).toList();

    if (downloadSort == 'Newest') {
      filteredItems.setAll(0, filteredItems.reversed.toList());
    } else if (downloadSort == 'Name A-Z') {
      filteredItems.sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (downloadSort == 'Name Z-A') {
      filteredItems.sort((a, b) =>
          b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    }

    final statuses = ['All', 'Downloading', 'Queued', 'Paused', 'Failed', 'Cancelled', 'Completed'];
    if (filteredItems.isEmpty) {
      return _emptyState(
        Icons.search_off,
        'No matching downloads',
        'Try a different search or status filter.',
        action: OutlinedButton.icon(
          onPressed: () => setState(() {
            downloadSearch = '';
            downloadStatusFilter = 'All';
          }),
          icon: const Icon(Icons.clear),
          label: const Text('Clear search and filters'),
        ),
      );
    }
    final downloadCounts = <String, int>{
      for (final status in ['Downloading', 'Queued', 'Paused', 'Failed', 'Completed'])
        status: widget.items.where((item) => item.status == status).length,
    };

    return Column(
      children: [
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: downloadCounts.entries.map((entry) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: Text('${entry.key}: ${entry.value}'),
                visualDensity: VisualDensity.compact,
              ),
            )).toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            onChanged: (value) => setState(() => downloadSearch = value),
            decoration: InputDecoration(
              hintText: 'Search downloads',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: downloadSearch.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(() => downloadSearch = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text('Sort:'),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: downloadSort,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'Newest', child: Text('Newest')),
                  DropdownMenuItem(value: 'Oldest', child: Text('Oldest')),
                  DropdownMenuItem(value: 'Name A-Z', child: Text('Name A-Z')),
                  DropdownMenuItem(value: 'Name Z-A', child: Text('Name Z-A')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => downloadSort = value);
                },
              ),
            ],
          ),
        ),
        if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued' || item.status == 'Paused'))
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              children: [
                if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued'))
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onPauseAll,
                      icon: const Icon(Icons.pause_circle_outline),
                      label: const Text('Pause all'),
                    ),
                  ),
                if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued') &&
                    widget.items.any((item) => item.status == 'Paused'))
                  const SizedBox(width: 8),
                if (widget.items.any((item) => item.status == 'Paused'))
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: widget.onResumeAll,
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Resume all'),
                    ),
                  ),
              ],
            ),
          ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            children: statuses.map((status) {
              final count = status == 'All'
                  ? widget.items.length
                  : widget.items.where((item) => item.status == status).length;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('$status ($count)'),
                  selected: downloadStatusFilter == status,
                  onSelected: (_) => setState(() => downloadStatusFilter = status),
                ),
              );
            }).toList(),
          ),
        ),
        if (filteredItems.isEmpty)
          Expanded(
            child: _emptyState(
              Icons.search_off,
              'No matching downloads',
              'Try another search or status filter.',
              action: TextButton(
                onPressed: () => setState(() {
                  downloadSearch = '';
                  downloadStatusFilter = 'All';
                }),
                child: const Text('Clear filters'),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: filteredItems.length,
              itemBuilder: (context, index) {
                final item = filteredItems[index];
                final completed = item.status == 'Completed';
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(
                        item.kind == 'Audio' ? Icons.music_note : Icons.movie,
                      ),
                    ),
                    title: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _showDownloadDetails(item),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${item.kind} • ${item.status}'),
                        if (item.status == 'Downloading' || completed) ...[
                          const SizedBox(height: 7),
                          LinearProgressIndicator(
                            value: item.progress > 0 ? item.progress : null,
                          ),
                          Text('${(item.progress * 100).toStringAsFixed(0)}%'),
                          Text('Downloaded: ${_formatDownloadBytes(item.downloadedBytes)} / ${item.totalBytes > 0 ? _formatDownloadBytes(item.totalBytes) : 'Size unavailable'}'),
                          if (item.status == 'Downloading')
                            Text('Speed: ${item.speedBytesPerSecond > 0 ? '${_formatDownloadBytes(item.speedBytesPerSecond.round())}/s' : 'Calculating…'}'),
                          if (item.startedAt != null)
                            Text('Elapsed: ${_formatDuration(DateTime.now().difference(item.startedAt!).inSeconds)}'),
                          if (item.status == 'Downloading' && item.totalBytes > item.downloadedBytes && item.speedBytesPerSecond > 0)
                            Text('Remaining: ${_formatDuration(((item.totalBytes - item.downloadedBytes) / item.speedBytesPerSecond).ceil())}'),
                        ],
                        if (item.status == 'Paused')
                          const Text('Partial file saved. Resume when ready.'),
                        if (item.error != null)
                          Text(
                            item.error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Download details',
                          onPressed: () => _showDownloadDetails(item),
                          icon: const Icon(Icons.info_outline),
                        ),
                        PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'open') widget.onOpen(item);
                        if (value == 'pause') widget.onPause(item);
                        if (value == 'resume') widget.onResume(item);
                        if (value == 'cancel') widget.onCancel(item);
                        if (value == 'delete') _confirmDelete(item);
                        if (value == 'move_up') widget.onMoveQueued(item, -1);
                        if (value == 'move_down') widget.onMoveQueued(item, 1);
                      },
                      itemBuilder: (_) => [
                        if (completed)
                          const PopupMenuItem(
                            value: 'open',
                            child: Text('Open file'),
                          ),
                        if (item.status == 'Queued') ...[
                          const PopupMenuItem(
                            value: 'move_up',
                            child: Text('Move up in queue'),
                          ),
                          const PopupMenuItem(
                            value: 'move_down',
                            child: Text('Move down in queue'),
                          ),
                        ],
                        if (item.status == 'Downloading')
                          const PopupMenuItem(
                            value: 'pause',
                            child: Text('Pause'),
                          ),
                        if (item.status == 'Downloading' || item.status == 'Queued')
                          const PopupMenuItem(
                            value: 'cancel',
                            child: Text('Cancel download'),
                          ),
                        if (item.status == 'Paused' || item.status == 'Failed' || item.status == 'Cancelled')
                          const PopupMenuItem(
                            value: 'resume',
                            child: Text('Resume / Retry'),
                          ),
                        if (item.status != 'Downloading')
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                      ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  String _formatDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final remaining = seconds % 60;
    if (minutes < 60) return '${minutes}m ${remaining}s';
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }

  String _formatDownloadBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _showDownloadDetails(DownloadItem item) async {
    final file = File(item.path);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Download details'),
        content: FutureBuilder<int?>(
          future: file.exists().then((exists) =>
              exists ? file.length() : null),
          builder: (context, snapshot) {
            final sizeText = snapshot.connectionState != ConnectionState.done
                ? 'Checking…'
                : snapshot.data == null
                    ? 'Not available'
                    : _formatDownloadBytes(snapshot.data!);
            final extension = item.name.contains('.')
                ? item.name.split('.').last.toUpperCase()
                : 'Unknown';
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow('File name', item.name),
                _detailRow('Type', '$extension • ${item.kind}'),
                _detailRow('Status', item.status),
                _detailRow('Progress', '${(item.progress * 100).toStringAsFixed(0)}%'),
                _detailRow('File size', sizeText),
                _detailRow('Downloaded / Total', '${_formatDownloadBytes(item.downloadedBytes)} / ${item.totalBytes > 0 ? _formatDownloadBytes(item.totalBytes) : 'Unavailable'}'),
                _detailRow('Current speed', item.status == 'Downloading' && item.speedBytesPerSecond > 0 ? '${_formatDownloadBytes(item.speedBytesPerSecond.round())}/s' : 'Unavailable'),
                _detailRow('Elapsed time', item.startedAt == null ? 'Unavailable after app restart' : _formatDuration(DateTime.now().difference(item.startedAt!).inSeconds)),
                _detailRow('Estimated remaining', item.status == 'Downloading' && item.totalBytes > item.downloadedBytes && item.speedBytesPerSecond > 0 ? _formatDuration(((item.totalBytes - item.downloadedBytes) / item.speedBytesPerSecond).ceil()) : 'Unavailable'),
                _detailRow(
                  'Location',
                  item.publicUri ?? item.path,
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 2),
          SelectableText(value, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  String mediaSearch = '';
  String mediaSort = 'Newest';

  Widget _buildMediaList({required bool audio}) {
    final media = widget.items.where((item) =>
        item.status == 'Completed' &&
        (audio ? item.kind == 'Audio' : item.kind != 'Audio')).toList();
    final query = mediaSearch.trim().toLowerCase();
    final filteredMedia = media.where((item) =>
        query.isEmpty ||
        item.name.toLowerCase().contains(query) ||
        item.kind.toLowerCase().contains(query)).toList();

    if (mediaSort == 'Newest') {
      filteredMedia.setAll(0, filteredMedia.reversed.toList());
    } else if (mediaSort == 'Name A-Z') {
      filteredMedia.sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (mediaSort == 'Name Z-A') {
      filteredMedia.sort((a, b) =>
          b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    }

    if (media.isEmpty) {
      return _emptyState(
        audio ? Icons.music_note_outlined : Icons.video_library_outlined,
        audio ? 'No music downloaded' : 'No videos downloaded',
        audio
            ? 'Completed audio downloads will appear here.'
            : 'Completed video downloads will appear here.',
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            onChanged: (value) => setState(() => mediaSearch = value),
            decoration: InputDecoration(
              hintText: audio ? 'Search music' : 'Search videos',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: mediaSearch.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(() => mediaSearch = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${filteredMedia.length} of ${media.length} files',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const Text('Sort:'),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: mediaSort,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'Newest', child: Text('Newest')),
                  DropdownMenuItem(value: 'Oldest', child: Text('Oldest')),
                  DropdownMenuItem(value: 'Name A-Z', child: Text('Name A-Z')),
                  DropdownMenuItem(value: 'Name Z-A', child: Text('Name Z-A')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => mediaSort = value);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredMedia.isEmpty
              ? _emptyState(
                  Icons.search_off,
                  'No matching files',
                  'Try another search or clear the search field.',
                  action: TextButton(
                    onPressed: () => setState(() => mediaSearch = ''),
                    child: const Text('Clear search'),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filteredMedia.length,
                  itemBuilder: (context, index) {
                    final item = filteredMedia[index];
                    final file = File(item.path);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Icon(
                          audio ? Icons.music_note : Icons.play_circle_outline,
                          size: 30,
                        ),
                        title: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: FutureBuilder<int?>(
                          future: file.exists().then(
                              (exists) => exists ? file.length() : null),
                          builder: (context, snapshot) {
                            final size = snapshot.data;
                            return Text(size == null
                                ? 'Downloaded • Size unavailable'
                                : 'Downloaded • ${_formatDownloadBytes(size)}');
                          },
                        ),
                        onTap: () => widget.onOpen(item),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'open') widget.onOpen(item);
                            if (value == 'delete') _confirmDelete(item);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Open file')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPrivate() {
    if (privatePinLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!privateUnlocked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 64),
              const SizedBox(height: 16),
              Text(
                privatePinConfigured ? 'Private Space Locked' : 'Set Up Private Space',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your private files are encrypted on this device. Create or enter your 6-digit PIN to continue.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _showPrivatePinDialog(setup: !privatePinConfigured),
                icon: const Icon(Icons.lock_open),
                label: Text(privatePinConfigured ? 'Unlock' : 'Create PIN'),
              ),
            ],
          ),
        ),
      );
    }

    final visibleFiles = privateFiles
        .where((item) => item['category'] == privateSelectedCategory)
        .toList();

    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.lock_open),
          title: const Text('Private Space'),
          subtitle: const Text('AES-GCM encrypted • Stored on this device'),
          trailing: TextButton.icon(
            onPressed: () async {
              await _clearPrivatePreviewCache();
              if (mounted) setState(() => privateUnlocked = false);
            },
            icon: const Icon(Icons.lock),
            label: const Text('Lock'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final category in _privateExtensions.keys)
                ChoiceChip(
                  avatar: Icon(switch (category) {
                    'Videos' => Icons.video_library_outlined,
                    'Audio' => Icons.audio_file_outlined,
                    'Photos' => Icons.photo_outlined,
                    _ => Icons.android,
                  }),
                  label: Text(category),
                  selected: privateSelectedCategory == category,
                  onSelected: (_) => setState(() => privateSelectedCategory = category),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _importPrivateFiles,
              icon: const Icon(Icons.add),
              label: Text('Import ${privateSelectedCategory}'),
            ),
          ),
        ),
        Expanded(
          child: visibleFiles.isEmpty
              ? Center(
                  child: Text('No ${privateSelectedCategory.toLowerCase()} files yet.\nOnly matching file types can be imported.',
                    textAlign: TextAlign.center),
                )
              : ListView.builder(
                  itemCount: visibleFiles.length,
                  itemBuilder: (context, index) {
                    final item = visibleFiles[index];
                    final size = (item['size'] as num?)?.toInt() ?? 0;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: ListTile(
                        leading: Icon(switch (privateSelectedCategory) {
                          'Videos' => Icons.movie_outlined,
                          'Audio' => Icons.music_note,
                          'Photos' => Icons.image_outlined,
                          _ => Icons.android,
                        }),
                        title: Text(item['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${_formatDownloadBytes(size)} • Encrypted'),
                        onTap: () => _openPrivateFile(item),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'open') _openPrivateFile(item);
                            if (value == 'restore') _restorePrivateFile(item);
                            if (value == 'delete') _deletePrivateFile(item);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Open / Preview')),
                            PopupMenuItem(value: 'restore', child: Text('Restore a copy')),
                            PopupMenuItem(value: 'delete', child: Text('Delete permanently')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Media',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ),
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: TabBar(
            controller: tabController,
            isScrollable: true,
            tabs: const [
              Tab(icon: Icon(Icons.downloading_outlined), text: 'Downloads'),
              Tab(icon: Icon(Icons.video_library_outlined), text: 'Videos'),
              Tab(icon: Icon(Icons.music_note_outlined), text: 'Music'),
              Tab(icon: Icon(Icons.lock_outline), text: 'Private'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              _buildDownloads(),
              _buildMediaList(audio: false),
              _buildMediaList(audio: true),
              _buildPrivate(),
            ],
          ),
        ),
      ],
    );
  }
}
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key, required this.downloads});
  final List<DownloadItem> downloads;

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}


class _LibraryTabState extends State<LibraryTab> {
  int mediaTab = 0;
  String librarySearch = '';
  bool newestFirst = true;
  bool selectingAudio = false;
  final Set<String> selectedAudioIds = <String>{};
  List<Map<String, dynamic>> savedAudioPlaylists = <Map<String, dynamic>>[];
  bool playlistsLoading = true;


  bool loading = false;
  bool permissionDenied = false;
  bool loadingMore = false;
  String? errorMessage;

  List<AssetEntity> videos = [];
  List<AssetEntity> audios = [];

  AssetPathEntity? videoPath;
  AssetPathEntity? audioPath;

  int videoPage = 0;
  int audioPage = 0;

  bool hasMoreVideos = true;
  bool hasMoreAudios = true;

  @override
  void initState() {
    super.initState();
    _loadSavedAudioPlaylists();
    _scanDevice();
  }

  Future<void> _loadSavedAudioPlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('savedAudioPlaylists');
    final decoded = raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
    if (!mounted) return;
    setState(() {
      savedAudioPlaylists = decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      playlistsLoading = false;
    });
  }

  Future<void> _saveAudioPlaylist(List<AssetEntity> assets) async {
    final tracks = <Map<String, String>>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file != null) {
        tracks.add({'path': file.path, 'title': asset.title ?? 'Audio'});
      }
    }
    if (!mounted || tracks.isEmpty) return;
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Save playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(labelText: 'Playlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final playlist = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': name.trim(),
      'tracks': tracks,
    };
    final updated = [...savedAudioPlaylists, playlist];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (!mounted) return;
    setState(() => savedAudioPlaylists = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Playlist "${name.trim()}" saved.')),
    );
  }

  Future<void> _addSelectedTracksToPlaylist() async {
    if (selectedAudioIds.isEmpty || savedAudioPlaylists.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a playlist first, or select audio tracks.')),
      );
      return;
    }
    final chosen = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Add tracks to playlist'),
        children: savedAudioPlaylists.map((playlist) => SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, playlist),
          child: Text(playlist['name'] as String? ?? 'Playlist'),
        )).toList(),
      ),
    );
    if (chosen == null) return;
    final additions = <Map<String, String>>[];
    for (final asset in audios.where((item) => selectedAudioIds.contains(item.id))) {
      final file = await asset.file;
      if (file != null) additions.add({'path': file.path, 'title': asset.title ?? 'Audio'});
    }
    if (!mounted || additions.isEmpty) return;
    final updated = savedAudioPlaylists.map((item) {
      if (item['id'] != chosen['id']) return item;
      final existing = (item['tracks'] as List? ?? [])
          .whereType<Map>()
          .map((track) => Map<String, dynamic>.from(track))
          .toList();
      final paths = existing.map((track) => track['path']).toSet();
      existing.addAll(additions.where((track) => !paths.contains(track['path'])));
      return <String, dynamic>{...item, 'tracks': existing};
    }).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    setState(() {
      savedAudioPlaylists = updated;
      selectedAudioIds.clear();
      selectingAudio = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Selected tracks added to playlist.')),
    );
  }

  Future<void> _openSavedPlaylist(Map<String, dynamic> playlist) async {
    final rawTracks = playlist['tracks'];
    if (rawTracks is! List) return;
    final files = <File>[];
    final titles = <String>[];
    for (final raw in rawTracks) {
      if (raw is! Map) continue;
      final path = raw['path'];
      if (path is! String) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      files.add(file);
      titles.add(raw['title'] as String? ?? 'Audio');
    }
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No available tracks in this playlist.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MusicPlayerScreen(files: files, titles: titles),
    ));
  }

  Future<void> _editSavedPlaylistTracks(Map<String, dynamic> playlist) async {
    final tracks = (playlist['tracks'] as List? ?? [])
        .whereType<Map>()
        .map((track) => Map<String, dynamic>.from(track))
        .toList();

    Future<void> saveTracks() async {
      final updated = savedAudioPlaylists.map((item) {
        if (item['id'] != playlist['id']) return item;
        return <String, dynamic>{...item, 'tracks': tracks};
      }).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
      if (!mounted) return;
      setState(() => savedAudioPlaylists = updated);
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Edit ${playlist['name'] ?? 'Playlist'}'),
          content: SizedBox(
            width: double.maxFinite,
            child: tracks.isEmpty
                ? const Text('This playlist has no tracks.')
                : ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: tracks.length,
                    onReorder: (oldIndex, newIndex) async {
                      if (newIndex > oldIndex) newIndex -= 1;
                      final track = tracks.removeAt(oldIndex);
                      tracks.insert(newIndex, track);
                      setDialogState(() {});
                      await saveTracks();
                    },
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return ListTile(
                        key: ValueKey('${track['path'] ?? track['title'] ?? index}'),
                        dense: true,
                        title: Text(track['title'] as String? ?? 'Audio',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        leading: ReorderableDragStartListener(
                          index: index,
                          child: const Icon(Icons.drag_handle),
                        ),
                        trailing: IconButton(
                          tooltip: 'Remove track',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () async {
                            final removed = tracks.removeAt(index);
                            setDialogState(() {});
                            await saveTracks();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${removed['title'] ?? 'Track'} removed.')),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _duplicateSavedPlaylist(Map<String, dynamic> playlist) async {
    final sourceTracks = playlist['tracks'] as List? ?? [];
    final copiedTracks = sourceTracks
        .whereType<Map>()
        .map((track) => Map<String, dynamic>.from(track))
        .toList();
    final originalName = playlist['name'] as String? ?? 'Playlist';
    final copy = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': 'Copy of $originalName',
      'tracks': copiedTracks,
    };
    final updated = [...savedAudioPlaylists, copy];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (!mounted) return;
    setState(() => savedAudioPlaylists = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"Copy of $originalName" created.')),
    );
  }

  Future<void> _renameSavedPlaylist(Map<String, dynamic> playlist) async {
    final controller = TextEditingController(
      text: playlist['name'] as String? ?? 'Playlist',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(labelText: 'Playlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final updated = savedAudioPlaylists.map((item) {
      if (item['id'] != playlist['id']) return item;
      return <String, dynamic>{...item, 'name': name.trim()};
    }).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (mounted) setState(() => savedAudioPlaylists = updated);
  }

  Future<void> _deleteSavedPlaylist(Map<String, dynamic> playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('Delete "${playlist['name'] ?? 'Playlist'}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final updated = savedAudioPlaylists
        .where((item) => item['id'] != playlist['id'])
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (mounted) setState(() => savedAudioPlaylists = updated);
  }

  void _showSavedPlaylists() {
    var searchQuery = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final filteredPlaylists = savedAudioPlaylists.where((playlist) {
            final name = (playlist['name'] as String? ?? 'Playlist').toLowerCase();
            return name.contains(searchQuery.toLowerCase());
          }).toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.65,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('My audio playlists',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (value) => setSheetState(() => searchQuery = value.trim()),
                      decoration: const InputDecoration(
                        hintText: 'Search playlists',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: playlistsLoading
                        ? const Center(child: CircularProgressIndicator())
                        : savedAudioPlaylists.isEmpty
                            ? const Center(child: Text('No saved playlists yet.'))
                            : filteredPlaylists.isEmpty
                                ? const Center(child: Text('No matching playlists found.'))
                                : ListView.builder(
                                    itemCount: filteredPlaylists.length,
                                    itemBuilder: (context, index) {
                                      final playlist = filteredPlaylists[index];
                                      final tracks = playlist['tracks'] as List? ?? [];
                                      return ListTile(
                                        leading: const CircleAvatar(child: Icon(Icons.queue_music)),
                                        title: Text(playlist['name'] as String? ?? 'Playlist'),
                                        subtitle: Text('${tracks.length} tracks'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Edit playlist tracks',
                                              icon: const Icon(Icons.queue_music),
                                              onPressed: () => _editSavedPlaylistTracks(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Duplicate playlist',
                                              icon: const Icon(Icons.copy_outlined),
                                              onPressed: () => _duplicateSavedPlaylist(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Rename playlist',
                                              icon: const Icon(Icons.edit_outlined),
                                              onPressed: () => _renameSavedPlaylist(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Delete playlist',
                                              icon: const Icon(Icons.delete_outline),
                                              onPressed: () => _deleteSavedPlaylist(playlist),
                                            ),
                                          ],
                                        ),
                                        onTap: () {
                                          Navigator.of(sheetContext).pop();
                                          _openSavedPlaylist(playlist);
                                        },
                                      );
                                    },
                                  ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _scanDevice() async {
    if (loading) return;

    setState(() {
      loading = true;
      permissionDenied = false;
      errorMessage = null;
      loadingMore = false;
      videos = [];
      audios = [];
      videoPage = 0;
      audioPage = 0;
      hasMoreVideos = true;
      hasMoreAudios = true;
    });

    try {
      final permission = await PhotoManager.requestPermissionExtend();

      if (!permission.isAuth && !permission.hasAccess) {
        if (!mounted) return;
        setState(() {
          permissionDenied = true;
          loading = false;
        });
        return;
      }

      final videoPaths = await PhotoManager.getAssetPathList(
        type: RequestType.video,
        onlyAll: true,
      );

      final audioPaths = await PhotoManager.getAssetPathList(
        type: RequestType.audio,
        onlyAll: true,
      );

      videoPath = videoPaths.isEmpty ? null : videoPaths.first;
      audioPath = audioPaths.isEmpty ? null : audioPaths.first;

      final videoList = videoPath == null
          ? <AssetEntity>[]
          : await videoPath!.getAssetListPaged(
              page: 0,
              size: 60,
            );

      final audioList = audioPath == null
          ? <AssetEntity>[]
          : await audioPath!.getAssetListPaged(
              page: 0,
              size: 60,
            );

      if (!mounted) return;

      setState(() {
        videos = videoList;
        audios = audioList;
        hasMoreVideos = videoList.length == 60;
        hasMoreAudios = audioList.length == 60;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            'Could not scan device media. Please try again.';
        loading = false;
      });
    }
  }

  Future<void> _loadMoreDeviceMedia() async {
    if (loadingMore) return;

    final isVideo = mediaTab == 0;
    final path = isVideo ? videoPath : audioPath;
    final hasMore = isVideo ? hasMoreVideos : hasMoreAudios;

    if (path == null || !hasMore) return;

    setState(() {
      loadingMore = true;
    });

    try {
      final nextPage = isVideo ? videoPage + 1 : audioPage + 1;

      final newItems = await path.getAssetListPaged(
        page: nextPage,
        size: 60,
      );

      if (!mounted) return;

      setState(() {
        if (isVideo) {
          videos.addAll(newItems);
          videoPage = nextPage;
          hasMoreVideos = newItems.length == 60;
        } else {
          audios.addAll(newItems);
          audioPage = nextPage;
          hasMoreAudios = newItems.length == 60;
        }

        loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loadingMore = false;
        errorMessage = 'Could not load more media. Please try again.';
      });
    }
  }


  Future<void> _playAudioAssets(List<AssetEntity> assets) async {
    final files = <File>[];
    final titles = <String>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file == null) continue;
      files.add(file);
      titles.add(asset.title ?? 'Audio');
    }
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No playable audio files were found.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MusicPlayerScreen(files: files, titles: titles),
    ));
  }

  void _toggleAudioSelection(AssetEntity asset) {
    setState(() {
      if (!selectedAudioIds.add(asset.id)) {
        selectedAudioIds.remove(asset.id);
      }
    });
  }

  Future<void> _openDeviceAsset(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This media file is not available.')),
      );
      return;
    }
    if (mediaTab == 0) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: file, title: asset.title ?? 'Video'),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [file],
          titles: [asset.title ?? 'Audio'],
        ),
      ));
    }
  }

  Future<void> _openDownloaded(DownloadItem item) async {
    if (mediaTab == 0) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: File(item.path), title: item.name),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [File(item.path)],
          titles: [item.name],
        ),
      ));
    }
  }

@override
Widget build(BuildContext context) {
  final sourceItems = mediaTab == 0 ? videos : audios;

final deviceItems = sourceItems
    .where((asset) => (asset.title ?? '')
    .toLowerCase()
        .toLowerCase()
        .contains(librarySearch.toLowerCase()))
    .toList();

deviceItems.sort((a, b) => newestFirst
    ? b.createDateTime.compareTo(a.createDateTime)
    : a.createDateTime.compareTo(b.createDateTime));

final hasMoreDeviceItems =
    mediaTab == 0 ? hasMoreVideos : hasMoreAudios;
  return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Library',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Phone media and completed downloads',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: loading ? null : _scanDevice,
                icon: const Icon(Icons.refresh),
                tooltip: 'Scan phone again',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.video_library_outlined),
                label: Text('Videos'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.audiotrack),
                label: Text('Audio'),
              ),
              ButtonSegment(
                value: 2,
                icon: Icon(Icons.download_done),
                label: Text('Downloads'),
              ),
            ],
            selected: {mediaTab},
            onSelectionChanged: (value) =>
                setState(() => mediaTab = value.first),
          ),
        ),        if (mediaTab != 2)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        librarySearch = value;
                      });
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search videos or audio...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: newestFirst ? 'Newest first' : 'Oldest first',
                  onPressed: () {
                    setState(() {
                      newestFirst = !newestFirst;
                    });
                  },
                  icon: Icon(
                    newestFirst
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        if (mediaTab == 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      selectingAudio = !selectingAudio;
                      if (!selectingAudio) selectedAudioIds.clear();
                    });
                  },
                  icon: Icon(selectingAudio ? Icons.close : Icons.checklist),
                  label: Text(selectingAudio ? 'Cancel selection' : 'Select tracks'),
                ),
                if (deviceItems.isNotEmpty && !selectingAudio)
                  IconButton(
                    tooltip: 'Save current tracks as playlist',
                    onPressed: () => _saveAudioPlaylist(deviceItems),
                    icon: const Icon(Icons.playlist_add),
                  ),
                IconButton(
                  tooltip: 'My saved playlists',
                  onPressed: _showSavedPlaylists,
                  icon: const Icon(Icons.library_music_outlined),
                ),
                const Spacer(),
                if (selectingAudio)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text('${selectedAudioIds.length} selected'),
                  ),
                if (selectingAudio && savedAudioPlaylists.isNotEmpty)
                  IconButton(
                    tooltip: 'Add selected tracks to playlist',
                    onPressed: selectedAudioIds.isEmpty ? null : _addSelectedTracksToPlaylist,
                    icon: const Icon(Icons.playlist_add_check),
                  ),
                FilledButton.icon(
                  onPressed: selectingAudio
                      ? (selectedAudioIds.isEmpty
                          ? null
                          : () => _playAudioAssets(deviceItems
                              .where((asset) => selectedAudioIds.contains(asset.id))
                              .toList()))
                      : (deviceItems.isEmpty
                          ? null
                          : () => _playAudioAssets(deviceItems)),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(selectingAudio ? 'Play selected' : 'Play all'),
                ),
              ],
            ),
          ),
        Expanded(
          child: Builder(
            builder: (context) {
              if (loading) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (permissionDenied) {
                return EmptyTab(
                  icon: Icons.lock_outline,
                  title: 'Media permission needed',
                  message:
                      'Allow VideoHub Pro to access the phone media you choose.',
                  action: FilledButton(
                    onPressed: _scanDevice,
                    child: const Text('Grant permission'),
                  ),
                );
              }

              if (errorMessage != null) {
                return EmptyTab(
                  icon: Icons.error_outline,
                  title: 'Library scan failed',
                  message: errorMessage!,
                  action: FilledButton(
                    onPressed: _scanDevice,
                    child: const Text('Try again'),
                  ),
                );
              }

              if (mediaTab == 2) {
                return _buildDownloads();
              }

              if (deviceItems.isEmpty) {
                return EmptyTab(
                  icon: mediaTab == 0
                      ? Icons.video_library_outlined
                      : Icons.music_note,
                  title: 'No media found',
                  message:
                      'Media available to this app will appear here.',
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: deviceItems.length +
                    (hasMoreDeviceItems ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == deviceItems.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                      ),
                      child: Center(
                        child: loadingMore
                            ? const CircularProgressIndicator()
                            : FilledButton.icon(
                                onPressed: _loadMoreDeviceMedia,
                                icon: const Icon(Icons.expand_more),
                                label: const Text('Load More'),
                              ),
                      ),
                    );
                  }

                  final asset = deviceItems[index];
                  return _DeviceMediaTile(
                    asset: asset,
                    onTap: () => selectingAudio && mediaTab == 1
                        ? _toggleAudioSelection(asset)
                        : _openDeviceAsset(asset),
                    isSelected: selectedAudioIds.contains(asset.id),
                    onSelect: mediaTab == 1 && selectingAudio
                        ? () => _toggleAudioSelection(asset)
                        : null,
                  );
                },
              );
            },
          ),
        ),
      ],

    );
  }

  Widget _buildDownloads() {
    if (widget.downloads.isEmpty) {
      return const EmptyTab(
        icon: Icons.download_done,
        title: 'No completed downloads',
        message: 'Completed downloads will appear here.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: widget.downloads.length,
      itemBuilder: (context, index) {
        final item = widget.downloads[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Icon(
              item.kind == 'Audio' ? Icons.audiotrack : Icons.video_file,
            ),
            title: Text(item.name),
            subtitle: Text(item.kind),
            trailing: IconButton(
              icon: const Icon(Icons.play_arrow),
              onPressed: () => _openDownloaded(item),
            ),
            onTap: () => _openDownloaded(item),
          ),
        );
      },
    );
  }
}class _DeviceMediaTile extends StatelessWidget {
  const _DeviceMediaTile({
    required this.asset,
    required this.onTap,
    this.isSelected = false,
    this.onSelect,
  });

  final AssetEntity asset;
  final VoidCallback onTap;
  final bool isSelected;
  final VoidCallback? onSelect;

  String _duration(int seconds) {
    final d = Duration(seconds: seconds);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:'
          '${m.toString().padLeft(2, '0')}:'
          '${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final title = asset.title ?? 'Untitled media';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: SizedBox(
          width: 58,
          height: 58,
          child: asset.type == AssetType.video
              ? FutureBuilder<Uint8List?>(
                  future: asset.thumbnailDataWithSize(
                    const ThumbnailSize(180, 180),
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.data == null) {
                      return const ColoredBox(
                        color: Color(0xFF292B3A),
                        child: Icon(
                          Icons.video_file,
                          color: Colors.white,
                        ),
                      );
                    }
                    return Image.memory(
                      snapshot.data!,
                      fit: BoxFit.cover,
                    );
                  },
                )
              : const CircleAvatar(child: Icon(Icons.music_note)),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          asset.type == AssetType.video
              ? 'Video • ${_duration(asset.duration)}'
              : 'Audio • ${_duration(asset.duration)}',
        ),
        trailing: onSelect != null
            ? Checkbox(
                value: isSelected,
                onChanged: (_) => onSelect!(),
              )
            : const Icon(Icons.play_arrow),
        onTap: onTap,
      ),
    );
  }
}

  class SettingsTab extends StatelessWidget {
  const SettingsTab({
    super.key,
    required this.darkMode,
    required this.lightStyle,
    required this.onDarkModeChanged,
    required this.onLightStyleChanged,
    required this.maxConcurrentDownloads,
    required this.onMaxConcurrentDownloadsChanged,
    required this.wifiOnly,
    required this.onWifiOnlyChanged,
    required this.notificationsEnabled,
    required this.onNotificationsChanged,
    required this.autoPlayEnabled,
    required this.onAutoPlayChanged,
    required this.onGoogleSignIn,
    required this.onClearSearchHistory,
    required this.downloads,
    required this.onDeleteDownload,
  });

  final bool darkMode;
  final String lightStyle;
  final ValueChanged<bool> onDarkModeChanged;
  final ValueChanged<String> onLightStyleChanged;
  final int maxConcurrentDownloads;
  final ValueChanged<int> onMaxConcurrentDownloadsChanged;
  final bool wifiOnly;
  final ValueChanged<bool> onWifiOnlyChanged;
  final bool notificationsEnabled;
  final ValueChanged<bool> onNotificationsChanged;
  final bool autoPlayEnabled;
  final ValueChanged<bool> onAutoPlayChanged;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onClearSearchHistory;
  final List<DownloadItem> downloads;
  final Future<void> Function(DownloadItem) onDeleteDownload;

  Future<int> _calculateDownloadedBytes() async {
    var total = 0;
    for (final item in downloads.where((entry) => entry.status == 'Completed')) {
      final file = File(item.path);
      if (await file.exists()) total += await file.length();
    }
    return total;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Settings',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),

        // 1. ACCOUNT
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Account'),
            
            children: [
              StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, snapshot) {
                  final user = snapshot.data;

                  if (user == null) {
                    return const ListTile(
                      leading: CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text('Sign In / Create Account'),
                      subtitle: Text('Sign in to manage your account'),
                    );
                  }

                  return Column(
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          backgroundImage: user.photoURL != null
                              ? NetworkImage(user.photoURL!)
                              : null,
                          child: user.photoURL == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Text(user.displayName ?? 'User'),
                        subtitle: Text(user.email ?? ''),
                        trailing: IconButton(
                          tooltip: 'Sign out',
                          icon: const Icon(Icons.logout),
                          onPressed: () async {
                            await FirebaseAuth.instance.signOut();
                            await GoogleSignIn.instance.signOut();
                          },
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Account Details'),
                        subtitle: const Text('View your profile information'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Account Details'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Name: ${user.displayName ?? 'Not set'}'),
                                  const SizedBox(height: 8),
                                  Text('Email: ${user.email ?? 'Not available'}'),
                                  const SizedBox(height: 8),
                                  Text('Email verified: ${user.emailVerified ? 'Yes' : 'No'}'),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.manage_accounts_outlined),
                        title: const Text('Manage Account'),
                        subtitle: const Text('View sign-in and security information'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          final providers = user.providerData
                              .map((provider) => provider.providerId)
                              .toSet()
                              .join(', ');
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Manage Account'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Sign-in method: ${providers.isEmpty ? 'Unknown' : providers}'),
                                  const SizedBox(height: 8),
                                  Text('Account ID: ${user.uid}'),
                                  const SizedBox(height: 8),
                                  const Text('Your account is securely managed by Firebase.'),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
                            StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, snapshot) {
                  if (snapshot.data != null) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        OutlinedButton.icon(
                          onPressed: onGoogleSignIn,
                          icon: Image.asset(
                            'assets/images/g-logo.png',
                            width: 24,
                            height: 24,
                          ),
                          label: const Text('Continue with Google'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) =>
                                  const EmailAuthDialog(),
                            );
                          },
                          icon: const Icon(Icons.email_outlined),
                          label: const Text('Continue with Email'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),

        // 2. APPEARANCE
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Appearance'),
            
            children: [
              SwitchListTile(
                title: const Text('Dark mode'),
                subtitle: const Text(
                  'Use the premium dark appearance',
                ),
                value: darkMode,
                onChanged: onDarkModeChanged,
              ),
              const Divider(),
              const ListTile(
                title: Text('Light theme styles'),
                subtitle: Text('Choose a style for light mode'),
              ),
              for (final style in ['Classic', 'Minimal', 'Ocean'])
                RadioListTile<String>(
                  title: Text(style),
                  value: style,
                  groupValue: lightStyle,
                  onChanged: (value) {
                    if (value != null) {
                      onLightStyleChanged(value);
                    }
                  },
                ),
            ],
          ),
        ),

        // 3. DOWNLOAD SETTINGS
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Download Settings'),
            
            children: [
              ListTile(
                title: const Text('Simultaneous downloads'),
                subtitle: const Text(
                  'Maximum 5 downloads at a time',
                ),
                trailing: DropdownButton<int>(
                  value: maxConcurrentDownloads,
                  items: List.generate(
                    5,
                    (index) => DropdownMenuItem<int>(
                      value: index + 1,
                      child: Text('${index + 1}'),
                    ),
                  ),
                  onChanged: (value) {
                    if (value != null) {
                      onMaxConcurrentDownloadsChanged(value);
                    }
                  },
                ),
              ),
              SwitchListTile(
                title: const Text('Wi-Fi Only'),
                subtitle: Text(
                  wifiOnly
                      ? 'Downloads only on Wi-Fi'
                      : 'Mobile data is allowed',
                ),
                value: wifiOnly,
                onChanged: onWifiOnlyChanged,
              ),
            ],
          ),
        ),

        // 4. GENERAL SETTINGS
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('General Settings'),
           
            children: [
              SwitchListTile(
                title: const Text('Notifications'),
                subtitle: const Text('Enable app notifications'),
                value: notificationsEnabled,
                onChanged: onNotificationsChanged,
              ),
              SwitchListTile(
                title: const Text('Auto-play'),
                subtitle: const Text('Automatically play videos'),
                value: autoPlayEnabled,
                onChanged: onAutoPlayChanged,
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Clear Search History'),
                subtitle: const Text(
                  'Remove saved recent searches',
                ),
                trailing: const Icon(Icons.delete_outline),
                onTap: onClearSearchHistory,
              ),
            ],
          ),
        ),

        // 5. STORAGE
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.storage_outlined),
            title: const Text('Storage'),
            children: [
              StorageSettingsPanel(
                downloads: downloads,
                onDeleteDownload: onDeleteDownload,
              ),
            ],
          ),
        ),

        // 6. ABOUT
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About'),
            
            children: [
              const ListTile(
                leading: Icon(Icons.ondemand_video_outlined),
                title: Text('VideoHub Pro'),
                subtitle: Text('Your personal media browsing and download manager'),
              ),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('App version'),
                subtitle: Text('Version 1.0.0 • Build 2'),
              ),
              const ListTile(
                leading: Icon(Icons.play_circle_outline),
                title: Text('Media experience'),
                subtitle: Text(
                  'Browse and play supported videos, manage your downloads, '
                  'and organize your media in one place.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.download_done_outlined),
                title: Text('Downloads'),
                subtitle: Text(
                  'Downloaded files are managed in your device storage. '
                  'Only download content you own or are authorized to save.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.palette_outlined),
                title: Text('Personalization'),
                subtitle: Text(
                  'Choose dark mode or one of the available light theme styles.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.security_outlined),
                title: Text('Account and privacy'),
                subtitle: Text(
                  'Sign-in is handled securely through Firebase Authentication. '
                  'Review app permissions and account settings on your device.',
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Text(
                  'VideoHub Pro • Made for your media experience',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
      
class StorageSettingsPanel extends StatefulWidget {
  const StorageSettingsPanel({
    super.key,
    required this.downloads,
    required this.onDeleteDownload,
  });

  final List<DownloadItem> downloads;
  final Future<void> Function(DownloadItem) onDeleteDownload;

  @override
  State<StorageSettingsPanel> createState() => _StorageSettingsPanelState();
}

class _StorageSettingsPanelState extends State<StorageSettingsPanel> {
  final Set<String> selectedPaths = {};
  bool largestFirst = false;
  int refreshKey = 0;
  String? selectedFolderUri;

  @override
  void initState() {
    super.initState();
    _loadSelectedFolder();
  }

  Future<void> _loadSelectedFolder() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => selectedFolderUri = prefs.getString('customDownloadTreeUri'));
  }

  Future<void> _chooseDownloadFolder() async {
    try {
      final uri = await downloadStorageChannel.invokeMethod<String>('chooseDownloadFolder');
      if (uri == null || uri.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('customDownloadTreeUri', uri);
      if (!mounted) return;
      setState(() => selectedFolderUri = uri);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Download folder updated for new downloads.')),
      );
    } on PlatformException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not select folder.')),
      );
    }
  }

  Future<void> _resetDownloadFolder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('customDownloadTreeUri');
    if (!mounted) return;
    setState(() => selectedFolderUri = null);
  }

  Future<int> _fileSize(DownloadItem item) async {
    final file = File(item.path);
    if (!await file.exists()) return 0;
    return await file.length();
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _deleteSelected(List<DownloadItem> completed) async {
    final targets = completed
        .where((item) => selectedPaths.contains(item.path))
        .toList();
    if (targets.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete selected downloads?'),
        content: Text('Delete ${targets.length} selected file(s) from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final item in targets) {
      await widget.onDeleteDownload(item);
    }
    if (!mounted) return;
    setState(() {
      selectedPaths.clear();
      refreshKey++;
    });
  }

  Future<void> _clearAll(List<DownloadItem> completed) async {
    if (completed.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear all downloads?'),
        content: Text('Delete all ${completed.length} completed downloaded file(s)? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final item in completed) {
      await widget.onDeleteDownload(item);
    }
    if (!mounted) return;
    setState(() {
      selectedPaths.clear();
      refreshKey++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final completed = widget.downloads
        .where((item) => item.status == 'Completed')
        .toList();

    return FutureBuilder<List<int>>(
      key: ValueKey(refreshKey),
      future: Future.wait(completed.map(_fileSize)),
      builder: (context, snapshot) {
        final sizes = snapshot.data ?? List<int>.filled(completed.length, 0);
        final totalBytes = sizes.fold<int>(0, (sum, size) => sum + size);
        final indexed = List.generate(completed.length, (index) => index);
        if (largestFirst && snapshot.hasData) {
          indexed.sort((a, b) => sizes[b].compareTo(sizes[a]));
        }

        return Column(
          children: [
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: const Text('Download location'),
              subtitle: Text(
                selectedFolderUri == null
                    ? 'Internal Storage/Download/VideoHub Pro'
                    : 'Custom folder selected',
              ),
              trailing: TextButton(
                onPressed: _chooseDownloadFolder,
                child: const Text('Change'),
              ),
            ),
            if (selectedFolderUri != null)
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Use default folder'),
                subtitle: const Text('Download/VideoHub Pro'),
                onTap: _resetDownloadFolder,
              ),
            ListTile(
              leading: const Icon(Icons.phone_android),
              title: const Text('Downloaded files'),
              subtitle: Text(
                snapshot.connectionState == ConnectionState.waiting
                    ? 'Calculating storage…'
                    : '${completed.length} files • ${_formatBytes(totalBytes)} used',
              ),
              trailing: IconButton(
                tooltip: 'Refresh storage',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() => refreshKey++),
              ),
            ),
            if (completed.isNotEmpty) ...[
              ListTile(
                leading: const Icon(Icons.sort),
                title: const Text('Sort by largest file'),
                trailing: Switch(
                  value: largestFirst,
                  onChanged: (value) => setState(() => largestFirst = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() {
                        if (selectedPaths.length == completed.length) {
                          selectedPaths.clear();
                        } else {
                          selectedPaths
                            ..clear()
                            ..addAll(completed.map((item) => item.path));
                        }
                      }),
                      child: Text(
                        selectedPaths.length == completed.length
                            ? 'Deselect all'
                            : 'Select all',
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: selectedPaths.isEmpty
                          ? null
                          : () => _deleteSelected(completed),
                      icon: const Icon(Icons.delete_outline),
                      label: Text('Delete selected (${selectedPaths.length})'),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined),
                title: const Text('Clear all downloads'),
                subtitle: const Text('Delete every completed download'),
                onTap: () => _clearAll(completed),
              ),
            ],
            if (completed.isEmpty)
              const ListTile(
                leading: Icon(Icons.folder_open_outlined),
                title: Text('No completed downloads'),
                subtitle: Text('Your downloaded media will appear here.'),
              ),
            for (final index in indexed)
              CheckboxListTile(
                value: selectedPaths.contains(completed[index].path),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    selectedPaths.add(completed[index].path);
                  } else {
                    selectedPaths.remove(completed[index].path);
                  }
                }),
                secondary: const Icon(Icons.insert_drive_file_outlined),
                title: Text(
                  completed[index].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  snapshot.hasData
                      ? _formatBytes(sizes[index])
                      : 'Checking file size…',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
          ],
        );
      },
    );
  }
}

class EmailAuthDialog extends StatefulWidget {
  const EmailAuthDialog({super.key});

  @override
  State<EmailAuthDialog> createState() =>
      _EmailAuthDialogState();
}

class _EmailAuthDialogState extends State<EmailAuthDialog> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isCreateAccount = false;
  bool isLoading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter email and password.'),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      if (isCreateAccount) {
        await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Authentication failed.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your email address first.'),
        ),
      );
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset email sent.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Could not send reset email.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        isCreateAccount ? 'Create Account' : 'Email Sign In',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
            if (!isCreateAccount)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: isLoading ? null : resetPassword,
                  child: const Text('Forgot Password?'),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isLoading ? null : submit,
                child: isLoading
                    ? const CircularProgressIndicator()
                    : Text(
                        isCreateAccount
                            ? 'Create Account'
                            : 'Sign In',
                      ),
              ),
            ),
            TextButton(
              onPressed: isLoading
                  ? null
                  : () {
                      setState(() {
                        isCreateAccount = !isCreateAccount;
                      });
                    },
              child: Text(
                isCreateAccount
                    ? 'Already have an account? Sign In'
                    : 'Create a new account',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FeatureTile extends StatelessWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(subtitle),
        ),
      );
}

class EmptyTab extends StatelessWidget {
  const EmptyTab({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 62, color: Colors.grey),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              if (action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      );
}
class ClipsTab extends StatefulWidget {
  const ClipsTab({
    super.key,
    required this.videos,
    required this.onVideoTap,
    this.onLoadMore,
  });

  final List<Map<String, String>> videos;
  final Future<void> Function(String) onVideoTap;
  final Future<void> Function()? onLoadMore;

  @override
  State<ClipsTab> createState() => _ClipsTabState();
}
  



class _ClipsTabState extends State<ClipsTab>
    with SingleTickerProviderStateMixin {
  late TabController tabController;

  final List<String> categories = [
    'All',
    'Entertainment',
    'Music',
    'Comedy',
    'Sports',
    'Education',
  ];

  String selectedCategory = 'All';
  String selectedPlatform = 'YouTube';
int _durationSeconds(String value) {
  final match = RegExp(
    r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
  ).firstMatch(value);

  if (match == null) return 999999;

  final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
  final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
  final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;

  return hours * 3600 + minutes * 60 + seconds;
}

List<Map<String, String>> get shortVideos {
  return widget.videos.where((video) {
    return _durationSeconds(video['duration'] ?? '') <= 180;
  }).toList();
}
  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    tabController.dispose();
    super.dispose();
  }
Widget _platformButton(
  String name,
  IconData icon,
) {
  final bool isSelected = selectedPlatform == name;

  return InkWell(
    onTap: () {
      setState(() {
        selectedPlatform = name;
        tabController.animateTo(0);
      });
    },
    borderRadius: BorderRadius.circular(12),
    child: Container(
      width: 145,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.grey.shade300,
          width: isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 34),
          const SizedBox(height: 8),
          Text(name),
        ],
      ),
    ),
  );
}
  Widget emptyClips(String title, String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.video_collection_outlined,
            size: 65,
            color: Colors.grey,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Clips',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.search),
              ),
            ],
          ),
        ),
        SizedBox(
  height: 100,
  child: ListView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    children: [
  _platformButton('YouTube', Icons.play_circle_fill),
  _platformButton('Facebook', Icons.facebook),
  _platformButton('Instagram', Icons.camera_alt),
  _platformButton('Google', Icons.language),
  _platformButton('Dailymotion', Icons.ondemand_video),
  _platformButton('TikTok', Icons.music_video),
],
  ),
),TabBar(
          controller: tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'For You'),
            Tab(text: 'Following'),
            Tab(text: 'Trending'),
            Tab(text: 'Categories'),
            Tab(text: 'Saved'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              ListView.builder(
  padding: const EdgeInsets.all(12),
  itemCount: shortVideos.isEmpty ? 1 : shortVideos.length,
  itemBuilder: (context, index) {
    if (shortVideos.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text('No short videos available'),
        ),
      );
    }

    final video = shortVideos[index];;

        return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          SizedBox(
            width: 90,
            height: 160,
            child: Image.network(
              video['thumbnail'] ?? '',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.video_library, size: 45),
            ),
          ),
          Expanded(
            child: ListTile(
              title: Text(
                video['title'] ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(video['channel'] ?? ''),
              onTap: () =>
                  widget.onVideoTap(video['id'] ?? ''),
            ),
          ),
        ],
      ),
    );
    
  },
),
              emptyClips(
                'Following',
                'Videos from followed creators will appear here.',
              ),
              emptyClips(
                'Trending',
                'Popular clips will appear here.',
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Explore Categories',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  
Wrap(
  spacing: 10,
  runSpacing: 10,
  children: categories.map((category) {
    final icons = {
      'All': Icons.apps,
      'Entertainment': Icons.movie_outlined,
      'Music': Icons.music_note,
      'Comedy': Icons.sentiment_very_satisfied,
      'Sports': Icons.sports,
      'Education': Icons.school_outlined,
    };

    return ChoiceChip(
      avatar: Icon(
        icons[category] ?? Icons.video_library,
        size: 18,
      ),
      label: Text(category),
      selected: selectedCategory == category,
      onSelected: (selected) {
        if (!selected) return;
        setState(() {
          selectedCategory = category;
        });
      },
    );
  }).toList(),
),

                  const SizedBox(height: 24),
                  emptyClips(
                    selectedCategory,
                    'Clips from this category will appear here.',
                  ),
                ],
              ),
              emptyClips(
                'Saved Clips',
                'Your saved clips will appear here.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}


class MusicPlayerScreen extends StatefulWidget {
  const MusicPlayerScreen({
    super.key,
    required this.files,
    required this.titles,
    this.initialIndex = 0,
    this.temporaryPreview = false,
  });

  final List<File> files;
  final List<String> titles;
  final int initialIndex;
  final bool temporaryPreview;

  @override
  State<MusicPlayerScreen> createState() => _MusicPlayerScreenState();
}

class _MusicPlayerScreenState extends State<MusicPlayerScreen> {
  late final ja.AudioPlayer player;
  bool loading = true;
  String? errorMessage;
  bool shuffleEnabled = false;
  ja.LoopMode loopMode = ja.LoopMode.off;
  double playbackSpeed = 1.0;
  double playerVolume = 1.0;
  double lastAudibleVolume = 1.0;
  Timer? sleepTimer;
  int? sleepTimerMinutes;

  @override
  void initState() {
    super.initState();
    player = ja.AudioPlayer();
    _loadPlaylist();
  }

  Future<void> _loadPlaylist() async {
    try {
      final sources = <ja.AudioSource>[];
      for (var i = 0; i < widget.files.length; i++) {
        final file = widget.files[i];
        if (!await file.exists()) continue;
        final title = i < widget.titles.length ? widget.titles[i] : file.uri.pathSegments.last;
        sources.add(ja.AudioSource.file(
          file.path,
          tag: MediaItem(
            id: file.path,
            title: title,
            album: 'VideoHub Pro',
          ),
        ));
      }
      if (sources.isEmpty) {
        throw Exception('Audio file is not available.');
      }
      await player.setAudioSources(
        sources,
        initialIndex: widget.initialIndex.clamp(0, sources.length - 1),
      );
      final prefs = await SharedPreferences.getInstance();
      final savedLoopMode = switch (prefs.getString('musicPlayerLoopMode')) {
        'all' => ja.LoopMode.all,
        'one' => ja.LoopMode.one,
        _ => ja.LoopMode.off,
      };
      final savedShuffle = prefs.getBool('musicPlayerShuffle') ?? false;
      final savedVolume = (prefs.getDouble('musicPlayerVolume') ?? 1.0)
          .clamp(0.0, 1.0);
      final savedSpeed = (prefs.getDouble('musicPlayerSpeed') ?? 1.0)
          .clamp(0.25, 3.0);
      await player.setLoopMode(savedLoopMode);
      await player.setShuffleModeEnabled(savedShuffle);
      await player.setVolume(savedVolume);
      await player.setSpeed(savedSpeed);
      if (!mounted) return;
      setState(() {
        loopMode = savedLoopMode;
        shuffleEnabled = savedShuffle;
        playerVolume = savedVolume;
        playbackSpeed = savedSpeed;
        if (savedVolume > 0) lastAudibleVolume = savedVolume;
        loading = false;
      });
      unawaited(player.play());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        loading = false;
        errorMessage = 'Could not play this audio: $error';
      });
    }
  }

  Future<void> _showTrackInfo() async {
    final index = player.currentIndex ?? 0;
    if (index < 0 || index >= widget.files.length) return;
    final file = widget.files[index];
    final title = index < widget.titles.length
        ? widget.titles[index]
        : file.uri.pathSegments.last;
    String fileSize = 'Unavailable';
    String modified = 'Unavailable';
    try {
      final stat = await file.stat();
      fileSize = stat.size < 1024 * 1024
          ? '${(stat.size / 1024).toStringAsFixed(1)} KB'
          : '${(stat.size / (1024 * 1024)).toStringAsFixed(2)} MB';
      modified = stat.modified.toLocal().toString();
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Track information',
                  style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(sheetContext).textTheme.titleMedium),
              const SizedBox(height: 12),
              _infoRow('File name', file.uri.pathSegments.last),
              _infoRow('File size', fileSize),
              _infoRow('Location', file.parent.path),
              _infoRow('Last modified', modified),
              _infoRow('Duration', player.duration == null
                  ? 'Unavailable'
                  : _time(player.duration!)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 104, child: Text(label,
              style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _showQueue() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.65,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('Playing queue',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    Text('${widget.files.length} tracks'),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: StreamBuilder<ja.SequenceState?>(
                  stream: player.sequenceStateStream,
                  builder: (context, snapshot) {
                    final currentIndex = snapshot.data?.currentIndex ?? 0;
                    return ListView.builder(
                      itemCount: widget.files.length,
                      itemBuilder: (context, index) {
                        final trackTitle = index < widget.titles.length
                            ? widget.titles[index]
                            : widget.files[index].uri.pathSegments.last;
                        final isCurrent = index == currentIndex;
                        return ListTile(
                          leading: Icon(
                            isCurrent ? Icons.equalizer : Icons.music_note,
                            color: isCurrent ? Theme.of(context).colorScheme.primary : null,
                          ),
                          title: Text(trackTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: isCurrent ? const Text('Now playing') : null,
                          trailing: isCurrent ? const Icon(Icons.volume_up) : null,
                          onTap: () {
                            player.seek(Duration.zero, index: index);
                            Navigator.of(sheetContext).pop();
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseCustomSleepTimer() async {
    final controller = TextEditingController();
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Custom sleep timer'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Minutes',
            hintText: 'Enter 1–180',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 1 || value > 180) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Start timer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (minutes != null && mounted) _setSleepTimer(minutes);
  }

  void _setSleepTimer(int minutes) {
    sleepTimer?.cancel();
    if (minutes == 0) {
      if (mounted) setState(() => sleepTimerMinutes = null);
      return;
    }
    setState(() => sleepTimerMinutes = minutes);
    sleepTimer = Timer(Duration(minutes: minutes), () async {
      await player.pause();
      if (mounted) setState(() => sleepTimerMinutes = null);
    });
  }

  void _seekBy(Duration offset) {
    final duration = player.duration;
    final target = player.position + offset;
    final bounded = target < Duration.zero
        ? Duration.zero
        : duration != null && target > duration
            ? duration
            : target;
    player.seek(bounded);
  }

  Future<void> _setPlayerVolume(double volume) async {
    await player.setVolume(volume);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('musicPlayerVolume', volume);
    if (mounted) {
      setState(() {
        playerVolume = volume;
        if (volume > 0) lastAudibleVolume = volume;
      });
    }
  }

  Future<void> _toggleMute() async {
    if (playerVolume > 0) {
      lastAudibleVolume = playerVolume;
      await _setPlayerVolume(0);
    } else {
      await _setPlayerVolume(lastAudibleVolume > 0 ? lastAudibleVolume : 1.0);
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    await player.setSpeed(speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('musicPlayerSpeed', speed);
    if (mounted) setState(() => playbackSpeed = speed);
  }

  Future<void> _toggleShuffle() async {
    final value = !shuffleEnabled;
    await player.setShuffleModeEnabled(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('musicPlayerShuffle', value);
    if (mounted) setState(() => shuffleEnabled = value);
  }

  Future<void> _cycleRepeat() async {
    final next = switch (loopMode) {
      ja.LoopMode.off => ja.LoopMode.all,
      ja.LoopMode.all => ja.LoopMode.one,
      ja.LoopMode.one => ja.LoopMode.off,
    };
    await player.setLoopMode(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('musicPlayerLoopMode', switch (next) {
      ja.LoopMode.all => 'all',
      ja.LoopMode.one => 'one',
      ja.LoopMode.off => 'off',
    });
    if (mounted) setState(() => loopMode = next);
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = value.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  Future<void> _disposePlayer() async {
    sleepTimer?.cancel();
    await player.dispose();
    if (widget.temporaryPreview) {
      for (final file in widget.files) {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    unawaited(_disposePlayer());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.titles.isNotEmpty ? widget.titles.first : 'Now Playing';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Music Player'),
        actions: [
          IconButton(
            tooltip: 'Track information',
            onPressed: loading || errorMessage != null ? null : _showTrackInfo,
            icon: const Icon(Icons.info_outline),
          ),
          PopupMenuButton<int>(
            tooltip: sleepTimerMinutes == null
                ? 'Sleep timer'
                : 'Sleep timer: ${sleepTimerMinutes} min',
            onSelected: (minutes) {
              if (minutes == -1) {
                _chooseCustomSleepTimer();
              } else {
                _setSleepTimer(minutes);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<int>(value: 0, child: Text('Cancel sleep timer')),
              const PopupMenuItem<int>(value: -1, child: Text('Custom minutes…')),
              const PopupMenuDivider(),
              for (final minutes in [15, 30, 45, 60])
                PopupMenuItem<int>(value: minutes, child: Text('$minutes minutes')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                Icons.bedtime_outlined,
                color: sleepTimerMinutes == null
                    ? null
                    : Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          PopupMenuButton<double>(
            tooltip: 'Playback speed',
            initialValue: playbackSpeed,
            onSelected: _setPlaybackSpeed,
            itemBuilder: (context) => [
              for (final speed in [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0])
                PopupMenuItem<double>(
                  value: speed,
                  child: Row(
                    children: [
                      if (playbackSpeed == speed)
                        const Icon(Icons.check, size: 18)
                      else
                        const SizedBox(width: 18),
                      const SizedBox(width: 8),
                      Text('${speed}x'),
                    ],
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(child: Text('${playbackSpeed}x')),
            ),
          ),
          if (widget.files.length > 1)
            IconButton(
              tooltip: 'Show playing queue',
              onPressed: _showQueue,
              icon: const Icon(Icons.queue_music),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : errorMessage != null
                  ? Center(child: Text(errorMessage!, textAlign: TextAlign.center))
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF25213F), Color(0xFF6558E8)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Icon(Icons.music_note_rounded,
                              size: 112, color: Colors.white),
                        ),
                        const SizedBox(height: 28),
                        StreamBuilder<ja.SequenceState?>(
                          stream: player.sequenceStateStream,
                          builder: (context, snapshot) {
                            final index = snapshot.data?.currentIndex ?? 0;
                            final currentTitle = index < widget.titles.length
                                ? widget.titles[index]
                                : title;
                            return Text(
                              currentTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge,
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        StreamBuilder<Duration>(
                          stream: player.positionStream,
                          builder: (context, positionSnapshot) {
                            final position = positionSnapshot.data ?? Duration.zero;
                            return StreamBuilder<Duration?>(
                              stream: player.durationStream,
                              builder: (context, durationSnapshot) {
                                final duration = durationSnapshot.data ?? Duration.zero;
                                final max = duration.inMilliseconds > 0
                                    ? duration.inMilliseconds.toDouble()
                                    : 1.0;
                                final value = position.inMilliseconds
                                    .toDouble()
                                    .clamp(0.0, max);
                                return Column(
                                  children: [
                                    Slider(
                                      value: value,
                                      max: max,
                                      onChanged: duration == Duration.zero
                                          ? null
                                          : (v) => player.seek(
                                              Duration(milliseconds: v.round())),
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(_time(position)),
                                        Text(_time(duration)),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Rewind 10 seconds',
                              onPressed: () => _seekBy(const Duration(seconds: -10)),
                              icon: const Icon(Icons.replay_10),
                            ),
                            const Text('10 sec'),
                            IconButton(
                              tooltip: 'Forward 10 seconds',
                              onPressed: () => _seekBy(const Duration(seconds: 10)),
                              icon: const Icon(Icons.forward_10),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Shuffle',
                              onPressed: _toggleShuffle,
                              color: shuffleEnabled
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                              icon: const Icon(Icons.shuffle),
                            ),
                            IconButton(
                              tooltip: 'Previous',
                              onPressed: widget.files.length > 1
                                  ? player.seekToPrevious
                                  : null,
                              icon: const Icon(Icons.skip_previous_rounded, size: 38),
                            ),
                            StreamBuilder<ja.PlayerState>(
                              stream: player.playerStateStream,
                              builder: (context, snapshot) {
                                final playing = snapshot.data?.playing ?? false;
                                final processing = snapshot.data?.processingState;
                                if (processing == ja.ProcessingState.loading ||
                                    processing == ja.ProcessingState.buffering) {
                                  return const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 30,
                                      height: 30,
                                      child: CircularProgressIndicator(strokeWidth: 3),
                                    ),
                                  );
                                }
                                return IconButton.filled(
                                  tooltip: playing ? 'Pause' : 'Play',
                                  iconSize: 42,
                                  onPressed: playing ? player.pause : player.play,
                                  icon: Icon(playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Next',
                              onPressed: widget.files.length > 1
                                  ? player.seekToNext
                                  : null,
                              icon: const Icon(Icons.skip_next_rounded, size: 38),
                            ),
                            IconButton(
                              tooltip: 'Repeat',
                              onPressed: _cycleRepeat,
                              color: loopMode == ja.LoopMode.off
                                  ? null
                                  : Theme.of(context).colorScheme.primary,
                              icon: Icon(loopMode == ja.LoopMode.one
                                  ? Icons.repeat_one
                                  : Icons.repeat),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            IconButton(
                              tooltip: playerVolume == 0 ? 'Unmute' : 'Mute',
                              onPressed: _toggleMute,
                              icon: Icon(playerVolume == 0
                                  ? Icons.volume_off
                                  : Icons.volume_down),
                            ),
                            Expanded(
                              child: Slider(
                                value: playerVolume,
                                min: 0,
                                max: 1,
                                divisions: 20,
                                onChanged: _setPlayerVolume,
                              ),
                            ),
                            const Icon(Icons.volume_up, size: 20),
                          ],
                        ),
                        StreamBuilder<ja.SequenceState?>(
                          stream: player.sequenceStateStream,
                          builder: (context, snapshot) {
                            final currentIndex = snapshot.data?.currentIndex ?? 0;
                            return Text(
                              widget.files.length > 1
                                  ? 'Track ${currentIndex + 1} of ${widget.files.length} • Playlist'
                                  : 'VideoHub Pro • Local audio',
                              style: Theme.of(context).textTheme.bodySmall,
                            );
                          },
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.file, required this.title});
  final File file;
  final String title;
  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final VideoPlayerController controller;
  bool ready = false, failed = false, controlsVisible = true, fullscreen = false;
  double playbackSpeed = 1.0, volume = 1.0;
  List<Map<String, dynamic>> subtitles = [];

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.file(widget.file);
    controller.addListener(_refresh);
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSpeed = prefs.getDouble('video_playback_speed') ?? 1.0;
      if (!mounted) return;
      playbackSpeed = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].contains(savedSpeed)
          ? savedSpeed
          : 1.0;
      await controller.initialize();
      if (!mounted) return;
      await controller.setVolume(volume);
      await controller.setPlaybackSpeed(playbackSpeed);
      setState(() => ready = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    setState(() => playbackSpeed = speed);
    await controller.setPlaybackSpeed(speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('video_playback_speed', speed);
  }

  void _refresh() { if (mounted) setState(() {}); }

  Future<void> _toggleFullscreen() async {
    setState(() => fullscreen = !fullscreen);
    if (fullscreen) {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _loadSubtitles() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['srt'], withData: true);
    if (picked == null || picked.files.single.bytes == null) return;
    final content = utf8.decode(picked.files.single.bytes!, allowMalformed: true);
    final blocks = content.replaceAll('\r', '').split(RegExp(r'\n\s*\n'));
    final parsed = <Map<String, dynamic>>[];
    final pattern = RegExp(r'(\d{2}):(\d{2}):(\d{2})[,\.](\d{3})\s*-->\s*(\d{2}):(\d{2}):(\d{2})[,\.](\d{3})');
    for (final block in blocks) {
      final lines = block.split('\n');
      final index = lines.indexWhere((line) => pattern.hasMatch(line));
      if (index < 0) continue;
      final match = pattern.firstMatch(lines[index]);
      if (match == null) continue;
      int ms(int h, int m, int sec, int milli) => ((h * 3600 + m * 60 + sec) * 1000) + milli;
      parsed.add({
        'start': ms(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!), int.parse(match[4]!)),
        'end': ms(int.parse(match[5]!), int.parse(match[6]!), int.parse(match[7]!), int.parse(match[8]!)),
        'text': lines.skip(index + 1).join('\n').trim(),
      });
    }
    if (mounted) setState(() => subtitles = parsed);
  }

  String get currentSubtitle {
    final now = controller.value.position.inMilliseconds;
    for (final item in subtitles) {
      if (now >= (item['start'] as int) && now <= (item['end'] as int)) return item['text'] as String;
    }
    return '';
  }

  String _time(Duration value) {
    final h = value.inHours;
    final m = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? h.toString() + ':' + m + ':' + sec : m + ':' + sec;
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    final duration = value.duration;
    final position = value.position > duration ? duration : value.position;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: fullscreen ? null : AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [IconButton(tooltip: 'Load subtitles', onPressed: _loadSubtitles, icon: const Icon(Icons.subtitles_outlined))],
      ),
      body: SafeArea(
        child: Center(
          child: failed
              ? const Text('This video could not be played.', style: TextStyle(color: Colors.white))
              : !ready
                  ? const CircularProgressIndicator()
                  : GestureDetector(
                      onTap: () => setState(() => controlsVisible = !controlsVisible),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AspectRatio(aspectRatio: value.aspectRatio > 0 ? value.aspectRatio : 16 / 9, child: VideoPlayer(controller)),
                          if (currentSubtitle.isNotEmpty)
                            Positioned(
                              left: 16, right: 16, bottom: controlsVisible ? 100 : 20,
                              child: IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(6)),
                                  child: Text(currentSubtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17)),
                                ),
                              ),
                            ),
                          if (controlsVisible)
                            Positioned.fill(
                              child: ColoredBox(
                                color: Colors.black.withValues(alpha: 0.16),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Align(alignment: Alignment.topRight, child: IconButton(color: Colors.white, onPressed: _loadSubtitles, icon: const Icon(Icons.subtitles))),
                                    IconButton.filled(
                                      iconSize: 44,
                                      onPressed: () => value.isPlaying ? controller.pause() : controller.play(),
                                      icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            children: [
                                              Text(_time(position), style: const TextStyle(color: Colors.white)),
                                              Expanded(
                                                child: Slider(
                                                  min: 0,
                                                  max: duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1,
                                                  value: position.inMilliseconds.clamp(0, duration.inMilliseconds > 0 ? duration.inMilliseconds : 1).toDouble(),
                                                  onChanged: (v) => controller.seekTo(Duration(milliseconds: v.round())),
                                                ),
                                              ),
                                              Text(_time(duration), style: const TextStyle(color: Colors.white)),
                                            ],
                                          ),
                                          Row(
                                            children: [
                                              IconButton(
                                                color: Colors.white,
                                                tooltip: volume > 0 ? 'Mute' : 'Unmute',
                                                onPressed: () {
                                                  final next = volume > 0 ? 0.0 : 1.0;
                                                  setState(() => volume = next);
                                                  controller.setVolume(next);
                                                },
                                                icon: Icon(volume > 0 ? Icons.volume_up : Icons.volume_off),
                                              ),
                                              SizedBox(
                                                width: 92,
                                                child: Slider(
                                                  min: 0,
                                                  max: 1,
                                                  value: volume.clamp(0.0, 1.0),
                                                  onChanged: (next) {
                                                    setState(() => volume = next);
                                                    controller.setVolume(next);
                                                  },
                                                ),
                                              ),
                                              const Spacer(),
                                              PopupMenuButton<double>(
                                                tooltip: 'Playback speed',
                                                initialValue: playbackSpeed,
                                                onSelected: _setPlaybackSpeed,
                                                itemBuilder: (_) => [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                                                    .map((speed) => PopupMenuItem(value: speed, child: Text(speed.toString() + 'x'))
                                                    ).toList(),
                                                child: Padding(padding: const EdgeInsets.all(12), child: Text(playbackSpeed.toString() + 'x', style: const TextStyle(color: Colors.white))),
                                              ),
                                              IconButton(color: Colors.white, tooltip: 'Fullscreen', onPressed: _toggleFullscreen, icon: Icon(fullscreen ? Icons.fullscreen_exit : Icons.fullscreen)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}

, caseSensitive: false)
        .hasMatch(Uri.parse(rawUrl).path);
    if (!pathHasMediaExtension && sourceSuggestedExtension.isNotEmpty) {
      fileName = fileName.replaceFirst(RegExp(r'\\.[^.]+
    if (customName.isNotEmpty) {
      final extension =
          fileName.contains('.') ? '.${fileName.split('.').last}' : '';
      fileName = _safeFileName(customName);
      if (!fileName.contains('.') && extension.isNotEmpty) {
        fileName += extension;
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final uniqueName =
        '${DateTime.now().millisecondsSinceEpoch}_$fileName';
    final item = DownloadItem(
      url: rawUrl,
      name: fileName,
      path: '${dir.path}/$uniqueName',
      kind: _kindFor(fileName),
    );

    if (!mounted) return;
    setState(() {
      items.insert(0, item);
      selectedTab = 3;
      urlController.clear();
      nameController.clear();
    });
    await _saveItems();
    _processQueue();
  }
void _setMaxConcurrentDownloads(int value) {
  setState(() {
    maxConcurrentDownloads = value;
  });
  widget.prefs.setInt('maxConcurrentDownloads', value);
  _processQueue();
}
  Future<void> _setWifiOnly(bool value) async {
  setState(() {
    wifiOnly = value;
  });

  await widget.prefs.setBool('wifiOnly', value);

  if (value && !_hasWifi) {
    for (final item in items) {
      if (item.status == 'Downloading') {
        item.status = 'Queued';
        cancelTokens[item]?.cancel('Waiting for Wi-Fi');
      }
    }

    await _saveItems();
  }

  _processQueue();
  }
 
  Future<void> _setNotificationsEnabled(bool value) async {
    bool permissionGranted = true;

    if (value) {
      final android = notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      permissionGranted =
          await android?.requestNotificationsPermission() ?? true;
    }

    if (!mounted) return;

    setState(() {
      notificationsEnabled = value && permissionGranted;
    });

    await widget.prefs.setBool(
      'notificationsEnabled',
      notificationsEnabled,
    );

    if (value && !permissionGranted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification permission was not granted.'),
        ),
      );
    }
  }


Future<void> _setAutoPlayEnabled(bool value) async {
  setState(() {
    autoPlayEnabled = value;
  });
  await widget.prefs.setBool('autoPlayEnabled', value);
}
  Future<void> _moveQueuedDownload(DownloadItem item, int direction) async {
    if (item.status != 'Queued') return;
    final queuedIndexes = <int>[];
    for (var i = 0; i < items.length; i++) {
      if (items[i].status == 'Queued') queuedIndexes.add(i);
    }
    final currentIndex = queuedIndexes.indexOf(items.indexOf(item));
    final targetIndex = currentIndex + direction;
    if (currentIndex < 0 || targetIndex < 0 || targetIndex >= queuedIndexes.length) return;
    final from = queuedIndexes[currentIndex];
    final to = queuedIndexes[targetIndex];
    setState(() {
      final moved = items.removeAt(from);
      items.insert(to, moved);
    });
    await _saveItems();
    _processQueue();
  }

  void _processQueue() {
  if (processingQueue || !loaded || !networkReady) return;

  if (wifiOnly && !_hasWifi) return;

  processingQueue = true;

  while (activeDownloads < maxConcurrentDownloads) {
    if (wifiOnly && !_hasWifi) break;

    final index = items.indexWhere(
      (item) => item.status == 'Queued',
    );

    if (index == -1) break;

    final item = items[index];

    activeDownloads++;
    item.status = 'Downloading';
    _saveItems();

    _download(item).whenComplete(() {
      activeDownloads--;
      cancelTokens.remove(item);
      processingQueue = false;

      if (mounted) {
        setState(() {});
        _processQueue();
      }
    });
  }

  processingQueue = false;

  if (mounted) setState(() {});
  }
  Future<void> _download(DownloadItem item) async {
    final token = CancelToken();
    final stopwatch = Stopwatch()..start();
    var lastSampleTime = stopwatch.elapsedMilliseconds;
    var lastSampleBytes = 0;
    item.startedAt = DateTime.now();
    item.speedBytesPerSecond = 0;
    cancelTokens[item] = token;
    try {
      final partial = File(item.partialPath);
      var offset = await partial.exists() ? await partial.length() : 0;

      final response = await dio.get<ResponseBody>(
        item.url,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 10),
          headers: {
            'Accept': '*/*',
            if (offset > 0) 'Range': 'bytes=$offset-',
          },
        ),
      );

      final responseContentType =
          (response.headers.value(Headers.contentTypeHeader) ?? '').toLowerCase();
      final responseIsWebPage = responseContentType.contains('text/html') ||
          responseContentType.contains('application/xhtml+xml');
      if (responseIsWebPage) {
        await response.data?.stream.drain<void>();
        throw Exception(
          'The server returned a web page instead of a media file. Download cancelled.',
        );
      }

      final supportsResume = response.statusCode == 206;
      if (offset > 0 && !supportsResume) {
        offset = 0;
        if (await partial.exists()) await partial.delete();
      }

      final contentLength = int.tryParse(
            response.headers.value(Headers.contentLengthHeader) ?? '',
          ) ??
          -1;
      var total = contentLength > 0 ? contentLength + offset : -1;
      item.totalBytes = total;
      item.downloadedBytes = offset;
      final contentRange =
          response.headers.value('content-range') ?? '';
      final rangeMatch = RegExp(r'/(\d+)$').firstMatch(contentRange);
      if (rangeMatch != null) {
        total = int.tryParse(rangeMatch.group(1)!) ?? total;
      }
      item.totalBytes = total;

      final sink = partial.openSync(
        mode: offset > 0 ? FileMode.append : FileMode.write,
      );
      var received = offset;
      try {
        final stream = response.data?.stream;
        if (stream == null) {
          throw Exception('The server returned no file data.');
        }
        await for (final chunk in stream) {
          if (token.isCancelled) break;
          sink.writeFromSync(chunk);
          received += chunk.length;
          item.downloadedBytes = received;
          final nowMs = stopwatch.elapsedMilliseconds;
          final sampleMs = nowMs - lastSampleTime;
          if (sampleMs >= 400) {
            item.speedBytesPerSecond =
                (received - lastSampleBytes) * 1000 / sampleMs;
            lastSampleTime = nowMs;
            lastSampleBytes = received;
          }
          if (total > 0) {
            item.progress = (received / total).clamp(0.0, 1.0);
          }
          if (mounted) setState(() {});
        }
      } finally {
        sink.closeSync();
      }

      if (item.status == 'Paused' || token.isCancelled) {
        await _saveItems();
        return;
      }

      if (total > 0 && received < total) {
        throw Exception('Download ended before the full file was received.');
      }

      final destination = File(item.path);
      if (await destination.exists()) await destination.delete();
      await partial.rename(item.path);
      item.progress = 1;
      item.downloadedBytes = received;
      if (total > 0) item.totalBytes = total;
      item.speedBytesPerSecond = 0;
      item.status = 'Completed';
      item.error = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        final customTreeUri = prefs.getString('customDownloadTreeUri');
        if (customTreeUri != null && customTreeUri.isNotEmpty) {
          item.publicUri = await downloadStorageChannel.invokeMethod<String>(
            'copyToChosenFolder',
            {
              'treeUri': customTreeUri,
              'sourcePath': item.path,
              'fileName': item.name,
              'mimeType': item.kind == 'Audio' ? 'audio/*' : 'video/*',
            },
          );
        } else {
          item.publicUri = await downloadStorageChannel.invokeMethod<String>(
            'copyToPublicDownloads',
            {
              'sourcePath': item.path,
              'fileName': item.name,
              'folder': item.kind == 'Audio' ? 'Music' : 'Videos',
            },
          );
        }
      } on PlatformException catch (e) {
        item.error = 'Saved in app storage; selected folder copy unavailable: ${e.message ?? 'Unknown error'}';
      }
    } on DioException catch (e) {
      if (item.status != 'Paused' && item.status != 'Cancelled' && !CancelToken.isCancel(e)) {
        item.status = 'Failed';
        item.error = e.message ?? 'Download failed';
      }
    } catch (e) {
      if (item.status != 'Paused') {
        item.status = 'Failed';
        item.error = e.toString();
      }
    }
    
    if (notificationsEnabled &&
        (item.status == 'Completed' || item.status == 'Failed')) {
      try {
        await notificationsPlugin.show(
          DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
          item.status == 'Completed'
              ? 'Download complete'
              : 'Download failed',
          item.status == 'Completed'
              ? '${item.name} is ready.'
              : '${item.name}: ${item.error ?? 'Download failed'}',
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'download_updates',
              'Download updates',
              channelDescription:
                  'Download completion and failure alerts',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
          ),
        );
      } catch (_) {}
    }

    stopwatch.stop();
    item.speedBytesPerSecond = 0;
    await _saveItems();
    if (mounted) setState(() {});

  
  }

  Future<void> _pauseItem(DownloadItem item) async {
    if (item.status != 'Downloading') return;
    setState(() => item.status = 'Paused');
    cancelTokens[item]?.cancel('Paused by user');
    await _saveItems();
  }

  Future<void> _resumeItem(DownloadItem item) async {
    if (item.status != 'Paused' && item.status != 'Failed' && item.status != 'Cancelled') return;
    final pending = items
        .where((entry) =>
            entry.status == 'Queued' || entry.status == 'Downloading')
        .length;
    if (pending >= 5) {
      _message('The queue already has 5 active or queued tasks.');
      return;
    }
    setState(() {
      item.status = 'Queued';
      item.error = null;
    });
    await _saveItems();
    _processQueue();
  }

  Future<void> _pauseAllDownloads() async {
    final activeItems = items.where((item) =>
        item.status == 'Downloading' || item.status == 'Queued').toList();
    if (activeItems.isEmpty) return;
    setState(() {
      for (final item in activeItems) {
        item.status = 'Paused';
        cancelTokens[item]?.cancel('Paused all by user');
      }
    });
    await _saveItems();
    if (mounted) _message('All active and queued downloads paused.');
  }

  Future<void> _resumeAllDownloads() async {
    final pending = items.where((item) =>
        item.status == 'Queued' || item.status == 'Downloading').length;
    final availableSlots = 5 - pending;
    if (availableSlots <= 0) {
      _message('The queue already has 5 active or queued tasks.');
      return;
    }
    final pausedItems = items.where((item) => item.status == 'Paused').take(availableSlots).toList();
    if (pausedItems.isEmpty) return;
    setState(() {
      for (final item in pausedItems) {
        item.status = 'Queued';
        item.error = null;
      }
    });
    await _saveItems();
    _processQueue();
    if (mounted) _message('Resumed ' + pausedItems.length.toString() + ' download(s).');
  }

  Future<void> _cancelItem(DownloadItem item) async {
    if (item.status != 'Queued' && item.status != 'Downloading') return;
    setState(() {
      item.status = 'Cancelled';
      item.error = null;
    });
    cancelTokens[item]?.cancel('Cancelled by user');
    await _saveItems();
    if (mounted) _message('Download cancelled. You can retry it from the menu.');
  }

  Future<void> _deleteItem(DownloadItem item) async {
    if (item.status == 'Downloading') {
      _message('Pause this download before deleting it.');
      return;
    }
    if (item.publicUri != null) {
      try {
        await downloadStorageChannel.invokeMethod<bool>(
          'deletePublicDownload', {'uri': item.publicUri},
        );
      } on PlatformException catch (_) {}
    }
    for (final path in [item.path, item.partialPath]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    setState(() => items.remove(item));
    await _saveItems();
  }

  Future<void> _openDownload(DownloadItem item) async {
    if (item.status != 'Completed') return;
    if (item.kind == 'Audio') {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [File(item.path)],
          titles: [item.name],
        ),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: File(item.path), title: item.name),
      ));
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  Future<void> _inspectMediaSource() async {
    final rawUrl = urlController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme) || uri.host.isEmpty) {
      _message('Enter a valid direct media URL first.');
      return;
    }
    if (isCheckingSource) return;
    if (mounted) {
      setState(() {
        isCheckingSource = true;
        sourceInfo = 'Checking source information...';
      });
    }
    try {
      final response = await dio.head<dynamic>(
        rawUrl,
        options: Options(
          followRedirects: true,
          receiveTimeout: const Duration(seconds: 8),
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final statusCode = response.statusCode ?? 0;
      final isUnavailable = statusCode < 200 || statusCode >= 400;
      final contentType = response.headers.value(Headers.contentTypeHeader) ?? 'Unavailable';
      final isWebPage = contentType.toLowerCase().contains('text/html') ||
          contentType.toLowerCase().contains('application/xhtml+xml');
      final normalizedType = contentType.toLowerCase().split(';').first.trim();
      final suggestedExtension = switch (normalizedType) {
        'audio/mpeg' => 'mp3',
        'audio/mp4' => 'm4a',
        'audio/aac' || 'audio/aacp' => 'aac',
        'audio/wav' || 'audio/x-wav' => 'wav',
        'audio/ogg' => 'ogg',
        'audio/flac' || 'audio/x-flac' => 'flac',
        'audio/opus' => 'opus',
        'video/mp4' => 'mp4',
        'video/webm' => 'webm',
        'video/quicktime' => 'mov',
        _ => '',
      };
      final rawLength = response.headers.value(Headers.contentLengthHeader);
      final length = int.tryParse(rawLength ?? '');
      final acceptsRanges = (response.headers.value('accept-ranges') ?? '').toLowerCase() == 'bytes';
      String sizeLabel = 'Unavailable';
      if (length != null && length >= 0) {
        final mb = length / (1024 * 1024);
        sizeLabel = mb >= 1 ? '${mb.toStringAsFixed(2)} MB' : '${(length / 1024).toStringAsFixed(1)} KB';
      }
      final result = isUnavailable
          ? 'Source check failed (HTTP $statusCode). Check the URL or access permission before queueing.'
          : isWebPage
              ? 'This link appears to be a web page, not a direct media file. Use an authorized direct media URL.'
              : 'Estimated file size: $sizeLabel\nMedia type: $contentType\nDetected type: ${normalizedType.startsWith('audio/') ? 'Audio' : normalizedType.startsWith('video/') ? 'Video' : 'Media (unconfirmed)'}\nResume support: ${acceptsRanges ? 'Reported by source' : 'Not reported'}\nQuality: Original source quality (no selectable variants reported).';
      if (mounted && urlController.text.trim() == rawUrl) {
        setState(() {
          sourceInfo = result;
          sourceCheckedUrl = rawUrl;
          sourceIsWebPage = isWebPage;
          sourceIsUnavailable = isUnavailable;
          sourceContentType = normalizedType;
          sourceSuggestedExtension = suggestedExtension;
        });
      }
    } catch (_) {
      if (mounted && urlController.text.trim() == rawUrl) {
        setState(() {
          sourceInfo = 'Source information unavailable. The server may not support HEAD requests. File size and quality options cannot be confirmed before download.';
          sourceCheckedUrl = rawUrl;
          sourceIsWebPage = false;
          sourceIsUnavailable = false;
          sourceContentType = '';
          sourceSuggestedExtension = '';
        });
      }
    } finally {
      if (mounted) setState(() => isCheckingSource = false);
    }
  }

  Future<void> _showAddDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add authorized media download'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlController,
                keyboardType: TextInputType.url,
                onChanged: (_) {
                  setState(() {
                    sourceInfo = 'Source information not checked yet.';
                    sourceCheckedUrl = '';
                    sourceIsWebPage = false;
                    sourceIsUnavailable = false;
                    sourceContentType = '';
                    sourceSuggestedExtension = '';
                  });
                },
                decoration: const InputDecoration(
                  labelText: 'Direct media URL',
                  hintText: 'https://example.com/video.mp4',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'File name (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: isCheckingSource ? null : _inspectMediaSource,
                  icon: isCheckingSource
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.info_outline),
                  label: Text(isCheckingSource ? 'Checking source...' : 'Check source information'),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(sourceInfo, style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Use a direct media file link that you own or are allowed to save. '
                'Protected streaming pages and restricted platform links are not supported. This direct-link downloader uses the source original quality; quality choices and estimated size are unavailable unless the source provides selectable variants or size metadata.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: isCheckingSource || sourceIsWebPage || sourceIsUnavailable ||
                    sourceCheckedUrl != urlController.text.trim()
                ? null
                : () {
                    Navigator.pop(dialogContext);
                    _addDownload();
                  },
            child: const Text('Add to queue'),
          ),
        ],
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    try {
      final GoogleSignInAccount googleUser =
          await GoogleSignIn.instance.authenticate();

      final GoogleSignInAuthentication googleAuth =
          googleUser.authentication;

      final idToken = googleAuth.idToken;

      if (idToken == null) {
        throw Exception('Google ID token is missing.');
      }

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );

      await FirebaseAuth.instance.signInWithCredential(
        credential,
      );

      if (!mounted) return;

      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Signed in as ${FirebaseAuth.instance.currentUser?.email ?? 'Google account'}',
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Firebase sign-in failed.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Google sign-in failed. Please try again.'),
        ),
      );
    }
  }
Future<void> _clearSearchHistory() async {
  await widget.prefs.remove('searchHistory');

  if (!mounted) return;

  setState(() {
    searchHistoryClearVersion++;
  });

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Search history cleared.'),
    ),
  );
}
  @override
  Widget build(BuildContext context) {
    final completed =
        items.where((item) => item.status == 'Completed').toList();
    final pages = [
        HomeTab(
    autoPlayEnabled: autoPlayEnabled,
          searchHistoryClearVersion: searchHistoryClearVersion,
    onExplore: () => setState(() => selectedTab = 1),
    onDownloads: () => setState(() => selectedTab = 3),
    onLibrary: () => setState(() => selectedTab = 3),
  ),
  ExploreTab(onAdd: () => setState(() => selectedTab = 3)),
  const EmptyTab(
    icon: Icons.sports_esports_outlined,
    title: 'Games',
    message: 'The Game Hub is coming soon.',
  ),
  DownloadsTab(
    items: items,
    onOpen: _openDownload,
    onPause: _pauseItem,
    onResume: _resumeItem,
    onCancel: _cancelItem,
    onPauseAll: _pauseAllDownloads,
    onResumeAll: _resumeAllDownloads,
    onDelete: _deleteItem,
    onMoveQueued: _moveQueuedDownload,
    onAdd: _showAddDialog,
  ),
  SettingsTab(
    darkMode: widget.darkMode,
    lightStyle: widget.lightStyle,
    onDarkModeChanged: widget.onDarkModeChanged,
    onLightStyleChanged: widget.onLightStyleChanged,
    maxConcurrentDownloads: maxConcurrentDownloads,
onMaxConcurrentDownloadsChanged: _setMaxConcurrentDownloads,
wifiOnly: wifiOnly,
onWifiOnlyChanged: _setWifiOnly,
    notificationsEnabled: notificationsEnabled,
onNotificationsChanged: _setNotificationsEnabled,
autoPlayEnabled: autoPlayEnabled,
onAutoPlayChanged: _setAutoPlayEnabled,
onGoogleSignIn: _signInWithGoogle,
    onClearSearchHistory: _clearSearchHistory,
    downloads: items,
    onDeleteDownload: _deleteItem,
  ),
];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'VideoHub Pro',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => selectedTab = 1),
            icon: const Icon(Icons.search),
            tooltip: 'Explore',
          ),
        ],
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(index: selectedTab, children: pages),
      floatingActionButton: selectedTab == 3
          ? FloatingActionButton.extended(
              onPressed: _showAddDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add download'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (value) =>
            setState(() => selectedTab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports),
            label: 'Game',
          ),
          NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download),
            label: 'Media',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
class PlatformWebViewScreen extends StatefulWidget {
  const PlatformWebViewScreen({
    super.key,
    required this.url,
    required this.title,
  });

  final String url;
  final String title;

  @override
  State<PlatformWebViewScreen> createState() =>
      _PlatformWebViewScreenState();
}

class _PlatformWebViewScreenState
    extends State<PlatformWebViewScreen> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
      ),
      body: WebViewWidget(controller: controller),
    );
  }
}
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.autoPlayEnabled,
    required this.searchHistoryClearVersion,
    required this.onExplore,
    required this.onDownloads,
    required this.onLibrary,
  });

  final bool autoPlayEnabled;
  final int searchHistoryClearVersion;
  final VoidCallback onExplore;
  final VoidCallback onDownloads;
  final VoidCallback onLibrary;

  @override
  State<HomeTab> createState() => _HomeTabState();
}


class _HomeTabState extends State<HomeTab> {
  final TextEditingController searchController =
      TextEditingController();
final ScrollController homeScrollController =
    ScrollController();


  
  final Dio youtubeDio = Dio();
    final stt.SpeechToText speech = stt.SpeechToText();
  bool isListening = false;
void handleHomeScroll() {
  if (!homeScrollController.hasClients) return;

  if (homeScrollController.position.pixels >=
          homeScrollController.position.maxScrollExtent - 300 &&
      !isLoadingMore &&
      nextPageToken != null &&
      nextPageToken!.isNotEmpty) {
    searchYouTube(searchText, loadMore: true);
  }
}
  Future<void> startVoiceSearch() async {
  final available = await speech.initialize(
    onStatus: (status) {
      if (status == 'notListening' && mounted) {
        setState(() {
          isListening = false;
        });
      }
    },
  );

  if (!available) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Voice search is not available.'),
      ),
    );
    return;
  }

  setState(() {
    isListening = true;
  });

  await speech.listen(
    onResult: (result) {
      setState(() {
        searchController.text = result.recognizedWords;
        searchText = result.recognizedWords;
      });
    },
  );
  }
  Future<void> stopVoiceSearch() async {
        await speech.stop();

    if (mounted) {
      setState(() {
        isListening = false;
      });
    }
  }
  String searchText = '';
  List<String> searchHistory = [];
Timer? suggestionTimer;
List<String> searchSuggestions = [];
bool isLoadingSuggestions = false;

bool showSearchPage = false;
bool showVoiceSearchPage = false;
bool isSearching = false;
String? searchError;
  List<Map<String, String>> searchResults = [];
String? nextPageToken;
bool isLoadingMore = false;
  final List<String> hotSearches = [
  'movie',
  'song',
  'sad song',
  'drama',
  'meri zindagi hai tu',
  'naat',
];
final List<Map<String, dynamic>> shortcuts = [
  {
    'name': 'YouTube',
    'icon': Icons.play_circle_fill,
    'url': 'https://www.youtube.com',
  },
  {
    'name': 'Facebook',
    'icon': Icons.facebook,
    'url': 'https://www.facebook.com',
  },
  {
    'name': 'WhatsApp',
    'icon': Icons.chat,
    'url': 'https://www.whatsapp.com',
  },
  {
    'name': 'Instagram',
    'icon': Icons.camera_alt,
    'url': 'https://www.instagram.com',
  },
  {
    'name': 'Google',
    'icon': Icons.language,
    'url': 'https://www.google.com',
  },
  {
    'name': 'Dailymotion',
    'icon': Icons.ondemand_video,
    'url': 'https://www.dailymotion.com',
  },
  {
    'name': 'More Sites',
    'icon': Icons.apps,
    'url': 'https://www.google.com',
  },
];

  
  @override
  void initState() {
    super.initState();
    homeScrollController.addListener(handleHomeScroll);
    _loadSearchHistory();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      searchYouTube('trending');
    });
  }

  Future<void> _loadSearchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final savedHistory =
        prefs.getStringList('searchHistory') ?? [];

    if (!mounted) return;

    setState(() {
      searchHistory = savedHistory;
    });
  }
  void dispose() {
    homeScrollController.dispose();
    searchController.dispose();
    youtubeDio.close();
    super.dispose();
  }
  String formatVideoDuration(String value) {
    final match = RegExp(
      r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
    ).firstMatch(value);

    if (match == null) return '';

    final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
    final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
    final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String formatPublishedDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return '';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
  Future<void> submitSearchOrUrl(String value) async {
    final text = value.trim();

    if (text.isEmpty) return;

    final uri = Uri.tryParse(
      text.contains('://') ? text : 'https://$text',
    );

    if (uri != null &&
        uri.hasAuthority &&
        uri.host.contains('.')) {
      await openPlatform(uri.toString());
    } else {
      await searchYouTube(text);
    }
  }
void updateSearchSuggestions(String value) {
  suggestionTimer?.cancel();

  final query = value.trim();

  if (query.isEmpty) {
    setState(() {
      searchSuggestions = [];
      isLoadingSuggestions = false;
    });
    return;
  }

  suggestionTimer = Timer(
    const Duration(milliseconds: 350),
    () async {
      if (!mounted) return;

      setState(() => isLoadingSuggestions = true);

      try {
        final response = await youtubeDio.get(
          'https://suggestqueries.google.com/complete/search',
          queryParameters: {
            'client': 'firefox',
            'ds': 'yt',
            'q': query,
          },
        );

        final data = response.data;
        final suggestions = data is List && data.length > 1
            ? (data[1] as List)
                .map((item) => item.toString())
                .take(8)
                .toList()
            : <String>[];

        if (!mounted || searchController.text.trim() != query) {
          return;
        }

        setState(() {
          searchSuggestions = suggestions;
          isLoadingSuggestions = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          searchSuggestions = [];
          isLoadingSuggestions = false;
        });
      }
    },
  );
}
  Future<void> searchYouTube(String value, {bool loadMore = false}) async {
    final query = value.trim();

    if (query.isEmpty) return;

    if (youtubeApiKey.isEmpty) {
      setState(() {
        searchError = 'YouTube API key is missing.';
      });
      return;
    }

        if (!loadMore) {
      searchHistory.remove(query);
      searchHistory.insert(0, query);

      if (searchHistory.length > 20) {
        searchHistory.removeLast();
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('searchHistory', searchHistory);
        }
    setState(() {
  searchError = null;

  if (loadMore) {
    isLoadingMore = true;
  } else {
    searchText = query;
    isSearching = true;
    nextPageToken = null;
    searchResults = [];
  }
});

    try {
      final response = await youtubeDio.get(
        'https://www.googleapis.com/youtube/v3/search',
        queryParameters: {
         'part': 'snippet',
'type': 'video',
'videoEmbeddable': 'true',

'maxResults': 20,
'order': query.toLowerCase() == 'trending'
    ? 'viewCount'
    : 'relevance',
'q': query,
'key': youtubeApiKey,
'pageToken': nextPageToken,
        },
      );

      final data =
          Map<String, dynamic>.from(response.data as Map);
nextPageToken = data['nextPageToken']?.toString();
      final items = data['items'] as List<dynamic>? ?? [];

      final results = <Map<String, String>>[];

      for (final raw in items) {
        final item = Map<String, dynamic>.from(raw as Map);

        final id =
            Map<String, dynamic>.from(item['id'] as Map);

        final snippet =
            Map<String, dynamic>.from(item['snippet'] as Map);

        final videoId = id['videoId']?.toString() ?? '';

        if (videoId.isEmpty) continue;

        final thumbnails =
            Map<String, dynamic>.from(
          snippet['thumbnails'] as Map? ?? {},
        );

        final thumbnail =
            thumbnails['high'] ??
            thumbnails['medium'] ??
            thumbnails['default'];

        results.add({
          'id': videoId,
          'title': snippet['title']?.toString() ?? '',
          'channel': snippet['channelTitle']?.toString() ?? '',
          'publishedAt': snippet['publishedAt']?.toString() ?? '',
          'thumbnail': thumbnail is Map
              ? thumbnail['url']?.toString() ?? ''
              : '',
        });
      }

      final videoIds = results.map((video) => video['id']!).join(',');
      if (videoIds.isNotEmpty) {
        final detailsResponse = await youtubeDio.get(
          'https://www.googleapis.com/youtube/v3/videos',
          queryParameters: {
            'part': 'contentDetails',
            'id': videoIds,
            'key': youtubeApiKey,
          },
        );

        final detailsData =
            Map<String, dynamic>.from(detailsResponse.data as Map);

        final detailItems =
            detailsData['items'] as List<dynamic>? ?? [];

        for (final raw in detailItems) {
          final detail = Map<String, dynamic>.from(raw as Map);
          final videoId = detail['id']?.toString() ?? '';
          final contentDetails =
              Map<String, dynamic>.from(
            detail['contentDetails'] as Map? ?? {},
          );

          final resultIndex =
              results.indexWhere((video) => video['id'] == videoId);

          if (resultIndex != -1) {
            results[resultIndex]['duration'] =
                contentDetails['duration']?.toString() ?? '';
          }
        }
      }

      if (!mounted) return;

      setState(() {
  if (loadMore) {
    final existingIds =
        searchResults.map((video) => video['id']).toSet();

    for (final video in results) {
      if (existingIds.add(video['id'])) {
        searchResults.add(video);
      }
    }
    isLoadingMore = false;
  } else {
    searchResults = results;
    isSearching = false;
  }

  if (searchResults.isEmpty) {
    searchError = 'No videos found.';
  }
});
    } catch (e) {
      if (!mounted) return;

      setState(() {
  if (loadMore) {
    isLoadingMore = false;
  } else {
    isSearching = false;
  }

  searchError = 'Search failed. Check internet or API settings.';
});
    }
  }

  Future<void> openPlatform(String url) async {
  final site = shortcuts.firstWhere(
    (item) => item['url'] == url,
    orElse: () => {'name': 'Website'},
  );

  if (!mounted) return;

  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PlatformWebViewScreen(
        url: url,
        title: site['name'] as String,
      ),
    ),
  );
  }

  Future<void> openVideo(String id) async {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => YouTubePlayerScreen(
        videoId: id,
        autoPlay: widget.autoPlayEnabled,
      ),
    ),
  );
  }
  Widget buildPlatformExploration() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Text(
          'Explore Platforms',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shortcuts.length,
            separatorBuilder: (_, __) =>
                const SizedBox(width: 18),
            itemBuilder: (context, index) {
              final site = shortcuts[index];
              return InkWell(
                onTap: () => openPlatform(site['url'] as String),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        child: Icon(site['icon'] as IconData, size: 29),
                      ),
                      const SizedBox(height: 8),
                      Text(site['name'] as String),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
  Widget _buildSearchPage() {
  return Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() => showSearchPage = false);
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    autofocus: true,
                  onChanged: (value) {
  setState(() => searchText = value);
  updateSearchSuggestions(value);
},
                    onSubmitted: (value) async {
                      await searchYouTube(value);
                      if (mounted) {
                        setState(() => showSearchPage = false);
                      }
                    },
                    decoration: InputDecoration(
  hintText: 'Search videos...',
  prefixIcon: const Icon(Icons.search),
  suffixIcon: IconButton(
    icon: Icon(
      isListening ? Icons.mic : Icons.mic_none,
      color: isListening ? Colors.red : null,
    ),
    onPressed: isListening
        ? stopVoiceSearch
        : startVoiceSearch,
  ),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
  ),
),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () async {
                    await searchYouTube(searchController.text);
                    if (mounted) {
                      setState(() => showSearchPage = false);
                    }
                  },
                ),
              ],
            ),
          ),
          if (searchText.trim().isNotEmpty) ...[
  if (isLoadingSuggestions)
    const Padding(
      padding: EdgeInsets.all(16),
      child: CircularProgressIndicator(),
    ),
  ...searchSuggestions.map(
    (item) => ListTile(
      leading: const Icon(Icons.search),
      title: Text(item),
      onTap: () async {
        searchController.text = item;
        searchText = item;
        await searchYouTube(item);
        if (mounted) {
          setState(() => showSearchPage = false);
        }
      },
    ),
  ),
] else ...[
  const Padding(
    padding: EdgeInsets.all(16),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Hot Searches',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  ),
  Wrap(
    spacing: 10,
    runSpacing: 10,
    children: hotSearches.map(
      (item) => ActionChip(
        label: Text(item),
        onPressed: () async {
          searchController.text = item;
          await searchYouTube(item);
          if (mounted) {
            setState(() => showSearchPage = false);
          }
        },
      ),
    ).toList(),
  ),
],
          
        ],
      ),
    ),
  );
  }
  @override
  Widget build(BuildContext context) {
    
if (showSearchPage) {
  return _buildSearchPage();
}
    return RefreshIndicator(
  onRefresh: () async {
    final query = searchText.trim().isEmpty
        ? 'trending'
        : searchText.trim();

    await searchYouTube(query);
  },
  child: ListView(
      controller: homeScrollController,
padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
TextField(
  controller: searchController,
  readOnly: true,
  onTap: () {
    setState(() => showSearchPage = true);
  },
  decoration: InputDecoration(
    hintText: 'Search videos or enter URL...',
    prefixIcon: const Icon(Icons.search),
    filled: true,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
  ),
),

        const SizedBox(height: 18),

        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF1565C0),
                  Color(0xFF4527A0),
                ],
              ),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DISCOVER MORE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Your world of videos',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Explore videos and platforms in one place.',
                        style: TextStyle(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.ondemand_video,
                  color: Colors.white,
                  size: 58,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

const Align(
  alignment: Alignment.centerLeft,
  child: Text(
    'Explore Categories',
    style: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
    ),
  ),
),
const SizedBox(height: 12),


SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      ActionChip(
        avatar: const Icon(Icons.play_circle_outline, size: 18),
        label: const Text('Shorts'),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Shorts')),
                body: SafeArea(
                  child: ClipsTab(
                    videos: searchResults,
                    onVideoTap: openVideo,
                  ),
                ),
              ),
            ),
          );
        },
      ),
      const SizedBox(width: 8),
      ActionChip(
        label: const Text('All'),
        onPressed: () {
          searchController.clear();
          searchYouTube('trending');
        },
      ),
      const SizedBox(width: 8),
      ...[
        'Entertainment',
        'Music',
        'Comedy',
        'Sports',
        'Education',
        'Gaming',
        'News',
      ].map((category) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ActionChip(
            label: Text(category),
            onPressed: () {
              searchController.text = category;
              searchYouTube(category);
            },
          ),
        );
      }),
    ],
  ),
),

  

        const SizedBox(height: 16),
        if (isSearching)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          ),
const SizedBox(height: 20),
        buildPlatformExploration(),
        if (searchError != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              searchError!,
              style: const TextStyle(color: Colors.red),
            ),
          ),

        if (searchResults.isNotEmpty) ...[
          const Text(
            'Discover Videos',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          
          ...searchResults.map((video) {
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => openVideo(video['id']!),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (video['thumbnail']!.isNotEmpty)
                          Image.network(
                            video['thumbnail']!,
                            width: double.infinity,
                            height: 190,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(
                              height: 190,
                              child: Center(
                                child: Icon(Icons.video_library, size: 45),
                              ),
                            ),
                          )
                        else
                          const SizedBox(
                            height: 190,
                            child: Center(
                              child: Icon(Icons.video_library, size: 45),
                            ),
                          ),                      
                        if ((video['duration'] ?? '').isNotEmpty)
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                formatVideoDuration(video['duration']!),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        const Icon(
                          Icons.play_circle_fill,
                          size: 58,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    title: Text(
                      video['title']!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(video['channel']!),
    const SizedBox(height: 4),
    Text(
      '${formatVideoDuration(video['duration'] ?? '')}  •  ${formatPublishedDate(video['publishedAt'] ?? '')}',
      style: const TextStyle(
        fontSize: 12,
        color: Colors.grey,
      ),
    ),
  ],
),
                    trailing: IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          builder: (context) => SafeArea(
                            child: ListTile(
                              leading: const Icon(Icons.play_arrow),
                              title: const Text('Play video'),
                              onTap: () {
                                Navigator.pop(context);
                                openVideo(video['id']!);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                    onTap: () => openVideo(video['id']!),
                  ),
                ],
              ),
            );
          }),
          
          const SizedBox(height: 12),

          Center(
            child: Text(
              '${searchResults.length} Videos Loaded',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),

                    if (nextPageToken != null &&
              nextPageToken!.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: isLoadingMore
                      ? null
                      : () => searchYouTube(
                            searchText,
                            loadMore: true,
                          ),
                  child: isLoadingMore
                      ? const CircularProgressIndicator()
                      : const Text('Load More Videos'),
                ),
              ),
            ),
                ],
      ],
    ),
    );

        }

}

class YouTubePlayerScreen extends StatefulWidget {
  const YouTubePlayerScreen({
    super.key,
    required this.videoId,
    required this.autoPlay,
  });

  final String videoId;
  final bool autoPlay;

  @override
  State<YouTubePlayerScreen> createState() =>
      _YouTubePlayerScreenState();
}

class _YouTubePlayerScreenState
    extends State<YouTubePlayerScreen> {
  late final YoutubePlayerController controller;

  @override
  void initState() {
    super.initState();

    controller = YoutubePlayerController.fromVideoId(
  videoId: widget.videoId,
  autoPlay: widget.autoPlay,
  params: const YoutubePlayerParams(
  showControls: true,
  showFullscreenButton: true,
  origin: 'https://www.youtube-nocookie.com',
),
);
   controller.setFullScreenListener((isFullScreen) {
  if (isFullScreen) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  } else {
    SystemChrome.setPreferredOrientations([]);
  }
}); 
  }

  @override
  void dispose() {
    controller.close();
    super.dispose();
  }

  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('VideoHub Pro Player'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            YoutubePlayer(
              controller: controller,
              aspectRatio: 16 / 9,
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Now Playing',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class ExploreTab extends StatelessWidget {
  const ExploreTab({super.key, required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link, size: 60),
              const SizedBox(height: 12),
              const Text(
                'Add a direct media link',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Use an authorized direct audio or video file URL. '
                'This app does not extract media from streaming websites.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.download),
                label: const Text('Open Downloads'),
              ),
            ],
          ),
        ),
      );
}

class DownloadsTab extends StatefulWidget {
  const DownloadsTab({
    super.key,
    required this.items,
    required this.onOpen,
    required this.onPause,
    required this.onResume,
    required this.onCancel,
    required this.onPauseAll,
    required this.onResumeAll,
    required this.onDelete,
    required this.onMoveQueued,
    required this.onAdd,
  });

  final List<DownloadItem> items;
  final ValueChanged<DownloadItem> onOpen;
  final ValueChanged<DownloadItem> onPause;
  final ValueChanged<DownloadItem> onResume;
  final ValueChanged<DownloadItem> onCancel;
  final VoidCallback onPauseAll;
  final VoidCallback onResumeAll;
  final ValueChanged<DownloadItem> onDelete;
  final void Function(DownloadItem, int) onMoveQueued;
  final VoidCallback onAdd;

  @override
  State<DownloadsTab> createState() => _DownloadsTabState();
}

class _DownloadsTabState extends State<DownloadsTab>
    with SingleTickerProviderStateMixin {
  late final TabController tabController;
  Timer? elapsedRefreshTimer;
  static const FlutterSecureStorage _privatePinStorage = FlutterSecureStorage();
  final AppLinks _privateAppLinks = AppLinks();
  StreamSubscription<Uri>? _privateResetLinkSubscription;
  bool _handlingPrivateResetLink = false;
  bool privatePinLoading = true;
  bool privatePinConfigured = false;

  bool privateUnlocked = false;
  String privateSelectedCategory = 'Videos';
  List<Map<String, dynamic>> privateFiles = [];
  static const Map<String, List<String>> _privateExtensions = {
    'Videos': ['mp4', 'mkv', 'avi', 'mov', 'webm', '3gp', 'm4v'],
    'Audio': ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac', 'opus', 'wma'],
    'Photos': ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'],
    'Applications': ['apk'],
  };
  static final AesGcm _privateCipher = AesGcm.with256bits();

  Future<void> _loadPrivateFiles() async {
    try {
      final raw = await _privatePinStorage.read(key: 'private_space_items');
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
      if (!mounted) return;
      setState(() {
        privateFiles = decoded
            .whereType<Map>()
            .map((entry) => Map<String, dynamic>.from(entry))
            .toList();
      });
    } catch (_) {
      if (mounted) setState(() => privateFiles = []);
    }
  }

  Future<void> _savePrivateFiles() async {
    await _privatePinStorage.write(
      key: 'private_space_items',
      value: jsonEncode(privateFiles),
    );
  }

  Future<List<int>> _privateEncryptionKey() async {
    final saved = await _privatePinStorage.read(key: 'private_space_key');
    if (saved != null) return base64Decode(saved);
    final key = await _privateCipher.newSecretKey();
    final bytes = await key.extractBytes();
    await _privatePinStorage.write(
      key: 'private_space_key',
      value: base64Encode(bytes),
    );
    return bytes;
  }

  Future<void> _encryptPrivateFile(File source, String destination) async {
    final keyBytes = await _privateEncryptionKey();
    final input = await source.open(mode: FileMode.read);
    final output = await File(destination).open(mode: FileMode.write);
    try {
      while (true) {
        final chunk = await input.read(1024 * 1024);
        if (chunk.isEmpty) break;
        final nonce = await _privateCipher.newNonce();
        final box = await _privateCipher.encrypt(
          chunk,
          secretKey: SecretKey(keyBytes),
          nonce: nonce,
        );
        final header = ByteData(4)..setUint32(0, box.cipherText.length, Endian.big);
        await output.writeFrom(header.buffer.asUint8List());
        await output.writeFrom(box.nonce);
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
      }
    } finally {
      await input.close();
      await output.close();
    }
  }

  Future<File> _decryptPrivateFile(
    Map<String, dynamic> item, {
    required bool preview,
  }) async {
    final keyBytes = await _privateEncryptionKey();
    final source = await File(item['encryptedPath'] as String).open(mode: FileMode.read);
    final base = preview
        ? await getTemporaryDirectory()
        : await getApplicationDocumentsDirectory();
    final folder = Directory('${base.path}/${preview ? 'private_preview' : 'Private Restored'}');
    await folder.create(recursive: true);
    final safeName = _safePrivateName(item['name'] as String);
    final destination = File('${folder.path}/${DateTime.now().microsecondsSinceEpoch}_$safeName');
    final output = await destination.open(mode: FileMode.write);
    try {
      while (true) {
        final header = await source.read(4);
        if (header.isEmpty) break;
        if (header.length != 4) throw const FormatException('Private file header is damaged.');
        final length = ByteData.sublistView(header).getUint32(0, Endian.big);
        if (length > 1024 * 1024) throw const FormatException('Private file block is invalid.');
        final nonce = await source.read(12);
        final cipherText = await source.read(length);
        final mac = await source.read(16);
        if (nonce.length != 12 || cipherText.length != length || mac.length != 16) {
          throw const FormatException('Private file data is incomplete.');
        }
        final plain = await _privateCipher.decrypt(
          SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
          secretKey: SecretKey(keyBytes),
        );
        await output.writeFrom(plain);
      }
    } catch (_) {
      await output.close();
      await source.close();
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
    await output.close();
    await source.close();
    return destination;
  }

  String _safePrivateName(String value) =>
      value.replaceAll(RegExp(r'[\\\\/:*?"<>|]'), '_').trim();

  Future<void> _importPrivateFiles() async {
    final extensions = _privateExtensions[privateSelectedCategory]!;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
        allowMultiple: true,
        withData: false,
      );
      if (picked == null) return;
      var added = 0;
      final folder = Directory('${(await getApplicationSupportDirectory()).path}/private_vault');
      await folder.create(recursive: true);
      for (final selected in picked.files) {
        final sourcePath = selected.path;
        if (sourcePath == null) continue;
        final extension = selected.extension?.toLowerCase() ?? '';
        if (!extensions.contains(extension)) continue;
        final id = DateTime.now().microsecondsSinceEpoch.toString() + '_$added';
        final encryptedPath = '${folder.path}/$id.vhp';
        await _encryptPrivateFile(File(sourcePath), encryptedPath);
        privateFiles.insert(0, {
          'id': id,
          'name': selected.name,
          'category': privateSelectedCategory,
          'encryptedPath': encryptedPath,
          'size': selected.size,
        });
        added++;
      }
      await _savePrivateFiles();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$added file(s) encrypted and added to Private Space.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $error')),
        );
      }
    }
  }

  Future<void> _openPrivateFile(Map<String, dynamic> item) async {
    try {
      final restored = await _decryptPrivateFile(item, preview: true);
      if (item['category'] == 'Videos') {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => VideoPlayerScreen(file: restored, title: item['name'] as String),
        ));
      } else if (item['category'] == 'Audio') {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MusicPlayerScreen(
            files: [restored],
            titles: [item['name'] as String],
            temporaryPreview: true,
          ),
        ));
      } else {
        await OpenFilex.open(restored.path);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open private file: $error')),
        );
      }
    }
  }

  Future<void> _restorePrivateFile(Map<String, dynamic> item) async {
    File? restored;
    try {
      restored = await _decryptPrivateFile(item, preview: false);
      final bytes = await restored.readAsBytes();
      final destination = await FilePicker.platform.saveFile(
        dialogTitle: 'Save restored private file',
        fileName: _safePrivateName(item['name'] as String),
        bytes: bytes,
      );
      if (destination == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Export cancelled.')),
          );
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File exported successfully: $destination')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $error')),
        );
      }
    } finally {
      if (restored != null && await restored.exists()) {
        await restored.delete();
      }
    }
  }

  Future<void> _deletePrivateFile(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete private file?'),
        content: Text('Permanently delete "${item['name']}" from Private Space?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final file = File(item['encryptedPath'] as String);
      if (await file.exists()) await file.delete();
      privateFiles.removeWhere((entry) => entry['id'] == item['id']);
      await _savePrivateFiles();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $error')),
        );
      }
    }
  }

  Future<void> _clearPrivatePreviewCache() async {
    try {
      final temp = await getTemporaryDirectory();
      final preview = Directory('${temp.path}/private_preview');
      if (await preview.exists()) await preview.delete(recursive: true);
    } catch (_) {}
  }

  Future<void> _loadPrivatePinState() async {
    final pin = await _privatePinStorage.read(key: 'private_space_pin');
    if (!mounted) return;
    setState(() {
      privatePinConfigured = pin != null && pin.isNotEmpty;
      privatePinLoading = false;
    });
  }

  Future<void> _initPrivateResetLinks() async {
    _privateResetLinkSubscription =
        _privateAppLinks.uriLinkStream.listen((uri) {
      _handlePrivatePinResetLink(uri);
    });
    try {
      final initialLink = await _privateAppLinks.getInitialLink();
      if (initialLink != null) {
        await _handlePrivatePinResetLink(initialLink);
      }
    } catch (_) {
      // Ignore malformed or unavailable launch links.
    }
  }

  Future<void> _sendPrivatePinResetLink() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email?.trim();
    if (user == null || email == null || email.isEmpty ||
        !user.providerData.any((provider) => provider.providerId == 'password')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in with your registered email and password first.')),
        );
      }
      return;
    }

    try {
      final settings = ActionCodeSettings(
        url: 'https://videohub-pro-b01ae.firebaseapp.com',
        handleCodeInApp: true,
        androidPackageName: 'com.example.videohub_pro',
        androidInstallApp: true,
        androidMinimumVersion: '1',
        linkDomain: 'videohub-pro-b01ae.firebaseapp.com',
      );
      await FirebaseAuth.instance.sendSignInLinkToEmail(
        email: email,
        actionCodeSettings: settings,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('private_pin_reset_email', email);
      await prefs.setString('private_pin_reset_uid', user.uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('A secure reset link was sent to $email. Open it on this device.')),
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Could not send the verification link.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send the verification link. Please try again.')),
        );
      }
    }
  }

  Future<void> _handlePrivatePinResetLink(Uri uri) async {
    if (_handlingPrivateResetLink) return;
    final emailLink = uri.toString();
    final auth = FirebaseAuth.instance;
    if (!auth.isSignInWithEmailLink(emailLink)) return;
    _handlingPrivateResetLink = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString('private_pin_reset_email');
      final expectedUid = prefs.getString('private_pin_reset_uid');
      final currentUser = auth.currentUser;
      if (email == null || expectedUid == null ||
          currentUser == null || currentUser.uid != expectedUid) {
        throw StateError('Open this link on the same device while signed in to the original account.');
      }

      final credential = EmailAuthProvider.credentialWithLink(
        email: email,
        emailLink: emailLink,
      );
      final result = await currentUser.reauthenticateWithCredential(credential);
      if (result.user?.uid != expectedUid ||
          auth.currentUser?.uid != expectedUid) {
        throw StateError('The account could not be verified for this PIN reset.');
      }

      await prefs.remove('private_pin_reset_email');
      await prefs.remove('private_pin_reset_uid');
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).maybePop();
      await _showPrivatePinDialog(setup: true, isReset: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PIN reset verification failed: $error')),
        );
      }
    } finally {
      _handlingPrivateResetLink = false;
    }
  }

  Future<void> _showPrivatePinDialog({required bool setup, bool isReset = false}) async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refreshDialog) => AlertDialog(
          title: Text(isReset ? 'Set New Private PIN' : (setup ? 'Create Private PIN' : 'Unlock Private Space')),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: '6-digit PIN'),
                  validator: (value) {
                    if (value == null ||
                        value.length != 6 ||
                        int.tryParse(value) == null) {
                      return 'Enter exactly 6 digits';
                    }
                    return null;
                  },
                ),
                if (setup)
                  TextFormField(
                    controller: confirmController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(labelText: 'Confirm PIN'),
                    validator: (value) => value != pinController.text
                        ? 'PINs do not match'
                        : null,
                  ),
                if (!setup)
                  TextButton(
                    onPressed: saving ? null : _sendPrivatePinResetLink,
                    child: const Text('Forgot PIN? Email me a secure link'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      refreshDialog(() => saving = true);
                      final savedPin = await _privatePinStorage.read(
                        key: 'private_space_pin',
                      );
                      if (setup) {
                        await _privatePinStorage.write(
                          key: 'private_space_pin',
                          value: pinController.text,
                        );
                        if (mounted) {
                          setState(() {
                            privatePinConfigured = true;
                            privateUnlocked = true;
                          });
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } else if (savedPin == pinController.text) {
                        if (mounted) setState(() => privateUnlocked = true);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } else {
                        refreshDialog(() => saving = false);
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(content: Text('Incorrect PIN')),
                        );
                      }
                    },
              child: Text(isReset ? 'Save New PIN' : (setup ? 'Save PIN' : 'Unlock')),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    confirmController.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadPrivatePinState();
    _loadPrivateFiles();
    _initPrivateResetLinks();
    tabController = TabController(length: 4, vsync: this);
    elapsedRefreshTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.items.any((item) =>
          item.status == 'Downloading' && item.startedAt != null)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    elapsedRefreshTimer?.cancel();
    _privateResetLinkSubscription?.cancel();
    tabController.dispose();
    super.dispose();
  }

  Widget _emptyState(IconData icon, String title, String message,
      {Widget? action}) {
    return EmptyTab(
      icon: icon,
      title: title,
      message: message,
      action: action,
    );
  }

  String downloadSearch = '';
  String downloadStatusFilter = 'All';
  String downloadSort = 'Newest';

  Future<void> _confirmDelete(DownloadItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete download?'),
        content: Text(
          'Delete "${item.name}" from this device? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onDelete(item);
  }

  Widget _buildDownloads() {
    if (widget.items.isEmpty) {
      return _emptyState(
        Icons.download_outlined,
        'No downloads yet',
        'Add an authorized direct media URL to start a download.',
        action: FilledButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Add download'),
        ),
      );
    }

    final query = downloadSearch.trim().toLowerCase();
    final filteredItems = widget.items.where((item) {
      final matchesQuery = query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.kind.toLowerCase().contains(query) ||
          item.status.toLowerCase().contains(query);
      final matchesStatus = downloadStatusFilter == 'All' ||
          item.status == downloadStatusFilter;
      return matchesQuery && matchesStatus;
    }).toList();

    if (downloadSort == 'Newest') {
      filteredItems.setAll(0, filteredItems.reversed.toList());
    } else if (downloadSort == 'Name A-Z') {
      filteredItems.sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (downloadSort == 'Name Z-A') {
      filteredItems.sort((a, b) =>
          b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    }

    final statuses = ['All', 'Downloading', 'Queued', 'Paused', 'Failed', 'Cancelled', 'Completed'];
    if (filteredItems.isEmpty) {
      return _emptyState(
        Icons.search_off,
        'No matching downloads',
        'Try a different search or status filter.',
        action: OutlinedButton.icon(
          onPressed: () => setState(() {
            downloadSearch = '';
            downloadStatusFilter = 'All';
          }),
          icon: const Icon(Icons.clear),
          label: const Text('Clear search and filters'),
        ),
      );
    }
    final downloadCounts = <String, int>{
      for (final status in ['Downloading', 'Queued', 'Paused', 'Failed', 'Completed'])
        status: widget.items.where((item) => item.status == status).length,
    };

    return Column(
      children: [
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: downloadCounts.entries.map((entry) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: Text('${entry.key}: ${entry.value}'),
                visualDensity: VisualDensity.compact,
              ),
            )).toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            onChanged: (value) => setState(() => downloadSearch = value),
            decoration: InputDecoration(
              hintText: 'Search downloads',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: downloadSearch.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(() => downloadSearch = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text('Sort:'),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: downloadSort,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'Newest', child: Text('Newest')),
                  DropdownMenuItem(value: 'Oldest', child: Text('Oldest')),
                  DropdownMenuItem(value: 'Name A-Z', child: Text('Name A-Z')),
                  DropdownMenuItem(value: 'Name Z-A', child: Text('Name Z-A')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => downloadSort = value);
                },
              ),
            ],
          ),
        ),
        if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued' || item.status == 'Paused'))
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              children: [
                if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued'))
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onPauseAll,
                      icon: const Icon(Icons.pause_circle_outline),
                      label: const Text('Pause all'),
                    ),
                  ),
                if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued') &&
                    widget.items.any((item) => item.status == 'Paused'))
                  const SizedBox(width: 8),
                if (widget.items.any((item) => item.status == 'Paused'))
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: widget.onResumeAll,
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Resume all'),
                    ),
                  ),
              ],
            ),
          ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            children: statuses.map((status) {
              final count = status == 'All'
                  ? widget.items.length
                  : widget.items.where((item) => item.status == status).length;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('$status ($count)'),
                  selected: downloadStatusFilter == status,
                  onSelected: (_) => setState(() => downloadStatusFilter = status),
                ),
              );
            }).toList(),
          ),
        ),
        if (filteredItems.isEmpty)
          Expanded(
            child: _emptyState(
              Icons.search_off,
              'No matching downloads',
              'Try another search or status filter.',
              action: TextButton(
                onPressed: () => setState(() {
                  downloadSearch = '';
                  downloadStatusFilter = 'All';
                }),
                child: const Text('Clear filters'),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: filteredItems.length,
              itemBuilder: (context, index) {
                final item = filteredItems[index];
                final completed = item.status == 'Completed';
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(
                        item.kind == 'Audio' ? Icons.music_note : Icons.movie,
                      ),
                    ),
                    title: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _showDownloadDetails(item),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${item.kind} • ${item.status}'),
                        if (item.status == 'Downloading' || completed) ...[
                          const SizedBox(height: 7),
                          LinearProgressIndicator(
                            value: item.progress > 0 ? item.progress : null,
                          ),
                          Text('${(item.progress * 100).toStringAsFixed(0)}%'),
                          Text('Downloaded: ${_formatDownloadBytes(item.downloadedBytes)} / ${item.totalBytes > 0 ? _formatDownloadBytes(item.totalBytes) : 'Size unavailable'}'),
                          if (item.status == 'Downloading')
                            Text('Speed: ${item.speedBytesPerSecond > 0 ? '${_formatDownloadBytes(item.speedBytesPerSecond.round())}/s' : 'Calculating…'}'),
                          if (item.startedAt != null)
                            Text('Elapsed: ${_formatDuration(DateTime.now().difference(item.startedAt!).inSeconds)}'),
                          if (item.status == 'Downloading' && item.totalBytes > item.downloadedBytes && item.speedBytesPerSecond > 0)
                            Text('Remaining: ${_formatDuration(((item.totalBytes - item.downloadedBytes) / item.speedBytesPerSecond).ceil())}'),
                        ],
                        if (item.status == 'Paused')
                          const Text('Partial file saved. Resume when ready.'),
                        if (item.error != null)
                          Text(
                            item.error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Download details',
                          onPressed: () => _showDownloadDetails(item),
                          icon: const Icon(Icons.info_outline),
                        ),
                        PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'open') widget.onOpen(item);
                        if (value == 'pause') widget.onPause(item);
                        if (value == 'resume') widget.onResume(item);
                        if (value == 'cancel') widget.onCancel(item);
                        if (value == 'delete') _confirmDelete(item);
                        if (value == 'move_up') widget.onMoveQueued(item, -1);
                        if (value == 'move_down') widget.onMoveQueued(item, 1);
                      },
                      itemBuilder: (_) => [
                        if (completed)
                          const PopupMenuItem(
                            value: 'open',
                            child: Text('Open file'),
                          ),
                        if (item.status == 'Queued') ...[
                          const PopupMenuItem(
                            value: 'move_up',
                            child: Text('Move up in queue'),
                          ),
                          const PopupMenuItem(
                            value: 'move_down',
                            child: Text('Move down in queue'),
                          ),
                        ],
                        if (item.status == 'Downloading')
                          const PopupMenuItem(
                            value: 'pause',
                            child: Text('Pause'),
                          ),
                        if (item.status == 'Downloading' || item.status == 'Queued')
                          const PopupMenuItem(
                            value: 'cancel',
                            child: Text('Cancel download'),
                          ),
                        if (item.status == 'Paused' || item.status == 'Failed' || item.status == 'Cancelled')
                          const PopupMenuItem(
                            value: 'resume',
                            child: Text('Resume / Retry'),
                          ),
                        if (item.status != 'Downloading')
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                      ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  String _formatDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final remaining = seconds % 60;
    if (minutes < 60) return '${minutes}m ${remaining}s';
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }

  String _formatDownloadBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _showDownloadDetails(DownloadItem item) async {
    final file = File(item.path);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Download details'),
        content: FutureBuilder<int?>(
          future: file.exists().then((exists) =>
              exists ? file.length() : null),
          builder: (context, snapshot) {
            final sizeText = snapshot.connectionState != ConnectionState.done
                ? 'Checking…'
                : snapshot.data == null
                    ? 'Not available'
                    : _formatDownloadBytes(snapshot.data!);
            final extension = item.name.contains('.')
                ? item.name.split('.').last.toUpperCase()
                : 'Unknown';
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow('File name', item.name),
                _detailRow('Type', '$extension • ${item.kind}'),
                _detailRow('Status', item.status),
                _detailRow('Progress', '${(item.progress * 100).toStringAsFixed(0)}%'),
                _detailRow('File size', sizeText),
                _detailRow('Downloaded / Total', '${_formatDownloadBytes(item.downloadedBytes)} / ${item.totalBytes > 0 ? _formatDownloadBytes(item.totalBytes) : 'Unavailable'}'),
                _detailRow('Current speed', item.status == 'Downloading' && item.speedBytesPerSecond > 0 ? '${_formatDownloadBytes(item.speedBytesPerSecond.round())}/s' : 'Unavailable'),
                _detailRow('Elapsed time', item.startedAt == null ? 'Unavailable after app restart' : _formatDuration(DateTime.now().difference(item.startedAt!).inSeconds)),
                _detailRow('Estimated remaining', item.status == 'Downloading' && item.totalBytes > item.downloadedBytes && item.speedBytesPerSecond > 0 ? _formatDuration(((item.totalBytes - item.downloadedBytes) / item.speedBytesPerSecond).ceil()) : 'Unavailable'),
                _detailRow(
                  'Location',
                  item.publicUri ?? item.path,
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 2),
          SelectableText(value, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  String mediaSearch = '';
  String mediaSort = 'Newest';

  Widget _buildMediaList({required bool audio}) {
    final media = widget.items.where((item) =>
        item.status == 'Completed' &&
        (audio ? item.kind == 'Audio' : item.kind != 'Audio')).toList();
    final query = mediaSearch.trim().toLowerCase();
    final filteredMedia = media.where((item) =>
        query.isEmpty ||
        item.name.toLowerCase().contains(query) ||
        item.kind.toLowerCase().contains(query)).toList();

    if (mediaSort == 'Newest') {
      filteredMedia.setAll(0, filteredMedia.reversed.toList());
    } else if (mediaSort == 'Name A-Z') {
      filteredMedia.sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (mediaSort == 'Name Z-A') {
      filteredMedia.sort((a, b) =>
          b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    }

    if (media.isEmpty) {
      return _emptyState(
        audio ? Icons.music_note_outlined : Icons.video_library_outlined,
        audio ? 'No music downloaded' : 'No videos downloaded',
        audio
            ? 'Completed audio downloads will appear here.'
            : 'Completed video downloads will appear here.',
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            onChanged: (value) => setState(() => mediaSearch = value),
            decoration: InputDecoration(
              hintText: audio ? 'Search music' : 'Search videos',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: mediaSearch.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(() => mediaSearch = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${filteredMedia.length} of ${media.length} files',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const Text('Sort:'),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: mediaSort,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'Newest', child: Text('Newest')),
                  DropdownMenuItem(value: 'Oldest', child: Text('Oldest')),
                  DropdownMenuItem(value: 'Name A-Z', child: Text('Name A-Z')),
                  DropdownMenuItem(value: 'Name Z-A', child: Text('Name Z-A')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => mediaSort = value);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredMedia.isEmpty
              ? _emptyState(
                  Icons.search_off,
                  'No matching files',
                  'Try another search or clear the search field.',
                  action: TextButton(
                    onPressed: () => setState(() => mediaSearch = ''),
                    child: const Text('Clear search'),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filteredMedia.length,
                  itemBuilder: (context, index) {
                    final item = filteredMedia[index];
                    final file = File(item.path);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Icon(
                          audio ? Icons.music_note : Icons.play_circle_outline,
                          size: 30,
                        ),
                        title: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: FutureBuilder<int?>(
                          future: file.exists().then(
                              (exists) => exists ? file.length() : null),
                          builder: (context, snapshot) {
                            final size = snapshot.data;
                            return Text(size == null
                                ? 'Downloaded • Size unavailable'
                                : 'Downloaded • ${_formatDownloadBytes(size)}');
                          },
                        ),
                        onTap: () => widget.onOpen(item),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'open') widget.onOpen(item);
                            if (value == 'delete') _confirmDelete(item);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Open file')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPrivate() {
    if (privatePinLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!privateUnlocked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 64),
              const SizedBox(height: 16),
              Text(
                privatePinConfigured ? 'Private Space Locked' : 'Set Up Private Space',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your private files are encrypted on this device. Create or enter your 6-digit PIN to continue.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _showPrivatePinDialog(setup: !privatePinConfigured),
                icon: const Icon(Icons.lock_open),
                label: Text(privatePinConfigured ? 'Unlock' : 'Create PIN'),
              ),
            ],
          ),
        ),
      );
    }

    final visibleFiles = privateFiles
        .where((item) => item['category'] == privateSelectedCategory)
        .toList();

    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.lock_open),
          title: const Text('Private Space'),
          subtitle: const Text('AES-GCM encrypted • Stored on this device'),
          trailing: TextButton.icon(
            onPressed: () async {
              await _clearPrivatePreviewCache();
              if (mounted) setState(() => privateUnlocked = false);
            },
            icon: const Icon(Icons.lock),
            label: const Text('Lock'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final category in _privateExtensions.keys)
                ChoiceChip(
                  avatar: Icon(switch (category) {
                    'Videos' => Icons.video_library_outlined,
                    'Audio' => Icons.audio_file_outlined,
                    'Photos' => Icons.photo_outlined,
                    _ => Icons.android,
                  }),
                  label: Text(category),
                  selected: privateSelectedCategory == category,
                  onSelected: (_) => setState(() => privateSelectedCategory = category),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _importPrivateFiles,
              icon: const Icon(Icons.add),
              label: Text('Import ${privateSelectedCategory}'),
            ),
          ),
        ),
        Expanded(
          child: visibleFiles.isEmpty
              ? Center(
                  child: Text('No ${privateSelectedCategory.toLowerCase()} files yet.\nOnly matching file types can be imported.',
                    textAlign: TextAlign.center),
                )
              : ListView.builder(
                  itemCount: visibleFiles.length,
                  itemBuilder: (context, index) {
                    final item = visibleFiles[index];
                    final size = (item['size'] as num?)?.toInt() ?? 0;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: ListTile(
                        leading: Icon(switch (privateSelectedCategory) {
                          'Videos' => Icons.movie_outlined,
                          'Audio' => Icons.music_note,
                          'Photos' => Icons.image_outlined,
                          _ => Icons.android,
                        }),
                        title: Text(item['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${_formatDownloadBytes(size)} • Encrypted'),
                        onTap: () => _openPrivateFile(item),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'open') _openPrivateFile(item);
                            if (value == 'restore') _restorePrivateFile(item);
                            if (value == 'delete') _deletePrivateFile(item);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Open / Preview')),
                            PopupMenuItem(value: 'restore', child: Text('Restore a copy')),
                            PopupMenuItem(value: 'delete', child: Text('Delete permanently')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Media',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ),
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: TabBar(
            controller: tabController,
            isScrollable: true,
            tabs: const [
              Tab(icon: Icon(Icons.downloading_outlined), text: 'Downloads'),
              Tab(icon: Icon(Icons.video_library_outlined), text: 'Videos'),
              Tab(icon: Icon(Icons.music_note_outlined), text: 'Music'),
              Tab(icon: Icon(Icons.lock_outline), text: 'Private'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              _buildDownloads(),
              _buildMediaList(audio: false),
              _buildMediaList(audio: true),
              _buildPrivate(),
            ],
          ),
        ),
      ],
    );
  }
}
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key, required this.downloads});
  final List<DownloadItem> downloads;

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}


class _LibraryTabState extends State<LibraryTab> {
  int mediaTab = 0;
  String librarySearch = '';
  bool newestFirst = true;
  bool selectingAudio = false;
  final Set<String> selectedAudioIds = <String>{};
  List<Map<String, dynamic>> savedAudioPlaylists = <Map<String, dynamic>>[];
  bool playlistsLoading = true;


  bool loading = false;
  bool permissionDenied = false;
  bool loadingMore = false;
  String? errorMessage;

  List<AssetEntity> videos = [];
  List<AssetEntity> audios = [];

  AssetPathEntity? videoPath;
  AssetPathEntity? audioPath;

  int videoPage = 0;
  int audioPage = 0;

  bool hasMoreVideos = true;
  bool hasMoreAudios = true;

  @override
  void initState() {
    super.initState();
    _loadSavedAudioPlaylists();
    _scanDevice();
  }

  Future<void> _loadSavedAudioPlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('savedAudioPlaylists');
    final decoded = raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
    if (!mounted) return;
    setState(() {
      savedAudioPlaylists = decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      playlistsLoading = false;
    });
  }

  Future<void> _saveAudioPlaylist(List<AssetEntity> assets) async {
    final tracks = <Map<String, String>>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file != null) {
        tracks.add({'path': file.path, 'title': asset.title ?? 'Audio'});
      }
    }
    if (!mounted || tracks.isEmpty) return;
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Save playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(labelText: 'Playlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final playlist = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': name.trim(),
      'tracks': tracks,
    };
    final updated = [...savedAudioPlaylists, playlist];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (!mounted) return;
    setState(() => savedAudioPlaylists = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Playlist "${name.trim()}" saved.')),
    );
  }

  Future<void> _addSelectedTracksToPlaylist() async {
    if (selectedAudioIds.isEmpty || savedAudioPlaylists.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a playlist first, or select audio tracks.')),
      );
      return;
    }
    final chosen = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Add tracks to playlist'),
        children: savedAudioPlaylists.map((playlist) => SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, playlist),
          child: Text(playlist['name'] as String? ?? 'Playlist'),
        )).toList(),
      ),
    );
    if (chosen == null) return;
    final additions = <Map<String, String>>[];
    for (final asset in audios.where((item) => selectedAudioIds.contains(item.id))) {
      final file = await asset.file;
      if (file != null) additions.add({'path': file.path, 'title': asset.title ?? 'Audio'});
    }
    if (!mounted || additions.isEmpty) return;
    final updated = savedAudioPlaylists.map((item) {
      if (item['id'] != chosen['id']) return item;
      final existing = (item['tracks'] as List? ?? [])
          .whereType<Map>()
          .map((track) => Map<String, dynamic>.from(track))
          .toList();
      final paths = existing.map((track) => track['path']).toSet();
      existing.addAll(additions.where((track) => !paths.contains(track['path'])));
      return <String, dynamic>{...item, 'tracks': existing};
    }).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    setState(() {
      savedAudioPlaylists = updated;
      selectedAudioIds.clear();
      selectingAudio = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Selected tracks added to playlist.')),
    );
  }

  Future<void> _openSavedPlaylist(Map<String, dynamic> playlist) async {
    final rawTracks = playlist['tracks'];
    if (rawTracks is! List) return;
    final files = <File>[];
    final titles = <String>[];
    for (final raw in rawTracks) {
      if (raw is! Map) continue;
      final path = raw['path'];
      if (path is! String) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      files.add(file);
      titles.add(raw['title'] as String? ?? 'Audio');
    }
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No available tracks in this playlist.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MusicPlayerScreen(files: files, titles: titles),
    ));
  }

  Future<void> _editSavedPlaylistTracks(Map<String, dynamic> playlist) async {
    final tracks = (playlist['tracks'] as List? ?? [])
        .whereType<Map>()
        .map((track) => Map<String, dynamic>.from(track))
        .toList();

    Future<void> saveTracks() async {
      final updated = savedAudioPlaylists.map((item) {
        if (item['id'] != playlist['id']) return item;
        return <String, dynamic>{...item, 'tracks': tracks};
      }).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
      if (!mounted) return;
      setState(() => savedAudioPlaylists = updated);
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Edit ${playlist['name'] ?? 'Playlist'}'),
          content: SizedBox(
            width: double.maxFinite,
            child: tracks.isEmpty
                ? const Text('This playlist has no tracks.')
                : ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: tracks.length,
                    onReorder: (oldIndex, newIndex) async {
                      if (newIndex > oldIndex) newIndex -= 1;
                      final track = tracks.removeAt(oldIndex);
                      tracks.insert(newIndex, track);
                      setDialogState(() {});
                      await saveTracks();
                    },
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return ListTile(
                        key: ValueKey('${track['path'] ?? track['title'] ?? index}'),
                        dense: true,
                        title: Text(track['title'] as String? ?? 'Audio',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        leading: ReorderableDragStartListener(
                          index: index,
                          child: const Icon(Icons.drag_handle),
                        ),
                        trailing: IconButton(
                          tooltip: 'Remove track',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () async {
                            final removed = tracks.removeAt(index);
                            setDialogState(() {});
                            await saveTracks();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${removed['title'] ?? 'Track'} removed.')),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _duplicateSavedPlaylist(Map<String, dynamic> playlist) async {
    final sourceTracks = playlist['tracks'] as List? ?? [];
    final copiedTracks = sourceTracks
        .whereType<Map>()
        .map((track) => Map<String, dynamic>.from(track))
        .toList();
    final originalName = playlist['name'] as String? ?? 'Playlist';
    final copy = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': 'Copy of $originalName',
      'tracks': copiedTracks,
    };
    final updated = [...savedAudioPlaylists, copy];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (!mounted) return;
    setState(() => savedAudioPlaylists = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"Copy of $originalName" created.')),
    );
  }

  Future<void> _renameSavedPlaylist(Map<String, dynamic> playlist) async {
    final controller = TextEditingController(
      text: playlist['name'] as String? ?? 'Playlist',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(labelText: 'Playlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final updated = savedAudioPlaylists.map((item) {
      if (item['id'] != playlist['id']) return item;
      return <String, dynamic>{...item, 'name': name.trim()};
    }).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (mounted) setState(() => savedAudioPlaylists = updated);
  }

  Future<void> _deleteSavedPlaylist(Map<String, dynamic> playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('Delete "${playlist['name'] ?? 'Playlist'}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final updated = savedAudioPlaylists
        .where((item) => item['id'] != playlist['id'])
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (mounted) setState(() => savedAudioPlaylists = updated);
  }

  void _showSavedPlaylists() {
    var searchQuery = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final filteredPlaylists = savedAudioPlaylists.where((playlist) {
            final name = (playlist['name'] as String? ?? 'Playlist').toLowerCase();
            return name.contains(searchQuery.toLowerCase());
          }).toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.65,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('My audio playlists',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (value) => setSheetState(() => searchQuery = value.trim()),
                      decoration: const InputDecoration(
                        hintText: 'Search playlists',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: playlistsLoading
                        ? const Center(child: CircularProgressIndicator())
                        : savedAudioPlaylists.isEmpty
                            ? const Center(child: Text('No saved playlists yet.'))
                            : filteredPlaylists.isEmpty
                                ? const Center(child: Text('No matching playlists found.'))
                                : ListView.builder(
                                    itemCount: filteredPlaylists.length,
                                    itemBuilder: (context, index) {
                                      final playlist = filteredPlaylists[index];
                                      final tracks = playlist['tracks'] as List? ?? [];
                                      return ListTile(
                                        leading: const CircleAvatar(child: Icon(Icons.queue_music)),
                                        title: Text(playlist['name'] as String? ?? 'Playlist'),
                                        subtitle: Text('${tracks.length} tracks'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Edit playlist tracks',
                                              icon: const Icon(Icons.queue_music),
                                              onPressed: () => _editSavedPlaylistTracks(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Duplicate playlist',
                                              icon: const Icon(Icons.copy_outlined),
                                              onPressed: () => _duplicateSavedPlaylist(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Rename playlist',
                                              icon: const Icon(Icons.edit_outlined),
                                              onPressed: () => _renameSavedPlaylist(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Delete playlist',
                                              icon: const Icon(Icons.delete_outline),
                                              onPressed: () => _deleteSavedPlaylist(playlist),
                                            ),
                                          ],
                                        ),
                                        onTap: () {
                                          Navigator.of(sheetContext).pop();
                                          _openSavedPlaylist(playlist);
                                        },
                                      );
                                    },
                                  ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _scanDevice() async {
    if (loading) return;

    setState(() {
      loading = true;
      permissionDenied = false;
      errorMessage = null;
      loadingMore = false;
      videos = [];
      audios = [];
      videoPage = 0;
      audioPage = 0;
      hasMoreVideos = true;
      hasMoreAudios = true;
    });

    try {
      final permission = await PhotoManager.requestPermissionExtend();

      if (!permission.isAuth && !permission.hasAccess) {
        if (!mounted) return;
        setState(() {
          permissionDenied = true;
          loading = false;
        });
        return;
      }

      final videoPaths = await PhotoManager.getAssetPathList(
        type: RequestType.video,
        onlyAll: true,
      );

      final audioPaths = await PhotoManager.getAssetPathList(
        type: RequestType.audio,
        onlyAll: true,
      );

      videoPath = videoPaths.isEmpty ? null : videoPaths.first;
      audioPath = audioPaths.isEmpty ? null : audioPaths.first;

      final videoList = videoPath == null
          ? <AssetEntity>[]
          : await videoPath!.getAssetListPaged(
              page: 0,
              size: 60,
            );

      final audioList = audioPath == null
          ? <AssetEntity>[]
          : await audioPath!.getAssetListPaged(
              page: 0,
              size: 60,
            );

      if (!mounted) return;

      setState(() {
        videos = videoList;
        audios = audioList;
        hasMoreVideos = videoList.length == 60;
        hasMoreAudios = audioList.length == 60;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            'Could not scan device media. Please try again.';
        loading = false;
      });
    }
  }

  Future<void> _loadMoreDeviceMedia() async {
    if (loadingMore) return;

    final isVideo = mediaTab == 0;
    final path = isVideo ? videoPath : audioPath;
    final hasMore = isVideo ? hasMoreVideos : hasMoreAudios;

    if (path == null || !hasMore) return;

    setState(() {
      loadingMore = true;
    });

    try {
      final nextPage = isVideo ? videoPage + 1 : audioPage + 1;

      final newItems = await path.getAssetListPaged(
        page: nextPage,
        size: 60,
      );

      if (!mounted) return;

      setState(() {
        if (isVideo) {
          videos.addAll(newItems);
          videoPage = nextPage;
          hasMoreVideos = newItems.length == 60;
        } else {
          audios.addAll(newItems);
          audioPage = nextPage;
          hasMoreAudios = newItems.length == 60;
        }

        loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loadingMore = false;
        errorMessage = 'Could not load more media. Please try again.';
      });
    }
  }


  Future<void> _playAudioAssets(List<AssetEntity> assets) async {
    final files = <File>[];
    final titles = <String>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file == null) continue;
      files.add(file);
      titles.add(asset.title ?? 'Audio');
    }
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No playable audio files were found.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MusicPlayerScreen(files: files, titles: titles),
    ));
  }

  void _toggleAudioSelection(AssetEntity asset) {
    setState(() {
      if (!selectedAudioIds.add(asset.id)) {
        selectedAudioIds.remove(asset.id);
      }
    });
  }

  Future<void> _openDeviceAsset(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This media file is not available.')),
      );
      return;
    }
    if (mediaTab == 0) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: file, title: asset.title ?? 'Video'),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [file],
          titles: [asset.title ?? 'Audio'],
        ),
      ));
    }
  }

  Future<void> _openDownloaded(DownloadItem item) async {
    if (mediaTab == 0) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: File(item.path), title: item.name),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [File(item.path)],
          titles: [item.name],
        ),
      ));
    }
  }

@override
Widget build(BuildContext context) {
  final sourceItems = mediaTab == 0 ? videos : audios;

final deviceItems = sourceItems
    .where((asset) => (asset.title ?? '')
    .toLowerCase()
        .toLowerCase()
        .contains(librarySearch.toLowerCase()))
    .toList();

deviceItems.sort((a, b) => newestFirst
    ? b.createDateTime.compareTo(a.createDateTime)
    : a.createDateTime.compareTo(b.createDateTime));

final hasMoreDeviceItems =
    mediaTab == 0 ? hasMoreVideos : hasMoreAudios;
  return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Library',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Phone media and completed downloads',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: loading ? null : _scanDevice,
                icon: const Icon(Icons.refresh),
                tooltip: 'Scan phone again',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.video_library_outlined),
                label: Text('Videos'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.audiotrack),
                label: Text('Audio'),
              ),
              ButtonSegment(
                value: 2,
                icon: Icon(Icons.download_done),
                label: Text('Downloads'),
              ),
            ],
            selected: {mediaTab},
            onSelectionChanged: (value) =>
                setState(() => mediaTab = value.first),
          ),
        ),        if (mediaTab != 2)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        librarySearch = value;
                      });
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search videos or audio...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: newestFirst ? 'Newest first' : 'Oldest first',
                  onPressed: () {
                    setState(() {
                      newestFirst = !newestFirst;
                    });
                  },
                  icon: Icon(
                    newestFirst
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        if (mediaTab == 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      selectingAudio = !selectingAudio;
                      if (!selectingAudio) selectedAudioIds.clear();
                    });
                  },
                  icon: Icon(selectingAudio ? Icons.close : Icons.checklist),
                  label: Text(selectingAudio ? 'Cancel selection' : 'Select tracks'),
                ),
                if (deviceItems.isNotEmpty && !selectingAudio)
                  IconButton(
                    tooltip: 'Save current tracks as playlist',
                    onPressed: () => _saveAudioPlaylist(deviceItems),
                    icon: const Icon(Icons.playlist_add),
                  ),
                IconButton(
                  tooltip: 'My saved playlists',
                  onPressed: _showSavedPlaylists,
                  icon: const Icon(Icons.library_music_outlined),
                ),
                const Spacer(),
                if (selectingAudio)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text('${selectedAudioIds.length} selected'),
                  ),
                if (selectingAudio && savedAudioPlaylists.isNotEmpty)
                  IconButton(
                    tooltip: 'Add selected tracks to playlist',
                    onPressed: selectedAudioIds.isEmpty ? null : _addSelectedTracksToPlaylist,
                    icon: const Icon(Icons.playlist_add_check),
                  ),
                FilledButton.icon(
                  onPressed: selectingAudio
                      ? (selectedAudioIds.isEmpty
                          ? null
                          : () => _playAudioAssets(deviceItems
                              .where((asset) => selectedAudioIds.contains(asset.id))
                              .toList()))
                      : (deviceItems.isEmpty
                          ? null
                          : () => _playAudioAssets(deviceItems)),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(selectingAudio ? 'Play selected' : 'Play all'),
                ),
              ],
            ),
          ),
        Expanded(
          child: Builder(
            builder: (context) {
              if (loading) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (permissionDenied) {
                return EmptyTab(
                  icon: Icons.lock_outline,
                  title: 'Media permission needed',
                  message:
                      'Allow VideoHub Pro to access the phone media you choose.',
                  action: FilledButton(
                    onPressed: _scanDevice,
                    child: const Text('Grant permission'),
                  ),
                );
              }

              if (errorMessage != null) {
                return EmptyTab(
                  icon: Icons.error_outline,
                  title: 'Library scan failed',
                  message: errorMessage!,
                  action: FilledButton(
                    onPressed: _scanDevice,
                    child: const Text('Try again'),
                  ),
                );
              }

              if (mediaTab == 2) {
                return _buildDownloads();
              }

              if (deviceItems.isEmpty) {
                return EmptyTab(
                  icon: mediaTab == 0
                      ? Icons.video_library_outlined
                      : Icons.music_note,
                  title: 'No media found',
                  message:
                      'Media available to this app will appear here.',
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: deviceItems.length +
                    (hasMoreDeviceItems ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == deviceItems.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                      ),
                      child: Center(
                        child: loadingMore
                            ? const CircularProgressIndicator()
                            : FilledButton.icon(
                                onPressed: _loadMoreDeviceMedia,
                                icon: const Icon(Icons.expand_more),
                                label: const Text('Load More'),
                              ),
                      ),
                    );
                  }

                  final asset = deviceItems[index];
                  return _DeviceMediaTile(
                    asset: asset,
                    onTap: () => selectingAudio && mediaTab == 1
                        ? _toggleAudioSelection(asset)
                        : _openDeviceAsset(asset),
                    isSelected: selectedAudioIds.contains(asset.id),
                    onSelect: mediaTab == 1 && selectingAudio
                        ? () => _toggleAudioSelection(asset)
                        : null,
                  );
                },
              );
            },
          ),
        ),
      ],

    );
  }

  Widget _buildDownloads() {
    if (widget.downloads.isEmpty) {
      return const EmptyTab(
        icon: Icons.download_done,
        title: 'No completed downloads',
        message: 'Completed downloads will appear here.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: widget.downloads.length,
      itemBuilder: (context, index) {
        final item = widget.downloads[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Icon(
              item.kind == 'Audio' ? Icons.audiotrack : Icons.video_file,
            ),
            title: Text(item.name),
            subtitle: Text(item.kind),
            trailing: IconButton(
              icon: const Icon(Icons.play_arrow),
              onPressed: () => _openDownloaded(item),
            ),
            onTap: () => _openDownloaded(item),
          ),
        );
      },
    );
  }
}class _DeviceMediaTile extends StatelessWidget {
  const _DeviceMediaTile({
    required this.asset,
    required this.onTap,
    this.isSelected = false,
    this.onSelect,
  });

  final AssetEntity asset;
  final VoidCallback onTap;
  final bool isSelected;
  final VoidCallback? onSelect;

  String _duration(int seconds) {
    final d = Duration(seconds: seconds);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:'
          '${m.toString().padLeft(2, '0')}:'
          '${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final title = asset.title ?? 'Untitled media';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: SizedBox(
          width: 58,
          height: 58,
          child: asset.type == AssetType.video
              ? FutureBuilder<Uint8List?>(
                  future: asset.thumbnailDataWithSize(
                    const ThumbnailSize(180, 180),
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.data == null) {
                      return const ColoredBox(
                        color: Color(0xFF292B3A),
                        child: Icon(
                          Icons.video_file,
                          color: Colors.white,
                        ),
                      );
                    }
                    return Image.memory(
                      snapshot.data!,
                      fit: BoxFit.cover,
                    );
                  },
                )
              : const CircleAvatar(child: Icon(Icons.music_note)),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          asset.type == AssetType.video
              ? 'Video • ${_duration(asset.duration)}'
              : 'Audio • ${_duration(asset.duration)}',
        ),
        trailing: onSelect != null
            ? Checkbox(
                value: isSelected,
                onChanged: (_) => onSelect!(),
              )
            : const Icon(Icons.play_arrow),
        onTap: onTap,
      ),
    );
  }
}

  class SettingsTab extends StatelessWidget {
  const SettingsTab({
    super.key,
    required this.darkMode,
    required this.lightStyle,
    required this.onDarkModeChanged,
    required this.onLightStyleChanged,
    required this.maxConcurrentDownloads,
    required this.onMaxConcurrentDownloadsChanged,
    required this.wifiOnly,
    required this.onWifiOnlyChanged,
    required this.notificationsEnabled,
    required this.onNotificationsChanged,
    required this.autoPlayEnabled,
    required this.onAutoPlayChanged,
    required this.onGoogleSignIn,
    required this.onClearSearchHistory,
    required this.downloads,
    required this.onDeleteDownload,
  });

  final bool darkMode;
  final String lightStyle;
  final ValueChanged<bool> onDarkModeChanged;
  final ValueChanged<String> onLightStyleChanged;
  final int maxConcurrentDownloads;
  final ValueChanged<int> onMaxConcurrentDownloadsChanged;
  final bool wifiOnly;
  final ValueChanged<bool> onWifiOnlyChanged;
  final bool notificationsEnabled;
  final ValueChanged<bool> onNotificationsChanged;
  final bool autoPlayEnabled;
  final ValueChanged<bool> onAutoPlayChanged;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onClearSearchHistory;
  final List<DownloadItem> downloads;
  final Future<void> Function(DownloadItem) onDeleteDownload;

  Future<int> _calculateDownloadedBytes() async {
    var total = 0;
    for (final item in downloads.where((entry) => entry.status == 'Completed')) {
      final file = File(item.path);
      if (await file.exists()) total += await file.length();
    }
    return total;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Settings',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),

        // 1. ACCOUNT
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Account'),
            
            children: [
              StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, snapshot) {
                  final user = snapshot.data;

                  if (user == null) {
                    return const ListTile(
                      leading: CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text('Sign In / Create Account'),
                      subtitle: Text('Sign in to manage your account'),
                    );
                  }

                  return Column(
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          backgroundImage: user.photoURL != null
                              ? NetworkImage(user.photoURL!)
                              : null,
                          child: user.photoURL == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Text(user.displayName ?? 'User'),
                        subtitle: Text(user.email ?? ''),
                        trailing: IconButton(
                          tooltip: 'Sign out',
                          icon: const Icon(Icons.logout),
                          onPressed: () async {
                            await FirebaseAuth.instance.signOut();
                            await GoogleSignIn.instance.signOut();
                          },
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Account Details'),
                        subtitle: const Text('View your profile information'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Account Details'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Name: ${user.displayName ?? 'Not set'}'),
                                  const SizedBox(height: 8),
                                  Text('Email: ${user.email ?? 'Not available'}'),
                                  const SizedBox(height: 8),
                                  Text('Email verified: ${user.emailVerified ? 'Yes' : 'No'}'),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.manage_accounts_outlined),
                        title: const Text('Manage Account'),
                        subtitle: const Text('View sign-in and security information'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          final providers = user.providerData
                              .map((provider) => provider.providerId)
                              .toSet()
                              .join(', ');
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Manage Account'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Sign-in method: ${providers.isEmpty ? 'Unknown' : providers}'),
                                  const SizedBox(height: 8),
                                  Text('Account ID: ${user.uid}'),
                                  const SizedBox(height: 8),
                                  const Text('Your account is securely managed by Firebase.'),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
                            StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, snapshot) {
                  if (snapshot.data != null) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        OutlinedButton.icon(
                          onPressed: onGoogleSignIn,
                          icon: Image.asset(
                            'assets/images/g-logo.png',
                            width: 24,
                            height: 24,
                          ),
                          label: const Text('Continue with Google'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) =>
                                  const EmailAuthDialog(),
                            );
                          },
                          icon: const Icon(Icons.email_outlined),
                          label: const Text('Continue with Email'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),

        // 2. APPEARANCE
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Appearance'),
            
            children: [
              SwitchListTile(
                title: const Text('Dark mode'),
                subtitle: const Text(
                  'Use the premium dark appearance',
                ),
                value: darkMode,
                onChanged: onDarkModeChanged,
              ),
              const Divider(),
              const ListTile(
                title: Text('Light theme styles'),
                subtitle: Text('Choose a style for light mode'),
              ),
              for (final style in ['Classic', 'Minimal', 'Ocean'])
                RadioListTile<String>(
                  title: Text(style),
                  value: style,
                  groupValue: lightStyle,
                  onChanged: (value) {
                    if (value != null) {
                      onLightStyleChanged(value);
                    }
                  },
                ),
            ],
          ),
        ),

        // 3. DOWNLOAD SETTINGS
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Download Settings'),
            
            children: [
              ListTile(
                title: const Text('Simultaneous downloads'),
                subtitle: const Text(
                  'Maximum 5 downloads at a time',
                ),
                trailing: DropdownButton<int>(
                  value: maxConcurrentDownloads,
                  items: List.generate(
                    5,
                    (index) => DropdownMenuItem<int>(
                      value: index + 1,
                      child: Text('${index + 1}'),
                    ),
                  ),
                  onChanged: (value) {
                    if (value != null) {
                      onMaxConcurrentDownloadsChanged(value);
                    }
                  },
                ),
              ),
              SwitchListTile(
                title: const Text('Wi-Fi Only'),
                subtitle: Text(
                  wifiOnly
                      ? 'Downloads only on Wi-Fi'
                      : 'Mobile data is allowed',
                ),
                value: wifiOnly,
                onChanged: onWifiOnlyChanged,
              ),
            ],
          ),
        ),

        // 4. GENERAL SETTINGS
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('General Settings'),
           
            children: [
              SwitchListTile(
                title: const Text('Notifications'),
                subtitle: const Text('Enable app notifications'),
                value: notificationsEnabled,
                onChanged: onNotificationsChanged,
              ),
              SwitchListTile(
                title: const Text('Auto-play'),
                subtitle: const Text('Automatically play videos'),
                value: autoPlayEnabled,
                onChanged: onAutoPlayChanged,
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Clear Search History'),
                subtitle: const Text(
                  'Remove saved recent searches',
                ),
                trailing: const Icon(Icons.delete_outline),
                onTap: onClearSearchHistory,
              ),
            ],
          ),
        ),

        // 5. STORAGE
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.storage_outlined),
            title: const Text('Storage'),
            children: [
              StorageSettingsPanel(
                downloads: downloads,
                onDeleteDownload: onDeleteDownload,
              ),
            ],
          ),
        ),

        // 6. ABOUT
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About'),
            
            children: [
              const ListTile(
                leading: Icon(Icons.ondemand_video_outlined),
                title: Text('VideoHub Pro'),
                subtitle: Text('Your personal media browsing and download manager'),
              ),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('App version'),
                subtitle: Text('Version 1.0.0 • Build 2'),
              ),
              const ListTile(
                leading: Icon(Icons.play_circle_outline),
                title: Text('Media experience'),
                subtitle: Text(
                  'Browse and play supported videos, manage your downloads, '
                  'and organize your media in one place.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.download_done_outlined),
                title: Text('Downloads'),
                subtitle: Text(
                  'Downloaded files are managed in your device storage. '
                  'Only download content you own or are authorized to save.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.palette_outlined),
                title: Text('Personalization'),
                subtitle: Text(
                  'Choose dark mode or one of the available light theme styles.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.security_outlined),
                title: Text('Account and privacy'),
                subtitle: Text(
                  'Sign-in is handled securely through Firebase Authentication. '
                  'Review app permissions and account settings on your device.',
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Text(
                  'VideoHub Pro • Made for your media experience',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
      
class StorageSettingsPanel extends StatefulWidget {
  const StorageSettingsPanel({
    super.key,
    required this.downloads,
    required this.onDeleteDownload,
  });

  final List<DownloadItem> downloads;
  final Future<void> Function(DownloadItem) onDeleteDownload;

  @override
  State<StorageSettingsPanel> createState() => _StorageSettingsPanelState();
}

class _StorageSettingsPanelState extends State<StorageSettingsPanel> {
  final Set<String> selectedPaths = {};
  bool largestFirst = false;
  int refreshKey = 0;
  String? selectedFolderUri;

  @override
  void initState() {
    super.initState();
    _loadSelectedFolder();
  }

  Future<void> _loadSelectedFolder() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => selectedFolderUri = prefs.getString('customDownloadTreeUri'));
  }

  Future<void> _chooseDownloadFolder() async {
    try {
      final uri = await downloadStorageChannel.invokeMethod<String>('chooseDownloadFolder');
      if (uri == null || uri.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('customDownloadTreeUri', uri);
      if (!mounted) return;
      setState(() => selectedFolderUri = uri);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Download folder updated for new downloads.')),
      );
    } on PlatformException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not select folder.')),
      );
    }
  }

  Future<void> _resetDownloadFolder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('customDownloadTreeUri');
    if (!mounted) return;
    setState(() => selectedFolderUri = null);
  }

  Future<int> _fileSize(DownloadItem item) async {
    final file = File(item.path);
    if (!await file.exists()) return 0;
    return await file.length();
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _deleteSelected(List<DownloadItem> completed) async {
    final targets = completed
        .where((item) => selectedPaths.contains(item.path))
        .toList();
    if (targets.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete selected downloads?'),
        content: Text('Delete ${targets.length} selected file(s) from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final item in targets) {
      await widget.onDeleteDownload(item);
    }
    if (!mounted) return;
    setState(() {
      selectedPaths.clear();
      refreshKey++;
    });
  }

  Future<void> _clearAll(List<DownloadItem> completed) async {
    if (completed.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear all downloads?'),
        content: Text('Delete all ${completed.length} completed downloaded file(s)? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final item in completed) {
      await widget.onDeleteDownload(item);
    }
    if (!mounted) return;
    setState(() {
      selectedPaths.clear();
      refreshKey++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final completed = widget.downloads
        .where((item) => item.status == 'Completed')
        .toList();

    return FutureBuilder<List<int>>(
      key: ValueKey(refreshKey),
      future: Future.wait(completed.map(_fileSize)),
      builder: (context, snapshot) {
        final sizes = snapshot.data ?? List<int>.filled(completed.length, 0);
        final totalBytes = sizes.fold<int>(0, (sum, size) => sum + size);
        final indexed = List.generate(completed.length, (index) => index);
        if (largestFirst && snapshot.hasData) {
          indexed.sort((a, b) => sizes[b].compareTo(sizes[a]));
        }

        return Column(
          children: [
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: const Text('Download location'),
              subtitle: Text(
                selectedFolderUri == null
                    ? 'Internal Storage/Download/VideoHub Pro'
                    : 'Custom folder selected',
              ),
              trailing: TextButton(
                onPressed: _chooseDownloadFolder,
                child: const Text('Change'),
              ),
            ),
            if (selectedFolderUri != null)
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Use default folder'),
                subtitle: const Text('Download/VideoHub Pro'),
                onTap: _resetDownloadFolder,
              ),
            ListTile(
              leading: const Icon(Icons.phone_android),
              title: const Text('Downloaded files'),
              subtitle: Text(
                snapshot.connectionState == ConnectionState.waiting
                    ? 'Calculating storage…'
                    : '${completed.length} files • ${_formatBytes(totalBytes)} used',
              ),
              trailing: IconButton(
                tooltip: 'Refresh storage',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() => refreshKey++),
              ),
            ),
            if (completed.isNotEmpty) ...[
              ListTile(
                leading: const Icon(Icons.sort),
                title: const Text('Sort by largest file'),
                trailing: Switch(
                  value: largestFirst,
                  onChanged: (value) => setState(() => largestFirst = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() {
                        if (selectedPaths.length == completed.length) {
                          selectedPaths.clear();
                        } else {
                          selectedPaths
                            ..clear()
                            ..addAll(completed.map((item) => item.path));
                        }
                      }),
                      child: Text(
                        selectedPaths.length == completed.length
                            ? 'Deselect all'
                            : 'Select all',
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: selectedPaths.isEmpty
                          ? null
                          : () => _deleteSelected(completed),
                      icon: const Icon(Icons.delete_outline),
                      label: Text('Delete selected (${selectedPaths.length})'),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined),
                title: const Text('Clear all downloads'),
                subtitle: const Text('Delete every completed download'),
                onTap: () => _clearAll(completed),
              ),
            ],
            if (completed.isEmpty)
              const ListTile(
                leading: Icon(Icons.folder_open_outlined),
                title: Text('No completed downloads'),
                subtitle: Text('Your downloaded media will appear here.'),
              ),
            for (final index in indexed)
              CheckboxListTile(
                value: selectedPaths.contains(completed[index].path),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    selectedPaths.add(completed[index].path);
                  } else {
                    selectedPaths.remove(completed[index].path);
                  }
                }),
                secondary: const Icon(Icons.insert_drive_file_outlined),
                title: Text(
                  completed[index].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  snapshot.hasData
                      ? _formatBytes(sizes[index])
                      : 'Checking file size…',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
          ],
        );
      },
    );
  }
}

class EmailAuthDialog extends StatefulWidget {
  const EmailAuthDialog({super.key});

  @override
  State<EmailAuthDialog> createState() =>
      _EmailAuthDialogState();
}

class _EmailAuthDialogState extends State<EmailAuthDialog> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isCreateAccount = false;
  bool isLoading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter email and password.'),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      if (isCreateAccount) {
        await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Authentication failed.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your email address first.'),
        ),
      );
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset email sent.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Could not send reset email.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        isCreateAccount ? 'Create Account' : 'Email Sign In',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
            if (!isCreateAccount)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: isLoading ? null : resetPassword,
                  child: const Text('Forgot Password?'),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isLoading ? null : submit,
                child: isLoading
                    ? const CircularProgressIndicator()
                    : Text(
                        isCreateAccount
                            ? 'Create Account'
                            : 'Sign In',
                      ),
              ),
            ),
            TextButton(
              onPressed: isLoading
                  ? null
                  : () {
                      setState(() {
                        isCreateAccount = !isCreateAccount;
                      });
                    },
              child: Text(
                isCreateAccount
                    ? 'Already have an account? Sign In'
                    : 'Create a new account',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FeatureTile extends StatelessWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(subtitle),
        ),
      );
}

class EmptyTab extends StatelessWidget {
  const EmptyTab({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 62, color: Colors.grey),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              if (action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      );
}
class ClipsTab extends StatefulWidget {
  const ClipsTab({
    super.key,
    required this.videos,
    required this.onVideoTap,
    this.onLoadMore,
  });

  final List<Map<String, String>> videos;
  final Future<void> Function(String) onVideoTap;
  final Future<void> Function()? onLoadMore;

  @override
  State<ClipsTab> createState() => _ClipsTabState();
}
  



class _ClipsTabState extends State<ClipsTab>
    with SingleTickerProviderStateMixin {
  late TabController tabController;

  final List<String> categories = [
    'All',
    'Entertainment',
    'Music',
    'Comedy',
    'Sports',
    'Education',
  ];

  String selectedCategory = 'All';
  String selectedPlatform = 'YouTube';
int _durationSeconds(String value) {
  final match = RegExp(
    r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
  ).firstMatch(value);

  if (match == null) return 999999;

  final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
  final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
  final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;

  return hours * 3600 + minutes * 60 + seconds;
}

List<Map<String, String>> get shortVideos {
  return widget.videos.where((video) {
    return _durationSeconds(video['duration'] ?? '') <= 180;
  }).toList();
}
  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    tabController.dispose();
    super.dispose();
  }
Widget _platformButton(
  String name,
  IconData icon,
) {
  final bool isSelected = selectedPlatform == name;

  return InkWell(
    onTap: () {
      setState(() {
        selectedPlatform = name;
        tabController.animateTo(0);
      });
    },
    borderRadius: BorderRadius.circular(12),
    child: Container(
      width: 145,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.grey.shade300,
          width: isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 34),
          const SizedBox(height: 8),
          Text(name),
        ],
      ),
    ),
  );
}
  Widget emptyClips(String title, String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.video_collection_outlined,
            size: 65,
            color: Colors.grey,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Clips',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.search),
              ),
            ],
          ),
        ),
        SizedBox(
  height: 100,
  child: ListView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    children: [
  _platformButton('YouTube', Icons.play_circle_fill),
  _platformButton('Facebook', Icons.facebook),
  _platformButton('Instagram', Icons.camera_alt),
  _platformButton('Google', Icons.language),
  _platformButton('Dailymotion', Icons.ondemand_video),
  _platformButton('TikTok', Icons.music_video),
],
  ),
),TabBar(
          controller: tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'For You'),
            Tab(text: 'Following'),
            Tab(text: 'Trending'),
            Tab(text: 'Categories'),
            Tab(text: 'Saved'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              ListView.builder(
  padding: const EdgeInsets.all(12),
  itemCount: shortVideos.isEmpty ? 1 : shortVideos.length,
  itemBuilder: (context, index) {
    if (shortVideos.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text('No short videos available'),
        ),
      );
    }

    final video = shortVideos[index];;

        return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          SizedBox(
            width: 90,
            height: 160,
            child: Image.network(
              video['thumbnail'] ?? '',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.video_library, size: 45),
            ),
          ),
          Expanded(
            child: ListTile(
              title: Text(
                video['title'] ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(video['channel'] ?? ''),
              onTap: () =>
                  widget.onVideoTap(video['id'] ?? ''),
            ),
          ),
        ],
      ),
    );
    
  },
),
              emptyClips(
                'Following',
                'Videos from followed creators will appear here.',
              ),
              emptyClips(
                'Trending',
                'Popular clips will appear here.',
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Explore Categories',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  
Wrap(
  spacing: 10,
  runSpacing: 10,
  children: categories.map((category) {
    final icons = {
      'All': Icons.apps,
      'Entertainment': Icons.movie_outlined,
      'Music': Icons.music_note,
      'Comedy': Icons.sentiment_very_satisfied,
      'Sports': Icons.sports,
      'Education': Icons.school_outlined,
    };

    return ChoiceChip(
      avatar: Icon(
        icons[category] ?? Icons.video_library,
        size: 18,
      ),
      label: Text(category),
      selected: selectedCategory == category,
      onSelected: (selected) {
        if (!selected) return;
        setState(() {
          selectedCategory = category;
        });
      },
    );
  }).toList(),
),

                  const SizedBox(height: 24),
                  emptyClips(
                    selectedCategory,
                    'Clips from this category will appear here.',
                  ),
                ],
              ),
              emptyClips(
                'Saved Clips',
                'Your saved clips will appear here.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}


class MusicPlayerScreen extends StatefulWidget {
  const MusicPlayerScreen({
    super.key,
    required this.files,
    required this.titles,
    this.initialIndex = 0,
    this.temporaryPreview = false,
  });

  final List<File> files;
  final List<String> titles;
  final int initialIndex;
  final bool temporaryPreview;

  @override
  State<MusicPlayerScreen> createState() => _MusicPlayerScreenState();
}

class _MusicPlayerScreenState extends State<MusicPlayerScreen> {
  late final ja.AudioPlayer player;
  bool loading = true;
  String? errorMessage;
  bool shuffleEnabled = false;
  ja.LoopMode loopMode = ja.LoopMode.off;
  double playbackSpeed = 1.0;
  double playerVolume = 1.0;
  double lastAudibleVolume = 1.0;
  Timer? sleepTimer;
  int? sleepTimerMinutes;

  @override
  void initState() {
    super.initState();
    player = ja.AudioPlayer();
    _loadPlaylist();
  }

  Future<void> _loadPlaylist() async {
    try {
      final sources = <ja.AudioSource>[];
      for (var i = 0; i < widget.files.length; i++) {
        final file = widget.files[i];
        if (!await file.exists()) continue;
        final title = i < widget.titles.length ? widget.titles[i] : file.uri.pathSegments.last;
        sources.add(ja.AudioSource.file(
          file.path,
          tag: MediaItem(
            id: file.path,
            title: title,
            album: 'VideoHub Pro',
          ),
        ));
      }
      if (sources.isEmpty) {
        throw Exception('Audio file is not available.');
      }
      await player.setAudioSources(
        sources,
        initialIndex: widget.initialIndex.clamp(0, sources.length - 1),
      );
      final prefs = await SharedPreferences.getInstance();
      final savedLoopMode = switch (prefs.getString('musicPlayerLoopMode')) {
        'all' => ja.LoopMode.all,
        'one' => ja.LoopMode.one,
        _ => ja.LoopMode.off,
      };
      final savedShuffle = prefs.getBool('musicPlayerShuffle') ?? false;
      final savedVolume = (prefs.getDouble('musicPlayerVolume') ?? 1.0)
          .clamp(0.0, 1.0);
      final savedSpeed = (prefs.getDouble('musicPlayerSpeed') ?? 1.0)
          .clamp(0.25, 3.0);
      await player.setLoopMode(savedLoopMode);
      await player.setShuffleModeEnabled(savedShuffle);
      await player.setVolume(savedVolume);
      await player.setSpeed(savedSpeed);
      if (!mounted) return;
      setState(() {
        loopMode = savedLoopMode;
        shuffleEnabled = savedShuffle;
        playerVolume = savedVolume;
        playbackSpeed = savedSpeed;
        if (savedVolume > 0) lastAudibleVolume = savedVolume;
        loading = false;
      });
      unawaited(player.play());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        loading = false;
        errorMessage = 'Could not play this audio: $error';
      });
    }
  }

  Future<void> _showTrackInfo() async {
    final index = player.currentIndex ?? 0;
    if (index < 0 || index >= widget.files.length) return;
    final file = widget.files[index];
    final title = index < widget.titles.length
        ? widget.titles[index]
        : file.uri.pathSegments.last;
    String fileSize = 'Unavailable';
    String modified = 'Unavailable';
    try {
      final stat = await file.stat();
      fileSize = stat.size < 1024 * 1024
          ? '${(stat.size / 1024).toStringAsFixed(1)} KB'
          : '${(stat.size / (1024 * 1024)).toStringAsFixed(2)} MB';
      modified = stat.modified.toLocal().toString();
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Track information',
                  style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(sheetContext).textTheme.titleMedium),
              const SizedBox(height: 12),
              _infoRow('File name', file.uri.pathSegments.last),
              _infoRow('File size', fileSize),
              _infoRow('Location', file.parent.path),
              _infoRow('Last modified', modified),
              _infoRow('Duration', player.duration == null
                  ? 'Unavailable'
                  : _time(player.duration!)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 104, child: Text(label,
              style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _showQueue() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.65,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('Playing queue',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    Text('${widget.files.length} tracks'),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: StreamBuilder<ja.SequenceState?>(
                  stream: player.sequenceStateStream,
                  builder: (context, snapshot) {
                    final currentIndex = snapshot.data?.currentIndex ?? 0;
                    return ListView.builder(
                      itemCount: widget.files.length,
                      itemBuilder: (context, index) {
                        final trackTitle = index < widget.titles.length
                            ? widget.titles[index]
                            : widget.files[index].uri.pathSegments.last;
                        final isCurrent = index == currentIndex;
                        return ListTile(
                          leading: Icon(
                            isCurrent ? Icons.equalizer : Icons.music_note,
                            color: isCurrent ? Theme.of(context).colorScheme.primary : null,
                          ),
                          title: Text(trackTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: isCurrent ? const Text('Now playing') : null,
                          trailing: isCurrent ? const Icon(Icons.volume_up) : null,
                          onTap: () {
                            player.seek(Duration.zero, index: index);
                            Navigator.of(sheetContext).pop();
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseCustomSleepTimer() async {
    final controller = TextEditingController();
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Custom sleep timer'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Minutes',
            hintText: 'Enter 1–180',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 1 || value > 180) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Start timer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (minutes != null && mounted) _setSleepTimer(minutes);
  }

  void _setSleepTimer(int minutes) {
    sleepTimer?.cancel();
    if (minutes == 0) {
      if (mounted) setState(() => sleepTimerMinutes = null);
      return;
    }
    setState(() => sleepTimerMinutes = minutes);
    sleepTimer = Timer(Duration(minutes: minutes), () async {
      await player.pause();
      if (mounted) setState(() => sleepTimerMinutes = null);
    });
  }

  void _seekBy(Duration offset) {
    final duration = player.duration;
    final target = player.position + offset;
    final bounded = target < Duration.zero
        ? Duration.zero
        : duration != null && target > duration
            ? duration
            : target;
    player.seek(bounded);
  }

  Future<void> _setPlayerVolume(double volume) async {
    await player.setVolume(volume);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('musicPlayerVolume', volume);
    if (mounted) {
      setState(() {
        playerVolume = volume;
        if (volume > 0) lastAudibleVolume = volume;
      });
    }
  }

  Future<void> _toggleMute() async {
    if (playerVolume > 0) {
      lastAudibleVolume = playerVolume;
      await _setPlayerVolume(0);
    } else {
      await _setPlayerVolume(lastAudibleVolume > 0 ? lastAudibleVolume : 1.0);
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    await player.setSpeed(speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('musicPlayerSpeed', speed);
    if (mounted) setState(() => playbackSpeed = speed);
  }

  Future<void> _toggleShuffle() async {
    final value = !shuffleEnabled;
    await player.setShuffleModeEnabled(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('musicPlayerShuffle', value);
    if (mounted) setState(() => shuffleEnabled = value);
  }

  Future<void> _cycleRepeat() async {
    final next = switch (loopMode) {
      ja.LoopMode.off => ja.LoopMode.all,
      ja.LoopMode.all => ja.LoopMode.one,
      ja.LoopMode.one => ja.LoopMode.off,
    };
    await player.setLoopMode(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('musicPlayerLoopMode', switch (next) {
      ja.LoopMode.all => 'all',
      ja.LoopMode.one => 'one',
      ja.LoopMode.off => 'off',
    });
    if (mounted) setState(() => loopMode = next);
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = value.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  Future<void> _disposePlayer() async {
    sleepTimer?.cancel();
    await player.dispose();
    if (widget.temporaryPreview) {
      for (final file in widget.files) {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    unawaited(_disposePlayer());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.titles.isNotEmpty ? widget.titles.first : 'Now Playing';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Music Player'),
        actions: [
          IconButton(
            tooltip: 'Track information',
            onPressed: loading || errorMessage != null ? null : _showTrackInfo,
            icon: const Icon(Icons.info_outline),
          ),
          PopupMenuButton<int>(
            tooltip: sleepTimerMinutes == null
                ? 'Sleep timer'
                : 'Sleep timer: ${sleepTimerMinutes} min',
            onSelected: (minutes) {
              if (minutes == -1) {
                _chooseCustomSleepTimer();
              } else {
                _setSleepTimer(minutes);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<int>(value: 0, child: Text('Cancel sleep timer')),
              const PopupMenuItem<int>(value: -1, child: Text('Custom minutes…')),
              const PopupMenuDivider(),
              for (final minutes in [15, 30, 45, 60])
                PopupMenuItem<int>(value: minutes, child: Text('$minutes minutes')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                Icons.bedtime_outlined,
                color: sleepTimerMinutes == null
                    ? null
                    : Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          PopupMenuButton<double>(
            tooltip: 'Playback speed',
            initialValue: playbackSpeed,
            onSelected: _setPlaybackSpeed,
            itemBuilder: (context) => [
              for (final speed in [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0])
                PopupMenuItem<double>(
                  value: speed,
                  child: Row(
                    children: [
                      if (playbackSpeed == speed)
                        const Icon(Icons.check, size: 18)
                      else
                        const SizedBox(width: 18),
                      const SizedBox(width: 8),
                      Text('${speed}x'),
                    ],
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(child: Text('${playbackSpeed}x')),
            ),
          ),
          if (widget.files.length > 1)
            IconButton(
              tooltip: 'Show playing queue',
              onPressed: _showQueue,
              icon: const Icon(Icons.queue_music),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : errorMessage != null
                  ? Center(child: Text(errorMessage!, textAlign: TextAlign.center))
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF25213F), Color(0xFF6558E8)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Icon(Icons.music_note_rounded,
                              size: 112, color: Colors.white),
                        ),
                        const SizedBox(height: 28),
                        StreamBuilder<ja.SequenceState?>(
                          stream: player.sequenceStateStream,
                          builder: (context, snapshot) {
                            final index = snapshot.data?.currentIndex ?? 0;
                            final currentTitle = index < widget.titles.length
                                ? widget.titles[index]
                                : title;
                            return Text(
                              currentTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge,
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        StreamBuilder<Duration>(
                          stream: player.positionStream,
                          builder: (context, positionSnapshot) {
                            final position = positionSnapshot.data ?? Duration.zero;
                            return StreamBuilder<Duration?>(
                              stream: player.durationStream,
                              builder: (context, durationSnapshot) {
                                final duration = durationSnapshot.data ?? Duration.zero;
                                final max = duration.inMilliseconds > 0
                                    ? duration.inMilliseconds.toDouble()
                                    : 1.0;
                                final value = position.inMilliseconds
                                    .toDouble()
                                    .clamp(0.0, max);
                                return Column(
                                  children: [
                                    Slider(
                                      value: value,
                                      max: max,
                                      onChanged: duration == Duration.zero
                                          ? null
                                          : (v) => player.seek(
                                              Duration(milliseconds: v.round())),
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(_time(position)),
                                        Text(_time(duration)),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Rewind 10 seconds',
                              onPressed: () => _seekBy(const Duration(seconds: -10)),
                              icon: const Icon(Icons.replay_10),
                            ),
                            const Text('10 sec'),
                            IconButton(
                              tooltip: 'Forward 10 seconds',
                              onPressed: () => _seekBy(const Duration(seconds: 10)),
                              icon: const Icon(Icons.forward_10),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Shuffle',
                              onPressed: _toggleShuffle,
                              color: shuffleEnabled
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                              icon: const Icon(Icons.shuffle),
                            ),
                            IconButton(
                              tooltip: 'Previous',
                              onPressed: widget.files.length > 1
                                  ? player.seekToPrevious
                                  : null,
                              icon: const Icon(Icons.skip_previous_rounded, size: 38),
                            ),
                            StreamBuilder<ja.PlayerState>(
                              stream: player.playerStateStream,
                              builder: (context, snapshot) {
                                final playing = snapshot.data?.playing ?? false;
                                final processing = snapshot.data?.processingState;
                                if (processing == ja.ProcessingState.loading ||
                                    processing == ja.ProcessingState.buffering) {
                                  return const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 30,
                                      height: 30,
                                      child: CircularProgressIndicator(strokeWidth: 3),
                                    ),
                                  );
                                }
                                return IconButton.filled(
                                  tooltip: playing ? 'Pause' : 'Play',
                                  iconSize: 42,
                                  onPressed: playing ? player.pause : player.play,
                                  icon: Icon(playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Next',
                              onPressed: widget.files.length > 1
                                  ? player.seekToNext
                                  : null,
                              icon: const Icon(Icons.skip_next_rounded, size: 38),
                            ),
                            IconButton(
                              tooltip: 'Repeat',
                              onPressed: _cycleRepeat,
                              color: loopMode == ja.LoopMode.off
                                  ? null
                                  : Theme.of(context).colorScheme.primary,
                              icon: Icon(loopMode == ja.LoopMode.one
                                  ? Icons.repeat_one
                                  : Icons.repeat),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            IconButton(
                              tooltip: playerVolume == 0 ? 'Unmute' : 'Mute',
                              onPressed: _toggleMute,
                              icon: Icon(playerVolume == 0
                                  ? Icons.volume_off
                                  : Icons.volume_down),
                            ),
                            Expanded(
                              child: Slider(
                                value: playerVolume,
                                min: 0,
                                max: 1,
                                divisions: 20,
                                onChanged: _setPlayerVolume,
                              ),
                            ),
                            const Icon(Icons.volume_up, size: 20),
                          ],
                        ),
                        StreamBuilder<ja.SequenceState?>(
                          stream: player.sequenceStateStream,
                          builder: (context, snapshot) {
                            final currentIndex = snapshot.data?.currentIndex ?? 0;
                            return Text(
                              widget.files.length > 1
                                  ? 'Track ${currentIndex + 1} of ${widget.files.length} • Playlist'
                                  : 'VideoHub Pro • Local audio',
                              style: Theme.of(context).textTheme.bodySmall,
                            );
                          },
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.file, required this.title});
  final File file;
  final String title;
  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final VideoPlayerController controller;
  bool ready = false, failed = false, controlsVisible = true, fullscreen = false;
  double playbackSpeed = 1.0, volume = 1.0;
  List<Map<String, dynamic>> subtitles = [];

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.file(widget.file);
    controller.addListener(_refresh);
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSpeed = prefs.getDouble('video_playback_speed') ?? 1.0;
      if (!mounted) return;
      playbackSpeed = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].contains(savedSpeed)
          ? savedSpeed
          : 1.0;
      await controller.initialize();
      if (!mounted) return;
      await controller.setVolume(volume);
      await controller.setPlaybackSpeed(playbackSpeed);
      setState(() => ready = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    setState(() => playbackSpeed = speed);
    await controller.setPlaybackSpeed(speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('video_playback_speed', speed);
  }

  void _refresh() { if (mounted) setState(() {}); }

  Future<void> _toggleFullscreen() async {
    setState(() => fullscreen = !fullscreen);
    if (fullscreen) {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _loadSubtitles() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['srt'], withData: true);
    if (picked == null || picked.files.single.bytes == null) return;
    final content = utf8.decode(picked.files.single.bytes!, allowMalformed: true);
    final blocks = content.replaceAll('\r', '').split(RegExp(r'\n\s*\n'));
    final parsed = <Map<String, dynamic>>[];
    final pattern = RegExp(r'(\d{2}):(\d{2}):(\d{2})[,\.](\d{3})\s*-->\s*(\d{2}):(\d{2}):(\d{2})[,\.](\d{3})');
    for (final block in blocks) {
      final lines = block.split('\n');
      final index = lines.indexWhere((line) => pattern.hasMatch(line));
      if (index < 0) continue;
      final match = pattern.firstMatch(lines[index]);
      if (match == null) continue;
      int ms(int h, int m, int sec, int milli) => ((h * 3600 + m * 60 + sec) * 1000) + milli;
      parsed.add({
        'start': ms(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!), int.parse(match[4]!)),
        'end': ms(int.parse(match[5]!), int.parse(match[6]!), int.parse(match[7]!), int.parse(match[8]!)),
        'text': lines.skip(index + 1).join('\n').trim(),
      });
    }
    if (mounted) setState(() => subtitles = parsed);
  }

  String get currentSubtitle {
    final now = controller.value.position.inMilliseconds;
    for (final item in subtitles) {
      if (now >= (item['start'] as int) && now <= (item['end'] as int)) return item['text'] as String;
    }
    return '';
  }

  String _time(Duration value) {
    final h = value.inHours;
    final m = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? h.toString() + ':' + m + ':' + sec : m + ':' + sec;
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    final duration = value.duration;
    final position = value.position > duration ? duration : value.position;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: fullscreen ? null : AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [IconButton(tooltip: 'Load subtitles', onPressed: _loadSubtitles, icon: const Icon(Icons.subtitles_outlined))],
      ),
      body: SafeArea(
        child: Center(
          child: failed
              ? const Text('This video could not be played.', style: TextStyle(color: Colors.white))
              : !ready
                  ? const CircularProgressIndicator()
                  : GestureDetector(
                      onTap: () => setState(() => controlsVisible = !controlsVisible),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AspectRatio(aspectRatio: value.aspectRatio > 0 ? value.aspectRatio : 16 / 9, child: VideoPlayer(controller)),
                          if (currentSubtitle.isNotEmpty)
                            Positioned(
                              left: 16, right: 16, bottom: controlsVisible ? 100 : 20,
                              child: IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(6)),
                                  child: Text(currentSubtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17)),
                                ),
                              ),
                            ),
                          if (controlsVisible)
                            Positioned.fill(
                              child: ColoredBox(
                                color: Colors.black.withValues(alpha: 0.16),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Align(alignment: Alignment.topRight, child: IconButton(color: Colors.white, onPressed: _loadSubtitles, icon: const Icon(Icons.subtitles))),
                                    IconButton.filled(
                                      iconSize: 44,
                                      onPressed: () => value.isPlaying ? controller.pause() : controller.play(),
                                      icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            children: [
                                              Text(_time(position), style: const TextStyle(color: Colors.white)),
                                              Expanded(
                                                child: Slider(
                                                  min: 0,
                                                  max: duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1,
                                                  value: position.inMilliseconds.clamp(0, duration.inMilliseconds > 0 ? duration.inMilliseconds : 1).toDouble(),
                                                  onChanged: (v) => controller.seekTo(Duration(milliseconds: v.round())),
                                                ),
                                              ),
                                              Text(_time(duration), style: const TextStyle(color: Colors.white)),
                                            ],
                                          ),
                                          Row(
                                            children: [
                                              IconButton(
                                                color: Colors.white,
                                                tooltip: volume > 0 ? 'Mute' : 'Unmute',
                                                onPressed: () {
                                                  final next = volume > 0 ? 0.0 : 1.0;
                                                  setState(() => volume = next);
                                                  controller.setVolume(next);
                                                },
                                                icon: Icon(volume > 0 ? Icons.volume_up : Icons.volume_off),
                                              ),
                                              SizedBox(
                                                width: 92,
                                                child: Slider(
                                                  min: 0,
                                                  max: 1,
                                                  value: volume.clamp(0.0, 1.0),
                                                  onChanged: (next) {
                                                    setState(() => volume = next);
                                                    controller.setVolume(next);
                                                  },
                                                ),
                                              ),
                                              const Spacer(),
                                              PopupMenuButton<double>(
                                                tooltip: 'Playback speed',
                                                initialValue: playbackSpeed,
                                                onSelected: _setPlaybackSpeed,
                                                itemBuilder: (_) => [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                                                    .map((speed) => PopupMenuItem(value: speed, child: Text(speed.toString() + 'x'))
                                                    ).toList(),
                                                child: Padding(padding: const EdgeInsets.all(12), child: Text(playbackSpeed.toString() + 'x', style: const TextStyle(color: Colors.white))),
                                              ),
                                              IconButton(color: Colors.white, tooltip: 'Fullscreen', onPressed: _toggleFullscreen, icon: Icon(fullscreen ? Icons.fullscreen_exit : Icons.fullscreen)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}

), '') +
          '.$sourceSuggestedExtension';
    }
    final customName = nameController.text.trim();
    if (customName.isNotEmpty) {
      final extension =
          fileName.contains('.') ? '.${fileName.split('.').last}' : '';
      fileName = _safeFileName(customName);
      if (!fileName.contains('.') && extension.isNotEmpty) {
        fileName += extension;
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final uniqueName =
        '${DateTime.now().millisecondsSinceEpoch}_$fileName';
    final item = DownloadItem(
      url: rawUrl,
      name: fileName,
      path: '${dir.path}/$uniqueName',
      kind: _kindFor(fileName),
    );

    if (!mounted) return;
    setState(() {
      items.insert(0, item);
      selectedTab = 3;
      urlController.clear();
      nameController.clear();
    });
    await _saveItems();
    _processQueue();
  }
void _setMaxConcurrentDownloads(int value) {
  setState(() {
    maxConcurrentDownloads = value;
  });
  widget.prefs.setInt('maxConcurrentDownloads', value);
  _processQueue();
}
  Future<void> _setWifiOnly(bool value) async {
  setState(() {
    wifiOnly = value;
  });

  await widget.prefs.setBool('wifiOnly', value);

  if (value && !_hasWifi) {
    for (final item in items) {
      if (item.status == 'Downloading') {
        item.status = 'Queued';
        cancelTokens[item]?.cancel('Waiting for Wi-Fi');
      }
    }

    await _saveItems();
  }

  _processQueue();
  }
 
  Future<void> _setNotificationsEnabled(bool value) async {
    bool permissionGranted = true;

    if (value) {
      final android = notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      permissionGranted =
          await android?.requestNotificationsPermission() ?? true;
    }

    if (!mounted) return;

    setState(() {
      notificationsEnabled = value && permissionGranted;
    });

    await widget.prefs.setBool(
      'notificationsEnabled',
      notificationsEnabled,
    );

    if (value && !permissionGranted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification permission was not granted.'),
        ),
      );
    }
  }


Future<void> _setAutoPlayEnabled(bool value) async {
  setState(() {
    autoPlayEnabled = value;
  });
  await widget.prefs.setBool('autoPlayEnabled', value);
}
  Future<void> _moveQueuedDownload(DownloadItem item, int direction) async {
    if (item.status != 'Queued') return;
    final queuedIndexes = <int>[];
    for (var i = 0; i < items.length; i++) {
      if (items[i].status == 'Queued') queuedIndexes.add(i);
    }
    final currentIndex = queuedIndexes.indexOf(items.indexOf(item));
    final targetIndex = currentIndex + direction;
    if (currentIndex < 0 || targetIndex < 0 || targetIndex >= queuedIndexes.length) return;
    final from = queuedIndexes[currentIndex];
    final to = queuedIndexes[targetIndex];
    setState(() {
      final moved = items.removeAt(from);
      items.insert(to, moved);
    });
    await _saveItems();
    _processQueue();
  }

  void _processQueue() {
  if (processingQueue || !loaded || !networkReady) return;

  if (wifiOnly && !_hasWifi) return;

  processingQueue = true;

  while (activeDownloads < maxConcurrentDownloads) {
    if (wifiOnly && !_hasWifi) break;

    final index = items.indexWhere(
      (item) => item.status == 'Queued',
    );

    if (index == -1) break;

    final item = items[index];

    activeDownloads++;
    item.status = 'Downloading';
    _saveItems();

    _download(item).whenComplete(() {
      activeDownloads--;
      cancelTokens.remove(item);
      processingQueue = false;

      if (mounted) {
        setState(() {});
        _processQueue();
      }
    });
  }

  processingQueue = false;

  if (mounted) setState(() {});
  }
  Future<void> _download(DownloadItem item) async {
    final token = CancelToken();
    final stopwatch = Stopwatch()..start();
    var lastSampleTime = stopwatch.elapsedMilliseconds;
    var lastSampleBytes = 0;
    item.startedAt = DateTime.now();
    item.speedBytesPerSecond = 0;
    cancelTokens[item] = token;
    try {
      final partial = File(item.partialPath);
      var offset = await partial.exists() ? await partial.length() : 0;

      final response = await dio.get<ResponseBody>(
        item.url,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 10),
          headers: {
            'Accept': '*/*',
            if (offset > 0) 'Range': 'bytes=$offset-',
          },
        ),
      );

      final responseContentType =
          (response.headers.value(Headers.contentTypeHeader) ?? '').toLowerCase();
      final responseIsWebPage = responseContentType.contains('text/html') ||
          responseContentType.contains('application/xhtml+xml');
      if (responseIsWebPage) {
        await response.data?.stream.drain<void>();
        throw Exception(
          'The server returned a web page instead of a media file. Download cancelled.',
        );
      }

      final supportsResume = response.statusCode == 206;
      if (offset > 0 && !supportsResume) {
        offset = 0;
        if (await partial.exists()) await partial.delete();
      }

      final contentLength = int.tryParse(
            response.headers.value(Headers.contentLengthHeader) ?? '',
          ) ??
          -1;
      var total = contentLength > 0 ? contentLength + offset : -1;
      item.totalBytes = total;
      item.downloadedBytes = offset;
      final contentRange =
          response.headers.value('content-range') ?? '';
      final rangeMatch = RegExp(r'/(\d+)$').firstMatch(contentRange);
      if (rangeMatch != null) {
        total = int.tryParse(rangeMatch.group(1)!) ?? total;
      }
      item.totalBytes = total;

      final sink = partial.openSync(
        mode: offset > 0 ? FileMode.append : FileMode.write,
      );
      var received = offset;
      try {
        final stream = response.data?.stream;
        if (stream == null) {
          throw Exception('The server returned no file data.');
        }
        await for (final chunk in stream) {
          if (token.isCancelled) break;
          sink.writeFromSync(chunk);
          received += chunk.length;
          item.downloadedBytes = received;
          final nowMs = stopwatch.elapsedMilliseconds;
          final sampleMs = nowMs - lastSampleTime;
          if (sampleMs >= 400) {
            item.speedBytesPerSecond =
                (received - lastSampleBytes) * 1000 / sampleMs;
            lastSampleTime = nowMs;
            lastSampleBytes = received;
          }
          if (total > 0) {
            item.progress = (received / total).clamp(0.0, 1.0);
          }
          if (mounted) setState(() {});
        }
      } finally {
        sink.closeSync();
      }

      if (item.status == 'Paused' || token.isCancelled) {
        await _saveItems();
        return;
      }

      if (total > 0 && received < total) {
        throw Exception('Download ended before the full file was received.');
      }

      final destination = File(item.path);
      if (await destination.exists()) await destination.delete();
      await partial.rename(item.path);
      item.progress = 1;
      item.downloadedBytes = received;
      if (total > 0) item.totalBytes = total;
      item.speedBytesPerSecond = 0;
      item.status = 'Completed';
      item.error = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        final customTreeUri = prefs.getString('customDownloadTreeUri');
        if (customTreeUri != null && customTreeUri.isNotEmpty) {
          item.publicUri = await downloadStorageChannel.invokeMethod<String>(
            'copyToChosenFolder',
            {
              'treeUri': customTreeUri,
              'sourcePath': item.path,
              'fileName': item.name,
              'mimeType': item.kind == 'Audio' ? 'audio/*' : 'video/*',
            },
          );
        } else {
          item.publicUri = await downloadStorageChannel.invokeMethod<String>(
            'copyToPublicDownloads',
            {
              'sourcePath': item.path,
              'fileName': item.name,
              'folder': item.kind == 'Audio' ? 'Music' : 'Videos',
            },
          );
        }
      } on PlatformException catch (e) {
        item.error = 'Saved in app storage; selected folder copy unavailable: ${e.message ?? 'Unknown error'}';
      }
    } on DioException catch (e) {
      if (item.status != 'Paused' && item.status != 'Cancelled' && !CancelToken.isCancel(e)) {
        item.status = 'Failed';
        item.error = e.message ?? 'Download failed';
      }
    } catch (e) {
      if (item.status != 'Paused') {
        item.status = 'Failed';
        item.error = e.toString();
      }
    }
    
    if (notificationsEnabled &&
        (item.status == 'Completed' || item.status == 'Failed')) {
      try {
        await notificationsPlugin.show(
          DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
          item.status == 'Completed'
              ? 'Download complete'
              : 'Download failed',
          item.status == 'Completed'
              ? '${item.name} is ready.'
              : '${item.name}: ${item.error ?? 'Download failed'}',
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'download_updates',
              'Download updates',
              channelDescription:
                  'Download completion and failure alerts',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
          ),
        );
      } catch (_) {}
    }

    stopwatch.stop();
    item.speedBytesPerSecond = 0;
    await _saveItems();
    if (mounted) setState(() {});

  
  }

  Future<void> _pauseItem(DownloadItem item) async {
    if (item.status != 'Downloading') return;
    setState(() => item.status = 'Paused');
    cancelTokens[item]?.cancel('Paused by user');
    await _saveItems();
  }

  Future<void> _resumeItem(DownloadItem item) async {
    if (item.status != 'Paused' && item.status != 'Failed' && item.status != 'Cancelled') return;
    final pending = items
        .where((entry) =>
            entry.status == 'Queued' || entry.status == 'Downloading')
        .length;
    if (pending >= 5) {
      _message('The queue already has 5 active or queued tasks.');
      return;
    }
    setState(() {
      item.status = 'Queued';
      item.error = null;
    });
    await _saveItems();
    _processQueue();
  }

  Future<void> _pauseAllDownloads() async {
    final activeItems = items.where((item) =>
        item.status == 'Downloading' || item.status == 'Queued').toList();
    if (activeItems.isEmpty) return;
    setState(() {
      for (final item in activeItems) {
        item.status = 'Paused';
        cancelTokens[item]?.cancel('Paused all by user');
      }
    });
    await _saveItems();
    if (mounted) _message('All active and queued downloads paused.');
  }

  Future<void> _resumeAllDownloads() async {
    final pending = items.where((item) =>
        item.status == 'Queued' || item.status == 'Downloading').length;
    final availableSlots = 5 - pending;
    if (availableSlots <= 0) {
      _message('The queue already has 5 active or queued tasks.');
      return;
    }
    final pausedItems = items.where((item) => item.status == 'Paused').take(availableSlots).toList();
    if (pausedItems.isEmpty) return;
    setState(() {
      for (final item in pausedItems) {
        item.status = 'Queued';
        item.error = null;
      }
    });
    await _saveItems();
    _processQueue();
    if (mounted) _message('Resumed ' + pausedItems.length.toString() + ' download(s).');
  }

  Future<void> _cancelItem(DownloadItem item) async {
    if (item.status != 'Queued' && item.status != 'Downloading') return;
    setState(() {
      item.status = 'Cancelled';
      item.error = null;
    });
    cancelTokens[item]?.cancel('Cancelled by user');
    await _saveItems();
    if (mounted) _message('Download cancelled. You can retry it from the menu.');
  }

  Future<void> _deleteItem(DownloadItem item) async {
    if (item.status == 'Downloading') {
      _message('Pause this download before deleting it.');
      return;
    }
    if (item.publicUri != null) {
      try {
        await downloadStorageChannel.invokeMethod<bool>(
          'deletePublicDownload', {'uri': item.publicUri},
        );
      } on PlatformException catch (_) {}
    }
    for (final path in [item.path, item.partialPath]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    setState(() => items.remove(item));
    await _saveItems();
  }

  Future<void> _openDownload(DownloadItem item) async {
    if (item.status != 'Completed') return;
    if (item.kind == 'Audio') {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [File(item.path)],
          titles: [item.name],
        ),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: File(item.path), title: item.name),
      ));
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  Future<void> _inspectMediaSource() async {
    final rawUrl = urlController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme) || uri.host.isEmpty) {
      _message('Enter a valid direct media URL first.');
      return;
    }
    if (isCheckingSource) return;
    if (mounted) {
      setState(() {
        isCheckingSource = true;
        sourceInfo = 'Checking source information...';
      });
    }
    try {
      final response = await dio.head<dynamic>(
        rawUrl,
        options: Options(
          followRedirects: true,
          receiveTimeout: const Duration(seconds: 8),
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final statusCode = response.statusCode ?? 0;
      final isUnavailable = statusCode < 200 || statusCode >= 400;
      final contentType = response.headers.value(Headers.contentTypeHeader) ?? 'Unavailable';
      final isWebPage = contentType.toLowerCase().contains('text/html') ||
          contentType.toLowerCase().contains('application/xhtml+xml');
      final normalizedType = contentType.toLowerCase().split(';').first.trim();
      final suggestedExtension = switch (normalizedType) {
        'audio/mpeg' => 'mp3',
        'audio/mp4' => 'm4a',
        'audio/aac' || 'audio/aacp' => 'aac',
        'audio/wav' || 'audio/x-wav' => 'wav',
        'audio/ogg' => 'ogg',
        'audio/flac' || 'audio/x-flac' => 'flac',
        'audio/opus' => 'opus',
        'video/mp4' => 'mp4',
        'video/webm' => 'webm',
        'video/quicktime' => 'mov',
        _ => '',
      };
      final rawLength = response.headers.value(Headers.contentLengthHeader);
      final length = int.tryParse(rawLength ?? '');
      final acceptsRanges = (response.headers.value('accept-ranges') ?? '').toLowerCase() == 'bytes';
      String sizeLabel = 'Unavailable';
      if (length != null && length >= 0) {
        final mb = length / (1024 * 1024);
        sizeLabel = mb >= 1 ? '${mb.toStringAsFixed(2)} MB' : '${(length / 1024).toStringAsFixed(1)} KB';
      }
      final result = isUnavailable
          ? 'Source check failed (HTTP $statusCode). Check the URL or access permission before queueing.'
          : isWebPage
              ? 'This link appears to be a web page, not a direct media file. Use an authorized direct media URL.'
              : 'Estimated file size: $sizeLabel\nMedia type: $contentType\nDetected type: ${normalizedType.startsWith('audio/') ? 'Audio' : normalizedType.startsWith('video/') ? 'Video' : 'Media (unconfirmed)'}\nResume support: ${acceptsRanges ? 'Reported by source' : 'Not reported'}\nQuality: Original source quality (no selectable variants reported).';
      if (mounted && urlController.text.trim() == rawUrl) {
        setState(() {
          sourceInfo = result;
          sourceCheckedUrl = rawUrl;
          sourceIsWebPage = isWebPage;
          sourceIsUnavailable = isUnavailable;
          sourceContentType = normalizedType;
          sourceSuggestedExtension = suggestedExtension;
        });
      }
    } catch (_) {
      if (mounted && urlController.text.trim() == rawUrl) {
        setState(() {
          sourceInfo = 'Source information unavailable. The server may not support HEAD requests. File size and quality options cannot be confirmed before download.';
          sourceCheckedUrl = rawUrl;
          sourceIsWebPage = false;
          sourceIsUnavailable = false;
          sourceContentType = '';
          sourceSuggestedExtension = '';
        });
      }
    } finally {
      if (mounted) setState(() => isCheckingSource = false);
    }
  }

  Future<void> _showAddDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add authorized media download'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlController,
                keyboardType: TextInputType.url,
                onChanged: (_) {
                  setState(() {
                    sourceInfo = 'Source information not checked yet.';
                    sourceCheckedUrl = '';
                    sourceIsWebPage = false;
                    sourceIsUnavailable = false;
                    sourceContentType = '';
                    sourceSuggestedExtension = '';
                  });
                },
                decoration: const InputDecoration(
                  labelText: 'Direct media URL',
                  hintText: 'https://example.com/video.mp4',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'File name (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: isCheckingSource ? null : _inspectMediaSource,
                  icon: isCheckingSource
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.info_outline),
                  label: Text(isCheckingSource ? 'Checking source...' : 'Check source information'),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(sourceInfo, style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Use a direct media file link that you own or are allowed to save. '
                'Protected streaming pages and restricted platform links are not supported. This direct-link downloader uses the source original quality; quality choices and estimated size are unavailable unless the source provides selectable variants or size metadata.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: isCheckingSource || sourceIsWebPage || sourceIsUnavailable ||
                    sourceCheckedUrl != urlController.text.trim()
                ? null
                : () {
                    Navigator.pop(dialogContext);
                    _addDownload();
                  },
            child: const Text('Add to queue'),
          ),
        ],
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    try {
      final GoogleSignInAccount googleUser =
          await GoogleSignIn.instance.authenticate();

      final GoogleSignInAuthentication googleAuth =
          googleUser.authentication;

      final idToken = googleAuth.idToken;

      if (idToken == null) {
        throw Exception('Google ID token is missing.');
      }

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );

      await FirebaseAuth.instance.signInWithCredential(
        credential,
      );

      if (!mounted) return;

      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Signed in as ${FirebaseAuth.instance.currentUser?.email ?? 'Google account'}',
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Firebase sign-in failed.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Google sign-in failed. Please try again.'),
        ),
      );
    }
  }
Future<void> _clearSearchHistory() async {
  await widget.prefs.remove('searchHistory');

  if (!mounted) return;

  setState(() {
    searchHistoryClearVersion++;
  });

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Search history cleared.'),
    ),
  );
}
  @override
  Widget build(BuildContext context) {
    final completed =
        items.where((item) => item.status == 'Completed').toList();
    final pages = [
        HomeTab(
    autoPlayEnabled: autoPlayEnabled,
          searchHistoryClearVersion: searchHistoryClearVersion,
    onExplore: () => setState(() => selectedTab = 1),
    onDownloads: () => setState(() => selectedTab = 3),
    onLibrary: () => setState(() => selectedTab = 3),
  ),
  ExploreTab(onAdd: () => setState(() => selectedTab = 3)),
  const EmptyTab(
    icon: Icons.sports_esports_outlined,
    title: 'Games',
    message: 'The Game Hub is coming soon.',
  ),
  DownloadsTab(
    items: items,
    onOpen: _openDownload,
    onPause: _pauseItem,
    onResume: _resumeItem,
    onCancel: _cancelItem,
    onPauseAll: _pauseAllDownloads,
    onResumeAll: _resumeAllDownloads,
    onDelete: _deleteItem,
    onMoveQueued: _moveQueuedDownload,
    onAdd: _showAddDialog,
  ),
  SettingsTab(
    darkMode: widget.darkMode,
    lightStyle: widget.lightStyle,
    onDarkModeChanged: widget.onDarkModeChanged,
    onLightStyleChanged: widget.onLightStyleChanged,
    maxConcurrentDownloads: maxConcurrentDownloads,
onMaxConcurrentDownloadsChanged: _setMaxConcurrentDownloads,
wifiOnly: wifiOnly,
onWifiOnlyChanged: _setWifiOnly,
    notificationsEnabled: notificationsEnabled,
onNotificationsChanged: _setNotificationsEnabled,
autoPlayEnabled: autoPlayEnabled,
onAutoPlayChanged: _setAutoPlayEnabled,
onGoogleSignIn: _signInWithGoogle,
    onClearSearchHistory: _clearSearchHistory,
    downloads: items,
    onDeleteDownload: _deleteItem,
  ),
];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'VideoHub Pro',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => selectedTab = 1),
            icon: const Icon(Icons.search),
            tooltip: 'Explore',
          ),
        ],
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(index: selectedTab, children: pages),
      floatingActionButton: selectedTab == 3
          ? FloatingActionButton.extended(
              onPressed: _showAddDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add download'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (value) =>
            setState(() => selectedTab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports),
            label: 'Game',
          ),
          NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download),
            label: 'Media',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
class PlatformWebViewScreen extends StatefulWidget {
  const PlatformWebViewScreen({
    super.key,
    required this.url,
    required this.title,
  });

  final String url;
  final String title;

  @override
  State<PlatformWebViewScreen> createState() =>
      _PlatformWebViewScreenState();
}

class _PlatformWebViewScreenState
    extends State<PlatformWebViewScreen> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
      ),
      body: WebViewWidget(controller: controller),
    );
  }
}
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.autoPlayEnabled,
    required this.searchHistoryClearVersion,
    required this.onExplore,
    required this.onDownloads,
    required this.onLibrary,
  });

  final bool autoPlayEnabled;
  final int searchHistoryClearVersion;
  final VoidCallback onExplore;
  final VoidCallback onDownloads;
  final VoidCallback onLibrary;

  @override
  State<HomeTab> createState() => _HomeTabState();
}


class _HomeTabState extends State<HomeTab> {
  final TextEditingController searchController =
      TextEditingController();
final ScrollController homeScrollController =
    ScrollController();


  
  final Dio youtubeDio = Dio();
    final stt.SpeechToText speech = stt.SpeechToText();
  bool isListening = false;
void handleHomeScroll() {
  if (!homeScrollController.hasClients) return;

  if (homeScrollController.position.pixels >=
          homeScrollController.position.maxScrollExtent - 300 &&
      !isLoadingMore &&
      nextPageToken != null &&
      nextPageToken!.isNotEmpty) {
    searchYouTube(searchText, loadMore: true);
  }
}
  Future<void> startVoiceSearch() async {
  final available = await speech.initialize(
    onStatus: (status) {
      if (status == 'notListening' && mounted) {
        setState(() {
          isListening = false;
        });
      }
    },
  );

  if (!available) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Voice search is not available.'),
      ),
    );
    return;
  }

  setState(() {
    isListening = true;
  });

  await speech.listen(
    onResult: (result) {
      setState(() {
        searchController.text = result.recognizedWords;
        searchText = result.recognizedWords;
      });
    },
  );
  }
  Future<void> stopVoiceSearch() async {
        await speech.stop();

    if (mounted) {
      setState(() {
        isListening = false;
      });
    }
  }
  String searchText = '';
  List<String> searchHistory = [];
Timer? suggestionTimer;
List<String> searchSuggestions = [];
bool isLoadingSuggestions = false;

bool showSearchPage = false;
bool showVoiceSearchPage = false;
bool isSearching = false;
String? searchError;
  List<Map<String, String>> searchResults = [];
String? nextPageToken;
bool isLoadingMore = false;
  final List<String> hotSearches = [
  'movie',
  'song',
  'sad song',
  'drama',
  'meri zindagi hai tu',
  'naat',
];
final List<Map<String, dynamic>> shortcuts = [
  {
    'name': 'YouTube',
    'icon': Icons.play_circle_fill,
    'url': 'https://www.youtube.com',
  },
  {
    'name': 'Facebook',
    'icon': Icons.facebook,
    'url': 'https://www.facebook.com',
  },
  {
    'name': 'WhatsApp',
    'icon': Icons.chat,
    'url': 'https://www.whatsapp.com',
  },
  {
    'name': 'Instagram',
    'icon': Icons.camera_alt,
    'url': 'https://www.instagram.com',
  },
  {
    'name': 'Google',
    'icon': Icons.language,
    'url': 'https://www.google.com',
  },
  {
    'name': 'Dailymotion',
    'icon': Icons.ondemand_video,
    'url': 'https://www.dailymotion.com',
  },
  {
    'name': 'More Sites',
    'icon': Icons.apps,
    'url': 'https://www.google.com',
  },
];

  
  @override
  void initState() {
    super.initState();
    homeScrollController.addListener(handleHomeScroll);
    _loadSearchHistory();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      searchYouTube('trending');
    });
  }

  Future<void> _loadSearchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final savedHistory =
        prefs.getStringList('searchHistory') ?? [];

    if (!mounted) return;

    setState(() {
      searchHistory = savedHistory;
    });
  }
  void dispose() {
    homeScrollController.dispose();
    searchController.dispose();
    youtubeDio.close();
    super.dispose();
  }
  String formatVideoDuration(String value) {
    final match = RegExp(
      r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
    ).firstMatch(value);

    if (match == null) return '';

    final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
    final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
    final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String formatPublishedDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return '';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
  Future<void> submitSearchOrUrl(String value) async {
    final text = value.trim();

    if (text.isEmpty) return;

    final uri = Uri.tryParse(
      text.contains('://') ? text : 'https://$text',
    );

    if (uri != null &&
        uri.hasAuthority &&
        uri.host.contains('.')) {
      await openPlatform(uri.toString());
    } else {
      await searchYouTube(text);
    }
  }
void updateSearchSuggestions(String value) {
  suggestionTimer?.cancel();

  final query = value.trim();

  if (query.isEmpty) {
    setState(() {
      searchSuggestions = [];
      isLoadingSuggestions = false;
    });
    return;
  }

  suggestionTimer = Timer(
    const Duration(milliseconds: 350),
    () async {
      if (!mounted) return;

      setState(() => isLoadingSuggestions = true);

      try {
        final response = await youtubeDio.get(
          'https://suggestqueries.google.com/complete/search',
          queryParameters: {
            'client': 'firefox',
            'ds': 'yt',
            'q': query,
          },
        );

        final data = response.data;
        final suggestions = data is List && data.length > 1
            ? (data[1] as List)
                .map((item) => item.toString())
                .take(8)
                .toList()
            : <String>[];

        if (!mounted || searchController.text.trim() != query) {
          return;
        }

        setState(() {
          searchSuggestions = suggestions;
          isLoadingSuggestions = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          searchSuggestions = [];
          isLoadingSuggestions = false;
        });
      }
    },
  );
}
  Future<void> searchYouTube(String value, {bool loadMore = false}) async {
    final query = value.trim();

    if (query.isEmpty) return;

    if (youtubeApiKey.isEmpty) {
      setState(() {
        searchError = 'YouTube API key is missing.';
      });
      return;
    }

        if (!loadMore) {
      searchHistory.remove(query);
      searchHistory.insert(0, query);

      if (searchHistory.length > 20) {
        searchHistory.removeLast();
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('searchHistory', searchHistory);
        }
    setState(() {
  searchError = null;

  if (loadMore) {
    isLoadingMore = true;
  } else {
    searchText = query;
    isSearching = true;
    nextPageToken = null;
    searchResults = [];
  }
});

    try {
      final response = await youtubeDio.get(
        'https://www.googleapis.com/youtube/v3/search',
        queryParameters: {
         'part': 'snippet',
'type': 'video',
'videoEmbeddable': 'true',

'maxResults': 20,
'order': query.toLowerCase() == 'trending'
    ? 'viewCount'
    : 'relevance',
'q': query,
'key': youtubeApiKey,
'pageToken': nextPageToken,
        },
      );

      final data =
          Map<String, dynamic>.from(response.data as Map);
nextPageToken = data['nextPageToken']?.toString();
      final items = data['items'] as List<dynamic>? ?? [];

      final results = <Map<String, String>>[];

      for (final raw in items) {
        final item = Map<String, dynamic>.from(raw as Map);

        final id =
            Map<String, dynamic>.from(item['id'] as Map);

        final snippet =
            Map<String, dynamic>.from(item['snippet'] as Map);

        final videoId = id['videoId']?.toString() ?? '';

        if (videoId.isEmpty) continue;

        final thumbnails =
            Map<String, dynamic>.from(
          snippet['thumbnails'] as Map? ?? {},
        );

        final thumbnail =
            thumbnails['high'] ??
            thumbnails['medium'] ??
            thumbnails['default'];

        results.add({
          'id': videoId,
          'title': snippet['title']?.toString() ?? '',
          'channel': snippet['channelTitle']?.toString() ?? '',
          'publishedAt': snippet['publishedAt']?.toString() ?? '',
          'thumbnail': thumbnail is Map
              ? thumbnail['url']?.toString() ?? ''
              : '',
        });
      }

      final videoIds = results.map((video) => video['id']!).join(',');
      if (videoIds.isNotEmpty) {
        final detailsResponse = await youtubeDio.get(
          'https://www.googleapis.com/youtube/v3/videos',
          queryParameters: {
            'part': 'contentDetails',
            'id': videoIds,
            'key': youtubeApiKey,
          },
        );

        final detailsData =
            Map<String, dynamic>.from(detailsResponse.data as Map);

        final detailItems =
            detailsData['items'] as List<dynamic>? ?? [];

        for (final raw in detailItems) {
          final detail = Map<String, dynamic>.from(raw as Map);
          final videoId = detail['id']?.toString() ?? '';
          final contentDetails =
              Map<String, dynamic>.from(
            detail['contentDetails'] as Map? ?? {},
          );

          final resultIndex =
              results.indexWhere((video) => video['id'] == videoId);

          if (resultIndex != -1) {
            results[resultIndex]['duration'] =
                contentDetails['duration']?.toString() ?? '';
          }
        }
      }

      if (!mounted) return;

      setState(() {
  if (loadMore) {
    final existingIds =
        searchResults.map((video) => video['id']).toSet();

    for (final video in results) {
      if (existingIds.add(video['id'])) {
        searchResults.add(video);
      }
    }
    isLoadingMore = false;
  } else {
    searchResults = results;
    isSearching = false;
  }

  if (searchResults.isEmpty) {
    searchError = 'No videos found.';
  }
});
    } catch (e) {
      if (!mounted) return;

      setState(() {
  if (loadMore) {
    isLoadingMore = false;
  } else {
    isSearching = false;
  }

  searchError = 'Search failed. Check internet or API settings.';
});
    }
  }

  Future<void> openPlatform(String url) async {
  final site = shortcuts.firstWhere(
    (item) => item['url'] == url,
    orElse: () => {'name': 'Website'},
  );

  if (!mounted) return;

  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PlatformWebViewScreen(
        url: url,
        title: site['name'] as String,
      ),
    ),
  );
  }

  Future<void> openVideo(String id) async {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => YouTubePlayerScreen(
        videoId: id,
        autoPlay: widget.autoPlayEnabled,
      ),
    ),
  );
  }
  Widget buildPlatformExploration() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Text(
          'Explore Platforms',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shortcuts.length,
            separatorBuilder: (_, __) =>
                const SizedBox(width: 18),
            itemBuilder: (context, index) {
              final site = shortcuts[index];
              return InkWell(
                onTap: () => openPlatform(site['url'] as String),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        child: Icon(site['icon'] as IconData, size: 29),
                      ),
                      const SizedBox(height: 8),
                      Text(site['name'] as String),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
  Widget _buildSearchPage() {
  return Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() => showSearchPage = false);
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    autofocus: true,
                  onChanged: (value) {
  setState(() => searchText = value);
  updateSearchSuggestions(value);
},
                    onSubmitted: (value) async {
                      await searchYouTube(value);
                      if (mounted) {
                        setState(() => showSearchPage = false);
                      }
                    },
                    decoration: InputDecoration(
  hintText: 'Search videos...',
  prefixIcon: const Icon(Icons.search),
  suffixIcon: IconButton(
    icon: Icon(
      isListening ? Icons.mic : Icons.mic_none,
      color: isListening ? Colors.red : null,
    ),
    onPressed: isListening
        ? stopVoiceSearch
        : startVoiceSearch,
  ),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
  ),
),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () async {
                    await searchYouTube(searchController.text);
                    if (mounted) {
                      setState(() => showSearchPage = false);
                    }
                  },
                ),
              ],
            ),
          ),
          if (searchText.trim().isNotEmpty) ...[
  if (isLoadingSuggestions)
    const Padding(
      padding: EdgeInsets.all(16),
      child: CircularProgressIndicator(),
    ),
  ...searchSuggestions.map(
    (item) => ListTile(
      leading: const Icon(Icons.search),
      title: Text(item),
      onTap: () async {
        searchController.text = item;
        searchText = item;
        await searchYouTube(item);
        if (mounted) {
          setState(() => showSearchPage = false);
        }
      },
    ),
  ),
] else ...[
  const Padding(
    padding: EdgeInsets.all(16),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Hot Searches',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  ),
  Wrap(
    spacing: 10,
    runSpacing: 10,
    children: hotSearches.map(
      (item) => ActionChip(
        label: Text(item),
        onPressed: () async {
          searchController.text = item;
          await searchYouTube(item);
          if (mounted) {
            setState(() => showSearchPage = false);
          }
        },
      ),
    ).toList(),
  ),
],
          
        ],
      ),
    ),
  );
  }
  @override
  Widget build(BuildContext context) {
    
if (showSearchPage) {
  return _buildSearchPage();
}
    return RefreshIndicator(
  onRefresh: () async {
    final query = searchText.trim().isEmpty
        ? 'trending'
        : searchText.trim();

    await searchYouTube(query);
  },
  child: ListView(
      controller: homeScrollController,
padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
TextField(
  controller: searchController,
  readOnly: true,
  onTap: () {
    setState(() => showSearchPage = true);
  },
  decoration: InputDecoration(
    hintText: 'Search videos or enter URL...',
    prefixIcon: const Icon(Icons.search),
    filled: true,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
  ),
),

        const SizedBox(height: 18),

        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF1565C0),
                  Color(0xFF4527A0),
                ],
              ),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DISCOVER MORE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Your world of videos',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Explore videos and platforms in one place.',
                        style: TextStyle(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.ondemand_video,
                  color: Colors.white,
                  size: 58,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

const Align(
  alignment: Alignment.centerLeft,
  child: Text(
    'Explore Categories',
    style: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
    ),
  ),
),
const SizedBox(height: 12),


SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      ActionChip(
        avatar: const Icon(Icons.play_circle_outline, size: 18),
        label: const Text('Shorts'),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Shorts')),
                body: SafeArea(
                  child: ClipsTab(
                    videos: searchResults,
                    onVideoTap: openVideo,
                  ),
                ),
              ),
            ),
          );
        },
      ),
      const SizedBox(width: 8),
      ActionChip(
        label: const Text('All'),
        onPressed: () {
          searchController.clear();
          searchYouTube('trending');
        },
      ),
      const SizedBox(width: 8),
      ...[
        'Entertainment',
        'Music',
        'Comedy',
        'Sports',
        'Education',
        'Gaming',
        'News',
      ].map((category) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ActionChip(
            label: Text(category),
            onPressed: () {
              searchController.text = category;
              searchYouTube(category);
            },
          ),
        );
      }),
    ],
  ),
),

  

        const SizedBox(height: 16),
        if (isSearching)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          ),
const SizedBox(height: 20),
        buildPlatformExploration(),
        if (searchError != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              searchError!,
              style: const TextStyle(color: Colors.red),
            ),
          ),

        if (searchResults.isNotEmpty) ...[
          const Text(
            'Discover Videos',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          
          ...searchResults.map((video) {
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => openVideo(video['id']!),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (video['thumbnail']!.isNotEmpty)
                          Image.network(
                            video['thumbnail']!,
                            width: double.infinity,
                            height: 190,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(
                              height: 190,
                              child: Center(
                                child: Icon(Icons.video_library, size: 45),
                              ),
                            ),
                          )
                        else
                          const SizedBox(
                            height: 190,
                            child: Center(
                              child: Icon(Icons.video_library, size: 45),
                            ),
                          ),                      
                        if ((video['duration'] ?? '').isNotEmpty)
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                formatVideoDuration(video['duration']!),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        const Icon(
                          Icons.play_circle_fill,
                          size: 58,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    title: Text(
                      video['title']!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(video['channel']!),
    const SizedBox(height: 4),
    Text(
      '${formatVideoDuration(video['duration'] ?? '')}  •  ${formatPublishedDate(video['publishedAt'] ?? '')}',
      style: const TextStyle(
        fontSize: 12,
        color: Colors.grey,
      ),
    ),
  ],
),
                    trailing: IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          builder: (context) => SafeArea(
                            child: ListTile(
                              leading: const Icon(Icons.play_arrow),
                              title: const Text('Play video'),
                              onTap: () {
                                Navigator.pop(context);
                                openVideo(video['id']!);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                    onTap: () => openVideo(video['id']!),
                  ),
                ],
              ),
            );
          }),
          
          const SizedBox(height: 12),

          Center(
            child: Text(
              '${searchResults.length} Videos Loaded',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),

                    if (nextPageToken != null &&
              nextPageToken!.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: isLoadingMore
                      ? null
                      : () => searchYouTube(
                            searchText,
                            loadMore: true,
                          ),
                  child: isLoadingMore
                      ? const CircularProgressIndicator()
                      : const Text('Load More Videos'),
                ),
              ),
            ),
                ],
      ],
    ),
    );

        }

}

class YouTubePlayerScreen extends StatefulWidget {
  const YouTubePlayerScreen({
    super.key,
    required this.videoId,
    required this.autoPlay,
  });

  final String videoId;
  final bool autoPlay;

  @override
  State<YouTubePlayerScreen> createState() =>
      _YouTubePlayerScreenState();
}

class _YouTubePlayerScreenState
    extends State<YouTubePlayerScreen> {
  late final YoutubePlayerController controller;

  @override
  void initState() {
    super.initState();

    controller = YoutubePlayerController.fromVideoId(
  videoId: widget.videoId,
  autoPlay: widget.autoPlay,
  params: const YoutubePlayerParams(
  showControls: true,
  showFullscreenButton: true,
  origin: 'https://www.youtube-nocookie.com',
),
);
   controller.setFullScreenListener((isFullScreen) {
  if (isFullScreen) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  } else {
    SystemChrome.setPreferredOrientations([]);
  }
}); 
  }

  @override
  void dispose() {
    controller.close();
    super.dispose();
  }

  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('VideoHub Pro Player'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            YoutubePlayer(
              controller: controller,
              aspectRatio: 16 / 9,
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Now Playing',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class ExploreTab extends StatelessWidget {
  const ExploreTab({super.key, required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link, size: 60),
              const SizedBox(height: 12),
              const Text(
                'Add a direct media link',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Use an authorized direct audio or video file URL. '
                'This app does not extract media from streaming websites.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.download),
                label: const Text('Open Downloads'),
              ),
            ],
          ),
        ),
      );
}

class DownloadsTab extends StatefulWidget {
  const DownloadsTab({
    super.key,
    required this.items,
    required this.onOpen,
    required this.onPause,
    required this.onResume,
    required this.onCancel,
    required this.onPauseAll,
    required this.onResumeAll,
    required this.onDelete,
    required this.onMoveQueued,
    required this.onAdd,
  });

  final List<DownloadItem> items;
  final ValueChanged<DownloadItem> onOpen;
  final ValueChanged<DownloadItem> onPause;
  final ValueChanged<DownloadItem> onResume;
  final ValueChanged<DownloadItem> onCancel;
  final VoidCallback onPauseAll;
  final VoidCallback onResumeAll;
  final ValueChanged<DownloadItem> onDelete;
  final void Function(DownloadItem, int) onMoveQueued;
  final VoidCallback onAdd;

  @override
  State<DownloadsTab> createState() => _DownloadsTabState();
}

class _DownloadsTabState extends State<DownloadsTab>
    with SingleTickerProviderStateMixin {
  late final TabController tabController;
  Timer? elapsedRefreshTimer;
  static const FlutterSecureStorage _privatePinStorage = FlutterSecureStorage();
  final AppLinks _privateAppLinks = AppLinks();
  StreamSubscription<Uri>? _privateResetLinkSubscription;
  bool _handlingPrivateResetLink = false;
  bool privatePinLoading = true;
  bool privatePinConfigured = false;

  bool privateUnlocked = false;
  String privateSelectedCategory = 'Videos';
  List<Map<String, dynamic>> privateFiles = [];
  static const Map<String, List<String>> _privateExtensions = {
    'Videos': ['mp4', 'mkv', 'avi', 'mov', 'webm', '3gp', 'm4v'],
    'Audio': ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac', 'opus', 'wma'],
    'Photos': ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'],
    'Applications': ['apk'],
  };
  static final AesGcm _privateCipher = AesGcm.with256bits();

  Future<void> _loadPrivateFiles() async {
    try {
      final raw = await _privatePinStorage.read(key: 'private_space_items');
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
      if (!mounted) return;
      setState(() {
        privateFiles = decoded
            .whereType<Map>()
            .map((entry) => Map<String, dynamic>.from(entry))
            .toList();
      });
    } catch (_) {
      if (mounted) setState(() => privateFiles = []);
    }
  }

  Future<void> _savePrivateFiles() async {
    await _privatePinStorage.write(
      key: 'private_space_items',
      value: jsonEncode(privateFiles),
    );
  }

  Future<List<int>> _privateEncryptionKey() async {
    final saved = await _privatePinStorage.read(key: 'private_space_key');
    if (saved != null) return base64Decode(saved);
    final key = await _privateCipher.newSecretKey();
    final bytes = await key.extractBytes();
    await _privatePinStorage.write(
      key: 'private_space_key',
      value: base64Encode(bytes),
    );
    return bytes;
  }

  Future<void> _encryptPrivateFile(File source, String destination) async {
    final keyBytes = await _privateEncryptionKey();
    final input = await source.open(mode: FileMode.read);
    final output = await File(destination).open(mode: FileMode.write);
    try {
      while (true) {
        final chunk = await input.read(1024 * 1024);
        if (chunk.isEmpty) break;
        final nonce = await _privateCipher.newNonce();
        final box = await _privateCipher.encrypt(
          chunk,
          secretKey: SecretKey(keyBytes),
          nonce: nonce,
        );
        final header = ByteData(4)..setUint32(0, box.cipherText.length, Endian.big);
        await output.writeFrom(header.buffer.asUint8List());
        await output.writeFrom(box.nonce);
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
      }
    } finally {
      await input.close();
      await output.close();
    }
  }

  Future<File> _decryptPrivateFile(
    Map<String, dynamic> item, {
    required bool preview,
  }) async {
    final keyBytes = await _privateEncryptionKey();
    final source = await File(item['encryptedPath'] as String).open(mode: FileMode.read);
    final base = preview
        ? await getTemporaryDirectory()
        : await getApplicationDocumentsDirectory();
    final folder = Directory('${base.path}/${preview ? 'private_preview' : 'Private Restored'}');
    await folder.create(recursive: true);
    final safeName = _safePrivateName(item['name'] as String);
    final destination = File('${folder.path}/${DateTime.now().microsecondsSinceEpoch}_$safeName');
    final output = await destination.open(mode: FileMode.write);
    try {
      while (true) {
        final header = await source.read(4);
        if (header.isEmpty) break;
        if (header.length != 4) throw const FormatException('Private file header is damaged.');
        final length = ByteData.sublistView(header).getUint32(0, Endian.big);
        if (length > 1024 * 1024) throw const FormatException('Private file block is invalid.');
        final nonce = await source.read(12);
        final cipherText = await source.read(length);
        final mac = await source.read(16);
        if (nonce.length != 12 || cipherText.length != length || mac.length != 16) {
          throw const FormatException('Private file data is incomplete.');
        }
        final plain = await _privateCipher.decrypt(
          SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
          secretKey: SecretKey(keyBytes),
        );
        await output.writeFrom(plain);
      }
    } catch (_) {
      await output.close();
      await source.close();
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
    await output.close();
    await source.close();
    return destination;
  }

  String _safePrivateName(String value) =>
      value.replaceAll(RegExp(r'[\\\\/:*?"<>|]'), '_').trim();

  Future<void> _importPrivateFiles() async {
    final extensions = _privateExtensions[privateSelectedCategory]!;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
        allowMultiple: true,
        withData: false,
      );
      if (picked == null) return;
      var added = 0;
      final folder = Directory('${(await getApplicationSupportDirectory()).path}/private_vault');
      await folder.create(recursive: true);
      for (final selected in picked.files) {
        final sourcePath = selected.path;
        if (sourcePath == null) continue;
        final extension = selected.extension?.toLowerCase() ?? '';
        if (!extensions.contains(extension)) continue;
        final id = DateTime.now().microsecondsSinceEpoch.toString() + '_$added';
        final encryptedPath = '${folder.path}/$id.vhp';
        await _encryptPrivateFile(File(sourcePath), encryptedPath);
        privateFiles.insert(0, {
          'id': id,
          'name': selected.name,
          'category': privateSelectedCategory,
          'encryptedPath': encryptedPath,
          'size': selected.size,
        });
        added++;
      }
      await _savePrivateFiles();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$added file(s) encrypted and added to Private Space.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $error')),
        );
      }
    }
  }

  Future<void> _openPrivateFile(Map<String, dynamic> item) async {
    try {
      final restored = await _decryptPrivateFile(item, preview: true);
      if (item['category'] == 'Videos') {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => VideoPlayerScreen(file: restored, title: item['name'] as String),
        ));
      } else if (item['category'] == 'Audio') {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MusicPlayerScreen(
            files: [restored],
            titles: [item['name'] as String],
            temporaryPreview: true,
          ),
        ));
      } else {
        await OpenFilex.open(restored.path);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open private file: $error')),
        );
      }
    }
  }

  Future<void> _restorePrivateFile(Map<String, dynamic> item) async {
    File? restored;
    try {
      restored = await _decryptPrivateFile(item, preview: false);
      final bytes = await restored.readAsBytes();
      final destination = await FilePicker.platform.saveFile(
        dialogTitle: 'Save restored private file',
        fileName: _safePrivateName(item['name'] as String),
        bytes: bytes,
      );
      if (destination == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Export cancelled.')),
          );
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File exported successfully: $destination')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $error')),
        );
      }
    } finally {
      if (restored != null && await restored.exists()) {
        await restored.delete();
      }
    }
  }

  Future<void> _deletePrivateFile(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete private file?'),
        content: Text('Permanently delete "${item['name']}" from Private Space?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final file = File(item['encryptedPath'] as String);
      if (await file.exists()) await file.delete();
      privateFiles.removeWhere((entry) => entry['id'] == item['id']);
      await _savePrivateFiles();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $error')),
        );
      }
    }
  }

  Future<void> _clearPrivatePreviewCache() async {
    try {
      final temp = await getTemporaryDirectory();
      final preview = Directory('${temp.path}/private_preview');
      if (await preview.exists()) await preview.delete(recursive: true);
    } catch (_) {}
  }

  Future<void> _loadPrivatePinState() async {
    final pin = await _privatePinStorage.read(key: 'private_space_pin');
    if (!mounted) return;
    setState(() {
      privatePinConfigured = pin != null && pin.isNotEmpty;
      privatePinLoading = false;
    });
  }

  Future<void> _initPrivateResetLinks() async {
    _privateResetLinkSubscription =
        _privateAppLinks.uriLinkStream.listen((uri) {
      _handlePrivatePinResetLink(uri);
    });
    try {
      final initialLink = await _privateAppLinks.getInitialLink();
      if (initialLink != null) {
        await _handlePrivatePinResetLink(initialLink);
      }
    } catch (_) {
      // Ignore malformed or unavailable launch links.
    }
  }

  Future<void> _sendPrivatePinResetLink() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email?.trim();
    if (user == null || email == null || email.isEmpty ||
        !user.providerData.any((provider) => provider.providerId == 'password')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in with your registered email and password first.')),
        );
      }
      return;
    }

    try {
      final settings = ActionCodeSettings(
        url: 'https://videohub-pro-b01ae.firebaseapp.com',
        handleCodeInApp: true,
        androidPackageName: 'com.example.videohub_pro',
        androidInstallApp: true,
        androidMinimumVersion: '1',
        linkDomain: 'videohub-pro-b01ae.firebaseapp.com',
      );
      await FirebaseAuth.instance.sendSignInLinkToEmail(
        email: email,
        actionCodeSettings: settings,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('private_pin_reset_email', email);
      await prefs.setString('private_pin_reset_uid', user.uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('A secure reset link was sent to $email. Open it on this device.')),
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Could not send the verification link.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send the verification link. Please try again.')),
        );
      }
    }
  }

  Future<void> _handlePrivatePinResetLink(Uri uri) async {
    if (_handlingPrivateResetLink) return;
    final emailLink = uri.toString();
    final auth = FirebaseAuth.instance;
    if (!auth.isSignInWithEmailLink(emailLink)) return;
    _handlingPrivateResetLink = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString('private_pin_reset_email');
      final expectedUid = prefs.getString('private_pin_reset_uid');
      final currentUser = auth.currentUser;
      if (email == null || expectedUid == null ||
          currentUser == null || currentUser.uid != expectedUid) {
        throw StateError('Open this link on the same device while signed in to the original account.');
      }

      final credential = EmailAuthProvider.credentialWithLink(
        email: email,
        emailLink: emailLink,
      );
      final result = await currentUser.reauthenticateWithCredential(credential);
      if (result.user?.uid != expectedUid ||
          auth.currentUser?.uid != expectedUid) {
        throw StateError('The account could not be verified for this PIN reset.');
      }

      await prefs.remove('private_pin_reset_email');
      await prefs.remove('private_pin_reset_uid');
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).maybePop();
      await _showPrivatePinDialog(setup: true, isReset: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PIN reset verification failed: $error')),
        );
      }
    } finally {
      _handlingPrivateResetLink = false;
    }
  }

  Future<void> _showPrivatePinDialog({required bool setup, bool isReset = false}) async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refreshDialog) => AlertDialog(
          title: Text(isReset ? 'Set New Private PIN' : (setup ? 'Create Private PIN' : 'Unlock Private Space')),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: '6-digit PIN'),
                  validator: (value) {
                    if (value == null ||
                        value.length != 6 ||
                        int.tryParse(value) == null) {
                      return 'Enter exactly 6 digits';
                    }
                    return null;
                  },
                ),
                if (setup)
                  TextFormField(
                    controller: confirmController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(labelText: 'Confirm PIN'),
                    validator: (value) => value != pinController.text
                        ? 'PINs do not match'
                        : null,
                  ),
                if (!setup)
                  TextButton(
                    onPressed: saving ? null : _sendPrivatePinResetLink,
                    child: const Text('Forgot PIN? Email me a secure link'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      refreshDialog(() => saving = true);
                      final savedPin = await _privatePinStorage.read(
                        key: 'private_space_pin',
                      );
                      if (setup) {
                        await _privatePinStorage.write(
                          key: 'private_space_pin',
                          value: pinController.text,
                        );
                        if (mounted) {
                          setState(() {
                            privatePinConfigured = true;
                            privateUnlocked = true;
                          });
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } else if (savedPin == pinController.text) {
                        if (mounted) setState(() => privateUnlocked = true);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } else {
                        refreshDialog(() => saving = false);
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(content: Text('Incorrect PIN')),
                        );
                      }
                    },
              child: Text(isReset ? 'Save New PIN' : (setup ? 'Save PIN' : 'Unlock')),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    confirmController.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadPrivatePinState();
    _loadPrivateFiles();
    _initPrivateResetLinks();
    tabController = TabController(length: 4, vsync: this);
    elapsedRefreshTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.items.any((item) =>
          item.status == 'Downloading' && item.startedAt != null)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    elapsedRefreshTimer?.cancel();
    _privateResetLinkSubscription?.cancel();
    tabController.dispose();
    super.dispose();
  }

  Widget _emptyState(IconData icon, String title, String message,
      {Widget? action}) {
    return EmptyTab(
      icon: icon,
      title: title,
      message: message,
      action: action,
    );
  }

  String downloadSearch = '';
  String downloadStatusFilter = 'All';
  String downloadSort = 'Newest';

  Future<void> _confirmDelete(DownloadItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete download?'),
        content: Text(
          'Delete "${item.name}" from this device? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onDelete(item);
  }

  Widget _buildDownloads() {
    if (widget.items.isEmpty) {
      return _emptyState(
        Icons.download_outlined,
        'No downloads yet',
        'Add an authorized direct media URL to start a download.',
        action: FilledButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Add download'),
        ),
      );
    }

    final query = downloadSearch.trim().toLowerCase();
    final filteredItems = widget.items.where((item) {
      final matchesQuery = query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.kind.toLowerCase().contains(query) ||
          item.status.toLowerCase().contains(query);
      final matchesStatus = downloadStatusFilter == 'All' ||
          item.status == downloadStatusFilter;
      return matchesQuery && matchesStatus;
    }).toList();

    if (downloadSort == 'Newest') {
      filteredItems.setAll(0, filteredItems.reversed.toList());
    } else if (downloadSort == 'Name A-Z') {
      filteredItems.sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (downloadSort == 'Name Z-A') {
      filteredItems.sort((a, b) =>
          b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    }

    final statuses = ['All', 'Downloading', 'Queued', 'Paused', 'Failed', 'Cancelled', 'Completed'];
    if (filteredItems.isEmpty) {
      return _emptyState(
        Icons.search_off,
        'No matching downloads',
        'Try a different search or status filter.',
        action: OutlinedButton.icon(
          onPressed: () => setState(() {
            downloadSearch = '';
            downloadStatusFilter = 'All';
          }),
          icon: const Icon(Icons.clear),
          label: const Text('Clear search and filters'),
        ),
      );
    }
    final downloadCounts = <String, int>{
      for (final status in ['Downloading', 'Queued', 'Paused', 'Failed', 'Completed'])
        status: widget.items.where((item) => item.status == status).length,
    };

    return Column(
      children: [
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: downloadCounts.entries.map((entry) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: Text('${entry.key}: ${entry.value}'),
                visualDensity: VisualDensity.compact,
              ),
            )).toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            onChanged: (value) => setState(() => downloadSearch = value),
            decoration: InputDecoration(
              hintText: 'Search downloads',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: downloadSearch.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(() => downloadSearch = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text('Sort:'),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: downloadSort,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'Newest', child: Text('Newest')),
                  DropdownMenuItem(value: 'Oldest', child: Text('Oldest')),
                  DropdownMenuItem(value: 'Name A-Z', child: Text('Name A-Z')),
                  DropdownMenuItem(value: 'Name Z-A', child: Text('Name Z-A')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => downloadSort = value);
                },
              ),
            ],
          ),
        ),
        if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued' || item.status == 'Paused'))
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              children: [
                if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued'))
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onPauseAll,
                      icon: const Icon(Icons.pause_circle_outline),
                      label: const Text('Pause all'),
                    ),
                  ),
                if (widget.items.any((item) => item.status == 'Downloading' || item.status == 'Queued') &&
                    widget.items.any((item) => item.status == 'Paused'))
                  const SizedBox(width: 8),
                if (widget.items.any((item) => item.status == 'Paused'))
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: widget.onResumeAll,
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Resume all'),
                    ),
                  ),
              ],
            ),
          ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            children: statuses.map((status) {
              final count = status == 'All'
                  ? widget.items.length
                  : widget.items.where((item) => item.status == status).length;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('$status ($count)'),
                  selected: downloadStatusFilter == status,
                  onSelected: (_) => setState(() => downloadStatusFilter = status),
                ),
              );
            }).toList(),
          ),
        ),
        if (filteredItems.isEmpty)
          Expanded(
            child: _emptyState(
              Icons.search_off,
              'No matching downloads',
              'Try another search or status filter.',
              action: TextButton(
                onPressed: () => setState(() {
                  downloadSearch = '';
                  downloadStatusFilter = 'All';
                }),
                child: const Text('Clear filters'),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: filteredItems.length,
              itemBuilder: (context, index) {
                final item = filteredItems[index];
                final completed = item.status == 'Completed';
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(
                        item.kind == 'Audio' ? Icons.music_note : Icons.movie,
                      ),
                    ),
                    title: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _showDownloadDetails(item),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${item.kind} • ${item.status}'),
                        if (item.status == 'Downloading' || completed) ...[
                          const SizedBox(height: 7),
                          LinearProgressIndicator(
                            value: item.progress > 0 ? item.progress : null,
                          ),
                          Text('${(item.progress * 100).toStringAsFixed(0)}%'),
                          Text('Downloaded: ${_formatDownloadBytes(item.downloadedBytes)} / ${item.totalBytes > 0 ? _formatDownloadBytes(item.totalBytes) : 'Size unavailable'}'),
                          if (item.status == 'Downloading')
                            Text('Speed: ${item.speedBytesPerSecond > 0 ? '${_formatDownloadBytes(item.speedBytesPerSecond.round())}/s' : 'Calculating…'}'),
                          if (item.startedAt != null)
                            Text('Elapsed: ${_formatDuration(DateTime.now().difference(item.startedAt!).inSeconds)}'),
                          if (item.status == 'Downloading' && item.totalBytes > item.downloadedBytes && item.speedBytesPerSecond > 0)
                            Text('Remaining: ${_formatDuration(((item.totalBytes - item.downloadedBytes) / item.speedBytesPerSecond).ceil())}'),
                        ],
                        if (item.status == 'Paused')
                          const Text('Partial file saved. Resume when ready.'),
                        if (item.error != null)
                          Text(
                            item.error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Download details',
                          onPressed: () => _showDownloadDetails(item),
                          icon: const Icon(Icons.info_outline),
                        ),
                        PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'open') widget.onOpen(item);
                        if (value == 'pause') widget.onPause(item);
                        if (value == 'resume') widget.onResume(item);
                        if (value == 'cancel') widget.onCancel(item);
                        if (value == 'delete') _confirmDelete(item);
                        if (value == 'move_up') widget.onMoveQueued(item, -1);
                        if (value == 'move_down') widget.onMoveQueued(item, 1);
                      },
                      itemBuilder: (_) => [
                        if (completed)
                          const PopupMenuItem(
                            value: 'open',
                            child: Text('Open file'),
                          ),
                        if (item.status == 'Queued') ...[
                          const PopupMenuItem(
                            value: 'move_up',
                            child: Text('Move up in queue'),
                          ),
                          const PopupMenuItem(
                            value: 'move_down',
                            child: Text('Move down in queue'),
                          ),
                        ],
                        if (item.status == 'Downloading')
                          const PopupMenuItem(
                            value: 'pause',
                            child: Text('Pause'),
                          ),
                        if (item.status == 'Downloading' || item.status == 'Queued')
                          const PopupMenuItem(
                            value: 'cancel',
                            child: Text('Cancel download'),
                          ),
                        if (item.status == 'Paused' || item.status == 'Failed' || item.status == 'Cancelled')
                          const PopupMenuItem(
                            value: 'resume',
                            child: Text('Resume / Retry'),
                          ),
                        if (item.status != 'Downloading')
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                      ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  String _formatDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final remaining = seconds % 60;
    if (minutes < 60) return '${minutes}m ${remaining}s';
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }

  String _formatDownloadBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _showDownloadDetails(DownloadItem item) async {
    final file = File(item.path);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Download details'),
        content: FutureBuilder<int?>(
          future: file.exists().then((exists) =>
              exists ? file.length() : null),
          builder: (context, snapshot) {
            final sizeText = snapshot.connectionState != ConnectionState.done
                ? 'Checking…'
                : snapshot.data == null
                    ? 'Not available'
                    : _formatDownloadBytes(snapshot.data!);
            final extension = item.name.contains('.')
                ? item.name.split('.').last.toUpperCase()
                : 'Unknown';
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow('File name', item.name),
                _detailRow('Type', '$extension • ${item.kind}'),
                _detailRow('Status', item.status),
                _detailRow('Progress', '${(item.progress * 100).toStringAsFixed(0)}%'),
                _detailRow('File size', sizeText),
                _detailRow('Downloaded / Total', '${_formatDownloadBytes(item.downloadedBytes)} / ${item.totalBytes > 0 ? _formatDownloadBytes(item.totalBytes) : 'Unavailable'}'),
                _detailRow('Current speed', item.status == 'Downloading' && item.speedBytesPerSecond > 0 ? '${_formatDownloadBytes(item.speedBytesPerSecond.round())}/s' : 'Unavailable'),
                _detailRow('Elapsed time', item.startedAt == null ? 'Unavailable after app restart' : _formatDuration(DateTime.now().difference(item.startedAt!).inSeconds)),
                _detailRow('Estimated remaining', item.status == 'Downloading' && item.totalBytes > item.downloadedBytes && item.speedBytesPerSecond > 0 ? _formatDuration(((item.totalBytes - item.downloadedBytes) / item.speedBytesPerSecond).ceil()) : 'Unavailable'),
                _detailRow(
                  'Location',
                  item.publicUri ?? item.path,
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 2),
          SelectableText(value, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  String mediaSearch = '';
  String mediaSort = 'Newest';

  Widget _buildMediaList({required bool audio}) {
    final media = widget.items.where((item) =>
        item.status == 'Completed' &&
        (audio ? item.kind == 'Audio' : item.kind != 'Audio')).toList();
    final query = mediaSearch.trim().toLowerCase();
    final filteredMedia = media.where((item) =>
        query.isEmpty ||
        item.name.toLowerCase().contains(query) ||
        item.kind.toLowerCase().contains(query)).toList();

    if (mediaSort == 'Newest') {
      filteredMedia.setAll(0, filteredMedia.reversed.toList());
    } else if (mediaSort == 'Name A-Z') {
      filteredMedia.sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (mediaSort == 'Name Z-A') {
      filteredMedia.sort((a, b) =>
          b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    }

    if (media.isEmpty) {
      return _emptyState(
        audio ? Icons.music_note_outlined : Icons.video_library_outlined,
        audio ? 'No music downloaded' : 'No videos downloaded',
        audio
            ? 'Completed audio downloads will appear here.'
            : 'Completed video downloads will appear here.',
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            onChanged: (value) => setState(() => mediaSearch = value),
            decoration: InputDecoration(
              hintText: audio ? 'Search music' : 'Search videos',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: mediaSearch.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(() => mediaSearch = ''),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${filteredMedia.length} of ${media.length} files',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const Text('Sort:'),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: mediaSort,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'Newest', child: Text('Newest')),
                  DropdownMenuItem(value: 'Oldest', child: Text('Oldest')),
                  DropdownMenuItem(value: 'Name A-Z', child: Text('Name A-Z')),
                  DropdownMenuItem(value: 'Name Z-A', child: Text('Name Z-A')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => mediaSort = value);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredMedia.isEmpty
              ? _emptyState(
                  Icons.search_off,
                  'No matching files',
                  'Try another search or clear the search field.',
                  action: TextButton(
                    onPressed: () => setState(() => mediaSearch = ''),
                    child: const Text('Clear search'),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filteredMedia.length,
                  itemBuilder: (context, index) {
                    final item = filteredMedia[index];
                    final file = File(item.path);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: Icon(
                          audio ? Icons.music_note : Icons.play_circle_outline,
                          size: 30,
                        ),
                        title: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: FutureBuilder<int?>(
                          future: file.exists().then(
                              (exists) => exists ? file.length() : null),
                          builder: (context, snapshot) {
                            final size = snapshot.data;
                            return Text(size == null
                                ? 'Downloaded • Size unavailable'
                                : 'Downloaded • ${_formatDownloadBytes(size)}');
                          },
                        ),
                        onTap: () => widget.onOpen(item),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'open') widget.onOpen(item);
                            if (value == 'delete') _confirmDelete(item);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Open file')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPrivate() {
    if (privatePinLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!privateUnlocked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 64),
              const SizedBox(height: 16),
              Text(
                privatePinConfigured ? 'Private Space Locked' : 'Set Up Private Space',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your private files are encrypted on this device. Create or enter your 6-digit PIN to continue.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _showPrivatePinDialog(setup: !privatePinConfigured),
                icon: const Icon(Icons.lock_open),
                label: Text(privatePinConfigured ? 'Unlock' : 'Create PIN'),
              ),
            ],
          ),
        ),
      );
    }

    final visibleFiles = privateFiles
        .where((item) => item['category'] == privateSelectedCategory)
        .toList();

    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.lock_open),
          title: const Text('Private Space'),
          subtitle: const Text('AES-GCM encrypted • Stored on this device'),
          trailing: TextButton.icon(
            onPressed: () async {
              await _clearPrivatePreviewCache();
              if (mounted) setState(() => privateUnlocked = false);
            },
            icon: const Icon(Icons.lock),
            label: const Text('Lock'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final category in _privateExtensions.keys)
                ChoiceChip(
                  avatar: Icon(switch (category) {
                    'Videos' => Icons.video_library_outlined,
                    'Audio' => Icons.audio_file_outlined,
                    'Photos' => Icons.photo_outlined,
                    _ => Icons.android,
                  }),
                  label: Text(category),
                  selected: privateSelectedCategory == category,
                  onSelected: (_) => setState(() => privateSelectedCategory = category),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _importPrivateFiles,
              icon: const Icon(Icons.add),
              label: Text('Import ${privateSelectedCategory}'),
            ),
          ),
        ),
        Expanded(
          child: visibleFiles.isEmpty
              ? Center(
                  child: Text('No ${privateSelectedCategory.toLowerCase()} files yet.\nOnly matching file types can be imported.',
                    textAlign: TextAlign.center),
                )
              : ListView.builder(
                  itemCount: visibleFiles.length,
                  itemBuilder: (context, index) {
                    final item = visibleFiles[index];
                    final size = (item['size'] as num?)?.toInt() ?? 0;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: ListTile(
                        leading: Icon(switch (privateSelectedCategory) {
                          'Videos' => Icons.movie_outlined,
                          'Audio' => Icons.music_note,
                          'Photos' => Icons.image_outlined,
                          _ => Icons.android,
                        }),
                        title: Text(item['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${_formatDownloadBytes(size)} • Encrypted'),
                        onTap: () => _openPrivateFile(item),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'open') _openPrivateFile(item);
                            if (value == 'restore') _restorePrivateFile(item);
                            if (value == 'delete') _deletePrivateFile(item);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Open / Preview')),
                            PopupMenuItem(value: 'restore', child: Text('Restore a copy')),
                            PopupMenuItem(value: 'delete', child: Text('Delete permanently')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Media',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ),
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: TabBar(
            controller: tabController,
            isScrollable: true,
            tabs: const [
              Tab(icon: Icon(Icons.downloading_outlined), text: 'Downloads'),
              Tab(icon: Icon(Icons.video_library_outlined), text: 'Videos'),
              Tab(icon: Icon(Icons.music_note_outlined), text: 'Music'),
              Tab(icon: Icon(Icons.lock_outline), text: 'Private'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              _buildDownloads(),
              _buildMediaList(audio: false),
              _buildMediaList(audio: true),
              _buildPrivate(),
            ],
          ),
        ),
      ],
    );
  }
}
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key, required this.downloads});
  final List<DownloadItem> downloads;

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}


class _LibraryTabState extends State<LibraryTab> {
  int mediaTab = 0;
  String librarySearch = '';
  bool newestFirst = true;
  bool selectingAudio = false;
  final Set<String> selectedAudioIds = <String>{};
  List<Map<String, dynamic>> savedAudioPlaylists = <Map<String, dynamic>>[];
  bool playlistsLoading = true;


  bool loading = false;
  bool permissionDenied = false;
  bool loadingMore = false;
  String? errorMessage;

  List<AssetEntity> videos = [];
  List<AssetEntity> audios = [];

  AssetPathEntity? videoPath;
  AssetPathEntity? audioPath;

  int videoPage = 0;
  int audioPage = 0;

  bool hasMoreVideos = true;
  bool hasMoreAudios = true;

  @override
  void initState() {
    super.initState();
    _loadSavedAudioPlaylists();
    _scanDevice();
  }

  Future<void> _loadSavedAudioPlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('savedAudioPlaylists');
    final decoded = raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
    if (!mounted) return;
    setState(() {
      savedAudioPlaylists = decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      playlistsLoading = false;
    });
  }

  Future<void> _saveAudioPlaylist(List<AssetEntity> assets) async {
    final tracks = <Map<String, String>>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file != null) {
        tracks.add({'path': file.path, 'title': asset.title ?? 'Audio'});
      }
    }
    if (!mounted || tracks.isEmpty) return;
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Save playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(labelText: 'Playlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final playlist = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': name.trim(),
      'tracks': tracks,
    };
    final updated = [...savedAudioPlaylists, playlist];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (!mounted) return;
    setState(() => savedAudioPlaylists = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Playlist "${name.trim()}" saved.')),
    );
  }

  Future<void> _addSelectedTracksToPlaylist() async {
    if (selectedAudioIds.isEmpty || savedAudioPlaylists.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a playlist first, or select audio tracks.')),
      );
      return;
    }
    final chosen = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Add tracks to playlist'),
        children: savedAudioPlaylists.map((playlist) => SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, playlist),
          child: Text(playlist['name'] as String? ?? 'Playlist'),
        )).toList(),
      ),
    );
    if (chosen == null) return;
    final additions = <Map<String, String>>[];
    for (final asset in audios.where((item) => selectedAudioIds.contains(item.id))) {
      final file = await asset.file;
      if (file != null) additions.add({'path': file.path, 'title': asset.title ?? 'Audio'});
    }
    if (!mounted || additions.isEmpty) return;
    final updated = savedAudioPlaylists.map((item) {
      if (item['id'] != chosen['id']) return item;
      final existing = (item['tracks'] as List? ?? [])
          .whereType<Map>()
          .map((track) => Map<String, dynamic>.from(track))
          .toList();
      final paths = existing.map((track) => track['path']).toSet();
      existing.addAll(additions.where((track) => !paths.contains(track['path'])));
      return <String, dynamic>{...item, 'tracks': existing};
    }).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    setState(() {
      savedAudioPlaylists = updated;
      selectedAudioIds.clear();
      selectingAudio = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Selected tracks added to playlist.')),
    );
  }

  Future<void> _openSavedPlaylist(Map<String, dynamic> playlist) async {
    final rawTracks = playlist['tracks'];
    if (rawTracks is! List) return;
    final files = <File>[];
    final titles = <String>[];
    for (final raw in rawTracks) {
      if (raw is! Map) continue;
      final path = raw['path'];
      if (path is! String) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      files.add(file);
      titles.add(raw['title'] as String? ?? 'Audio');
    }
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No available tracks in this playlist.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MusicPlayerScreen(files: files, titles: titles),
    ));
  }

  Future<void> _editSavedPlaylistTracks(Map<String, dynamic> playlist) async {
    final tracks = (playlist['tracks'] as List? ?? [])
        .whereType<Map>()
        .map((track) => Map<String, dynamic>.from(track))
        .toList();

    Future<void> saveTracks() async {
      final updated = savedAudioPlaylists.map((item) {
        if (item['id'] != playlist['id']) return item;
        return <String, dynamic>{...item, 'tracks': tracks};
      }).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
      if (!mounted) return;
      setState(() => savedAudioPlaylists = updated);
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Edit ${playlist['name'] ?? 'Playlist'}'),
          content: SizedBox(
            width: double.maxFinite,
            child: tracks.isEmpty
                ? const Text('This playlist has no tracks.')
                : ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: tracks.length,
                    onReorder: (oldIndex, newIndex) async {
                      if (newIndex > oldIndex) newIndex -= 1;
                      final track = tracks.removeAt(oldIndex);
                      tracks.insert(newIndex, track);
                      setDialogState(() {});
                      await saveTracks();
                    },
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return ListTile(
                        key: ValueKey('${track['path'] ?? track['title'] ?? index}'),
                        dense: true,
                        title: Text(track['title'] as String? ?? 'Audio',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        leading: ReorderableDragStartListener(
                          index: index,
                          child: const Icon(Icons.drag_handle),
                        ),
                        trailing: IconButton(
                          tooltip: 'Remove track',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () async {
                            final removed = tracks.removeAt(index);
                            setDialogState(() {});
                            await saveTracks();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${removed['title'] ?? 'Track'} removed.')),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _duplicateSavedPlaylist(Map<String, dynamic> playlist) async {
    final sourceTracks = playlist['tracks'] as List? ?? [];
    final copiedTracks = sourceTracks
        .whereType<Map>()
        .map((track) => Map<String, dynamic>.from(track))
        .toList();
    final originalName = playlist['name'] as String? ?? 'Playlist';
    final copy = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': 'Copy of $originalName',
      'tracks': copiedTracks,
    };
    final updated = [...savedAudioPlaylists, copy];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (!mounted) return;
    setState(() => savedAudioPlaylists = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"Copy of $originalName" created.')),
    );
  }

  Future<void> _renameSavedPlaylist(Map<String, dynamic> playlist) async {
    final controller = TextEditingController(
      text: playlist['name'] as String? ?? 'Playlist',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(labelText: 'Playlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final updated = savedAudioPlaylists.map((item) {
      if (item['id'] != playlist['id']) return item;
      return <String, dynamic>{...item, 'name': name.trim()};
    }).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (mounted) setState(() => savedAudioPlaylists = updated);
  }

  Future<void> _deleteSavedPlaylist(Map<String, dynamic> playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('Delete "${playlist['name'] ?? 'Playlist'}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final updated = savedAudioPlaylists
        .where((item) => item['id'] != playlist['id'])
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('savedAudioPlaylists', jsonEncode(updated));
    if (mounted) setState(() => savedAudioPlaylists = updated);
  }

  void _showSavedPlaylists() {
    var searchQuery = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final filteredPlaylists = savedAudioPlaylists.where((playlist) {
            final name = (playlist['name'] as String? ?? 'Playlist').toLowerCase();
            return name.contains(searchQuery.toLowerCase());
          }).toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.65,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('My audio playlists',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (value) => setSheetState(() => searchQuery = value.trim()),
                      decoration: const InputDecoration(
                        hintText: 'Search playlists',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: playlistsLoading
                        ? const Center(child: CircularProgressIndicator())
                        : savedAudioPlaylists.isEmpty
                            ? const Center(child: Text('No saved playlists yet.'))
                            : filteredPlaylists.isEmpty
                                ? const Center(child: Text('No matching playlists found.'))
                                : ListView.builder(
                                    itemCount: filteredPlaylists.length,
                                    itemBuilder: (context, index) {
                                      final playlist = filteredPlaylists[index];
                                      final tracks = playlist['tracks'] as List? ?? [];
                                      return ListTile(
                                        leading: const CircleAvatar(child: Icon(Icons.queue_music)),
                                        title: Text(playlist['name'] as String? ?? 'Playlist'),
                                        subtitle: Text('${tracks.length} tracks'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Edit playlist tracks',
                                              icon: const Icon(Icons.queue_music),
                                              onPressed: () => _editSavedPlaylistTracks(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Duplicate playlist',
                                              icon: const Icon(Icons.copy_outlined),
                                              onPressed: () => _duplicateSavedPlaylist(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Rename playlist',
                                              icon: const Icon(Icons.edit_outlined),
                                              onPressed: () => _renameSavedPlaylist(playlist),
                                            ),
                                            IconButton(
                                              tooltip: 'Delete playlist',
                                              icon: const Icon(Icons.delete_outline),
                                              onPressed: () => _deleteSavedPlaylist(playlist),
                                            ),
                                          ],
                                        ),
                                        onTap: () {
                                          Navigator.of(sheetContext).pop();
                                          _openSavedPlaylist(playlist);
                                        },
                                      );
                                    },
                                  ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _scanDevice() async {
    if (loading) return;

    setState(() {
      loading = true;
      permissionDenied = false;
      errorMessage = null;
      loadingMore = false;
      videos = [];
      audios = [];
      videoPage = 0;
      audioPage = 0;
      hasMoreVideos = true;
      hasMoreAudios = true;
    });

    try {
      final permission = await PhotoManager.requestPermissionExtend();

      if (!permission.isAuth && !permission.hasAccess) {
        if (!mounted) return;
        setState(() {
          permissionDenied = true;
          loading = false;
        });
        return;
      }

      final videoPaths = await PhotoManager.getAssetPathList(
        type: RequestType.video,
        onlyAll: true,
      );

      final audioPaths = await PhotoManager.getAssetPathList(
        type: RequestType.audio,
        onlyAll: true,
      );

      videoPath = videoPaths.isEmpty ? null : videoPaths.first;
      audioPath = audioPaths.isEmpty ? null : audioPaths.first;

      final videoList = videoPath == null
          ? <AssetEntity>[]
          : await videoPath!.getAssetListPaged(
              page: 0,
              size: 60,
            );

      final audioList = audioPath == null
          ? <AssetEntity>[]
          : await audioPath!.getAssetListPaged(
              page: 0,
              size: 60,
            );

      if (!mounted) return;

      setState(() {
        videos = videoList;
        audios = audioList;
        hasMoreVideos = videoList.length == 60;
        hasMoreAudios = audioList.length == 60;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            'Could not scan device media. Please try again.';
        loading = false;
      });
    }
  }

  Future<void> _loadMoreDeviceMedia() async {
    if (loadingMore) return;

    final isVideo = mediaTab == 0;
    final path = isVideo ? videoPath : audioPath;
    final hasMore = isVideo ? hasMoreVideos : hasMoreAudios;

    if (path == null || !hasMore) return;

    setState(() {
      loadingMore = true;
    });

    try {
      final nextPage = isVideo ? videoPage + 1 : audioPage + 1;

      final newItems = await path.getAssetListPaged(
        page: nextPage,
        size: 60,
      );

      if (!mounted) return;

      setState(() {
        if (isVideo) {
          videos.addAll(newItems);
          videoPage = nextPage;
          hasMoreVideos = newItems.length == 60;
        } else {
          audios.addAll(newItems);
          audioPage = nextPage;
          hasMoreAudios = newItems.length == 60;
        }

        loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loadingMore = false;
        errorMessage = 'Could not load more media. Please try again.';
      });
    }
  }


  Future<void> _playAudioAssets(List<AssetEntity> assets) async {
    final files = <File>[];
    final titles = <String>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file == null) continue;
      files.add(file);
      titles.add(asset.title ?? 'Audio');
    }
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No playable audio files were found.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MusicPlayerScreen(files: files, titles: titles),
    ));
  }

  void _toggleAudioSelection(AssetEntity asset) {
    setState(() {
      if (!selectedAudioIds.add(asset.id)) {
        selectedAudioIds.remove(asset.id);
      }
    });
  }

  Future<void> _openDeviceAsset(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This media file is not available.')),
      );
      return;
    }
    if (mediaTab == 0) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: file, title: asset.title ?? 'Video'),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [file],
          titles: [asset.title ?? 'Audio'],
        ),
      ));
    }
  }

  Future<void> _openDownloaded(DownloadItem item) async {
    if (mediaTab == 0) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(file: File(item.path), title: item.name),
      ));
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MusicPlayerScreen(
          files: [File(item.path)],
          titles: [item.name],
        ),
      ));
    }
  }

@override
Widget build(BuildContext context) {
  final sourceItems = mediaTab == 0 ? videos : audios;

final deviceItems = sourceItems
    .where((asset) => (asset.title ?? '')
    .toLowerCase()
        .toLowerCase()
        .contains(librarySearch.toLowerCase()))
    .toList();

deviceItems.sort((a, b) => newestFirst
    ? b.createDateTime.compareTo(a.createDateTime)
    : a.createDateTime.compareTo(b.createDateTime));

final hasMoreDeviceItems =
    mediaTab == 0 ? hasMoreVideos : hasMoreAudios;
  return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Library',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Phone media and completed downloads',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: loading ? null : _scanDevice,
                icon: const Icon(Icons.refresh),
                tooltip: 'Scan phone again',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.video_library_outlined),
                label: Text('Videos'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.audiotrack),
                label: Text('Audio'),
              ),
              ButtonSegment(
                value: 2,
                icon: Icon(Icons.download_done),
                label: Text('Downloads'),
              ),
            ],
            selected: {mediaTab},
            onSelectionChanged: (value) =>
                setState(() => mediaTab = value.first),
          ),
        ),        if (mediaTab != 2)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        librarySearch = value;
                      });
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search videos or audio...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: newestFirst ? 'Newest first' : 'Oldest first',
                  onPressed: () {
                    setState(() {
                      newestFirst = !newestFirst;
                    });
                  },
                  icon: Icon(
                    newestFirst
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        if (mediaTab == 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      selectingAudio = !selectingAudio;
                      if (!selectingAudio) selectedAudioIds.clear();
                    });
                  },
                  icon: Icon(selectingAudio ? Icons.close : Icons.checklist),
                  label: Text(selectingAudio ? 'Cancel selection' : 'Select tracks'),
                ),
                if (deviceItems.isNotEmpty && !selectingAudio)
                  IconButton(
                    tooltip: 'Save current tracks as playlist',
                    onPressed: () => _saveAudioPlaylist(deviceItems),
                    icon: const Icon(Icons.playlist_add),
                  ),
                IconButton(
                  tooltip: 'My saved playlists',
                  onPressed: _showSavedPlaylists,
                  icon: const Icon(Icons.library_music_outlined),
                ),
                const Spacer(),
                if (selectingAudio)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text('${selectedAudioIds.length} selected'),
                  ),
                if (selectingAudio && savedAudioPlaylists.isNotEmpty)
                  IconButton(
                    tooltip: 'Add selected tracks to playlist',
                    onPressed: selectedAudioIds.isEmpty ? null : _addSelectedTracksToPlaylist,
                    icon: const Icon(Icons.playlist_add_check),
                  ),
                FilledButton.icon(
                  onPressed: selectingAudio
                      ? (selectedAudioIds.isEmpty
                          ? null
                          : () => _playAudioAssets(deviceItems
                              .where((asset) => selectedAudioIds.contains(asset.id))
                              .toList()))
                      : (deviceItems.isEmpty
                          ? null
                          : () => _playAudioAssets(deviceItems)),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(selectingAudio ? 'Play selected' : 'Play all'),
                ),
              ],
            ),
          ),
        Expanded(
          child: Builder(
            builder: (context) {
              if (loading) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (permissionDenied) {
                return EmptyTab(
                  icon: Icons.lock_outline,
                  title: 'Media permission needed',
                  message:
                      'Allow VideoHub Pro to access the phone media you choose.',
                  action: FilledButton(
                    onPressed: _scanDevice,
                    child: const Text('Grant permission'),
                  ),
                );
              }

              if (errorMessage != null) {
                return EmptyTab(
                  icon: Icons.error_outline,
                  title: 'Library scan failed',
                  message: errorMessage!,
                  action: FilledButton(
                    onPressed: _scanDevice,
                    child: const Text('Try again'),
                  ),
                );
              }

              if (mediaTab == 2) {
                return _buildDownloads();
              }

              if (deviceItems.isEmpty) {
                return EmptyTab(
                  icon: mediaTab == 0
                      ? Icons.video_library_outlined
                      : Icons.music_note,
                  title: 'No media found',
                  message:
                      'Media available to this app will appear here.',
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: deviceItems.length +
                    (hasMoreDeviceItems ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == deviceItems.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                      ),
                      child: Center(
                        child: loadingMore
                            ? const CircularProgressIndicator()
                            : FilledButton.icon(
                                onPressed: _loadMoreDeviceMedia,
                                icon: const Icon(Icons.expand_more),
                                label: const Text('Load More'),
                              ),
                      ),
                    );
                  }

                  final asset = deviceItems[index];
                  return _DeviceMediaTile(
                    asset: asset,
                    onTap: () => selectingAudio && mediaTab == 1
                        ? _toggleAudioSelection(asset)
                        : _openDeviceAsset(asset),
                    isSelected: selectedAudioIds.contains(asset.id),
                    onSelect: mediaTab == 1 && selectingAudio
                        ? () => _toggleAudioSelection(asset)
                        : null,
                  );
                },
              );
            },
          ),
        ),
      ],

    );
  }

  Widget _buildDownloads() {
    if (widget.downloads.isEmpty) {
      return const EmptyTab(
        icon: Icons.download_done,
        title: 'No completed downloads',
        message: 'Completed downloads will appear here.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: widget.downloads.length,
      itemBuilder: (context, index) {
        final item = widget.downloads[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Icon(
              item.kind == 'Audio' ? Icons.audiotrack : Icons.video_file,
            ),
            title: Text(item.name),
            subtitle: Text(item.kind),
            trailing: IconButton(
              icon: const Icon(Icons.play_arrow),
              onPressed: () => _openDownloaded(item),
            ),
            onTap: () => _openDownloaded(item),
          ),
        );
      },
    );
  }
}class _DeviceMediaTile extends StatelessWidget {
  const _DeviceMediaTile({
    required this.asset,
    required this.onTap,
    this.isSelected = false,
    this.onSelect,
  });

  final AssetEntity asset;
  final VoidCallback onTap;
  final bool isSelected;
  final VoidCallback? onSelect;

  String _duration(int seconds) {
    final d = Duration(seconds: seconds);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:'
          '${m.toString().padLeft(2, '0')}:'
          '${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final title = asset.title ?? 'Untitled media';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: SizedBox(
          width: 58,
          height: 58,
          child: asset.type == AssetType.video
              ? FutureBuilder<Uint8List?>(
                  future: asset.thumbnailDataWithSize(
                    const ThumbnailSize(180, 180),
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.data == null) {
                      return const ColoredBox(
                        color: Color(0xFF292B3A),
                        child: Icon(
                          Icons.video_file,
                          color: Colors.white,
                        ),
                      );
                    }
                    return Image.memory(
                      snapshot.data!,
                      fit: BoxFit.cover,
                    );
                  },
                )
              : const CircleAvatar(child: Icon(Icons.music_note)),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          asset.type == AssetType.video
              ? 'Video • ${_duration(asset.duration)}'
              : 'Audio • ${_duration(asset.duration)}',
        ),
        trailing: onSelect != null
            ? Checkbox(
                value: isSelected,
                onChanged: (_) => onSelect!(),
              )
            : const Icon(Icons.play_arrow),
        onTap: onTap,
      ),
    );
  }
}

  class SettingsTab extends StatelessWidget {
  const SettingsTab({
    super.key,
    required this.darkMode,
    required this.lightStyle,
    required this.onDarkModeChanged,
    required this.onLightStyleChanged,
    required this.maxConcurrentDownloads,
    required this.onMaxConcurrentDownloadsChanged,
    required this.wifiOnly,
    required this.onWifiOnlyChanged,
    required this.notificationsEnabled,
    required this.onNotificationsChanged,
    required this.autoPlayEnabled,
    required this.onAutoPlayChanged,
    required this.onGoogleSignIn,
    required this.onClearSearchHistory,
    required this.downloads,
    required this.onDeleteDownload,
  });

  final bool darkMode;
  final String lightStyle;
  final ValueChanged<bool> onDarkModeChanged;
  final ValueChanged<String> onLightStyleChanged;
  final int maxConcurrentDownloads;
  final ValueChanged<int> onMaxConcurrentDownloadsChanged;
  final bool wifiOnly;
  final ValueChanged<bool> onWifiOnlyChanged;
  final bool notificationsEnabled;
  final ValueChanged<bool> onNotificationsChanged;
  final bool autoPlayEnabled;
  final ValueChanged<bool> onAutoPlayChanged;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onClearSearchHistory;
  final List<DownloadItem> downloads;
  final Future<void> Function(DownloadItem) onDeleteDownload;

  Future<int> _calculateDownloadedBytes() async {
    var total = 0;
    for (final item in downloads.where((entry) => entry.status == 'Completed')) {
      final file = File(item.path);
      if (await file.exists()) total += await file.length();
    }
    return total;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Settings',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),

        // 1. ACCOUNT
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Account'),
            
            children: [
              StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, snapshot) {
                  final user = snapshot.data;

                  if (user == null) {
                    return const ListTile(
                      leading: CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text('Sign In / Create Account'),
                      subtitle: Text('Sign in to manage your account'),
                    );
                  }

                  return Column(
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          backgroundImage: user.photoURL != null
                              ? NetworkImage(user.photoURL!)
                              : null,
                          child: user.photoURL == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Text(user.displayName ?? 'User'),
                        subtitle: Text(user.email ?? ''),
                        trailing: IconButton(
                          tooltip: 'Sign out',
                          icon: const Icon(Icons.logout),
                          onPressed: () async {
                            await FirebaseAuth.instance.signOut();
                            await GoogleSignIn.instance.signOut();
                          },
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Account Details'),
                        subtitle: const Text('View your profile information'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Account Details'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Name: ${user.displayName ?? 'Not set'}'),
                                  const SizedBox(height: 8),
                                  Text('Email: ${user.email ?? 'Not available'}'),
                                  const SizedBox(height: 8),
                                  Text('Email verified: ${user.emailVerified ? 'Yes' : 'No'}'),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.manage_accounts_outlined),
                        title: const Text('Manage Account'),
                        subtitle: const Text('View sign-in and security information'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          final providers = user.providerData
                              .map((provider) => provider.providerId)
                              .toSet()
                              .join(', ');
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Manage Account'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Sign-in method: ${providers.isEmpty ? 'Unknown' : providers}'),
                                  const SizedBox(height: 8),
                                  Text('Account ID: ${user.uid}'),
                                  const SizedBox(height: 8),
                                  const Text('Your account is securely managed by Firebase.'),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
                            StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, snapshot) {
                  if (snapshot.data != null) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        OutlinedButton.icon(
                          onPressed: onGoogleSignIn,
                          icon: Image.asset(
                            'assets/images/g-logo.png',
                            width: 24,
                            height: 24,
                          ),
                          label: const Text('Continue with Google'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) =>
                                  const EmailAuthDialog(),
                            );
                          },
                          icon: const Icon(Icons.email_outlined),
                          label: const Text('Continue with Email'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),

        // 2. APPEARANCE
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Appearance'),
            
            children: [
              SwitchListTile(
                title: const Text('Dark mode'),
                subtitle: const Text(
                  'Use the premium dark appearance',
                ),
                value: darkMode,
                onChanged: onDarkModeChanged,
              ),
              const Divider(),
              const ListTile(
                title: Text('Light theme styles'),
                subtitle: Text('Choose a style for light mode'),
              ),
              for (final style in ['Classic', 'Minimal', 'Ocean'])
                RadioListTile<String>(
                  title: Text(style),
                  value: style,
                  groupValue: lightStyle,
                  onChanged: (value) {
                    if (value != null) {
                      onLightStyleChanged(value);
                    }
                  },
                ),
            ],
          ),
        ),

        // 3. DOWNLOAD SETTINGS
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Download Settings'),
            
            children: [
              ListTile(
                title: const Text('Simultaneous downloads'),
                subtitle: const Text(
                  'Maximum 5 downloads at a time',
                ),
                trailing: DropdownButton<int>(
                  value: maxConcurrentDownloads,
                  items: List.generate(
                    5,
                    (index) => DropdownMenuItem<int>(
                      value: index + 1,
                      child: Text('${index + 1}'),
                    ),
                  ),
                  onChanged: (value) {
                    if (value != null) {
                      onMaxConcurrentDownloadsChanged(value);
                    }
                  },
                ),
              ),
              SwitchListTile(
                title: const Text('Wi-Fi Only'),
                subtitle: Text(
                  wifiOnly
                      ? 'Downloads only on Wi-Fi'
                      : 'Mobile data is allowed',
                ),
                value: wifiOnly,
                onChanged: onWifiOnlyChanged,
              ),
            ],
          ),
        ),

        // 4. GENERAL SETTINGS
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('General Settings'),
           
            children: [
              SwitchListTile(
                title: const Text('Notifications'),
                subtitle: const Text('Enable app notifications'),
                value: notificationsEnabled,
                onChanged: onNotificationsChanged,
              ),
              SwitchListTile(
                title: const Text('Auto-play'),
                subtitle: const Text('Automatically play videos'),
                value: autoPlayEnabled,
                onChanged: onAutoPlayChanged,
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Clear Search History'),
                subtitle: const Text(
                  'Remove saved recent searches',
                ),
                trailing: const Icon(Icons.delete_outline),
                onTap: onClearSearchHistory,
              ),
            ],
          ),
        ),

        // 5. STORAGE
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.storage_outlined),
            title: const Text('Storage'),
            children: [
              StorageSettingsPanel(
                downloads: downloads,
                onDeleteDownload: onDeleteDownload,
              ),
            ],
          ),
        ),

        // 6. ABOUT
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About'),
            
            children: [
              const ListTile(
                leading: Icon(Icons.ondemand_video_outlined),
                title: Text('VideoHub Pro'),
                subtitle: Text('Your personal media browsing and download manager'),
              ),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('App version'),
                subtitle: Text('Version 1.0.0 • Build 2'),
              ),
              const ListTile(
                leading: Icon(Icons.play_circle_outline),
                title: Text('Media experience'),
                subtitle: Text(
                  'Browse and play supported videos, manage your downloads, '
                  'and organize your media in one place.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.download_done_outlined),
                title: Text('Downloads'),
                subtitle: Text(
                  'Downloaded files are managed in your device storage. '
                  'Only download content you own or are authorized to save.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.palette_outlined),
                title: Text('Personalization'),
                subtitle: Text(
                  'Choose dark mode or one of the available light theme styles.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.security_outlined),
                title: Text('Account and privacy'),
                subtitle: Text(
                  'Sign-in is handled securely through Firebase Authentication. '
                  'Review app permissions and account settings on your device.',
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Text(
                  'VideoHub Pro • Made for your media experience',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
      
class StorageSettingsPanel extends StatefulWidget {
  const StorageSettingsPanel({
    super.key,
    required this.downloads,
    required this.onDeleteDownload,
  });

  final List<DownloadItem> downloads;
  final Future<void> Function(DownloadItem) onDeleteDownload;

  @override
  State<StorageSettingsPanel> createState() => _StorageSettingsPanelState();
}

class _StorageSettingsPanelState extends State<StorageSettingsPanel> {
  final Set<String> selectedPaths = {};
  bool largestFirst = false;
  int refreshKey = 0;
  String? selectedFolderUri;

  @override
  void initState() {
    super.initState();
    _loadSelectedFolder();
  }

  Future<void> _loadSelectedFolder() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => selectedFolderUri = prefs.getString('customDownloadTreeUri'));
  }

  Future<void> _chooseDownloadFolder() async {
    try {
      final uri = await downloadStorageChannel.invokeMethod<String>('chooseDownloadFolder');
      if (uri == null || uri.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('customDownloadTreeUri', uri);
      if (!mounted) return;
      setState(() => selectedFolderUri = uri);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Download folder updated for new downloads.')),
      );
    } on PlatformException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not select folder.')),
      );
    }
  }

  Future<void> _resetDownloadFolder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('customDownloadTreeUri');
    if (!mounted) return;
    setState(() => selectedFolderUri = null);
  }

  Future<int> _fileSize(DownloadItem item) async {
    final file = File(item.path);
    if (!await file.exists()) return 0;
    return await file.length();
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _deleteSelected(List<DownloadItem> completed) async {
    final targets = completed
        .where((item) => selectedPaths.contains(item.path))
        .toList();
    if (targets.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete selected downloads?'),
        content: Text('Delete ${targets.length} selected file(s) from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final item in targets) {
      await widget.onDeleteDownload(item);
    }
    if (!mounted) return;
    setState(() {
      selectedPaths.clear();
      refreshKey++;
    });
  }

  Future<void> _clearAll(List<DownloadItem> completed) async {
    if (completed.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear all downloads?'),
        content: Text('Delete all ${completed.length} completed downloaded file(s)? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    for (final item in completed) {
      await widget.onDeleteDownload(item);
    }
    if (!mounted) return;
    setState(() {
      selectedPaths.clear();
      refreshKey++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final completed = widget.downloads
        .where((item) => item.status == 'Completed')
        .toList();

    return FutureBuilder<List<int>>(
      key: ValueKey(refreshKey),
      future: Future.wait(completed.map(_fileSize)),
      builder: (context, snapshot) {
        final sizes = snapshot.data ?? List<int>.filled(completed.length, 0);
        final totalBytes = sizes.fold<int>(0, (sum, size) => sum + size);
        final indexed = List.generate(completed.length, (index) => index);
        if (largestFirst && snapshot.hasData) {
          indexed.sort((a, b) => sizes[b].compareTo(sizes[a]));
        }

        return Column(
          children: [
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: const Text('Download location'),
              subtitle: Text(
                selectedFolderUri == null
                    ? 'Internal Storage/Download/VideoHub Pro'
                    : 'Custom folder selected',
              ),
              trailing: TextButton(
                onPressed: _chooseDownloadFolder,
                child: const Text('Change'),
              ),
            ),
            if (selectedFolderUri != null)
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Use default folder'),
                subtitle: const Text('Download/VideoHub Pro'),
                onTap: _resetDownloadFolder,
              ),
            ListTile(
              leading: const Icon(Icons.phone_android),
              title: const Text('Downloaded files'),
              subtitle: Text(
                snapshot.connectionState == ConnectionState.waiting
                    ? 'Calculating storage…'
                    : '${completed.length} files • ${_formatBytes(totalBytes)} used',
              ),
              trailing: IconButton(
                tooltip: 'Refresh storage',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() => refreshKey++),
              ),
            ),
            if (completed.isNotEmpty) ...[
              ListTile(
                leading: const Icon(Icons.sort),
                title: const Text('Sort by largest file'),
                trailing: Switch(
                  value: largestFirst,
                  onChanged: (value) => setState(() => largestFirst = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() {
                        if (selectedPaths.length == completed.length) {
                          selectedPaths.clear();
                        } else {
                          selectedPaths
                            ..clear()
                            ..addAll(completed.map((item) => item.path));
                        }
                      }),
                      child: Text(
                        selectedPaths.length == completed.length
                            ? 'Deselect all'
                            : 'Select all',
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: selectedPaths.isEmpty
                          ? null
                          : () => _deleteSelected(completed),
                      icon: const Icon(Icons.delete_outline),
                      label: Text('Delete selected (${selectedPaths.length})'),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined),
                title: const Text('Clear all downloads'),
                subtitle: const Text('Delete every completed download'),
                onTap: () => _clearAll(completed),
              ),
            ],
            if (completed.isEmpty)
              const ListTile(
                leading: Icon(Icons.folder_open_outlined),
                title: Text('No completed downloads'),
                subtitle: Text('Your downloaded media will appear here.'),
              ),
            for (final index in indexed)
              CheckboxListTile(
                value: selectedPaths.contains(completed[index].path),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    selectedPaths.add(completed[index].path);
                  } else {
                    selectedPaths.remove(completed[index].path);
                  }
                }),
                secondary: const Icon(Icons.insert_drive_file_outlined),
                title: Text(
                  completed[index].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  snapshot.hasData
                      ? _formatBytes(sizes[index])
                      : 'Checking file size…',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
          ],
        );
      },
    );
  }
}

class EmailAuthDialog extends StatefulWidget {
  const EmailAuthDialog({super.key});

  @override
  State<EmailAuthDialog> createState() =>
      _EmailAuthDialogState();
}

class _EmailAuthDialogState extends State<EmailAuthDialog> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isCreateAccount = false;
  bool isLoading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter email and password.'),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      if (isCreateAccount) {
        await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Authentication failed.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your email address first.'),
        ),
      );
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset email sent.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Could not send reset email.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        isCreateAccount ? 'Create Account' : 'Email Sign In',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
            if (!isCreateAccount)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: isLoading ? null : resetPassword,
                  child: const Text('Forgot Password?'),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isLoading ? null : submit,
                child: isLoading
                    ? const CircularProgressIndicator()
                    : Text(
                        isCreateAccount
                            ? 'Create Account'
                            : 'Sign In',
                      ),
              ),
            ),
            TextButton(
              onPressed: isLoading
                  ? null
                  : () {
                      setState(() {
                        isCreateAccount = !isCreateAccount;
                      });
                    },
              child: Text(
                isCreateAccount
                    ? 'Already have an account? Sign In'
                    : 'Create a new account',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FeatureTile extends StatelessWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(subtitle),
        ),
      );
}

class EmptyTab extends StatelessWidget {
  const EmptyTab({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 62, color: Colors.grey),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              if (action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      );
}
class ClipsTab extends StatefulWidget {
  const ClipsTab({
    super.key,
    required this.videos,
    required this.onVideoTap,
    this.onLoadMore,
  });

  final List<Map<String, String>> videos;
  final Future<void> Function(String) onVideoTap;
  final Future<void> Function()? onLoadMore;

  @override
  State<ClipsTab> createState() => _ClipsTabState();
}
  



class _ClipsTabState extends State<ClipsTab>
    with SingleTickerProviderStateMixin {
  late TabController tabController;

  final List<String> categories = [
    'All',
    'Entertainment',
    'Music',
    'Comedy',
    'Sports',
    'Education',
  ];

  String selectedCategory = 'All';
  String selectedPlatform = 'YouTube';
int _durationSeconds(String value) {
  final match = RegExp(
    r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
  ).firstMatch(value);

  if (match == null) return 999999;

  final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
  final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
  final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;

  return hours * 3600 + minutes * 60 + seconds;
}

List<Map<String, String>> get shortVideos {
  return widget.videos.where((video) {
    return _durationSeconds(video['duration'] ?? '') <= 180;
  }).toList();
}
  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    tabController.dispose();
    super.dispose();
  }
Widget _platformButton(
  String name,
  IconData icon,
) {
  final bool isSelected = selectedPlatform == name;

  return InkWell(
    onTap: () {
      setState(() {
        selectedPlatform = name;
        tabController.animateTo(0);
      });
    },
    borderRadius: BorderRadius.circular(12),
    child: Container(
      width: 145,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.grey.shade300,
          width: isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 34),
          const SizedBox(height: 8),
          Text(name),
        ],
      ),
    ),
  );
}
  Widget emptyClips(String title, String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.video_collection_outlined,
            size: 65,
            color: Colors.grey,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Clips',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.search),
              ),
            ],
          ),
        ),
        SizedBox(
  height: 100,
  child: ListView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    children: [
  _platformButton('YouTube', Icons.play_circle_fill),
  _platformButton('Facebook', Icons.facebook),
  _platformButton('Instagram', Icons.camera_alt),
  _platformButton('Google', Icons.language),
  _platformButton('Dailymotion', Icons.ondemand_video),
  _platformButton('TikTok', Icons.music_video),
],
  ),
),TabBar(
          controller: tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'For You'),
            Tab(text: 'Following'),
            Tab(text: 'Trending'),
            Tab(text: 'Categories'),
            Tab(text: 'Saved'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              ListView.builder(
  padding: const EdgeInsets.all(12),
  itemCount: shortVideos.isEmpty ? 1 : shortVideos.length,
  itemBuilder: (context, index) {
    if (shortVideos.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text('No short videos available'),
        ),
      );
    }

    final video = shortVideos[index];;

        return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          SizedBox(
            width: 90,
            height: 160,
            child: Image.network(
              video['thumbnail'] ?? '',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.video_library, size: 45),
            ),
          ),
          Expanded(
            child: ListTile(
              title: Text(
                video['title'] ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(video['channel'] ?? ''),
              onTap: () =>
                  widget.onVideoTap(video['id'] ?? ''),
            ),
          ),
        ],
      ),
    );
    
  },
),
              emptyClips(
                'Following',
                'Videos from followed creators will appear here.',
              ),
              emptyClips(
                'Trending',
                'Popular clips will appear here.',
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Explore Categories',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  
Wrap(
  spacing: 10,
  runSpacing: 10,
  children: categories.map((category) {
    final icons = {
      'All': Icons.apps,
      'Entertainment': Icons.movie_outlined,
      'Music': Icons.music_note,
      'Comedy': Icons.sentiment_very_satisfied,
      'Sports': Icons.sports,
      'Education': Icons.school_outlined,
    };

    return ChoiceChip(
      avatar: Icon(
        icons[category] ?? Icons.video_library,
        size: 18,
      ),
      label: Text(category),
      selected: selectedCategory == category,
      onSelected: (selected) {
        if (!selected) return;
        setState(() {
          selectedCategory = category;
        });
      },
    );
  }).toList(),
),

                  const SizedBox(height: 24),
                  emptyClips(
                    selectedCategory,
                    'Clips from this category will appear here.',
                  ),
                ],
              ),
              emptyClips(
                'Saved Clips',
                'Your saved clips will appear here.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}


class MusicPlayerScreen extends StatefulWidget {
  const MusicPlayerScreen({
    super.key,
    required this.files,
    required this.titles,
    this.initialIndex = 0,
    this.temporaryPreview = false,
  });

  final List<File> files;
  final List<String> titles;
  final int initialIndex;
  final bool temporaryPreview;

  @override
  State<MusicPlayerScreen> createState() => _MusicPlayerScreenState();
}

class _MusicPlayerScreenState extends State<MusicPlayerScreen> {
  late final ja.AudioPlayer player;
  bool loading = true;
  String? errorMessage;
  bool shuffleEnabled = false;
  ja.LoopMode loopMode = ja.LoopMode.off;
  double playbackSpeed = 1.0;
  double playerVolume = 1.0;
  double lastAudibleVolume = 1.0;
  Timer? sleepTimer;
  int? sleepTimerMinutes;

  @override
  void initState() {
    super.initState();
    player = ja.AudioPlayer();
    _loadPlaylist();
  }

  Future<void> _loadPlaylist() async {
    try {
      final sources = <ja.AudioSource>[];
      for (var i = 0; i < widget.files.length; i++) {
        final file = widget.files[i];
        if (!await file.exists()) continue;
        final title = i < widget.titles.length ? widget.titles[i] : file.uri.pathSegments.last;
        sources.add(ja.AudioSource.file(
          file.path,
          tag: MediaItem(
            id: file.path,
            title: title,
            album: 'VideoHub Pro',
          ),
        ));
      }
      if (sources.isEmpty) {
        throw Exception('Audio file is not available.');
      }
      await player.setAudioSources(
        sources,
        initialIndex: widget.initialIndex.clamp(0, sources.length - 1),
      );
      final prefs = await SharedPreferences.getInstance();
      final savedLoopMode = switch (prefs.getString('musicPlayerLoopMode')) {
        'all' => ja.LoopMode.all,
        'one' => ja.LoopMode.one,
        _ => ja.LoopMode.off,
      };
      final savedShuffle = prefs.getBool('musicPlayerShuffle') ?? false;
      final savedVolume = (prefs.getDouble('musicPlayerVolume') ?? 1.0)
          .clamp(0.0, 1.0);
      final savedSpeed = (prefs.getDouble('musicPlayerSpeed') ?? 1.0)
          .clamp(0.25, 3.0);
      await player.setLoopMode(savedLoopMode);
      await player.setShuffleModeEnabled(savedShuffle);
      await player.setVolume(savedVolume);
      await player.setSpeed(savedSpeed);
      if (!mounted) return;
      setState(() {
        loopMode = savedLoopMode;
        shuffleEnabled = savedShuffle;
        playerVolume = savedVolume;
        playbackSpeed = savedSpeed;
        if (savedVolume > 0) lastAudibleVolume = savedVolume;
        loading = false;
      });
      unawaited(player.play());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        loading = false;
        errorMessage = 'Could not play this audio: $error';
      });
    }
  }

  Future<void> _showTrackInfo() async {
    final index = player.currentIndex ?? 0;
    if (index < 0 || index >= widget.files.length) return;
    final file = widget.files[index];
    final title = index < widget.titles.length
        ? widget.titles[index]
        : file.uri.pathSegments.last;
    String fileSize = 'Unavailable';
    String modified = 'Unavailable';
    try {
      final stat = await file.stat();
      fileSize = stat.size < 1024 * 1024
          ? '${(stat.size / 1024).toStringAsFixed(1)} KB'
          : '${(stat.size / (1024 * 1024)).toStringAsFixed(2)} MB';
      modified = stat.modified.toLocal().toString();
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Track information',
                  style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(sheetContext).textTheme.titleMedium),
              const SizedBox(height: 12),
              _infoRow('File name', file.uri.pathSegments.last),
              _infoRow('File size', fileSize),
              _infoRow('Location', file.parent.path),
              _infoRow('Last modified', modified),
              _infoRow('Duration', player.duration == null
                  ? 'Unavailable'
                  : _time(player.duration!)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 104, child: Text(label,
              style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _showQueue() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.65,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('Playing queue',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    Text('${widget.files.length} tracks'),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: StreamBuilder<ja.SequenceState?>(
                  stream: player.sequenceStateStream,
                  builder: (context, snapshot) {
                    final currentIndex = snapshot.data?.currentIndex ?? 0;
                    return ListView.builder(
                      itemCount: widget.files.length,
                      itemBuilder: (context, index) {
                        final trackTitle = index < widget.titles.length
                            ? widget.titles[index]
                            : widget.files[index].uri.pathSegments.last;
                        final isCurrent = index == currentIndex;
                        return ListTile(
                          leading: Icon(
                            isCurrent ? Icons.equalizer : Icons.music_note,
                            color: isCurrent ? Theme.of(context).colorScheme.primary : null,
                          ),
                          title: Text(trackTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: isCurrent ? const Text('Now playing') : null,
                          trailing: isCurrent ? const Icon(Icons.volume_up) : null,
                          onTap: () {
                            player.seek(Duration.zero, index: index);
                            Navigator.of(sheetContext).pop();
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseCustomSleepTimer() async {
    final controller = TextEditingController();
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Custom sleep timer'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Minutes',
            hintText: 'Enter 1–180',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 1 || value > 180) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Start timer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (minutes != null && mounted) _setSleepTimer(minutes);
  }

  void _setSleepTimer(int minutes) {
    sleepTimer?.cancel();
    if (minutes == 0) {
      if (mounted) setState(() => sleepTimerMinutes = null);
      return;
    }
    setState(() => sleepTimerMinutes = minutes);
    sleepTimer = Timer(Duration(minutes: minutes), () async {
      await player.pause();
      if (mounted) setState(() => sleepTimerMinutes = null);
    });
  }

  void _seekBy(Duration offset) {
    final duration = player.duration;
    final target = player.position + offset;
    final bounded = target < Duration.zero
        ? Duration.zero
        : duration != null && target > duration
            ? duration
            : target;
    player.seek(bounded);
  }

  Future<void> _setPlayerVolume(double volume) async {
    await player.setVolume(volume);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('musicPlayerVolume', volume);
    if (mounted) {
      setState(() {
        playerVolume = volume;
        if (volume > 0) lastAudibleVolume = volume;
      });
    }
  }

  Future<void> _toggleMute() async {
    if (playerVolume > 0) {
      lastAudibleVolume = playerVolume;
      await _setPlayerVolume(0);
    } else {
      await _setPlayerVolume(lastAudibleVolume > 0 ? lastAudibleVolume : 1.0);
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    await player.setSpeed(speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('musicPlayerSpeed', speed);
    if (mounted) setState(() => playbackSpeed = speed);
  }

  Future<void> _toggleShuffle() async {
    final value = !shuffleEnabled;
    await player.setShuffleModeEnabled(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('musicPlayerShuffle', value);
    if (mounted) setState(() => shuffleEnabled = value);
  }

  Future<void> _cycleRepeat() async {
    final next = switch (loopMode) {
      ja.LoopMode.off => ja.LoopMode.all,
      ja.LoopMode.all => ja.LoopMode.one,
      ja.LoopMode.one => ja.LoopMode.off,
    };
    await player.setLoopMode(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('musicPlayerLoopMode', switch (next) {
      ja.LoopMode.all => 'all',
      ja.LoopMode.one => 'one',
      ja.LoopMode.off => 'off',
    });
    if (mounted) setState(() => loopMode = next);
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = value.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  Future<void> _disposePlayer() async {
    sleepTimer?.cancel();
    await player.dispose();
    if (widget.temporaryPreview) {
      for (final file in widget.files) {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    unawaited(_disposePlayer());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.titles.isNotEmpty ? widget.titles.first : 'Now Playing';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Music Player'),
        actions: [
          IconButton(
            tooltip: 'Track information',
            onPressed: loading || errorMessage != null ? null : _showTrackInfo,
            icon: const Icon(Icons.info_outline),
          ),
          PopupMenuButton<int>(
            tooltip: sleepTimerMinutes == null
                ? 'Sleep timer'
                : 'Sleep timer: ${sleepTimerMinutes} min',
            onSelected: (minutes) {
              if (minutes == -1) {
                _chooseCustomSleepTimer();
              } else {
                _setSleepTimer(minutes);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<int>(value: 0, child: Text('Cancel sleep timer')),
              const PopupMenuItem<int>(value: -1, child: Text('Custom minutes…')),
              const PopupMenuDivider(),
              for (final minutes in [15, 30, 45, 60])
                PopupMenuItem<int>(value: minutes, child: Text('$minutes minutes')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                Icons.bedtime_outlined,
                color: sleepTimerMinutes == null
                    ? null
                    : Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          PopupMenuButton<double>(
            tooltip: 'Playback speed',
            initialValue: playbackSpeed,
            onSelected: _setPlaybackSpeed,
            itemBuilder: (context) => [
              for (final speed in [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0])
                PopupMenuItem<double>(
                  value: speed,
                  child: Row(
                    children: [
                      if (playbackSpeed == speed)
                        const Icon(Icons.check, size: 18)
                      else
                        const SizedBox(width: 18),
                      const SizedBox(width: 8),
                      Text('${speed}x'),
                    ],
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(child: Text('${playbackSpeed}x')),
            ),
          ),
          if (widget.files.length > 1)
            IconButton(
              tooltip: 'Show playing queue',
              onPressed: _showQueue,
              icon: const Icon(Icons.queue_music),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : errorMessage != null
                  ? Center(child: Text(errorMessage!, textAlign: TextAlign.center))
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF25213F), Color(0xFF6558E8)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Icon(Icons.music_note_rounded,
                              size: 112, color: Colors.white),
                        ),
                        const SizedBox(height: 28),
                        StreamBuilder<ja.SequenceState?>(
                          stream: player.sequenceStateStream,
                          builder: (context, snapshot) {
                            final index = snapshot.data?.currentIndex ?? 0;
                            final currentTitle = index < widget.titles.length
                                ? widget.titles[index]
                                : title;
                            return Text(
                              currentTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge,
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        StreamBuilder<Duration>(
                          stream: player.positionStream,
                          builder: (context, positionSnapshot) {
                            final position = positionSnapshot.data ?? Duration.zero;
                            return StreamBuilder<Duration?>(
                              stream: player.durationStream,
                              builder: (context, durationSnapshot) {
                                final duration = durationSnapshot.data ?? Duration.zero;
                                final max = duration.inMilliseconds > 0
                                    ? duration.inMilliseconds.toDouble()
                                    : 1.0;
                                final value = position.inMilliseconds
                                    .toDouble()
                                    .clamp(0.0, max);
                                return Column(
                                  children: [
                                    Slider(
                                      value: value,
                                      max: max,
                                      onChanged: duration == Duration.zero
                                          ? null
                                          : (v) => player.seek(
                                              Duration(milliseconds: v.round())),
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(_time(position)),
                                        Text(_time(duration)),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Rewind 10 seconds',
                              onPressed: () => _seekBy(const Duration(seconds: -10)),
                              icon: const Icon(Icons.replay_10),
                            ),
                            const Text('10 sec'),
                            IconButton(
                              tooltip: 'Forward 10 seconds',
                              onPressed: () => _seekBy(const Duration(seconds: 10)),
                              icon: const Icon(Icons.forward_10),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Shuffle',
                              onPressed: _toggleShuffle,
                              color: shuffleEnabled
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                              icon: const Icon(Icons.shuffle),
                            ),
                            IconButton(
                              tooltip: 'Previous',
                              onPressed: widget.files.length > 1
                                  ? player.seekToPrevious
                                  : null,
                              icon: const Icon(Icons.skip_previous_rounded, size: 38),
                            ),
                            StreamBuilder<ja.PlayerState>(
                              stream: player.playerStateStream,
                              builder: (context, snapshot) {
                                final playing = snapshot.data?.playing ?? false;
                                final processing = snapshot.data?.processingState;
                                if (processing == ja.ProcessingState.loading ||
                                    processing == ja.ProcessingState.buffering) {
                                  return const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 30,
                                      height: 30,
                                      child: CircularProgressIndicator(strokeWidth: 3),
                                    ),
                                  );
                                }
                                return IconButton.filled(
                                  tooltip: playing ? 'Pause' : 'Play',
                                  iconSize: 42,
                                  onPressed: playing ? player.pause : player.play,
                                  icon: Icon(playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Next',
                              onPressed: widget.files.length > 1
                                  ? player.seekToNext
                                  : null,
                              icon: const Icon(Icons.skip_next_rounded, size: 38),
                            ),
                            IconButton(
                              tooltip: 'Repeat',
                              onPressed: _cycleRepeat,
                              color: loopMode == ja.LoopMode.off
                                  ? null
                                  : Theme.of(context).colorScheme.primary,
                              icon: Icon(loopMode == ja.LoopMode.one
                                  ? Icons.repeat_one
                                  : Icons.repeat),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            IconButton(
                              tooltip: playerVolume == 0 ? 'Unmute' : 'Mute',
                              onPressed: _toggleMute,
                              icon: Icon(playerVolume == 0
                                  ? Icons.volume_off
                                  : Icons.volume_down),
                            ),
                            Expanded(
                              child: Slider(
                                value: playerVolume,
                                min: 0,
                                max: 1,
                                divisions: 20,
                                onChanged: _setPlayerVolume,
                              ),
                            ),
                            const Icon(Icons.volume_up, size: 20),
                          ],
                        ),
                        StreamBuilder<ja.SequenceState?>(
                          stream: player.sequenceStateStream,
                          builder: (context, snapshot) {
                            final currentIndex = snapshot.data?.currentIndex ?? 0;
                            return Text(
                              widget.files.length > 1
                                  ? 'Track ${currentIndex + 1} of ${widget.files.length} • Playlist'
                                  : 'VideoHub Pro • Local audio',
                              style: Theme.of(context).textTheme.bodySmall,
                            );
                          },
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.file, required this.title});
  final File file;
  final String title;
  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final VideoPlayerController controller;
  bool ready = false, failed = false, controlsVisible = true, fullscreen = false;
  double playbackSpeed = 1.0, volume = 1.0;
  List<Map<String, dynamic>> subtitles = [];

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.file(widget.file);
    controller.addListener(_refresh);
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSpeed = prefs.getDouble('video_playback_speed') ?? 1.0;
      if (!mounted) return;
      playbackSpeed = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].contains(savedSpeed)
          ? savedSpeed
          : 1.0;
      await controller.initialize();
      if (!mounted) return;
      await controller.setVolume(volume);
      await controller.setPlaybackSpeed(playbackSpeed);
      setState(() => ready = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    setState(() => playbackSpeed = speed);
    await controller.setPlaybackSpeed(speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('video_playback_speed', speed);
  }

  void _refresh() { if (mounted) setState(() {}); }

  Future<void> _toggleFullscreen() async {
    setState(() => fullscreen = !fullscreen);
    if (fullscreen) {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _loadSubtitles() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['srt'], withData: true);
    if (picked == null || picked.files.single.bytes == null) return;
    final content = utf8.decode(picked.files.single.bytes!, allowMalformed: true);
    final blocks = content.replaceAll('\r', '').split(RegExp(r'\n\s*\n'));
    final parsed = <Map<String, dynamic>>[];
    final pattern = RegExp(r'(\d{2}):(\d{2}):(\d{2})[,\.](\d{3})\s*-->\s*(\d{2}):(\d{2}):(\d{2})[,\.](\d{3})');
    for (final block in blocks) {
      final lines = block.split('\n');
      final index = lines.indexWhere((line) => pattern.hasMatch(line));
      if (index < 0) continue;
      final match = pattern.firstMatch(lines[index]);
      if (match == null) continue;
      int ms(int h, int m, int sec, int milli) => ((h * 3600 + m * 60 + sec) * 1000) + milli;
      parsed.add({
        'start': ms(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!), int.parse(match[4]!)),
        'end': ms(int.parse(match[5]!), int.parse(match[6]!), int.parse(match[7]!), int.parse(match[8]!)),
        'text': lines.skip(index + 1).join('\n').trim(),
      });
    }
    if (mounted) setState(() => subtitles = parsed);
  }

  String get currentSubtitle {
    final now = controller.value.position.inMilliseconds;
    for (final item in subtitles) {
      if (now >= (item['start'] as int) && now <= (item['end'] as int)) return item['text'] as String;
    }
    return '';
  }

  String _time(Duration value) {
    final h = value.inHours;
    final m = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? h.toString() + ':' + m + ':' + sec : m + ':' + sec;
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    final duration = value.duration;
    final position = value.position > duration ? duration : value.position;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: fullscreen ? null : AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [IconButton(tooltip: 'Load subtitles', onPressed: _loadSubtitles, icon: const Icon(Icons.subtitles_outlined))],
      ),
      body: SafeArea(
        child: Center(
          child: failed
              ? const Text('This video could not be played.', style: TextStyle(color: Colors.white))
              : !ready
                  ? const CircularProgressIndicator()
                  : GestureDetector(
                      onTap: () => setState(() => controlsVisible = !controlsVisible),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AspectRatio(aspectRatio: value.aspectRatio > 0 ? value.aspectRatio : 16 / 9, child: VideoPlayer(controller)),
                          if (currentSubtitle.isNotEmpty)
                            Positioned(
                              left: 16, right: 16, bottom: controlsVisible ? 100 : 20,
                              child: IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(6)),
                                  child: Text(currentSubtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17)),
                                ),
                              ),
                            ),
                          if (controlsVisible)
                            Positioned.fill(
                              child: ColoredBox(
                                color: Colors.black.withValues(alpha: 0.16),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Align(alignment: Alignment.topRight, child: IconButton(color: Colors.white, onPressed: _loadSubtitles, icon: const Icon(Icons.subtitles))),
                                    IconButton.filled(
                                      iconSize: 44,
                                      onPressed: () => value.isPlaying ? controller.pause() : controller.play(),
                                      icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            children: [
                                              Text(_time(position), style: const TextStyle(color: Colors.white)),
                                              Expanded(
                                                child: Slider(
                                                  min: 0,
                                                  max: duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1,
                                                  value: position.inMilliseconds.clamp(0, duration.inMilliseconds > 0 ? duration.inMilliseconds : 1).toDouble(),
                                                  onChanged: (v) => controller.seekTo(Duration(milliseconds: v.round())),
                                                ),
                                              ),
                                              Text(_time(duration), style: const TextStyle(color: Colors.white)),
                                            ],
                                          ),
                                          Row(
                                            children: [
                                              IconButton(
                                                color: Colors.white,
                                                tooltip: volume > 0 ? 'Mute' : 'Unmute',
                                                onPressed: () {
                                                  final next = volume > 0 ? 0.0 : 1.0;
                                                  setState(() => volume = next);
                                                  controller.setVolume(next);
                                                },
                                                icon: Icon(volume > 0 ? Icons.volume_up : Icons.volume_off),
                                              ),
                                              SizedBox(
                                                width: 92,
                                                child: Slider(
                                                  min: 0,
                                                  max: 1,
                                                  value: volume.clamp(0.0, 1.0),
                                                  onChanged: (next) {
                                                    setState(() => volume = next);
                                                    controller.setVolume(next);
                                                  },
                                                ),
                                              ),
                                              const Spacer(),
                                              PopupMenuButton<double>(
                                                tooltip: 'Playback speed',
                                                initialValue: playbackSpeed,
                                                onSelected: _setPlaybackSpeed,
                                                itemBuilder: (_) => [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                                                    .map((speed) => PopupMenuItem(value: speed, child: Text(speed.toString() + 'x'))
                                                    ).toList(),
                                                child: Padding(padding: const EdgeInsets.all(12), child: Text(playbackSpeed.toString() + 'x', style: const TextStyle(color: Colors.white))),
                                              ),
                                              IconButton(color: Colors.white, tooltip: 'Fullscreen', onPressed: _toggleFullscreen, icon: Icon(fullscreen ? Icons.fullscreen_exit : Icons.fullscreen)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}

