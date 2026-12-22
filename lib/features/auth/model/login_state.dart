class LoginState {
  String email = '';
  String password = '';
  bool obscure = true;
  bool submitting = false;
  String? error;
}

/// Host used for every later tenant request.
/// A full name such as `salna-nex.techowa.com` is kept.
/// A bare workspace such as `nexcrest` is joined to [rootDomain].
String tenantHost(String raw, {String rootDomain = 'nexeraerp.com'}) {
  var value = raw.trim().toLowerCase();
  value = value.replaceFirst(RegExp(r'^https?://'), '');
  final slash = value.indexOf('/');
  if (slash >= 0) value = value.substring(0, slash);
  if (value.endsWith('.')) value = value.substring(0, value.length - 1);
  final suffix = '.$rootDomain';
  if (value.endsWith(suffix) || value.contains('.')) return value;
  if (value.isEmpty) return '';
  return '$value.$rootDomain';
}

String workspaceLabel(String? domain, {String rootDomain = 'nexeraerp.com'}) {
  return tenantHost(domain ?? '', rootDomain: rootDomain);
}

/// Result of `GET /api/v1/health/live` on the company host.
class DomainLiveStatus {
  const DomainLiveStatus({required this.host, required this.live});

  final String host;
  final bool live;

  /// A live health response means this company server can be opened.
  bool get companyExists => live;

  factory DomainLiveStatus.fromJson(dynamic raw, {required String host}) {
    var node = raw;
    if (node is Map && node['data'] is Map && node['status'] == null) {
      node = node['data'];
    }
    final map = node is Map ? Map<String, dynamic>.from(node) : <String, dynamic>{};
    final status = '${map['status'] ?? ''}'.toLowerCase();
    return DomainLiveStatus(host: host, live: status == 'ok' || status == 'up');
  }
}

class SubdomainAvailability {
  const SubdomainAvailability({required this.value, required this.available, this.reason});

  final String value;
  final bool available;
  final String? reason;

  /// `available == false` means the name is already taken by a company, so it can be used.
  /// `available == true` means nobody has registered it, so there is no workspace to open.
  bool get companyExists => available == false;

  factory SubdomainAvailability.fromJson(dynamic raw) {
    var node = raw;
    if (node is Map && node['data'] is Map && node['subdomain'] == null) {
      node = node['data'];
    }
    if (node is Map && node['subdomain'] != null) node = node['subdomain'];
    final map = node is Map ? Map<String, dynamic>.from(node) : <String, dynamic>{};
    return SubdomainAvailability(
      value: '${map['value'] ?? ''}',
      available: map['available'] == true,
      reason: map['reason']?.toString(),
    );
  }
}
