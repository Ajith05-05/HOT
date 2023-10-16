import 'package:flutter/material.dart';
import 'package:house_of_talent/screens/event_creation_screen.dart';
import 'package:house_of_talent/screens/talent_detail_screen.dart';

const List<String> list = <String>[
  'Categories',
  'T.V',
  'Influncer',
  'Music',
  'Cinematography'
];

const List<String> eventList = <String>[
  'Events',
  'Shop Opening',
  'Dance',
  'Product Shoot',
  'Hangout'
];

const List<String> talentList = <String>[
   'Arvind Swamy',
  'priyanka',
  'Pugazh',
  'Madan Gowri',
  'Sivaangi Krishnakumar',
  'Manimegalai',
  'Aranthangi Nisha',
  'shivani narayanan',
  'makapa',
  'Silambarasan',
  'sj surya',
  'Atharvaa',
  'Vijay Antony',
  'Suriya',
  'Dhruv Vikram',
  'vikram',
  'jayam ravi',
  'sivakarthikeyan'
];

class TalentsScreen extends StatefulWidget {
  const TalentsScreen({super.key});

  @override
  State<TalentsScreen> createState() => _TalentsScreenState();
}

class _TalentsScreenState extends State<TalentsScreen> {
  /// create a bottom drawer controller to control the drawer.
  bool _a = false;
  bool _b = false;
  bool _c = false;
  bool _d = false;
  bool _e = false;
  bool _f = false;
  bool _g = false;
  bool _h = false;
  bool _i = false;
  bool _j = false;
  bool _k = false;
  bool _l = false;
  bool _m = false;
  bool _n = false;
  bool _o = false;
  bool _p = false;

  String dropdownValue = list.first;
  String dropdownValueEvents = eventList.first;
  bool _bottomDrawer = false;

