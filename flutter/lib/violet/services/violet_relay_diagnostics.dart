import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

enum VioletCheckStatus { pass, warn, fail }

enum VioletNatLoopbackAssessment {
  none,
  likelyHairpinBlocked,
  sameLanTarget,
  carrierGradeNat,
  loopbackAddress,
}

@immutable
class VioletServerEndpoint {
  const VioletServerEndpoint({
    required this.raw,
    required this.host,
    this.port,
  });

  final String raw;
  final String host;
  final int? port;

  bool get isEmpty => host.isEmpty;

  static VioletServerEndpoint parse(String rawInput) {
    var trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const VioletServerEndpoint(raw: '', host: '');
    }
    // 剥离误填的 scheme 与路径
    final schemeIdx = trimmed.indexOf('://');
    if (schemeIdx > 0) {
      trimmed = trimmed.substring(schemeIdx + 3);
    }
    final slashIdx = trimmed.indexOf('/');
    if (slashIdx >= 0) {
      trimmed = trimmed.substring(0, slashIdx);
    }
    trimmed = trimmed.trim();
    if (trimmed.isEmpty) {
      return VioletServerEndpoint(raw: rawInput.trim(), host: '');
    }

    // [ipv6]:port 或 [ipv6]
    if (trimmed.startsWith('[')) {
      final closeIdx = trimmed.indexOf(']');
      if (closeIdx > 1) {
        final host = trimmed.substring(1, closeIdx).trim();
        int? port;
        if (closeIdx + 1 < trimmed.length && trimmed[closeIdx + 1] == ':') {
          port = int.tryParse(trimmed.substring(closeIdx + 2));
        }
        return VioletServerEndpoint(raw: rawInput.trim(), host: host, port: port);
      }
    }

    // 多个冒号视为裸 IPv6 地址
    final firstColon = trimmed.indexOf(':');
    final lastColon = trimmed.lastIndexOf(':');
    if (firstColon > 0 && firstColon == lastColon) {
      final host = trimmed.substring(0, firstColon).trim();
      final port = int.tryParse(trimmed.substring(firstColon + 1).trim());
      if (port != null && port > 0 && port <= 65535) {
        return VioletServerEndpoint(raw: rawInput.trim(), host: host, port: port);
      }
    }

    return VioletServerEndpoint(raw: rawInput.trim(), host: trimmed);
  }
}

@immutable
class VioletPortCheckItem {
  const VioletPortCheckItem({
    required this.protocol,
    required this.host,
    required this.port,
    required this.role,
    required this.status,
    required this.summary,
    this.latencyMs,
    this.fixHint,
  });

  final String protocol;
  final String host;
  final int port;
  final String role;
  final VioletCheckStatus status;
  final String summary;
  final int? latencyMs;
  final String? fixHint;

  String get label => '$protocol $port';
}

@immutable
class VioletTcpProbeOutcome {
  const VioletTcpProbeOutcome({
    required this.reachable,
    this.latencyMs,
    this.error,
  });

  final bool reachable;
  final int? latencyMs;
  final String? error;
}

enum VioletUdpProbeKind { replied, sentNoReply, refused, error }

@immutable
class VioletUdpProbeOutcome {
  const VioletUdpProbeOutcome({
    required this.kind,
    this.latencyMs,
    this.error,
  });

  final VioletUdpProbeKind kind;
  final int? latencyMs;
  final String? error;
}

@immutable
class VioletRelayDiagnosticReport {
  const VioletRelayDiagnosticReport({
    required this.idHost,
    required this.relayHost,
    required this.resolvedIdIps,
    required this.localLanIps,
    required this.checks,
    required this.natAssessment,
    required this.natSummary,
    required this.natAdvice,
    required this.checkedAt,
  });

  final String idHost;
  final String relayHost;
  final List<String> resolvedIdIps;
  final List<String> localLanIps;
  final List<VioletPortCheckItem> checks;
  final VioletNatLoopbackAssessment natAssessment;
  final String natSummary;
  final String natAdvice;
  final DateTime checkedAt;

  VioletCheckStatus get overallStatus {
    if (checks.any((c) => c.status == VioletCheckStatus.fail)) {
      return VioletCheckStatus.fail;
    }
    if (natAssessment == VioletNatLoopbackAssessment.likelyHairpinBlocked ||
        checks.any((c) => c.status == VioletCheckStatus.warn)) {
      return VioletCheckStatus.warn;
    }
    return VioletCheckStatus.pass;
  }

