import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../game/battle_models.dart';
import '../../game/game_constants.dart';
import '../../game/game_controller.dart';
import '../../game/sprite_cache.dart';
import '../battle/battle_canvas.dart';
import '../widgets/game_ui.dart';

class BattleScreen extends StatefulWidget {
  final GameController controller;
  final SpriteCache sprites;

  const BattleScreen({
    super.key,
    required this.controller,
    required this.sprites,
  });

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  Offset? _lastSwipePt;
  int? _draggingSlot;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final b = c.battle;
    if (b == null) return const SizedBox.shrink();

    final isVault = c.screen == AppScreen.vault && b.vault != null;
    final mq = MediaQuery.of(context);
    final m = BattleLayoutMetrics.compute(mq.size, mq.padding);

    return Stack(
      children: [
        Column(
          children: [
            // 1. Top Info Bar (gradient extends seamlessly behind status bar / notch)
            isVault
                ? _buildVaultTopBar(c, b.vault!, m)
                : _buildBattleTopBar(c, m),

            // 2. Battlefield / Vault Arena (adaptive height, full-bleed on wide screens)
            SizedBox(
              width: m.screenWidth,
              height: m.arenaHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (m.arenaLeft > 0) ...[
                    Image.asset(
                      GameConstants.artPaths[67],
                      fit: BoxFit.cover,
                    ),
                    Container(
                      color: const Color(0x8812061E),
                    ),
                  ],
                  Center(
                    child: SizedBox(
                      width: m.arenaWidth,
                      height: m.arenaHeight,
                      child: isVault
                          ? _buildVaultArena(c, m)
                          : _buildBattleArena(c, b, m),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Lower Controls (Battle controls OR Vault Key Deck, extends into safeBottom)
            if (isVault)
              Expanded(child: _buildVaultDeck(c, b.vault!, m))
            else
              Expanded(child: _buildBattleControls(c, b, m)),
          ],
        ),

        // Vault countdown progress strip right below top bar
        if (isVault && b.vault != null)
          Positioned(
            top: m.arenaTop - 4,
            left: 0,
            right: 0,
            height: 5,
            child: Container(
              color: const Color(0xFF130820),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (b.vault!.remainingMs / GameConstants.vaultTotalMs)
                    .clamp(0.0, 1.0),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFFF512A), Color(0xFFFFDA44)],
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Battle status hint strip at bottom of arena
        if (!isVault)
          Positioned(
            top: m.arenaBottom - 21,
            left: m.arenaLeft,
            width: m.arenaWidth,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                color: const Color(0xDE170B22),
                child: Text(
                  _statusHintText(c, b),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFFE2AF),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),

        // Four-step interactive Tutorial Banner
        if (!isVault && c.tutorialStep > 0)
          Positioned(
            top: m.arenaTop + m.arenaHeight * 0.34,
            left: m.arenaLeft + 24,
            width: m.arenaWidth - 48,
            child: _buildTutorialBanner(c),
          ),

        // Post-clear Sweep Coin Collection Overlay
        if (!isVault && b.sweeping)
          Positioned(
            top: m.sweepTop,
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildSweepOverlay(c, b, m),
          ),

        // Full-screen Sky Overlay (flying boss bombs, slot explosions, flying coins)
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: SkyEffectsPainter(
                controller: c,
                sprites: widget.sprites,
                metrics: m,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBattleTopBar(GameController c, BattleLayoutMetrics m) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(top: m.safeTop),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFA140924), Color(0xBE2A103B)],
        ),
        border: Border(
          bottom: BorderSide(color: Color(0xFFD39350), width: 2),
        ),
      ),
      child: Center(
        child: SizedBox(
          width: m.arenaWidth,
          height: m.topBarContentHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CoinPill(gold: c.profile.gold, onTap: c.openRecords),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${c.isTrial ? 'TRIAL · ' : ''}${c.currentEraTitle}',
                      style: const TextStyle(
                        color: GamePalette.textSubtle,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Wave ${c.profile.wave}',
                      style: const TextStyle(
                        color: GamePalette.textCream,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                ObsidianButton(
                  width: 48,
                  height: m.compact ? 40 : 44,
                  borderRadius: 13,
                  padding: EdgeInsets.zero,
                  onTap: c.openPause,
                  child: const Text(
                    'Ⅱ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVaultTopBar(GameController c, VaultState v, BattleLayoutMetrics m) {
    final sec = math.max(0, (v.remainingMs / 1000.0).ceil());
    final urgent = v.remainingMs <= 5000.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(top: m.safeTop),
      decoration: const BoxDecoration(
        color: Color(0xFF200E2A),
        border: Border(
          bottom: BorderSide(color: Color(0xFFD39350), width: 2),
        ),
      ),
      child: Center(
        child: SizedBox(
          width: m.arenaWidth,
          height: m.topBarContentHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CoinPill(gold: c.profile.gold),
                Text(
                  '${sec}s',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: m.compact ? 25 : 28,
                    fontWeight: FontWeight.w900,
                    color: urgent ? const Color(0xFFFF7467) : GamePalette.textGold,
                    shadows: const [
                      Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 4),
                    ],
                  ),
                ),
                Text(
                  '${v.openedCount} / ${GameConstants.vaultChestCount}',
                  style: const TextStyle(
                    color: GamePalette.textCream,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBattleArena(GameController c, BattleState b, BattleLayoutMetrics m) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (details) {
        final p = m.screenLocalToArenaLogical(details.localPosition);
        _lastSwipePt = p;
        c.grabCoinsAlongSegment(p.dx, p.dy, p.dx, p.dy);
      },
      onPanUpdate: (details) {
        final p = m.screenLocalToArenaLogical(details.localPosition);
        final prev = _lastSwipePt ?? p;
        c.grabCoinsAlongSegment(prev.dx, prev.dy, p.dx, p.dy);
        _lastSwipePt = p;
      },
      onPanEnd: (_) => _lastSwipePt = null,
      onPanCancel: () => _lastSwipePt = null,
      onTapDown: (details) {
        final p = m.screenLocalToArenaLogical(details.localPosition);
        c.grabCoinsAlongSegment(p.dx, p.dy, p.dx, p.dy);
      },
      child: CustomPaint(
        size: Size(m.arenaWidth, m.arenaHeight),
        painter: BattlefieldPainter(
          controller: c,
          sprites: widget.sprites,
        ),
      ),
    );
  }

  Widget _buildVaultArena(GameController c, BattleLayoutMetrics m) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) {
        final p = m.screenLocalToArenaLogical(details.localPosition);
        c.tapVaultField(p.dx, p.dy);
      },
      child: CustomPaint(
        size: Size(m.arenaWidth, m.arenaHeight),
        painter: VaultFieldPainter(
          controller: c,
          sprites: widget.sprites,
        ),
      ),
    );
  }

  Widget _buildBattleControls(GameController c, BattleState b, BattleLayoutMetrics m) {
    final maxHp = c.currentMaxWallHp;
    final hpRatio = (b.hp / maxHp).clamp(0.0, 1.0);
    final isDanger = hpRatio < 0.20;
    final isWarn = !isDanger && hpRatio < 0.50;
    final railBtnH = m.compact ? 48.0 : 55.0;
    final gridSpacing = m.compact ? 4.0 : 5.0;
    final bottomBtnH = m.compact ? 66.0 : 76.0;

    return Container(
      width: double.infinity,
      color: const Color(0xFF1C0C22),
      padding: EdgeInsets.only(bottom: m.safeBottom),
      child: Center(
        child: SizedBox(
          width: m.arenaWidth,
          child: Column(
            children: [
              // Wall HP Bar
              SizedBox(
                height: m.hpBarHeight,
                child: Center(
                  child: Container(
                    width: 366,
                    height: m.compact ? 22 : 24,
                    decoration: BoxDecoration(
                      color: const Color(0xFF170819),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFEFB34A), width: 2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: hpRatio,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: isDanger
                                        ? const [Color(0xFFFF7462), Color(0xFFC61729)]
                                        : isWarn
                                            ? const [Color(0xFFFFDC63), Color(0xFFEE8008)]
                                            : const [Color(0xFFAFFF64), Color(0xFF299B50)],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Text(
                            'Wall ${c.profile.wallLevel}    ${math.max(0, b.hp.round())} / $maxHp',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: m.compact ? 12.5 : 13.5,
                              fontWeight: FontWeight.w900,
                              shadows: const [
                                Shadow(color: Colors.black, offset: Offset(0, 1), blurRadius: 3),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 5 Golden Equipment Slots Rack
              Container(
                height: m.rackHeight,
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                decoration: const BoxDecoration(
                  color: Color(0xFF401A30),
                  border: Border.symmetric(
                    horizontal: BorderSide(color: Color(0xFFBD6A3F), width: 2),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(5, (i) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: i < 4 ? 7 : 0),
                        child: _buildSlotTile(c, b, i, compact: m.compact),
                      ),
                    );
                  }),
                ),
              ),

              // Mid Area: Left Rail | 3x3 Storage Grid | Right Rail
              SizedBox(
                height: m.midAreaHeight,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: m.compact ? 4 : 5,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Left Rail
                      SizedBox(
                        width: 102,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildRailButton(
                              artIndex: 46,
                              label: 'Wheel',
                              height: railBtnH,
                              iconSize: m.compact ? 24 : 28,
                              onTap: c.openWheel,
                            ),
                            _buildRailButton(
                              artIndex: 57,
                              label: c.profile.healCount > 0
                                  ? 'Heal ×${c.profile.healCount}'
                                  : 'Repair',
                              height: railBtnH,
                              iconSize: m.compact ? 24 : 28,
                              onTap: c.tutorialStep > 0
                                  ? null
                                  : () => c.promptUseBattleItem(0),
                            ),
                            _buildRailButton(
                              label: 'Sell',
                              height: railBtnH,
                              iconSize: m.compact ? 24 : 28,
                              onTap: (c.tutorialStep > 0 || b.isRift)
                                  ? null
                                  : c.promptSellSelected,
                            ),
                          ],
                        ),
                      ),

                      // Central 3x3 Storage Grid
                      SizedBox(
                        width: m.gridSize,
                        height: m.gridSize,
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: gridSpacing,
                            crossAxisSpacing: gridSpacing,
                          ),
                          itemCount: 9,
                          itemBuilder: (context, idx) =>
                              _buildSlotTile(c, b, idx + 5, compact: m.compact),
                        ),
                      ),

                      // Right Rail
                      SizedBox(
                        width: 102,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildRailButton(
                              artIndex: 56,
                              label: b.powerRemaining > 0
                                  ? '2× ${b.powerRemaining.ceil()}s'
                                  : c.profile.powerCount > 0
                                      ? 'Boost ×${c.profile.powerCount}'
                                      : 'Boost',
                              height: railBtnH,
                              iconSize: m.compact ? 24 : 28,
                              highlight: b.powerRemaining > 0,
                              onTap: c.tutorialStep > 0
                                  ? null
                                  : () => c.promptUseBattleItem(1),
                            ),
                            _buildRailButton(
                              artIndex: 48,
                              label: 'Shop',
                              height: railBtnH,
                              iconSize: m.compact ? 24 : 28,
                              onTap: c.openShop,
                            ),
                            _buildRailButton(
                              label: 'Auto fit',
                              height: railBtnH,
                              iconSize: m.compact ? 24 : 28,
                              onTap: (c.tutorialStep > 0 || b.isRift || b.isBoss)
                                  ? null
                                  : c.autoFitWeapons,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Tools Row (Forge | Buy | Wall)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 1, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 17,
                        child: _buildForgeButton(c, b, height: bottomBtnH, compact: m.compact),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 10,
                        child: _buildBuyButton(c, b, height: bottomBtnH, compact: m.compact),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 9,
                        child: _buildWallUpgradeButton(
                          c,
                          b,
                          isWarn,
                          isDanger,
                          height: bottomBtnH,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlotTile(
    GameController c,
    BattleState b,
    int index, {
    bool compact = false,
  }) {
    final tier = c.profile.slots[index];
    final isRack = index < 5;
    final hasBomb = b.hasBomb(index);
    final fuseSec = hasBomb ? b.bombLoad[index] : 0.0;
    final urgentFuse = isRack && hasBomb && fuseSec <= 2.0;

    final tutorialPick =
        (c.tutorialStep == 2 || c.tutorialStep == 4) && (index == 2 || index == 5);
    final isSelected = c.selectedSlot == index || tutorialPick;

    // Highlight valid merge or bomb drop destinations
    final activeSource = _draggingSlot ?? (c.selectedSlot >= 0 ? c.selectedSlot : null);
    bool isMatch = false;
    if (activeSource != null && activeSource != index) {
      if (b.isRaid && activeSource >= 5 && b.hasBomb(activeSource)) {
        isMatch = isRack && !hasBomb;
      } else if (!b.isBombRift &&
          !hasBomb &&
          !b.hasBomb(activeSource) &&
          c.profile.slots[activeSource] > 0 &&
          c.profile.slots[activeSource] == tier &&
          tier < GameConstants.maxWeaponTier) {
        isMatch = true;
      }
    }

    final bounce = b.slotMergeBounce[index];
    final recoil = isRack ? b.laneRecoil[index] : 0.0;

    final canDrag = !b.sweeping &&
        !c.hasModal &&
        !(b.isRift && !b.isBombRift) &&
        ((hasBomb && !isRack) || (!hasBomb && !b.isBombRift && tier > 0));

    final tileContent = _SlotVisual(
      index: index,
      tier: tier,
      isRack: isRack,
      hasBomb: hasBomb,
      fuseSec: fuseSec,
      urgentFuse: urgentFuse,
      isSelected: isSelected,
      isMatch: isMatch,
      bounce: bounce,
      recoil: recoil,
      time: b.time,
      compact: compact,
    );

    final draggableChild = canDrag
        ? Draggable<int>(
            data: index,
            onDragStarted: () => setState(() => _draggingSlot = index),
            onDragEnd: (_) => setState(() => _draggingSlot = null),
            onDraggableCanceled: (_, _) => setState(() => _draggingSlot = null),
            feedback: Material(
              color: Colors.transparent,
              child: Transform.scale(
                scale: 1.15,
                child: Image.asset(
                  GameConstants.artPaths[hasBomb ? 54 : tier - 1],
                  width: 58,
                  height: 58,
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.35, child: tileContent),
            child: tileContent,
          )
        : tileContent;

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onAcceptWithDetails: (details) => c.handleSlotDrop(details.data, index),
      builder: (context, candidateData, rejectedData) {
        final hovering = candidateData.isNotEmpty;
        return GestureDetector(
          onTap: () => c.handleSlotTap(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 80),
            decoration: hovering
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0xCC9BFF54),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ],
                  )
                : null,
            child: draggableChild,
          ),
        );
      },
    );
  }

  Widget _buildRailButton({
    int? artIndex,
    required String label,
    VoidCallback? onTap,
    bool highlight = false,
    double height = 55,
    double iconSize = 28,
  }) {
    return ObsidianButton(
      width: 102,
      height: height,
      borderRadius: 13,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      glow: highlight,
      glowColor: const Color(0xFFFFD84D),
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (artIndex != null) ...[
            Image.asset(GameConstants.artPaths[artIndex], width: iconSize, height: iconSize),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForgeButton(
    GameController c,
    BattleState b, {
    double height = 76,
    bool compact = false,
  }) {
    final locked = b.isRift;
    final strikes = c.currentForgeStrikes;
    final taps = b.forgeTaps.clamp(0, strikes);
    final pct = (taps / strikes).clamp(0.0, 1.0);
    final tutorialHighlight = c.tutorialStep == 1 || c.tutorialStep == 3;
    final strikeElapsed = b.time - b.lastForgeStrikeTime;

    return GestureDetector(
      onTap: locked ? null : c.tapForge,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const RadialGradient(
            center: Alignment(-0.45, 0.35),
            radius: 1.15,
            colors: [Color(0xFF9C3724), Color(0xFF471A2E), Color(0xFF261021)],
          ),
          border: Border.all(
            color: tutorialHighlight
                ? const Color(0xFFFFF986)
                : const Color(0xFFFFE384),
            width: tutorialHighlight ? 3.5 : 2.5,
          ),
          boxShadow: [
            const BoxShadow(
              color: Color(0xFF6A1408),
              offset: Offset(0, 3),
              blurRadius: 0,
            ),
            if (tutorialHighlight)
              const BoxShadow(
                color: Color(0xCCFFAA22),
                blurRadius: 16,
                spreadRadius: 1,
              ),
          ],
        ),
        child: Opacity(
          opacity: locked ? 0.55 : 1.0,
          child: Row(
            children: [
              SizedBox(
                width: compact ? 78 : 88,
                height: compact ? 58 : 68,
                child: CustomPaint(
                  painter: ForgeAnvilPainter(
                    locked: locked,
                    taps: taps,
                    totalStrikes: strikes,
                    strikeElapsed: strikeElapsed,
                    weaponPreview: widget.sprites.getBase(c.currentForgeTier - 1),
                    hammerImage: widget.sprites.getBase(9),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Forge T${c.currentForgeTier}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      locked ? 'Sealed' : 'Free · $taps/$strikes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFFFEB9E),
                        fontSize: 11.5,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFF591638),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: pct,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFE46D),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBuyButton(
    GameController c,
    BattleState b, {
    double height = 76,
    bool compact = false,
  }) {
    final disabled = b.isRift || c.tutorialStep > 0;
    final cost = c.currentBuyPrice;
    final poor = c.profile.gold < cost;

    return ObsidianButton(
      height: height,
      borderRadius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      onTap: disabled ? null : () => c.buyWeapon(free: false),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            GameConstants.artPaths[c.currentOfferTier - 1],
            width: compact ? 30 : 34,
            height: compact ? 30 : 34,
          ),
          const SizedBox(width: 2),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Buy T${c.currentOfferTier}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(GameConstants.artPaths[51], width: 16, height: 16),
                    const SizedBox(width: 2),
                    Text(
                      '$cost',
                      style: TextStyle(
                        color: poor
                            ? const Color(0xFFFF9087)
                            : const Color(0xFFFFEB9E),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWallUpgradeButton(
    GameController c,
    BattleState b,
    bool isWarn,
    bool isDanger, {
    double height = 76,
  }) {
    final pulse = isDanger
        ? (0.5 + 0.5 * math.sin(b.time * 14.0))
        : isWarn
            ? (0.5 + 0.5 * math.sin(b.time * 6.5))
            : 0.0;
    final borderCol = isDanger
        ? Color.lerp(const Color(0xFFEDAF64), GamePalette.dangerRed, pulse)!
        : isWarn
            ? Color.lerp(const Color(0xFFEDAF64), GamePalette.warnOrange, pulse)!
            : const Color(0xFFEDAF64);

    return ObsidianButton(
      height: height,
      borderRadius: 15,
      borderColor: borderCol,
      glow: isWarn || isDanger,
      glowColor: isDanger ? GamePalette.dangerRed : GamePalette.warnOrange,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      onTap: c.tutorialStep > 0 ? null : c.upgradeWall,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Wall ${c.profile.wallLevel}',
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(GameConstants.artPaths[51], width: 16, height: 16),
              const SizedBox(width: 2),
              Text(
                '${c.currentWallUpgradeCost}',
                style: TextStyle(
                  color: c.profile.gold < c.currentWallUpgradeCost
                      ? const Color(0xFFFF9087)
                      : const Color(0xFFFFEB9E),
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialBanner(GameController c) {
    const prompts = [
      '',
      'Tap Forge four times for a free blade.',
      'Drag the blade to lane 3.',
      'Forge one more blade.',
      'Drag it onto lane 3 to merge.',
    ];
    final text = prompts[c.tutorialStep.clamp(1, 4)];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xF5220F2B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFC859), width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0xAA000000), blurRadius: 16),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${c.tutorialStep}/4 · $text',
              style: const TextStyle(
                color: Color(0xFFFFDF89),
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: c.skipTutorial,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x44FFFFFF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Skip',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSweepOverlay(
    GameController c,
    BattleState b,
    BattleLayoutMetrics m,
  ) {
    final remain = b.groundCoinsTotal;
    return Container(
      padding: EdgeInsets.only(bottom: m.safeBottom),
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          colors: [Color(0xFF552142), Color(0xFF18091F)],
          radius: 0.9,
        ),
        border: Border(
          top: BorderSide(color: Color(0xFFDF9847), width: 3),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'WAVE CLEAR',
            style: TextStyle(
              color: Color(0xFFFFE895),
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 3.0,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Swipe to collect',
            style: TextStyle(
              fontFamily: 'Georgia',
              color: GamePalette.textGold,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            remain > 0
                ? '$remain coins left on the ground'
                : 'All coins collected',
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          FireButton(
            label: b.isRaid ? 'Enter Vault' : 'Continue',
            width: 236,
            height: 56,
            fontSize: 20,
            onTap: c.requestEndSweep,
          ),
        ],
      ),
    );
  }

  Widget _buildVaultDeck(GameController c, VaultState v, BattleLayoutMetrics m) {
    final masterLeft = c.profile.masterKeys;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        14,
        m.compact ? 8 : 12,
        14,
        m.safeBottom + (m.compact ? 6 : 8),
      ),
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.1,
          colors: [Color(0xFF49244C), Color(0xFF15091E)],
        ),
        border: Border(
          top: BorderSide(color: Color(0xFFEFA34E), width: 2.5),
        ),
      ),
      child: Center(
        child: SizedBox(
          width: m.arenaWidth - 28,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'TREASURE HUNT',
                style: TextStyle(
                  color: Color(0xFFFFE895),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3.0,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Try a key on a chest',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  color: GamePalette.textGold,
                  fontSize: m.compact ? 20 : 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                v.statusText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: GamePalette.textCream,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: m.compact ? 8 : 12),

              // Four Key Selector Buttons
              Row(
                children: List.generate(4, (i) {
                  final chosen = v.chosenKey == i;
                  final gem = GameConstants.keyColors[i];
                  final label = i == 3
                      ? (masterLeft > 0 ? 'Any ×$masterLeft' : 'Master')
                      : GameConstants.keyNames[i];
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i < 3 ? 7 : 0),
                      child: GestureDetector(
                        onTap: () => c.chooseVaultKey(i),
                        child: Container(
                          height: m.compact ? 66 : 76,
                          decoration: BoxDecoration(
                            color: const Color(0xFF251434),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: chosen ? gem : const Color(0xFF805869),
                              width: chosen ? 2.5 : 2,
                            ),
                            boxShadow: chosen
                                ? [
                                    BoxShadow(
                                      color: gem.withValues(alpha: 0.55),
                                      blurRadius: 12,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GemKeyIcon(
                                keyIndex: i,
                                width: m.compact ? 48 : 54,
                                height: m.compact ? 30 : 35,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                label,
                                style: TextStyle(
                                  color: gem,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),

              SizedBox(height: m.compact ? 8 : 12),

              // Ad-Free Master Key Action Button
              FireButton(
                label: masterLeft > 0
                    ? 'Master Key · $masterLeft left'
                    : v.freeMasterGranted
                        ? 'Master Key · Used'
                        : 'Claim Master Key · 5 uses',
                width: 274,
                height: m.compact ? 44 : 48,
                fontSize: 15.5,
                onTap: (masterLeft > 0 || !v.freeMasterGranted)
                    ? c.claimFreeVaultMasterKeys
                    : null,
              ),
              const SizedBox(height: 5),
              const Text(
                'Master Key unlocks any chest immediately.',
                style: TextStyle(
                  color: GamePalette.textSubtle,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statusHintText(GameController c, BattleState b) {
    if (b.sweeping) return 'Tap or swipe to collect coins';
    if (b.isRaid) {
      final count = b.storedBombCount;
      return 'Forge $count/9 · ${b.anyArmedBomb ? 'Tap FIRE before the fuse burns out' : 'Drag bombs to gold slots'}';
    }
    if (b.isRift) return 'Five cores · forge sealed';
    if (b.powerRemaining > 0) {
      return 'Double damage · ${b.powerRemaining.ceil()}s';
    }
    if (c.selectedSlot >= 0 && c.profile.slots[c.selectedSlot] > 0) {
      final name = GameConstants.cardNames[c.profile.slots[c.selectedSlot] - 1];
      return '$name · Tap destination or Sell';
    }
    if (b.drops.isNotEmpty) {
      return 'Swipe to collect · ${b.groundCoinsTotal} on the ground';
    }
    return 'One weapon per lane · Merge matching tiers';
  }
}

class _SlotVisual extends StatelessWidget {
  final int index;
  final int tier;
  final bool isRack;
  final bool hasBomb;
  final double fuseSec;
  final bool urgentFuse;
  final bool isSelected;
  final bool isMatch;
  final double bounce;
  final double recoil;
  final double time;
  final bool compact;

  const _SlotVisual({
    required this.index,
    required this.tier,
    required this.isRack,
    required this.hasBomb,
    required this.fuseSec,
    required this.urgentFuse,
    required this.isSelected,
    required this.isMatch,
    required this.bounce,
    required this.recoil,
    required this.time,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final scale = 1.0 + math.sin(bounce * math.pi) * 0.18;
    final urgentFlash = urgentFuse ? (0.5 + 0.5 * math.sin(time * 18.0)) : 0.0;
    final weaponIconSize = compact ? (isRack ? 38.0 : 35.0) : (isRack ? 44.0 : 42.0);
    final bombIconSize = compact ? (isRack ? 32.0 : 35.0) : (isRack ? 38.0 : 42.0);

    Color borderCol = isRack
        ? const Color(0xFFE4A54A)
        : const Color(0xFF8C5372);
    if (hasBomb) {
      borderCol = urgentFuse
          ? Color.lerp(const Color(0xFFFF993E), const Color(0xFFFF2820), urgentFlash)!
          : const Color(0xFFFF993E);
    } else if (isMatch) {
      borderCol = GamePalette.mergeGreen;
    } else if (isSelected) {
      borderCol = const Color(0xFFFFF986);
    }

    return SizedBox.expand(
      child: Transform.scale(
        scale: scale,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(isRack ? 11 : 10),
            image: hasBomb
                ? null
                : DecorationImage(
                    image: AssetImage(
                      isRack
                          ? GameConstants.uiSlotGold
                          : GameConstants.uiSlotStorage,
                    ),
                    fit: BoxFit.fill,
                  ),
            gradient: hasBomb
                ? const RadialGradient(
                    colors: [Color(0xFFAC3928), Color(0xFF220E1C)],
                  )
                : null,
            border: (hasBomb || isSelected || isMatch || urgentFuse)
                ? Border.all(
                    color: borderCol,
                    width: isSelected || isMatch || urgentFuse ? 2.6 : 1.8,
                  )
                : null,
            boxShadow: [
              if (isSelected)
                const BoxShadow(
                  color: Color(0xCCFFAA22),
                  blurRadius: 14,
                  spreadRadius: 1,
                ),
              if (isMatch)
                const BoxShadow(
                  color: Color(0x9975FF44),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              if (urgentFuse)
                BoxShadow(
                  color: const Color(0xFFFF3A18)
                      .withValues(alpha: 0.4 + urgentFlash * 0.5),
                  blurRadius: 14,
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(isRack ? 10 : 9),
            child: Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                // Lane number badge 1..5 in top-left of rack slots
                if (isRack)
                  Positioned(
                    left: 6,
                    top: 4,
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Color(0xFFFFD898),
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        shadows: [
                          Shadow(color: Colors.black, blurRadius: 3),
                        ],
                      ),
                    ),
                  ),

                // Underlying weapon (dimmed if covered by a bomb)
                if (tier > 0)
                  Center(
                    child: Opacity(
                      opacity: hasBomb ? 0.28 : 1.0,
                      child: Transform.translate(
                        offset: Offset(0, -recoil * 8.0),
                        child: Transform.rotate(
                          angle: -recoil * 0.45,
                          child: Image.asset(
                            GameConstants.artPaths[tier - 1],
                            width: weaponIconSize,
                            height: weaponIconSize,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  )
                else if (!hasBomb)
                  const Center(
                    child: Text(
                      '+',
                      style: TextStyle(
                        color: Color(0x88AE819A),
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                // Weapon tier badge in bottom-right
                if (tier > 0 && !hasBomb)
                  Positioned(
                    right: 5,
                    bottom: 4,
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xDD240C24),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '$tier',
                        style: const TextStyle(
                          color: GamePalette.textGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),

                // Bomb icon + FIRE countdown banner
                if (hasBomb) ...[
                  Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isRack ? 10 : 0),
                      child: Image.asset(
                        GameConstants.artPaths[54],
                        width: bombIconSize,
                        height: bombIconSize,
                      ),
                    ),
                  ),
                  if (isRack)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        color: const Color(0xE0B62613),
                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                        child: Text(
                          'FIRE ${fuseSec.ceil()}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
