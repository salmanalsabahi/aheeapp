package com.example.aheeapp

import io.flutter.embedding.android.FlutterFragmentActivity

// local_auth requires a FragmentActivity: with a plain FlutterActivity the
// plugin fails with NOT_FRAGMENT_ACTIVITY and biometrics silently never work.
class MainActivity : FlutterFragmentActivity()
