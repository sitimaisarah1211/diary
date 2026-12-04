// homepage_state.dart
part of 'homepage.dart';

class HomePageState extends State<HomePage> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  final TextEditingController _descCtrl = TextEditingController();
  String _selectedFeeling = "Happy";
  final List<String> _feelings = ["Happy", "Sad", "Angry", "Excited", "Amazed"];

  final Map<String, String> _feelingEmojis = {
    "Happy": "😊",
    "Sad": "😭",
    "Angry": "🤬",
    "Excited": "🤩",
    "Amazed": "😲",
  };

  final Map<String, String> _feelingGifs = {
    "Happy": "assets/images/happy.gif",
  };

  String _temperature = "--°C";
  String _weatherIcon = "☀️";
  bool _isLoadingWeather = true;
  String _location = "Unknown";

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _fetchWeather();
    _getLocation();
    _setupFCM();
    _reloadUser();
  }

  Future<void> _reloadUser() async {
    await FirebaseAuth.instance.currentUser?.reload();
    setState(() {});
  }

  // -------------------- FCM Setup --------------------
  void _setupFCM() async {
    final fcm = FirebaseMessaging.instance;
    NotificationSettings settings = await fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      print('Notifikasi tidak dibenarkan');
      return;
    }
    String? token = await fcm.getToken();
    print('FCM Token: $token');
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && token != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'fcmToken': token,
      }, SetOptions(merge: true));
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message.notification?.body ?? 'Notifikasi baharu'),
            backgroundColor: Colors.teal,
          ),
        );
      }
    });
  }

  // -------------------- Location & Weather --------------------
  Future<void> _getLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(
            () => _location = AppLocalizations.translate('location_disabled'));
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() =>
              _location = AppLocalizations.translate('permission_denied'));
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        setState(
            () => _location = AppLocalizations.translate('permission_forever'));
        return;
      }
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );
      setState(() {
        _location =
            "${position.latitude.toStringAsFixed(2)}, ${position.longitude.toStringAsFixed(2)}";
      });
    } catch (e) {
      setState(() => _location = AppLocalizations.translate('unable_location'));
    }
  }

  Future<void> _fetchWeather() async {
    try {
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best,
        );
      } catch (_) {}
      String url;
      if (position != null) {
        url =
            'https://api.open-meteo.com/v1/forecast?latitude=${position.latitude}&longitude=${position.longitude}&current_weather=true';
      } else {
        url =
            'https://api.open-meteo.com/v1/forecast?latitude=3.139&longitude=101.686&current_weather=true';
      }
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final current = data['current_weather'];
        setState(() {
          _temperature = '${current['temperature'].toStringAsFixed(0)}°C';
          _weatherIcon = _getWeatherIcon(current['weathercode']);
          _isLoadingWeather = false;
        });
      }
    } catch (e) {
      setState(() {
        _temperature = "--°C";
        _isLoadingWeather = false;
      });
    }
  }

  String _getWeatherIcon(int code) {
    if (code == 0) return '☀️';
    if (code <= 3) return '⛅';
    if (code <= 49) return '🌫️';
    if (code <= 69) return '🌧️';
    if (code <= 79) return '❄️';
    if (code <= 99) return '⛈️';
    return '🌤️';
  }

  // -------------------- Theme & Logout --------------------
  void _toggleTheme() => widget.onToggleTheme();

  void _handleLogout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => LoginPage(
          onToggleTheme: widget.onToggleTheme,
          onLanguageChange: widget.onLanguageChange,
        ),
      ),
    );
  }

  Widget _buildEntryDetailPage({
    required String feeling,
    required String description,
    required DateTime date,
    required String location,
    required String weather,
    required bool isDark,
    required Color textColor,
    required Color cardColor,
  }) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.translate('view_entry')),
        backgroundColor: const Color(0xFF009688),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? const Color.fromRGBO(0, 0, 0, 0.14)
                          : const Color.fromRGBO(128, 128, 128, 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _getFeelingWidget(feeling, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                feeling,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDate(date),
                                style: TextStyle(
                                    fontSize: 13, color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocalizations.translate('description'),
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textColor),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description.isEmpty
                          ? AppLocalizations.translate('no_entries')
                          : description,
                      style: TextStyle(
                          fontSize: 15, height: 1.5, color: textColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (location.isNotEmpty || weather.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (location.isNotEmpty)
                        Row(
                          children: [
                            Icon(Icons.location_on,
                                color: const Color(0xFF009688), size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                location,
                                style:
                                    TextStyle(color: textColor, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      if (location.isNotEmpty && weather.isNotEmpty)
                        const SizedBox(height: 8),
                      if (weather.isNotEmpty)
                        Row(
                          children: [
                            Icon(Icons.cloud_outlined,
                                color: const Color(0xFF009688), size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                weather,
                                style:
                                    TextStyle(color: textColor, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------- Helper: GIF/Emoji --------------------
  Widget _getFeelingWidget(String feeling, {double size = 60}) {
    if (feeling == "Happy" && _feelingGifs.containsKey(feeling)) {
      return Image.asset(
        _feelingGifs[feeling]!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (ctx, error, stack) {
          return Text(
            _feelingEmojis[feeling] ?? '😊',
            style: TextStyle(fontSize: size),
          );
        },
      );
    } else {
      return Text(
        _feelingEmojis[feeling] ?? '😊',
        style: TextStyle(fontSize: size),
      );
    }
  }

  // -------------------- CRUD Operations (Reusable) --------------------
  Future<void> _saveDiary(String feeling, String description) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (description.trim().isEmpty) {
      if (!mounted) return;
      _showErrorDialog(AppLocalizations.translate('please_enter_description'));
      return;
    }

    _showLoadingDialog();

    try {
      await FirebaseFirestore.instance.collection("diaries").add({
        "userId": user.uid,
        "feeling": feeling,
        "description": description.trim(),
        "createdAt": FieldValue.serverTimestamp(),
        "location": _location,
        "weather": "$_weatherIcon $_temperature",
      });

      if (_descCtrl.text.isNotEmpty) {
        _descCtrl.clear();
        setState(() => _selectedFeeling = "Happy");
      }

      if (!mounted) return;
      Navigator.pop(context);
      _showSuccessDialog(AppLocalizations.translate('diary_saved'));
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      _showErrorDialog('${AppLocalizations.translate('error')}: $e');
    }
  }

  void _showErrorDialog(String message) {
    final isDark = darkModeNotifier.value;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? Colors.grey[850] : Colors.white,
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red.shade400),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.translate('error'),
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(color: isDark ? Colors.grey[300] : Colors.grey[700]),
        ),
        actions: [
          ElevatedButton(
            style:
                ElevatedButton.styleFrom(backgroundColor: Colors.red.shade400),
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
                AppLocalizations.defaultLanguage == 'en' ? 'OK' : 'OK'),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog(String message) {
    final isDark = darkModeNotifier.value;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? Colors.grey[850] : Colors.white,
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade400),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.translate('diary_saved'),
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(color: isDark ? Colors.grey[300] : Colors.grey[700]),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade400),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showLoadingDialog() {
    final isDark = darkModeNotifier.value;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? Colors.grey[850] : Colors.white,
        content: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF009688)),
              ),
            ),
            const SizedBox(width: 16),
            Text(
              AppLocalizations.translate('diary_saved'),
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteDiary(String id, Map<String, dynamic> data) async {
    data['deletedAt'] = FieldValue.serverTimestamp();
    await FirebaseFirestore.instance
        .collection('deleted_diaries')
        .doc(id)
        .set(data);
    await FirebaseFirestore.instance.collection('diaries').doc(id).delete();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('entry_deleted')),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _confirmDelete(String id, Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (ctx) => ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (ctx, isDark, _) {
          return AlertDialog(
            backgroundColor: isDark ? Colors.grey[850] : Colors.white,
            title: Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Colors.orange.shade600),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppLocalizations.translate('delete_title'),
                    style: TextStyle(
                        color: isDark ? Colors.white : Colors.black,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: Text(
              AppLocalizations.translate('delete_confirm'),
              style: TextStyle(
                  color: isDark ? Colors.white70 : Colors.black87, height: 1.5),
            ),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  AppLocalizations.translate('cancel'),
                  style: TextStyle(
                      color: isDark ? Colors.white70 : Colors.black54,
                      fontWeight: FontWeight.w600),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                icon: const Icon(Icons.delete_forever, size: 18),
                onPressed: () {
                  Navigator.pop(ctx);
                  _deleteDiary(id, data);
                },
                label: Text(
                  AppLocalizations.translate('yes'),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _editDiary(String id, String oldFeeling, String oldDesc) {
    String newFeeling = oldFeeling;
    final TextEditingController descCtrl = TextEditingController(text: oldDesc);
    showDialog(
      context: context,
      builder: (ctx) => ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (ctx, isDark, _) {
          return AlertDialog(
            backgroundColor: isDark ? Colors.grey[850] : Colors.white,
            title: Text(
              AppLocalizations.translate('edit_diary'),
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
            ),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: isDark
                            ? Colors.grey.shade700
                            : Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButtonFormField<String>(
                      initialValue: newFeeling,
                      items: _feelings.map((f) {
                        return DropdownMenuItem(
                          value: f,
                          child: Row(
                            children: [
                              _getFeelingWidget(f, size: 32),
                              const SizedBox(width: 8),
                              Text(f,
                                  style: TextStyle(
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black)),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => newFeeling = val!,
                      dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: AppLocalizations.translate('feeling'),
                        hintStyle: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black54),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                  decoration: InputDecoration(
                    labelText: AppLocalizations.translate('description'),
                    labelStyle: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
                  ),
                  maxLines: null,
                  minLines: 3,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  AppLocalizations.translate('cancel'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF009688),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  if (descCtrl.text.trim().isEmpty) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(AppLocalizations.translate(
                            'please_enter_description')),
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }
                  await FirebaseFirestore.instance
                      .collection("diaries")
                      .doc(id)
                      .update({
                    "feeling": newFeeling,
                    "description": descCtrl.text.trim(),
                  });
                  if (!mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content:
                          Text(AppLocalizations.translate('entry_updated')),
                      backgroundColor: Colors.green,
                      duration: const Duration(seconds: 1),
                    ),
                  );
                },
                child: Text(
                  AppLocalizations.translate('update'),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // -------------------- Voice Input (Main Form) --------------------
  void _startVoiceSearch() async {
    bool available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _isListening = false);
        }
      },
    );
    if (available) {
      if (mounted) setState(() => _isListening = true);
      _speech.listen(
        onResult: (result) {
          if (mounted) setState(() => _descCtrl.text = result.recognizedWords);
        },
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
          cancelOnError: true,
        ),
      );
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.translate('speech_unavailable'))),
      );
    }
  }

  void _stopVoiceSearch() {
    _speech.stop();
    if (mounted) setState(() => _isListening = false);
  }

  // -------------------- Statistik Mood --------------------
  void _showMoodStats() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('diaries')
          .where('userId', isEqualTo: user.uid)
          .get();
      if (!mounted) return;
      final feelings = snapshot.docs
          .map((doc) => doc['feeling']?.toString() ?? 'Unknown')
          .toList();
      if (feelings.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppLocalizations.translate('no_stats_data')),
              backgroundColor: Colors.grey),
        );
        return;
      }
      final counts = <String, int>{};
      for (var f in feelings) {
        counts[f] = (counts[f] ?? 0) + 1;
      }
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => ValueListenableBuilder<bool>(
          valueListenable: darkModeNotifier,
          builder: (_, isDark, __) {
            return AlertDialog(
              backgroundColor: isDark ? Colors.grey[850] : Colors.white,
              title: Text(
                AppLocalizations.translate('mood_stats'),
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: counts.entries
                      .map((e) => ListTile(
                            leading: _getFeelingWidget(e.key, size: 30),
                            title: Text('${e.key}: ${e.value}',
                                style: TextStyle(
                                    color:
                                        isDark ? Colors.white : Colors.black)),
                          ))
                      .toList(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(_),
                  child: Text(
                    AppLocalizations.translate('ok'),
                    style:
                        TextStyle(color: isDark ? Colors.white : Colors.black),
                  ),
                ),
              ],
            );
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('${AppLocalizations.translate('error')}: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  // -------------------- Dialog untuk menambah diari via FAB (dengan voice) --------------------
  void _showAddDiaryDialog() {
    String selectedFeeling = "Happy";
    final TextEditingController descController = TextEditingController();
    bool isListeningDialog = false;
    final stt.SpeechToText speechDialog = stt.SpeechToText();

    showDialog(
      context: context,
      builder: (ctx) => ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (ctx, isDark, _) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              void startListening() async {
                bool available = await speechDialog.initialize(
                  onStatus: (status) {
                    if (status == 'done' || status == 'notListening') {
                      setDialogState(() => isListeningDialog = false);
                    }
                  },
                );
                if (!mounted || !context.mounted) return;
                if (available) {
                  setDialogState(() => isListeningDialog = true);
                  speechDialog.listen(
                    onResult: (result) {
                      setDialogState(
                          () => descController.text = result.recognizedWords);
                    },
                    listenOptions: stt.SpeechListenOptions(
                      listenMode: stt.ListenMode.dictation,
                      cancelOnError: true,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            AppLocalizations.translate('speech_unavailable'))),
                  );
                }
              }

              void stopListening() {
                speechDialog.stop();
                setDialogState(() => isListeningDialog = false);
              }

              void closeDialog() {
                if (isListeningDialog) stopListening();
                Navigator.pop(ctx);
              }

              return AlertDialog(
                backgroundColor: isDark ? Colors.grey[850] : Colors.white,
                title: Text(
                  AppLocalizations.translate('create_diary'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: isDark
                                ? Colors.grey.shade700
                                : Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedFeeling,
                          items: _feelings.map((f) {
                            return DropdownMenuItem(
                              value: f,
                              child: Row(
                                children: [
                                  _getFeelingWidget(f, size: 32),
                                  const SizedBox(width: 8),
                                  Text(f,
                                      style: TextStyle(
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black)),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setDialogState(() => selectedFeeling = val!),
                          dropdownColor:
                              isDark ? Colors.grey[900] : Colors.white,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: AppLocalizations.translate('how_feeling'),
                            hintStyle: TextStyle(
                                color:
                                    isDark ? Colors.white70 : Colors.black54),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: _getFeelingWidget(selectedFeeling, size: 60),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: isDark
                                ? Colors.grey.shade700
                                : Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: descController,
                              style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText:
                                    AppLocalizations.translate('whats_mind'),
                                hintStyle: TextStyle(
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black54),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 10),
                              ),
                              maxLines: null,
                              minLines: 3,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              isListeningDialog ? Icons.stop : Icons.mic,
                              color: isListeningDialog
                                  ? Colors.red
                                  : const Color(0xFF009688),
                            ),
                            onPressed: isListeningDialog
                                ? stopListening
                                : startListening,
                            tooltip: isListeningDialog ? "Stop" : "Voice input",
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: closeDialog,
                    child: Text(
                      AppLocalizations.translate('cancel'),
                      style: TextStyle(
                          color: isDark ? Colors.white : Colors.black),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final desc = descController.text.trim();
                      if (desc.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(AppLocalizations.translate(
                                'please_enter_description')),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      if (isListeningDialog) stopListening();
                      Navigator.pop(ctx);
                      _saveDiary(selectedFeeling, desc);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF009688),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(
                      AppLocalizations.translate('save_diary'),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  // -------------------- Build Drawer --------------------
  Widget _buildDrawer() {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, isDark, _) {
        final user = FirebaseAuth.instance.currentUser;
        final displayName = user?.displayName?.isNotEmpty == true
            ? user!.displayName!
            : user?.email?.split('@')[0] ?? 'User';

        return Drawer(
          backgroundColor: isDark ? Colors.grey[900] : Colors.white,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(color: Color(0xFF009688)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(color: Colors.white, fontSize: 20),
                    ),
                    Text(
                      AppLocalizations.translate('app_title'),
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: Icon(Icons.person,
                    color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('profile'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ProfilePage(
                        onToggleTheme: widget.onToggleTheme,
                        onLanguageChange: widget.onLanguageChange,
                      ),
                    ),
                  ).then((_) => _reloadUser());
                },
              ),
              ListTile(
                leading: Icon(Icons.settings,
                    color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('settings'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SettingsPage(
                        onToggleTheme: widget.onToggleTheme,
                        onLanguageChange: widget.onLanguageChange,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline,
                    color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('trash'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => TrashPage(
                        onToggleTheme: widget.onToggleTheme,
                        onLanguageChange: widget.onLanguageChange,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.bar_chart,
                    color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('mood_stats'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _showMoodStats();
                },
              ),
              ListTile(
                leading: Icon(Icons.search,
                    color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('search_diary'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    _isSearching = !_isSearching;
                    if (!_isSearching) {
                      _searchQuery = '';
                      _searchCtrl.clear();
                    }
                  });
                },
              ),
              ListTile(
                leading: Icon(Icons.logout,
                    color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('logout'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _handleLogout();
                },
              ),
              ListTile(
                leading: Icon(isDark ? Icons.light_mode : Icons.dark_mode,
                    color: isDark ? Colors.white : Colors.black),
                title: Text(
                  isDark
                      ? AppLocalizations.translate('light_mode')
                      : AppLocalizations.translate('dark_mode'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _toggleTheme();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // -------------------- Format Date --------------------
  String _formatDate(DateTime date) =>
      DateFormat('dd MMM yyyy, HH:mm').format(date);

  // -------------------- Build --------------------
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, isDark, _) {
        final user = FirebaseAuth.instance.currentUser;
        final displayName = user?.displayName?.isNotEmpty == true
            ? user!.displayName!
            : user?.email?.split('@')[0] ?? 'My';

        final backgroundColor = isDark ? Colors.black : Colors.white;
        final cardColor = isDark ? Colors.grey[850]! : Colors.white;
        final textColor = isDark ? Colors.white : Colors.black;
        final hintColor = isDark ? Colors.grey[400]! : Colors.grey[600]!;
        final dividerColor =
            isDark ? Colors.grey.shade800 : Colors.grey.shade200;

        return LayoutBuilder(
          builder: (context, constraints) {
            // Untuk landskap, kita boleh kurangkan padding atau saiz
            final isLandscape = constraints.maxWidth > constraints.maxHeight;
            final horizontalPadding = isLandscape ? 12.0 : 16.0;
            final verticalPadding = isLandscape ? 8.0 : 12.0;

            return Scaffold(
              drawer: _buildDrawer(),
              backgroundColor: backgroundColor,
              appBar: AppBar(
                title: _isSearching
                    ? TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: AppLocalizations.translate('search_hint'),
                          hintStyle: TextStyle(color: Colors.white70),
                          border: InputBorder.none,
                          prefixIcon: Icon(Icons.search, color: Colors.white),
                          suffixIcon: IconButton(
                            icon: Icon(Icons.close, color: Colors.white),
                            onPressed: () {
                              setState(() {
                                _isSearching = false;
                                _searchQuery = '';
                                _searchCtrl.clear();
                              });
                            },
                          ),
                        ),
                        style: const TextStyle(color: Colors.white),
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                      )
                    : Row(
                        children: [
                          Flexible(
                            child: Text(
                              '$displayName\'s Diary',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                backgroundColor: const Color(0xFF009688),
                foregroundColor: Colors.white,
                elevation: 0,
                actions: [
                  if (!_isLoadingWeather) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_weatherIcon,
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(width: 2),
                          Text(
                            _temperature,
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!_isSearching) ...[
                    IconButton(
                      icon: const Icon(Icons.bar_chart, size: 22),
                      onPressed: _showMoodStats,
                      color: Colors.white,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    IconButton(
                      icon: const Icon(Icons.search, size: 22),
                      onPressed: () => setState(() => _isSearching = true),
                      color: Colors.white,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    IconButton(
                      icon: const Icon(Icons.logout_rounded, size: 22),
                      tooltip: AppLocalizations.translate('logout'),
                      onPressed: _handleLogout,
                      color: Colors.white,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ],
              ),
              body: Column(
                children: [
                  // --- Create New Diary Section ---
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: verticalPadding,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[900] : Colors.white,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isDark
                              ? const Color.fromRGBO(0, 0, 0, 0.1)
                              : const Color.fromRGBO(128, 128, 128, 0.1),
                          spreadRadius: 2,
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppLocalizations.translate('create_diary'),
                          style: TextStyle(
                            fontSize: isLandscape ? 14 : 16,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            border: Border.all(color: dividerColor),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedFeeling,
                              items: _feelings.map((f) {
                                return DropdownMenuItem(
                                  value: f,
                                  child: Row(
                                    children: [
                                      _getFeelingWidget(f, size: 24),
                                      const SizedBox(width: 6),
                                      Text(f,
                                          style: TextStyle(
                                              color: textColor,
                                              fontSize: isLandscape ? 12 : 14)),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) =>
                                  setState(() => _selectedFeeling = val!),
                              dropdownColor:
                                  isDark ? Colors.grey[900] : Colors.white,
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText:
                                    AppLocalizations.translate('how_feeling'),
                                hintStyle: TextStyle(
                                    color: hintColor,
                                    fontSize: isLandscape ? 12 : 14),
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 6),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Center(
                          child: _getFeelingWidget(_selectedFeeling,
                              size: isLandscape ? 40 : 60),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: dividerColor),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _descCtrl,
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    hintText: AppLocalizations.translate(
                                        'whats_mind'),
                                    hintStyle: TextStyle(
                                        color: hintColor,
                                        fontSize: isLandscape ? 12 : 14),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                  ),
                                  maxLines: null,
                                  minLines: isLandscape ? 1 : 2,
                                  style: TextStyle(
                                      fontSize: isLandscape ? 12 : 14,
                                      color: textColor),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  _isListening ? Icons.stop : Icons.mic,
                                  color: _isListening
                                      ? Colors.red
                                      : const Color(0xFF009688),
                                  size: isLandscape ? 20 : 24,
                                ),
                                onPressed: _isListening
                                    ? _stopVoiceSearch
                                    : _startVoiceSearch,
                                tooltip: _isListening ? "Stop" : "Voice input",
                                padding: const EdgeInsets.all(6),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () =>
                                _saveDiary(_selectedFeeling, _descCtrl.text),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF009688),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              padding: EdgeInsets.symmetric(
                                  vertical: isLandscape ? 10 : 14),
                              elevation: 2,
                            ),
                            child: Text(
                              AppLocalizations.translate('save_diary'),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isLandscape ? 13 : 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  // --- Diary Entries List ---
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection("diaries")
                          .where("userId", isEqualTo: user?.uid)
                          .orderBy("createdAt", descending: true)
                          .snapshots(),
                      builder: (ctx, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(
                                color: Color(0xFF009688)),
                          );
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.error_outline,
                                    size: 60, color: Colors.red.shade300),
                                const SizedBox(height: 16),
                                Text(
                                  AppLocalizations.translate('error_loading'),
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          );
                        }
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.book, size: 60, color: Colors.grey),
                                const SizedBox(height: 16),
                                Text(
                                  AppLocalizations.translate('no_entries'),
                                  style: TextStyle(
                                      fontSize: 16, color: Colors.grey),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  AppLocalizations.translate('start_writing'),
                                  style: TextStyle(
                                      fontSize: 14, color: Colors.grey),
                                ),
                              ],
                            ),
                          );
                        }

                        final docs = snapshot.data!.docs;
                        final filteredDocs = _searchQuery.isEmpty
                            ? docs
                            : docs.where((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                final desc =
                                    data['description']?.toString() ?? '';
                                final feeling =
                                    data['feeling']?.toString() ?? '';
                                return desc
                                        .toLowerCase()
                                        .contains(_searchQuery.toLowerCase()) ||
                                    feeling
                                        .toLowerCase()
                                        .contains(_searchQuery.toLowerCase());
                              }).toList();

                        if (filteredDocs.isEmpty) {
                          return Center(
                            child: Text(
                              AppLocalizations.translate('no_match'),
                              style:
                                  TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          );
                        }

                        return RefreshIndicator(
                          onRefresh: () async {
                            await Future.delayed(
                                const Duration(milliseconds: 300));
                            setState(() {});
                          },
                          color: const Color(0xFF009688),
                          backgroundColor:
                              isDark ? Colors.grey[900] : Colors.white,
                          strokeWidth: 2.5,
                          child: ListView.builder(
                            padding: EdgeInsets.all(isLandscape ? 6 : 10),
                            itemCount: filteredDocs.length,
                            itemBuilder: (ctx, i) {
                              final diary = filteredDocs[i];
                              final data = diary.data() as Map<String, dynamic>;
                              final feeling =
                                  data['feeling']?.toString() ?? "Happy";
                              final description =
                                  data['description']?.toString() ?? "";
                              final timestamp = data['createdAt'] as Timestamp?;
                              final date = timestamp != null
                                  ? timestamp.toDate()
                                  : DateTime.now();
                              final location =
                                  data['location']?.toString() ?? "";
                              final weather = data['weather']?.toString() ?? "";

                              return GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          _buildEntryDetailPage(
                                        feeling: feeling,
                                        description: description,
                                        date: date,
                                        location: location,
                                        weather: weather,
                                        isDark: isDark,
                                        textColor: textColor,
                                        cardColor: cardColor,
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding:
                                      EdgeInsets.all(isLandscape ? 10 : 14),
                                  decoration: BoxDecoration(
                                    color: cardColor,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: isDark
                                            ? const Color.fromRGBO(
                                                0, 0, 0, 0.08)
                                            : const Color.fromRGBO(
                                                128, 128, 128, 0.08),
                                        spreadRadius: 1,
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          _getFeelingWidget(feeling,
                                              size: isLandscape ? 20 : 28),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  feeling,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize:
                                                        isLandscape ? 12 : 15,
                                                    color: textColor,
                                                  ),
                                                ),
                                                Text(
                                                  _formatDate(date),
                                                  style: TextStyle(
                                                      fontSize:
                                                          isLandscape ? 8 : 10,
                                                      color:
                                                          Colors.grey.shade500),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            icon: Icon(Icons.edit,
                                                color: Colors.blue.shade600,
                                                size: isLandscape ? 16 : 20),
                                            onPressed: () => _editDiary(
                                                diary.id, feeling, description),
                                            tooltip: AppLocalizations.translate(
                                                'edit_diary'),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                          ),
                                          IconButton(
                                            icon: Icon(Icons.delete,
                                                color: Colors.red.shade600,
                                                size: isLandscape ? 16 : 20),
                                            onPressed: () =>
                                                _confirmDelete(diary.id, data),
                                            tooltip: AppLocalizations.translate(
                                                'delete_title'),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        description,
                                        style: TextStyle(
                                          fontSize: isLandscape ? 11 : 13,
                                          height: 1.3,
                                          color: textColor,
                                        ),
                                      ),
                                      if (weather.isNotEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0x1A009688),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  weather,
                                                  style: TextStyle(
                                                      fontSize:
                                                          isLandscape ? 8 : 10,
                                                      color: textColor),
                                                ),
                                                if (location.isNotEmpty &&
                                                    !location
                                                        .contains('Unable') &&
                                                    !location
                                                        .contains('disabled') &&
                                                    !location.contains(
                                                        'denied')) ...[
                                                  const SizedBox(width: 4),
                                                  Icon(Icons.location_on,
                                                      size:
                                                          isLandscape ? 8 : 10,
                                                      color:
                                                          Colors.grey.shade600),
                                                  Text(
                                                    location,
                                                    style: TextStyle(
                                                        fontSize:
                                                            isLandscape ? 7 : 9,
                                                        color: Colors
                                                            .grey.shade600),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              floatingActionButton: FloatingActionButton(
                onPressed: _showAddDiaryDialog,
                backgroundColor: const Color(0xFF009688),
                tooltip: AppLocalizations.translate('create_diary'),
                child: const Icon(Icons.add, color: Colors.white),
              ),
              bottomNavigationBar: BottomNavigationBar(
                backgroundColor: isDark ? Colors.grey[900] : Colors.white,
                selectedItemColor: const Color(0xFF009688),
                unselectedItemColor:
                    isDark ? Colors.grey[600] : Colors.grey.shade400,
                items: [
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.home),
                    label: AppLocalizations.translate('diary'),
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.delete_outline),
                    label: AppLocalizations.translate('trash'),
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.person),
                    label: AppLocalizations.translate('profile'),
                  ),
                ],
                onTap: (index) {
                  if (index == 1) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => TrashPage(
                          onToggleTheme: widget.onToggleTheme,
                          onLanguageChange: widget.onLanguageChange,
                        ),
                      ),
                    );
                  } else if (index == 2) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ProfilePage(
                          onToggleTheme: widget.onToggleTheme,
                          onLanguageChange: widget.onLanguageChange,
                        ),
                      ),
                    ).then((_) => _reloadUser());
                  }
                },
              ),
            );
          },
        );
      },
    );
  }
}
