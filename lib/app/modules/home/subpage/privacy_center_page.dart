import 'package:chaldea/app/app.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/utils/utils.dart';
import 'package:chaldea/widgets/modern/modern.dart';
import 'package:chaldea/widgets/widgets.dart';

import '../../auth/delete_account_page.dart';
import '../../common/web_page.dart';
import 'privacy_permissions_page.dart';

class PrivacyCenterPage extends StatelessWidget {
  const PrivacyCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(S.current.privacy_center)),
      body: ListView(
        children: [
          TileGroup(
            header: S.current.privacy_policy,
            children: [
              ListTile(
                title: Text(S.current.privacy_policy),
                trailing: Icon(DirectionalIcons.keyboard_arrow_forward(context)),
                onTap: () => openInAppWebView(context, ChaldeaUrl.doc('/privacy'), title: S.current.privacy_policy),
              ),
            ],
          ),
          TileGroup(
            header: S.current.privacy_permissions,
            children: [
              ActionRow(
                title: S.current.privacy_permissions,
                onTap: () => router.push(child: const PrivacyPermissionsPage()),
              ),
            ],
          ),
          TileGroup(
            header: S.current.privacy_your_rights,
            children: [
              ListTile(
                enabled: db.settings.secrets.isLoggedIn,
                title: Text(
                  S.current.auth_delete_account,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                subtitle: db.settings.secrets.isLoggedIn ? null : Text(S.current.delete_account_login_required),
                trailing: Icon(DirectionalIcons.keyboard_arrow_forward(context)),
                onTap: () => router.push(child: const DeleteAccountPage()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
