# College Buddy email templates

In Supabase Authentication → Email Templates, select each template below. Copy the subject into Subject and the HTML inside the code block into the source editor. Save each template separately.

## Confirm signup

**Subject** — Verify your College Buddy email

```html
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Verify your College Buddy email</title>
</head>
<body style="margin:0;padding:0;background:#f1f5f9;font-family:Arial,Helvetica,sans-serif;color:#0f172a;">
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;mso-hide:all;">Verify your college email to finish setting up your account.</div>
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" bgcolor="#f1f5f9">
    <tr><td align="center" style="padding:32px 12px;">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" bgcolor="#ffffff" style="max-width:540px;border:1px solid #e2e8f0;border-radius:16px;">
        <tr><td bgcolor="#0f172a" style="padding:22px 26px;border-radius:16px 16px 0 0;border-bottom:3px solid #c7a357;">
          <div style="font-size:21px;font-weight:bold;letter-spacing:-0.5px;color:#ffffff;">College Buddy</div>
          <div style="margin-top:5px;font-size:11px;font-weight:bold;letter-spacing:2px;color:#e9ce93;">VNIT NAGPUR</div>
        </td></tr>
        <tr><td style="padding:30px 26px 24px;">
          <h1 style="margin:0 0 14px;font-size:25px;line-height:32px;color:#0f172a;">Welcome to College Buddy</h1>
          <p style="margin:0 0 22px;font-size:16px;line-height:25px;color:#475569;">Open this email on the phone where you started signing up. Tap the button below to verify your college email and return to the app.</p>
          <table role="presentation" cellpadding="0" cellspacing="0">
            <tr><td bgcolor="#0f172a" align="center" style="border-radius:9px;mso-padding-alt:15px 24px;">
              <a href="{{ .ConfirmationURL }}" style="display:inline-block;padding:15px 24px;font-size:16px;line-height:20px;font-weight:bold;color:#ffffff;text-decoration:none;border-radius:9px;">Verify my email</a>
            </td></tr>
          </table>
          <p style="margin:22px 0 0;font-size:14px;line-height:22px;color:#475569;">Once you’re back in College Buddy, create your password and complete your campus profile.</p>
        </td></tr>
        <tr><td style="padding:0 26px 24px;">
          <p style="margin:0;border-top:1px solid #e2e8f0;padding-top:18px;font-size:13px;line-height:20px;color:#475569;">This link works once. Keep it private. If you didn’t request this email, you can ignore it.</p>
        </td></tr>
      </table>
    </td></tr>
  </table>
</body>
</html>
```

## Magic Link

**Subject** — Your College Buddy sign-in link

```html
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Your College Buddy sign-in link</title>
</head>
<body style="margin:0;padding:0;background:#f1f5f9;font-family:Arial,Helvetica,sans-serif;color:#0f172a;">
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;mso-hide:all;">Use this one-time link to sign in to College Buddy.</div>
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" bgcolor="#f1f5f9">
    <tr><td align="center" style="padding:32px 12px;">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" bgcolor="#ffffff" style="max-width:540px;border:1px solid #e2e8f0;border-radius:16px;">
        <tr><td bgcolor="#0f172a" style="padding:22px 26px;border-radius:16px 16px 0 0;border-bottom:3px solid #c7a357;">
          <div style="font-size:21px;font-weight:bold;letter-spacing:-0.5px;color:#ffffff;">College Buddy</div>
          <div style="margin-top:5px;font-size:11px;font-weight:bold;letter-spacing:2px;color:#e9ce93;">VNIT NAGPUR</div>
        </td></tr>
        <tr><td style="padding:30px 26px 24px;">
          <h1 style="margin:0 0 14px;font-size:25px;line-height:32px;color:#0f172a;">Sign in to College Buddy</h1>
          <p style="margin:0 0 22px;font-size:16px;line-height:25px;color:#475569;">Open this email on the phone where you requested the link. Tap the button below to return to the app and sign in.</p>
          <table role="presentation" cellpadding="0" cellspacing="0">
            <tr><td bgcolor="#0f172a" align="center" style="border-radius:9px;mso-padding-alt:15px 24px;">
              <a href="{{ .ConfirmationURL }}" style="display:inline-block;padding:15px 24px;font-size:16px;line-height:20px;font-weight:bold;color:#ffffff;text-decoration:none;border-radius:9px;">Sign in to College Buddy</a>
            </td></tr>
          </table>
          <p style="margin:22px 0 0;font-size:14px;line-height:22px;color:#475569;">If you requested more than one link, use the newest email. You can request a fresh link from the app if this one expires.</p>
        </td></tr>
        <tr><td style="padding:0 26px 24px;">
          <p style="margin:0;border-top:1px solid #e2e8f0;padding-top:18px;font-size:13px;line-height:20px;color:#475569;">This link works once. Keep it private. If you didn’t request this email, you can ignore it.</p>
        </td></tr>
      </table>
    </td></tr>
  </table>
</body>
</html>
```
