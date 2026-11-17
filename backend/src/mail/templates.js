// Branded transactional emails. Every template returns { subject, html, text }.

const esc = (s) =>
  String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

function layout({ title, body, footer }) {
  return `<!doctype html><html><body style="margin:0;background:#F3F6FA">
<div style="background:#F3F6FA;padding:32px 12px;font-family:'Segoe UI',Roboto,Helvetica,Arial,sans-serif">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:520px;margin:0 auto;background:#ffffff;border-radius:20px;overflow:hidden;box-shadow:0 8px 30px rgba(13,92,148,0.08)">
    <tr><td style="background:#1E88C7;background-image:linear-gradient(135deg,#0D5C94,#1E88C7,#0BA0D3);padding:26px 32px">
      <table role="presentation" cellspacing="0" cellpadding="0"><tr>
        <td><img src="cid:i4m-logo" width="44" height="44" alt="i4Matrix" style="display:block;background:#ffffff;border-radius:12px;padding:6px"></td>
        <td style="padding-left:12px;color:#ffffff">
          <div style="font-size:19px;font-weight:700;letter-spacing:0.3px">i4Matrix</div>
          <div style="font-size:12px;opacity:0.85">Human Resources</div>
        </td>
      </tr></table>
      <div style="color:#ffffff;font-size:21px;font-weight:700;margin-top:18px">${esc(title)}</div>
    </td></tr>
    <tr><td style="padding:28px 32px;color:#0F1B2D;font-size:15px;line-height:1.6">${body}
      <p style="margin:22px 0 0">Regards,<br><strong>i4Matrix HR Team</strong></p>
    </td></tr>
    <tr><td style="padding:18px 32px 26px;border-top:1px solid #E3E9F1;color:#8A97AB;font-size:12px;line-height:1.6">
      ${footer ?? 'You received this email because of activity on your i4MatrixHR account.'}<br>
      This is an automated message from <strong style="color:#1E88C7">i4Matrix</strong> — please do not reply to this email.<br>
      © ${new Date().getFullYear()} i4Matrix · All rights reserved.
    </td></tr>
  </table>
</div></body></html>`;
}

const codeBlock = (code) =>
  `<div style="font-size:34px;letter-spacing:12px;font-weight:700;color:#1E88C7;background:#F3F6FA;border-radius:14px;padding:18px 0;text-align:center;margin:18px 0">${esc(code)}</div>`;

const p = (html) => `<p style="margin:0 0 14px">${html}</p>`;
const muted = (html) => `<p style="margin:0 0 14px;color:#4A5A72;font-size:13.5px">${html}</p>`;
const first = (name) => esc(String(name ?? '').trim().split(/\s+/)[0] || 'there');

export function verifyEmailTemplate({ name, code, minutes }) {
  return {
    subject: `${code} is your i4MatrixHR verification code`,
    html: layout({
      title: 'Verify your email',
      body:
        p(`Hi ${first(name)},`) +
        p('Use this code to confirm your email address and finish creating your i4MatrixHR account:') +
        codeBlock(code) +
        muted(`The code expires in ${minutes} minutes. Never share it with anyone — i4Matrix will never ask you for it.`) +
        muted("If you didn't try to create an account, you can safely ignore this email."),
    }),
    text: `Hi ${name},\n\nYour i4MatrixHR verification code is: ${code}\nIt expires in ${minutes} minutes.\n\nIf you didn't try to create an account, ignore this email.

Regards,
i4Matrix HR Team`,
  };
}

export function resetPasswordTemplate({ name, code, minutes }) {
  return {
    subject: `${code} is your i4MatrixHR password reset code`,
    html: layout({
      title: 'Reset your password',
      body:
        p(`Hi ${first(name)},`) +
        p('We received a request to reset your password. Enter this code in the app to choose a new one:') +
        codeBlock(code) +
        muted(`The code expires in ${minutes} minutes.`) +
        muted("<strong>Didn't request this?</strong> Ignore this email — your password stays the same. Someone may have typed your email by mistake."),
    }),
    text: `Hi ${name},\n\nYour i4MatrixHR password reset code is: ${code}\nIt expires in ${minutes} minutes.\n\nIf you didn't request this, ignore this email.

Regards,
i4Matrix HR Team`,
  };
}

