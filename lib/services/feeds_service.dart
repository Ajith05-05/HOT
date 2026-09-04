import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:house_of_talent/config/api_end_points.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

class UploadPostService {
  static Future<http.Response> uploadPost({
    required int talentId,
    required String talentName,
    required String talentImage,
    required String caption,
    required List<String> categoryNames,
    required List<String> imageUrls,
  }) async {
    final uri = Uri.parse(
      "${PrimaryConfigData.domainName}:${ApiEndPoints.createPosts}",
    );

    final firstImageUrl = imageUrls.isNotEmpty ? imageUrls.first : '';
    final isVideo = imageUrls.any(
      (url) => url.endsWith('.mp4') || url.endsWith('.mov'),
    );

    final postPayload = {
      "feeds_creation": {
        "talent_id": talentId,
        "talent_name": talentName,
        "talent_image": talentImage,
        "caption": caption,
        "categories": categoryNames,
        "image_urls": imageUrls,
        "image_url": firstImageUrl,
        "media_type": isVideo ? "video" : "image",
        "timestamp": DateTime.now().toIso8601String(),
      }
    };

    final body = jsonEncode({
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": postPayload,
    });

    final headers = {
      'Content-Type': 'application/json; charset=UTF-8',
    };

    return await http.post(uri, body: body, headers: headers);
  }
}

class DeletePostService {
  static Future<http.Response> deletePost({
    required int postId,
  }) async {
    final uri = Uri.parse(
      "${PrimaryConfigData.domainName}:${ApiEndPoints.deletePosts}",
    );

    final body = jsonEncode({
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "payload": {},
      "extras": {
        "find": {"id": postId}
      }
    });

    final headers = {
      'Content-Type': 'application/json; charset=UTF-8',
    };

    return await http.post(uri, body: body, headers: headers);
  }
}

class GetAllPostsService {
  static Future<http.Response> getAllPosts({
    int limit = 10,
    int pageSize = 1,
    String sortingField = 'id',
    int sortingOrder = -1,
  }) async {
    final uri = Uri.parse(
      "${PrimaryConfigData.domainName}:${ApiEndPoints.getallPosts}",
    );

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {},
        "pagination": true,
        "paginationDetails": {
          "limit": limit,
          "pageSize": pageSize,
        },
        "sorting": true,
        "sortingDetails": {
          sortingField: sortingOrder,
        }
      }
    };

    final headers = {
      'Content-Type': 'application/json; charset=UTF-8',
    };

    return await http.post(uri, body: jsonEncode(payload), headers: headers);
  }

  static Future<http.Response> getPostById({
    required int postId,
  }) async {
    final uri = Uri.parse(
      "${PrimaryConfigData.domainName}:${ApiEndPoints.getallPosts}",
    );

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": postId},
      }
    };

    final headers = {
      'Content-Type': 'application/json; charset=UTF-8',
    };

    return await http.post(uri, body: jsonEncode(payload), headers: headers);
  }
}

class FeedsInteractionService {
  static Future<http.Response> updatePostLikes({
    required Map<String, dynamic> postData,
    required dynamic postId,
    required int userId,
    required int updatedLikesCount,
    required List<int> updatedLikedByList,
  }) async {
    final uri = Uri.parse(
      "${PrimaryConfigData.domainName}:${ApiEndPoints.updatePosts}",
    );

    postData["likes"] = updatedLikesCount;
    postData["liked_by"] = updatedLikedByList;

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": postId}
      },
      "payload": {
        "feeds_updation": postData,
      }
    };

    final headers = {
      'Content-Type': 'application/json; charset=UTF-8',
    };

    print('Updated Likes Count: $updatedLikesCount');
    print('Updated Liked By List: $updatedLikedByList');

    return await http.post(uri, body: jsonEncode(payload), headers: headers);
  }

  static Future<Map<String, dynamic>?> getPostById(int postId) async {
    final uri = Uri.parse(
        "${PrimaryConfigData.domainName}:${ApiEndPoints.getallPosts}");

    final payload = {
      "domain_name": PrimaryConfigData.domainName,
      "user_id": PrimaryConfigData.userId,
      "extras": {
        "find": {"id": postId},
        "pagination": false,
      }
    };

    final headers = {
      'Content-Type': 'application/json; charset=UTF-8',
    };

    final response =
        await http.post(uri, body: jsonEncode(payload), headers: headers);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final json = jsonDecode(response.body);
      final data = json['result']['data'] as List<dynamic>;
      if (data.isNotEmpty) {
        return data.first as Map<String, dynamic>;
      }
    }

    return null;
  }

  static Future<http.Response?> updatePostComments({
    required Map<String, dynamic> postData,
    required int userId,
  }) async {
    try {
      final uri = Uri.parse(
          "${PrimaryConfigData.domainName}:${ApiEndPoints.updatePosts}");

      final payload = {
        "domain_name": PrimaryConfigData.domainName,
        "user_id": userId,
        "extras": {
          "find": {"id": postData["id"]},
        },
        "payload": {
          "feeds_updation": postData,
        }
      };

      final headers = {
        'Content-Type': 'application/json; charset=UTF-8',
      };

      print('========================================');
      print('UPDATE POST COMMENTS API CALL:');
      print('URL: $uri');
      print('Post ID: ${postData["id"]}');
      print('User ID: $userId');
      if (postData["comments"] != null) {
        print('Comments Count: ${(postData["comments"] as List).length}');
        print('Comments: ${postData["comments"]}');
      }
      print('Payload: ${jsonEncode(payload)}');
      print('========================================');

      final response = await http.post(
        uri,
        body: jsonEncode(payload),
        headers: headers,
      );

      print('========================================');
      print('UPDATE POST COMMENTS API RESPONSE:');
      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');
      print('========================================');

      return response;
    } catch (e, stackTrace) {
      print('========================================');
      print('ERROR IN updatePostComments:');
      print('Error: $e');
      print('Stack Trace: $stackTrace');
      print('========================================');
      rethrow;
    }
  }
}
