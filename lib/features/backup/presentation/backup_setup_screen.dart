import 'package:material_ui/material_ui.dart';

class BackupSetupScreen extends StatefulWidget {
  const BackupSetupScreen({
    super.key,
    required this.onConnect,
    this.onConnected,
  });

  final Future<bool> Function(
    String code,
    Future<bool> Function() confirmRestore,
  )
  onConnect;
  final VoidCallback? onConnected;

  @override
  State<BackupSetupScreen> createState() => _BackupSetupScreenState();
}

class _BackupSetupScreenState extends State<BackupSetupScreen> {
  final TextEditingController _codeController = TextEditingController();
  bool _isCodeVisible = false;
  bool _isConnecting = false;
  bool _restoreWasDeclined = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_isConnecting) return;
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _errorMessage = 'Vui lòng nhập mã kết nối.');
      return;
    }

    setState(() {
      _isConnecting = true;
      _restoreWasDeclined = false;
      _errorMessage = null;
    });

    try {
      final connected = await widget.onConnect(code, _confirmRestore);
      if (!mounted) return;
      if (connected) {
        widget.onConnected?.call();
      } else if (!_restoreWasDeclined) {
        setState(() {
          _errorMessage = 'Không thể kết nối. Kiểm tra mã rồi thử lại.';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  Future<bool> _confirmRestore() async {
    if (!mounted) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Thay thế dữ liệu trên thiết bị?'),
        content: const Text(
          'Dữ liệu hiện có trên thiết bị sẽ bị thay thế bằng dữ liệu trong bản sao lưu. Bạn có muốn tiếp tục không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Thay thế dữ liệu'),
          ),
        ],
      ),
    );
    _restoreWasDeclined = confirmed != true;
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Kết nối sao lưu')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                const Icon(Icons.cloud_sync_outlined, size: 48),
                const SizedBox(height: 16),
                Text(
                  'Kết nối bản sao lưu',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Nhập mã để kết nối hoặc khôi phục sổ công đã sao lưu.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _codeController,
                  enabled: !_isConnecting,
                  obscureText: !_isCodeVisible,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: _isConnecting ? null : (_) => _connect(),
                  decoration: InputDecoration(
                    labelText: 'Mã sao lưu',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: _isCodeVisible ? 'Ẩn mã' : 'Hiện mã',
                      onPressed: _isConnecting
                          ? null
                          : () => setState(
                              () => _isCodeVisible = !_isCodeVisible,
                            ),
                      icon: Icon(
                        _isCodeVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                ),
                if (_errorMessage case final message?) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _isConnecting ? null : _connect,
                  icon: _isConnecting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.link),
                  label: Text(_isConnecting ? 'Đang kết nối...' : 'Kết nối'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
