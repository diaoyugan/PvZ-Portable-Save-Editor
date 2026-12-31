// PvZ-Portable disk layout: Zhou Qiankang, LGPL-3.0-or-later.
// https://github.com/wszqkzqk/PvZ-Portable/blob/0.3.2/src/Lawn/System/SaveGame.cpp
public enum BoardKey: UInt32, CaseIterable, Sendable {
    case paused = 1
    case gridSquareType = 2
    case gridCelLook = 3
    case gridCelOffset = 4
    case gridCelFog = 5
    case enableGraveStones = 6
    case specialGraveStoneX = 7
    case specialGraveStoneY = 8
    case fogOffset = 9
    case fogBlownCountDown = 10
    case plantRow = 11
    case waveRowGotLawnMowered = 12
    case bonusLawnMowersRemaining = 13
    case iceMinX = 14
    case iceTimer = 15
    case iceParticleID = 16
    case rowPickingArray = 17
    case zombiesInWave = 18
    case zombieAllowed = 19
    case sunCountDown = 20
    case numSunsFallen = 21
    case shakeCounter = 22
    case shakeAmountX = 23
    case shakeAmountY = 24
    case background = 25
    case level = 26
    case sodPosition = 27
    case prevMouseX = 28
    case prevMouseY = 29
    case sunMoney = 30
    case numWaves = 31
    case mainCounter = 32
    case effectCounter = 33
    case drawCount = 34
    case riseFromGraveCounter = 35
    case outOfMoneyCounter = 36
    case currentWave = 37
    case totalSpawnedWaves = 38
    case tutorialState = 39
    case tutorialParticleID = 40
    case tutorialTimer = 41
    case lastBungeeWave = 42
    case zombieHealthToNextWave = 43
    case zombieHealthWaveStart = 44
    case zombieCountDown = 45
    case zombieCountDownStart = 46
    case hugeWaveCountDown = 47
    case helpDisplayed = 48
    case helpIndex = 49
    case finalBossKilled = 50
    case showShovel = 51
    case coinBankFadeCount = 52
    case debugTextMode = 53
    case levelComplete = 54
    case boardFadeOutCounter = 55
    case nextSurvivalStageCounter = 56
    case scoreNextMowerCounter = 57
    case levelAwardSpawned = 58
    case progressMeterWidth = 59
    case flagRaiseCounter = 60
    case iceTrapCounter = 61
    case boardRandSeed = 62
    case poolSparklyParticleID = 63
    case fwooshID = 64
    case fwooshCountDown = 65
    case timeStopCounter = 66
    case droppedFirstCoin = 67
    case finalWaveSoundCounter = 68
    case cobCannonCursorDelayCounter = 69
    case cobCannonMouseX = 70
    case cobCannonMouseY = 71
    case killedYeti = 72
    case mustacheMode = 73
    case superMowerMode = 74
    case futureMode = 75
    case pinataMode = 76
    case danceMode = 77
    case daisyMode = 78
    case sukhbirMode = 79
    case prevBoardResult = 80
    case triggeredLawnMowers = 81
    case playTimeActiveLevel = 82
    case playTimeInactiveLevel = 83
    case maxSunPlants = 84
    case startDrawTime = 85
    case intervalDrawTime = 86
    case intervalDrawCountStart = 87
    case minFPS = 88
    case preloadTime = 89
    case gameID = 90
    case gravesCleared = 91
    case plantsEaten = 92
    case plantsShoveled = 93
    case peaShooterUsed = 94
    case catapultPlantsUsed = 95
    case mushroomAndCoffeeBeansOnly = 96
    case mushroomsUsed = 97
    case levelCoinsCollected = 98
    case gargantuarsKillsByCornCob = 99
    case coinsCollected = 100
    case diamondsCollected = 101
    case pottedPlantsCollected = 102
    case chocolateCollected = 103

    public var layout: FieldLayout { Layouts.board[Int(rawValue) - 1] }
}

