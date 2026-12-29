import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  static const String _privacyPolicyUrl =
      'https://houseoftalent.in/privacy-policy/';

  late final WebViewController _controller;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  bool _isAllowedPolicyUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    final isSameHost = host == 'houseoftalent.in' ||
        host == 'www.houseoftalent.in';
    final path = uri.path.toLowerCase();
    return isSameHost &&
        (path == '/privacy-policy' || path == '/privacy-policy/');
  }

  void _initializeWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            if (!mounted) return;
            setState(() {
              _isLoading = true;
              _hasError = false;
              _errorMessage = null;
            });
          },
          onPageFinished: (String url) {
            if (!mounted) return;
            setState(() {
              _isLoading = false;
            });
          },
          onHttpError: (HttpResponseError error) {
            final status = error.response?.statusCode ?? 0;
            final requestUrl = error.request?.uri.toString() ?? '';
            if (status >= 400 &&
                (requestUrl.isEmpty || _isAllowedPolicyUrl(requestUrl))) {
              if (!mounted) return;
              setState(() {
                _isLoading = false;
                _hasError = true;
                _errorMessage =
                    'The privacy policy page returned an error (HTTP $status). '
                    'Please try again later or open it in your browser.';
              });
            }
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame == false) return;
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _hasError = true;
              _errorMessage =
                  'Could not load the privacy policy page. Please check your connection and try again.';
            });
          },
          onNavigationRequest: (NavigationRequest request) {
            if (_isAllowedPolicyUrl(request.url)) {
              return NavigationDecision.navigate;
            }
            final uri = Uri.tryParse(request.url);
            if (uri != null &&
                (uri.scheme == 'http' || uri.scheme == 'https')) {
              launchUrl(uri, mode: LaunchMode.externalApplication);
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(_privacyPolicyUrl));
  }

  void _retry() {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = null;
    });
    _controller.loadRequest(Uri.parse(_privacyPolicyUrl));
  }

  Future<void> _openInBrowser() async {
    final uri = Uri.parse(_privacyPolicyUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight:
            kToolbarHeight + MediaQuery.of(context).padding.top * 0.3,
        elevation: 0,
        backgroundColor: Colors.transparent,
        leadingWidth: AppBarCircularBackLeading.leadingWidth(screenWidth),
        centerTitle: true,
        title: Text(
          'Privacy Policy',
          style: TextStyle(
            color: Colors.white,
            fontSize: isTablet ? screenWidth * 0.04 : screenWidth * 0.06,
            fontWeight: FontWeight.bold,
          ),
          textScaler: const TextScaler.linear(1.0),
        ),
        leading: AppBarCircularBackLeading(
          onTap: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            tooltip: 'Open in browser',
            onPressed: _openInBrowser,
            icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
          ),
        ],
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          SafeArea(
            child: _hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.privacy_tip_outlined,
                            color: Colors.white70,
                            size: 52,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Unable to load Privacy Policy',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            textScaler: TextScaler.linear(1.0),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _errorMessage ??
                                'The page is temporarily unavailable.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.grey[300],
                              fontSize: 14,
                              height: 1.4,
                            ),
                            textScaler: const TextScaler.linear(1.0),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: GradientButton(
                              onPressed: _retry,
                              child: const Text(
                                'Retry',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: _openInBrowser,
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              color: Colors.white70,
                              size: 18,
                            ),
                            label: const Text(
                              'Open in Browser',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Container(
                    margin: const EdgeInsets.only(top: 10),
                    child: WebViewWidget(controller: _controller),
                  ),
          ),
          if (_isLoading && !_hasError)
            Container(
              decoration: const BoxDecoration(
                gradient: AppColors.screenScaffoldGradient,
              ),
              child: const Center(child: GradientCircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
