import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'sky_glyphs.dart';
import 'sky_theme.dart';
import 'sky_widgets.dart';

const _repo = 'Angela459/StaryTimer';
const _page = 'https://github.com/$_repo/releases/latest';
final _version = RegExp(r'^v?([0-9]+)\.([0-9]+)\.([0-9]+)$');

bool isNewerVersion(String candidate, String installed) {
  final a = _version.firstMatch(candidate), b = _version.firstMatch(installed);
  if (a == null || b == null) return false;
  for (var i = 1; i <= 3; i++) {
    final compare = int.parse(a[i]!).compareTo(int.parse(b[i]!));
    if (compare != 0) return compare > 0;
  }
  return false;
}

class _Release {
  const _Release(this.tag, this.notes, this.bytes, this.digest);
  final String tag, notes;
  final int bytes;
  final String? digest;

  Uri get apk => Uri.parse(
    'https://github.com/$_repo/releases/download/$tag/StaryTimer-$tag.apk',
  );

  factory _Release.fromGitHub(Map<String, dynamic> json) {
    final tag = json['tag_name'];
    if (tag is! String ||
        !_version.hasMatch(tag) ||
        json['draft'] != false ||
        json['prerelease'] != false) {
      throw const FormatException();
    }
    final notes = (json['body'] as String? ?? '').trim();
    final release = _Release(tag, notes, 0, null);
    for (final file in json['assets'] as List) {
      if (file['browser_download_url'] != release.apk.toString() ||
          file['state'] != 'uploaded') {
        continue;
      }
      final sha = file['digest'];
      final size = file['size'];
      if (size is int &&
          size > 0 &&
          size <= 256 * 1024 * 1024 &&
          sha is String &&
          RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch(sha)) {
        return _Release(tag, notes, size, sha.substring(7));
      }
    }
    // Even when a release has no verifiable APK we can still show the release page.
    return release;
  }
}

enum _Phase { idle, checking, preparing, downloading, verifying }

class AppUpdates extends ChangeNotifier {
  AppUpdates(this._preferences);
  final File _preferences;
  static const _channel = MethodChannel('com.starytimer.app/updates');
  String? installed;
  bool automatic = true;
  bool _disposed = false;
  DateTime? _lastCheck;
  DateTime? _lastAttempt;
  _Release? _next;
  String? _cachedTag;
  _Phase _phase = _Phase.idle;
  double _progress = 0;
  String? _status;
  HttpClient? _client;
  Future<void> _pending = Future.value();

  String get summary => _cachedTag != null
      ? '新版 $_cachedTag'
      : installed == null
      ? '检查更新'
      : 'v$installed';
  bool get hasUpdate => _cachedTag != null;
  bool get _busy => _phase != _Phase.idle;

  @override
  void dispose() {
    _disposed = true;
    _client?.close(force: true);
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    try {
      installed = await _channel.invokeMethod<String>('version');
      if (await _preferences.exists()) {
        final json = jsonDecode(await _preferences.readAsString()) as Map;
        automatic = json['automatic'] != false;
        _lastCheck = DateTime.tryParse(json['checked'] as String? ?? '');
        // A previously offered release must still be visible after relaunch.
        if (json['version'] != installed) {
          _lastCheck = null;
        } else if (json['offered'] case final String tag) {
          if (isNewerVersion(tag, installed!)) _cachedTag = tag;
        }
      }
    } on MissingPluginException {
      return;
    } catch (_) {
      // A corrupt preference file must never prevent access to focus data.
    }
    _notify();
  }

  Future<void> _persist() {
    final contents = jsonEncode({
      'version': installed,
      'automatic': automatic,
      'checked': _lastCheck?.toIso8601String(),
      'offered': _cachedTag,
    });
    _pending = _pending
        .then((_) async {
          final temporary = File('${_preferences.path}.tmp');
          await temporary.writeAsString(contents, flush: true);
          await temporary.rename(_preferences.path);
        })
        .catchError((Object _) {
          _status = '更新设置未能保存，请检查可用空间。';
          _notify();
        });
    return _pending;
  }

  Future<void> _setAutomatic(bool value) async {
    automatic = value;
    _notify();
    await _persist();
    if (value && !_disposed) await check();
  }