enum Layouts {
    static let board = [
        FieldLayout("mPaused", 0, .bool, 1),
        FieldLayout("mGridSquareType", 0, .i32, 216),
        FieldLayout("mGridCelLook", 0, .i32, 216),
        FieldLayout("mGridCelOffset", 0, .i32, 432),
        FieldLayout("mGridCelFog", 0, .i32, 252),
        FieldLayout("mEnableGraveStones", 0, .bool, 1),
        FieldLayout("mSpecialGraveStoneX", 0, .i32, 4),
        FieldLayout("mSpecialGraveStoneY", 0, .i32, 4),
        FieldLayout("mFogOffset", 0, .f32, 4),
        FieldLayout("mFogBlownCountDown", 0, .i32, 4),
        FieldLayout("mPlantRow", 0, .i32, 24),
        FieldLayout("mWaveRowGotLawnMowered", 0, .i32, 24),
        FieldLayout("mBonusLawnMowersRemaining", 0, .i32, 4),
        FieldLayout("mIceMinX", 0, .i32, 24),
        FieldLayout("mIceTimer", 0, .i32, 24),
        FieldLayout("mIceParticleID", 0, .u32, 24),
        FieldLayout("mRowPickingArray", 0, .rowWeights, 96),
        FieldLayout("mZombiesInWave", 0, .i32, 20000),
        FieldLayout("mZombieAllowed", 0, .bool, 100),
        FieldLayout("mSunCountDown", 0, .i32, 4),
        FieldLayout("mNumSunsFallen", 0, .i32, 4),
        FieldLayout("mShakeCounter", 0, .i32, 4),
        FieldLayout("mShakeAmountX", 0, .i32, 4),
        FieldLayout("mShakeAmountY", 0, .i32, 4),
        FieldLayout("mBackground", 0, .i32, 4),
        FieldLayout("mLevel", 0, .i32, 4),
        FieldLayout("mSodPosition", 0, .i32, 4),
        FieldLayout("mPrevMouseX", 0, .i32, 4),
        FieldLayout("mPrevMouseY", 0, .i32, 4),
        FieldLayout("mSunMoney", 0, .i32, 4),
        FieldLayout("mNumWaves", 0, .i32, 4),
        FieldLayout("mMainCounter", 0, .u32, 4),
        FieldLayout("mEffectCounter", 0, .u32, 4),
        FieldLayout("mDrawCount", 0, .u32, 4),
        FieldLayout("mRiseFromGraveCounter", 0, .i32, 4),
        FieldLayout("mOutOfMoneyCounter", 0, .i32, 4),
        FieldLayout("mCurrentWave", 0, .i32, 4),
        FieldLayout("mTotalSpawnedWaves", 0, .i32, 4),
        FieldLayout("mTutorialState", 0, .i32, 4),
        FieldLayout("mTutorialParticleID", 0, .u32, 4),
        FieldLayout("mTutorialTimer", 0, .i32, 4),
        FieldLayout("mLastBungeeWave", 0, .i32, 4),
        FieldLayout("mZombieHealthToNextWave", 0, .i32, 4),
        FieldLayout("mZombieHealthWaveStart", 0, .i32, 4),
        FieldLayout("mZombieCountDown", 0, .i32, 4),
        FieldLayout("mZombieCountDownStart", 0, .i32, 4),
        FieldLayout("mHugeWaveCountDown", 0, .i32, 4),
        FieldLayout("mHelpDisplayed", 0, .bool, 66),
        FieldLayout("mHelpIndex", 0, .i32, 4),
        FieldLayout("mFinalBossKilled", 0, .bool, 1),
        FieldLayout("mShowShovel", 0, .bool, 1),
        FieldLayout("mCoinBankFadeCount", 0, .i32, 4),
        FieldLayout("mDebugTextMode", 0, .i32, 4),
        FieldLayout("mLevelComplete", 0, .bool, 1),
        FieldLayout("mBoardFadeOutCounter", 0, .i32, 4),
        FieldLayout("mNextSurvivalStageCounter", 0, .i32, 4),
        FieldLayout("mScoreNextMowerCounter", 0, .i32, 4),
        FieldLayout("mLevelAwardSpawned", 0, .bool, 1),
        FieldLayout("mProgressMeterWidth", 0, .i32, 4),
        FieldLayout("mFlagRaiseCounter", 0, .i32, 4),
        FieldLayout("mIceTrapCounter", 0, .i32, 4),
        FieldLayout("mBoardRandSeed", 0, .i32, 4),
        FieldLayout("mPoolSparklyParticleID", 0, .u32, 4),
        FieldLayout("mFwooshID", 0, .u32, 288),
        FieldLayout("mFwooshCountDown", 0, .i32, 4),
        FieldLayout("mTimeStopCounter", 0, .i32, 4),
        FieldLayout("mDroppedFirstCoin", 0, .bool, 1),
        FieldLayout("mFinalWaveSoundCounter", 0, .i32, 4),
        FieldLayout("mCobCannonCursorDelayCounter", 0, .i32, 4),
        FieldLayout("mCobCannonMouseX", 0, .i32, 4),
        FieldLayout("mCobCannonMouseY", 0, .i32, 4),
        FieldLayout("mKilledYeti", 0, .bool, 1),
        FieldLayout("mMustacheMode", 0, .bool, 1),
        FieldLayout("mSuperMowerMode", 0, .bool, 1),
        FieldLayout("mFutureMode", 0, .bool, 1),
        FieldLayout("mPinataMode", 0, .bool, 1),
        FieldLayout("mDanceMode", 0, .bool, 1),
        FieldLayout("mDaisyMode", 0, .bool, 1),
        FieldLayout("mSukhbirMode", 0, .bool, 1),
        FieldLayout("mPrevBoardResult", 0, .i32, 4),
        FieldLayout("mTriggeredLawnMowers", 0, .i32, 4),
        FieldLayout("mPlayTimeActiveLevel", 0, .u32, 4),
        FieldLayout("mPlayTimeInactiveLevel", 0, .u32, 4),
        FieldLayout("mMaxSunPlants", 0, .i32, 4),
        FieldLayout("mStartDrawTime", 0, .i64, 8),
        FieldLayout("mIntervalDrawTime", 0, .i64, 8),
        FieldLayout("mIntervalDrawCountStart", 0, .u32, 4),
        FieldLayout("mMinFPS", 0, .f32, 4),
        FieldLayout("mPreloadTime", 0, .i32, 4),
        FieldLayout("mGameID", 0, .i64, 8),
        FieldLayout("mGravesCleared", 0, .u32, 4),
        FieldLayout("mPlantsEaten", 0, .u32, 4),
        FieldLayout("mPlantsShoveled", 0, .u32, 4),
        FieldLayout("mPeaShooterUsed", 0, .bool, 1),
        FieldLayout("mCatapultPlantsUsed", 0, .bool, 1),
        FieldLayout("mMushroomAndCoffeeBeansOnly", 0, .bool, 1),
        FieldLayout("mMushroomsUsed", 0, .bool, 1),
        FieldLayout("mLevelCoinsCollected", 0, .u32, 4),
        FieldLayout("mGargantuarsKillsByCornCob", 0, .u32, 4),
        FieldLayout("mCoinsCollected", 0, .u32, 4),
        FieldLayout("mDiamondsCollected", 0, .u32, 4),
        FieldLayout("mPottedPlantsCollected", 0, .u32, 4),
        FieldLayout("mChocolateCollected", 0, .u32, 4),
    ]

