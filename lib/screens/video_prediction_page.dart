import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class VideoPredictionPage extends StatefulWidget {
  const VideoPredictionPage({super.key});

  @override
  State<VideoPredictionPage> createState() => _VideoPredictionPageState();
}

class _VideoPredictionPageState extends State<VideoPredictionPage>
    with SingleTickerProviderStateMixin {
  File? _videoFile;
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  VideoPlayerController? _predictedVideoController;
  ChewieController? _predictedChewieController;

  bool _loading = false;
  String? _prediction;
  String? _processedVideoUrl;
  File? _downloadedPredictedVideo;

  final ImagePicker _picker = ImagePicker();
  late TabController _tabController;

  // Backend URL
  final String backendUrl = "https://potato-classifier-n5mt.onrender.com";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  Future<void> _pickVideo(ImageSource source) async {
    final pickedFile = await _picker.pickVideo(
      source: source,
      maxDuration: const Duration(seconds: 20),
    );
    if (pickedFile != null) {
      setState(() {
        _videoFile = File(pickedFile.path);
        _prediction = null;
        _processedVideoUrl = null;
        _downloadedPredictedVideo = null;
        _disposePredictedPlayer();
      });
      _initializeOriginalPlayer();
    }
  }

  Future<void> _initializeOriginalPlayer() async {
    _videoController?.dispose();
    _chewieController?.dispose();

    _videoController = VideoPlayerController.file(_videoFile!);
    await _videoController!.initialize();

    _chewieController = ChewieController(
      videoPlayerController: _videoController!,
      autoPlay: false,
      looping: false,
      allowFullScreen: true,
      allowPlaybackSpeedChanging: true,
    );

    setState(() {});
  }

  Future<void> _predictVideo() async {
    if (_videoFile == null) return;

    setState(() => _loading = true);

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse("$backendUrl/predict/video"),
      );
      request.files.add(await http.MultipartFile.fromPath("file", _videoFile!.path));

      var response = await request.send();
      var responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        var decoded = jsonDecode(responseBody);

        String videoPath = decoded["video_url"];
        if (videoPath.startsWith("http")) {
          _processedVideoUrl = videoPath;
        } else if (videoPath.startsWith("/")) {
          _processedVideoUrl = "$backendUrl$videoPath";
        } else {
          _processedVideoUrl = "$backendUrl/$videoPath";
        }

        setState(() {
          _prediction =
          "Final Prediction: ${decoded["final_prediction"]}\n"
              "Avg Confidence: ${(decoded["average_confidence"] * 100).toStringAsFixed(2)}%";
        });

        await _initializePredictedVideo(_processedVideoUrl!);

        // Auto-switch tab
        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted) _tabController.animateTo(1);
        });
      } else {
        setState(() {
          _prediction = "Upload failed: ${response.statusCode}";
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Upload failed: ${response.statusCode}"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _prediction = "Error: $e";
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _initializePredictedVideo(String url) async {
    _predictedVideoController?.dispose();
    _predictedChewieController?.dispose();

    try {
      final response = await http.get(Uri.parse(url));
      final bytes = response.bodyBytes;

      final tempDir = await Directory.systemTemp.createTemp();
      final file = File('${tempDir.path}/predicted.mp4');
      await file.writeAsBytes(bytes);

      _downloadedPredictedVideo = file;

      _predictedVideoController = VideoPlayerController.file(file);
      await _predictedVideoController!.initialize();

      _predictedChewieController = ChewieController(
        videoPlayerController: _predictedVideoController!,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowPlaybackSpeedChanging: true,
      );

      setState(() {});
    } catch (e) {
      setState(() {
        _prediction = "Could not load predicted video.";
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Could not load predicted video."),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _downloadVideo() async {
    if (_downloadedPredictedVideo == null) return;

    try {
      final downloadsDir = await getApplicationDocumentsDirectory();
      final savePath = File('${downloadsDir.path}/predicted_video.mp4');
      await _downloadedPredictedVideo!.copy(savePath.path);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Video downloaded to: ${savePath.path}"),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Download failed: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _disposePredictedPlayer() {
    _predictedVideoController?.dispose();
    _predictedChewieController?.dispose();
    _predictedVideoController = null;
    _predictedChewieController = null;
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _chewieController?.dispose();
    _disposePredictedPlayer();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Potato Disease Detection",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.green[700],
        elevation: 8,
        shadowColor: Colors.green[900],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.normal,
          ),
          tabs: const [
            Tab(
              icon: Icon(Icons.video_library, size: 22),
              text: "Original Video",
            ),
            Tab(
              icon: Icon(Icons.analytics, size: 22),
              text: "Analysis Result",
            ),
          ],
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.grey[50]!,
              Colors.green[50]!,
            ],
          ),
        ),
        child: Column(
          children: [
            // Header Section
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.agriculture,
                    size: 48,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Potato Disease Video Analysis",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Upload a video to detect potato diseases",
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),

            // Action Buttons Section
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildActionButton(
                    icon: Icons.videocam,
                    label: "Record Video",
                    color: Colors.blue,
                    onPressed: () => _pickVideo(ImageSource.camera),
                  ),
                  _buildActionButton(
                    icon: Icons.video_library,
                    label: "From Gallery",
                    color: Colors.green,
                    onPressed: () => _pickVideo(ImageSource.gallery),
                  ),
                ],
              ),
            ),

            // Prediction Button
            if (_videoFile != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _predictVideo,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _loading
                        ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          "Analyzing...",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                        : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.analytics, size: 24),
                        SizedBox(width: 8),
                        Text(
                          "Analyze Video",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Video Display Area
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Original Video Tab
                      _buildVideoTab(
                        controller: _chewieController,
                        videoController: _videoController,
                        placeholder: _buildPlaceholder(
                          icon: Icons.video_library,
                          title: "No Video Selected",
                          subtitle: "Record a new video or select one from your gallery",
                        ),
                      ),

                      // Predicted Video Tab
                      _buildPredictionTab(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 140,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoTab({
    required ChewieController? controller,
    required VideoPlayerController? videoController,
    required Widget placeholder,
  }) {
    if (controller != null && videoController != null && videoController.value.isInitialized) {
      return Column(
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: videoController.value.aspectRatio,
              child: Chewie(controller: controller),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green[50],
              border: Border(
                top: BorderSide(color: Colors.green[100]!),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.info, color: Colors.green[700], size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Original video ready for analysis",
                    style: TextStyle(
                      color: Colors.green[700],
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      return placeholder;
    }
  }

  Widget _buildPredictionTab() {
    if (_processedVideoUrl != null &&
        _predictedChewieController != null &&
        _predictedVideoController!.value.isInitialized) {
      return Column(
        children: [
          // Prediction Results
          if (_prediction != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green[50],
                border: Border(
                  bottom: BorderSide(color: Colors.green[100]!),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified, color: Colors.green[700], size: 20),
                      const SizedBox(width: 8),
                      Text(
                        "Analysis Complete",
                        style: TextStyle(
                          color: Colors.green[700],
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Text(
                      _prediction!,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),

          // Predicted Video
          Expanded(
            child: AspectRatio(
              aspectRatio: _predictedVideoController!.value.aspectRatio,
              child: Chewie(controller: _predictedChewieController!),
            ),
          ),

          // Download Button
          if (_downloadedPredictedVideo != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(
                  top: BorderSide(color: Colors.grey[200]!),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _downloadVideo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[600],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  icon: const Icon(Icons.download, size: 20),
                  label: const Text(
                    "Download Analysis Video",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    } else {
      return _buildPlaceholder(
        icon: Icons.analytics,
        title: "Analysis Results",
        subtitle: "Run analysis to see disease detection results and annotated video",
      );
    }
  }

  Widget _buildPlaceholder({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 48,
                color: Colors.grey[400],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}