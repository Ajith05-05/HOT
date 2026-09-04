import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/app_bar_circular_back_leading.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  void _initializeWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(onPageStarted: (String url) {
          setState(() {
            _isLoading = true;
          });
        }, onPageFinished: (String url) {
          setState(() {
            _isLoading = false;
          });
        }, onNavigationRequest: (NavigationRequest request) {
          if (request.url == 'https://houseoftalent.in/privacy-policy/') {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;
        }),
      )
      ..loadRequest(Uri.parse('https://houseoftalent.in/privacy-policy/'));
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
          textScaleFactor: 1.0,
        ),
        leading: AppBarCircularBackLeading(
          onTap: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.screenScaffoldGradient,
            ),
          ),
          SafeArea(
            child: Container(
              margin: const EdgeInsets.only(top: 10),
              child: WebViewWidget(controller: _controller),
            ),
          ),
          if (_isLoading)
            Container(
              decoration: const BoxDecoration(
                gradient: AppColors.screenScaffoldGradient,
              ),
              child: Center(child: GradientCircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
