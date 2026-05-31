import 'dart:math';
import 'package:flame/collisions.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/components.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(GameWidget(game: SockGame()));
}

enum GameState { menu, playing }

class SockGame extends FlameGame with TapCallbacks, HasCollisionDetection {
  GameState state = GameState.menu;
  late AudioPlayer bgmPlayer;

  late Character character;
  int score = 0;
  double remainingTime = 30.0;
  late TextComponent scoreText;
  late TextComponent timerText;
  late TextComponent stageText;
  late TextComponent menuStageDisplay;

  bool isGameOver = false;
  int difficultyLevel = 0;
  int currentStage = 1;

  double baseSpeed = 200.0;
  double baseSpawnInterval = 1.5;

  double carSpawnTimer = 0;
  double nextCarSpawnTime = 0;

  int momItemCount = 3;
  bool isSiwooButtonSpawned = false;

  @override
  Future<void> onLoad() async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    bgmPlayer = AudioPlayer();
    await images.loadAll(['socks.jpg', 'lea.png', 'goldenCar.png', 'mom.png', 'siwoo.png']);
    showMenu();
  }

  void showMenu() {
    state = GameState.menu;
    momItemCount = 3;
    bgmPlayer.stop();
    removeAll(children);
    add(RectangleComponent(size: size, paint: Paint()..color = const Color(0xFFF0F0F0), priority: -100));

    add(TextComponent(
      text: '양말 치우기 게임',
      position: Vector2(size.x / 2, size.y * 0.2),
      anchor: Anchor.center,
      textRenderer: TextPaint(style: const TextStyle(color: Colors.black, fontSize: 32, fontWeight: FontWeight.bold)),
    ));

    add(ArrowButton(
      isUp: true,
      position: Vector2(size.x / 2, size.y * 0.4),
      onTap: () { if (currentStage < 10) { currentStage++; _updateMenuText(); } },
    ));

    menuStageDisplay = TextComponent(
      text: '스테이지 $currentStage',
      position: Vector2(size.x / 2, size.y * 0.5),
      anchor: Anchor.center,
      textRenderer: TextPaint(style: const TextStyle(color: Colors.blueAccent, fontSize: 40, fontWeight: FontWeight.bold)),
    );
    add(menuStageDisplay);

    add(ArrowButton(
      isUp: false,
      position: Vector2(size.x / 2, size.y * 0.6),
      onTap: () { if (currentStage > 1) { currentStage--; _updateMenuText(); } },
    ));

    add(StartButton(
      position: Vector2(size.x / 2, size.y * 0.8),
      onTap: () => startGame(currentStage),
    ));
  }

  void _updateMenuText() {
    menuStageDisplay.text = '스테이지 $currentStage';
  }

  void startGame(int selectedStage) {
    state = GameState.playing;
    currentStage = selectedStage;
    baseSpeed = 200.0 * pow(1.15, currentStage - 1);
    baseSpawnInterval = 1.5 / pow(1.15, currentStage - 1);
    bgmPlayer.setReleaseMode(ReleaseMode.loop);
    bgmPlayer.play(AssetSource('audio/bgm.mp3')).catchError((e) => print("Audio Error: $e"));
    _setupGame();
  }

  void startNextStage() {
    currentStage++;
    baseSpeed *= 1.15;
    baseSpawnInterval /= 1.15;
    _setupGame();
  }

  void _setupGame() {
    isGameOver = false;
    score = 0;
    remainingTime = 30.0;
    difficultyLevel = 0;
    carSpawnTimer = 0;
    nextCarSpawnTime = 1.0;
    isSiwooButtonSpawned = false;

    removeAll(children);
    add(RectangleComponent(size: size, paint: Paint()..color = const Color(0xFFF0F0F0), priority: -100));

    character = Character();
    add(character);

    for (int i = 0; i < momItemCount; i++) {
      add(MomItemButton(position: Vector2(size.x - 40, size.y - 40 - (i * 60))));
    }

    // [수정] UI 텍스트 위치를 화면 맨 위로 조정
    scoreText = TextComponent(
      text: '점수: 0',
      position: Vector2(20, 20),
      textRenderer: TextPaint(style: const TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.bold)),
    );
    add(scoreText);

    stageText = TextComponent(
      text: 'ST: $currentStage',
      position: Vector2(20, 50),
      textRenderer: TextPaint(style: const TextStyle(color: Colors.blueGrey, fontSize: 16, fontWeight: FontWeight.bold)),
    );
    add(stageText);

    timerText = TextComponent(
      text: '시간: 30',
      position: Vector2(size.x - 100, 20),
      textRenderer: TextPaint(style: const TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.bold)),
    );
    add(timerText);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (state != GameState.playing || isGameOver) return;
    remainingTime -= dt;

    if (remainingTime <= 20 && !isSiwooButtonSpawned) {
      add(SiwooItemButton(position: Vector2(40, size.y - 40)));
      isSiwooButtonSpawned = true;
    }

    int currentLevel = (30 - remainingTime) ~/ 10;
    if (currentLevel > difficultyLevel) {
      difficultyLevel = currentLevel;
      character.increaseDifficulty();
    }

    if (remainingTime <= 15 && remainingTime > 0) {
      carSpawnTimer += dt;
      if (carSpawnTimer >= nextCarSpawnTime) {
        add(GoldenCar());
        carSpawnTimer = 0;
        nextCarSpawnTime = 1.5 + Random().nextDouble();
      }
    }

    if (remainingTime <= 0) {
      remainingTime = 0;
      isGameOver = true;
      _checkGameResult();
    }

    final timerColor = remainingTime < 10 ? Colors.redAccent : Colors.black;
    timerText.textRenderer = TextPaint(style: TextStyle(color: timerColor, fontSize: 20, fontWeight: FontWeight.bold));
    timerText.text = '시간: ${remainingTime.toInt()}';
    timerText.position.x = size.x - 100;
  }

  void increaseScore() {
    if (isGameOver) return;
    score += 1;
    scoreText.text = '점수: $score';
  }

  void useMomItem() {
    if (isGameOver) return;
    final momOverlay = SpriteComponent(
      sprite: Sprite(images.fromCache('mom.png')),
      size: size,
      scale: Vector2.all(0.0),
      position: size / 2,
      anchor: Anchor.center,
      priority: 200,
    );
    add(momOverlay);
    momOverlay.add(ScaleEffect.to(Vector2.all(1.0), EffectController(duration: 0.5, curve: Curves.easeOut)));
    Future.delayed(const Duration(milliseconds: 550), () {
      momOverlay.removeFromParent();
      clearAllSocks();
    });
  }

  void clearAllSocks() {
    final socks = children.whereType<Sock>().toList();
    for (var sock in socks) {
      score += 1;
      sock.removeFromParent();
    }
    scoreText.text = '점수: $score';
  }

  void _checkGameResult() {
    final remainingSocks = children.whereType<Sock>().length;
    bool isSuccess = remainingSocks == 0;
    if (!isSuccess) bgmPlayer.pause();

    add(TextBoxComponent(
      text: isSuccess ? '청소 성공! ✨\n스테이지 $currentStage 클리어' : '청소 실패! 🧹\n남은 양말: $remainingSocks개',
      position: size / 2,
      size: Vector2(size.x * 0.8, 180),
      anchor: Anchor.center,
      align: Anchor.center,
      priority: 100,
      textRenderer: TextPaint(style: TextStyle(color: isSuccess ? Colors.blueAccent : Colors.redAccent, fontSize: 24, fontWeight: FontWeight.bold, backgroundColor: Colors.white.withOpacity(0.9))),
    ));

    if (isSuccess) {
      add(NextStageButton(position: size / 2 + Vector2(0, 120)));
    } else {
      add(RestartButton(position: size / 2 + Vector2(0, 120)));
    }
  }

  void resetToMenu() {
    showMenu();
  }

  void showMathQuiz() {
    add(MathQuizComponent());
  }

  @override
  void onRemove() {
    bgmPlayer.dispose();
    super.onRemove();
  }
}