    static let gameObject = [
        FieldLayout("mX", 0, .i32, 4),
        FieldLayout("mY", 4, .i32, 4),
        FieldLayout("mWidth", 8, .i32, 4),
        FieldLayout("mHeight", 12, .i32, 4),
        FieldLayout("mVisible", 16, .bool, 1),
        FieldLayout("mRow", 17, .i32, 4),
        FieldLayout("mRenderOrder", 21, .i32, 4),
    ]

    static let pottedPlant = [
        FieldLayout("mSeedType", 0, .i32, 4),
        FieldLayout("mWhichZenGarden", 4, .i32, 4),
        FieldLayout("mX", 8, .i32, 4),
        FieldLayout("mY", 12, .i32, 4),
        FieldLayout("mFacing", 16, .i32, 4),
        FieldLayout("mLastWateredTime", 20, .i64, 8),
        FieldLayout("mDrawVariation", 28, .i32, 4),
        FieldLayout("mPlantAge", 32, .i32, 4),
        FieldLayout("mTimesFed", 36, .i32, 4),
        FieldLayout("mFeedingsPerGrow", 40, .i32, 4),
        FieldLayout("mPlantNeed", 44, .i32, 4),
        FieldLayout("mLastNeedFulfilledTime", 48, .i64, 8),
        FieldLayout("mLastFertilizedTime", 56, .i64, 8),
        FieldLayout("mLastChocolateTime", 64, .i64, 8),
        FieldLayout("mFutureAttribute", 72, .i64, 8),
    ]

    static let motionTrailFrame = [
        FieldLayout("mPosX", 0, .f32, 4),
        FieldLayout("mPosY", 4, .f32, 4),
        FieldLayout("mAnimTime", 8, .f32, 4),
    ]

    static let magnetItem = [
        FieldLayout("mPosX", 0, .f32, 4),
        FieldLayout("mPosY", 4, .f32, 4),
        FieldLayout("mDestOffsetX", 8, .f32, 4),
        FieldLayout("mDestOffsetY", 12, .f32, 4),
        FieldLayout("mItemType", 16, .i32, 4),
    ]

    static let attachEffect = [
        FieldLayout("mEffectID", 0, .u32, 4),
        FieldLayout("mEffectType", 4, .i32, 4),
        FieldLayout("mOffset", 8, .matrix, 36),
        FieldLayout("mDontDrawIfParentHidden", 44, .bool, 1),
        FieldLayout("mDontPropogateColor", 45, .bool, 1),
    ]

    static let attachmentTail = [
        FieldLayout("mEffectArray", 0, .effect, 736),
        FieldLayout("mNumEffects", 736, .i32, 4),
        FieldLayout("mDead", 740, .bool, 1),
    ]

    static let cursorObjectTail = [
        FieldLayout("mSeedBankIndex", 0, .i32, 4),
        FieldLayout("mType", 4, .i32, 4),
        FieldLayout("mImitaterType", 8, .i32, 4),
        FieldLayout("mCursorType", 12, .i32, 4),
        FieldLayout("mCoinID", 16, .u32, 4),
        FieldLayout("mGlovePlantID", 20, .u32, 4),
        FieldLayout("mDuplicatorPlantID", 24, .u32, 4),
        FieldLayout("mCobCannonPlantID", 28, .u32, 4),
        FieldLayout("mHammerDownCounter", 32, .i32, 4),
        FieldLayout("mReanimCursorID", 36, .u32, 4),
    ]

    static let cursorPreviewTail = [
        FieldLayout("mGridX", 0, .i32, 4),
        FieldLayout("mGridY", 4, .i32, 4),
    ]

