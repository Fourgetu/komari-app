import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/theme/sao_theme.dart';
import '../../core/network/komari_client.dart';
import '../../core/network/rpc_models.dart';
import '../../core/storage/secure_vault.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/server_profile.dart';
import '../../shared/widgets/sao_widgets.dart';

/// Bottom sheet / dialog to add a new Komari server or edit/login to an existing one.
Future<bool?> showSiteEditorSheet(
  BuildContext context, {
  ServerProfile? existing,
  AuthMode? initialAuthMode,
}) {
  return showModalBottomSheet<bool>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SiteEditorSheet(
      existing: existing,
      initialAuthMode: initialAuthMode,
    ),
  );
}

class _SiteEditorSheet extends ConsumerStatefulWidget {
  const _SiteEditorSheet({this.existing, this.initialAuthMode});

  final ServerProfile? existing;
  final AuthMode? initialAuthMode;

  @override
  ConsumerState<_SiteEditorSheet> createState() => _SiteEditorSheetState();
}

class _SiteEditorSheetState extends ConsumerState<_SiteEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _passCtrl;
  late final TextEditingController _twoFaCtrl;
  late final TextEditingController _apiKeyCtrl;

  late AuthMode _authMode;
  late TransportMode _transportMode;
  bool _obscurePass = true;
  bool _obscureKey = true;
  bool _show2FAField = false;
  bool _busy = false;
  String? _statusMsg;
  bool _statusIsError = false;
  bool _hasExistingApiKey = false;
  bool _hasExistingSession = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _urlCtrl = TextEditingController(text: e?.baseUrl ?? '');
    _userCtrl = TextEditingController(text: e?.username ?? '');
    _passCtrl = TextEditingController();
    _twoFaCtrl = TextEditingController();
    _apiKeyCtrl = TextEditingController();
    _authMode = widget.initialAuthMode ?? e?.authMode ?? AuthMode.guest;
    _transportMode = e?.transportMode ?? TransportMode.auto;
    if (e != null) {
      _loadSecretFlags(e.id);
    }
  }

  Future<void> _loadSecretFlags(String id) async {
    final vault = ref.read(secureVaultProvider);
    final k = await vault.readApiKey(id);
    final s = await vault.readSessionToken(id);
    if (!mounted) return;
    setState(() {
      _hasExistingApiKey = k != null && k.isNotEmpty;
      _hasExistingSession = s != null && s.isNotEmpty;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _twoFaCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    final normalized = KomariFormatters.normalizeBaseUrl(_urlCtrl.text);
    if (normalized.isEmpty || Uri.tryParse(normalized)?.host.isEmpty != false) {
      setState(() {
        _statusIsError = true;
        _statusMsg = '请输入有效的服务器地址（例如 $kExampleSiteUrl）';
      });
      return;
    }

    setState(() {
      _busy = true;
      _statusMsg = '正在探测服务器接口…';
      _statusIsError = false;
    });

    try {
      final tempVault = MemorySecureVault();
      final tempId = widget.existing?.id ?? 'probe';
      if (_authMode == AuthMode.apiKey) {
        final key = _apiKeyCtrl.text.trim().isNotEmpty
            ? _apiKeyCtrl.text.trim()
            : (widget.existing != null
                ? await ref.read(secureVaultProvider).readApiKey(widget.existing!.id)
                : null);
        if (key != null && key.isNotEmpty) {
          await tempVault.writeApiKey(tempId, key);
        }
      } else if (_authMode == AuthMode.password &&
          _passCtrl.text.isEmpty &&
          widget.existing != null) {
        final sess = await ref
            .read(secureVaultProvider)
            .readSessionToken(widget.existing!.id);
        if (sess != null) await tempVault.writeSessionToken(tempId, sess);
      }

      final tempProfile = ServerProfile(
        id: tempId,
        name: _nameCtrl.text.trim(),
        baseUrl: normalized,
        authMode: _authMode,
        transportMode: _transportMode,
        createdAt: DateTime.now().toUtc(),
      );
      final client = KomariClient(profile: tempProfile, vault: tempVault);
      final pub = await client.getPublicInfo();
      final ver = await client.getVersion();
      final me = await client.getMe();

      if (_nameCtrl.text.trim().isEmpty && pub.sitename.isNotEmpty) {
        _nameCtrl.text = pub.sitename;
      }

      final verStr = ver?.version.isNotEmpty == true ? ' · v${ver!.version}' : '';
      final roleStr = me.loggedIn
          ? '已认证（${me.username}）'
          : (pub.privateSite ? '私有站点（需登录）' : '访客可访问');

      if (!mounted) return;
      setState(() {
        _statusIsError = false;
        _statusMsg = '连接成功：${pub.sitename}$verStr · $roleStr';
      });
    } on KomariException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMsg = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMsg = '连接失败：$e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final normalized = KomariFormatters.normalizeBaseUrl(_urlCtrl.text);
    final name = _nameCtrl.text.trim().isEmpty
        ? (Uri.tryParse(normalized)?.host ?? 'Komari')
        : _nameCtrl.text.trim();

    if (_authMode == AuthMode.apiKey &&
        _apiKeyCtrl.text.trim().isEmpty &&
        !_hasExistingApiKey) {
      setState(() {
        _statusIsError = true;
        _statusMsg = '请输入至少 12 位的 Komari API Key';
      });
      return;
    }

    if (_authMode == AuthMode.password &&
        _passCtrl.text.isEmpty &&
        !_hasExistingSession) {
      setState(() {
        _statusIsError = true;
        _statusMsg = '请输入管理员密码以完成登录';
      });
      return;
    }

    setState(() {
      _busy = true;
      _statusIsError = false;
      _statusMsg = _authMode == AuthMode.password && _passCtrl.text.isNotEmpty
          ? '正在登录…'
          : '正在保存…';
    });

    try {
      final vault = ref.read(secureVaultProvider);
      final notifier = ref.read(serversProvider.notifier);

      // Verify password login before committing profile change.
      String? newSessionToken;
      if (_authMode == AuthMode.password && _passCtrl.text.isNotEmpty) {
        final tempVault = MemorySecureVault();
        final probeClient = KomariClient(
          profile: ServerProfile(
            id: 'login-temp',
            name: name,
            baseUrl: normalized,
            authMode: AuthMode.password,
            createdAt: DateTime.now().toUtc(),
          ),
          vault: tempVault,
        );
        newSessionToken = await probeClient.loginWithPassword(
          username: _userCtrl.text.trim(),
          password: _passCtrl.text,
          twoFactorCode: _twoFaCtrl.text.trim(),
        );
      }

      // Verify API key if newly entered.
      if (_authMode == AuthMode.apiKey && _apiKeyCtrl.text.trim().isNotEmpty) {
        final key = _apiKeyCtrl.text.trim();
        final tempVault = MemorySecureVault();
        await tempVault.writeApiKey('key-temp', key);
        final probeClient = KomariClient(
          profile: ServerProfile(
            id: 'key-temp',
            name: name,
            baseUrl: normalized,
            authMode: AuthMode.apiKey,
            createdAt: DateTime.now().toUtc(),
          ),
          vault: tempVault,
        );
        final me = await probeClient.getMe();
        if (!me.loggedIn) {
          throw const KomariException(
            kind: KomariErrorKind.unauthorized,
            message: 'API Key 无效或长度不足 12 位，请在 Komari 后台核对',
          );
        }
      }

      if (widget.existing == null) {
        final created = await notifier.addServer(
          name: name,
          baseUrl: normalized,
          authMode: _authMode,
          username: _authMode == AuthMode.password ? _userCtrl.text.trim() : null,
          transportMode: _transportMode,
          apiKey: _authMode == AuthMode.apiKey ? _apiKeyCtrl.text.trim() : null,
          activate: true,
        );
        if (newSessionToken != null) {
          await vault.writeSessionToken(created.id, newSessionToken);
        }
      } else {
        final updated = widget.existing!.copyWith(
          name: name,
          baseUrl: normalized,
          authMode: _authMode,
          username: _authMode == AuthMode.password ? _userCtrl.text.trim() : null,
          clearUsername: _authMode != AuthMode.password,
          transportMode: _transportMode,
        );
        await notifier.updateServer(
          updated,
          newApiKey:
              _authMode == AuthMode.apiKey && _apiKeyCtrl.text.trim().isNotEmpty
                  ? _apiKeyCtrl.text.trim()
                  : null,
          clearSecrets: _authMode == AuthMode.guest,
        );
        if (newSessionToken != null) {
          await vault.writeSessionToken(updated.id, newSessionToken);
        }
        await notifier.selectServer(updated.id);
      }

      await ref.read(clusterProvider.notifier).refreshAll();
      if (mounted) Navigator.of(context).pop(true);
    } on KomariException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMsg = e.message;
        if (e.needs2FA) _show2FAField = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMsg = '保存失败：$e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sao;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.existing == null ? '添加 Komari 站点' : '站点与登录设置',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: '站点地址',
                  hintText: kExampleSiteUrl,
                  prefixIcon: Icon(Icons.link_rounded, size: 20),
                ),
                validator: (v) {
                  final norm = KomariFormatters.normalizeBaseUrl(v ?? '');
                  final uri = Uri.tryParse(norm);
                  if (norm.isEmpty || uri == null || uri.host.isEmpty) {
                    return '请输入合法的 HTTP/HTTPS 域名或 IP';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '站点别名（可选）',
                  hintText: '留空自动使用站点标题',
                  prefixIcon: Icon(Icons.label_outline_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '鉴权方式',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SaoSegmentedPill<AuthMode>(
                  selected: _authMode,
                  items: const [
                    (value: AuthMode.guest, label: '访客免登'),
                    (value: AuthMode.password, label: '账密 + 2FA'),
                    (value: AuthMode.apiKey, label: 'API Key（推荐）'),
                  ],
                  onChanged: (m) => setState(() {
                    _authMode = m;
                    _statusMsg = null;
                  }),
                ),
              ),
              const SizedBox(height: 12),
              if (_authMode == AuthMode.guest)
                SaoCard(
                  nested: true,
                  radius: 12,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '访客模式可免登录浏览公开站点的节点、负载与 Ping 曲线。资产总值、隐藏节点与后台管理功能需登录后查看。',
                    style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                  ),
                ),
              if (_authMode == AuthMode.password) ...[
                TextFormField(
                  controller: _userCtrl,
                  decoration: const InputDecoration(
                    labelText: '管理员用户名',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                  validator: (v) {
                    if (_authMode == AuthMode.password &&
                        (v == null || v.trim().isEmpty) &&
                        !_hasExistingSession) {
                      return '请输入用户名';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: _obscurePass,
                  decoration: InputDecoration(
                    labelText: _hasExistingSession
                        ? '管理员密码（留空沿用当前会话）'
                        : '管理员密码',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePass
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),
                ),
                if (_show2FAField) ...[
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _twoFaCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    decoration: const InputDecoration(
                      labelText: '2FA 双重验证码（TOTP）',
                      hintText: '输入 6 位动态码',
                      counterText: '',
                      prefixIcon: Icon(Icons.shield_outlined, size: 20),
                    ),
                  ),
                ] else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _show2FAField = true),
                      child: const Text('账号开启了 2FA？点此填写验证码'),
                    ),
                  ),
                Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 14, color: p.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '若仅启用了 GitHub/QQ/OIDC 登录，建议在网页后台生成 API Key 填入。',
                        style: TextStyle(fontSize: 11.5, color: p.textMuted),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final norm = KomariFormatters.normalizeBaseUrl(_urlCtrl.text);
                        if (norm.isNotEmpty) {
                          launchUrl(
                            Uri.parse('$norm/admin'),
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      child: const Text('打开后台', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
              if (_authMode == AuthMode.apiKey) ...[
                TextFormField(
                  controller: _apiKeyCtrl,
                  obscureText: _obscureKey,
                  decoration: InputDecoration(
                    labelText: _hasExistingApiKey
                        ? 'API Key（已加密保存，留空保持不变）'
                        : 'API Key（Bearer Token）',
                    hintText: '在 Komari 后台设置中生成（≥ 12 位）',
                    prefixIcon: const Icon(Icons.key_rounded, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureKey
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscureKey = !_obscureKey),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '使用系统安全存储（Android Keystore / iOS Keychain）加密保存，无 Cookie 过期问题，最适合桌面小组件与后台巡检；且远程执行免重复 2FA。',
                  style: TextStyle(fontSize: 11.5, color: p.textMuted),
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<TransportMode>(
                initialValue: _transportMode,
                decoration: const InputDecoration(
                  labelText: '实时数据通道',
                  prefixIcon: Icon(Icons.sync_rounded, size: 20),
                ),
                items: [
                  for (final m in TransportMode.values)
                    DropdownMenuItem(value: m, child: Text(m.label, style: const TextStyle(fontSize: 13))),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _transportMode = v);
                },
              ),
              if (_statusMsg != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _statusIsError ? p.dangerSoft : p.brandSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (_statusIsError ? p.danger : p.brand).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _statusIsError
                            ? Icons.error_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 18,
                        color: _statusIsError ? p.danger : p.brand,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusMsg!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _statusIsError ? p.danger : p.brand,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _testConnection,
                      icon: const Icon(Icons.wifi_tethering_rounded, size: 18),
                      label: const Text('测试连接'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _authMode == AuthMode.password &&
                                      _passCtrl.text.isNotEmpty
                                  ? '登录并保存'
                                  : '保存并连接',
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