// --- 산수 퀴즈 컴포넌트 ---
class MathQuizComponent extends RectangleComponent with HasGameRef<SockGame> {
  MathQuizComponent() : super(priority: 150);
  @override
  Future<void> onLoad() async {
    size = gameRef.size;
    paint = Paint()..color = Colors.white.withOpacity(0.95);
    final random = Random();
    int num1 = random.nextInt(90) + 10;
    int num2 = random.nextInt(9) + 1;
    bool isAdd = random.nextBool();
    int correctAnswer = isAdd ? num1 + num2 : num1 - num2;
    String question = isAdd ? '$num1 + $num2 = ?' : '$num1 - $num2 = ?';

    add(TextComponent(
      text: '다음 단계로 가려면 문제를 푸세요!',
      position: Vector2(size.x / 2, size.y * 0.2),
      anchor: Anchor.center,
      textRenderer: TextPaint(style: const TextStyle(color: Colors.black, fontSize: 20)),
    ));

    add(TextComponent(
      text: question,
      position: Vector2(size.x / 2, size.y * 0.4),
      anchor: Anchor.center,
      textRenderer: TextPaint(style: const TextStyle(color: Colors.blue, fontSize: 48, fontWeight: FontWeight.bold)),
    ));

    List<int> answers = [correctAnswer, correctAnswer + 2, correctAnswer - 2];
    answers.shuffle();

    for (int i = 0; i < answers.length; i++) {
      add(QuizAnswerButton(
        text: answers[i].toString(),
        isCorrect: answers[i] == correctAnswer,
        position: Vector2(size.x / 2, size.y * 0.6 + (i * 70)),
        onSolved: () {
          removeFromParent();
          gameRef.startNextStage();
        },
      ));
    }
  }
}

