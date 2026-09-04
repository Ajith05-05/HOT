// import 'dart:io';

// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:file_picker/file_picker.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:firebase_storage/firebase_storage.dart';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';

// import 'package:path/path.dart' as path;

// class UserImagePicker extends StatefulWidget {
//   final orderId;
//   const UserImagePicker({super.key, required this.orderId});

//   @override
//   State<UserImagePicker> createState() => _UserImagePickerState();
// }

// class _UserImagePickerState extends State<UserImagePicker> {
//   File? _pickedFile;
//   String? _pickedFilePath;
//   String? _pickedFileType;
//   String? _pickedFileExtention;

//   void _pickImageByCamera() async {
//     final imagePicked = await ImagePicker()
//         .pickImage(source: ImageSource.camera, imageQuality: 50);

//     if (imagePicked == null) {
//       return;
//     }

//     setState(() {
//       _pickedFileType = "image";
//       _pickedFile = File(imagePicked.path);
//       _pickedFilePath = imagePicked.path;
//       _pickedFileExtention = path.extension(_pickedFilePath!);
//     });
//   }

//   void _pickImageByGallery() async {
//     final imagePicked = await ImagePicker()
//         .pickImage(source: ImageSource.gallery, imageQuality: 50);

//     if (imagePicked == null) {
//       return;
//     }

//     setState(() {
//       _pickedFileType = "image";
//       _pickedFile = File(imagePicked.path);
//       _pickedFilePath = imagePicked.path;
//       _pickedFileExtention = path.extension(_pickedFilePath!);
//     });
//   }

//   Future<void> uploadImageAndSaveURL(String imagePath) async {
//     // Get a reference to the Firebase Storage location
//     try {
//       final ref = FirebaseStorage.instance.ref().child(
//           'media/${widget.orderId}/${DateTime.now()}.$_pickedFileExtention');

//       // Upload the file to Firebase Storage
//       await ref.putFile(File(imagePath));

//       // Get the download URL for the uploaded image
//       final imageUrl = await ref.getDownloadURL();

//       // Save the image URL in Firestore

//       final _currentUser = FirebaseAuth.instance.currentUser!;
//       final userData = await FirebaseFirestore.instance
//           .collection('users')
//           .doc(_currentUser.uid)
//           .get();

//       final response = await FirebaseFirestore.instance
//           .collection('orders')
//           .doc(widget.orderId)
//           .collection('chats')
//           .add({
//         'message': imageUrl,
//         'type': _pickedFileType,
//         'createdAt': Timestamp.now(),
//         'userId': _currentUser.uid,
//         'userName': userData.data()!['username'],
//       });

//       Navigator.of(context).pop();
//     } catch (error) {
//       print(error);
//     }
//   }

//   Future<void> _openDocumentPicker() async {
//     FilePickerResult? result = await FilePicker.platform.pickFiles();

//     try {
//       if (result != null) {
//         // The user picked a file.
//         PlatformFile file = result.files.first;

//         _pickedFileType = "file";

//         _pickedFilePath = file.path;
//         // Handle the selected file.
//         print('File picked: ${file.name}');

//         _pickedFileExtention = path.extension(_pickedFilePath!);
//         uploadImageAndSaveURL(_pickedFilePath!);
//       } else {
//         // The user canceled the picker.
//         print('User canceled the picker.');
//       }
//     } catch (error) {
//       print(error);
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     return AlertDialog(
//       title: const Center(child: Text("Select an attachment")),
//       contentPadding: const EdgeInsets.only(bottom: 36, top: 16),
//       content: _pickedFile == null
//           ? Wrap(
//               alignment: WrapAlignment.center,
//               spacing: 10,
//               runSpacing: 10,
//               children: <Widget>[
//                 // Camera widget
//                 InkWell(
//                   onTap: () {
//                     _pickImageByCamera();
//                   },
//                   child: const CircleAvatar(
//                     backgroundColor: Colors.blue,
//                     radius: 50,
//                     child: Icon(
//                       Icons.camera,
//                       size: 40,
//                       color: Colors.white,
//                     ),
//                   ),
//                 ),

//                 InkWell(
//                   onTap: () {
//                     _pickImageByGallery();
//                   },
//                   child: const CircleAvatar(
//                     backgroundColor: Colors.blue,
//                     radius: 50,
//                     child: Icon(
//                       Icons.photo_album,
//                       size: 40,
//                       color: Colors.white,
//                     ),
//                   ),
//                 ),

//                 InkWell(
//                   onTap: () {
//                     _pickImageByCamera();
//                   },
//                   child: const CircleAvatar(
//                     backgroundColor: Colors.blue,
//                     radius: 50,
//                     child: Icon(
//                       Icons.mic,
//                       size: 40,
//                       color: Colors.white,
//                     ),
//                   ),
//                 ),

//                 InkWell(
//                   onTap: () {
//                     _openDocumentPicker();
//                   },
//                   child: const CircleAvatar(
//                     backgroundColor: Colors.blue,
//                     radius: 50,
//                     child: Icon(
//                       Icons.document_scanner,
//                       size: 40,
//                       color: Colors.white,
//                     ),
//                   ),
//                 ),
//               ],
//             )
//           : Column(
//               children: [
//                 Image.file(
//                   _pickedFile!,
//                   height: 300,
//                   width: 300,
//                   fit: BoxFit.cover,
//                 ),
//                 ElevatedButton(
//                     onPressed: () {
//                       if (_pickedFilePath != null) {
//                         uploadImageAndSaveURL(_pickedFilePath!);
//                       }
//                     },
//                     child: Text("Upload!"))
//               ],
//             ),
//     );
//   }
// }