export function loginAlertTemplate({ name, when, device, ip }) {
  return {
    subject: 'New sign-in to your i4MatrixHR account',
    html: layout({
      title: 'New sign-in',
      body:
        p(`Hi ${first(name)},`) +
        p('Your i4MatrixHR account was just signed in to:') +
        `<table role="presentation" style="width:100%;background:#F3F6FA;border-radius:14px;padding:14px 18px;margin:6px 0 18px;font-size:14px">
          <tr><td style="color:#8A97AB;padding:4px 0">When</td><td style="text-align:right;font-weight:600">${esc(when)}</td></tr>
          <tr><td style="color:#8A97AB;padding:4px 0">Device</td><td style="text-align:right;font-weight:600">${esc(device)}</td></tr>
          <tr><td style="color:#8A97AB;padding:4px 0">IP address</td><td style="text-align:right;font-weight:600">${esc(ip)}</td></tr>
        </table>` +
        p('If this was you, there is nothing to do.') +
        muted("<strong>Wasn't you?</strong> Open the app, tap <em>Forgot password?</em> and choose a new password right away, then tell HR."),
    }),
    text: `Hi ${name},\n\nNew sign-in to your i4MatrixHR account\nWhen: ${when}\nDevice: ${device}\nIP: ${ip}\n\nIf this wasn't you, reset your password with "Forgot password?" and tell HR.

Regards,
i4Matrix HR Team`,
  };
}

export function lockedTemplate({ name, minutes, when, ip }) {
  return {
    subject: 'Sign-in attempts blocked on your i4MatrixHR account',
    html: layout({
      title: 'We blocked sign-in attempts',
      body:
        p(`Hi ${first(name)},`) +
        p(`Someone entered the wrong password for your account several times (latest at <strong>${esc(when)}</strong> from IP <strong>${esc(ip)}</strong>).`) +
        p(`To protect you, sign-in is paused for <strong>${minutes} minutes</strong>.`) +
        muted("If this was you, wait and try again, or use <em>Forgot password?</em>. If it wasn't you, reset your password now and tell HR."),
    }),
    text: `Hi ${name},\n\nSomeone entered the wrong password for your i4MatrixHR account several times (latest ${when}, IP ${ip}). Sign-in is paused for ${minutes} minutes.\nIf it wasn't you, reset your password and tell HR.

Regards,
i4Matrix HR Team`,
  };
}

export function passwordChangedTemplate({ name, when }) {
  return {
    subject: 'Your i4MatrixHR password was changed',
    html: layout({
      title: 'Password changed',
      body:
        p(`Hi ${first(name)},`) +
        p(`Your password was changed on <strong>${esc(when)}</strong>. For your security, you've been signed out on your other devices.`) +
        muted("<strong>Didn't do this?</strong> Contact HR immediately."),
    }),
    text: `Hi ${name},\n\nYour i4MatrixHR password was changed on ${when}. You've been signed out on other devices.\nIf you didn't do this, contact HR immediately.

Regards,
i4Matrix HR Team`,
  };
}

export function welcomeTemplate({ name, employeeCode }) {
  return {
    subject: 'Your i4MatrixHR account is ready',
    html: layout({
      title: 'Your account is ready',
      body:
        p(`Hi ${first(name)},`) +
        p('HR has created an i4MatrixHR account for you. Sign in with this email address and the password HR gives you — or tap <em>Forgot password?</em> in the app to set your own.') +
        `<div style="background:#F3F6FA;border-radius:14px;padding:14px 18px;margin:4px 0 18px;font-size:14px">Your employee ID: <strong style="letter-spacing:1px">${esc(employeeCode)}</strong></div>`,
    }),
    text: `Hi ${name},\n\nHR created an i4MatrixHR account for you. Sign in with this email and the password HR gives you, or use "Forgot password?" to set your own.\nEmployee ID: ${employeeCode}

Regards,
i4Matrix HR Team`,
  };
}

export function newRegistrationTemplate({ fullName: name, email, department }) {
  return {
    subject: `New employee joined i4MatrixHR: ${name}`,
    html: layout({
      title: 'New employee joined',
      body:
        p(`<strong>${esc(name)}</strong> (${esc(email)}) verified their email and joined i4MatrixHR${department ? ` in <strong>${esc(department)}</strong>` : ''}.`) +
        p('Open i4MatrixHR → People to add their job title, join date and salary.'),
      footer: 'You received this because you are an i4MatrixHR administrator.',
    }),
    text: `${name} (${email}) verified their email and joined i4MatrixHR. Open i4MatrixHR → People to add their job title, join date and salary.

Regards,
i4Matrix HR Team`,
  };
}

export function letterReadyTemplate({ name, title, refNo }) {
  return {
    subject: `Your ${title.toLowerCase()} is ready`,
    html: layout({
      title: `Your ${title.toLowerCase()} is ready`,
      body:
        p(`Hi ${first(name)},`) +
        p(`Your <strong>${esc(title)}</strong> has been issued. Open i4MatrixHR → Letters to view, download or share it as a PDF.`) +
        `<div style="background:#F3F6FA;border-radius:14px;padding:14px 18px;margin:4px 0 18px;font-size:14px">Reference: <strong style="letter-spacing:0.5px">${esc(refNo)}</strong></div>` +
        muted("If you didn't request this letter, tell HR."),
    }),
    text: `Hi ${name},\n\nYour ${title} has been issued (reference ${refNo}). Open i4MatrixHR → Letters to view or download it.

Regards,
i4Matrix HR Team`,
  };
}