  /// return a bottom drawer widget.
  Widget bottomDetailsSheet() {
    if (_bottomDrawer == true) {
      return DraggableScrollableSheet(
        initialChildSize: .6,
        minChildSize: .1,
        maxChildSize: .9,
        builder: (BuildContext context, ScrollController scrollController) {
          return Container(
            color: Color.fromARGB(255, 59, 59, 59),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ListView(
                controller: scrollController,
                children: [
                  const SizedBox(
                    height: 20,
                  ),
                  const Text(
                    "Select Categories",
                    style: TextStyle(color: Colors.amber),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _a,
                          onChanged: (c) {
                            setState(() {
                              _a = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("Actors")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _b,
                          onChanged: (c) {
                            setState(() {
                              _b = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("T.V Artist")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _c,
                          onChanged: (c) {
                            setState(() {
                              _c = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("Influncers")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _d,
                          onChanged: (c) {
                            setState(() {
                              _d = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("Cinematographers")
                    ],
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                  const Text(
                    "Select Events",
                    style: TextStyle(color: Colors.amber),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _e,
                          onChanged: (c) {
                            setState(() {
                              _e = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("Shop Opening")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _f,
                          onChanged: (c) {
                            setState(() {
                              _f = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("Dance Event")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _g,
                          onChanged: (c) {
                            setState(() {
                              _g = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("Cake Cutting")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _h,
                          onChanged: (c) {
                            setState(() {
                              _h = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("Online Event")
                    ],
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                  const Text(
                    "Price Range For the Event",
                    style: TextStyle(color: Colors.amber),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _i,
                          onChanged: (c) {
                            setState(() {
                              _i = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("50000 - 70000")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _j,
                          onChanged: (c) {
                            setState(() {
                              _j = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("70000 - 120000")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _k,
                          onChanged: (c) {
                            setState(() {
                              _k = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("120000 - 170000")
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                          value: _l,
                          onChanged: (c) {
                            setState(() {
                              _l = c!;
                            });
                          }),
                      const SizedBox(
                        width: 10,
                      ),
                      const Text("More than 200000")
                    ],
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                  Container(
                    width: 82,
                    child: ElevatedButton(
                        onPressed: () {

                           showDialog(
                      context: context,
                      builder: (context) {
                        Future.delayed(Duration(seconds: 1), () {
                          Navigator.of(context).pop(true);
                          setState(() {
                            _bottomDrawer = false;
                          });
                        });
                        return  Container(
                                color: Colors.transparent,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                 ),
                                ),
                            );
                      });
  //                          showDialog(
  //                           context: context,
  //                           barrierDismissible: false,
  //                           builder: (context) {
  //                             return Container(
  //                               color: Colors.grey,
  //                               child: Center(
  //                                 child: CircularProgressIndicator(
  //                                   color: Colors.white,
  //                                 ),
  //                               ),
  //                             );
  //                           },
  //                         );
  //                         Future.delayed(Duration(milliseconds: 100), () {
  // // Do something
  //                         });

                          // setState(() {});
                        },
                        child: const Text('Apply')),
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                ],
              ),
            ),
          );
        },
      );
    } else {
      return const SizedBox();
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = false;
    var size = MediaQuery.of(context).size;

    /*24 is for notification bar on Android*/
    final double itemHeight = (size.height - kToolbarHeight - 150) / 2;
    final double itemWidth = size.width / 2;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(actions: [
        ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (ctx) => const EventCreationScreen()));
            },
            icon: const Icon(Icons.event),
            label: const Text('Create Event'))
      ], title: const Text('Talents')),
      body: Stack(children: [
        Container(
          // height: double.infinity,

          child: Column(
            children: <Widget>[
              const SizedBox(
                height: 10,
              ),
              Center(
                child: GestureDetector(
                  onTap: () {
                    showSearch(
                                            context: context,
                                            // delegate to customize the search bar
                                            delegate: CustomSearchDelegateA()
                                          );
                  },
                  child: Container(
                    decoration: const BoxDecoration(
                        color: Color.fromARGB(179, 207, 205, 205),
                        borderRadius: BorderRadius.all(Radius.circular(20))),
                    // color:
                    width: 320,
                    height: 45,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children:[ Align(alignment: Alignment.centerLeft, child: Icon(Icons.search)),
                    const SizedBox(width: 10,),
                    Text("Search Celebrities")]),
                    // child: SearchAnchor(
                    //     viewBackgroundColor:
                    //         Theme.of(context).colorScheme.onPrimary,
                    //     builder:
                    //         (BuildContext context, SearchController controller) {
                    //       return SearchBar(
                    //         //backgroundColor: MaterialStateColor,
                    //         backgroundColor:
                    //             const MaterialStatePropertyAll(Colors.grey),
                    //         controller: controller,
                    //         padding: const MaterialStatePropertyAll<EdgeInsets>(
                    //             EdgeInsets.symmetric(horizontal: 16.0)),
                    //         onTap: () {
                    //           controller.openView();
                    //         },
                    //         onChanged: (_) {
                    //           controller.openView();
                    //         },
                    //         leading: const Icon(Icons.search),
                    //       );
                    //     },
                    //     suggestionsBuilder:
                    //         (BuildContext context, SearchController controller) {
                    //       return List<ListTile>.generate(talentList.length,
                    //           (int index) {
                    //         String item = talentList[index];
                    //         return ListTile(
                    //           title: Text(item),
                    //           onTap: () {
                    //             setState(() {
                    //               controller.closeView(item);
                    //             });
                    //           },
                    //         );
                    //       });
                    //     }),
                  ),
                ),
              ),
              const SizedBox(
                height: 15,
              ),
              Row(children: [
                const SizedBox(
                  width: 20,
                ),
                GestureDetector(
                  onTap: () {
                    _bottomDrawer = true;
                    setState(() {});
                  },
                  child: Container(
                    color: Theme.of(context).colorScheme.onPrimary,
                    child: Icon(
                      Icons.filter_alt_outlined,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                      size: 36,
                    ),
                  ),
                ),
                const SizedBox(
                  width: 25,
                ),
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: Theme.of(context).colorScheme.onPrimary),
                  child: DropdownButton<String>(
                      alignment: Alignment.center,
                      //focusColor: Colors.red,
                      iconEnabledColor:
                          Theme.of(context).colorScheme.onSecondaryContainer,
                      icon: const Icon(Icons.arrow_drop_down_sharp),
                      elevation: 16,
                      style: const TextStyle(
                          color: Color.fromARGB(255, 234, 234, 235)),
                      underline: Container(
                        height: 0,
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                      ),
                      dropdownColor: Theme.of(context).colorScheme.onPrimary,
                      value: dropdownValue,
                      items: list.map<DropdownMenuItem<String>>((String value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (String? value) {




                        print(value);
                        dropdownValue = value!;
                        setState(() {
                          dropdownValue = value;
                        });
                        showDialog(
                      context: context,
                      builder: (context) {
                        Future.delayed(Duration(seconds: 1), () {
                          Navigator.of(context).pop(true);
                          // setState(() {
                          //   _bottomDrawer = false;
                          // });
                        });
                        return  Container(
                                color: Colors.transparent,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                 ),
                                ),
                            );
                      });
                      }),
                ),
                const SizedBox(
                  width: 15,
                ),
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: Theme.of(context).colorScheme.onPrimary),
                  child: DropdownButton<String>(
                      alignment: Alignment.center,
                      //focusColor: Colors.red,
                      iconEnabledColor:
                          Theme.of(context).colorScheme.onSecondaryContainer,
                      icon: const Icon(Icons.arrow_drop_down),
                      elevation: 16,
                      style: const TextStyle(
                          color: Color.fromARGB(255, 234, 234, 235)),
                      underline: Container(
                        height: 0,
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                      ),
                      dropdownColor: Theme.of(context).colorScheme.onPrimary,
                      value: dropdownValueEvents,
                      items: eventList
                          .map<DropdownMenuItem<String>>((String value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (String? value) {
                        print(value);
                        setState(() {
                          dropdownValueEvents = value!;
                        });
                         showDialog(
                      context: context,
                      builder: (context) {
                        Future.delayed(Duration(seconds: 1), () {
                          Navigator.of(context).pop(true);
                          // setState(() {
                          //   _bottomDrawer = false;
                          // });
                        });
                        return  Container(
                                color: Colors.transparent,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                 ),
                                ),
                            );
                      });
                      }),
                ),
              ]),
              const SizedBox(
                height: 15,
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: <Widget>[
                      // All your scroll views
                      GridView.count(
                        physics: const ScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: (itemWidth / itemHeight),
                        shrinkWrap: true,
                        children: List.generate(
                          talentList.length,
                          (index) {
                           String name = talentList[index];
                           //String imagePath = talentList[index];
                           print(name);
                              return SizedBox(
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          print(index);
                                         
                                          Navigator.of(context).push(
                                              MaterialPageRoute(
                                                  builder: (ctx) =>
                                                       TalentDetailScreen(talentName: name,)));
                                        },
                                        child: Container(
                                          decoration:  BoxDecoration(
                                            //color: Colors.red,
                                            image: DecorationImage(
                                              image: AssetImage(
                                                  'assets/images/$name.jpeg'),
                                              fit: BoxFit.cover,
                                            ),
                                            borderRadius: BorderRadius.all(
                                              Radius.circular(5),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 15,
                                    ),
                                    Text(
                                      name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge!
                                          .copyWith(
                                              color: Colors.white70,
                                              fontSize: 18),
                                    ),
                                    const SizedBox(
                                      height: 15,
                                    ),
                                  ],
                                ),
                              );
                            
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomDetailsSheet()
      ]),
    );
  }
}


class CustomSearchDelegateA extends SearchDelegate {
// Demo list to show querying
List<String> searchTerms = [
	'Arvind Swamy',
  'priyanka',
  'Pugazh',
  'Madan Gowri',
  'Sivaangi Krishnakumar',
  'Manimegalai',
  'Aranthangi Nisha',
  'shivani narayanan',
  'makapa',
  'Silambarasan',
  'sj surya',
  'Atharvaa',
  'Vijay Antony',
  'Suriya',
  'Dhruv Vikram',
  'vikram',
  'jayam ravi',
  'sivakarthikeyan'
];
	bool _isValueChecked = false;
// first overwrite to
// clear the search text
@override
List<Widget>? buildActions(BuildContext context) {
	return [
	IconButton(
		onPressed: () {
		query = '';
		},
		icon: Icon(Icons.clear),
	),
	];
}

// second overwrite to pop out of search menu
@override
Widget? buildLeading(BuildContext context) {
	return IconButton(
	onPressed: () {
		close(context, null);
	},
	icon: Icon(Icons.arrow_back),
	);
}

// third overwrite to show query result
@override
Widget buildResults(BuildContext context) {
	List<String> matchQuery = [];
	for (var fruit in searchTerms) {
	if (fruit.toLowerCase().contains(query.toLowerCase())) {
		matchQuery.add(fruit);
	}
	}
	return ListView.builder(
	itemCount: matchQuery.length,
	itemBuilder: (context, index) {
		var result = matchQuery[index];
		return ListTile(
		title: Text(result),
   
   
		);
	},
	);
}

// last overwrite to show the
// querying process at the runtime
@override
Widget buildSuggestions(BuildContext context) {
	List<String> matchQuery = [];
	for (var fruit in searchTerms) {
	if (fruit.toLowerCase().contains(query.toLowerCase())) {
		matchQuery.add(fruit);
	}
	}
	return ListView.builder(
	itemCount: matchQuery.length,
	itemBuilder: (context, index) {
		var result = matchQuery[index];
		return ListTile(
		title: Text(result),
    
		);
	},
	);
}
}