  String get headline {
    if (natAssessment == VioletNatLoopbackAssessment.likelyHairpinBlocked) {
      return '疑似路由器不支持 NAT 回环，内网访问公网域名受阻';
    }
    final failed = checks.where((c) => c.status == VioletCheckStatus.fail).length;
    if (failed == 0) {
      return '核心 TCP 通道全部连通，中继节点可用';
    }
    if (failed == checks.length) {
      return '目标服务器全部端口不可达';
    }
    return '检测到 $failed 项端口异常，请检查防火墙放行';
  }
}

typedef VioletDnsLookupFn = Future<List<InternetAddress>> Function(String host);
typedef VioletLocalIpsFn = Future<List<String>> Function();
typedef VioletTcpProbeFn = Future<VioletTcpProbeOutcome> Function(
  String host,
  int port,
  Duration timeout,
);
typedef VioletUdpProbeFn = Future<VioletUdpProbeOutcome> Function(
  String host,
  int port,
  Duration timeout,
);

class VioletRelayDiagnosticsRunner {
  VioletRelayDiagnosticsRunner({
    VioletDnsLookupFn? dnsLookup,
    VioletLocalIpsFn? localIpsProvider,
    VioletTcpProbeFn? tcpProbe,
    VioletUdpProbeFn? udpProbe,
    this.timeout = const Duration(milliseconds: 2200),
  })  : _dnsLookup = dnsLookup ?? _defaultDnsLookup,
        _localIpsProvider = localIpsProvider ?? _defaultLocalIps,
        _tcpProbe = tcpProbe ?? _defaultTcpProbe,
        _udpProbe = udpProbe ?? _defaultUdpProbe;

  final VioletDnsLookupFn _dnsLookup;
  final VioletLocalIpsFn _localIpsProvider;
  final VioletTcpProbeFn _tcpProbe;
  final VioletUdpProbeFn _udpProbe;
  final Duration timeout;

  static Future<List<InternetAddress>> _defaultDnsLookup(String host) async {
    final parsed = InternetAddress.tryParse(host);
    if (parsed != null) return [parsed];
    return InternetAddress.lookup(host);
  }

