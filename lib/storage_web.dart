import 'package:sembast_web/sembast_web.dart';

Future<Database> openLog() => databaseFactoryWeb.openDatabase('field_log');