  Future<Map<String, dynamic>> _readJson(HttpClientResponse response) async {
    if (response.statusCode != HttpStatus.ok) {
      throw const HttpException('Release unavailable');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 12))) {
      if (bytes.length + chunk.length > 1024 * 1024) {
        throw const FormatException();
      }
      bytes.add(chunk);
    }
    return jsonDecode(utf8.decode(bytes.takeBytes())) as Map<String, dynamic>;
  }

  Future<_Release> _latest(HttpClient client) async {
    try {
      final req = await client.getUrl(
        Uri.https('api.github.com', '/repos/$_repo/releases/latest'),
      );
      req.headers.set('Accept', 'application/vnd.github+json');
      req.followRedirects = false;
      final response = await req.close().timeout(const Duration(seconds: 12));
      return _Release.fromGitHub(await _readJson(response));
    } catch (_) {
      // Shared networks can exhaust GitHub's anonymous API quota. The latest
      // public release still redirects to the stable version's tag.
      final uri = Uri.parse(_page);
      final request = await client.headUrl(uri);
      request.followRedirects = false;
      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      final location = response.headers.value(HttpHeaders.locationHeader);
      await response.drain<void>().timeout(const Duration(seconds: 8));
      if (!response.isRedirect || location == null) {
        throw const FormatException();
      }
      final target = uri.resolve(location);
      final tag = target.pathSegments.last;
      if (!_version.hasMatch(tag) ||
          target.toString() != 'https://github.com/$_repo/releases/tag/$tag') {
        throw const FormatException();
      }
      final basic = _Release(tag, '', 0, null);
      if (!Platform.isAndroid || !isNewerVersion(tag, installed!)) return basic;
      try {
        final metadata = await _getAsset(
          client,
          basic.apk.resolve('update.json'),
        );
        final release = _Release.fromGitHub(await _readJson(metadata));
        if (release.tag == tag) return release;
      } catch (_) {
        // No verified metadata: offer the official download page only.
      }
      return basic;
    }
  }

  Future<bool> check({bool background = false}) async {
    if (_disposed || _busy) return false;
    final now = DateTime.now();
    if (background) {
      if (!automatic || installed == null) return false;
      final last = _lastCheck;
      if (last != null && DateUtils.isSameDay(now, last)) return false;
      if (_lastAttempt != null &&
          now.difference(_lastAttempt!).abs() < const Duration(minutes: 15)) {
        return false;
      }
    }
    _lastAttempt = now;
    _phase = _Phase.checking;
    _status = null;
    _notify();
    final client = _newClient();
    try {
      installed ??= await _channel.invokeMethod<String>('version');
      if (installed == null || !_version.hasMatch(installed!)) {
        throw const FormatException();
      }
      final release = await _latest(client);
      if (_disposed) return false;
      _next = isNewerVersion(release.tag, installed!) ? release : null;
      _cachedTag = _next?.tag;
      _lastCheck = now;
      _status = hasUpdate ? null : '当前已是最新版本';
      await _persist();
      return hasUpdate;
    } catch (_) {
      _status = '暂时无法检查更新，请稍后重试或查看发布页。';
      return false;
    } finally {
      client.close(force: true);
      _client = null;
      _phase = _Phase.idle;
      _notify();
    }
  }

  HttpClient _newClient() {
    final client = HttpClient()
      ..userAgent = 'StaryTimer'
      ..connectionTimeout = const Duration(seconds: 10);
    _client = client;
    return client;
  }

  Future<void> _openPage() async {
    try {
      await _channel.invokeMethod<void>('openReleases');
    } catch (_) {
      _status = '未能打开浏览器，请访问 $_page';
      _notify();
    }
  }

  Future<HttpClientResponse> _getAsset(HttpClient client, Uri url) async {
    for (var n = 0; n < 5; n++) {
      if (url.scheme != 'https' ||
          url.port != 443 ||
          url.userInfo.isNotEmpty ||
          !const {
            'github.com',
            'release-assets.githubusercontent.com',
            'objects.githubusercontent.com',
          }.contains(url.host)) {
        throw const FormatException();
      }
      final request = await client.getUrl(url);
      request.followRedirects = false;
      final response = await request.close().timeout(
        const Duration(seconds: 25),
      );
      if (response.statusCode == 200) return response;
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (!response.isRedirect || location == null) {
        throw const HttpException('No APK');
      }
      url = url.resolve(location);
      await response.drain<void>().timeout(const Duration(seconds: 10));
    }
    throw const HttpException('Redirect limit');
  }

  Future<void> _install(_Release release, bool Function() timing) async {
    if (_busy || _disposed || timing()) return;
    if (!Platform.isAndroid || release.digest == null) {
      await _openPage();
      return;
    }
    _phase = _Phase.preparing;
    _status = null;
    _progress = 0;
    _notify();
    final client = _newClient();
    File? partial;
    try {
      final path = await _channel.invokeMethod<String>('prepare');
      if (path == null || _disposed) {
        _status = '允许安装此来源的应用后，可再次选择更新。';
        return;
      }
      _phase = _Phase.downloading;
      _notify();
      final response = await _getAsset(client, release.apk);
      if (response.contentLength >= 0 &&
          response.contentLength != release.bytes) {
        throw const FormatException();
      }
      final file = File(path);
      partial = file;
      var received = 0;
      final chunks = response.timeout(const Duration(seconds: 30)).map((bytes) {
        received += bytes.length;
        if (received > release.bytes) throw const FormatException();
        if (received / release.bytes - _progress >= .005) {
          _progress = received / release.bytes;
          _notify();
        }
        return bytes;
      });
      await chunks.pipe(file.openWrite());
      if (received != release.bytes || _disposed) throw const FormatException();
      if (timing() ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        _status = '请在计时结束后，保持应用在前台并重新更新。';
        return;
      }
      _phase = _Phase.verifying;
      _notify();
      await _channel.invokeMethod<void>('install', {
        'sha256': release.digest,
        'version': release.tag.replaceFirst(RegExp('^v'), ''),
      });
      partial = null;
      _status = '请在系统安装界面确认更新。';
    } on PlatformException catch (e) {
      _status = e.message ?? '无法启动安装程序。';
    } on FormatException {
      _status = '安装包校验失败，已停止更新。';
    } catch (_) {
      _status = _client == null ? '已取消下载' : '下载失败，请检查网络或前往发布页。';
    } finally {
      if (partial != null) {
        try {
          await partial.delete();
        } on FileSystemException {
          /* A failed connection may leave no file. */
        }
      }
      client.close(force: true);
      _client = null;
      _phase = _Phase.idle;
      _notify();
    }
  }

  void _cancel() {
    if (_phase == _Phase.downloading) {
      _client?.close(force: true);
      _client = null;
    }
  }
}

