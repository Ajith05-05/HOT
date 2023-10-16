import 'package:flutter/material.dart';
import 'package:house_of_talent/screens/event_creation_screen.dart';
import 'package:house_of_talent/screens/subcription_screen.dart';
import 'package:percent_indicator/percent_indicator.dart';

class TalentDetailScreen extends StatefulWidget {
  const TalentDetailScreen({required this.talentName, super.key});
  final String talentName;

  @override
  State<TalentDetailScreen> createState() => _TalentDetailScreenState();
}

class _TalentDetailScreenState extends State<TalentDetailScreen> {
  final List<String> _eventList = [
    "Shop Opening",
    "Dance",
    "Dinner",
    "Debate",
    "Online Promotion",
    "Cake Cutting",
    "Marriage",
    "Casting",
    "Birthday"
  ];

  @override
  Widget build(BuildContext context) {

   String talentDetailName =widget.talentName;
   String talentImagePath1 =widget.talentName+' - 1';
   String talentImagePath2 =widget.talentName+' - 2';
   String talentImagePath3 =widget.talentName+' - 3';
   String talentImagePath4 =widget.talentName+' - 4';
   String talentImagePath5 =widget.talentName+' - 5';
   String talentImagePath6 =widget.talentName+' - 6';
print(talentImagePath1);


    var size = MediaQuery.of(context).size;
    final double itemHeight = (size.height - kToolbarHeight - 600) / 2;
    final double itemWidth = size.width / 2;

    final double itemHeightImage = (size.height - kToolbarHeight - 150) / 2;
    final double itemWidthImage = size.width / 2;
    return Scaffold(
      body: Stack(
        children:[ SingleChildScrollView(
          child: Column(
            children: [
              Container(
                color: Theme.of(context).colorScheme.onPrimary,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 65,
                      ),
                      Container(
                        height: MediaQuery.of(context).size.height * 0.15,
                        width: MediaQuery.of(context).size.height * 0.15,
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(65),
                            color: Colors.grey,
                            image:  DecorationImage(
                                image: AssetImage(
                                  'assets/images/$talentDetailName.jpeg',
                                ),
                                fit: BoxFit.cover)),
                      ),
                      const SizedBox(
                        height: 10,
                      ),
                      Text(talentDetailName,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge!
                              .copyWith(color: Colors.white70, fontSize: 26)),
                      const SizedBox(
                        height: 10,
                      ),
                      Text('Top Star in Kollywood',
                          style: Theme.of(context)
                              .textTheme
                              .bodyLarge!
                              .copyWith(color: Colors.white70, fontSize: 16)),
                      const SizedBox(
                        height: 20,
                      ),
                      LinearPercentIndicator(
                        alignment: MainAxisAlignment.spaceAround,
                        width: MediaQuery.of(context).size.width - 50,
                        animation: true,
                        lineHeight: 35.0,
                        animationDuration: 2500,
                        percent: 0.8,
                        backgroundColor: const Color.fromARGB(255, 187, 184, 184),
                        center: const Text(
                          "HOT RATING - 80%",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        barRadius: const Radius.circular(25),
                        linearGradient: const LinearGradient(colors: [
                          Color.fromARGB(255, 120, 175, 122),
                          Color.fromARGB(255, 100, 179, 103),
                          Colors.green
                        ]),
                        //linearStrokeCap: linearS,
                        //progressColor: Colors.amber.shade600
                      ),
                      const SizedBox(
                        height: 20,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(
                height: 20,
              ),
              Align(
                  alignment: Alignment.center,
                  child: Text(
                    "About",
                    style: Theme.of(context).textTheme.titleLarge!.copyWith(
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer),
                  )),
              const SizedBox(
                height: 10,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      "Joseph Vijay Chandrasekhar, known professionally as Vijay, is an Indian actor and singer who works predominantly in Tamil cinema. He is among the highest paid actors in India and has featured in Forbes India's Celebrity 100 list on seven occasions",
                      style: Theme.of(context).textTheme.titleSmall!.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSecondaryContainer),
                    )),
              ),
              const SizedBox(
                height: 25,
              ),
              Text("AVAILABLE FOR",
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge!
                      .copyWith(color: Colors.white70, fontSize: 22)),
              const SizedBox(
                height: 20,
              ),
              GridView.count(
                physics: const ScrollPhysics(),
                crossAxisCount: 3,
                crossAxisSpacing: 5,
                mainAxisSpacing: 5,
                childAspectRatio: (itemWidth / itemHeight),
                shrinkWrap: true,
                children: _eventList.map((value) {
                  return ElevatedButton(onPressed: (){
                    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => const EventCreationScreen()));
                  },
                    child: Text("$value",textAlign: TextAlign.center,),
                  );
                }).toList(),
              ),
              const SizedBox(height: 40,),
             Text("PORTFOLIO",
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge!
                      .copyWith(color: Colors.white70, fontSize: 22)),
                      const SizedBox(height: 40,),
                       GridView.count(
                physics: const ScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 1,
                mainAxisSpacing: 1,
                childAspectRatio: (itemWidthImage / itemHeightImage),
                shrinkWrap: true,
                children: <Widget>[
                  Image.asset('assets/images/$talentImagePath1.jpeg'),
                  Image.asset('assets/images/$talentImagePath2.jpeg'),
                  Image.asset('assets/images/$talentImagePath3.jpeg'),
                  Image.asset('assets/images/$talentImagePath4.jpeg'),
                  Image.asset('assets/images/$talentImagePath5.jpeg'),
                  Image.asset('assets/images/$talentImagePath6.jpeg'),
      
                ]
              ),
               
            ],
          ),
        ),
        Positioned(
           bottom:10,
           left:55,
           right:55,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber
            ),
            onPressed: (){
              Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => const SubcriptionScreen()));
            }, child:  Text("Book Now",style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: Theme.of(context).colorScheme.onPrimary,fontWeight: FontWeight.bold,fontSize: 22
            ),)))
        ]
      ),
    );
  }
}
