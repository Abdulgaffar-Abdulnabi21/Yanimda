import 'package:flutter/material.dart';
import '../services/account_service.dart';
import 'email_code_page.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override
  State<ForgotPasswordPage> createState()=>_ForgotPasswordPageState();
}
class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email=TextEditingController();
  bool _busy=false;
  String? _error;
  @override
  void dispose(){_email.dispose();super.dispose();}
  Future<void> _submit() async {
    final email=_email.text.trim().toLowerCase();
    if(!email.contains('@')){setState(()=>_error='Geçerli bir e-posta adresi girin.');return;}
    setState(() {_busy=true;_error=null;});
    try {
      await AccountService().forgotPassword(email);
      if (!mounted) return;
      await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>EmailCodePage(email:email,reset:true)));
    } catch (_) {if(mounted)setState(()=>_error='İstek gönderilemedi. İnternet ve e-posta servisini kontrol edin.');}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Şifremi unuttum')),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      const Text('Hesabınıza kayıtlı e-posta adresini girin. Hesap uygunsa tek kullanımlık kod gönderilir.'),
      const SizedBox(height:16),
      TextField(controller:_email,keyboardType:TextInputType.emailAddress,
        decoration:const InputDecoration(labelText:'E-posta adresi',border:OutlineInputBorder())),
      if(_error!=null) Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:12),
      FilledButton(onPressed:_busy?null:_submit,child:const Text('Sıfırlama kodu gönder')),
    ]));
}
