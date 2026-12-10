import 'package:flutter/material.dart';
import '../services/account_service.dart';
import '../services/token_storage.dart';
import '../services/notification_service.dart';

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key,required this.onLoggedOut});
  final VoidCallback onLoggedOut;
  @override
  State<AccountSecurityPage> createState()=>_AccountSecurityPageState();
}
class _AccountSecurityPageState extends State<AccountSecurityPage> {
  final _old=TextEditingController(),_new=TextEditingController();
  final _deletePassword=TextEditingController(),_confirm=TextEditingController();
  final _service=AccountService();
  bool _busy=false;
  String? _error;
  @override
  void dispose(){_old.dispose();_new.dispose();_deletePassword.dispose();_confirm.dispose();super.dispose();}
  Future<void> _change() async {
    if (_new.text.length<8) {setState(()=>_error='Yeni şifre en az 8 karakter olmalı.');return;}
    setState(() {_busy=true;_error=null;});
    try {
      await _service.changePassword(_old.text,_new.text);
      await TokenStorage().clearTokens();
      try { await NotificationService.instance.cancelAllPending(); } catch (_) {}
      if(mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        widget.onLoggedOut();
      }
    } catch (_) {if(mounted)setState(()=>_error='Şifre değiştirilemedi. Mevcut şifreyi kontrol edin.');}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _delete() async {
    if (_confirm.text.trim()!='SİL') {setState(()=>_error='Onay için SİL yazmalısınız.');return;}
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Hesabı kalıcı sil'),
      content:const Text('Hesap ve bağlı ilaç, randevu, görev ve diğer kayıtlar geri alınamaz biçimde silinecek. Emin misiniz?'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Hesabı sil'))]));
    if(yes!=true)return;
    setState(() {_busy=true;_error=null;});
    try {
      await _service.deleteAccount(_deletePassword.text);
      await TokenStorage().clearTokens();
      try { await NotificationService.instance.cancelAllPending(); } catch (_) {}
      if(mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        widget.onLoggedOut();
      }
    } catch (_) {if(mounted)setState(()=>_error='Hesap silinemedi. Şifrenizi ve bağlantıyı kontrol edin.');}
    finally {if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Hesap ve güvenlik')),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      Text('Şifre değiştirme',style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:12),
      TextField(controller:_old,obscureText:true,decoration:const InputDecoration(labelText:'Mevcut şifre',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextField(controller:_new,obscureText:true,decoration:const InputDecoration(labelText:'Yeni şifre (en az 8 karakter)',border:OutlineInputBorder())),
      const SizedBox(height:10),
      FilledButton(onPressed:_busy?null:_change,child:const Text('Şifreyi değiştir')),
      const Divider(height:40),
      Text('Hesabı sil',style:Theme.of(context).textTheme.titleLarge),
      const Text('Bu işlem geri alınamaz. Yakın bağlantıları ve bu hesaba bağlı kayıtlar silinebilir.'),
      const SizedBox(height:12),
      TextField(controller:_deletePassword,obscureText:true,decoration:const InputDecoration(labelText:'Şifreniz',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextField(controller:_confirm,decoration:const InputDecoration(labelText:'Onaylamak için SİL yazın',border:OutlineInputBorder())),
      const SizedBox(height:10),
      OutlinedButton(onPressed:_busy?null:_delete,child:const Text('Hesabı kalıcı olarak sil')),
      if(_error!=null) Padding(padding:const EdgeInsets.all(12),child:Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
    ]));
}