class QuizAnswerButton extends TextComponent with TapCallbacks {
  final bool isCorrect;
  final VoidCallback onSolved;
  QuizAnswerButton({required String text, required this.isCorrect, required Vector2 position, required this.onSolved})
      : super(text: text, position: position, anchor: Anchor.center,
      textRenderer: TextPaint(style: const TextStyle(fontSize: 32, color: Colors.white, backgroundColor: Colors.blueAccent)));
  @override
  void onTapDown(TapDownEvent event) {
    if (isCorrect) {
      onSolved();
    } else {
      textRenderer = TextPaint(style: const TextStyle(fontSize: 32, color: Colors.white, backgroundColor: Colors.red));
    }
  }
}

class MomItemButton extends SpriteComponent with TapCallbacks, HasGameRef<SockGame> {
  MomItemButton({required Vector2 position}) : super(position: position, size: Vector2(50, 50), priority: 20) { anchor = Anchor.center; }
  @override
  Future<void> onLoad() async { sprite = await gameRef.loadSprite('mom.png'); }
  @override
  void onTapDown(TapDownEvent event) {
    if (!gameRef.isGameOver && gameRef.momItemCount > 0) {
      gameRef.useMomItem();
      gameRef.momItemCount--;
      removeFromParent();
    }
  }
}

class SiwooItemButton extends SpriteComponent with TapCallbacks, HasGameRef<SockGame> {
  SiwooItemButton({required Vector2 position}) : super(position: position, size: Vector2(50, 50), priority: 20) { anchor = Anchor.center; }
  @override
  Future<void> onLoad() async { sprite = await gameRef.loadSprite('siwoo.png'); }
  @override
  void onTapDown(TapDownEvent event) {
    if (!gameRef.isGameOver) {
      gameRef.add(SiwooCleaner(position: position.clone()));
      removeFromParent();
    }
  }
}

class SiwooCleaner extends SpriteComponent with HasGameRef<SockGame>, CollisionCallbacks {
  Vector2 velocity = Vector2.zero();
  final double speed = 200.0;
  // [수정] 시우 캐릭터 크기를 50, 50으로 설정
  SiwooCleaner({required Vector2 position}) : super(position: position, size: Vector2(50, 50), priority: 10) { anchor = Anchor.center; }
  @override
  Future<void> onLoad() async {
    sprite = await gameRef.loadSprite('siwoo.png');
    final random = Random();
    velocity = Vector2(random.nextDouble() - 0.5, random.nextDouble() - 0.5).normalized() * speed;
    add(CircleHitbox());
  }
  @override
  void update(double dt) {
    super.update(dt);
    if (gameRef.isGameOver) return;
    position += velocity * dt;
    if (position.x < size.x / 2 || position.x > gameRef.size.x - size.x / 2) { velocity.x *= -1; position.x = position.x.clamp(size.x / 2, gameRef.size.x - size.x / 2); }
    if (position.y < size.y / 2 || position.y > gameRef.size.y - size.y / 2) { velocity.y *= -1; position.y = position.y.clamp(size.y / 2, gameRef.size.y - size.y / 2); }
  }
  @override
  void onCollisionStart(Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is Sock) { gameRef.increaseScore(); other.removeFromParent(); }
  }
}

class GoldenCar extends SpriteComponent with HasGameRef<SockGame> {
  late Vector2 velocity;
  final double carSpeed = 400.0;
  GoldenCar() : super(size: Vector2(120, 70), priority: -1);
  @override
  Future<void> onLoad() async {
    sprite = await gameRef.loadSprite('goldenCar.png');
    final random = Random();
    int side = random.nextInt(4);
    switch (side) {
      case 0: position = Vector2(-size.x, random.nextDouble() * gameRef.size.y); velocity = Vector2(carSpeed, 0); angle = 0; break;
      case 1: position = Vector2(gameRef.size.x + size.x, random.nextDouble() * gameRef.size.y); velocity = Vector2(-carSpeed, 0); angle = pi; break;
      case 2: position = Vector2(random.nextDouble() * gameRef.size.x, -size.y); velocity = Vector2(0, carSpeed); angle = pi / 2; break;
      case 3: position = Vector2(random.nextDouble() * gameRef.size.x, gameRef.size.y + size.y); velocity = Vector2(0, -carSpeed); angle = -pi / 2; break;
    }
  }
  @override
  void update(double dt) {
    super.update(dt);
    position += velocity * dt;
    if (position.x < -size.x * 3 || position.x > gameRef.size.x + size.x * 3 || position.y < -size.y * 3 || position.y > gameRef.size.y + size.y * 3) removeFromParent();
  }
}

