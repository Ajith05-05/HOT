import 'package:flutter/material.dart';
import 'package:toggle_list/toggle_list.dart';

class RequestedScreen extends StatefulWidget {
  const RequestedScreen({super.key});

  @override
  State<RequestedScreen> createState() => _RequestedScreenState();
}

class _RequestedScreenState extends State<RequestedScreen> {

void _expansionChangedCallback(int index, bool newValue) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Changed expansion status of item  no.${index + 1} to ${newValue ? "expanded" : "shrunk"}.',
        ),
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    return   Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: ToggleList(
        
          divider: const SizedBox(height: 10),
          toggleAnimationDuration: const Duration(milliseconds: 400),
          scrollPosition: AutoScrollPosition.begin,
          trailing: const Padding(
            padding: EdgeInsets.all(10),
            child: Icon(Icons.expand_more),
          ),
          children: List.generate(
            1,
            (index) => ToggleListItem(
              
              leading: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.event),
              ),
              title: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ecbee Inarguation : order-hot-00$index',
                      style: Theme.of(context)
                          .textTheme
                          .displayMedium!
                          .copyWith(color: Color.fromARGB(255, 245, 244, 244),fontSize: 20),
                    ),
                    Text(
                      '2023-10-18',
                      style: Theme.of(context).textTheme.displayMedium!.copyWith(
                        color: Color.fromARGB(255, 214, 213, 213),fontSize: 18
                      ),
                    ),
                    const SizedBox(height: 10,),
                   
                  ],
                ),
              ),
              divider:  Divider(
                color: Theme.of(context).colorScheme.background,
                height: 2,
                thickness: 2,
              ),
              content: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  borderRadius:  BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                  color:Colors.grey,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Event Type : Shop Opening',
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 14
                    ),
                    ),
                    const SizedBox(
                      height: 8,
                    ),
                    Text(
                      'Event Date : 2023-10-23',
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 14
                    ),
                    ),
                    const SizedBox(
                      height: 8,
                    ),
                    Text("Price Range : 25000 - 55000",style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 14
                    ),),
                    const SizedBox(
                      height: 8,
                    ),
                    Align(alignment: Alignment.center, child: Text('Celebrity are',style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18,fontWeight: FontWeight.bold
                    ),)),
                    const SizedBox(
                      height: 8,
                    ),
                    Text("Ajith",style: Theme.of(context).textTheme.titleLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onSecondaryContainer
                    ),),
                    const SizedBox(
                      height: 8,
                    ),
                    Text("Vijay",style: Theme.of(context).textTheme.titleLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onSecondaryContainer
                    ),),
                  const SizedBox(
                      height: 8,
                    ),
                    const Divider(
                      color: Colors.black,
                      height: 2,
                      thickness: 2,
                    ),
                    ButtonBar(
                      alignment: MainAxisAlignment.spaceAround,
                      buttonHeight: 32.0,
                      buttonMinWidth: 90.0,
                      children: [
                        TextButton(
                          onPressed: () {},
                          child: Column(
                            children:  [
                              Icon(Icons.edit,color: Theme.of(context).colorScheme.onPrimary),
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: 2.0),
                              ),
                              Text('Edit Event',style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                color: Theme.of(context).colorScheme.onPrimary,fontWeight: FontWeight.bold
                              ),),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: Column(
                            children:  [
                              Icon(Icons.cancel,color: Theme.of(context).colorScheme.onPrimary),
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: 2.0),
                              ),
                              Text('Cancel',style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                color: Theme.of(context).colorScheme.onPrimary,fontWeight: FontWeight.bold
                              ),),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: Column(
                            children:  [
                              Icon(Icons.help,color: Theme.of(context).colorScheme.onPrimary),
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: 2.0),
                              ),
                              Text('Help',style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                color: Theme.of(context).colorScheme.onPrimary,fontWeight: FontWeight.bold
                              ),),
                            ],
                          ),
                        ),
                       
                      ],
                    )
                  ],
                ),
              ),
              //onExpansionChanged: _expansionChangedCallback,
              headerDecoration:  BoxDecoration(
                color: Color.fromARGB(255, 153, 153, 152),
                borderRadius: BorderRadius.all(Radius.circular(20)),
              ),
              expandedHeaderDecoration:  BoxDecoration(
                color: Color.fromARGB(255, 179, 134, 2),
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
            ),
          ),
      
      
        // const SizedBox(height: 20,),
        // Container(
        //   height: 150,
        //   width: double.infinity,
        //   child:  Card(
        //     margin: const EdgeInsetsDirectional.symmetric(horizontal: 12,vertical: 6),
        //     borderOnForeground: true,
        //     //color: Color.fromARGB(255, 197, 224, 221),
        //     color: Colors.grey,
        //      child:  Padding(
        //       padding: EdgeInsets.symmetric(horizontal: 25,vertical: 10),
        //        child: Column(
        //         mainAxisAlignment: MainAxisAlignment.start,
        //         crossAxisAlignment: CrossAxisAlignment.start,
        //         children: [
                  
        //               Text("Order Number - ORDER-HOT-001",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
        //                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 20
        //               ),),
        //                SizedBox(height: 5,),
        //               Text("Order Date - 05-10-2023",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
        //                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 20)),
        //                SizedBox(height: 5,),
        //               Text("Event Name - Ecbee Inarguation",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
        //                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 20)),
        //                SizedBox(height: 5,),
        //               Text("Event Date - 15-10-2023",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
        //                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 20)),
                   
                  
        //         ],
        //        ),
        //      ),
        //   ),
        // )
        ),
    );
  }
}