    static let messageWidgetTail = [
        FieldLayout("mLabel", 0, .byte, 128),
        FieldLayout("mDisplayTime", 128, .i32, 4),
        FieldLayout("mDuration", 132, .i32, 4),
        FieldLayout("mMessageStyle", 136, .i32, 4),
        FieldLayout("mTextReanimID", 140, .u32, 512),
        FieldLayout("mReanimType", 652, .i32, 4),
        FieldLayout("mSlideOffTime", 656, .i32, 4),
        FieldLayout("mLabelNext", 660, .byte, 128),
        FieldLayout("mMessageStyleNext", 788, .i32, 4),
    ]

    static let seedBankTail = [
        FieldLayout("mNumPackets", 0, .i32, 4),
        FieldLayout("mCutSceneDarken", 4, .i32, 4),
        FieldLayout("mConveyorBeltCounter", 8, .i32, 4),
    ]

    static let seedPacketTail = [
        FieldLayout("mRefreshCounter", 0, .i32, 4),
        FieldLayout("mRefreshTime", 4, .i32, 4),
        FieldLayout("mIndex", 8, .i32, 4),
        FieldLayout("mOffsetX", 12, .i32, 4),
        FieldLayout("mPacketType", 16, .i32, 4),
        FieldLayout("mImitaterType", 20, .i32, 4),
        FieldLayout("mSlotMachineCountDown", 24, .i32, 4),
        FieldLayout("mSlotMachiningNextSeed", 28, .i32, 4),
        FieldLayout("mSlotMachiningPosition", 32, .f32, 4),
        FieldLayout("mActive", 36, .bool, 1),
        FieldLayout("mRefreshing", 37, .bool, 1),
        FieldLayout("mTimesUsed", 38, .i32, 4),
    ]

    static let challengeTail = [
        FieldLayout("mBeghouledMouseCapture", 0, .i32, 4),
        FieldLayout("mBeghouledMouseDownX", 4, .i32, 4),
        FieldLayout("mBeghouledMouseDownY", 8, .i32, 4),
        FieldLayout("mBeghouledEated", 12, .i32, 216),
        FieldLayout("mBeghouledPurcasedUpgrade", 228, .i32, 12),
        FieldLayout("mBeghouledMatchesThisMove", 240, .i32, 4),
        FieldLayout("mChallengeState", 244, .i32, 4),
        FieldLayout("mChallengeStateCounter", 248, .i32, 4),
        FieldLayout("mConveyorBeltCounter", 252, .i32, 4),
        FieldLayout("mChallengeScore", 256, .i32, 4),
        FieldLayout("mShowBowlingLine", 260, .i32, 4),
        FieldLayout("mLastConveyorSeedType", 264, .i32, 4),
        FieldLayout("mSurvivalStage", 268, .i32, 4),
        FieldLayout("mSlotMachineRollCount", 272, .i32, 4),
        FieldLayout("mReanimChallenge", 276, .u32, 4),
        FieldLayout("mReanimClouds", 280, .u32, 24),
        FieldLayout("mCloudsCounter", 304, .i32, 24),
        FieldLayout("mChallengeGridX", 328, .i32, 4),
        FieldLayout("mChallengeGridY", 332, .i32, 4),
        FieldLayout("mScaryPotterPots", 336, .i32, 4),
        FieldLayout("mRainCounter", 340, .i32, 4),
        FieldLayout("mTreeOfWisdomTalkIndex", 344, .i32, 4),
    ]

    static let musicTail = [
        FieldLayout("mCurMusicTune", 0, .i32, 4),
        FieldLayout("mCurMusicFileMain", 4, .i32, 4),
        FieldLayout("mCurMusicFileDrums", 8, .i32, 4),
        FieldLayout("mCurMusicFileHihats", 12, .i32, 4),
        FieldLayout("mBurstOverride", 16, .i32, 4),
        FieldLayout("mBaseBPM", 20, .f32, 4),
        FieldLayout("mBaseModSpeed", 24, .f32, 4),
        FieldLayout("mMusicBurstState", 28, .i32, 4),
        FieldLayout("mBurstStateCounter", 32, .i32, 4),
        FieldLayout("mMusicDrumsState", 36, .i32, 4),
        FieldLayout("mQueuedDrumTrackPackedOrder", 40, .i32, 4),
        FieldLayout("mDrumsStateCounter", 44, .i32, 4),
        FieldLayout("mPauseOffset", 48, .i32, 4),
        FieldLayout("mPauseOffsetDrums", 52, .i32, 4),
        FieldLayout("mPaused", 56, .bool, 1),
        FieldLayout("mMusicDisabled", 57, .bool, 1),
        FieldLayout("mFadeOutCounter", 58, .i32, 4),
        FieldLayout("mFadeOutDuration", 62, .i32, 4),
    ]

