"""Send account verification and password-reset codes via HTTPS or SMTP.

Railway Trial/Free/Hobby disables outbound SMTP. Configure a verified
Resend sender and RESEND_API_KEY for HTTPS delivery on those plans.
No credentials, OTPs, or HTTP response bodies are logged.
"""
import json
import smtplib
import ssl
from email.message import EmailMessage
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from app.core.config import settings


class MailNotConfigured(Exception):
    pass


def _build_email(email: str, code: str, purpose: str):
    subject = (
        'Yanımda - E-posta doğrulama'
        if purpose == 'verify' else 'Yanımda - Şifre sıfırlama'
    )
    body = (
        f'Yanımda tek kullanımlık kodunuz: {code}\n'
        'Bu kod 15 dakika geçerlidir.\n'
        'Bu işlemi siz istemediyseniz kodu paylaşmayın.'
    )
    return subject, body


def _via_resend(email: str, subject: str, body: str):
    sender = settings.resend_from_email
    api_key = settings.resend_api_key
    if not sender or not api_key:
        raise MailNotConfigured('HTTPS e-posta gönderimi yapılandırılmadı.')
    payload = json.dumps({
        'from': sender, 'to': [email], 'subject': subject, 'text': body,
    }, ensure_ascii=False).encode('utf-8')
    request = Request(
        'https://api.resend.com/emails',
        data=payload,
        headers={
            'Authorization': f'Bearer {api_key}',
            'Content-Type': 'application/json',
            'User-Agent': 'Yanimda/1.0',
        },
        method='POST',
    )
    try:
        with urlopen(request, timeout=10) as response:
            if not (200 <= response.status < 300):
                raise OSError('HTTPS e-posta servisi isteği başarısız oldu.')
    except (HTTPError, URLError, TimeoutError) as exc:
        # Do not expose OTP, recipient, API key, or provider response body.
        raise OSError('HTTPS e-posta servisine ulaşılamadı veya gönderim reddedildi.') from None


def _via_smtp(email: str, subject: str, body: str):
    if not all((settings.smtp_host, settings.smtp_from_email,
                settings.smtp_user, settings.smtp_password)):
        raise MailNotConfigured('E-posta servisi yapılandırılmadı.')
    message = EmailMessage()
    message['From'] = settings.smtp_from_email
    message['To'] = email
    message['Subject'] = subject
    message.set_content(body)
    if settings.smtp_use_ssl:
        with smtplib.SMTP_SSL(
            settings.smtp_host, settings.smtp_port, timeout=10,
            context=ssl.create_default_context(),
        ) as server:
            server.login(settings.smtp_user, settings.smtp_password)
            server.send_message(message)
    else:
        with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=10) as server:
            server.starttls(context=ssl.create_default_context())
            server.login(settings.smtp_user, settings.smtp_password)
            server.send_message(message)


def send_account_code(email: str, code: str, purpose: str) -> None:
    subject, body = _build_email(email, code, purpose)
    # If HTTPS configuration was started, fail closed unless it is complete.
    # Avoid falling back to blocked SMTP in Railway Trial.
    if settings.resend_api_key or settings.resend_from_email:
        _via_resend(email, subject, body)
    else:
        _via_smtp(email, subject, body)