class Character extends SpriteComponent with HasGameRef<SockGame> {
  final Random _random = Random();
  Vector2 velocity = Vector2.zero();
  double spawnTimer = 0;
  late double speedMultiplier;
  late double spawnInterval;

  // [수정] 상단 UI 영역 제한 (ST: 1 텍스트 높이 고려)
  static const double topLimitHeight = 80.0;
  static const double bottomLimitHeight = 180.0;

  Character() : super(priority: 0) { size = Vector2(70, 90); anchor = Anchor.center; }
  @override
  Future<void> onLoad() async {
    sprite = await gameRef.loadSprite('lea.png');
    speedMultiplier = gameRef.baseSpeed;
    spawnInterval = gameRef.baseSpawnInterval;
  }
  @override
  void onMount() {
    position = Vector2(gameRef.size.x / 2, gameRef.size.y / 2);
    _setRandomVelocity();
    super.onMount();
  }
  void increaseDifficulty() {
    speedMultiplier *= 1.2;
    spawnInterval /= 1.2;
    _setRandomVelocity();
  }
  void _setRandomVelocity() { velocity = Vector2(_random.nextDouble() - 0.5, _random.nextDouble() - 0.5).normalized() * speedMultiplier; }
  @override
  void update(double dt) {
    if (gameRef.isGameOver) return;
    super.update(dt);
    position += velocity * dt;

    if (position.x < size.x / 2) { position.x = size.x / 2; velocity.x *= -1; }
    else if (position.x > gameRef.size.x - size.x / 2) { position.x = gameRef.size.x - size.x / 2; velocity.x *= -1; }

    // [수정] 상단 이동 제한 (UI 영역 위로 못 올라감)
    if (position.y < topLimitHeight) {
      position.y = topLimitHeight;
      velocity.y *= -1;
    }

    // 하단 이동 제한
    double bottomBoundary = gameRef.size.y - bottomLimitHeight;
    if (position.y > bottomBoundary) {
      position.y = bottomBoundary;
      velocity.y *= -1;
    }

    if (gameRef.remainingTime > 1.0) {
      spawnTimer += dt;
      if (spawnTimer >= spawnInterval) {
        gameRef.add(Sock(position: position.clone()));
        spawnTimer = 0;
        if (_random.nextDouble() > 0.6) _setRandomVelocity();
      }
    }
  }
}

class Sock extends SpriteComponent with TapCallbacks, HasGameRef<SockGame>, CollisionCallbacks {
  Sock({required Vector2 position}) : super(position: position, size: Vector2(50, 50), priority: 5) { anchor = Anchor.center; }
  @override
  Future<void> onLoad() async { sprite = await gameRef.loadSprite('socks.jpg'); add(CircleHitbox()); }
  @override
  void onTapDown(TapDownEvent event) { if (!gameRef.isGameOver) { gameRef.increaseScore(); removeFromParent(); } }
}

class ArrowButton extends TextComponent with TapCallbacks {
  final bool isUp;
  final VoidCallback onTap;
  ArrowButton({required this.isUp, required Vector2 position, required this.onTap}) : super(text: isUp ? ' ▲ ' : ' ▼ ', position: position, anchor: Anchor.center, textRenderer: TextPaint(style: const TextStyle(fontSize: 40, color: Colors.black)));
  @override
  void onTapDown(TapDownEvent event) => onTap();
}

class StartButton extends TextComponent with TapCallbacks {
  final VoidCallback onTap;
  StartButton({required Vector2 position, required this.onTap}) : super(text: ' 게임 시작 ', position: position, anchor: Anchor.center, textRenderer: TextPaint(style: const TextStyle(fontSize: 32, color: Colors.white, backgroundColor: Colors.green)));
  @override
  void onTapDown(TapDownEvent event) => onTap();
}

class RestartButton extends TextComponent with TapCallbacks, HasGameRef<SockGame> {
  RestartButton({required Vector2 position}) : super(text: ' 메뉴로 돌아가기 ', position: position, anchor: Anchor.center, priority: 110, textRenderer: TextPaint(style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white, backgroundColor: Colors.red.shade700)));
  @override
  void onTapDown(TapDownEvent event) => gameRef.resetToMenu();
}

class NextStageButton extends TextComponent with TapCallbacks, HasGameRef<SockGame> {
  NextStageButton({required Vector2 position}) : super(text: ' 다음 단계로 > ', position: position, anchor: Anchor.center, priority: 110, textRenderer: TextPaint(style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white, backgroundColor: Colors.blue.shade700)));
  @override
  void onTapDown(TapDownEvent event) => gameRef.showMathQuiz();
}