import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:house_of_talent/screens/status_screen.dart';
import 'package:syncfusion_flutter_sliders/sliders.dart';
import 'package:range_slider_flutter/range_slider_flutter.dart';

const List<String> list = <String>[
  'Choose Event',
  'Shop Opening',
  'Dance',
  'Product Shoot',
  'Hangout'
];

class EventCreationScreen extends StatefulWidget {
  const EventCreationScreen({super.key});

  @override
  State<EventCreationScreen> createState() => _EventCreationScreenState();
}

class _EventCreationScreenState extends State<EventCreationScreen> {
  bool _isCheckedRibbion = true;
  bool _isCheckedLightining = true;
  bool _isCheckedBooth = false;
  bool _isCheckedProduct = false;
  bool _isCheckedPress = false;
  bool _isCheckedSpeech = false;
  String dropdownValue = list.first;
  RangeValues _currentRangeValues = const RangeValues(2000, 8000);
  TextEditingController dateInputController = TextEditingController();
  bool _bottomDrawer = false;
  bool _showCelebrity = false;
  bool _celebrityAdded = false;
  TextEditingController _textController = TextEditingController();
  bool _validate = true;
  bool _validateDate = true;
  bool _dropDownValidate = true;
  bool _showFormPriceAndButton = false;
  SfRangeValues _values = SfRangeValues(40.0, 80.0);
  double _lowerValue = 1000;
  double _upperValue = 10000;

  bool _openModal() {
    showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Information'),
        content: Text(
          'Your event choice will alter the price range and celebrity',
          style: Theme.of(context).textTheme.bodyLarge!.copyWith(
              color: Theme.of(context).colorScheme.onPrimary, fontSize: 18),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, 'Dont Change'),
            child: const Text('Dont Change',
                style: TextStyle(
                  color: Colors.red,
                )),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'Change'),
            child: const Text('Change', style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );

