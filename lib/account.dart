import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'waiting.dart';

const _accountAccent = Color(0xfff05a47);

class AccountSummary extends StatefulWidget {
  const AccountSummary({super.key});

  @override
  State<AccountSummary> createState() => _AccountSummaryState();
}

class _AccountSummaryState extends State<AccountSummary> {
  String? _name;
  StreamSubscription<AuthState>? _subscription;

  @override
  void initState() {
    super.initState();
    _loadName();
    if (waitingReady) {
      _subscription = waitingApi.client.auth.onAuthStateChange.listen((_) {
        _loadName();
      });
    }
  }

  Future<void> _loadName() async {
    if (!waitingReady) return;
    final user = waitingApi.client.auth.currentUser;
    if (user == null || user.isAnonymous) {
      if (mounted) setState(() => _name = null);
      return;
    }
    try {
      final row = await waitingApi.client
          .from('profiles')
          .select('display_name')
          .eq('id', user.id)
          .maybeSingle();
      if (mounted) setState(() => _name = row?['display_name'] as String?);
    } catch (_) {
      if (mounted) setState(() => _name = null);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = waitingReady ? waitingApi.client.auth.currentUser : null;
    final signedIn = user != null && !user.isAnonymous;
    final title = signedIn
        ? ((_name?.trim().isNotEmpty ?? false) ? _name! : '회원')
        : '게스트';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: const Color(0xfff7f5f4),
          borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        const CircleAvatar(
            backgroundColor: Color(0xffffe7e1),
            child: Icon(Icons.person_outline, color: _accountAccent)),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$title님, 반가워요',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(signedIn ? (user.email ?? '계정 연결됨') : '로그인하면 예약과 정보를 기기 간에 보관해요',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.black54, fontSize: 12))
        ])),
        const SizedBox(width: 8),
        OutlinedButton(
            onPressed: () async {
              await Navigator.push<void>(context,
                  MaterialPageRoute(builder: (_) => const AccountPage()));
              _loadName();
            },
            child: Text(signedIn ? '계정' : '로그인'))
      ]),
    );
  }
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  StreamSubscription<AuthState>? _subscription;
  bool _signUp = false;
  bool _busy = false;
  bool _obscurePassword = true;
  String? _message;
  String? _error;

  User? get _user => waitingReady ? waitingApi.client.auth.currentUser : null;
  bool get _signedIn => _user != null && !_user!.isAnonymous;

  @override
  void initState() {
    super.initState();
    if (waitingReady) {
      _subscription = waitingApi.client.auth.onAuthStateChange.listen((state) {
        if (state.event == AuthChangeEvent.signedIn ||
            state.event == AuthChangeEvent.userUpdated) {
          _loadProfile();
          if (mounted) setState(() => _error = null);
        }
      });
    }
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _user;
    if (user == null || user.isAnonymous) return;
    _email.text = user.email ?? _email.text;
    try {
      final row = await waitingApi.client
          .from('profiles')
          .select('display_name,phone')
          .eq('id', user.id)
          .maybeSingle();
      if (row != null && mounted) {
        _name.text = row['display_name'] as String? ?? '';
        _phone.text = row['phone'] as String? ?? '';
        setState(() {});
      }
    } catch (_) {
      // The form remains usable if the profile table has not reached the API cache yet.
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!waitingReady) {
      setState(() => _error = '인증 서버에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요.');
      return;
    }
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = '이메일 주소를 확인해 주세요.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = '비밀번호는 8자 이상으로 입력해 주세요.');
      return;
    }
    if (_signUp && _password.text != _confirmPassword.text) {
      setState(() => _error = '비밀번호가 서로 다릅니다.');
      return;
    }
    if (_signUp && _name.text.trim().isEmpty) {
      setState(() => _error = '이름을 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      if (_signUp) {
        final response = await waitingApi.client.auth.signUp(
            email: email,
            password: password,
            data: {
              'display_name': _name.text.trim(),
              'phone': _phone.text.trim()
            });
        if (response.session == null) {
          _message = '가입 확인 메일을 보냈어요. 메일에서 인증을 완료한 뒤 로그인해 주세요.';
        } else {
          await _saveProfile();
          _message = '가입하고 로그인했어요.';
        }
      } else {
        await waitingApi.client.auth
            .signInWithPassword(email: email, password: password);
        await _loadProfile();
        _message = '로그인했어요.';
      }
      _password.clear();
      _confirmPassword.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = _authError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveProfile() async {
    final user = _user;
    if (user == null || user.isAnonymous) return;
    await waitingApi.client.from('profiles').upsert({
      'id': user.id,
      'display_name': _name.text.trim(),
      'phone': _phone.text.trim()
    });
  }

  Future<void> _saveProfileAction() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = '이름을 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await _saveProfile();
      if (mounted) setState(() => _message = '회원 정보를 저장했어요.');
    } catch (e) {
      if (mounted) setState(() => _error = _authError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _social(OAuthProvider provider) async {
    if (!waitingReady) {
      setState(() => _error = '인증 서버에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await waitingApi.client.auth.signInWithOAuth(
        provider,
        redirectTo: kIsWeb
            ? '${Uri.base.origin}${Uri.base.path}'
            : 'io.supabase.flutter://login-callback/',
      );
    } catch (e) {
      if (mounted) setState(() => _error = _authError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    if (!waitingReady) {
      setState(() => _error = '인증 서버에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요.');
      return;
    }
    if (!_email.text.contains('@')) {
      setState(() => _error = '먼저 가입한 이메일 주소를 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await waitingApi.client.auth.resetPasswordForEmail(_email.text.trim());
      if (mounted) setState(() => _message = '비밀번호 재설정 메일을 확인해 주세요.');
    } catch (e) {
      if (mounted) setState(() => _error = _authError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await waitingApi.client.auth.signOut();
      _name.clear();
      _phone.clear();
      _password.clear();
      if (mounted) setState(() => _message = '로그아웃했어요.');
    } catch (e) {
      if (mounted) setState(() => _error = _authError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _authError(Object e) {
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('provider is not enabled') ||
          m.contains('unsupported provider')) {
        return 'Supabase에서 이 소셜 로그인 공급자를 먼저 활성화해야 합니다.';
      }
      if (m.contains('email not confirmed'))
        return '가입 확인 메일에서 이메일 인증을 완료해 주세요.';
      return e.message;
    }
    if (e is PostgrestException) return e.message;
    return '요청을 처리하지 못했어요. 잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _signedIn;
    return Scaffold(
      appBar: AppBar(title: const Text('계정과 회원 정보')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            if (signedIn) ...[
              Text(_user!.email ?? '로그인됨',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('내 계정에 예약 내역과 연락처를 안전하게 보관합니다.'),
              const SizedBox(height: 24),
              TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                      labelText: '이름', prefixIcon: Icon(Icons.person_outline))),
              const SizedBox(height: 12),
              TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: '휴대폰 번호 (선택)',
                      prefixIcon: Icon(Icons.phone_outlined),
                      hintText: '010-0000-0000')),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _busy ? null : _saveProfileAction,
                  child: const Text('회원 정보 저장')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                  onPressed: _busy ? null : _signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('로그아웃')),
            ] else ...[
              Text(_signUp ? '새 계정 만들기' : '로그인',
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('예약 요청과 회원 정보를 기기 간에 안전하게 동기화해요.'),
              const SizedBox(height: 20),
              SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('로그인')),
                    ButtonSegment(value: true, label: Text('회원가입'))
                  ],
                  selected: {
                    _signUp
                  },
                  onSelectionChanged: _busy
                      ? null
                      : (v) => setState(() {
                            _signUp = v.first;
                            _error = null;
                            _message = null;
                          })),
              const SizedBox(height: 18),
              if (_signUp) ...[
                TextField(
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '이름')),
                const SizedBox(height: 12),
                TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                        labelText: '휴대폰 번호 (선택)', hintText: '010-0000-0000')),
                const SizedBox(height: 12),
              ],
              TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: '이메일')),
              const SizedBox(height: 12),
              TextField(
                  controller: _password,
                  obscureText: _obscurePassword,
                  textInputAction:
                      _signUp ? TextInputAction.next : TextInputAction.done,
                  onSubmitted: (_) => _signUp ? null : _submit(),
                  decoration: InputDecoration(
                      labelText: '비밀번호',
                      helperText: _signUp ? '8자 이상을 권장합니다.' : null,
                      suffixIcon: IconButton(
                          icon: Icon(_obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined),
                          onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword)))),
              if (_signUp) ...[
                const SizedBox(height: 12),
                TextField(
                    controller: _confirmPassword,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(labelText: '비밀번호 확인')),
              ],
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_signUp ? '이메일로 가입하기' : '이메일로 로그인')),
              if (!_signUp)
                Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        child: const Text('비밀번호를 잊으셨나요?'))),
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Expanded(child: Divider()),
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text('또는')),
                    Expanded(child: Divider())
                  ])),
              OutlinedButton.icon(
                  onPressed: _busy ? null : () => _social(OAuthProvider.google),
                  icon: const Icon(Icons.g_mobiledata, size: 28),
                  label: const Text('Google로 계속하기')),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                  onPressed: _busy ? null : () => _social(OAuthProvider.kakao),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('카카오로 계속하기')),
              if (_signUp)
                const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Text(
                        '이름과 휴대폰 번호는 예약 확인에만 사용합니다. 계정 정보는 본인만 조회·수정할 수 있습니다.',
                        style: TextStyle(color: Colors.black54, fontSize: 12))),
            ],
            if (_message != null) ...[
              const SizedBox(height: 14),
              Text(_message!, style: const TextStyle(color: Colors.green))
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(color: Colors.red))
            ],
            if (_busy)
              const Padding(
                  padding: EdgeInsets.only(top: 18),
                  child: LinearProgressIndicator()),
          ]),
        ),
      ),
    );
  }
}
