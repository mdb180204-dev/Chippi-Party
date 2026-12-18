import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'main.dart' as app;
import 'services/profile_service.dart';
import 'services/auth_service.dart';

class ProfileSetupScreen extends StatefulWidget {
 const ProfileSetupScreen({super.key});
 @override State<ProfileSetupScreen> createState()=>_ProfileSetupScreenState();
}
class _ProfileSetupScreenState extends State<ProfileSetupScreen>{
 final form=GlobalKey<FormState>();
 final name=TextEditingController(), description=TextEditingController();
 XFile? photo;
 String? country,gender,error;
 DateTime? dob;
 bool saving=false,loaded=false;
 final countries=const ['Bangladesh','France','United States','United Kingdom','Canada','Germany','Italy','Spain','United Arab Emirates','Saudi Arabia','India','Pakistan','Nepal','Other'];
 @override void initState(){super.initState();_load();}
 @override void dispose(){name.dispose();description.dispose();super.dispose();}
 Future<void> _load() async {
  final u=FirebaseAuth.instance.currentUser;
  if(u==null){if(mounted)setState(()=>loaded=true);return;}
  try {
   final d=(await ProfileService().ref(u.uid).get()).data();
   if(d!=null&&mounted){name.text=d['name']??'';description.text=d['description']??'';country=d['country'];gender=d['gender'];if(d['dateOfBirth'] is Timestamp)dob=(d['dateOfBirth'] as Timestamp).toDate();}
  } catch (_) {}
  if(mounted)setState(()=>loaded=true);
 }
 Future<void> pickPhoto() async {
  final p=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:90,maxWidth:1600);
  if(p==null||!mounted)return;
  final edited=await Navigator.push<XFile>(context,MaterialPageRoute(builder:(_)=>ProfilePhotoEditor(image:p)));
  if(edited!=null&&mounted)setState(()=>photo=edited);
 }
 Future<void> pickDob()async{final d=await showDatePicker(context:context,initialDate:dob??DateTime(2000),firstDate:DateTime(1900),lastDate:DateTime.now());if(d!=null)setState(()=>dob=d);}
 Future<void> saveProfile()async{
  if(!form.currentState!.validate())return;
  if(country==null||gender==null||dob==null){setState(()=>error='দেশ, জন্মতারিখ ও Gender নির্বাচন করুন।');return;}
  final u=FirebaseAuth.instance.currentUser!;setState(() { saving=true; error=null; });
  try{
   final service=ProfileService();
   final existing=(await service.ref(u.uid).get()).data()?['photoUrl'] as String?;
   final url=(existing!=null&&existing.isNotEmpty)?existing:(u.photoURL??'');
   await service.save(user:u,name:name.text,photoUrl:url,country:country!,dob:dob!,gender:gender!,description:description.text);
   if(mounted)Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder:(_)=>const app.MainNavigation()),(_)=>false);
  }catch(e){if(mounted)setState((){error='সেভ হয়নি: $e';saving=false;});}
 }
 @override Widget build(BuildContext context){
  if(!loaded)return const Scaffold(body:Center(child:CircularProgressIndicator()));
  final u=FirebaseAuth.instance.currentUser;
  final networkPhoto=u?.photoURL;
  return Scaffold(appBar:AppBar(title:const Text('Create Your Profile')),body:Form(key:form,child:ListView(padding:const EdgeInsets.all(20),children:[
   const Text('Chippi Party-তে স্বাগতম 💜',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
   const SizedBox(height:16),
   Center(child:Stack(alignment:Alignment.bottomRight,children:[
    CircleAvatar(radius:55,backgroundImage:photo!=null?FileImage(File(photo!.path)):((networkPhoto!=null&&networkPhoto.isNotEmpty)?NetworkImage(networkPhoto):null) as ImageProvider?,child:photo==null&&(networkPhoto==null||networkPhoto.isEmpty)?const Icon(Icons.person,size:48):null),
    Material(color:Colors.pinkAccent,shape:const CircleBorder(),child:IconButton(onPressed:pickPhoto,icon:const Icon(Icons.edit,color:Colors.white),tooltip:'Edit profile photo'))
   ])),
   const Center(child:Text('ছবি নির্বাচন করে Crop, Move ও Zoom করুন।')),
   TextFormField(controller:name,maxLength:30,decoration:const InputDecoration(labelText:'নাম'),validator:(v)=>v==null||v.trim().isEmpty?'নাম লিখুন':null),
   DropdownButtonFormField<String>(value:country,decoration:const InputDecoration(labelText:'দেশ'),items:countries.map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setState(()=>country=v)),
   OutlinedButton.icon(onPressed:pickDob,icon:const Icon(Icons.calendar_month),label:Text(dob==null?'জন্মতারিখ নির্বাচন করুন':'${dob!.day}/${dob!.month}/${dob!.year}')),
   DropdownButtonFormField<String>(value:gender,decoration:const InputDecoration(labelText:'Gender'),items:const [DropdownMenuItem(value:'Male',child:Text('Male')),DropdownMenuItem(value:'Female',child:Text('Female'))],onChanged:(v)=>setState(()=>gender=v)),
   TextFormField(controller:description,maxLength:160,maxLines:3,decoration:const InputDecoration(labelText:'Description'),validator:(v)=>v==null||v.trim().isEmpty?'নিজের সম্পর্কে লিখুন':null),
   if(error!=null)Text(error!,style:const TextStyle(color:Colors.redAccent)),
   const SizedBox(height:12),FilledButton(onPressed:saving?null:saveProfile,child:Text(saving?'সেভ হচ্ছে...':'Save Profile')),
   TextButton(onPressed:saving?null:()=>AuthService().signOut(),child:const Text('Log out'))
  ])));
 }
}

