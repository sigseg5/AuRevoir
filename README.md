# AuRevoir

View and remove notification messages from Apple's "Notification Database"

Background:
<br>
"[When Disappearing Messages Don't Disappear: The 'Dark' Side of (macOS) Notifications](https://objective-see.com/blog/blog_0x2E.html)"
<br>
<br>
`AuRevoir` (French for 'goodbye') is a simple utility to view and remove notifications from Apple's `Notification Database`
<br>
This fork of AuRevoir can view or remove notifications for Signal (the default) or Telegram. Use the **from all apps** checkbox next to **View Msgs** or **Remove Msgs** to bypass the messenger filter for that action.

## Telegram notification extraction

Select **Telegram** in the messenger dropdown, leave **from all apps** unchecked next to **View Msgs**, and click **View Msgs**. AuRevoir recognizes both Telegram for macOS (`ru.keepcoder.Telegram`) and Telegram Desktop (`org.telegram.desktop`). It displays any title and body text stored in matching notification records, including Unicode text and emoji.

Extraction is limited to what macOS still has in its notification database. It does not read Telegram's own data or recover chat history. If a notification was stored without a message preview, AuRevoir cannot show the missing text.

On macOS 26 and later, grant AuRevoir **Full Disk Access** to read the notification database at `~/Library/Group Containers/group.com.apple.usernoted/db2/db`. AuRevoir falls back to the legacy path (`$TMPDIR/../0/com.apple.notificationcenter/db2/db`) if the group container database isn't found.

![Original AuRevoir interface](https://objective-see.com/images/blog/blog_0x2E/auRevoir.png)

**Note:** **Remove Msgs** modifies the macOS notification database, not your Telegram or Signal chat history.
