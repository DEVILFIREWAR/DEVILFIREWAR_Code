import 'package:material_ui/material_ui.dart';
import '../../game/game_constants.dart';
import '../../game/game_controller.dart';
import '../screens/privacy_policy_screen.dart';
import '../widgets/game_ui.dart';

class GameModalOverlay extends StatefulWidget {
  final GameController controller;
  const GameModalOverlay({super.key, required this.controller});

  @override
  State<GameModalOverlay> createState() => _GameModalOverlayState();
}

class _GameModalOverlayState extends State<GameModalOverlay> {
  final TextEditingController _nickCtrl = TextEditingController();
  int _selectedTrialWave = 1;
  ModalKind _lastKind = ModalKind.none;

  @override
  void dispose() {
    _nickCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (!c.hasModal) {
      _lastKind = ModalKind.none;
      return const SizedBox.shrink();
    }

    if (_lastKind != c.activeModal) {
      _lastKind = c.activeModal;
      if (c.activeModal == ModalKind.profile) {
        _nickCtrl.text = c.profile.name;
      }
    }

    final onClose = c.modalDismissible ? c.closeModal : null;

    switch (c.activeModal) {
      case ModalKind.none:
        return const SizedBox.shrink();
      case ModalKind.profile:
        return _buildProfileModal(c, onClose);
      case ModalKind.records:
        return _buildRecordsModal(c, onClose);
      case ModalKind.settings:
        return _buildSettingsModal(context, c, onClose);
      case ModalKind.help:
        return _buildHelpModal(c, onClose);
      case ModalKind.daily:
        return _buildDailyModal(c, onClose);
      case ModalKind.wheel:
        return _buildWheelModal(c, onClose);
      case ModalKind.wheelClaim:
        return _buildWheelClaimModal(c, onClose);
      case ModalKind.shop:
        return _buildShopModal(c, onClose);
      case ModalKind.collection:
        return _buildCollectionModal(c, onClose);
      case ModalKind.cardDetail:
        return _buildCardDetailModal(c);
      case ModalKind.trials:
        return _buildTrialsModal(c, onClose);
      case ModalKind.riftIntro:
        return _buildRiftIntroModal(c);
      case ModalKind.paused:
        return _buildPausedModal(c, onClose);
      case ModalKind.sellConfirm:
        return _buildSellConfirmModal(c, onClose);
      case ModalKind.useItem:
        return _buildUseItemModal(c, onClose);
      case ModalKind.leaveCoins:
        return _buildLeaveCoinsModal(c, onClose);
      case ModalKind.waveClear:
        return _buildWaveClearModal(c);
      case ModalKind.ordinaryChest:
        return _buildOrdinaryChestModal(c);
      case ModalKind.victory:
        return _buildVictoryModal(c);
      case ModalKind.defeat:
        return _buildDefeatModal(c);
    }
  }

