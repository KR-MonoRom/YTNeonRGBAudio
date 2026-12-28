#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <MediaToolbox/MediaToolbox.h>
#import <Accelerate/Accelerate.h>
#import <rootless.h>

#define PREFS_PATH ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.monorom.ytneonrgbaudio.plist")
#define NOTIFY_NAME "com.monorom.ytneonrgbaudio/ReloadPrefs"

static BOOL kEnabled = YES;
static NSInteger kStyle = 0; // 0: Wave, 1: Multi-Bar, 2: Pulse Line, 3: Dual Mirror, 4: Sparkle, 5: Cyberpunk
static CGFloat kSpeed = 1.0;
static CGFloat kSensitivity = 1.0;
static CGFloat kMaxHeight = 28.0;

static float gAmplitude = 0.0f;
static float gBands[24] = {0};

static void LoadPreferences(void) {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:PREFS_PATH];
    if (!prefs) return;
    kEnabled = prefs[@"enabled"] ? [prefs[@"enabled"] boolValue] : YES;
    kStyle = prefs[@"style"] ? [prefs[@"style"] integerValue] : 0;
    kSpeed = prefs[@"speed"] ? [prefs[@"speed"] floatValue] : 1.0;
    kSensitivity = prefs[@"sensitivity"] ? [prefs[@"sensitivity"] floatValue] : 1.0;
    kMaxHeight = prefs[@"maxHeight"] ? [prefs[@"maxHeight"] floatValue] : 28.0;
}

#pragma mark - MTAudioProcessingTap Callbacks

static void tap_Init(MTAudioProcessingTapRef tap, void *clientInfo, void **tapStorageOut) {
    *tapStorageOut = clientInfo;
}
static void tap_Finalize(MTAudioProcessingTapRef tap) {}
static void tap_Prepare(MTAudioProcessingTapRef tap, CMItemCount maxFrames, const AudioStreamBasicDescription *processingFormat) {}
static void tap_Unprepare(MTAudioProcessingTapRef tap) {
    gAmplitude = 0.0f;
    memset(gBands, 0, sizeof(gBands));
}

static void tap_Process(MTAudioProcessingTapRef tap, CMItemCount numberFrames, MTAudioProcessingTapFlags flags, AudioBufferList *bufferListInOut, CMItemCount *numberFramesOut, MTAudioProcessingTapFlags *flagsOut) {
    OSStatus status = MTAudioProcessingTapGetSourceAudio(tap, numberFrames, bufferListInOut, flagsOut, NULL, numberFramesOut);
    if (status != noErr || *numberFramesOut == 0 || !kEnabled) return;

    if (bufferListInOut->mNumberBuffers > 0) {
        AudioBuffer buffer = bufferListInOut->mBuffers[0];
        float *samples = (float *)buffer.mData;
        UInt32 frameCount = (UInt32)*numberFramesOut;

        if (samples && frameCount >= 24) {
            float rms = 0.0f;
            vDSP_rmsqv(samples, 1, &rms, frameCount);
            float boosted = fminf(1.0f, rms * 4.5f * (float)kSensitivity);
            gAmplitude = (boosted > gAmplitude) ? boosted : (gAmplitude * 0.84f + boosted * 0.16f);

            UInt32 step = frameCount / 24;
            for (int i = 0; i < 24; i++) {
                float bandRms = 0.0f;
                vDSP_rmsqv(samples + (i * step), 1, &bandRms, step);
                float val = fminf(1.0f, bandRms * 5.0f * (float)kSensitivity);
                gBands[i] = (val > gBands[i]) ? val : (gBands[i] * 0.80f + val * 0.20f);
            }
        }
    }
}

#pragma mark - Neon RGB Visualizer Engine View

@interface YTNeonRGBEngineView : UIView
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@property (nonatomic, strong) CAShapeLayer *shapeMaskLayer;
@property (nonatomic, strong) CAEmitterLayer *sparkleEmitter;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, assign) CGFloat phase;
@end

