import 'package:flutter/material.dart';
import '../services/account_service.dart';

/// Verification and password reset use short-lived, single-use 8-digit codes.
class EmailCodePage extends StatefulWidget {
  const EmailCodePage({super.key,required this.email,required this.reset});
  final String email;
  final bool reset;
  @override
  State<EmailCodePage> createState()=>_EmailCodePageState();
}
class _EmailCodePageState extends State<EmailCodePage> {
  final _code=TextEditingController(),_password=TextEditingController();
  final _service=AccountService();
  bool _busy=false;
  String? _error;
  @override
  void dispose(){_code.dispose();_password.dispose();super.dispose();}
  Future<void> _submit() async {
    if (_code.text.trim().length!=8 || (widget.reset && _password.text.length<8)) {
      setState(()=>_error='8 haneli kodu ve en az 8 karakterli şifreyi kontrol edin.');return;
    }
    setState(() {_busy=true;_error=null;});
    try {
      if (widget.reset) {
        await _service.resetPassword(widget.email,_code.text.trim(),_password.text);
      } else {
        await _service.verifyEmail(widget.email,_code.text.trim());
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.reset
        ? 'Şifre değişti. Giriş yapabilirsiniz.' : 'E-posta doğrulandı. Giriş yapabilirsiniz.')));
      Navigator.pop(context,true);
    } catch (_) {if (mounted) setState(()=>_error='Kod geçersiz, süresi dolmuş veya işlem yapılamadı.');}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _resend() async {
    setState(() {_busy=true;_error=null;});
    try {
      if (widget.reset) {await _service.forgotPassword(widget.email);}
      else {await _service.sendVerification(widget.email);}
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Uygunsa yeni kod gönderildi. E-posta kutunuzu kontrol edin.')));
    } catch (_) {if (mounted) setState(()=>_error='Kod gönderilemedi. E-posta servisi ayarlarını kontrol edin.');}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.reset?'Şifreyi sıfırla':'E-postayı doğrula')),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      Text('${widget.email} adresine gönderilen 8 haneli kodu girin. Kod 15 dakika geçerlidir.'),
      const SizedBox(height:16),
      TextField(controller:_code,keyboardType:TextInputType.number,maxLength:8,
        decoration:const InputDecoration(labelText:'Doğrulama kodu',border:OutlineInputBorder())),
      if(widget.reset) ...[
        const SizedBox(height:12),
        TextField(controller:_password,obscureText:true,
          decoration:const InputDecoration(labelText:'Yeni şifre (en az 8 karakter)',border:OutlineInputBorder())),
      ],
      if(_error!=null) Padding(padding:const EdgeInsets.all(8),child:Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
      const SizedBox(height:12),
      FilledButton(onPressed:_busy?null:_submit,child:Text(widget.reset?'Şifreyi yenile':'E-postayı doğrula')),
      TextButton(onPressed:_busy?null:_resend,child:const Text('Yeni kod gönder')),
    ]),
  );
}
