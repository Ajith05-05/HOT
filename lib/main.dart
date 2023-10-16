

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:house_of_talent/screens/login_screen.dart';
import 'package:house_of_talent/screens/public_home_screen.dart';
import 'package:house_of_talent/screens/shared_preferences.dart';


final colorScheme = ColorScheme.fromSeed(
  brightness: Brightness.dark,
  seedColor: const Color.fromARGB(255, 3, 67, 107),
  background: const  Color.fromARGB(255, 12, 12, 12),
);

final theme = ThemeData().copyWith(
  useMaterial3: true,
  scaffoldBackgroundColor: const Color.fromARGB(255, 24, 26, 27),
  colorScheme: colorScheme,
  


  elevatedButtonTheme:  ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colorScheme.onPrimary, // background (button) color
         // foreground (text) color
      ),
  ),
  textTheme: GoogleFonts.ubuntuCondensedTextTheme().copyWith(
    titleSmall: GoogleFonts.aBeeZee(
      fontWeight: FontWeight.bold,
    ),
    titleMedium: GoogleFonts.ubuntuCondensed(
      fontWeight: FontWeight.bold,
    ),
    titleLarge: GoogleFonts.kaushanScript(
      fontWeight: FontWeight.bold,
    ),
    bodyLarge: GoogleFonts.ubuntuCondensed(
      fontWeight: FontWeight.bold,
    ),
    labelSmall: GoogleFonts.ubuntuCondensed(
      fontWeight: FontWeight.bold,
    ),
    bodySmall: GoogleFonts.aboreto(
      fontWeight: FontWeight.bold,
    ),
     bodyMedium: GoogleFonts.raleway(
  
     )
  ),
);




void main() async{
WidgetsFlutterBinding.ensureInitialized();
await SharedPreferencesHelper.instance.initialise();
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget{
  const MyApp({super.key});


Widget decidePageOnCondition(){
//SharedPreferences prefs = await SharedPreferences.getInstance();
//String stringValue = prefs.getString('phone_number_local_storage');
String? phoneNumber =  SharedPreferencesHelper.instance.prefs.getString('phone_number_local_storage');
print(phoneNumber);
if(phoneNumber == null){
   return LoginScreen();
}else{
  return  const PublicHomeScreen();

}
}


@override
  Widget build(BuildContext context) {
    return  MaterialApp(
      title: 'House Of Talent',
      theme: theme,
      home:  decidePageOnCondition(),

    );
  }


}




