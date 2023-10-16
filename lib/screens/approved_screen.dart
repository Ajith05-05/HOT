import 'package:flutter/material.dart';
import 'package:toggle_list/toggle_list.dart';

class ApprovedScreen extends StatefulWidget {
  const ApprovedScreen({super.key});

  @override
  State<ApprovedScreen> createState() => _ApprovedScreenState();
}

class _ApprovedScreenState extends State<ApprovedScreen> with TickerProviderStateMixin{
   late final TabController _tabController;

 @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

 @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }



  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        TabBar.secondary(
          
          controller: _tabController,
          tabs: const <Widget>[
        
            Tab(text: 'Payment Pending'),
            Tab(text: 'Order Confirmed'),
          ],
        ),
        Expanded(
          child: TabBarView(
            
            controller: _tabController,
            children:[
                Padding(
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
                    Row(
                      children: [
                          CircleAvatar(minRadius: 15, backgroundImage: AssetImage("assets/images/rupee.jpeg"),),
                          const SizedBox(width: 5,),
                          Text(" 76700",style: Theme.of(context).textTheme.titleMedium!.copyWith(
                            color: Theme.of(context).colorScheme.background,fontSize: 24
                          ),),
                           
                         
                      ],
                    ),
                     const SizedBox(height: 5,),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween ,
                      children: [Text("Total Celebrities - 2",style: Theme.of(context).textTheme.titleMedium!.copyWith(
                              color: Theme.of(context).colorScheme.background,fontSize: 18
                            ),),
                            ElevatedButton(onPressed: (){
                             showDialog(
                      context: context,
                      builder: (context) {
                        Future.delayed(Duration(seconds: 3), () {
                          Navigator.of(context).pop(true);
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
                      setState(() {
                         _tabController.animateTo((_tabController.index + 1) % 2);
                      });

                            }, child: Text("PAY NOW"))]
                    ),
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
                      height:20,
                    ),
                    Align(alignment: Alignment.center, child: Text('Order Summary',style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18,fontWeight: FontWeight.bold
                    ),)),
                    const SizedBox(
                      height: 20,
                    ),
                     Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      
                      children: [
                        Row(
                          children: [
                                Text("Celebrities Cost",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),),
                                const SizedBox(width: 5,),
                                GestureDetector(
                                  onTap: () {
                                     showDialog(
                      context: context,
                      builder: (context) {
                       
                        return  Container(

                                color: Colors.white,
                                child:
                                Column(
                                  children: [
                                    const SizedBox(height: 35,),
                                     Text("Celebrities Details",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    )),
                    const SizedBox(height: 20,),
                                          Row(
                                 mainAxisAlignment: MainAxisAlignment.spaceAround,
                                 
                                 children: [
                                   Text("Ajith",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),),
                                   Text("35000",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),)
                                 ],
                    ),
                    const SizedBox(height: 10,),
                                          Row(
                                 mainAxisAlignment: MainAxisAlignment.spaceAround,
                                 
                                 children: [
                                   Text("Vijay",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),),
                                   Text("30000",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),)
                                 ],
                    ),
                    Divider(color: Colors.black, endIndent: 10,indent: 10,thickness: 2),
                    const SizedBox(height: 20,),
                                          Row(
                                 mainAxisAlignment: MainAxisAlignment.spaceAround,
                                 
                                 children: [
                                   Text("Total",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),),
                                   Text("65000",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                                 color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),)
                                 ],
                    ),
                    const SizedBox(height: 55,),
                    ElevatedButton.icon(onPressed: (){
                      Navigator.of(context).pop(true);
                    }, icon: Icon(Icons.close), label: Text("Close"))
                                  ],
                                )
                                
                                 
                            );
                      });
                                  },
                                  child: Icon(Icons.info,color: Color.fromARGB(255, 28, 99, 156),))
                          ],
                        ),
                        
                        Text("65000",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),)
                      ],
                    ),
                    const SizedBox(
                      height: 8,
                    ),
                     Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      
                      children: [
                        Text("GST 18%",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),),
                        Text("11700",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),)
                      ],
                    ),
                    const SizedBox(
                      height: 8,
                    ),
                     Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      
                      children: [
                        Text("Grand Total",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),),
                        Text("76700",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 18
                    ),)
                      ],
                    ),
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
    ),
            
            
           
                Padding(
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
                    Center(child: Text("Payment Done",style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,fontSize: 24
                    ),),)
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
                    Align(alignment: Alignment.center, child: ElevatedButton(onPressed: (){}, child: const Text("Download Invoice"))),
                    const SizedBox(
                      height: 8,
                    ),
                    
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
      
      
       
        ),
    ),
            ],
          ),
        ),
      ],
    );;
  }
}