import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const AbsensiApp());
}

class AbsensiApp extends StatelessWidget {
  const AbsensiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Absensi Mobile',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5F7FB),
          elevation: 0,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('Gagal memeriksa sesi login.')),
          );
        }

        final user = snapshot.data;

        if (user == null) {
          return const AuthPage();
        }

        return AttendancePage(user: user);
      },
    );
  }
}

// ==================== LOGIN & REGISTER ====================

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegister = false;
  bool _isBusy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isBusy = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final name = _nameController.text.trim();

    try {
      if (_isRegister) {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);

        final user = credential.user;

        if (user == null) {
          throw Exception('Registrasi gagal membuat akun.');
        }

        await user.updateDisplayName(name);

        await FirebaseFirestore.instance
            .collection('employees')
            .doc(user.uid)
            .set({
              'uid': user.uid,
              'name': name,
              'email': email,
              'role': 'employee',
              'createdAt': FieldValue.serverTimestamp(),
            });
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'email-already-in-use':
          message = 'Email sudah digunakan.';
          break;
        case 'invalid-email':
          message = 'Format email tidak valid.';
          break;
        case 'weak-password':
          message = 'Password minimal 6 karakter.';
          break;
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Email atau password salah.';
          break;
        default:
          message = e.message ?? 'Autentikasi gagal.';
      }

      _showMessage(message);
    } on FirebaseException catch (e) {
      _showMessage('Firebase: ${e.message ?? e.code}');
    } catch (e) {
      _showMessage('Terjadi kesalahan: $e');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      color: Color(0xFF2563EB),
                      size: 64,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'ABSENSI MOBILE',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isRegister
                          ? 'Daftarkan akun pegawai Anda'
                          : 'Silakan login untuk melakukan presensi',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 32),

                    if (_isRegister) ...[
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama lengkap',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Nama wajib diisi.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null ||
                            !value.contains('@') ||
                            !value.contains('.')) {
                          return 'Masukkan email yang valid.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return 'Password minimal 6 karakter.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    FilledButton(
                      onPressed: _isBusy ? null : _submit,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isBusy
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isRegister ? 'Daftar Akun' : 'Login'),
                    ),
                    const SizedBox(height: 12),

                    TextButton(
                      onPressed: _isBusy
                          ? null
                          : () {
                              setState(() {
                                _isRegister = !_isRegister;
                              });
                            },
                      child: Text(
                        _isRegister
                            ? 'Sudah punya akun? Login'
                            : 'Belum punya akun? Daftar',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==================== DASHBOARD ABSENSI ====================

enum _AttendanceResult {
  success,
  alreadyExists,
  notCheckedIn,
  alreadyCheckedOut,
}

class AttendancePage extends StatefulWidget {
  final User user;

  const AttendancePage({super.key, required this.user});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  bool _isBusy = false;

  late final String _dateKey = _makeDateKey(DateTime.now());

  CollectionReference<Map<String, dynamic>> get _attendanceCollection {
    return FirebaseFirestore.instance
        .collection('employees')
        .doc(widget.user.uid)
        .collection('attendance');
  }

  DocumentReference<Map<String, dynamic>> get _todayReference {
    return _attendanceCollection.doc(_dateKey);
  }

  String _makeDateKey(DateTime date) {
    final year = date.year.toString();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String _formatTimestamp(Timestamp timestamp) {
    final date = timestamp.toDate().toLocal();

    String twoDigits(int value) {
      return value.toString().padLeft(2, '0');
    }

    return '${twoDigits(date.day)}/${twoDigits(date.month)}/${date.year} '
        '${twoDigits(date.hour)}:${twoDigits(date.minute)}:${twoDigits(date.second)}';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Mengambil GPS untuk presensi masuk maupun pulang.
  Future<Position?> _getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      _showMessage('Aktifkan GPS terlebih dahulu.');
      await Geolocator.openLocationSettings();
      return null;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      _showMessage('Izin lokasi belum diberikan.');
      return null;
    }

    if (permission == LocationPermission.deniedForever) {
      _showMessage(
        'Izin lokasi ditolak permanen. Aktifkan melalui pengaturan aplikasi.',
      );
      await Geolocator.openAppSettings();
      return null;
    }

    _showMessage('Sedang mengambil lokasi GPS...');

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
  }

  Future<String> _getEmployeeName() async {
    final employeeSnapshot = await FirebaseFirestore.instance
        .collection('employees')
        .doc(widget.user.uid)
        .get();

    final employeeData = employeeSnapshot.data();

    return employeeData?['name'] as String? ??
        widget.user.displayName ??
        'Pegawai';
  }

  // ==================== ABSEN MASUK ====================

  Future<void> _takeAttendance() async {
    if (_isBusy) return;

    setState(() => _isBusy = true);

    try {
      final position = await _getCurrentPosition();

      if (position == null) return;

      final employeeName = await _getEmployeeName();

      final result = await FirebaseFirestore.instance
          .runTransaction<_AttendanceResult>((transaction) async {
            final existing = await transaction.get(_todayReference);

            if (existing.exists) {
              return _AttendanceResult.alreadyExists;
            }

            transaction.set(_todayReference, {
              'uid': widget.user.uid,
              'name': employeeName,
              'email': widget.user.email ?? '',
              'dateKey': _dateKey,
              'checkInAt': FieldValue.serverTimestamp(),
              'latitude': position.latitude,
              'longitude': position.longitude,
              'accuracyMeters': position.accuracy,
            });

            return _AttendanceResult.success;
          });

      switch (result) {
        case _AttendanceResult.success:
          _showMessage('Presensi masuk berhasil disimpan!');
          break;
        case _AttendanceResult.alreadyExists:
          _showMessage('Anda sudah presensi masuk hari ini.');
          break;
        default:
          _showMessage('Presensi masuk gagal.');
      }
    } on TimeoutException {
      _showMessage('GPS terlalu lama merespons. Coba lagi di tempat terbuka.');
    } on FirebaseException catch (e) {
      _showMessage('Gagal menyimpan data: ${e.message ?? e.code}');
    } catch (e) {
      _showMessage('Terjadi kesalahan: $e');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  // ==================== ABSEN PULANG ====================

  Future<void> _takeCheckOutAttendance() async {
    if (_isBusy) return;

    setState(() => _isBusy = true);

    try {
      final position = await _getCurrentPosition();

      if (position == null) return;

      final result = await FirebaseFirestore.instance
          .runTransaction<_AttendanceResult>((transaction) async {
            final existing = await transaction.get(_todayReference);

            // Pegawai harus absen masuk terlebih dahulu.
            if (!existing.exists) {
              return _AttendanceResult.notCheckedIn;
            }

            final data = existing.data();

            if (data == null || data['checkInAt'] == null) {
              return _AttendanceResult.notCheckedIn;
            }

            // Mencegah absen pulang lebih dari satu kali.
            if (data['checkOutAt'] != null) {
              return _AttendanceResult.alreadyCheckedOut;
            }

            // Update hanya menambahkan data presensi pulang.
            transaction.update(_todayReference, {
              'checkOutAt': FieldValue.serverTimestamp(),
              'checkOutLatitude': position.latitude,
              'checkOutLongitude': position.longitude,
              'checkOutAccuracyMeters': position.accuracy,
            });

            return _AttendanceResult.success;
          });

      switch (result) {
        case _AttendanceResult.success:
          _showMessage('Presensi pulang berhasil disimpan!');
          break;
        case _AttendanceResult.notCheckedIn:
          _showMessage('Anda harus presensi masuk terlebih dahulu.');
          break;
        case _AttendanceResult.alreadyCheckedOut:
          _showMessage('Anda sudah presensi pulang hari ini.');
          break;
        default:
          _showMessage('Presensi pulang gagal.');
      }
    } on TimeoutException {
      _showMessage('GPS terlalu lama merespons. Coba lagi di tempat terbuka.');
    } on FirebaseException catch (e) {
      _showMessage('Gagal menyimpan presensi pulang: ${e.message ?? e.code}');
    } catch (e) {
      _showMessage('Terjadi kesalahan: $e');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  // ==================== KARTU PRESENSI HARI INI ====================

  Widget _buildTodayCard() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _todayReference.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'ERROR FIRESTORE:\n${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final attended = snapshot.data?.exists ?? false;
        final data = snapshot.data?.data();

        final checkInTimestamp = data?['checkInAt'];
        final checkOutTimestamp = data?['checkOutAt'];

        final checkedOut = checkOutTimestamp is Timestamp;

        return Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.fact_check_outlined, color: Color(0xFF2563EB)),
                    SizedBox(width: 10),
                    Text(
                      'Presensi Hari Ini',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    Icon(
                      attended ? Icons.check_circle : Icons.schedule,
                      color: attended ? Colors.green : Colors.orange,
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        checkedOut
                            ? 'Presensi masuk dan pulang tercatat'
                            : attended
                            ? 'Presensi masuk sudah tercatat'
                            : 'Belum melakukan presensi masuk',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),

                if (attended && checkInTimestamp is Timestamp) ...[
                  const Divider(height: 28),
                  const Text(
                    'PRESENSI MASUK',
                    style: TextStyle(
                      color: Color(0xFF2563EB),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Waktu masuk: ${_formatTimestamp(checkInTimestamp)}'),
                  Text('Latitude: ${data?['latitude']}'),
                  Text('Longitude: ${data?['longitude']}'),
                  Text('Akurasi GPS: ${data?['accuracyMeters']} meter'),
                ],

                if (checkOutTimestamp is Timestamp) ...[
                  const Divider(height: 28),
                  const Text(
                    'PRESENSI PULANG',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Waktu pulang: ${_formatTimestamp(checkOutTimestamp)}'),
                  Text('Latitude: ${data?['checkOutLatitude']}'),
                  Text('Longitude: ${data?['checkOutLongitude']}'),
                  Text('Akurasi GPS: ${data?['checkOutAccuracyMeters']} meter'),
                ] else if (attended) ...[
                  const Divider(height: 28),
                  const Row(
                    children: [
                      Icon(Icons.pending_actions, color: Colors.orange),
                      SizedBox(width: 8),
                      Text('Belum melakukan presensi pulang'),
                    ],
                  ),
                ],

                const SizedBox(height: 24),

                // Tombol presensi masuk.
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: attended || _isBusy ? null : _takeAttendance,
                    icon: const Icon(Icons.login),
                    label: Text(
                      _isBusy && !attended
                          ? 'Mengambil lokasi...'
                          : attended
                          ? 'Presensi Masuk Tercatat'
                          : 'Presensi Masuk',
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Tombol presensi pulang.
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: !attended || checkedOut || _isBusy
                        ? null
                        : _takeCheckOutAttendance,
                    icon: const Icon(Icons.logout),
                    label: Text(
                      _isBusy && attended && !checkedOut
                          ? 'Mengambil lokasi...'
                          : checkedOut
                          ? 'Presensi Pulang Tercatat'
                          : 'Presensi Pulang',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green,
                      disabledBackgroundColor: Colors.grey.shade300,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================== RIWAYAT PRESENSI ====================

  Widget _buildHistory() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _attendanceCollection
          .orderBy('dateKey', descending: true)
          .limit(7)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('Gagal memuat riwayat presensi.');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final documents = snapshot.data?.docs ?? [];

        if (documents.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('Belum ada riwayat presensi.'),
          );
        }

        return Column(
          children: documents.map((document) {
            final data = document.data();

            final checkInTimestamp = data['checkInAt'];
            final checkOutTimestamp = data['checkOutAt'];

            final checkInTime = checkInTimestamp is Timestamp
                ? _formatTimestamp(checkInTimestamp)
                : '-';

            final checkOutTime = checkOutTimestamp is Timestamp
                ? _formatTimestamp(checkOutTimestamp)
                : 'Belum absen pulang';

            final checkInLocation =
                '${data['latitude'] ?? '-'}, ${data['longitude'] ?? '-'}';

            final checkOutLocation = checkOutTimestamp is Timestamp
                ? '${data['checkOutLatitude'] ?? '-'}, '
                      '${data['checkOutLongitude'] ?? '-'}'
                : '-';

            return Card(
              elevation: 0,
              child: ListTile(
                isThreeLine: true,
                leading: CircleAvatar(
                  backgroundColor: checkOutTimestamp is Timestamp
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFDBEAFE),
                  child: Icon(
                    checkOutTimestamp is Timestamp
                        ? Icons.verified
                        : Icons.access_time,
                    color: checkOutTimestamp is Timestamp
                        ? Colors.green
                        : Colors.blue,
                  ),
                ),
                title: Text(
                  data['dateKey']?.toString() ?? '-',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Masuk: $checkInTime\n'
                  'Lokasi masuk: $checkInLocation\n'
                  'Pulang: $checkOutTime\n'
                  'Lokasi pulang: $checkOutLocation',
                ),
                trailing: Icon(
                  checkOutTimestamp is Timestamp
                      ? Icons.check_circle
                      : Icons.pending,
                  color: checkOutTimestamp is Timestamp
                      ? Colors.green
                      : Colors.orange,
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ==================== TAMPILAN DASHBOARD ====================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Absensi Mobile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('employees')
            .doc(widget.user.uid)
            .snapshots(),
        builder: (context, profileSnapshot) {
          final profile = profileSnapshot.data?.data();

          final employeeName =
              profile?['name'] as String? ??
              widget.user.displayName ??
              'Pegawai';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SELAMAT DATANG',
                      style: TextStyle(color: Colors.white70, letterSpacing: 1),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      employeeName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      widget.user.email ?? '',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Jangan lupa melakukan presensi masuk dan pulang hari ini.',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),
              _buildTodayCard(),

              const SizedBox(height: 24),
              const Text(
                'Riwayat Presensi',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _buildHistory(),
            ],
          );
        },
      ),
    );
  }
}