/// Both the automatic notice and the account row open the very same sheet.
Future<void> showUpdateSheet(
  BuildContext context,
  AppUpdates updates,
  bool Function() timing,
) {
  if (updates.hasUpdate && updates._next == null) unawaited(updates.check());
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: updates,
        builder: (context, _) {
          final next = updates._next;
          final apk = next != null && Platform.isAndroid && next.digest != null;
          final phase = updates._phase;
          final working = updates._busy;
          final checking = phase == _Phase.checking;
          final downloading = phase == _Phase.downloading;
          final blocked = apk && timing();
          final caption = switch (phase) {
            _Phase.checking => '正在检查更新…',
            _Phase.preparing => '等待系统授权…',
            _Phase.downloading => '正在下载 ${(updates._progress * 100).floor()}%',
            _Phase.verifying => '正在校验安装包…',
            _Phase.idle =>
              next == null
                  ? '检查更新'
                  : apk
                  ? '下载并更新 · ${(next.bytes / 1048576).toStringAsFixed(1)} MB'
                  : '前往发布页',
          };
          return PopScope(
            canPop: !working || checking,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SkyGlyph(SkyIcon.update, size: 40),
                  const SizedBox(height: 10),
                  SkyTitle(
                    child: Text(
                      next == null ? '应用更新' : '发现新版本 ${next.tag}',
                      style: inscription,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    updates.installed == null
                        ? '星空计时器'
                        : '当前版本 v${updates.installed}',
                    style: const TextStyle(color: mist),
                  ),
                  const SizedBox(height: 18),
                  SkyPanel(
                    child: SwitchListTile(
                      title: const Text('自动检查更新'),
                      subtitle: const Text('每天首次打开时检查新版'),
                      value: updates.automatic,
                      onChanged: working ? null : updates._setAutomatic,
                    ),
                  ),
                  if (next != null) ...[
                    if (next.notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          next.notes.replaceAll('**', '').replaceAll('`', ''),
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(height: 1.55, color: mist),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      blocked
                          ? '结束本次计时后即可更新。'
                          : apk
                          ? '下载后会校验安装包与签名，安装需要你在系统中确认。'
                          : Platform.isIOS
                          ? 'iOS 安装包需重新签名后安装。'
                          : '请从发布页获取对应的安装包。',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: moonlight),
                    ),
                  ],
                  if (updates._status case final message?)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: gold),
                      ),
                    ),
                  if (downloading)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: LinearProgressIndicator(
                        value: updates._progress,
                        color: jade,
                      ),
                    ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: working || blocked
                          ? null
                          : () async {
                              if (next == null) {
                                await updates.check();
                              } else if (apk) {
                                await updates._install(next, timing);
                              } else {
                                await updates._openPage();
                              }
                            },
                      child: Text(caption),
                    ),
                  ),
                  if (downloading)
                    TextButton(
                      onPressed: updates._cancel,
                      child: const Text('取消下载'),
                    )
                  else if (!working)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (next != null)
                          TextButton(
                            onPressed: () => updates.check(),
                            child: const Text('重新检查'),
                          ),
                        if (next == null || apk)
                          TextButton(
                            onPressed: updates._openPage,
                            child: const Text('查看发布页'),
                          ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('关闭'),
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
  );
}
