import 'package:anx_reader/ui/app_shell.dart';
import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/dao/database.dart';
import 'package:anx_reader/enums/sync_direction.dart';
import 'package:anx_reader/enums/sync_trigger.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/providers/sync.dart';
import 'package:anx_reader/service/initialization_check.dart';
import 'package:anx_reader/service/receive_file/receive_share.dart';
import 'package:anx_reader/utils/load_default_font.dart';
import 'package:anx_reader/utils/platform_utils.dart';
import 'package:anx_reader/widgets/common/reader_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => initAnx());
  }

  void _showDbUpdatedDialog() {
    showReaderDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ReaderDialog(
        title: Text(L10n.of(context).commonAttention),
        content: Text(L10n.of(context).dbUpdatedTip),
        actions: [
          ReaderDialogAction(
            primary: true,
            onPressed: () {
              Navigator.pop(context);
            },
            label: L10n.of(context).commonOk,
          ),
        ],
      ),
    );
  }

  Future<void> initAnx() async {
    InitializationCheck.check();
    if (Prefs().webdavStatus) {
      await Sync().init();
      await Sync().syncData(SyncDirection.both, ref, trigger: SyncTrigger.auto);
    }
    loadDefaultFont();

    if (AnxPlatform.isAndroid || AnxPlatform.isIOS) {
      receiveShareIntent(ref);
    }

    if (DBHelper.updatedDB) {
      _showDbUpdatedDialog();
    }
  }

  @override
  Widget build(BuildContext context) {
    return const EsjShell();
  }
}