  static Future<List<String>> _defaultLocalIps() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.any,
      );
      final ips = <String>[];
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.isLinkLocal) {
            ips.add(addr.address);
          }
        }
      }
      return ips;
    } catch (_) {
      return const [];
    }
  }

  static Future<VioletTcpProbeOutcome> _defaultTcpProbe(
    String host,
    int port,
    Duration timeout,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      sw.stop();
      socket.destroy();
      return VioletTcpProbeOutcome(
        reachable: true,
        latencyMs: sw.elapsedMilliseconds,
      );
    } on SocketException catch (error) {
      sw.stop();
      return VioletTcpProbeOutcome(
        reachable: false,
        latencyMs: sw.elapsedMilliseconds,
        error: error.osError?.message ?? error.message,
      );
    } on TimeoutException {
      sw.stop();
      return VioletTcpProbeOutcome(
        reachable: false,
        latencyMs: sw.elapsedMilliseconds,
        error: '连接超时',
      );
    } catch (error) {
      sw.stop();
      return VioletTcpProbeOutcome(
        reachable: false,
        latencyMs: sw.elapsedMilliseconds,
        error: '$error',
      );
    }
  }

  static Future<VioletUdpProbeOutcome> _defaultUdpProbe(
    String host,
    int port,
    Duration timeout,
  ) async {
    final sw = Stopwatch()..start();
    RawDatagramSocket? socket;
    try {
      final addrs = await _defaultDnsLookup(host);
      if (addrs.isEmpty) {
        return const VioletUdpProbeOutcome(
          kind: VioletUdpProbeKind.error,
          error: '域名无法解析',
        );
      }
      final target = addrs.first;
      final bindAddr = target.type == InternetAddressType.IPv6
          ? InternetAddress.anyIPv6
          : InternetAddress.anyIPv4;
      socket = await RawDatagramSocket.bind(bindAddr, 0);
      final completer = Completer<VioletUdpProbeOutcome>();
      final sub = socket.listen(
        (event) {
          if (event == RawSocketEvent.read && !completer.isCompleted) {
            final dg = socket?.receive();
            if (dg != null) {
              sw.stop();
              completer.complete(
                VioletUdpProbeOutcome(
                  kind: VioletUdpProbeKind.replied,
                  latencyMs: sw.elapsedMilliseconds,
                ),
              );
            }
          }
        },
        onError: (Object error) {
          if (!completer.isCompleted) {
            sw.stop();
            completer.complete(
              VioletUdpProbeOutcome(
                kind: VioletUdpProbeKind.refused,
                latencyMs: sw.elapsedMilliseconds,
                error: '$error',
              ),
            );
          }
        },
      );

      // 发送轻量的探测字节（不要求服务端响应明文，重点探测发包可达性与 ICMP 拒绝）
      final sent = socket.send(const <int>[0x00, 0x00, 0x00, 0x00], target, port);
      if (sent <= 0) {
        await sub.cancel();
        return const VioletUdpProbeOutcome(
          kind: VioletUdpProbeKind.error,
          error: 'UDP 发包失败',
        );
      }

      final udpWait = timeout > const Duration(milliseconds: 900)
          ? const Duration(milliseconds: 900)
          : timeout;
      final outcome = await completer.future.timeout(
        udpWait,
        onTimeout: () {
          sw.stop();
          return VioletUdpProbeOutcome(
            kind: VioletUdpProbeKind.sentNoReply,
            latencyMs: sw.elapsedMilliseconds,
          );
        },
      );
      await sub.cancel();
      return outcome;
    } on SocketException catch (error) {
      sw.stop();
      return VioletUdpProbeOutcome(
        kind: VioletUdpProbeKind.refused,
        latencyMs: sw.elapsedMilliseconds,
        error: error.osError?.message ?? error.message,
      );
    } catch (error) {
      sw.stop();
      return VioletUdpProbeOutcome(
        kind: VioletUdpProbeKind.error,
        latencyMs: sw.elapsedMilliseconds,
        error: '$error',
      );
    } finally {
      socket?.close();
    }
  }

  Future<VioletRelayDiagnosticReport> run({
    required String rawIdServer,
    String rawRelayServer = '',
  }) async {
    final idEndpoint = VioletServerEndpoint.parse(rawIdServer);
    final relayEndpoint = VioletServerEndpoint.parse(rawRelayServer);
    final idHost = idEndpoint.host;
    final relayHost = relayEndpoint.host.isNotEmpty ? relayEndpoint.host : idHost;

    final idPort21116 = idEndpoint.port ?? 21116;
    final natPort21115 = idEndpoint.port != null ? idEndpoint.port! - 1 : 21115;
    final relayPort21117 = relayEndpoint.port ?? 21117;

    final localIps = await _localIpsProvider();

    List<InternetAddress> resolvedId = const [];
    String? dnsError;
    if (idHost.isNotEmpty) {
      try {
        resolvedId = await _dnsLookup(idHost).timeout(timeout);
      } catch (error) {
        dnsError = '$error';
      }
    }
    final resolvedIdIps = resolvedId.map((e) => e.address).toList(growable: false);

    if (idHost.isEmpty) {
      return VioletRelayDiagnosticReport(
        idHost: '',
        relayHost: '',
        resolvedIdIps: const [],
        localLanIps: localIps,
        checks: const [],
        natAssessment: VioletNatLoopbackAssessment.none,
        natSummary: '请先填写自建 ID / 中继服务器域名或 IP',
        natAdvice: '如仅在家中同一 Wi‑Fi 下控制电脑，直接用首页「同网直连」即可，无需配置服务器。',
        checkedAt: DateTime.now(),
      );
    }

    if (resolvedId.isEmpty && dnsError != null) {
      return VioletRelayDiagnosticReport(
        idHost: idHost,
        relayHost: relayHost,
        resolvedIdIps: const [],
        localLanIps: localIps,
        checks: [
          VioletPortCheckItem(
            protocol: 'DNS',
            host: idHost,
            port: idPort21116,
            role: '域名解析',
            status: VioletCheckStatus.fail,
            summary: '域名解析失败：$dnsError',
            fixHint: '请核对域名拼写、DNS 记录是否已生效，或尝试直接填服务器公网 IP。',
          ),
        ],
        natAssessment: VioletNatLoopbackAssessment.none,
        natSummary: '未能解析目标地址，无法判断 NAT 回环状态',
        natAdvice: '请先确认域名 A/AAAA 记录与当前网络 DNS 正常。',
        checkedAt: DateTime.now(),
      );
    }

    // 并行探测 TCP 21115 / TCP 21116 / TCP 21117 / UDP 21116
    final results = await Future.wait<Object>([
      _tcpProbe(idHost, natPort21115, timeout),
      _tcpProbe(idHost, idPort21116, timeout),
      _udpProbe(idHost, idPort21116, timeout),
      _tcpProbe(relayHost, relayPort21117, timeout),
    ]);

    final tcp21115 = results[0] as VioletTcpProbeOutcome;
    final tcp21116 = results[1] as VioletTcpProbeOutcome;
    final udp21116 = results[2] as VioletUdpProbeOutcome;
    final tcp21117 = results[3] as VioletTcpProbeOutcome;

    final checks = <VioletPortCheckItem>[
      _buildTcpItem(
        host: idHost,
        port: natPort21115,
        role: 'hbbs NAT 类型检测',
        outcome: tcp21115,
        fixHint: '请确认云服务器安全组与本机防火墙已放行 TCP $natPort21115。',
      ),
      _buildTcpItem(
        host: idHost,
        port: idPort21116,
        role: 'hbbs ID 注册与打洞信令',
        outcome: tcp21116,
        fixHint: '请确认 hbbs 已启动，且路由器端口映射 / 安全组已放行 TCP $idPort21116。',
      ),
      _buildUdpItem(
        host: idHost,
        port: idPort21116,
        outcome: udp21116,
      ),
      _buildTcpItem(
        host: relayHost,
        port: relayPort21117,
        role: 'hbbr 跨网中继数据转发',
        outcome: tcp21117,
        fixHint: '请确认 hbbr 容器正在运行，并放行 TCP $relayPort21117（跨网兜底核心端口）。',
      ),
    ];

    final natInfo = assessNatLoopback(
      idHost: idHost,
      resolvedIps: resolvedIdIps,
      localLanIps: localIps,
      tcpChecks: [tcp21115, tcp21116, tcp21117],
    );

    return VioletRelayDiagnosticReport(
      idHost: idHost,
      relayHost: relayHost,
      resolvedIdIps: resolvedIdIps,
      localLanIps: localIps,
      checks: checks,
      natAssessment: natInfo.assessment,
      natSummary: natInfo.summary,
      natAdvice: natInfo.advice,
      checkedAt: DateTime.now(),
    );
  }

  VioletPortCheckItem _buildTcpItem({
    required String host,
    required int port,
    required String role,
    required VioletTcpProbeOutcome outcome,
    required String fixHint,
  }) {
    if (outcome.reachable) {
      return VioletPortCheckItem(
        protocol: 'TCP',
        host: host,
        port: port,
        role: role,
        status: VioletCheckStatus.pass,
        latencyMs: outcome.latencyMs,
        summary: '连通正常${outcome.latencyMs != null ? " (${outcome.latencyMs} ms)" : ""}',
      );
    }
    return VioletPortCheckItem(
      protocol: 'TCP',
      host: host,
      port: port,
      role: role,
      status: VioletCheckStatus.fail,
      latencyMs: outcome.latencyMs,
      summary: outcome.error?.isNotEmpty == true ? '不可达：${outcome.error}' : '端口不可达',
      fixHint: fixHint,
    );
  }

  VioletPortCheckItem _buildUdpItem({
    required String host,
    required int port,
    required VioletUdpProbeOutcome outcome,
  }) {
    switch (outcome.kind) {
      case VioletUdpProbeKind.replied:
        return VioletPortCheckItem(
          protocol: 'UDP',
          host: host,
          port: port,
          role: 'hbbs UDP 心跳与 P2P 打洞',
          status: VioletCheckStatus.pass,
          latencyMs: outcome.latencyMs,
          summary:
              'UDP 双向连通${outcome.latencyMs != null ? " (${outcome.latencyMs} ms)" : ""}',
        );
      case VioletUdpProbeKind.sentNoReply:
        return VioletPortCheckItem(
          protocol: 'UDP',
          host: host,
          port: port,
          role: 'hbbs UDP 心跳与 P2P 打洞',
          status: VioletCheckStatus.warn,
          latencyMs: outcome.latencyMs,
          summary: '已成功发包且未收到拒绝（hbbs 对探测包默认静默）',
          fixHint: '若发现设备长期离线或无法打洞，请务必确认安全组 / 路由器已放行 UDP $port。',
        );
      case VioletUdpProbeKind.refused:
      case VioletUdpProbeKind.error:
        return VioletPortCheckItem(
          protocol: 'UDP',
          host: host,
          port: port,
          role: 'hbbs UDP 心跳与 P2P 打洞',
          status: VioletCheckStatus.fail,
          latencyMs: outcome.latencyMs,
          summary: outcome.error?.isNotEmpty == true
              ? 'UDP 受阻：${outcome.error}'
              : 'UDP 端口被拒绝',
          fixHint: '请检查服务端防火墙 / NAT 端口转发是否已开放 UDP $port。',
        );
    }
  }

  static ({
    VioletNatLoopbackAssessment assessment,
    String summary,
    String advice,
  }) assessNatLoopback({
    required String idHost,
    required List<String> resolvedIps,
    required List<String> localLanIps,
    required List<VioletTcpProbeOutcome> tcpChecks,
  }) {
    final hostIsDomain = InternetAddress.tryParse(idHost) == null;
    final hasLocalPrivateIp = localLanIps.any(isPrivateLanIp);
    final anyTcpReachable = tcpChecks.any((c) => c.reachable);
    final allTcpTimedOutOrFailed =
        tcpChecks.isNotEmpty && tcpChecks.every((c) => !c.reachable);

    if (idHost.toLowerCase() == 'localhost' ||
        resolvedIps.any(isLoopbackIp)) {
      return (
        assessment: VioletNatLoopbackAssessment.loopbackAddress,
        summary: '目标地址指向本机回环（127.0.0.1 / ::1）',
        advice: '手机无法通过 127.0.0.1 访问其他设备，请填写服务器局域网 IP 或公网域名。',
      );
    }

    if (resolvedIps.any(isCarrierGradeNatIp)) {
      return (
        assessment: VioletNatLoopbackAssessment.carrierGradeNat,
        summary: '目标 IP 位于 100.64.0.0/10（虚拟组网或运营商 CGNAT 段）',
        advice: anyTcpReachable
            ? '当前通道连通，适合通过 Tailscale / 异地组网直连。'
            : '若为虚拟组网 IP，请先开启对应组网客户端；若为宽带 CGNAT 则无法直接公网端口映射。',
      );
    }

    if (resolvedIps.any(isPrivateLanIp)) {
      final sameSubnet = _hasSameSlash24(resolvedIps, localLanIps);
      return (
        assessment: VioletNatLoopbackAssessment.sameLanTarget,
        summary: sameSubnet
            ? '目标服务器与当前手机位于同一局域网段'
            : '目标地址解析为内网私网 IP（${resolvedIps.first}）',
        advice: anyTcpReachable
            ? '在家同网可用；出门切蜂窝网络后需改用公网域名或云中继，或配合内网 DNS 分流。'
            : '请确认手机与服务器在同一局域网且路由器未开启 AP 隔离。',
      );
    }

    if (allTcpTimedOutOrFailed && hasLocalPrivateIp && hostIsDomain) {
      final allTimeout = tcpChecks.every(
        (c) => (c.error ?? '').contains('超时') || (c.error ?? '').toLowerCase().contains('timed out'),
      );
      if (allTimeout) {
        return (
          assessment: VioletNatLoopbackAssessment.likelyHairpinBlocked,
          summary: '当前处于局域网 Wi‑Fi，访问公网域名 $idHost 全部超时',
          advice:
              '若该域名指向家中宽带公网 IP，常见原因是光猫/路由器未开启 NAT 回环（Hairpin NAT）。建议：1) 切手机 4G/5G 复测；2) 在家直接用首页「同网直连」；3) 在路由器开启 NAT Loopback 或做内网 DNS 劫持。',
        );
      }
    }

    return (
      assessment: VioletNatLoopbackAssessment.none,
      summary: anyTcpReachable
          ? '未检测到 NAT 回环阻塞，公网 / 中继链路可达'
          : '未发现私网冲突，目标公网端口当前无响应',
      advice: anyTcpReachable
          ? '这套中继配置在 Wi‑Fi 与出门蜂窝网络下均可稳定使用。'
          : '请优先检查云服务器安全组、系统防火墙（ufw/firewalld）以及 hbbs/hbbr 容器状态。',
    );
  }

  static bool isLoopbackIp(String ip) {
    final addr = InternetAddress.tryParse(ip);
    return addr?.isLoopback ?? false;
  }

  static bool isPrivateLanIp(String ip) {
    final addr = InternetAddress.tryParse(ip);
    if (addr == null) return false;
    final raw = addr.rawAddress;
    if (addr.type == InternetAddressType.IPv4 && raw.length == 4) {
      if (raw[0] == 10) return true;
      if (raw[0] == 172 && raw[1] >= 16 && raw[1] <= 31) return true;
      if (raw[0] == 192 && raw[1] == 168) return true;
      return false;
    }
    if (addr.type == InternetAddressType.IPv6 && raw.length == 16) {
      // fc00::/7 Unique Local or fe80::/10 Link-Local
      return (raw[0] & 0xfe) == 0xfc || (raw[0] == 0xfe && (raw[1] & 0xc0) == 0x80);
    }
    return false;
  }

  static bool isCarrierGradeNatIp(String ip) {
    final addr = InternetAddress.tryParse(ip);
    if (addr == null || addr.type != InternetAddressType.IPv4) return false;
    final raw = addr.rawAddress;
    return raw.length == 4 && raw[0] == 100 && raw[1] >= 64 && raw[1] <= 127;
  }

  static bool _hasSameSlash24(List<String> targetIps, List<String> localIps) {
    for (final t in targetIps) {
      final ta = InternetAddress.tryParse(t);
      if (ta == null || ta.type != InternetAddressType.IPv4) continue;
      for (final l in localIps) {
        final la = InternetAddress.tryParse(l);
        if (la == null || la.type != InternetAddressType.IPv4) continue;
        if (ta.rawAddress[0] == la.rawAddress[0] &&
            ta.rawAddress[1] == la.rawAddress[1] &&
            ta.rawAddress[2] == la.rawAddress[2]) {
          return true;
        }
      }
    }
    return false;
  }
}

