import 'package:flutter/material.dart';

class FilterSlider extends StatefulWidget {
  const FilterSlider(
      {super.key,
      required this.minimumValue,
      required this.maximumValue,
      required this.numberOfDivisions,
      required this.setFilterValues});

  final double minimumValue;
  final double maximumValue;
  final int numberOfDivisions;
  final void Function(int, int) setFilterValues;

  @override
  State<FilterSlider> createState() => _FilterSliderState();
}

class _FilterSliderState extends State<FilterSlider> {
  late RangeValues _currentRangeValues;
  double length = 0;

  final GlobalKey _sliderKey = GlobalKey();

  @override
  void initState() {
    _currentRangeValues = RangeValues(widget.minimumValue, widget.maximumValue);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        // alignment: Alignment.bottomCenter,
        children: [
          // Slider
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              // Customize the active track color
              activeTrackColor: Theme.of(context).colorScheme.secondary,
              // Customize the inactive track color
              inactiveTrackColor: Theme.of(context).shadowColor,
              // Customize the active dividers color
              // activeTickMarkColor: Colors.red,
              // // Customize the inactive dividers color
              inactiveTickMarkColor: Theme.of(context).colorScheme.onBackground,
              trackHeight: 16,
              tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 30),
              // Customize the overlay color
              overlayColor: Theme.of(context).colorScheme.secondary,
              // Customize the thumb shape
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 24),
              thumbColor: const Color.fromARGB(255, 146, 108, 21),

              /// HARD CODED
              // Customize the overlay shape
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
            ),
            child: RangeSlider(
              key: _sliderKey,
              min: widget.minimumValue,
              values: _currentRangeValues,
              max: widget.maximumValue,
              divisions: widget.numberOfDivisions,
              // inactiveColor: Colors.amber,
              labels: RangeLabels(
                _currentRangeValues.start.round().toString(),
                _currentRangeValues.end.round().toString(),
              ),
              onChanged: (RangeValues values) {
                widget.setFilterValues(
                    values.start.toInt(), values.end.toInt());
                setState(() {
                  _currentRangeValues = values;
                });
              },
            ),
          ),
          // Number line
          Container(
            // color: Colors.green,
            height: 20, // Adjust the height as needed
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: widget.numberOfDivisions + 1,
              itemBuilder: (context, index) {
                double additiveValue =
                    ((widget.maximumValue - widget.minimumValue) /
                            widget.numberOfDivisions) *
                        (index);

                double value = widget.minimumValue + additiveValue;

                BuildContext? sliderContext = _sliderKey.currentContext;
                if (sliderContext != null) {
                  length = MediaQuery.of(sliderContext).size.width;
                } else {
                  print("error");
                }
                return SizedBox(
                  width: length /
                      (widget.numberOfDivisions +
                          1), // Adjust the width as needed
                  child: Center(
                    child: Text(
                      formatNumber(value.toInt()),
                      style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onBackground),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String formatNumber(int number) {
    if (number >= 100000) {
      // Convert 6 or more digits into lakh form
      double lakhValue = number / 100000;
      return lakhValue.toStringAsFixed(2) + 'L';
    } else if (number >= 1000) {
      // Convert 4 and 5-digit numbers into k form
      double kValue = number / 1000;
      return kValue.toStringAsFixed(2) + 'K';
    } else {
      return number.toString();
    }
  }
}