    static let zombieTail = [
        FieldLayout("mZombieType", 0, .i32, 4),
        FieldLayout("mZombiePhase", 4, .i32, 4),
        FieldLayout("mPosX", 8, .f32, 4),
        FieldLayout("mPosY", 12, .f32, 4),
        FieldLayout("mVelX", 16, .f32, 4),
        FieldLayout("mAnimCounter", 20, .i32, 4),
        FieldLayout("mGroanCounter", 24, .i32, 4),
        FieldLayout("mAnimTicksPerFrame", 28, .i32, 4),
        FieldLayout("mAnimFrames", 32, .i32, 4),
        FieldLayout("mFrame", 36, .i32, 4),
        FieldLayout("mPrevFrame", 40, .i32, 4),
        FieldLayout("mVariant", 44, .bool, 1),
        FieldLayout("mIsEating", 45, .bool, 1),
        FieldLayout("mJustGotShotCounter", 46, .i32, 4),
        FieldLayout("mShieldJustGotShotCounter", 50, .i32, 4),
        FieldLayout("mShieldRecoilCounter", 54, .i32, 4),
        FieldLayout("mZombieAge", 58, .i32, 4),
        FieldLayout("mZombieHeight", 62, .i32, 4),
        FieldLayout("mPhaseCounter", 66, .i32, 4),
        FieldLayout("mFromWave", 70, .i32, 4),
        FieldLayout("mDroppedLoot", 74, .bool, 1),
        FieldLayout("mZombieFade", 75, .i32, 4),
        FieldLayout("mFlatTires", 79, .bool, 1),
        FieldLayout("mUseLadderCol", 80, .i32, 4),
        FieldLayout("mTargetCol", 84, .i32, 4),
        FieldLayout("mAltitude", 88, .f32, 4),
        FieldLayout("mHitUmbrella", 92, .bool, 1),
        FieldLayout("mZombieRect", 93, .rect, 16),
        FieldLayout("mZombieAttackRect", 109, .rect, 16),
        FieldLayout("mChilledCounter", 125, .i32, 4),
        FieldLayout("mButteredCounter", 129, .i32, 4),
        FieldLayout("mIceTrapCounter", 133, .i32, 4),
        FieldLayout("mMindControlled", 137, .bool, 1),
        FieldLayout("mBlowingAway", 138, .bool, 1),
        FieldLayout("mHasHead", 139, .bool, 1),
        FieldLayout("mHasArm", 140, .bool, 1),
        FieldLayout("mHasObject", 141, .bool, 1),
        FieldLayout("mInPool", 142, .bool, 1),
        FieldLayout("mOnHighGround", 143, .bool, 1),
        FieldLayout("mYuckyFace", 144, .bool, 1),
        FieldLayout("mYuckyFaceCounter", 145, .i32, 4),
        FieldLayout("mHelmType", 149, .i32, 4),
        FieldLayout("mBodyHealth", 153, .i32, 4),
        FieldLayout("mBodyMaxHealth", 157, .i32, 4),
        FieldLayout("mHelmHealth", 161, .i32, 4),
        FieldLayout("mHelmMaxHealth", 165, .i32, 4),
        FieldLayout("mShieldType", 169, .i32, 4),
        FieldLayout("mShieldHealth", 173, .i32, 4),
        FieldLayout("mShieldMaxHealth", 177, .i32, 4),
        FieldLayout("mFlyingHealth", 181, .i32, 4),
        FieldLayout("mFlyingMaxHealth", 185, .i32, 4),
        FieldLayout("mDead", 189, .bool, 1),
        FieldLayout("mRelatedZombieID", 190, .u32, 4),
        FieldLayout("mFollowerZombieID", 194, .u32, 16),
        FieldLayout("mPlayingSong", 210, .bool, 1),
        FieldLayout("mParticleOffsetX", 211, .i32, 4),
        FieldLayout("mParticleOffsetY", 215, .i32, 4),
        FieldLayout("mAttachmentID", 219, .i32, 4),
        FieldLayout("mSummonCounter", 223, .i32, 4),
        FieldLayout("mBodyReanimID", 227, .u32, 4),
        FieldLayout("mScaleZombie", 231, .f32, 4),
        FieldLayout("mVelZ", 235, .f32, 4),
        FieldLayout("mOriginalAnimRate", 239, .f32, 4),
        FieldLayout("mTargetPlantID", 243, .u32, 4),
        FieldLayout("mBossMode", 247, .i32, 4),
        FieldLayout("mTargetRow", 251, .i32, 4),
        FieldLayout("mBossBungeeCounter", 255, .i32, 4),
        FieldLayout("mBossStompCounter", 259, .i32, 4),
        FieldLayout("mBossHeadCounter", 263, .i32, 4),
        FieldLayout("mBossFireBallReanimID", 267, .u32, 4),
        FieldLayout("mSpecialHeadReanimID", 271, .u32, 4),
        FieldLayout("mFireballRow", 275, .i32, 4),
        FieldLayout("mIsFireBall", 279, .bool, 1),
        FieldLayout("mMoweredReanimID", 280, .u32, 4),
        FieldLayout("mLastPortalX", 284, .i32, 4),
        FieldLayout("mZombatarHeadReanimID", 288, .u32, 4),
    ]

