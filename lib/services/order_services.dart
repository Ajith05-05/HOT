import 'dart:convert';

import 'package:house_of_talent/config/api_end_points.dart';
import 'package:http/http.dart' as http;

// import 'package:house_of_talent/config/api_end_points.dart' as api_end_points;
import 'package:house_of_talent/config/primary_config_data.dart';

class OrderServices {
  ///
  /// Function to get all the orders of a given status and customerID
  ///
  /// [customerID] = current customer ID which is being referenced
  /// [status] = string that contains the status of all orders which are needed
  ///
  static Future<http.Response> getAllCustomerOrders(
      int customerID, List status) async {
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllCustomerEvents}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"customer_id": customerID, "system_label": status}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> talentOrders(int customerID, List status) async {
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.getAllCustomerEvents}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"talent_id": customerID, "system_label": status}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to get all the Statuses of orders
  ///
  static Future<http.Response> getAllOrderStatus() async {
    return http.post(
      Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.getOrderStatus}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {"find": {}}
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to get all the orders of a given status and customerID
  ///
  /// [customerID] = current customer ID which is being referenced
  /// [status] = string that contains the status of all orders which are needed
  ///
  static Future<http.Response> getAllTalentOrders(
      int talentID, String status) async {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.getAllOrders}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"talent_id": talentID}
          // "find": {"talent_id": talentID, "system_label": status}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> getAllPROrders(int orderId) async {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.getAllOrders}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"id": orderId}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Fetch all orders assigned to a specific PR by pr_details.id.
  static Future<http.Response> getAllPROrdersByPrId(int prId) async {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.getAllOrders}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"pr_details.id": prId}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static Future<http.Response> getOrderById(int orderId) async {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.getAllOrders}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "extras": {
          "find": {"id": orderId}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  static int getDataFromSequenceNumber(int sequence, List listToParse) {
    for (int i = 0; i < listToParse.length; i++) {
      if (listToParse[i]["sequence"] == sequence) {
        return i;
      }
    }
    return -1;
  }

  ///Function To Decline a request sent to PR from talent for an event
  static Future<http.Response> declineOrder({
    required int orderId,
    required String newStatus,
    required int prUserId, // Added to locate the correct PR user
  }) async {
    try {
      // Step 1: Fetch current PR user data
      final fetchResponse = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.customerDetails}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "extras": {
            "find": {
              "publicrelation_id": prUserId,
            }
          }
        }),
      );

      if (fetchResponse.statusCode != 200 && fetchResponse.statusCode != 201) {
        throw Exception("Failed to fetch PR user details");
      }

      final decoded = jsonDecode(fetchResponse.body);
      final dataList = decoded['result']['data'] as List;

      if (dataList.isEmpty) {
        throw Exception("PR user not found");
      }

      final prStatusList =
          List<Map<String, dynamic>>.from(dataList[0]['pr_status'] ?? []);

      // Step 2: Update the matching order's status
      final updatedPrStatus = prStatusList.map((entry) {
        if (entry['order_id'] == orderId) {
          return {
            "order_id": orderId,
            "status": newStatus,
          };
        }
        return entry;
      }).toList();

      // Step 3: Send the updated pr_status array
      final updateResponse = await http.post(
        Uri.parse(
            "${PrimaryConfigData.domainName}:${ApiEndPoints.customerUpdate}"),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          "domain_name": PrimaryConfigData.domainName,
          "user_id": PrimaryConfigData.userId,
          "payload": {
            "pr_status": updatedPrStatus,
          },
          "extras": {
            "find": {
              "publicrelation_id": prUserId,
            }
          }
        }),
      );

      return updateResponse;
    } catch (e) {
      print("Error declining order: $e");
      rethrow;
    }
  }

  static int getSequenceFromLabel(String customLabel, List listToParse) {
    for (int i = 0; i < listToParse.length; i++) {
      if (listToParse[i]["custom_label"] == customLabel) {
        return listToParse[i]["sequence"];
      }
    }
    return -1;
  }

  ///
  /// Function to update order from one status to another
  ///
  static Future<http.Response> updateOrderStatus(
    int orderID,
    String oldStatus,
    String oldSystemLabel,
    String newStatus,
    String newSystemLabel,
    int statusID,
  ) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "new_value": {
          "status_id": statusID,
          "status": newStatus,
          "system_label": newSystemLabel,
        },
        "old_value": {
          "status": oldStatus,
          "system_label": oldSystemLabel,
        }
      },
      "extras": {
        "find": {"id": orderID}
      }
    };
    print("Payload for updating order status:\n${jsonEncode(payload)}");
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode(payload),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  /// Function to update order from one status to another
  ///
  static Future<http.Response> updateOrder(int orderID, String notes) async {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode(<String, dynamic>{
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {
          "new_value": {"notes": notes},
          "old_value": {"notes": ''}
        },
        "extras": {
          "find": {"id": orderID}
        }
      }),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Customer reviews talent after an event (`customer_review` string map).
  static Future<http.Response> updateCustomerReview(
    int orderID,
    Map<String, String> customerReview,
  ) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "new_value": {
          "customer_review": customerReview,
        },
        "old_value": {},
      },
      "extras": {
        "find": {"id": orderID}
      }
    };
    print("Payload for updating customer review:\n${jsonEncode(payload)}");
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode(payload),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Saves the talent's customer review on the order (`review_customer_talet`).
  static Future<http.Response> updateOrderCustomerReview(
    int orderID,
    Map<String, dynamic> reviewCustomerTalent,
  ) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "new_value": {
          "review_customer_talet": reviewCustomerTalent,
          "status_id": 6,
          "status": "Evenet Completed",
          "system_label": "Evenet Completed",
        },
        "old_value": {},
      },
      "extras": {
        "find": {"id": orderID}
      }
    };
    print("Payload for updating customer review:\n${jsonEncode(payload)}");
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode(payload),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Talent reschedules an event date (`rescheduled_event`).
  static Future<http.Response> updateOrderReschedule({
    required int orderID,
    required Map<String, dynamic> rescheduledEvent,
    required Map<String, dynamic> oldValue,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "new_value": {
          "rescheduled_event": rescheduledEvent,
        },
        "old_value": oldValue,
      },
      "extras": {
        "find": {"id": orderID}
      }
    };
    print("Payload for rescheduling event:\n${jsonEncode(payload)}");
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode(payload),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  /// Customer accepts or declines a pending reschedule request.
  static Future<http.Response> respondToReschedule({
    required int orderID,
    required Map<String, dynamic> newValue,
    required Map<String, dynamic> oldValue,
  }) async {
    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {
        "new_value": newValue,
        "old_value": oldValue,
      },
      "extras": {
        "find": {"id": orderID}
      }
    };
    print("Payload for reschedule response:\n${jsonEncode(payload)}");
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode(payload),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  }

  ///
  ///Function to update order price
  ///
  static Future<http.Response> updateOrderDiscount(
    int orderID,
    int newPrice, {
    bool paymentInitiated = false,
  }) {
    final newValue = <String, dynamic>{
      "talent_price": newPrice,
    };

    if (paymentInitiated) {
      newValue["payment_initiated"] = true;
    }

    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode({
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {
          "new_value": newValue,
          "old_value": {},
        },
        "extras": {
          "find": {"id": orderID}
        }
      }),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );
  }

  static Future<http.Response> updatePROrder(
    int orderID,
    int prId, {
    List<Map<String, dynamic>> existingPrDetails = const [],
  }) {
    final prDetails = existingPrDetails
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    final existingIndex = prDetails.indexWhere(
      (entry) => entry['id'].toString() == prId.toString(),
    );
    final request = {'id': prId, 'status': 'requested'};
    if (existingIndex >= 0) {
      prDetails[existingIndex] = request;
    } else {
      prDetails.add(request);
    }

    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode({
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {
          "new_value": {
            "pr_details": prDetails,
          },
          "old_value": {},
        },
        "extras": {
          "find": {"id": orderID}
        }
      }),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );
  }

  static Future<http.Response> updatePROrderStatus(
    int orderID,
    int prId,
    String status, {
    List<Map<String, dynamic>> existingPrDetails = const [],
  }) {
    final prDetails = existingPrDetails
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    final existingIndex = prDetails.indexWhere(
      (entry) => entry['id'].toString() == prId.toString(),
    );
    final update = {'id': prId, 'status': status};
    if (existingIndex >= 0) {
      prDetails[existingIndex] = update;
    } else {
      prDetails.add(update);
    }

    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode({
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {
          "new_value": {
            "pr_details": prDetails,
          },
          "old_value": {},
        },
        "extras": {
          "find": {"id": orderID}
        }
      }),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );
  }

  static Future<http.Response> updatePROrderforChat(
    int orderID,
    bool allowPrChat, {
    bool? previousAllowPrChat,
  }) {
    return http.post(
      Uri.parse("${PrimaryConfigData.domainName}:${ApiEndPoints.updateOrder}"),
      body: jsonEncode({
        "domain_name": PrimaryConfigData.domainName,
        "user_id": PrimaryConfigData.userId,
        "payload": {
          "new_value": {
            "allow_pr_chat": allowPrChat,
          },
          "old_value": previousAllowPrChat == null
              ? {}
              : {
                  "allow_pr_chat": previousAllowPrChat,
                },
        },
        "extras": {
          "find": {"id": orderID}
        }
      }),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
    );
  }
}
