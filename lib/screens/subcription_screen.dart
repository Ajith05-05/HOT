import 'package:flutter/material.dart';
import 'package:house_of_talent/screens/event_creation_screen.dart';

class SubcriptionScreen extends StatefulWidget {
  const SubcriptionScreen({super.key});

  @override
  State<SubcriptionScreen> createState() => _SubcriptionScreenState();
}

class _SubcriptionScreenState extends State<SubcriptionScreen> {
  @override
  List<Color> _linearDynamiColor = const [Color.fromRGBO(235, 193, 169, 1),Color.fromRGBO(224, 173, 144, 1),Color.fromRGBO(231, 162, 122, 1)];
  String _dynamicImage = "assets/images/bronze.jpg";
  String _planName = 'Bronze Plan';
  String _planShortDescription = 'Enjoy the low cost Subcription';
  String _planUsers = 'Upto 20 Celebrity Request';
  String _planPrice = '₹ 499';




  void _setDetails(String plan) {
    if (plan.toLowerCase() == 'silver') {
      setState(() {
        _linearDynamiColor =[const Color.fromARGB(255, 233, 232, 232),const Color.fromARGB(255, 201, 201, 201),Colors.grey];
        _planName = 'Silver Plan';
        _planShortDescription = 'Enjoy the low cost Subcription';
        _dynamicImage = "assets/images/silver.jpeg";
        _planUsers = 'Upto 20 Celebrity Request';
       _planPrice = '₹ 799';
      });
    } else if (plan.toLowerCase() == 'gold') {
      setState(() {
        _linearDynamiColor = const [Color.fromRGBO(221, 202, 154, 1),Color.fromRGBO(226, 199, 132, 1),Color.fromRGBO(226,193,106,1.000)];
        _dynamicImage = "assets/images/gold.jpeg";
        _planName = 'Gold Plan';
        _planShortDescription = 'Enjoy the Medium cost Subcription';
        _planUsers = 'Upto 20 Celebrity Request';
       _planPrice = '₹ 999';
      });
    } else {
      setState(() {
        
        _linearDynamiColor = const [Color.fromRGBO(235, 193, 169, 1),Color.fromRGBO(224, 173, 144, 1),Color.fromRGBO(231, 162, 122, 1)];
        _dynamicImage = "assets/images/bronze.jpg";
        _planName = 'Bronze Plan';
        _planShortDescription = 'Enjoy the Luxury cost Subcription';
        _planUsers = 'Upto 20 Celebrity Request';
       _planPrice = '₹ 499';
      });
    }
  }

  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Choose Plan"),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const SizedBox(
              height: 20,
            ),
            Row(children: [
              GestureDetector(
                onTap: () {
                  _setDetails('bronze');
                },
                child:
                    const CircleAvatar(maxRadius: 42, backgroundImage: AssetImage("assets/images/bronze.jpg")),
              ),
              const SizedBox(
                width: 35,
              ),
              GestureDetector(
                  onTap: () {
                    _setDetails('silver');
                  },
                  child:
                      const CircleAvatar(maxRadius: 42,backgroundImage: AssetImage("assets/images/silver.jpeg"))),
              const SizedBox(
                width: 35,
              ),
              GestureDetector(
                  onTap: () {
                    _setDetails('gold');
                  },
                  child: const CircleAvatar(
                    maxRadius: 42,
                   backgroundImage: AssetImage("assets/images/gold.jpeg")
                  ))
            ]),
            const SizedBox(
              height: 40,
            ),
            Container(
                decoration: BoxDecoration(
                  gradient:   LinearGradient(colors: _linearDynamiColor),
                  //color: Colors.grey,
                  borderRadius: BorderRadius.circular(50)
                ),
              height: 450,
              width: 280,
              //color: Colors.grey,
              child: Column(
                children: [
                  const SizedBox(
                    height: 40,
                  ),
                  CircleAvatar(
                    maxRadius: 42,
                   // backgroundColor: _dynamicColor,
                    backgroundImage: AssetImage(_dynamicImage),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  Text(_planName,style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    color: Theme.of(context).colorScheme.onPrimary,fontSize: 24
                  ),),
                  const SizedBox(
                    height: 10,
                  ),
                  Text(_planShortDescription,style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    color: Theme.of(context).colorScheme.onPrimary
                  ),),
                  const SizedBox(
                    height: 15,
                  ),
                  Column(
                    children: [
                       const SizedBox(height: 20,),
                      Text(_planPrice,textAlign: TextAlign.center,style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                        color: Theme.of(context).colorScheme.background,fontSize: 45
                      ),),
                      const SizedBox(height: 20,),
                      Text(_planUsers,textAlign: TextAlign.center,style: Theme.of(context).textTheme.titleLarge!.copyWith(
                        color: Theme.of(context).colorScheme.background,fontSize: 19
                      ),),
                      const SizedBox(height: 20,),
                       Text("Detail Info",textAlign: TextAlign.center,style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        color: Theme.of(context).colorScheme.background,fontSize: 19,fontWeight:FontWeight.bold
                      ),)
                    ],
                  ),
                  // const SizedBox(height: 50,),
                  // ElevatedButton(onPressed: (){}, child: const Text("Start Now"))
                ],
              ),
            ),
            const SizedBox(height: 35,),
            Container(width : 300,height : 50,child: ElevatedButton(onPressed: (){
              
              showDialog(
                      context: context,
                      builder: (context) {
                        Future.delayed(Duration(seconds: 3), () {
                          Navigator.of(context).pop(true);
                          Navigator.of(context).push(MaterialPageRoute(builder: (ctx) =>const EventCreationScreen()));
                          // setState(() {
                          //   _bottomDrawer = false;
                          // });
                        });
                        return  Container(

                                color: Colors.white,
                                child: Center(
                                  child: Image.asset("assets/images/order1.jpg",fit: BoxFit.cover),
                                ),
                            );
                      });
              
              }, child: const Text("Subcribe")))
          ],
        ),
      ),
    );
  }
}