class ProfilePhotoEditor extends StatefulWidget {
 final XFile image;
 const ProfilePhotoEditor({super.key,required this.image});
 @override State<ProfilePhotoEditor> createState()=>_ProfilePhotoEditorState();
}
class _ProfilePhotoEditorState extends State<ProfilePhotoEditor>{
 final TransformationController transform=TransformationController();
 @override void dispose(){transform.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFF120B24),
  appBar:AppBar(title:const Text('Adjust Profile Photo'),backgroundColor:const Color(0xFF24143B)),
  body:Column(children:[
   const Padding(padding:EdgeInsets.all(16),child:Text('ছবি আঙুল দিয়ে সরান, দুই আঙুলে Zoom করুন',style:TextStyle(color:Colors.white))),
   Expanded(child:Center(child:ClipOval(child:SizedBox(width:280,height:280,child:InteractiveViewer(
    transformationController:transform,minScale:0.6,maxScale:4.0,panEnabled:true,scaleEnabled:true,
    boundaryMargin:const EdgeInsets.all(180),clipBehavior:Clip.none,
    child:Image.file(File(widget.image.path),width:280,height:280,fit:BoxFit.cover),
   ))))),
   Padding(padding:const EdgeInsets.all(24),child:Row(children:[
    Expanded(child:OutlinedButton(onPressed:()=>transform.value=Matrix4.identity(),child:const Text('Reset'))),
    const SizedBox(width:12),
    Expanded(child:FilledButton(onPressed:()=>Navigator.pop(context,widget.image),child:const Text('Apply Photo')))
   ]))
  ])
 );
}

class ProfileScreen extends StatelessWidget{
 const ProfileScreen({super.key});
 @override Widget build(BuildContext context){
  final u=FirebaseAuth.instance.currentUser!;
  return StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream:FirebaseFirestore.instance.collection('userProfiles').doc(u.uid).snapshots(),builder:(context,s){
   final d=s.data?.data();
   final photoUrl=d?['photoUrl'] as String?;
   return Scaffold(appBar:AppBar(title:const Text('My Profile')),body:ListView(padding:const EdgeInsets.all(20),children:[
    Center(child:Stack(alignment:Alignment.bottomRight,children:[
     CircleAvatar(radius:52,backgroundImage:photoUrl!=null&&photoUrl.isNotEmpty?NetworkImage(photoUrl):null,child:photoUrl==null||photoUrl.isEmpty?const Icon(Icons.person,size:48):null),
     Material(color:Colors.pinkAccent,shape:const CircleBorder(),child:IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ProfileSetupScreen())),icon:const Icon(Icons.edit,color:Colors.white),tooltip:'Edit profile photo'))
    ])),
    Center(child:Text(d?['name'] as String? ?? u.displayName ?? 'Chippi User',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold))),
    if(d?['chippiId']!=null)Center(child:SelectableText('Chippi ID: ${d!['chippiId']}',style:const TextStyle(color:Colors.pinkAccent,fontWeight:FontWeight.bold))),
    if(d!=null)...[ListTile(title:const Text('Country'),subtitle:Text(d['country']??'')),ListTile(title:const Text('Age'),subtitle:Text('${d['age']??''}')),ListTile(title:const Text('Gender'),subtitle:Text(d['gender']??'')),ListTile(title:const Text('Description'),subtitle:Text(d['description']??''))],
    ElevatedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ProfileSetupScreen())),icon:const Icon(Icons.edit),label:const Text('Edit Profile')),
    ElevatedButton.icon(onPressed:()=>AuthService().signOut(),icon:const Icon(Icons.logout),label:const Text('Sign Out'))
   ]));
  });
 }
}