    return true;
  }

  void _openModalCele() {
    showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Warning'),
        content: Text(
          'Add the celebrity for the event,By Clicking ADD CELEBRITY button',
          style: Theme.of(context).textTheme.bodyLarge!.copyWith(
              color: Theme.of(context).colorScheme.onPrimary, fontSize: 18),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, 'ok'),
            child: const Text('ok',
                style: TextStyle(
                  color: Colors.green,
                )),
          ),
        ],
      ),
    );
  }

  createEvent() {
    if (dropdownValue == 'Choose Event') {
      _dropDownValidate = false;
      setState(() {});
      return;
    } else {
      _dropDownValidate = true;
      setState(() {});
    }

    if (_textController.text.isEmpty) {
      _validate = false;
      setState(() {});
      return;
    } else {
      _validate = true;
      setState(() {});
    }

    if (dateInputController.text.isEmpty) {
      _validateDate = false;
      setState(() {});
      return;
    } else {
      _validateDate = true;
      _showFormPriceAndButton = true;
      setState(() {});
    }

    if (_celebrityAdded == true) {
      setState(() {
        Fluttertoast.showToast(
            msg: "Event Created Scussefully",
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.TOP_RIGHT,
            timeInSecForIosWeb: 1,
            backgroundColor: Colors.amber,
            textColor: Colors.white,
            fontSize: 16.0);
      });
      Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => const StatusScreen()));
    } else {
      _openModalCele();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(8.0),
        child: ElevatedButton(
          style: const ButtonStyle(
            backgroundColor:
                MaterialStatePropertyAll(Color.fromARGB(255, 243, 199, 67)),
            foregroundColor: MaterialStatePropertyAll(Colors.black),
            //textStyle: MaterialStatePropertyAll(M)
          ),
          onPressed: () {
            createEvent();
          },
          //color: Colors.blue,
          //textColor: Colors.white,
          child: const Text(
            'Create Event',
            style: TextStyle(fontSize: 22),
          ),
        ),
      ),
      appBar: AppBar(
        actions: [GestureDetector(onTap: () {}, child: Icon(Icons.list))],
        title: const Text(
          'Events',
          textAlign: TextAlign.center,
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Container(
              child: Column(
                children: [
                  Container(
                      //color: Colors.grey,
                      child: Center(
                    child: Column(
                      children: [
                        const Text("Fill The Form"),
                        const SizedBox(
                          height: 15,
                        ),
                        Container(
                          width: 280,
                          height: 55,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(25),
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                          child: DropdownButton<String>(
                              alignment: Alignment.center,
                              //focusColor: Colors.red,
                              iconEnabledColor: Theme.of(context)
                                  .colorScheme
                                  .onSecondaryContainer,
                              icon: const Icon(Icons.arrow_drop_down),
                              elevation: 16,
                              style: const TextStyle(
                                  color: Color.fromARGB(255, 234, 234, 235)),
                              underline: Container(
                                height: 0,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSecondaryContainer,
                              ),
                              dropdownColor:
                                  Theme.of(context).colorScheme.onPrimary,
                              value: dropdownValue,
                              items: list.map<DropdownMenuItem<String>>(
                                  (String value) {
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
                              }),
                        ),
                        _dropDownValidate
                            ? const SizedBox(
                                height: 20,
                              )
                            : const SizedBox(
                                height: 3,
                              ),
                        _dropDownValidate
                            ? const SizedBox(
                                width: 1,
                              )
                            : const Text(
                                "Choose one event",
                                style: TextStyle(color: Colors.red),
                              ),
                        _dropDownValidate
                            ? const SizedBox(
                                width: 1,
                              )
                            : const SizedBox(
                                height: 20,
                              ),
                        Container(
                          width: 280,
                          child: TextField(
                            controller: _textController,
                            decoration: InputDecoration(
                                label: const Text("Enter Event Name"),
                                errorText:
                                    _validate ? null : 'event name is must',
                                border: const OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.all(Radius.circular(25)))),
                          ),
                        ),
                        const SizedBox(
                          height: 20,
                        ),
                        Container(
                          width: 280,
                          child: TextField(
                            decoration: InputDecoration(
                                errorText:
                                    _validateDate ? null : 'event date is must',
                                label: const Text("Enter Event Date"),
                                border: const OutlineInputBorder(
                                    borderRadius:
                                        BorderRadius.all(Radius.circular(25)))),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall!
                                .copyWith(
                                    color:
                                        Theme.of(context).colorScheme.secondary,
                                    fontSize: 16),
                            // validator: (value) {
                            //   if (value!.isEmpty) {
                            //     return 'Please enter your birth date';
                            //   }
                            //   return null;
                            // },
                            controller: dateInputController,
                            readOnly: true,
                            onTap: () async {
                              DateTime? pickedDate = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.now(),
                                  firstDate: DateTime(1910),
                                  lastDate: DateTime.now());

                              if (pickedDate != null) {
                                dateInputController.text =
                                    ((pickedDate.toString()).split(' ')[0]);
                                //_formKey.currentState!.validate();
                              }
                              _showFormPriceAndButton = true;
                              setState(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                  )),
                  const SizedBox(
                    height: 35,
                  ),

                  _showFormPriceAndButton
                      ? Container(
                          color: const Color.fromARGB(255, 122, 122, 122),
                          //height: 900,
                          width: MediaQuery.of(context).size.height * 0.35,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Column(children: [
                              Row(
                                children: [
                                  Checkbox(
                                      checkColor: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                      value: _isCheckedRibbion,
                                      onChanged: (value) {
                                        if (_celebrityAdded == true) {
                                          bool doChanges = _openModal();
                                          if (doChanges == true) {
                                            setState(() {
                                              _isCheckedRibbion = value!;
                                            });
                                          }
                                        } else {
                                          setState(() {
                                            _isCheckedRibbion = value!;
                                          });
                                        }
                                      }),
                                  const SizedBox(
                                    width: 20,
                                  ),
                                  const Text("Ribbion Cutting"),
                                ],
                              ),
                              Row(
                                children: [
                                  Checkbox(
                                      value: _isCheckedLightining,
                                      onChanged: (value) {
                                        if (_celebrityAdded == true) {
                                          bool doChanges = _openModal();
                                          if (doChanges == true) {
                                            setState(() {
                                              _isCheckedLightining = value!;
                                            });
                                          }
                                        } else {
                                          setState(() {
                                            _isCheckedLightining = value!;
                                          });
                                        }
                                      }),
                                  const SizedBox(
                                    width: 20,
                                  ),
                                  const Text("Lighting Ceremony"),
                                ],
                              ),
                              Row(
                                children: [
                                  Checkbox(
                                      value: _isCheckedBooth,
                                      onChanged: (value) {
                                        if (_celebrityAdded == true) {
                                          bool doChanges = _openModal();
                                          if (doChanges == true) {
                                            setState(() {
                                              _isCheckedBooth = value!;
                                            });
                                          }
                                        } else {
                                          setState(() {
                                            _isCheckedBooth = value!;
                                          });
                                        }
                                      }),
                                  const SizedBox(
                                    width: 20,
                                  ),
                                  const Text("Photo Booth"),
                                ],
                              ),
                              Row(
                                children: [
                                  Checkbox(
                                      value: _isCheckedProduct,
                                      onChanged: (value) {
                                        if (_celebrityAdded == true) {
                                          bool doChanges = _openModal();
                                          if (doChanges == true) {
                                            setState(() {
                                              _isCheckedProduct = value!;
                                            });
                                          }
                                        } else {
                                          setState(() {
                                            _isCheckedProduct = value!;
                                          });
                                        }
                                      }),
                                  const SizedBox(
                                    width: 20,
                                  ),
                                  const Text("Product Shoot"),
                                ],
                              ),
                              Row(
                                children: [
                                  Checkbox(
                                      value: _isCheckedPress,
                                      onChanged: (value) {
                                        if (_celebrityAdded == true) {
                                          bool doChanges = _openModal();
                                          if (doChanges == true) {
                                            setState(() {
                                              _isCheckedPress = value!;
                                            });
                                          }
                                        } else {
                                          setState(() {
                                            _isCheckedPress = value!;
                                          });
                                        }
                                      }),
                                  const SizedBox(
                                    width: 20,
                                  ),
                                  const Text("Press Ad"),
                                ],
                              ),
                              Row(
                                children: [
                                  Checkbox(
                                      value: _isCheckedSpeech,
                                      onChanged: (value) {
                                        if (_celebrityAdded == true) {
                                          bool doChanges = _openModal();
                                          if (doChanges == true) {
                                            setState(() {
                                              _isCheckedSpeech = value!;
                                            });
                                          }
                                        } else {
                                          setState(() {
                                            _isCheckedSpeech = value!;
                                          });
                                        }
                                      }),
                                  const SizedBox(
                                    width: 20,
                                  ),
                                  const Text("Speech"),
                                ],
                              ),
                            ]),
                          ),
                        )
                      : const SizedBox(
                          width: 1,
                        ),
                  const SizedBox(
                    height: 40,
                  ),

                  _showFormPriceAndButton
                      ? const Text("Price range of celebrities ")
                      : const SizedBox(
                          width: 1,
                        ),
                  const SizedBox(
                    height: 30,
                  ),
                  _showFormPriceAndButton

                     ?  RangeSliderFlutter(
            // key: Key('3343'),
            values: [_lowerValue, _upperValue],
            rangeSlider: true,
            lockDistance: 10000,
            textColor: Colors.black,
            textPositionBottom: -22,
            tooltip: RangeSliderFlutterTooltip(
              alwaysShowTooltip: true,
            ),
            max: 20000,
            textPositionTop: -100,
            handlerHeight: 35,
            trackBar:RangeSliderFlutterTrackBar(
              activeTrackBarHeight: 10,
              inactiveTrackBarHeight: 5,
              activeTrackBar: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Color.fromARGB(255, 231, 197, 96),
              ),
              inactiveTrackBar: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.grey,
              ),
            ),

            min: 0,
            fontSize: 15,
            textBackgroundColor: const Color.fromARGB(255, 231, 197, 96),
            onDragging: (handlerIndex, lowerValue, upperValue) {
              _lowerValue = lowerValue;
              _upperValue = upperValue;
              setState(() {});
            },
          )
                      // ? SfRangeSlider(

                      //   inactiveColor: Colors.blue,
                      //   activeColor: Colors.red,
                      //         min: 10.0,
                      //         max: 100.0,
                      //         values: _values,
                      //         interval: 20,
                      //         showTicks: true,
                      //         showLabels: true,
                      //         enableTooltip: true,
                      //         minorTicksPerInterval: 1,
                      //         onChanged: (SfRangeValues values){
                      //           setState(() {
                      //             _values = values;
                      //           });
                      //         },
                      //       )
                      // RangeSlider(

                      //   overlayColor:  MaterialStatePropertyAll(Theme.of(context).colorScheme.onSecondaryContainer),
                      //   max: 10000,
                      //   min: 1000,
                      //   divisions: 5,
                      //   onChangeEnd: (RangeValues endValues) {

                      //   },
                      //  onChangeStart: (RangeValues startValues) {

                      //   },
                      //   activeColor: Colors.amber,
                      //   inactiveColor: Theme.of(context).colorScheme.onSecondaryContainer,
                      //   labels: RangeLabels(
                      //     _currentRangeValues.start.round().toString(),
                      //     _currentRangeValues.end.round().toString(),
                      //   ),
                      //   values: _currentRangeValues, onChanged: (RangeValues values) {
                      //       setState(() {
                      //         _currentRangeValues = values;
                      //       });
                      //     },)
                      : const SizedBox(
                          width: 1,
                        ),
                  const SizedBox(
                    height: 5,
                  ),
                  _showFormPriceAndButton
                      ? Text(
                          "Note : Adjusting the price range may alter celebrity list",
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall!
                              .copyWith(
                                  color: Colors.red.shade200, fontSize: 10),
                        )
                      : const SizedBox(
                          width: 1,
                        ),
                  const SizedBox(
                    height: 50,
                  ),
                  _showCelebrity
                      ? const Text(
                          "ADDED CELEBRITIES FOR THE EVENT",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        )
                      : const SizedBox(
                          width: 1,
                        ),
                  _showCelebrity
                      ? const SizedBox(
                          height: 20,
                        )
                      : const SizedBox(
                          width: 1,
                        ),

                  _showCelebrity
                      ? Dismissible(
                          key: const Key("a"),
                          background: Container(
                            color: Colors.red,
                          ),
                          secondaryBackground: Container(
                            color: Colors.red,
                          ),
                          child: Card(
                            color: Theme.of(context).colorScheme.onPrimary,
                            elevation: 2,
                            shadowColor: Colors.white,
                            //surfaceTintColor: Colors.white,
                            child: ListTile(
                              leading: const CircleAvatar(
                                  backgroundImage:
                                      AssetImage("assets/images/vijay5.jpeg")),
                              title: Text('Thalapathy Vijay',
                                  style: _isCheckedSpeech
                                      ? const TextStyle(
                                          decoration:
                                              TextDecoration.lineThrough,
                                          color: Colors.white,
                                          decorationThickness: 3,
                                          decorationColor: Colors.red)
                                      : const TextStyle()),
                              subtitle: Text('Super star in kollywood',
                                  style: _isCheckedSpeech
                                      ? const TextStyle(
                                          decoration:
                                              TextDecoration.lineThrough,
                                          color: Colors.white,
                                          decorationThickness: 3,
                                          decorationColor: Colors.red)
                                      : const TextStyle()),
                              trailing: const Icon(Icons.delete),
                            ),
                          ),
                        )
                      : const SizedBox(
                          width: 1,
                        ),
                  _showCelebrity
                      ? Dismissible(
                          key: const Key("b"),
                          child: Card(
                            color: Theme.of(context).colorScheme.onPrimary,
                            elevation: 2,
                            shadowColor: Colors.white,
                            //surfaceTintColor: Colors.white,
                            child: ListTile(
                              //tileColor: Theme.of(context).colorScheme.onPrimary,
                              //horizontalTitleGap: 45,

                              leading: const CircleAvatar(
                                  backgroundImage:
                                      AssetImage("assets/images/ajith.jpeg")),
                              title: const Text('Ajith Kumar'),
                              subtitle: const Text('Multi Talent person'),
                              trailing: const Icon(Icons.delete),
                            ),
                          ),
                        )
                      : SizedBox(
                          width: 1,
                        ),
                  const SizedBox(
                    height: 20,
                  ),

                  _showFormPriceAndButton
                      ? ElevatedButton(
                          onPressed: () {
                            _showCelebrity = true;
                            _celebrityAdded = true;
                            showSearch(
                                context: context,
                                // delegate to customize the search bar
                                delegate: CustomSearchDelegate());
                          },
                          child: const Text('ADD CELEBRITY'))
                      : const SizedBox(
                          width: 1,
                        ),
                  const SizedBox(
                    height: 20,
                  ),

                  // ElevatedButton(onPressed: (){}, child: const Text('ADD CELEBRITY')),
                  // const SizedBox(
                  //   height: 20,
                  // ),
                ],
              ),
            ),
          ),
          //bottomDetailsSheet()
        ],
      ),
    );
  }
}

class CustomSearchDelegate extends SearchDelegate {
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
          trailing: CircleAvatar(
              backgroundImage: AssetImage("assets/images/vijay4.jpeg")),
          leading: Checkbox(
            value: _isValueChecked,
            onChanged: (value) {
              _isValueChecked = value!;
            },
          ),
        );
      },
    );
  }
}
