import nodemailer from 'nodemailer';

function getTransporter() {
  const user = process.env.GMAIL_USER;
  const pass = process.env.GMAIL_APP_PASSWORD;
  if (!user || !pass) return null;

  return nodemailer.createTransport({
    service: 'gmail',
    auth: { user, pass },
  });
}

export async function sendMail({ to, subject, text, html }) {
  const transporter = getTransporter();
  if (!transporter) {
    console.warn(`[mailer] GMAIL_USER / GMAIL_APP_PASSWORD not set. Skipping email to ${to}: ${subject}`);
    return false;
  }

  await transporter.sendMail({
    from: `"Cairo Auto Shield" <${process.env.GMAIL_USER}>`,
    to,
    subject,
    text,
    html,
  });
  return true;
}