class VioletRelayDeployTemplates {
  static String generateDockerCompose({
    required String publicHost,
    bool requireKeyEncryption = true,
    bool includeWebSocketPorts = false,
  }) {
    final cleanHost = VioletServerEndpoint.parse(publicHost).host;
    final hostPlaceholder =
        cleanHost.isEmpty ? 'your-domain-or-ip.example.com' : cleanHost;
    final keyFlag = requireKeyEncryption ? ' -k _' : '';
    final wsPorts = includeWebSocketPorts
        ? '\n      - "21118:21118"\n      - "21119:21119"'
        : '';

    return '''services:
  hbbs:
    container_name: violetdesk-hbbs
    image: rustdesk/rustdesk-server:latest
    command: hbbs -r $hostPlaceholder:21117$keyFlag
    volumes:
      - ./data:/root
    ports:
      - "21115:21115"
      - "21116:21116"
      - "21116:21116/udp"$wsPorts
    depends_on:
      - hbbr
    restart: unless-stopped

  hbbr:
    container_name: violetdesk-hbbr
    image: rustdesk/rustdesk-server:latest
    command: hbbr$keyFlag
    volumes:
      - ./data:/root
    ports:
      - "21117:21117"
    restart: unless-stopped
''';
  }

  static String generateQuickCommands({bool includeWebSocketPorts = false}) {
    final ufwExtra = includeWebSocketPorts
        ? ' && sudo ufw allow 21118:21119/tcp'
        : '';
    return '''# 1. 启动自建 ID / 中继节点
docker compose up -d

# 2. 查看客户端所需公钥 (Key)
cat ./data/id_ed25519.pub

# 3. 放行 Linux 防火墙端口 (Ubuntu / Debian UFW)
sudo ufw allow 21115:21117/tcp && sudo ufw allow 21116/udp$ufwExtra''';
  }
}