  Widget _buildProfileModal(GameController c, VoidCallback? onClose) {
    return GameModalFrame(
      title: 'Profile',
      onClose: onClose,
      child: Column(
        children: [
          Image.asset(GameConstants.artPaths[c.profile.avatar], width: 78, height: 78),
          const SizedBox(height: 8),
          Text(
            'Local Save · ID ${c.profile.playerId}\nWave ${c.profile.wave} · ${c.profile.kills} kills',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nickCtrl,
            maxLength: 10,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: const Color(0xFF200E30),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFEDAF64), width: 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFFFE384), width: 2.5),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: GameConstants.profileAvatars.map((avatarIdx) {
              final active = c.profile.avatar == avatarIdx;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: ObsidianButton(
                  width: 62,
                  height: 62,
                  borderColor: active ? const Color(0xFFFFE58A) : const Color(0xFF9C6658),
                  glow: active,
                  glowColor: GamePalette.warnOrange,
                  padding: const EdgeInsets.all(6),
                  onTap: () => c.selectAvatar(avatarIdx),
                  child: Image.asset(GameConstants.artPaths[avatarIdx], width: 42, height: 42),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          FireButton(
            label: 'Save',
            width: 220,
            height: 50,
            onTap: () => c.updateProfileInfo(
              rawName: _nickCtrl.text,
              avatar: c.profile.avatar,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordsModal(GameController c, VoidCallback? onClose) {
    return GameModalFrame(
      title: 'Coin Records',
      onClose: onClose,
      child: Column(
        children: [
          Text(
            'Balance ${c.profile.gold}',
            style: const TextStyle(
              color: GamePalette.textGold,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          if (c.profile.logs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No coin transactions yet.',
                style: TextStyle(color: GamePalette.textSubtle, fontSize: 14),
              ),
            )
          else
            ...c.profile.logs.map((entry) {
              final positive = entry.delta >= 0;
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0x22FFFFFF)),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        entry.reason,
                        style: const TextStyle(
                          color: GamePalette.textCream,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${positive ? '+' : ''}${entry.delta} · ${entry.balanceAfter}',
                      style: TextStyle(
                        color: positive
                            ? GamePalette.textGold
                            : const Color(0xFFFF9A8C),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSettingsModal(
    BuildContext context,
    GameController c,
    VoidCallback? onClose,
  ) {
    Widget toggleRow(String label, bool value, VoidCallback onTap) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0x22FFFFFF))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: GamePalette.textCream,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            ObsidianButton(
              width: 82,
              height: 40,
              borderColor:
                  value ? const Color(0xFFFFDA75) : const Color(0xFF7B5774),
              onTap: onTap,
              child: Text(
                value ? 'ON' : 'OFF',
                style: TextStyle(
                  color: value ? const Color(0xFFFFE58A) : Colors.white70,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return GameModalFrame(
      title: 'Settings',
      onClose: onClose,
      child: Column(
        children: [
          toggleRow('Music', c.profile.music, c.toggleMusic),
          toggleRow('Sound FX', c.profile.sound, c.toggleSound),
          toggleRow('Vibration', c.profile.haptic, c.toggleHaptic),
          const SizedBox(height: 16),
          const Text(
            'Local Device Save · Offline Edition',
            style: TextStyle(
              color: GamePalette.textSubtle,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          FireButton(
            label: 'Privacy Policy',
            width: 248,
            height: 48,
            fontSize: 16,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrivacyPolicyScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          ObsidianButton(
            width: 248,
            height: 46,
            onTap: c.openHelp,
            child: const Text(
              'How to Play',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpModal(GameController c, VoidCallback? onClose) {
    Widget section(String heading, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [
              Text(
                heading,
                style: const TextStyle(
                  color: GamePalette.textGold,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: GamePalette.textCream,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        );

    return GameModalFrame(
      title: 'How to Play',
      onClose: onClose,
      child: Column(
        children: [
          section(
            '1 · Forge',
            'Tap Forge 4–8 times for a free weapon. Your strongest held weapon sets the tier. Buy two tiers higher instantly at the shown price. Drag matching tiers together to merge, or tap a weapon then its destination.',
          ),
          section(
            '2 · Defend',
            'Move weapons to the five gold slots. Each fires only up its lane. Red lanes need defenders. Select a weapon to sell it, and upgrade your wall to survive.',
          ),
          section(
            '3 · Rifts & Bosses',
            'Break five crystals before time runs out. During Boss and Bomb Rift waves, drag incoming bombs to a gold slot, then tap FIRE within 5s or lose that weapon. Nine stored bombs trigger Forge Overload.',
          ),
          section(
            '4 · Treasure & Wheel',
            'Tap or swipe over dropped coins. After Boss waves, try keys on unmarked chests for 45 seconds. Claim your free Master Key bonus for 5 universal unlocks. Spin the Rift Wheel every 3 minutes.',
          ),
          const SizedBox(height: 4),
          FireButton(
            label: 'Practice Tutorial',
            width: 244,
            height: 48,
            fontSize: 16,
            onTap: () => c.startTrial(wave: 1, practiceTutorial: true),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyModal(GameController c, VoidCallback? onClose) {
    final dayIdx = c.profile.dailyDays % 7;
    return GameModalFrame(
      title: 'Daily Reward',
      onClose: onClose,
      child: Column(
        children: [
          Image.asset(GameConstants.artPaths[45], width: 72, height: 72),
          const SizedBox(height: 8),
          ...List.generate(7, (i) {
            final claimed = i < dayIdx;
            final isNext = i == dayIdx;
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
              decoration: BoxDecoration(
                color: isNext ? const Color(0x33FFCA66) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: const Border(
                  bottom: BorderSide(color: Color(0x22FFFFFF)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Day ${i + 1}',
                    style: const TextStyle(
                      color: GamePalette.textCream,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${50 * (i + 1)} coins',
                    style: const TextStyle(
                      color: GamePalette.textGold,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(
                    width: 68,
                    child: Text(
                      claimed
                          ? 'Claimed'
                          : isNext
                              ? 'Next'
                              : '',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: claimed
                            ? const Color(0xFF8DF472)
                            : const Color(0xFFFFDF89),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 16),
          if (c.dailyClaimedToday)
            const Text(
              'Come back tomorrow',
              style: TextStyle(
                color: GamePalette.textSubtle,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            )
          else
            FireButton(
              label: 'Claim',
              width: 220,
              height: 50,
              onTap: c.claimDailyReward,
            ),
        ],
      ),
    );
  }

  Widget _buildWheelModal(GameController c, VoidCallback? onClose) {
    final cd = c.wheelFreeCooldownRemainingSec;
    final artIndices = List<int>.generate(8, c.wheelPrizeArtIndex);
    final labels = List<String>.generate(
      8,
      (i) => c.wheelPrizeLabel(i).split(' ').first,
    );

    return GameModalFrame(
      title: 'Rift Wheel',
      onClose: c.wheelSpinning ? null : onClose,
      child: Column(
        children: [
          RiftWheelWidget(
            turns: c.wheelAngleTurns,
            sliceArtIndices: artIndices,
            sliceLabels: labels,
          ),
          const SizedBox(height: 8),
          if (c.wheelSpinning)
            const Text(
              'Spinning…',
              style: TextStyle(
                color: GamePalette.textGold,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            )
          else if (cd == 0)
            FireButton(
              label: 'Free Spin',
              width: 230,
              height: 50,
              onTap: () => c.spinWheel(paidBonus: false),
            )
          else ...[
            Text(
              'Free spin in ${cd}s',
              style: const TextStyle(
                color: GamePalette.textSubtle,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            ObsidianButton(
              width: 230,
              height: 46,
              onTap: () => c.spinWheel(paidBonus: true),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Bonus Spin · ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Image.asset(GameConstants.artPaths[51], width: 20, height: 20),
                  const SizedBox(width: 4),
                  const Text(
                    '60',
                    style: TextStyle(
                      color: GamePalette.textGold,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWheelClaimModal(GameController c, VoidCallback? onClose) {
    final idx = c.profile.pendingWheelIndex;
    if (idx == null) return const SizedBox.shrink();
    final prize = GameConstants.wheelPrizes[idx];
    final blocked =
        prize <= -2 && (c.profile.tutorialPending || !c.hasStorageSpace);

    return GameModalFrame(
      title: 'You Won',
      onClose: blocked ? onClose : null,
      child: Column(
        children: [
          Image.asset(
            GameConstants.artPaths[c.wheelPrizeArtIndex(idx)],
            width: 112,
            height: 112,
          ),
          const SizedBox(height: 8),
          Text(
            c.wheelPrizeLabel(idx),
            style: const TextStyle(
              fontFamily: 'Georgia',
              color: GamePalette.textGold,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          if (blocked) ...[
            const Text(
              'Reward saved. Finish training or free a storage slot, then return to Wheel.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: GamePalette.textCream,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            ObsidianButton(
              width: 210,
              height: 48,
              onTap: c.closeModal,
              child: const Text(
                'Claim Later',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ] else
            FireButton(
              label: 'Claim',
              width: 210,
              height: 50,
              onTap: c.collectPendingWheelReward,
            ),
        ],
      ),
    );
  }

  Widget _buildShopModal(GameController c, VoidCallback? onClose) {
    final supplyCd = c.freeSupplyCooldownRemainingSec;
    final canBuyArm = !c.profile.tutorialPending && !(c.battle?.isRift ?? false);

    Widget itemRow(int artIdx, String label, int owned, int cost, VoidCallback onBuy) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0x22FFFFFF))),
        ),
        child: Row(
          children: [
            Image.asset(GameConstants.artPaths[artIdx], width: 40, height: 40),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$label ×$owned',
                style: const TextStyle(
                  color: GamePalette.textCream,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ObsidianButton(
              width: 96,
              height: 42,
              onTap: onBuy,
              child: Text(
                'Buy $cost',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return GameModalFrame(
      title: 'Shop',
      onClose: onClose,
      child: Column(
        children: [
          Text(
            '${c.profile.gold} coins',
            style: const TextStyle(
              color: GamePalette.textGold,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          itemRow(57, 'Repair · 30%', c.profile.healCount, 40, () => c.buyShopItem(0)),
          itemRow(56, 'Power · 30s', c.profile.powerCount, 80, () => c.buyShopItem(1)),
          const SizedBox(height: 10),
          const Text(
            'Use items in battle via Repair or Boost.',
            style: TextStyle(color: GamePalette.textSubtle, fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (canBuyArm) ...[
            FireButton(
              label: 'Buy T${c.currentOfferTier} · ${c.currentBuyPrice}',
              width: 280,
              height: 50,
              fontSize: 16,
              leading: Image.asset(
                GameConstants.artPaths[c.currentOfferTier - 1],
                width: 30,
                height: 30,
              ),
              onTap: c.buyWeaponFromShop,
            ),
            const SizedBox(height: 10),
          ],
          ObsidianButton(
            width: 280,
            height: 46,
            onTap: supplyCd == 0 ? c.claimFreeSupplyWeapon : null,
            child: Text(
              supplyCd > 0
                  ? 'Free Supply · Ready in ${supplyCd}s'
                  : 'Free Supply · T${c.currentForgeTier} Blade',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ObsidianButton(
            width: 280,
            height: 44,
            onTap: c.openRecords,
            child: const Text(
              'Coin Records',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionModal(GameController c, VoidCallback? onClose) {
    final tab = c.collectionTab;
    final startIdx = const [0, 20, 40][tab];
    final count = tab == 2 ? 5 : 20;

    return GameModalFrame(
      title: 'Collection',
      onClose: onClose,
      child: Column(
        children: [
          Row(
            children: List.generate(3, (i) {
              const labels = ['Arms', 'Demons', 'Bosses'];
              final active = tab == i;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 2 ? 6 : 0),
                  child: active
                      ? FireButton(
                          label: labels[i],
                          height: 42,
                          fontSize: 14.5,
                          onTap: () => c.openCollection(tab: i),
                        )
                      : ObsidianButton(
                          height: 42,
                          onTap: () => c.openCollection(tab: i),
                          child: Text(
                            labels[i],
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap any card to try it without saving.',
            style: TextStyle(color: GamePalette.textSubtle, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.86,
            ),
            itemCount: count,
            itemBuilder: (context, j) {
              final idx = startIdx + j;
              final found = c.profile.seen.contains(idx);
              return ObsidianButton(
                height: 112,
                padding: const EdgeInsets.all(4),
                borderColor:
                    found ? const Color(0xFFFFCA66) : const Color(0xFF7B5774),
                onTap: () => c.openCardDetail(idx, tab),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(GameConstants.artPaths[idx], width: 58, height: 58),
                    const SizedBox(height: 3),
                    Text(
                      GameConstants.cardNames[idx],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      found ? 'Found' : 'Preview',
                      style: TextStyle(
                        color: found
                            ? const Color(0xFF8DF472)
                            : GamePalette.textSubtle,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCardDetailModal(GameController c) {
    final idx = c.detailCardIndex;
    final tab = c.collectionTab;
    final isWeapon = idx < 20;
    final String stats;
    if (isWeapon) {
      final tier = idx + 1;
      stats =
          'Tier $tier · Damage ${GameConstants.weaponDamage(tier)} · ${GameConstants.weaponInterval(tier).toStringAsFixed(2)}s';
    } else {
      final era = tab == 2 ? idx - 40 : (idx - 20) ~/ 4;
      stats =
          '${GameConstants.ageNames[era.clamp(0, 4)]} Age · ${tab == 2 ? 'Boss' : 'Demon'}';
    }

    return GameModalFrame(
      title: GameConstants.cardNames[idx],
      onClose: () => c.openCollection(tab: tab),
      child: Column(
        children: [
          Image.asset(GameConstants.artPaths[idx], width: 145, height: 145),
          const SizedBox(height: 10),
          Text(
            stats,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 18),
          FireButton(
            label: 'Try in Battle',
            width: 230,
            height: 50,
            onTap: () {
              final targetWave = isWeapon
                  ? 1
                  : idx < 40
                      ? 1 + 10 * ((idx - 20) ~/ 4)
                      : (idx - 39) * 10;
              c.startTrial(
                wave: targetWave,
                presetWeaponTier: isWeapon ? idx + 1 : 0,
                forcedEnemyId: isWeapon ? null : idx,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTrialsModal(GameController c, VoidCallback? onClose) {
    return GameModalFrame(
      title: 'Quick Trials',
      onClose: onClose,
      child: Column(
        children: [
          const Text(
            'Sandbox · progress is not saved',
            style: TextStyle(color: GamePalette.textSubtle, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF200E30),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEDAF64), width: 2),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _selectedTrialWave,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF2A123D),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      items: List.generate(51, (i) {
                        final w = i + 1;
                        final label = w == 51
                            ? '51 · Endless'
                            : '$w · ${GameConstants.ageNames[i ~/ 10]}';
                        return DropdownMenuItem(value: w, child: Text(label));
                      }),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedTrialWave = v);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FireButton(
                label: 'Start',
                width: 98,
                height: 48,
                fontSize: 16,
                onTap: () => c.startTrial(wave: _selectedTrialWave),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _trialChip('Crystal Rift', () => c.startTrial(wave: 5)),
              _trialChip('Bomb Rift', () => c.startTrial(wave: 9)),
              _trialChip('Boss', () => c.startTrial(wave: 10)),
              _trialChip('Endless', () => c.startTrial(wave: 51)),
              _trialChip(
                'Wall Fell',
                () => c.startTrial(wave: 2, triggerDefeatDirectly: true),
              ),
              FireButton(
                label: 'Bonus Vault',
                width: 156,
                height: 44,
                fontSize: 14.5,
                onTap: () => c.startTrial(wave: 10, openVaultDirectly: true),
              ),
              _trialChip('All 45 cards', () => c.openCollection(tab: 0)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _trialChip(String label, VoidCallback onTap) {
    return ObsidianButton(
      width: 156,
      height: 44,
      onTap: onTap,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildRiftIntroModal(GameController c) {
    final b = c.battle;
    if (b == null) return const SizedBox.shrink();
    final isBombs = b.isBombRift;

    return GameModalFrame(
      title: b.mode.label,
      child: Column(
        children: [
          Image.asset(
            GameConstants.artPaths[isBombs ? 54 : 53],
            width: 108,
            height: 108,
          ),
          const SizedBox(height: 10),
          Text(
            isBombs
                ? 'Catch the boss bombs! Drag from the forge to a gold slot, then tap FIRE within 5s or lose that weapon. Nine stored bombs explode. Return 9 in 24s.'
                : 'Break five cores in 23 seconds. Empty lanes get loan weapons. The forge is sealed.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 15,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          FireButton(
            label: 'Fight',
            width: 220,
            height: 52,
            onTap: c.dismissRiftIntro,
          ),
        ],
      ),
    );
  }

  Widget _buildPausedModal(GameController c, VoidCallback? onClose) {
    return GameModalFrame(
      title: 'Paused',
      onClose: onClose,
      child: Column(
        children: [
          Text(
            '${c.currentWaveMode.label} · Wave ${c.profile.wave}',
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          FireButton(
            label: 'Resume',
            width: 240,
            height: 50,
            onTap: c.closeModal,
          ),
          const SizedBox(height: 10),
          ObsidianButton(
            width: 240,
            height: 46,
            onTap: c.goHome,
            child: Text(
              c.isTrial ? 'Exit Trial' : 'Lobby',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ObsidianButton(
            width: 240,
            height: 46,
            onTap: c.toggleSound,
            child: Text(
              'Sound ${c.profile.sound ? 'On' : 'Off'}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSellConfirmModal(GameController c, VoidCallback? onClose) {
    final idx = c.pendingSellSlot;
    if (idx < 0 || idx >= GameConstants.totalSlots) return const SizedBox.shrink();
    final tier = c.profile.slots[idx];
    if (tier <= 0) return const SizedBox.shrink();
    final val = GameConstants.weaponSellValue(tier);

    return GameModalFrame(
      title: 'Sell ${GameConstants.cardNames[tier - 1]}',
      onClose: onClose,
      child: Column(
        children: [
          Image.asset(GameConstants.artPaths[tier - 1], width: 88, height: 88),
          const SizedBox(height: 14),
          FireButton(
            label: 'Sell for $val coins',
            width: 230,
            height: 50,
            onTap: c.confirmSellWeapon,
          ),
        ],
      ),
    );
  }

  Widget _buildUseItemModal(GameController c, VoidCallback? onClose) {
    final isPower = c.pendingUseItemIndex == 1;
    final stock = isPower ? c.profile.powerCount : c.profile.healCount;
    final cost = isPower ? 80 : 40;

    return GameModalFrame(
      title: isPower ? 'Power Boost' : 'Wall Repair',
      onClose: onClose,
      child: Column(
        children: [
          Image.asset(
            GameConstants.artPaths[isPower ? 56 : 57],
            width: 78,
            height: 78,
          ),
          const SizedBox(height: 8),
          Text(
            isPower ? 'Double weapon damage for 30s' : 'Restore 30% wall HP',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          if (stock > 0) ...[
            FireButton(
              label: 'Use ×$stock',
              width: 230,
              height: 50,
              onTap: () => c.activateBattleItem(useStock: true),
            ),
            const SizedBox(height: 10),
          ],
          ObsidianButton(
            width: 230,
            height: 48,
            onTap: () => c.activateBattleItem(useStock: false),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Buy & Use · ',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Image.asset(GameConstants.artPaths[51], width: 20, height: 20),
                const SizedBox(width: 4),
                Text(
                  '$cost',
                  style: const TextStyle(
                    color: GamePalette.textGold,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaveCoinsModal(GameController c, VoidCallback? onClose) {
    final remain = c.battle?.groundCoinsTotal ?? 0;
    return GameModalFrame(
      title: 'Leave coins?',
      onClose: onClose,
      child: Column(
        children: [
          Text(
            '$remain coins will be left behind.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          FireButton(
            label: 'Keep collecting',
            width: 230,
            height: 50,
            onTap: c.closeModal,
          ),
          const SizedBox(height: 10),
          ObsidianButton(
            width: 230,
            height: 46,
            onTap: c.confirmLeaveRemainingCoins,
            child: const Text(
              'Leave coins',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaveClearModal(GameController c) {
    final b = c.battle;
    if (b == null) return const SizedBox.shrink();
    final v = b.vault;

    return GameModalFrame(
      title: 'Wave ${c.profile.wave} Clear',
      child: Column(
        children: [
          Image.asset(GameConstants.artPaths[52], width: 100, height: 100),
          const SizedBox(height: 10),
          Text(
            'Picked up +${b.earnedPickup} coins'
            '${v != null ? '\nVault: ${v.openedCount}/24 · +${v.totalCoins} coins (banked)' : ''}'
            '\nWave bonus +${c.pendingWaveReward} coins',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GamePalette.textCream,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 18),
          FireButton(
            label: 'Claim +${c.pendingWaveReward}',
            width: 230,
            height: 52,
            onTap: c.claimWaveReward,
          ),
        ],
      ),
    );
  }

  Widget _buildOrdinaryChestModal(GameController c) {
    final coins = c.battle?.ordinaryChestCoins ?? 30;
    return GameModalFrame(
      title: 'Treasure Chest',
      child: Column(
        children: [
          Image.asset(GameConstants.artPaths[55], width: 128, height: 128),
          const SizedBox(height: 8),
          Text(
            '+$coins coins',
            style: const TextStyle(
              fontFamily: 'Georgia',
              color: GamePalette.textGold,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 16),
          FireButton(
            label: 'Open',
            width: 220,
            height: 52,
            onTap: c.openOrdinaryChest,
          ),
        ],
      ),
    );
  }

  Widget _buildVictoryModal(GameController c) {
    final portal = c.lastVictoryWasBoss;
    return GameModalFrame(
      title: portal ? 'Portal Open' : 'Victory',
      child: Column(
        children: [
          Image.asset(
            GameConstants.artPaths[portal ? 53 : 61],
            width: 116,
            height: 116,
          ),
          const SizedBox(height: 8),
          Text(
            '${c.currentEraTitle} · Wave ${c.profile.wave}',
            style: const TextStyle(
              fontFamily: 'Georgia',
              color: GamePalette.textGold,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 18),
          FireButton(
            label: 'Next Wave',
            width: 240,
            height: 52,
            onTap: c.startBattle,
          ),
          const SizedBox(height: 10),
          ObsidianButton(
            width: 240,
            height: 46,
            onTap: c.goHome,
            child: const Text(
              'Lobby',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDefeatModal(GameController c) {
    return GameModalFrame(
      title: 'The Wall Fell',
      child: Column(
        children: [
          Image.asset(
            GameConstants.artPaths[40 + c.currentAgeIndex],
            width: 104,
            height: 104,
          ),
          const SizedBox(height: 10),
          const Text(
            'Retry keeps your best weapon outside boss fights. Destroyed weapons stay lost.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: GamePalette.textCream,
              fontSize: 14.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          if (c.canReviveCurrentBattle) ...[
            FireButton(
              label: 'Revive · 50% HP',
              width: 240,
              height: 50,
              onTap: c.reviveCurrentBattle,
            ),
            const SizedBox(height: 10),
          ],
          FireButton(
            label: 'Retry',
            width: 240,
            height: 50,
            onTap: c.retryAfterDefeat,
          ),
          const SizedBox(height: 10),
          ObsidianButton(
            width: 240,
            height: 46,
            onTap: c.returnLobbyAfterDefeat,
            child: const Text(
              'Lobby',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
