import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
// import 'package:house_of_talent/screens/video_full_screen.dart';
import 'package:house_of_talent/services/feeds_service.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/services/hive_storage_service.dart';
import 'package:house_of_talent/services/local_storage_service.dart';
import 'package:house_of_talent/widgets/profile_image_widget.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:widget_zoom/widget_zoom.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:pinch_zoom/pinch_zoom.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class PostCard extends StatefulWidget {
  final String? imagePath;
  final String? videoPath;
  final String description;
  final String heroTag;
  final String talentName;
  final int postId;
  final int likes;
  final List<int> likedBy;
  final String timestamp;
  const PostCard({
    Key? key,
    this.imagePath,
    required this.heroTag,
    this.videoPath,
    required this.timestamp,
    required this.talentName,
    required this.description,
    required this.postId,
    required this.likes,
    required this.likedBy,
  })  : assert(imagePath != null || videoPath != null,
            'Either imagePath or videoPath must be provided'),
        super(key: key);

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late List<int> likedByList;
  bool isLiked = false;
  bool _isCommenting = false;
  TextEditingController _commentController = TextEditingController();
  bool isThumbsUp = false;
  bool isThumbsDown = false;
  Uint8List? _videoThumbnail;
  bool _isThumbnailLoading = false;

  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  int likeCount = 0;
  int? _userid;

  Future<void> getid() async {
    final id = await LocalStorageService.getCurrentUserID();
    setState(() {
      _userid = id;
      likedByList = List<int>.from(widget.likedBy);
      isLiked = likedByList.contains(_userid);
      likeCount = widget.likes;
    });
  }

  Future<void> _loadVideoThumbnail(String videoUrl) async {
    setState(() {
      _isThumbnailLoading = true;
    });

    try {
      final thumbnailBytes = await VideoThumbnail.thumbnailData(
        video: videoUrl,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 400, // Adjust size
        quality: 75,
      );

      setState(() {
        _videoThumbnail = thumbnailBytes;
        _isThumbnailLoading = false;
      });
    } catch (e) {
      print("Thumbnail error: $e");
      setState(() {
        _isThumbnailLoading = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    getid();
    if (_isVideo(widget.videoPath)) {
      _loadVideoThumbnail(widget.videoPath!);
    }
    final mediaUrl = widget.videoPath ?? widget.imagePath;

    if (_isVideo(mediaUrl)) {
      _videoController = VideoPlayerController.network(mediaUrl!)
        ..setLooping(true)
        ..initialize().then((_) {
          setState(() {
            _isVideoInitialized = true;
          });
        }).catchError((error) {
          print("Video initialization failed: $error");
        });
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  void _revertLikeState(bool previouslyLiked) {
    setState(() {
      isLiked = previouslyLiked;
      likeCount += previouslyLiked ? 1 : -1;
      if (previouslyLiked) {
        likedByList.add(_userid!);
      } else {
        likedByList.remove(_userid);
      }
    });
  }

  void _showLikeFailureSnackbar() {
    AppMessenger.showSnackBar(context, 
      SnackBar(
        content: const Text('Failed to update like. Please try again.'),
        backgroundColor: Colors.redAccent,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _toggleLike() async {
    if (_userid == null) return;

    final previouslyLiked = likedByList.contains(_userid);
    final optimisticLike = !previouslyLiked;

    // Optimistic UI update
    setState(() {
      isLiked = optimisticLike;
      likeCount += optimisticLike ? 1 : -1;
      if (optimisticLike) {
        likedByList.add(_userid!);
      } else {
        likedByList.remove(_userid);
      }
    });

    try {
      //  Fetch full post data from server
      final fullPostData =
          await FeedsInteractionService.getPostById(widget.postId);

      if (fullPostData == null) throw Exception('Post not found');

      //  Remove unwanted fields
      final cleanedPostData = Map<String, dynamic>.from(fullPostData)
        ..remove('_id')
        ..remove('created_on')
        ..remove('modified_on')
        ..remove('created_by')
        ..remove('is_deleted')
        ..remove('is_active')
        ..remove('organization_id')
        ..remove('store_id');

      //  Update likes and liked_by
      List<int> updatedLikedBy =
          List<int>.from(cleanedPostData['liked_by'] ?? []);
      int updatedLikeCount = cleanedPostData['likes'] ?? 0;

      if (previouslyLiked) {
        updatedLikedBy.remove(_userid);
        updatedLikeCount -= 1;
      } else {
        updatedLikedBy.add(_userid!);
        updatedLikeCount += 1;
      }

      cleanedPostData['likes'] = updatedLikeCount;
      cleanedPostData['liked_by'] = updatedLikedBy;

      // Get post ID (from widget or cleanedPostData)
      final postIdForApi = cleanedPostData['id'] ?? widget.postId;

      //Send update to server
      final response = await FeedsInteractionService.updatePostLikes(
        postData: cleanedPostData,
        postId: postIdForApi,
        userId: _userid!,
        updatedLikesCount: updatedLikeCount,
        updatedLikedByList: updatedLikedBy,
      );

      // If API fails, revert UI and show Snackbar
      if (response.statusCode != 200 && response.statusCode != 201) {
        _revertLikeState(previouslyLiked);
        _showLikeFailureSnackbar();
      }
    } catch (e) {
      debugPrint('Like failed: $e');
      _revertLikeState(previouslyLiked);
      _showLikeFailureSnackbar();
    }
  }

  Future<void> _submitComment() async {
    final username = await LocalStorageService.getCurrentUsername();
    final commentText = _commentController.text.trim();
    if (commentText.isEmpty || _userid == null) return;

    setState(() {
      _isCommenting = true;
    });

    try {
      // 1. Fetch full post data
      final fullPostData =
          await FeedsInteractionService.getPostById(widget.postId);
      final comments =
          List<Map<String, dynamic>>.from(fullPostData!['comments'] ?? []);
      if (fullPostData == null) throw Exception('Post not found');

      // 2. Remove unwanted fields (same as _toggleLike)
      final cleanedPostData = Map<String, dynamic>.from(fullPostData)
        ..remove('_id')
        ..remove('created_on')
        ..remove('modified_on')
        ..remove('created_by')
        ..remove('is_deleted')
        ..remove('is_active')
        ..remove('organization_id')
        ..remove('store_id');

      // 3. Append comment
      final comment = {
        "user_id": _userid,
        "user_name": HiveStorageService.getName() ??
            HiveStorageService.getPhoneNumber() ??
            username ??
            'User',
        "comment": commentText,
        "sender_image": HiveStorageService.getProfileImage() ?? '',
        "timestamp": DateTime.now().toIso8601String(),
      };

      final updatedComments = List<Map<String, dynamic>>.from(
        cleanedPostData["comments"] ?? [],
      )..add(comment);

      cleanedPostData["comments"] = updatedComments;

      // 4. Send update to server
      final response = await FeedsInteractionService.updatePostComments(
        postData: cleanedPostData,
        userId: _userid!,
      );

      if (response != null &&
          (response.statusCode == 200 || response.statusCode == 201)) {
        _commentController.clear();
        // AppMessenger.showSnackBar(context, 
        //   const SnackBar(
        //       content: Text('Comment added'), backgroundColor: Colors.green),
        // );
      } else {
        AppMessenger.showSnackBar(context, 
          const SnackBar(
              content: Text('Failed to add comment'),
              backgroundColor: Colors.redAccent),
        );
      }
    } catch (e) {
      debugPrint('Error commenting: $e');
      AppMessenger.showSnackBar(context, 
        const SnackBar(
            content: Text('Error while adding comment'),
            backgroundColor: Colors.redAccent),
      );
    } finally {
      setState(() {
        _isCommenting = false;
      });
    }
  }

  Future<Size> _getImageSize(String path) async {
    final completer = Completer<Size>();
    final Image image =
        path.startsWith('http') ? Image.network(path) : Image.asset(path);

    image.image.resolve(const ImageConfiguration()).addListener(
      ImageStreamListener((ImageInfo info, bool _) {
        final mySize =
            Size(info.image.width.toDouble(), info.image.height.toDouble());
        completer.complete(mySize);
      }),
    );
    return completer.future;
  }

  @override
  Widget build(BuildContext context) {
    final mediaUrl = widget.videoPath ?? widget.imagePath;
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;

    return Column(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            ListTile(
              leading: ProfileImageWidget(
                size: 44,
                backgroundColor: Colors.deepPurpleAccent,
              ),
              title: Text(
                widget.talentName,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                timeago.format(DateTime.parse(widget.timestamp),
                    allowFromNow: true),
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
              trailing: Icon(Icons.more_horiz, color: Colors.white),
            ),

            // Media Widget
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: _isImage(mediaUrl)
                  ? FutureBuilder<Size>(
                      future: _getImageSize(mediaUrl!),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: GradientCircularProgressIndicator(),
                          );
                        }

                        final size = snapshot.data!;
                        final isPortrait = size.height > size.width;

                        final imageWidget = mediaUrl!.startsWith('http')
                            ? Image.network(mediaUrl)
                            : Image.asset(mediaUrl);

                        return GestureDetector(
                          onDoubleTap: _toggleLike,
                          child: WidgetZoom(
                            heroAnimationTag:
                                '${widget.heroTag}-${widget.postId}',
                            zoomWidget: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: isPortrait
                                  ? Container(
                                      height:
                                          MediaQuery.of(context).size.height *
                                              0.45,
                                      width: double.infinity,
                                      color: Colors.black,
                                      child: FittedBox(
                                        fit: BoxFit.cover,
                                        child: imageWidget,
                                      ),
                                    )
                                  : imageWidget,
                            ),
                          ),
                        );
                      },
                    )
                  : (_isVideo(mediaUrl)
                      ? (_isVideoInitialized
                          ? VisibilityDetector(
                              key: Key(mediaUrl!),
                              onVisibilityChanged: (VisibilityInfo info) {
                                final visiblePercentage =
                                    info.visibleFraction * 100;
                                if (visiblePercentage > 50) {
                                  if (!_videoController!.value.isPlaying) {
                                    _videoController!.play();
                                    setState(() {});
                                  }
                                } else {
                                  if (_videoController!.value.isPlaying) {
                                    _videoController!.pause();
                                    setState(() {});
                                  }
                                }
                              },
                              child: Column(
                                children: [
                                  Builder(
                                    builder: (context) {
                                      final isPortrait = _videoController!
                                              .value.size.height >
                                          _videoController!.value.size.width;

                                      final videoWidget = GestureDetector(
                                        onDoubleTap: _toggleLike,
                                        onTap: () {
                                          // if (_videoController != null &&
                                          //     mediaUrl != null) {
                                          //   Navigator.push(
                                          //     context,
                                          //     MaterialPageRoute(
                                          //       builder: (_) =>
                                          //           FullScreenVideoPlayer(
                                          //         videoPath: mediaUrl,
                                          //       ),
                                          //     ),
                                          //   );
                                          // }
                                        },
                                        child: FittedBox(
                                          fit: BoxFit.cover,
                                          alignment: Alignment.center,
                                          child: SizedBox(
                                            width: _videoController!
                                                .value.size.width,
                                            height: _videoController!
                                                .value.size.height,
                                            child:
                                                VideoPlayer(_videoController!),
                                          ),
                                        ),
                                      );

                                      return isPortrait
                                          ? ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              child: Container(
                                                height: MediaQuery.of(context)
                                                        .size
                                                        .height *
                                                    0.45,
                                                width: double.infinity,
                                                color: Colors.black,
                                                child: videoWidget,
                                              ),
                                            )
                                          : PinchZoom(
                                              maxScale: 2.5,
                                              child: AspectRatio(
                                                aspectRatio: _videoController!
                                                    .value.aspectRatio,
                                                child: videoWidget,
                                              ),
                                            );
                                    },
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12.0),
                                    child: VideoProgressIndicator(
                                      _videoController!,
                                      allowScrubbing: true,
                                      padding: const EdgeInsets.only(top: 6),
                                      colors: VideoProgressColors(
                                        playedColor: Colors.cyanAccent,
                                        bufferedColor: Colors.white54,
                                        backgroundColor: Colors.white24,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : (_videoThumbnail != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: GestureDetector(
                                    onTap: () {
                                      // if (mediaUrl != null) {
                                      //   Navigator.push(
                                      //     context,
                                      //     MaterialPageRoute(
                                      //       builder: (_) =>
                                      //           FullScreenVideoPlayer(
                                      //               videoPath: mediaUrl),
                                      //     ),
                                      //   );
                                      // }
                                    },
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Image.memory(
                                          _videoThumbnail!,
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          height: MediaQuery.of(context)
                                                  .size
                                                  .height *
                                              0.45,
                                        ),
                                        const Icon(Icons.play_circle_fill,
                                            color: Colors.white, size: 64),
                                      ],
                                    ),
                                  ),
                                )
                              : const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: GradientCircularProgressIndicator(),
                                )))
                      : const SizedBox.shrink()),
            ),

            // Reactions Row
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: screenWidth * 0.02,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // Like button
                  GestureDetector(
                    onTap: _toggleLike,
                    child: Row(
                      children: [
                        Icon(
                          isLiked ? Icons.favorite : Icons.favorite_border,
                          color: isLiked ? Colors.red : Colors.white,
                          size: screenWidth * 0.06,
                        ),
                        SizedBox(width: screenWidth * 0.02),
                        Text(
                          likeCount > 0 ? '$likeCount' : 'Like',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ],
                    ),
                  ),
                  // Comments disabled — like only for now.
                  // GestureDetector(
                  //   behavior: HitTestBehavior.opaque,
                  //   onTap: () {
                  //     // Tapping comment icon could focus the text field or scroll to it
                  //   },
                  //   child: Row(
                  //     children: [
                  //       Icon(
                  //         Icons.chat_bubble_outline,
                  //         color: Colors.white,
                  //         size: screenWidth * 0.06,
                  //       ),
                  //       SizedBox(width: screenWidth * 0.02),
                  //       Text(
                  //         'Comment',
                  //         style: TextStyle(
                  //           color: Colors.white,
                  //           fontSize: screenWidth * 0.04,
                  //         ),
                  //         textScaler: const TextScaler.linear(1.0),
                  //       ),
                  //     ],
                  //   ),
                  // ),

                  // Share button
                  GestureDetector(
                    onTap: () {
                      // Share functionality can be implemented later
                    },
                    child: Row(
                      children: [
                        Icon(
                          Icons.share_outlined,
                          color: Colors.white,
                          size: screenWidth * 0.06,
                        ),
                        SizedBox(width: screenWidth * 0.02),
                        Text(
                          'Share',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.04,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Separator line
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: screenHeight * 0.005,
              ),
              child: Divider(color: Colors.grey[800], thickness: 0.5),
            ),
            if (widget.description.trim().isNotEmpty)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4),
                child: Text(
                  widget.description,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
              ),
            // Comments disabled — like only for now.
            // // Comment Field
            // Padding(
            //   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            //   child: TextField(
            //     controller: _commentController,
            //     style: const TextStyle(color: Colors.white),
            //     cursorColor: Colors.cyanAccent,
            //     decoration: InputDecoration(
            //       hintText: 'Write a comment...',
            //       hintStyle: const TextStyle(color: Colors.white54),
            //       suffixIcon: _isCommenting
            //           ? const Padding(
            //               padding: EdgeInsets.all(10),
            //               child: GradientCircularProgressIndicator(strokeWidth: 2),
            //             )
            //           : IconButton(
            //               icon:
            //                   const Icon(Icons.send, color: Colors.cyanAccent),
            //               onPressed: _submitComment,
            //             ),
            //       enabledBorder: const UnderlineInputBorder(
            //         borderSide: BorderSide(color: Colors.grey),
            //       ),
            //       focusedBorder: const UnderlineInputBorder(
            //         borderSide: BorderSide(color: Colors.cyanAccent),
            //       ),
            //     ),
            //   ),
            // ),

            // // Comments List
            // Padding(
            //   padding: const EdgeInsets.symmetric(horizontal: 12.0),
            //   child: FutureBuilder(
            //     future: FeedsInteractionService.getPostById(widget.postId),
            //     builder: (context, snapshot) {
            //       if (!snapshot.hasData) {
            //         return const Padding(
            //           padding: EdgeInsets.all(8.0),
            //           child: GradientCircularProgressIndicator(),
            //         );
            //       }

            //       final postData = snapshot.data as Map<String, dynamic>;
            //       final comments = List<Map<String, dynamic>>.from(
            //           postData['comments'] ?? []);

            //       if (comments.isEmpty) {
            //         return const Padding(
            //           padding: EdgeInsets.symmetric(vertical: 8.0),
            //           child: Text(
            //             'No comments yet.',
            //             style: TextStyle(color: Colors.white60),
            //           ),
            //         );
            //       }

            //       return ListView.builder(
            //         itemCount: comments.length,
            //         shrinkWrap: true,
            //         physics: const NeverScrollableScrollPhysics(),
            //         itemBuilder: (context, index) {
            //           final comment = comments[index];
            //           return Padding(
            //             padding: const EdgeInsets.symmetric(vertical: 6.0),
            //             child: Row(
            //               crossAxisAlignment: CrossAxisAlignment.start,
            //               children: [
            //                 ClipRRect(
            //                   borderRadius: BorderRadius.circular(10),
            //                   child: Image.asset(
            //                     'assets/images/placeholder.png',
            //                     width: 20,
            //                     height: 20,
            //                     fit: BoxFit.cover,
            //                   ),
            //                 ),
            //                 const SizedBox(width: 8),
            //                 Expanded(
            //                   child: Column(
            //                     crossAxisAlignment: CrossAxisAlignment.start,
            //                     children: [
            //                       Text(
            //                         comment['user_name'] ?? 'User',
            //                         style: const TextStyle(
            //                           fontWeight: FontWeight.bold,
            //                           color: Colors.white,
            //                         ),
            //                       ),
            //                       const SizedBox(height: 2),
            //                       Text(
            //                         comment['comment'] ?? '',
            //                         style:
            //                             const TextStyle(color: Colors.white70),
            //                       ),
            //                       const SizedBox(height: 2),
            //                       Text(
            //                         timeago.format(
            //                             DateTime.parse(
            //                                 comment['timestamp'] ?? ''),
            //                             allowFromNow: true),
            //                         style: const TextStyle(
            //                             color: Colors.grey, fontSize: 10),
            //                       ),
            //                     ],
            //                   ),
            //                 ),
            //               ],
            //             ),
            //           );
            //         },
            //       );
            //     },
            //   ),
            // ),
          ],
        ),

        // Divider between posts
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
          child: Container(
            width: double.infinity,
            height: MediaQuery.of(context).size.height * 0.008,
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  bool _isImage(String? url) {
    if (url == null) return false;
    final lower = url.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif');
  }

  bool _isVideo(String? url) {
    if (url == null) return false;
    final lower = url.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mkv');
  }
}
