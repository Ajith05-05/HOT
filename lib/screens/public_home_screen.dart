import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/screens/event_creation_screen.dart';
import 'package:house_of_talent/screens/feeds_screen.dart';
import 'package:house_of_talent/screens/status_screen.dart';
import 'package:house_of_talent/screens/profile_screen.dart';
import 'package:house_of_talent/screens/talents_screen.dart';
import 'package:fluttertoast/fluttertoast.dart';


class PublicHomeScreen extends StatefulWidget {
  const PublicHomeScreen({super.key});

  @override
  State<PublicHomeScreen> createState() => _PublicHomeScreenState();
}

class _PublicHomeScreenState extends State<PublicHomeScreen> {

int _selectedIndex=0;
DateTime backPressedTime= DateTime.now();

Future<bool> _onBAckButtonDoubleClicked(BuildContext contect) async{

print("kiki");


  final difference = DateTime.now().difference(backPressedTime);
  backPressedTime = DateTime.now();

if(difference >= const Duration(seconds: 2)){
    Fluttertoast.showToast(
        msg: "Click again to close the application",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.TOP_RIGHT,
        timeInSecForIosWeb: 1,
        backgroundColor: Colors.amber,
        textColor: Colors.white,
        fontSize: 16.0
    );
    return false;
}else{
  SystemNavigator.pop(animated: true);
  return true;
}
}


  @override
  Widget build(BuildContext context) {


late Widget content;

switch (_selectedIndex) {
  case 0:
    content =  const TalentsScreen();
    break;
    case 1:
     content = const FeedsScreen();
    break;
    case 2:
     content = const EventCreationScreen();
    break;
    case 3:
     content = const StatusScreen();
    break;
    case 4:
     content = const ProfileScreen();
    break;
  default:
}


    return  WillPopScope(
      
      child: Scaffold(
       body: Center(
          child: content,
        ),
       bottomNavigationBar: BottomNavigationBar(
         
        unselectedItemColor: Theme.of(context).colorScheme.onSecondaryContainer,
        backgroundColor: Theme.of(context).colorScheme.onPrimary,            
    
          items:  <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              backgroundColor: Theme.of(context).colorScheme.onPrimary, 
              icon: const Icon(Icons.emoji_people),
              label: 'Talents',
            ),
             BottomNavigationBarItem(
            backgroundColor: Theme.of(context).colorScheme.onPrimary, 
              icon: const Icon(Icons.feed),
              label: 'Feeds',
            ),
             BottomNavigationBarItem(
            backgroundColor: Theme.of(context).colorScheme.onPrimary, 
              icon: const Icon(Icons.event),
              label: 'Events',
            ),
             BottomNavigationBarItem(
            backgroundColor: Theme.of(context).colorScheme.onPrimary, 
              icon: const Icon(Icons.list),
              label: 'Orders',
            ),
             BottomNavigationBarItem(
            backgroundColor: Theme.of(context).colorScheme.onPrimary, 
              icon: const Icon(Icons.person),
              label: 'Profile',
            ),
          ],
          currentIndex: _selectedIndex,
          selectedItemColor: Colors.amber,
          onTap: (index){
             _selectedIndex = index;
            setState(() {
              
            });
           
          },
        ),
      ),
      onWillPop: () async { 
        return true; 
      } 
      );
    
  }
}