    static let plantTail = [
        FieldLayout("mSeedType", 0, .i32, 4),
        FieldLayout("mPlantCol", 4, .i32, 4),
        FieldLayout("mAnimCounter", 8, .i32, 4),
        FieldLayout("mFrame", 12, .i32, 4),
        FieldLayout("mFrameLength", 16, .i32, 4),
        FieldLayout("mNumFrames", 20, .i32, 4),
        FieldLayout("mState", 24, .i32, 4),
        FieldLayout("mPlantHealth", 28, .i32, 4),
        FieldLayout("mPlantMaxHealth", 32, .i32, 4),
        FieldLayout("mSubclass", 36, .i32, 4),
        FieldLayout("mDisappearCountdown", 40, .i32, 4),
        FieldLayout("mDoSpecialCountdown", 44, .i32, 4),
        FieldLayout("mStateCountdown", 48, .i32, 4),
        FieldLayout("mLaunchCounter", 52, .i32, 4),
        FieldLayout("mLaunchRate", 56, .i32, 4),
        FieldLayout("mPlantRect", 60, .rect, 16),
        FieldLayout("mPlantAttackRect", 76, .rect, 16),
        FieldLayout("mTargetX", 92, .i32, 4),
        FieldLayout("mTargetY", 96, .i32, 4),
        FieldLayout("mStartRow", 100, .i32, 4),
        FieldLayout("mParticleID", 104, .u32, 4),
        FieldLayout("mShootingCounter", 108, .i32, 4),
        FieldLayout("mBodyReanimID", 112, .u32, 4),
        FieldLayout("mHeadReanimID", 116, .u32, 4),
        FieldLayout("mHeadReanimID2", 120, .u32, 4),
        FieldLayout("mHeadReanimID3", 124, .u32, 4),
        FieldLayout("mBlinkReanimID", 128, .u32, 4),
        FieldLayout("mLightReanimID", 132, .u32, 4),
        FieldLayout("mSleepingReanimID", 136, .u32, 4),
        FieldLayout("mBlinkCountdown", 140, .i32, 4),
        FieldLayout("mRecentlyEatenCountdown", 144, .i32, 4),
        FieldLayout("mEatenFlashCountdown", 148, .i32, 4),
        FieldLayout("mBeghouledFlashCountdown", 152, .i32, 4),
        FieldLayout("mShakeOffsetX", 156, .f32, 4),
        FieldLayout("mShakeOffsetY", 160, .f32, 4),
        FieldLayout("mMagnetItems", 164, .magnet, 100),
        FieldLayout("mTargetZombieID", 264, .u32, 4),
        FieldLayout("mWakeUpCounter", 268, .i32, 4),
        FieldLayout("mOnBungeeState", 272, .i32, 4),
        FieldLayout("mImitaterType", 276, .i32, 4),
        FieldLayout("mPottedPlantIndex", 280, .i32, 4),
        FieldLayout("mAnimPing", 284, .bool, 1),
        FieldLayout("mDead", 285, .bool, 1),
        FieldLayout("mSquished", 286, .bool, 1),
        FieldLayout("mIsAsleep", 287, .bool, 1),
        FieldLayout("mIsOnBoard", 288, .bool, 1),
        FieldLayout("mHighlighted", 289, .bool, 1),
    ]

    static let projectileTail = [
        FieldLayout("mFrame", 0, .i32, 4),
        FieldLayout("mNumFrames", 4, .i32, 4),
        FieldLayout("mAnimCounter", 8, .i32, 4),
        FieldLayout("mPosX", 12, .f32, 4),
        FieldLayout("mPosY", 16, .f32, 4),
        FieldLayout("mPosZ", 20, .f32, 4),
        FieldLayout("mVelX", 24, .f32, 4),
        FieldLayout("mVelY", 28, .f32, 4),
        FieldLayout("mVelZ", 32, .f32, 4),
        FieldLayout("mAccZ", 36, .f32, 4),
        FieldLayout("mShadowY", 40, .f32, 4),
        FieldLayout("mDead", 44, .bool, 1),
        FieldLayout("mAnimTicksPerFrame", 45, .i32, 4),
        FieldLayout("mMotionType", 49, .i32, 4),
        FieldLayout("mProjectileType", 53, .i32, 4),
        FieldLayout("mProjectileAge", 57, .i32, 4),
        FieldLayout("mClickBackoffCounter", 61, .i32, 4),
        FieldLayout("mRotation", 65, .f32, 4),
        FieldLayout("mRotationSpeed", 69, .f32, 4),
        FieldLayout("mOnHighGround", 73, .bool, 1),
        FieldLayout("mDamageRangeFlags", 74, .i32, 4),
        FieldLayout("mHitTorchwoodGridX", 78, .i32, 4),
        FieldLayout("mAttachmentID", 82, .i32, 4),
        FieldLayout("mCobTargetX", 86, .f32, 4),
        FieldLayout("mCobTargetRow", 90, .i32, 4),
        FieldLayout("mTargetZombieID", 94, .u32, 4),
        FieldLayout("mLastPortalX", 98, .i32, 4),
    ]

