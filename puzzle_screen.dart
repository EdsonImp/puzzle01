import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:image_picker/image_picker.dart';

class PuzzleScreen extends StatefulWidget {
  const PuzzleScreen({super.key});

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> {
  final int gridSize = 4;

  late final AudioPlayer _audioPlayer;
  final ImagePicker _picker = ImagePicker();

  /// ⭐ progresso
  int stars = 0;

  /// 🎉 efeitos
  bool showConfetti = false;
  bool showFinalImage = false;

  /// 🖼️ imagem atual do puzzle (asset ou foto)
  ImageProvider _puzzleImage =
  const AssetImage('assets/puzzle/image.jpg');

  late List<PuzzlePiece> pieces;
  late List<int?> board;
  late List<bool> animateCell;

  bool helpEnabled = true;
  int? draggingPiece;

  @override
  void initState() {
    super.initState();

    pieces = List.generate(16, (i) => PuzzlePiece(id: i))..shuffle(Random());
    board = List.filled(16, null);
    animateCell = List.filled(16, false);

    _audioPlayer = AudioPlayer();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  /// 🔊 sons
  Future<void> _playSuccessSound() async {
    await _audioPlayer.play(AssetSource('sounds/success.mp3'));
  }

  Future<void> _playVictorySound() async {
    await _audioPlayer.play(AssetSource('sounds/victory.mp3'));
  }

  /// 🔄 reset
  void _resetPuzzle() {
    setState(() {
      pieces = List.generate(16, (i) => PuzzlePiece(id: i))..shuffle(Random());
      board = List.filled(16, null);
      animateCell = List.filled(16, false);
      draggingPiece = null;
      showConfetti = false;
      showFinalImage = false;
    });
  }

  /// 📸 câmera
  Future<void> _pickFromCamera() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
    );

    if (file == null) return;

    setState(() {
      _puzzleImage = FileImage(File(file.path));
    });

    _resetPuzzle();
  }

  /// 🖼️ galeria
  Future<void> _pickFromGallery() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (file == null) return;

    setState(() {
      _puzzleImage = FileImage(File(file.path));
    });

    _resetPuzzle();
  }

  /// 🎯 vitória
  void _checkVictory() {
    if (board.every((p) => p != null)) {
      _playVictorySound();

      setState(() {
        stars++;
        showConfetti = true;
        showFinalImage = true;
      });

      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        setState(() => showConfetti = false);
      });

      Future.delayed(const Duration(seconds: 3), () {
        if (!mounted) return;
        setState(() => showFinalImage = false);
      });
    }
  }

  /// ⭐ estrelas
  Widget _buildStars() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(stars, (i) {
        return FutureBuilder(
          future: Future.delayed(Duration(milliseconds: 600 * i)),
          builder: (_, s) {
            final visible = s.connectionState == ConnectionState.done;
            return AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: const Duration(seconds: 1),
              child: AnimatedScale(
                scale: visible ? 1 : 0.5,
                duration: const Duration(seconds: 1),
                child: const Icon(Icons.star, color: Colors.amber, size: 36),
              ),
            );
          },
        );
      }),
    );
  }

  /// 🎉 confetes
  Widget _confettiOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: showConfetti ? 1 : 0,
          duration: const Duration(milliseconds: 500),
          child: Stack(
            children: List.generate(20, (i) {
              final r = Random(i);
              return Positioned(
                left: r.nextDouble() * MediaQuery.of(context).size.width,
                top: r.nextDouble() * MediaQuery.of(context).size.height,
                child: Icon(
                  Icons.celebration,
                  color: Colors.primaries[i % Colors.primaries.length],
                  size: 24 + r.nextDouble() * 16,
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  /// 🖼️ imagem final
  Widget _finalImageOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: showFinalImage ? 1 : 0,
          duration: const Duration(seconds: 1),
          child: Container(
            color: Colors.black.withAlpha(120),
            alignment: Alignment.center,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image(image: _puzzleImage, fit: BoxFit.cover),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 🧩 tabuleiro
  Widget _buildBoard() {
    return GridView.builder(
      shrinkWrap: true,
      itemCount: 16,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: gridSize,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemBuilder: (context, index) {
        final isCorrectTarget =
            helpEnabled && draggingPiece == index && board[index] == null;

        return DragTarget<int>(
          onWillAcceptWithDetails: (d) =>
          d.data == index && board[index] == null,
          onAcceptWithDetails: (d) {
            setState(() {
              board[index] = d.data;
              pieces.firstWhere((p) => p.id == d.data).isPlaced = true;
            });
            _playSuccessSound();
            _checkVictory();
          },
          builder: (_, __, ___) {
            return Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: isCorrectTarget ? Colors.green : Colors.blue,
                ),
                color: Colors.grey[300],
              ),
              child: board[index] != null
                  ? LayoutBuilder(
                builder: (_, c) => _buildPuzzlePiece(
                  board[index]!,
                  size: c.maxWidth,
                ),
              )
                  : const SizedBox(),
            );
          },
        );
      },
    );
  }

  /// 🧩 peças
  Widget _buildPieces() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: pieces.where((p) => !p.isPlaced).map((p) {
        return Draggable<int>(
          data: p.id,
          onDragStarted: () => setState(() => draggingPiece = p.id),
          onDragEnd: (_) => setState(() => draggingPiece = null),
          feedback: _buildPuzzlePiece(p.id, size: 70),
          childWhenDragging:
          Opacity(opacity: 0.3, child: _buildPuzzlePiece(p.id, size: 70)),
          child: _buildPuzzlePiece(p.id, size: 70),
        );
      }).toList(),
    );
  }

  /// 🧩 peça recortada
  Widget _buildPuzzlePiece(int index, {required double size}) {
    final row = index ~/ gridSize;
    final col = index % gridSize;

    return SizedBox(
      width: size,
      height: size,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned(
              left: -col * size,
              top: -row * size,
              child: SizedBox(
                width: size * gridSize,
                height: size * gridSize,
                child: Image(image: _puzzleImage, fit: BoxFit.cover),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quebra-cabeça'),
        actions: [
          IconButton(
            icon: const Icon(Icons.camera_alt),
            tooltip: 'Câmera',
            onPressed: _pickFromCamera,
          ),
          IconButton(
            icon: const Icon(Icons.photo),
            tooltip: 'Galeria',
            onPressed: _pickFromGallery,
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              const SizedBox(height: 8),
              _buildStars(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: _buildBoard(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      _buildPieces(),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _resetPuzzle,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Resetar'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          _finalImageOverlay(),
          _confettiOverlay(),
        ],
      ),
    );
  }
}

class PuzzlePiece {
  final int id;
  bool isPlaced;
  PuzzlePiece({required this.id, this.isPlaced = false});
}