@implementation YTNeonRGBEngineView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;

        self.gradientLayer = [CAGradientLayer layer];
        self.gradientLayer.startPoint = CGPointMake(0.0, 0.5);
        self.gradientLayer.endPoint = CGPointMake(1.0, 0.5);
        self.gradientLayer.shadowRadius = 10.0;
        self.gradientLayer.shadowOpacity = 0.95;
        self.gradientLayer.shadowOffset = CGSizeZero;

        self.shapeMaskLayer = [CAShapeLayer layer];
        self.gradientLayer.mask = self.shapeMaskLayer;
        [self.layer addSublayer:self.gradientLayer];

        self.sparkleEmitter = [CAEmitterLayer layer];
        self.sparkleEmitter.emitterShape = kCAEmitterLayerLine;
        self.sparkleEmitter.renderMode = kCAEmitterLayerAdditive;
        CAEmitterCell *cell = [CAEmitterCell emitterCell];
        cell.birthRate = 25;
        cell.lifetime = 0.9;
        cell.velocity = 35;
        cell.velocityRange = 20;
        cell.emissionLongitude = -M_PI_2;
        cell.emissionRange = M_PI_4;
        cell.scale = 0.12;
        cell.alphaSpeed = -1.0;
        cell.color = [UIColor whiteColor].CGColor;
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(12, 12), NO, 0);
        [[UIColor whiteColor] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 12, 12)] fill];
        cell.contents = (id)UIGraphicsGetImageFromCurrentImageContext().CGImage;
        UIGraphicsEndImageContext();
        self.sparkleEmitter.emitterCells = @[cell];
        self.sparkleEmitter.hidden = YES;
        [self.layer addSublayer:self.sparkleEmitter];

        self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(renderFrame)];
        [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    return self;
}

- (void)renderFrame {
    self.hidden = !kEnabled;
    if (!kEnabled) return;

    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat amp = (CGFloat)gAmplitude;
    CGFloat maxH = kMaxHeight;

    self.phase += 0.008 * kSpeed;
    if (self.phase > 1.0) self.phase -= 1.0;

    NSMutableArray *colors = [NSMutableArray array];
    for (int i = 0; i < 7; i++) {
        CGFloat hue = fmod(self.phase + (i * 0.14), 1.0);
        [colors addObject:(id)[UIColor colorWithHue:hue saturation:1.0 brightness:1.0 alpha:1.0].CGColor];
    }

    UIBezierPath *path = [UIBezierPath bezierPath];
    self.sparkleEmitter.hidden = (kStyle != 4);

    switch (kStyle) {
        case 0: { // 1. Smooth Glowing Wave
            [path moveToPoint:CGPointMake(0, h)];
            for (CGFloat x = 0; x <= w; x += 6.0) {
                CGFloat norm = x / w;
                CGFloat wave = sin((norm * M_PI * 4.0) + (self.phase * M_PI * 2.0));
                CGFloat y = h - (4.0 + ((wave + 1.0) * 0.5) * amp * maxH);
                [path addLineToPoint:CGPointMake(x, y)];
            }
            [path addLineToPoint:CGPointMake(w, h)];
            [path closePath];
            break;
        }
        case 1: { // 2. Multi-Bar Equalizer
            int bars = 24;
            CGFloat spacing = 3.0;
            CGFloat barW = (w - (spacing * (bars + 1))) / bars;
            for (int i = 0; i < bars; i++) {
                CGFloat barH = 3.0 + ((CGFloat)gBands[i] * maxH * 1.35);
                CGFloat x = spacing + i * (barW + spacing);
                UIBezierPath *bar = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, h - barH, barW, barH) cornerRadius:2.0];
                [path appendPath:bar];
            }
            break;
        }
        case 2: { // 3. Solid Pulse Line
            CGFloat lineH = 3.0 + (amp * (maxH * 0.65));
            path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, h - lineH, w, lineH) cornerRadius:2.0];
            break;
        }
        case 3: { // 4. Dual Mirror Wave
            CGFloat midY = h - (maxH * 0.75);
            [path moveToPoint:CGPointMake(0, midY)];
            for (CGFloat x = 0; x <= w; x += 6.0) {
                CGFloat norm = fabs((x - (w * 0.5)) / (w * 0.5));
                CGFloat env = (1.0 - norm) * amp * (maxH * 0.7);
                CGFloat wave = sin((norm * M_PI * 5.0) - (self.phase * M_PI * 4.0));
                [path addLineToPoint:CGPointMake(x, midY - (2.0 + fabs(wave) * env))];
            }
            for (CGFloat x = w; x >= 0; x -= 6.0) {
                CGFloat norm = fabs((x - (w * 0.5)) / (w * 0.5));
                CGFloat env = (1.0 - norm) * amp * (maxH * 0.7);
                CGFloat wave = sin((norm * M_PI * 5.0) - (self.phase * M_PI * 4.0));
                [path addLineToPoint:CGPointMake(x, midY + (2.0 + fabs(wave) * env))];
            }
            [path closePath];
            break;
        }
        case 4: { // 5. Particle Sparkle Flow
            CGFloat lineH = 4.0 + (amp * 10.0);
            path = [UIBezierPath bezierPathWithRect:CGRectMake(0, h - lineH, w, lineH)];
            self.sparkleEmitter.emitterPosition = CGPointMake(w * 0.5, h - lineH);
            self.sparkleEmitter.emitterSize = CGSizeMake(w, 2.0);
            self.sparkleEmitter.birthRate = (amp > 0.15) ? (amp * 4.0) : 0.2;
            break;
        }
        case 5: { // 6. Cyberpunk Twin Peaks
            [path moveToPoint:CGPointMake(0, h)];
            for (int i = 0; i < 24; i++) {
                CGFloat x = (w / 23.0) * i;
                CGFloat peak = ((i % 2 == 0) ? 1.0 : 0.35) * (CGFloat)gBands[i] * maxH * 1.4;
                [path addLineToPoint:CGPointMake(x, h - (3.0 + peak))];
            }
            [path addLineToPoint:CGPointMake(w, h)];
            [path closePath];
            break;
        }
    }

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.gradientLayer.frame = self.bounds;
    self.gradientLayer.colors = colors;
    self.gradientLayer.shadowColor = [UIColor colorWithHue:self.phase saturation:1.0 brightness:1.0 alpha:1.0].CGColor;
    self.shapeMaskLayer.frame = self.bounds;
    self.shapeMaskLayer.path = path.CGPath;
    [CATransaction commit];
}

