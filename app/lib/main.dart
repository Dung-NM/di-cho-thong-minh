import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/api_client.dart';
import 'data/local_store.dart';
import 'data/session.dart';
import 'data/token_store.dart';

void main() => runApp(DiChoApp(session: Session(ApiClient(), SecureTokenStore(), FileLocalStore())));