    static let coinTail = [
        FieldLayout("mPosX", 0, .f32, 4),
        FieldLayout("mPosY", 4, .f32, 4),
        FieldLayout("mVelX", 8, .f32, 4),
        FieldLayout("mVelY", 12, .f32, 4),
        FieldLayout("mScale", 16, .f32, 4),
        FieldLayout("mDead", 20, .bool, 1),
        FieldLayout("mFadeCount", 21, .i32, 4),
        FieldLayout("mCollectX", 25, .f32, 4),
        FieldLayout("mCollectY", 29, .f32, 4),
        FieldLayout("mGroundY", 33, .i32, 4),
        FieldLayout("mCoinAge", 37, .i32, 4),
        FieldLayout("mIsBeingCollected", 41, .bool, 1),
        FieldLayout("mDisappearCounter", 42, .i32, 4),
        FieldLayout("mType", 46, .i32, 4),
        FieldLayout("mCoinMotion", 50, .i32, 4),
        FieldLayout("mAttachmentID", 54, .i32, 4),
        FieldLayout("mCollectionDistance", 58, .f32, 4),
        FieldLayout("mUsableSeedType", 62, .i32, 4),
        FieldLayout("mPottedPlantSpec", 66, .plant, 80),
        FieldLayout("mNeedsBouncyArrow", 146, .bool, 1),
        FieldLayout("mHasBouncyArrow", 147, .bool, 1),
        FieldLayout("mHitGround", 148, .bool, 1),
        FieldLayout("mTimesDropped", 149, .i32, 4),
    ]

    static let lawnMowerTail = [
        FieldLayout("mPosX", 0, .f32, 4),
        FieldLayout("mPosY", 4, .f32, 4),
        FieldLayout("mRenderOrder", 8, .i32, 4),
        FieldLayout("mRow", 12, .i32, 4),
        FieldLayout("mAnimTicksPerFrame", 16, .i32, 4),
        FieldLayout("mReanimID", 20, .u32, 4),
        FieldLayout("mChompCounter", 24, .i32, 4),
        FieldLayout("mRollingInCounter", 28, .i32, 4),
        FieldLayout("mSquishedCounter", 32, .i32, 4),
        FieldLayout("mMowerState", 36, .i32, 4),
        FieldLayout("mDead", 40, .bool, 1),
        FieldLayout("mVisible", 41, .bool, 1),
        FieldLayout("mMowerType", 42, .i32, 4),
        FieldLayout("mAltitude", 46, .f32, 4),
        FieldLayout("mMowerHeight", 50, .i32, 4),
        FieldLayout("mLastPortalX", 54, .i32, 4),
    ]

    static let gridItemTail = [
        FieldLayout("mGridItemType", 0, .i32, 4),
        FieldLayout("mGridItemState", 4, .i32, 4),
        FieldLayout("mGridX", 8, .i32, 4),
        FieldLayout("mGridY", 12, .i32, 4),
        FieldLayout("mGridItemCounter", 16, .i32, 4),
        FieldLayout("mRenderOrder", 20, .i32, 4),
        FieldLayout("mDead", 24, .bool, 1),
        FieldLayout("mPosX", 25, .f32, 4),
        FieldLayout("mPosY", 29, .f32, 4),
        FieldLayout("mGoalX", 33, .f32, 4),
        FieldLayout("mGoalY", 37, .f32, 4),
        FieldLayout("mGridItemReanimID", 41, .u32, 4),
        FieldLayout("mGridItemParticleID", 45, .u32, 4),
        FieldLayout("mZombieType", 49, .i32, 4),
        FieldLayout("mSeedType", 53, .i32, 4),
        FieldLayout("mScaryPotType", 57, .i32, 4),
        FieldLayout("mHighlighted", 61, .bool, 1),
        FieldLayout("mTransparentCounter", 62, .i32, 4),
        FieldLayout("mSunCount", 66, .i32, 4),
        FieldLayout("mMotionTrailFrames", 70, .motion, 144),
        FieldLayout("mMotionTrailCount", 214, .i32, 4),
    ]

    static let reanimTransform = [
        FieldLayout("mTransX", 0, .f32, 4),
        FieldLayout("mTransY", 4, .f32, 4),
        FieldLayout("mSkewX", 8, .f32, 4),
        FieldLayout("mSkewY", 12, .f32, 4),
        FieldLayout("mScaleX", 16, .f32, 4),
        FieldLayout("mScaleY", 20, .f32, 4),
        FieldLayout("mFrame", 24, .f32, 4),
        FieldLayout("mAlpha", 28, .f32, 4),
    ]

    static let reanimTrackInstance = [
        FieldLayout("mBlendCounter", 0, .i32, 4),
        FieldLayout("mBlendTime", 4, .i32, 4),
        FieldLayout("mBlendTransform", 8, .transform, 32),
        FieldLayout("mShakeOverride", 40, .f32, 4),
        FieldLayout("mShakeX", 44, .f32, 4),
        FieldLayout("mShakeY", 48, .f32, 4),
        FieldLayout("mAttachmentID", 52, .i32, 4),
        FieldLayout("mImageOverride", 56, .i32, 4),
        FieldLayout("mRenderGroup", 60, .i32, 4),
        FieldLayout("mTrackColor", 64, .color, 16),
        FieldLayout("mIgnoreClipRect", 80, .bool, 1),
        FieldLayout("mTruncateDisappearingFrames", 81, .bool, 1),
        FieldLayout("mIgnoreColorOverride", 82, .bool, 1),
        FieldLayout("mIgnoreExtraAdditiveColor", 83, .bool, 1),
    ]

