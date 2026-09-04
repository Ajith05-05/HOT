import 'package:flutter/material.dart';

class CustomMultiselectDropDown extends StatefulWidget {
  final Function(List<String>) selectedList;
  final List<String> listOfStrings;
  final int maximumSelections;

  const CustomMultiselectDropDown(
      {super.key,
      required this.listOfStrings,
      required this.selectedList,
      required this.maximumSelections});

  @override
  createState() {
    return _CustomMultiselectDropDownState();
  }
}

class _CustomMultiselectDropDownState extends State<CustomMultiselectDropDown> {
  List<String> listOfSelectedItems = [];
  String selectedText = "";

  String displayOptions(List<String> options) {
    String stringToReturn = "";

    options.forEach((element) {
      if (stringToReturn == "") {
        stringToReturn = element;
      } else {
        stringToReturn = stringToReturn + ", " + element;
      }
    });

    return stringToReturn;
  }

  @override
  Widget build(BuildContext context) {
    var size = MediaQuery.of(context).size;
    return Container(
      margin: const EdgeInsets.only(top: 10.0),
      decoration: BoxDecoration(border: Border.all(color: Colors.grey)),
      child: ExpansionTile(
        iconColor: Colors.grey,
        title: Text(
          listOfSelectedItems.isEmpty
              ? "Select"
              : displayOptions(listOfSelectedItems),
        ),
        children: <Widget>[
          ListView.builder(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            itemCount: widget.listOfStrings.length,
            itemBuilder: (BuildContext context, int index) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8.0),
                child: _ViewItem(
                    item: widget.listOfStrings[index],
                    selected: (val) {
                      selectedText = val;
                      if (listOfSelectedItems.contains(val)) {
                        listOfSelectedItems.remove(val);
                      } else {
                        if (listOfSelectedItems.length + 1 <=
                            widget.maximumSelections) {
                          listOfSelectedItems.add(val);
                        }
                      }
                      widget.selectedList(listOfSelectedItems);
                      setState(() {});
                    },
                    itemSelected: listOfSelectedItems
                        .contains(widget.listOfStrings[index])),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ViewItem extends StatelessWidget {
  String item;
  bool itemSelected;
  final Function(String) selected;

  _ViewItem(
      {required this.item, required this.itemSelected, required this.selected});

  @override
  Widget build(BuildContext context) {
    var size = MediaQuery.of(context).size;
    return Padding(
      padding:
          EdgeInsets.only(left: size.width * .032, right: size.width * .098),
      child: Row(
        children: [
          SizedBox(
            height: 24.0,
            width: 24.0,
            child: Checkbox(
              value: itemSelected,
              onChanged: (val) {
                selected(item);
              },
              activeColor: Colors.blue,
            ),
          ),
          SizedBox(
            width: size.width * .025,
          ),
          Text(
            item,
            style: const TextStyle(color: Colors.white),
            // style: GoogleFonts.poppins(
            //   textStyle: TextStyle(
            //     color: PrimeDentalColors.grey,
            //     fontWeight: FontWeight.w400,
            //     fontSize: 17.0,
            //   ),
            // ),
          ),
        ],
      ),
    );
  }
}