@end

#pragma mark - Hooks

static void AttachAudioTap(AVPlayerItem *item) {
    if (!item || !item.asset) return;
    NSArray<AVAssetTrack *> *tracks = [item.asset tracksWithMediaType:AVMediaTypeAudio];
    if (tracks.count == 0) return;

    AVMutableAudioMixInputParameters *params = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:tracks.firstObject];

    MTAudioProcessingTapCallbacks callbacks = {
        .version = kMTAudioProcessingTapCallbacksVersion_0,
        .clientInfo = NULL,
        .init = tap_Init,
        .finalize = tap_Finalize,
        .prepare = tap_Prepare,
        .unprepare = tap_Unprepare,
        .process = tap_Process
    };

    MTAudioProcessingTapRef tap = NULL;
    if (MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap) == noErr && tap) {
        params.audioTapProcessor = tap;
        CFRelease(tap);
        AVMutableAudioMix *mix = [AVMutableAudioMix audioMix];
        mix.inputParameters = @[params];
        item.audioMix = mix;
    }
}

%hook AVPlayer

- (void)replaceCurrentItemWithPlayerItem:(AVPlayerItem *)item {
    %orig;
    AttachAudioTap(item);
}

- (void)play {
    %orig;
    if (self.currentItem && !self.currentItem.audioMix) AttachAudioTap(self.currentItem);
}

%end

%hook UIWindow

- (void)makeKeyAndVisible {
    %orig;
    if (![self viewWithTag:998877]) {
        CGFloat viewH = 65.0;
        YTNeonRGBEngineView *view = [[YTNeonRGBEngineView alloc] initWithFrame:CGRectMake(0, self.bounds.size.height - viewH, self.bounds.size.width, viewH)];
        view.tag = 998877;
        view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
        [self addSubview:view];
    }
}

- (void)layoutSubviews {
    %orig;
    UIView *view = [self viewWithTag:998877];
    if (view) [self bringSubviewToFront:view];
}

%end

static void ReloadPrefsCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    LoadPreferences();
}

%ctor {
    LoadPreferences();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, ReloadPrefsCallback, CFSTR(NOTIFY_NAME), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