    static let reanimation = [
        FieldLayout("mDefinition", 0, .i32, 4),
        FieldLayout("mReanimationType", 4, .i32, 4),
        FieldLayout("mAnimTime", 8, .f32, 4),
        FieldLayout("mAnimRate", 12, .f32, 4),
        FieldLayout("mLoopType", 16, .i32, 4),
        FieldLayout("mDead", 20, .bool, 1),
        FieldLayout("mFrameStart", 21, .i32, 4),
        FieldLayout("mFrameCount", 25, .i32, 4),
        FieldLayout("mFrameBasePose", 29, .i32, 4),
        FieldLayout("mOverlayMatrix", 33, .matrix, 36),
        FieldLayout("mColorOverride", 69, .color, 16),
        FieldLayout("mLoopCount", 85, .i32, 4),
        FieldLayout("mIsAttachment", 89, .bool, 1),
        FieldLayout("mRenderOrder", 90, .i32, 4),
        FieldLayout("mExtraAdditiveColor", 94, .color, 16),
        FieldLayout("mEnableExtraAdditiveDraw", 110, .bool, 1),
        FieldLayout("mExtraOverlayColor", 111, .color, 16),
        FieldLayout("mEnableExtraOverlayDraw", 127, .bool, 1),
        FieldLayout("mLastFrameTime", 128, .f32, 4),
        FieldLayout("mFilterEffect", 132, .i32, 4),
    ]

    static let particle = [
        FieldLayout("mParticleDuration", 0, .i32, 4),
        FieldLayout("mParticleAge", 4, .i32, 4),
        FieldLayout("mParticleTimeValue", 8, .f32, 4),
        FieldLayout("mParticleLastTimeValue", 12, .f32, 4),
        FieldLayout("mAnimationTimeValue", 16, .f32, 4),
        FieldLayout("mVelocity", 20, .vector, 8),
        FieldLayout("mPosition", 28, .vector, 8),
        FieldLayout("mImageFrame", 36, .i32, 4),
        FieldLayout("mSpinPosition", 40, .f32, 4),
        FieldLayout("mSpinVelocity", 44, .f32, 4),
        FieldLayout("mCrossFadeParticleID", 48, .i32, 4),
        FieldLayout("mCrossFadeDuration", 52, .i32, 4),
        FieldLayout("mParticleInterp", 56, .f32, 64),
        FieldLayout("mParticleFieldInterp", 120, .f32, 32),
    ]

    static let particleEmitter = [
        FieldLayout("mSystemCenter", 0, .vector, 8),
        FieldLayout("mColorOverride", 8, .color, 16),
        FieldLayout("mImageOverride", 24, .i32, 4),
        FieldLayout("mSpawnAccum", 28, .f32, 4),
        FieldLayout("mParticlesSpawned", 32, .i32, 4),
        FieldLayout("mSystemAge", 36, .i32, 4),
        FieldLayout("mSystemDuration", 40, .i32, 4),
        FieldLayout("mSystemTimeValue", 44, .f32, 4),
        FieldLayout("mSystemLastTimeValue", 48, .f32, 4),
        FieldLayout("mDead", 52, .bool, 1),
        FieldLayout("mExtraAdditiveDrawOverride", 53, .bool, 1),
        FieldLayout("mScaleOverride", 54, .f32, 4),
        FieldLayout("mCrossFadeEmitterID", 58, .i32, 4),
        FieldLayout("mEmitterCrossFadeCountDown", 62, .i32, 4),
        FieldLayout("mFrameOverride", 66, .i32, 4),
        FieldLayout("mTrackInterp", 70, .f32, 40),
        FieldLayout("mSystemFieldInterp", 110, .f32, 32),
    ]

    static let particleSystem = [
        FieldLayout("mEffectType", 0, .i32, 4),
        FieldLayout("mDead", 4, .bool, 1),
        FieldLayout("mIsAttachment", 5, .bool, 1),
        FieldLayout("mRenderOrder", 6, .i32, 4),
        FieldLayout("mDontUpdate", 10, .bool, 1),
    ]

    static let trail = [
        FieldLayout("mDefinition", 0, .i32, 4),
        FieldLayout("mTrailPoints", 4, .vector, 160),
        FieldLayout("mNumTrailPoints", 164, .i32, 4),
        FieldLayout("mDead", 168, .bool, 1),
        FieldLayout("mRenderOrder", 169, .i32, 4),
        FieldLayout("mTrailAge", 173, .i32, 4),
        FieldLayout("mTrailDuration", 177, .i32, 4),
        FieldLayout("mTrailInterp", 181, .f32, 16),
        FieldLayout("mTrailCenter", 197, .vector, 8),
        FieldLayout("mIsAttachment", 205, .bool, 1),
        FieldLayout("mColorOverride", 206, .color, 16),
    ]

}
